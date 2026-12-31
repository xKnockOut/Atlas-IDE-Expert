/// <summary>Werkzeuge des Servers in einem eigenen Serverprozess ausführen, gebunden an den Scope des Moduls.</summary>
/// <remarks>
/// IAtlasServerTools (#3932, #4003): startet für jeden Aufruf einen Serverprozess mit --mcp, spricht ihn über
/// die Clientseite der Shell an und bringt Fortschritt und Ergebnis in den Hauptthread. Der Lauf ist eine Anmeldung am
/// Scope des Moduls: Endet es, sind die Rückrufe weg, bevor sein Code entladen wird, und der Serverprozess endet mit
/// (der Server räumt dabei angefangene Arbeit auf). Den Prozess startet die Kompositionswurzel.</remarks>
unit Atlas.IDE.Base.Core.Session.ServerTools;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ServerTools;

type
  /// <summary>Startet den Server (Programm, Argumente) und legt über den dritten Parameter die Clientseite an; löst
  /// bei Fehlern EOSError aus.</summary>
  TAtlasToolServerFactory = TFunc<string, string, TAtlasLspConnect, IAtlasLspServer>;

  /// <summary>Clientseite eines Aufrufs.</summary>
  TAtlasToolClient = record
    /// <summary>Ende der Verbindung beim Client; hält ihn.</summary>
    Connection: IAtlasLspConnection;
    /// <summary>Werkzeug abbrechen; nur solange Connection besteht, mehrfach erlaubt.</summary>
    Cancel: TProc;
  end;

  /// <summary>Clientseite für ACall anlegen; ASend schreibt an den Server.</summary>
  TAtlasToolClientFactory = reference to function(const ACall: TAtlasServerToolCall;
    const ASend: TLspSendProc): TAtlasToolClient;

  /// <summary>Werkzeuge des Servers, je Aufruf ein Prozess. Nur im Hauptthread.</summary>
  TAtlasServerTools = class(TInterfacedObject, IAtlasServerTools)
  private
    FNewServer: TAtlasToolServerFactory;
    FNewClient: TAtlasToolClientFactory;
    FServerPath: TFunc<string>;
  public
    /// <summary>Werkzeuge des Servers unter AServerPath, gestartet mit ANewServer, angesprochen über
    /// ANewClient.</summary>
    constructor Create(const ANewServer: TAtlasToolServerFactory; const ANewClient: TAtlasToolClientFactory;
      const AServerPath: TFunc<string>);
    /// <inheritdoc/>
    function Start(const AScope: IAtlasModuleScope; const ACall: TAtlasServerToolCall;
      out AReason: string): IAtlasServerToolRun;
  end;

implementation

uses
  Atlas.Text.CommandLine,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Registration,
  Atlas.Plugin.Registration.Contract;

const
  /// <summary>Kommandozeile des Servers: MCP über stdio, Ordner, Sprache der Sätze.</summary>
  cArguments = '--mcp --root %s --locale %s';

type
  /// <summary>Lauf eines Werkzeugs als Anmeldung am Scope des Moduls; gelöst, sobald er sein Ergebnis hat.</summary>
  IAtlasServerToolSession = interface(IAtlasRegistration)
    ['{6E2C4B1A-93D7-4F58-A1C4-7F0D2B8E5A93}']
    /// <summary>Server AProgram für den Aufruf starten; löst bei Fehlern EOSError aus.</summary>
    procedure Open(const ANewServer: TAtlasToolServerFactory; const AProgram, AFolder: string);
  end;

  TAtlasServerToolSession = class(TAtlasRegistration, IAtlasServerToolSession, IAtlasServerToolRun)
  private
    /// <summary>Aufruf des Moduls; nach dem Lösen leer, nichts hält dann noch einen seiner Rückrufe.</summary>
    FCall: TAtlasServerToolCall;
    FNewClient: TAtlasToolClientFactory;
    /// <summary>Clientseite; leer vor dem Verbinden und nach dem Lösen.</summary>
    FClient: TAtlasToolClient;
    FServer: IAtlasLspServer;
    /// <summary>Abbruch schon einmal verlangt?</summary>
    FCancelling: Boolean;
    /// <summary>Clientseite, deren Ereignisse im Hauptthread bei Progress und Done ankommen.</summary>
    function Connect(const ASend: TLspSendProc): IAtlasLspConnection;
    /// <summary>Fortschritt an das Modul.</summary>
    procedure Progress(ADone, ATotal: Integer);
    /// <summary>Server beenden, danach AAnswer an das Modul.</summary>
    procedure Done(const AAnswer: TAtlasServerToolAnswer);
  protected
    /// <inheritdoc/>
    procedure DoRevoke; override;
  public
    /// <summary>Lauf für ACall mit der Clientseite aus ANewClient, noch ohne Server.</summary>
    constructor Create(const ACall: TAtlasServerToolCall; const ANewClient: TAtlasToolClientFactory);
    /// <inheritdoc/>
    procedure Open(const ANewServer: TAtlasToolServerFactory; const AProgram, AFolder: string);
    /// <inheritdoc/>
    procedure Cancel;
  end;

{ TAtlasServerToolSession }

constructor TAtlasServerToolSession.Create(const ACall: TAtlasServerToolCall;
  const ANewClient: TAtlasToolClientFactory);
begin
  inherited Create;
  FCall := ACall;
  FNewClient := ANewClient;
end;

function TAtlasServerToolSession.Connect(const ASend: TLspSendProc): IAtlasLspConnection;
var
  // Hält den Lauf, solange der Server noch Ereignisse melden kann; DoRevoke löst den Kreis.
  mSelf: IAtlasServerToolSession;
  mCall: TAtlasServerToolCall;
begin
  mSelf := Self;
  mCall := FCall;
  mCall.OnProgress :=
    procedure(ADone, ATotal: Integer)
    begin
      TAtlasMainThread.Queue(TAtlasFeature.Server,
        procedure
        begin
          if not mSelf.IsRevoked then
          begin
            Progress(ADone, ATotal);
          end;
        end);
    end;
  mCall.OnDone :=
    procedure(AAnswer: TAtlasServerToolAnswer)
    begin
      TAtlasMainThread.Queue(TAtlasFeature.Server,
        procedure
        begin
          if not mSelf.IsRevoked then
          begin
            Done(AAnswer);
          end;
        end);
    end;
  FClient := FNewClient(mCall, ASend);
  Result := FClient.Connection;
end;

procedure TAtlasServerToolSession.Open(const ANewServer: TAtlasToolServerFactory; const AProgram, AFolder: string);
begin
  // Sätze des Werkzeugs in der Sprache der Oberfläche (wie #1458).
  FServer := ANewServer(AProgram, Format(cArguments,
    [TTextCommandLine.QuoteForParamStr(AFolder), TAtlasTextLanguage.Code]), Connect);
end;

procedure TAtlasServerToolSession.Progress(ADone, ATotal: Integer);
begin
  if Assigned(FCall.OnProgress) then
  begin
    FCall.OnProgress(ADone, ATotal);
  end;
end;

procedure TAtlasServerToolSession.Done(const AAnswer: TAtlasServerToolAnswer);
var
  mDone: TProc<TAtlasServerToolAnswer>;
begin
  mDone := FCall.OnDone;
  Revoke;
  if Assigned(mDone) then
  begin
    mDone(AAnswer);
  end;
end;

procedure TAtlasServerToolSession.DoRevoke;
begin
  // Rückrufe zuerst: Das Beenden des Servers schließt die Verbindung, und das meldet noch „getrennt“.
  FCall := Default(TAtlasServerToolCall);
  FServer := nil;
  FClient := Default(TAtlasToolClient);
end;

procedure TAtlasServerToolSession.Cancel;
var
  // Hält den Lauf, wenn Done seine letzte Referenz löst.
  mSelf: IAtlasServerToolRun;
  mAnswer: TAtlasServerToolAnswer;
  // Hält die Clientseite, wenn ihr Abbruch den Lauf sofort beendet.
  mClient: TAtlasToolClient;
begin
  if FClient.Connection = nil then
  begin
    Exit;
  end;
  if not FCancelling then
  begin
    FCancelling := True;
    mClient := FClient;
    mClient.Cancel();
    Exit;
  end;
  mSelf := Self;
  mAnswer.Outcome := TAtlasServerToolOutcome.Cancelled;
  mAnswer.Text := '';
  Done(mAnswer);
end;

{ TAtlasServerTools }

constructor TAtlasServerTools.Create(const ANewServer: TAtlasToolServerFactory;
  const ANewClient: TAtlasToolClientFactory; const AServerPath: TFunc<string>);
begin
  inherited Create;
  FNewServer := ANewServer;
  FNewClient := ANewClient;
  FServerPath := AServerPath;
end;

function TAtlasServerTools.Start(const AScope: IAtlasModuleScope; const ACall: TAtlasServerToolCall;
  out AReason: string): IAtlasServerToolRun;
var
  mSession: IAtlasServerToolSession;
begin
  Result := nil;
  AReason := '';
  if (AScope = nil) or not AScope.IsOpen then
  begin
    Exit;
  end;
  mSession := TAtlasServerToolSession.Create(ACall, FNewClient);
  try
    mSession.Open(FNewServer, FServerPath(), ACall.Folder);
  except
    on E: EOSError do
    begin
      AReason := E.Message;
      mSession.Revoke;
      Exit;
    end;
  end;
  AScope.Own(mSession);
  Result := mSession as IAtlasServerToolRun;
end;

end.
