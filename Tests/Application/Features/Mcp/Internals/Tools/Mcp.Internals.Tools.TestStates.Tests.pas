/// <summary>Tests für Probe, Abbruch und geschätzte Dauer je Werkzeugaufruf (#3932).</summary>
unit Mcp.Internals.Tools.TestStates.Tests;

interface

uses
  DUnitX.TestFramework,
  Mcp.Contract.TestStates,
  Mcp.Internals.Server,
  Mcp.Internals.Tools.Context;

type
  /// <summary>Tests von TMcpTestStateCalls mit einem Testprojekt im temporären Ordner.</summary>
  [TestFixture]
  TMcpTestStateCallsTests = class
  private
    /// <summary>Arbeitsordner.</summary>
    FFolder: string;
    /// <summary>Bericht des nachgestellten Testprogramms.</summary>
    FReport: string;
    /// <summary>Projekte, die der nachgestellte Kommandozeilen-Compiler gebaut hat.</summary>
    FBuilt: TArray<string>;
    /// <summary>Server des Aufrufs; über ihn geht der Fortschritt.</summary>
    FServer: TMcpServer;
    /// <summary>Kontext mit nachgestelltem Compiler und Testprogramm.</summary>
    function Context: TMcpToolContext;
  public
    /// <summary>Ordner mit dem Testprojekt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Entfernt den Ordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Probe baut das Testprojekt des Arbeitsordners in der Arbeitskopie und lässt die Tests laufen.
    /// </summary>
    [Test]
    procedure ProbeBuildsTestProjectOfFolder;
    /// <summary>Ohne Testprojekt: Fehler; mit dryRun kein Fehler und keine Probe.</summary>
    [Test]
    procedure MissingProjectFailsUnlessDryRun;
    /// <summary>Abbruch der laufenden Anfrage kommt an; außerhalb einer Anfrage kein Abbruch.</summary>
    [Test]
    procedure CancelledFollowsRequest;
    /// <summary>Dauer nur aus einem gelungenen Bau desselben Projekts, aufgerundet auf Sekunden.</summary>
    [Test]
    procedure StepSecondsFromLastBuild;
    /// <summary>Die Zustimmung zum Öffnen wird je Suche einmal geholt, auch eine Ablehnung.</summary>
    [Test]
    procedure AskOnceKeepsAnswer;
    /// <summary>Die IDE baut gerade: erneut versuchen, bis sie übernimmt.</summary>
    [Test]
    procedure BusyIdeIsAskedAgain;
    /// <summary>Ohne Geduld kommt der Grund sofort; andere Fehler nie erneut.</summary>
    [Test]
    procedure WithoutPatienceBusyIdeFails;
    /// <summary>Abbruch beim Warten auf die IDE: kein Fehler, kein Erfolg.</summary>
    [Test]
    procedure CancelStopsWaitingForIde;
    /// <summary>Tests als Liste oder als einzelner Text, ohne Leerraum und leere Einträge.</summary>
    [Test]
    [TestCase('Liste', '{"test":[" U.F.M ";"";"U.F.N"]}|U.F.M;U.F.N', '|')]
    [TestCase('Einzeln', '{"test":" U.F.M "}|U.F.M', '|')]
    procedure TestsOfTakesListAndText(const AArguments, AExpected: string);
    /// <summary>Ohne Test: Fehler mit dem Namen des Arguments.</summary>
    [Test]
    [TestCase('Fehlt', '{}')]
    [TestCase('Leer', '{"test":"  "}')]
    procedure TestsOfNeedsTest(const AArguments: string);
    /// <summary>Anzahl aus dem Aufruf, sonst die Vorgabe; beide Grenzen gehören dazu.</summary>
    [Test]
    [TestCase('Vorgabe', '{},30')]
    [TestCase('Unten', '{"maxRuns":1},1')]
    [TestCase('Oben', '{"maxRuns":100},100')]
    procedure CountOfTakesValueOrDefault(const AArguments: string; AExpected: Integer);
    /// <summary>Außerhalb der Grenzen: Fehler mit Namen und Grenzen.</summary>
    [Test]
    [TestCase('Darunter', '{"maxRuns":0}')]
    [TestCase('Darueber', '{"maxRuns":101}')]
    procedure CountOfRejectsOutside(const AArguments: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Tests.FakeTestProgram,
  Atlas.Tests.FakeTestProject,
  Atlas.Tests.TempFolder,
  Atlas.Text.Json,
  Mcp.Internals.IdeBuilds,
  Mcp.Internals.IdeConnection,
  Mcp.Internals.Tools.TestStates,
  Mcp.Contract.Errors;

const
  /// <summary>Geduld, die kein Test ausschöpft.</summary>
  cPatienceMs = 60000;

type
  /// <summary>Kommandozeilen-Compiler, der jeden Bau meldet und die EXE anlegt.</summary>
  TFakeCommandLine = class(TInterfacedObject, IMcpCommandLineBuilds)
  private
    /// <summary>Bekommt das Projekt jedes Baus.</summary>
    FOnBuild: TProc<string>;
  public
    /// <summary>AOnBuild bekommt die Projektdatei jedes Baus.</summary>
    constructor Create(const AOnBuild: TProc<string>);
    /// <summary>Meldet den Bau und legt die EXE im Ausgabeordner an.</summary>
    function Build(const ARequest: TMcpCommandLineBuildRequest): TMcpCommandLineBuild;
  end;

  /// <summary>Token, das von außen abgebrochen wird.</summary>
  TFakeToken = class(TInterfacedObject, IJsonRpcCancellationToken)
  private
    /// <summary>Abgebrochen?</summary>
    FCancelled: Boolean;
  public
    /// <summary>Bricht ab.</summary>
    procedure Cancel;
    /// <summary>Abgebrochen?</summary>
    function IsCancellationRequested: Boolean;
    /// <summary>Löst nach dem Abbruch EAbort aus.</summary>
    procedure ThrowIfCancellationRequested;
  end;

constructor TFakeCommandLine.Create(const AOnBuild: TProc<string>);
begin
  inherited Create;
  FOnBuild := AOnBuild;
end;

function TFakeCommandLine.Build(const ARequest: TMcpCommandLineBuildRequest): TMcpCommandLineBuild;
begin
  FOnBuild(ARequest.Project);
  ForceDirectories(ARequest.OutputDir);
  TFile.WriteAllText(TPath.Combine(ARequest.OutputDir, 'Pruefung.exe'), '');
  Result := Default(TMcpCommandLineBuild);
  Result.Usable := True;
  Result.Success := True;
end;

procedure TFakeToken.Cancel;
begin
  FCancelled := True;
end;

function TFakeToken.IsCancellationRequested: Boolean;
begin
  Result := FCancelled;
end;

procedure TFakeToken.ThrowIfCancellationRequested;
begin
  if FCancelled then
  begin
    Abort;
  end;
end;

/// <summary>Abbruchwunsch eines Tokens, das nie abgebrochen wird.</summary>
function NeverCancelled: TFunc<Boolean>;
var
  mToken: IJsonRpcCancellationToken;
begin
  mToken := TFakeToken.Create;
  Result :=
    function: Boolean
    begin
      Result := mToken.IsCancellationRequested;
    end;
end;

/// <summary>Gelungener Bau von AProject in ADurationMs.</summary>
function BuildOf(const AProject: string; ADurationMs: Int64): TIdeBuild;
begin
  Result := Default(TIdeBuild);
  Result.Project := AProject;
  Result.Kind := 'make';
  Result.Success := True;
  Result.DurationMs := ADurationMs;
end;

{ TMcpTestStateCallsTests }

procedure TMcpTestStateCallsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-calls-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TFakeTestProject.Write(TPath.Combine(FFolder, 'repo'), TFakeTestProject.cExeOutput);
  TFakeTestProject.Write(TPath.Combine(FFolder, 'copy'), TFakeTestProject.cExeOutput);
  FReport := TFakeTestProgram.Report([], ['Rot'], []);
  FBuilt := nil;
  FServer := TMcpServer.Create('Atlas', '1');
end;

procedure TMcpTestStateCallsTests.TearDown;
begin
  FreeAndNil(FServer);
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FReport := '';
  FBuilt := nil;
end;

function TMcpTestStateCallsTests.Context: TMcpToolContext;
begin
  Result := Default(TMcpToolContext);
  Result.Server := FServer;
  Result.Root := TPath.Combine(FFolder, 'repo');
  Result.Adapters.NewProcess :=
    function: ICompilerProcess
    begin
      Result := TFakeTestProgram.Create(FReport);
    end;
  Result.Adapters.CommandLineBuilds := TFakeCommandLine.Create(
    procedure(AProject: string)
    begin
      FBuilt := FBuilt + [AProject];
    end);
end;

procedure TMcpTestStateCallsTests.ProbeBuildsTestProjectOfFolder;
var
  mCall: TMcpTestStateCall;
  mState: TMcpTestState;
  mDetail: string;
begin
  mCall := TMcpTestStateCalls.Make(Context, '', False);
  mState.Folder := TPath.Combine(FFolder, 'copy');
  mState.Origin := TPath.Combine(FFolder, 'repo');
  mState.Tests := ['U.TFix.Rot'];
  Assert.AreEqual(Ord(TMcpTestOutcome.Red), Ord(mCall.Probe(mState, mDetail)), mDetail);
  Assert.AreEqual(1, Integer(Length(FBuilt)));
  Assert.AreEqual(TPath.Combine(mState.Folder, TFakeTestProject.cProject.Replace('/', PathDelim)), FBuilt[0]);
end;

procedure TMcpTestStateCallsTests.MissingProjectFailsUnlessDryRun;
var
  mCall: TMcpTestStateCall;
begin
  mCall := TMcpTestStateCalls.Make(Context, 'Fehlt', True);
  Assert.IsFalse(Assigned(mCall.Probe));
  Assert.AreEqual(0, mCall.StepSeconds);
  Assert.WillRaise(
    procedure
    begin
      TMcpTestStateCalls.Make(Context, 'Fehlt', False);
    end, EMcpToolError);
end;

procedure TMcpTestStateCallsTests.CancelledFollowsRequest;
var
  mToken: TFakeToken;
  mKeep: IJsonRpcCancellationToken;
  mPrevious: Pointer;
  mCall: TMcpTestStateCall;
begin
  Assert.IsFalse(TMcpTestStateCalls.Make(Context, '', True).Cancelled());
  mToken := TFakeToken.Create;
  mKeep := mToken;
  mPrevious := TJsonRpcCurrentRequest.Enter(mKeep);
  try
    mCall := TMcpTestStateCalls.Make(Context, '', True);
  finally
    TJsonRpcCurrentRequest.Leave(mPrevious);
  end;
  Assert.IsFalse(mCall.Cancelled());
  mToken.Cancel;
  Assert.IsTrue(mCall.Cancelled());
end;

procedure TMcpTestStateCallsTests.StepSecondsFromLastBuild;
const
  /// <summary>Testprojekt.</summary>
  cProject = 'C:\P\Tests.dproj';
  /// <summary>Dauer des letzten Baus.</summary>
  cDurationMs = 41200;
  /// <summary>Dieselbe Dauer, aufgerundet.</summary>
  cSeconds = 42;
var
  mBuild: TIdeBuild;
begin
  mBuild := BuildOf(cProject, cDurationMs);
  Assert.AreEqual(cSeconds, TMcpTestStateCalls.StepSecondsOf(mBuild, cProject));
  Assert.AreEqual(0, TMcpTestStateCalls.StepSecondsOf(mBuild, 'C:\P\Andere.dproj'));
  mBuild.Kind := 'check';
  Assert.AreEqual(0, TMcpTestStateCalls.StepSecondsOf(mBuild, cProject));
  mBuild := BuildOf(cProject, cDurationMs);
  mBuild.Success := False;
  Assert.AreEqual(0, TMcpTestStateCalls.StepSecondsOf(mBuild, cProject));
end;

procedure TMcpTestStateCallsTests.AskOnceKeepsAnswer;
var
  mAsk: TMcpMayOpenFunc;
  mAsked: Integer;
  mReason: string;
begin
  mAsked := 0;
  mAsk := TMcpTestStateCalls.AskOnce(
    function(const AProjectFile: string; out AReason: string): Boolean
    begin
      Inc(mAsked);
      AReason := 'nein: ' + AProjectFile;
      Result := False;
    end);
  Assert.IsFalse(mAsk('A.dproj', mReason));
  mReason := '';
  Assert.IsFalse(mAsk('A.dproj', mReason));
  Assert.AreEqual('nein: A.dproj', mReason);
  Assert.AreEqual(1, mAsked);
end;

procedure TMcpTestStateCallsTests.BusyIdeIsAskedAgain;
const
  /// <summary>So oft ist die IDE beschäftigt.</summary>
  cBusyTimes = 2;
var
  mTries: Integer;
  mBuild: TIdeBuild;
begin
  mTries := 0;
  mBuild := TMcpTestStateCalls.BuildPatiently(
    function: TIdeBuild
    begin
      Inc(mTries);
      if mTries <= cBusyTimes then
      begin
        raise EMcpIdeBusy.Create('baut gerade');
      end;
      Result := BuildOf('A.dproj', 1);
    end, NeverCancelled(), cPatienceMs);
  Assert.IsTrue(mBuild.Success);
  Assert.AreEqual(cBusyTimes + 1, mTries);
end;

procedure TMcpTestStateCallsTests.TestsOfTakesListAndText(const AArguments, AExpected: string);
var
  mArguments: TJSONObject;
begin
  // „;“ statt „,“ in der Liste: DUnitX trennt die Werte eines Testfalls am ersten Trennzeichen.
  mArguments := TJsonRead.ParseObject(AArguments.Replace(';', ','));
  try
    Assert.AreEqual(AExpected, string.Join(';', TMcpTestStateCalls.TestsOf(mArguments, 'test')));
  finally
    mArguments.Free;
  end;
end;

procedure TMcpTestStateCallsTests.TestsOfNeedsTest(const AArguments: string);
var
  mArguments: TJSONObject;
begin
  mArguments := TJsonRead.ParseObject(AArguments);
  try
    Assert.WillRaiseWithMessage(
      procedure
      begin
        TMcpTestStateCalls.TestsOf(mArguments, 'test');
      end, EMcpToolError, TRequestTexts.Missing(['test']));
  finally
    mArguments.Free;
  end;
end;

procedure TMcpTestStateCallsTests.CountOfTakesValueOrDefault(const AArguments: string; AExpected: Integer);
const
  /// <summary>Vorgabe.</summary>
  cDefault = 30;
  /// <summary>Größter Wert.</summary>
  cMax = 100;
var
  mArguments: TJSONObject;
begin
  mArguments := TJsonRead.ParseObject(AArguments);
  try
    Assert.AreEqual(AExpected, TMcpTestStateCalls.CountOf(mArguments, 'maxRuns', cDefault, cMax));
  finally
    mArguments.Free;
  end;
end;

procedure TMcpTestStateCallsTests.CountOfRejectsOutside(const AArguments: string);
const
  /// <summary>Größter Wert.</summary>
  cMax = 100;
var
  mArguments: TJSONObject;
begin
  mArguments := TJsonRead.ParseObject(AArguments);
  try
    Assert.WillRaiseWithMessage(
      procedure
      begin
        TMcpTestStateCalls.CountOf(mArguments, 'maxRuns', cMax, cMax);
      end, EMcpToolError, '"maxRuns" muss eine Zahl von 1 bis 100 sein');
  finally
    mArguments.Free;
  end;
end;

procedure TMcpTestStateCallsTests.WithoutPatienceBusyIdeFails;
var
  mTries: Integer;
begin
  mTries := 0;
  Assert.WillRaise(
    procedure
    begin
      TMcpTestStateCalls.BuildPatiently(
        function: TIdeBuild
        begin
          Inc(mTries);
          raise EMcpIdeBusy.Create('baut gerade');
        end, NeverCancelled(), 0);
    end, EMcpIdeBusy);
  Assert.WillRaise(
    procedure
    begin
      TMcpTestStateCalls.BuildPatiently(
        function: TIdeBuild
        begin
          Inc(mTries);
          raise EMcpToolError.Create('abgelehnt');
        end, NeverCancelled(), cPatienceMs);
    end, EMcpToolError);
  Assert.AreEqual(2, mTries, 'je ein Versuch');
end;

procedure TMcpTestStateCallsTests.CancelStopsWaitingForIde;
var
  mTries: Integer;
  mBuild: TIdeBuild;
begin
  mTries := 0;
  mBuild := TMcpTestStateCalls.BuildPatiently(
    function: TIdeBuild
    begin
      Inc(mTries);
      raise EMcpIdeBusy.Create('baut gerade');
    end,
    function: Boolean
    begin
      Result := mTries > 0;
    end, cPatienceMs);
  Assert.IsFalse(mBuild.Success);
  Assert.AreEqual(1, mTries);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTestStateCallsTests);

end.
