/// <summary>Tests zum Protokoll der Serverbefehle.</summary>
unit Shell.Composition.CommandLog.Tests;

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  [TestFixture]
  TShellCommandLogTests = class
  private
    /// <summary>Führt ACommand aus, den TFeature über das Protokoll angemeldet hat; Ergebnis = Protokoll.</summary>
    function LogOf(const ACommand: string): string;
  public
    /// <summary>Ein beschriebener Befehl schreibt seine Zeile, die Antwort bleibt.</summary>
    [Test]
    procedure DescribedCommandWritesItsLine;
    /// <summary>Auch mit Abbruchsignal schreibt ein beschriebener Befehl seine Zeile.</summary>
    [Test]
    procedure CancellableCommandWritesItsLine;
    /// <summary>Ohne Beschreibung und bei einer Antwort, die kein Objekt ist, bleibt das Protokoll leer.</summary>
    [Test]
    procedure OtherCommandsStaySilent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands,
  Shell.Composition.CommandLog;

type
  /// <summary>Meldet je Art des Anmeldens einen Befehl an.</summary>
  TFeature = class(TInterfacedObject, IServerCommandFeature)
  private
    function Count(const AArguments: TJSONArray): TJSONValue;
    function CountCancellable(const AArguments: TJSONArray;
      const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    function Nothing(const AArguments: TJSONArray): TJSONValue;
  public
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

  /// <summary>Sammelt die Protokollzeilen.</summary>
  TLines = class(TInterfacedObject, ILogSink)
  private
    FText: string;
  public
    procedure Write(const AEntry: TLogEntry);
  end;

{ TFeature }

function TFeature.Count(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TJSONObject.Create(TJSONPair.Create('count', TJSONNumber.Create(3)));
end;

function TFeature.CountCancellable(const AArguments: TJSONArray;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
begin
  Result := Count(AArguments);
end;

function TFeature.Nothing(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TJSONNull.Create;
end;

procedure TFeature.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register('plain', Count);
  ARegistrar.RegisterConcurrent('concurrent', Count);
  ARegistrar.RegisterCancellable('cancellable', CountCancellable);
  ARegistrar.RegisterConcurrentCancellable('concurrentCancellable', CountCancellable);
  ARegistrar.Register('silent', Count);
  ARegistrar.Register('nothing', Nothing);
end;

{ TLines }

procedure TLines.Write(const AEntry: TLogEntry);
begin
  FText := FText + AEntry.Text;
end;

function CountLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := 'count ' + AAnswer.GetValue<string>('count', '') + ' ' + BoolToStr(AElapsedMs >= 0, True);
end;

{ TShellCommandLogTests }

function TShellCommandLogTests.LogOf(const ACommand: string): string;
var
  mCommands: TLspCommands;
  mLog: TShellCommandLog;
  mFeature: IServerCommandFeature;
  mLines: TLines;
  mSink: ILogSink;
  mLogger: TLogger;
  mLoggerRef: ILogger;
  mName: string;
begin
  mFeature := TFeature.Create;
  mLines := TLines.Create;
  mSink := mLines;
  mLogger := TLogger.Create;
  mLoggerRef := mLogger;
  mLogger.AddSink(mSink, TLogLevel.Debug);
  mCommands := TLspCommands.Create;
  try
    mLog := TShellCommandLog.Create(mCommands, mLoggerRef);
    try
      for mName in TArray<string>.Create('plain', 'concurrent', 'cancellable', 'concurrentCancellable', 'nothing') do
      begin
        mLog.Describe(mName, CountLine);
      end;
      mLog.Add(TArray<IServerCommandFeature>.Create(mFeature));
    finally
      mLog.Free;
    end;
    mCommands.Execute(ACommand, nil).Free;
    Result := mLines.FText;
  finally
    mCommands.Free;
  end;
end;

procedure TShellCommandLogTests.DescribedCommandWritesItsLine;
begin
  Assert.AreEqual('count 3 True', LogOf('plain'));
  Assert.AreEqual('count 3 True', LogOf('concurrent'));
end;

procedure TShellCommandLogTests.CancellableCommandWritesItsLine;
begin
  Assert.AreEqual('count 3 True', LogOf('cancellable'));
  Assert.AreEqual('count 3 True', LogOf('concurrentCancellable'));
end;

procedure TShellCommandLogTests.OtherCommandsStaySilent;
begin
  Assert.AreEqual('', LogOf('silent'));
  Assert.AreEqual('', LogOf('nothing'));
end;

initialization
  TDUnitX.RegisterTestFixture(TShellCommandLogTests);

end.
