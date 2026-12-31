/// <summary>Schreibt zu Befehlen des Servers eine Zeile mit Zahlen und Dauer ins Protokoll; die Features dahinter
/// melden ihre Befehle an, ohne davon zu wissen.</summary>
/// <remarks>Host-Adapter: setzt IServerCommandRegistrar zwischen Feature und Befehlstabelle um.</remarks>
unit Adapters.JsonRpc.CommandLog;

interface

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Logging.Contract;

type
  /// <summary>Protokollzeile zur Antwort eines Befehls und seiner Dauer; '' = keine. Nur Zahlen, keine Pfade oder
  /// Namen.</summary>
  TShellCommandText = reference to function(AAnswer: TJSONObject; AElapsedMs: Int64): string;

  /// <summary>Steht beim Anmelden zwischen Feature und Befehlstabelle: Befehle mit Text (Describe) schreiben ihre
  /// Zeile, die übrigen gehen unverändert weiter.</summary>
  /// <remarks>Wird nur zum Anmelden gebraucht und danach freigegeben; die Handler halten keinen Verweis
  /// darauf.</remarks>
  TServerCommandLog = class(TNoRefCountObject, IServerCommandRegistrar)
  private
    FTarget: IServerCommandRegistrar;
    FLogger: ILogger;
    FTexts: TDictionary<string, TShellCommandText>;
    /// <summary>AHandler mit Protokollzeile, ohne Text AHandler selbst.</summary>
    function Logged(const ACommand: string; const AHandler: TServerCommandHandler): TServerCommandHandler;
    /// <summary>Wie Logged für einen Handler mit Abbruchsignal.</summary>
    function LoggedCancellable(const ACommand: string;
      const AHandler: TServerCancellableCommandHandler): TServerCancellableCommandHandler;
  public
    /// <summary>Gibt die Befehle an ATarget weiter und schreibt mit ALogger.</summary>
    constructor Create(const ATarget: IServerCommandRegistrar; const ALogger: ILogger);
    destructor Destroy; override;
    /// <summary>Protokolliert ACommand mit AText; vor dem Anmelden aufrufen.</summary>
    procedure Describe(const ACommand: string; const AText: TShellCommandText);
    /// <summary>Meldet die Befehle aller Features an.</summary>
    procedure Add(const AFeatures: TArray<IServerCommandFeature>);
    /// <inheritdoc/>
    procedure Register(const ACommand: string; const AHandler: TServerCommandHandler);
    /// <inheritdoc/>
    procedure RegisterConcurrent(const ACommand: string; const AHandler: TServerCommandHandler);
    /// <inheritdoc/>
    procedure RegisterCancellable(const ACommand: string; const AHandler: TServerCancellableCommandHandler);
    /// <inheritdoc/>
    procedure RegisterConcurrentCancellable(const ACommand: string;
      const AHandler: TServerCancellableCommandHandler);
  end;

  /// <summary>Feature mit einer Protokollzeile für einen seiner Befehle.</summary>
  TLoggedServerFeature = class(TInterfacedObject, IServerCommandFeature)
  private
    FFeature: IServerCommandFeature;
    FCommand: string;
    FLogger: ILogger;
    FText: TShellCommandText;
  public
    /// <summary>AFeature; ACommand schreibt AText mit ALogger.</summary>
    constructor Create(const AFeature: IServerCommandFeature; const ACommand: string; const ALogger: ILogger;
      const AText: TShellCommandText);
    /// <inheritdoc/>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

implementation

uses
  System.Diagnostics,
  Atlas.Common.JsonRpc.Contract;

procedure WriteLine(const ALogger: ILogger; const AText: TShellCommandText; AAnswer: TJSONValue;
  const AWatch: TStopwatch);
var
  mLine: string;
begin
  mLine := '';
  if AAnswer is TJSONObject then
  begin
    mLine := AText(TJSONObject(AAnswer), AWatch.ElapsedMilliseconds);
  end;
  if mLine <> '' then
  begin
    ALogger.Info(mLine);
  end;
end;

{ TServerCommandLog }

constructor TServerCommandLog.Create(const ATarget: IServerCommandRegistrar; const ALogger: ILogger);
begin
  inherited Create;
  FTarget := ATarget;
  FLogger := ALogger;
  FTexts := TDictionary<string, TShellCommandText>.Create;
end;

destructor TServerCommandLog.Destroy;
begin
  FTexts.Free;
  inherited Destroy;
end;

procedure TServerCommandLog.Describe(const ACommand: string; const AText: TShellCommandText);
begin
  FTexts.AddOrSetValue(ACommand, AText);
end;

procedure TServerCommandLog.Add(const AFeatures: TArray<IServerCommandFeature>);
var
  mFeature: IServerCommandFeature;
begin
  for mFeature in AFeatures do
  begin
    mFeature.RegisterCommands(Self);
  end;
end;

function TServerCommandLog.Logged(const ACommand: string; const AHandler: TServerCommandHandler): TServerCommandHandler;
var
  mText: TShellCommandText;
  mHandler: TServerCommandHandler;
  mLogger: ILogger;
begin
  if not FTexts.TryGetValue(ACommand, mText) then
  begin
    Result := AHandler;
    Exit;
  end;
  mHandler := AHandler;
  mLogger := FLogger;
  Result :=
    function(const AArguments: TJSONArray): TJSONValue
    var
      mWatch: TStopwatch;
    begin
      mWatch := TStopwatch.StartNew;
      Result := mHandler(AArguments);
      WriteLine(mLogger, mText, Result, mWatch);
    end;
end;

function TServerCommandLog.LoggedCancellable(const ACommand: string;
  const AHandler: TServerCancellableCommandHandler): TServerCancellableCommandHandler;
var
  mText: TShellCommandText;
  mHandler: TServerCancellableCommandHandler;
  mLogger: ILogger;
begin
  if not FTexts.TryGetValue(ACommand, mText) then
  begin
    Result := AHandler;
    Exit;
  end;
  mHandler := AHandler;
  mLogger := FLogger;
  Result :=
    function(const AArguments: TJSONArray; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    var
      mWatch: TStopwatch;
    begin
      mWatch := TStopwatch.StartNew;
      Result := mHandler(AArguments, ACancellation);
      WriteLine(mLogger, mText, Result, mWatch);
    end;
end;

procedure TServerCommandLog.Register(const ACommand: string; const AHandler: TServerCommandHandler);
begin
  FTarget.Register(ACommand, Logged(ACommand, AHandler));
end;

procedure TServerCommandLog.RegisterConcurrent(const ACommand: string; const AHandler: TServerCommandHandler);
begin
  FTarget.RegisterConcurrent(ACommand, Logged(ACommand, AHandler));
end;

procedure TServerCommandLog.RegisterCancellable(const ACommand: string;
  const AHandler: TServerCancellableCommandHandler);
begin
  FTarget.RegisterCancellable(ACommand, LoggedCancellable(ACommand, AHandler));
end;

procedure TServerCommandLog.RegisterConcurrentCancellable(const ACommand: string;
  const AHandler: TServerCancellableCommandHandler);
begin
  FTarget.RegisterConcurrentCancellable(ACommand, LoggedCancellable(ACommand, AHandler));
end;

{ TLoggedServerFeature }

constructor TLoggedServerFeature.Create(const AFeature: IServerCommandFeature; const ACommand: string;
  const ALogger: ILogger; const AText: TShellCommandText);
begin
  inherited Create;
  FFeature := AFeature;
  FCommand := ACommand;
  FLogger := ALogger;
  FText := AText;
end;

procedure TLoggedServerFeature.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
var
  mLog: TServerCommandLog;
begin
  mLog := TServerCommandLog.Create(ARegistrar, FLogger);
  try
    mLog.Describe(FCommand, FText);
    mLog.Add(TArray<IServerCommandFeature>.Create(FFeature));
  finally
    mLog.Free;
  end;
end;

end.
