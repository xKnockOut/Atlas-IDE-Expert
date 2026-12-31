unit Replay.Providers.Player.Tests;

// Tests für TReplayPlayerProvider (#1355): Fall aus der Datei lesen, Ergebnis mit Text und Exit-Code.

interface

uses
  DUnitX.TestFramework,
  Replay.Contract;

type
  [TestFixture]
  TReplayPlayerProviderTests = class
  private
    FFolder: string;
    /// <summary>Spielt AFileName gegen einen Server nach, der jede Anfrage mit dem Fehler ECrashTest beantwortet
    /// (AFails) bzw. ohne Ergebnis endet.</summary>
    function Play(const AFileName: string; AFails: Boolean): TReplayResult;
    /// <summary>Schreibt einen Fall mit der Ausnahme ECrashTest in FFolder; liefert den Pfad von anfrage.json.
    /// </summary>
    function WriteCase: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnreadableFileGivesExitCode2;
    [Test]
    procedure SameExceptionGivesExitCode1;
    [Test]
    procedure MissingAnswerGivesExitCode0;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Diagnostics.CrashCase,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Replay.Providers.Player;

type
  /// <summary>Transport ohne Nachrichten: Seine Antwort ist der Fehler ECrashTest oder keine.</summary>
  TAnswerTransport = class(TInterfacedObject, IReplayTransport)
  private
    FFails: Boolean;
    FMessages: TArray<TJSONObject>;
  public
    constructor Create(const AMessages: TArray<TJSONObject>; AFails: Boolean);
    destructor Destroy; override;
    function ReadMessage: TJSONObject;
    procedure WriteMessage(const AMessage: TJSONObject);
    function TakeAnswer: TJSONObject;
  end;

{ TAnswerTransport }

constructor TAnswerTransport.Create(const AMessages: TArray<TJSONObject>; AFails: Boolean);
begin
  inherited Create;
  FMessages := AMessages;
  FFails := AFails;
end;

destructor TAnswerTransport.Destroy;
var
  mMessage: TJSONObject;
begin
  for mMessage in FMessages do
  begin
    mMessage.Free;
  end;
  inherited Destroy;
end;

function TAnswerTransport.ReadMessage: TJSONObject;
begin
  raise EJsonRpcTransportClosed.Create('zu');
end;

procedure TAnswerTransport.WriteMessage(const AMessage: TJSONObject);
begin
  Assert.IsNotNull(AMessage);
end;

function TAnswerTransport.TakeAnswer: TJSONObject;
var
  mError: TJSONObject;
begin
  if not FFails then
  begin
    Exit(nil);
  end;
  mError := TJSONObject.Create;
  mError.AddPair('code', TJSONNumber.Create(TJsonRpcErrorCode.cInternalError));
  mError.AddPair('message', 'ECrashTest: wieder');
  Result := TJSONObject.Create;
  Result.AddPair('error', mError);
end;

function NewTransport(AFails: Boolean): TReplayTransportFactory;
begin
  Result :=
    function(const AMessages: TArray<TJSONObject>; ARequestIndex: Integer; AAnswerMs: Cardinal): IReplayTransport
    begin
      Result := TAnswerTransport.Create(AMessages, AFails);
    end;
end;

function IdleServer: TReplayServer;
begin
  Result :=
    procedure(const ATransport: IJsonRpcTransport; const ALogger: ILogger; const ASettingsFile: string)
    begin
      Assert.IsTrue(TFile.Exists(ASettingsFile), ASettingsFile);
    end;
end;

{ TReplayPlayerProviderTests }

procedure TReplayPlayerProviderTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasReplayProvider_' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TReplayPlayerProviderTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TReplayPlayerProviderTests.WriteCase: string;
var
  mCase: TCrashCase;
begin
  mCase := TCrashCase.Empty;
  mCase.Method := 'textDocument/hover';
  mCase.Id := '7';
  mCase.Uri := 'file:///C:/Gibts/Nicht/Demo.pas';
  mCase.Params := '{"textDocument":{"uri":"' + mCase.Uri + '"}}';
  mCase.ExceptionClass := 'ECrashTest';
  Result := TPath.Combine(FFolder, TCrashCases.cRequestName);
  TFile.WriteAllText(Result, TCrashCases.RequestJson(mCase), TEncoding.UTF8);
end;

function TReplayPlayerProviderTests.Play(const AFileName: string; AFails: Boolean): TReplayResult;
var
  mLogger: ILogger;
  mPlayer: IReplayPlayer;
begin
  mLogger := TLogger.Create;
  mPlayer := TReplayPlayerProvider.Create(mLogger, IdleServer(), NewTransport(AFails));
  Result := mPlayer.Run(AFileName, TReplayPlace.Isolated);
end;

procedure TReplayPlayerProviderTests.UnreadableFileGivesExitCode2;
var
  mResult: TReplayResult;
begin
  mResult := Play(TPath.Combine(FFolder, 'gibts-nicht.json'), False);
  Assert.AreEqual<TReplayOutcome>(TReplayOutcome.Unreadable, mResult.Outcome);
  Assert.AreEqual(2, mResult.ExitCode);
  Assert.IsTrue(mResult.Text.Contains(mResult.Detail), mResult.Text);
end;

procedure TReplayPlayerProviderTests.SameExceptionGivesExitCode1;
var
  mResult: TReplayResult;
begin
  mResult := Play(WriteCase, True);
  Assert.AreEqual<TReplayOutcome>(TReplayOutcome.Reproduced, mResult.Outcome, mResult.Text);
  Assert.AreEqual(1, mResult.ExitCode);
  Assert.IsTrue(mResult.Text.Contains('ECrashTest: wieder'), mResult.Text);
end;

procedure TReplayPlayerProviderTests.MissingAnswerGivesExitCode0;
var
  mResult: TReplayResult;
begin
  mResult := Play(WriteCase, False);
  Assert.AreEqual<TReplayOutcome>(TReplayOutcome.NotReproduced, mResult.Outcome, mResult.Text);
  Assert.AreEqual(0, mResult.ExitCode);
end;

initialization
  TDUnitX.RegisterTestFixture(TReplayPlayerProviderTests);

end.
