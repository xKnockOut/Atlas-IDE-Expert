/// <summary>Tests zu den Werkzeugen des Servers in einem eigenen Prozess: Bindung an das Modul, Start und
/// Ende.</summary>
unit Atlas.IDE.Base.Core.Session.ServerTools.Tests;

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ServerTools;

type
  /// <summary>Spielt den Serverprozess; die Registry von Base liefert den Scope.</summary>
  [TestFixture]
  TAtlasServerToolsTests = class
  private
    FTools: IAtlasServerTools;
    FRegistry: IAtlasModuleRegistry;
    FScope: IAtlasModuleScope;
    /// <summary>Clientseite des gespielten Servers.</summary>
    FConnection: IAtlasLspConnection;
    /// <summary>Programm und Argumente des letzten Starts.</summary>
    FStarted: string;
    /// <summary>Beendete Server.</summary>
    FEnded: Integer;
    /// <summary>Fehler, den der nächste Start auslöst; '' = keiner.</summary>
    FStartError: string;
    /// <summary>Fortschritt und Ergebnisse, die beim Modul ankamen.</summary>
    FLog: string;
    /// <summary>Werkzeug für das Modul starten.</summary>
    function Run: IAtlasServerToolRun;
    /// <summary>ALine kommt vom Server an.</summary>
    procedure Reply(const ALine: string);
  public
    /// <summary>Meldet ein Modul an und legt die Werkzeuge mit gespieltem Server an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei und leert die Texte.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Server öffnet den Projektordner als MCP-Server; Leerzeichen im Pfad bleiben zusammen.</summary>
    [Test]
    procedure StartsMcpServerInFolder;
    /// <summary>Fortschritt und Ergebnis kommen an; danach ist der Server beendet.</summary>
    [Test]
    procedure DeliversAndEndsServer;
    /// <summary>Endet das Modul, endet der Server, und kein Rückruf kommt mehr.</summary>
    [Test]
    procedure UnregisteredModuleEndsServer;
    /// <summary>Startet der Server nicht, nennt AReason den Grund, und es gibt keinen Lauf.</summary>
    [Test]
    procedure StartFailureNamesReason;
    /// <summary>Ohne offenes Modul startet nichts.</summary>
    [Test]
    procedure ClosedScopeStartsNothing;
    /// <summary>Das erste Abbrechen wartet auf den Server, ein zweites beendet ihn und den Lauf sofort.</summary>
    [Test]
    procedure SecondCancelEndsServer;
    /// <summary>Abbrechen nach dem Ende schadet nicht.</summary>
    [Test]
    procedure CancelAfterEndIsHarmless;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Session.ServerTools,
  Atlas.IDE.Base.Adapters.ServerToolClient,
  Atlas.Tests.LspSessionFake;

type
  /// <summary>Modul ohne Funktion.</summary>
  TIdleModule = class(TInterfacedObject, IAtlasModule)
  public
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
  end;

  /// <summary>Server ohne Prozess; meldet seine Freigabe wie der echte erst der Verbindung, dann dem Test.</summary>
  TFakeServer = class(TInterfacedObject, IAtlasLspServer)
  private
    FConnection: IAtlasLspConnection;
    FEnded: PInteger;
  public
    /// <summary>Server an AConnection; AEnded zählt seine Freigabe.</summary>
    constructor Create(const AConnection: IAtlasLspConnection; AEnded: PInteger);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Running: Boolean;
    /// <inheritdoc/>
    function Kill(AExitCode: Cardinal): Boolean;
  end;

{ TIdleModule }

function TIdleModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := 'Modul';
end;

procedure TIdleModule.Start;
begin
end;

procedure TIdleModule.Stop;
begin
end;

function TIdleModule.IsActive: Boolean;
begin
  Result := False;
end;

{ TFakeServer }

constructor TFakeServer.Create(const AConnection: IAtlasLspConnection; AEnded: PInteger);
begin
  inherited Create;
  FConnection := AConnection;
  FEnded := AEnded;
end;

destructor TFakeServer.Destroy;
begin
  FConnection.Close;
  Inc(FEnded^);
  inherited;
end;

function TFakeServer.Running: Boolean;
begin
  Result := not FConnection.IsClosed;
end;

function TFakeServer.Kill(AExitCode: Cardinal): Boolean;
begin
  Result := Running;
  FConnection.Close;
end;

{ TAtlasServerToolsTests }

procedure TAtlasServerToolsTests.Setup;
begin
  FEnded := 0;
  FStarted := '';
  FStartError := '';
  FLog := '';
  FRegistry := TAtlasModuleRegistry.Create;
  FScope := FRegistry.RegisterModule(TIdleModule.Create as IAtlasModule);
  FTools := TAtlasServerTools.Create(
    function(AProgram, AArguments: string; AConnect: TAtlasLspConnect): IAtlasLspServer
    begin
      if FStartError <> '' then
      begin
        raise EOSError.Create(FStartError);
      end;
      FStarted := AProgram + ' ' + AArguments;
      FConnection := AConnect(
        procedure(const ABytes: TBytes)
        begin
        end);
      Result := TFakeServer.Create(FConnection, @FEnded);
    end,
    function(const ACall: TAtlasServerToolCall; const ASend: TLspSendProc): TAtlasToolClient
    begin
      Result := NewServerToolClient(ACall, ASend);
    end,
    function: string
    begin
      Result := 'AtlasServer.exe';
    end);
end;

procedure TAtlasServerToolsTests.TearDown;
begin
  // Beendet einen noch laufenden Server; er und seine Verbindung hielten sich sonst gegenseitig fest.
  FRegistry.UnregisterModule('Modul');
  FConnection := nil;
  FTools := nil;
  FScope := nil;
  FRegistry := nil;
  FStarted := '';
  FStartError := '';
  FLog := '';
end;

function TAtlasServerToolsTests.Run: IAtlasServerToolRun;
var
  mCall: TAtlasServerToolCall;
  mReason: string;
begin
  mCall := Default(TAtlasServerToolCall);
  mCall.Folder := 'C:\Mein Projekt';
  mCall.Tool := 'find_breaking_commit';
  mCall.OnProgress :=
    procedure(ADone, ATotal: Integer)
    begin
      FLog := FLog + Format('%d/%d ', [ADone, ATotal]);
    end;
  mCall.OnDone :=
    procedure(AAnswer: TAtlasServerToolAnswer)
    begin
      FLog := FLog + Format('%d:%s ', [Ord(AAnswer.Outcome), AAnswer.Text]);
    end;
  Result := FTools.Start(FScope, mCall, mReason);
  FLog := FLog + mReason;
end;

procedure TAtlasServerToolsTests.Reply(const ALine: string);
begin
  TAtlasServerLines.Send(FConnection, ALine);
end;

procedure TAtlasServerToolsTests.StartsMcpServerInFolder;
begin
  Assert.IsNotNull(Run);

  Assert.AreEqual('AtlasServer.exe --mcp --root "C:\Mein Projekt" --locale ' + TAtlasTextLanguage.Code, FStarted);
end;

procedure TAtlasServerToolsTests.DeliversAndEndsServer;
begin
  Run;
  Reply('{"jsonrpc":"2.0","id":1,"result":{}}');

  Reply('{"jsonrpc":"2.0","method":"notifications/progress","params":{"progress":1,"total":5}}');
  Assert.AreEqual(0, FEnded);
  Reply('{"jsonrpc":"2.0","id":2,"result":{"content":[{"type":"text","text":"gefunden"}]}}');

  Assert.AreEqual(Format('1/5 %d:gefunden ', [Ord(TAtlasServerToolOutcome.Answered)]), FLog);
  Assert.AreEqual(1, FEnded);
end;

procedure TAtlasServerToolsTests.UnregisteredModuleEndsServer;
begin
  Run;
  Reply('{"jsonrpc":"2.0","id":1,"result":{}}');

  FRegistry.UnregisterModule('Modul');

  Assert.AreEqual(1, FEnded);
  Reply('{"jsonrpc":"2.0","id":2,"result":{"content":[{"type":"text","text":"zu spaet"}]}}');
  Assert.AreEqual('', FLog);
end;

procedure TAtlasServerToolsTests.StartFailureNamesReason;
begin
  FStartError := 'Datei fehlt';

  Assert.IsNull(Run);

  Assert.AreEqual('Datei fehlt', FLog);
  Assert.AreEqual(0, FEnded);
end;

procedure TAtlasServerToolsTests.ClosedScopeStartsNothing;
begin
  FRegistry.UnregisterModule('Modul');

  Assert.IsNull(Run);

  Assert.AreEqual('', FStarted);
end;

procedure TAtlasServerToolsTests.SecondCancelEndsServer;
var
  mRun: IAtlasServerToolRun;
begin
  mRun := Run;
  Reply('{"jsonrpc":"2.0","id":1,"result":{}}');

  mRun.Cancel;
  Assert.AreEqual(0, FEnded);
  Assert.AreEqual('', FLog);
  mRun.Cancel;

  Assert.AreEqual(Format('%d: ', [Ord(TAtlasServerToolOutcome.Cancelled)]), FLog);
  Assert.AreEqual(1, FEnded);
  mRun.Cancel;
  Assert.AreEqual(1, FEnded);
end;

procedure TAtlasServerToolsTests.CancelAfterEndIsHarmless;
var
  mRun: IAtlasServerToolRun;
begin
  mRun := Run;
  FConnection.Close;

  mRun.Cancel;

  Assert.AreEqual(Format('%d: ', [Ord(TAtlasServerToolOutcome.Disconnected)]), FLog);
  Assert.AreEqual(1, FEnded);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasServerToolsTests);

end.
