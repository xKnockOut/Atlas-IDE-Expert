unit Atlas.IDE.BuildPipeline.Pipeline.Delivery.Tests;

// Tests für die Prüfung von SDK und Bereitstellung vor dem Bauen (#2659) mit gefälschten Angaben, ohne IDE und
// Server: welche Plattformen ein SDK brauchen, die Befunde zum SDK, der Abgleich von Bibliotheken und Pflichtdateien
// mit der Bereitstellung und dem Ordner neben der EXE, die Entscheidung warn/block mit einmaligem Übersteuern und
// der Ablauf über die Compile-Ereignisse (#527).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryTests = class
  public
    [Test]
    procedure OnlyPlatformsOutsideWindowsNeedASdk;
    [Test]
    procedure SettingsOfTheTwoSteps;
    [Test]
    procedure MissingSdkIsReported;
    [Test]
    procedure SdkNotAssignedAndMissingPaths;
    [Test]
    procedure UnknownSdkOrWindowsGivesNoFinding;
    [Test]
    procedure DeployedFilesMatchByFileName;
    [Test]
    procedure FilesMissingInTheDeploymentAreReportedWithTheirPlace;
    [Test]
    procedure EachMissingFileIsReportedOnce;
    [Test]
    procedure FilesNextToTheExe;
    [Test]
    procedure WithoutFolderOrListNothingIsReported;
    [Test]
    procedure FindingsKeyIsStable;
  end;

  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryParticipantTests = class
  public
    [Test]
    procedure BlockCancelsTheBuildAndWarnOnlyReports;
    [Test]
    procedure DisabledBackgroundAndOtherKindsAreSkipped;
    [Test]
    procedure WindowsHasNoSdkStepAndNoStepBeforeTheBuild;
    [Test]
    procedure UnreadableInputGivesNoStep;
    [Test]
    procedure StepsOfPassedCancelledAndSkippedRuns;
    [Test]
    procedure SecondBuildWithinTenSecondsRunsWithoutOverrideDialog;
    [Test]
    procedure OverrideOfferedAsksAfterTheCancelAndNeverForJobs;
    [Test]
    procedure GrantLetsExactlyOneBuildRun;
    [Test]
    procedure WindowsFilesAreCheckedAfterASuccessfulBuild;
    [Test]
    procedure FailedBuildIsNotCheckedAfterwards;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Delivery;

const
  cProject = 'C:\P\Kasse.dproj';

function Linux64Sdk(APresent, AAssigned: Boolean): TAtlasDeliverySdk;
begin
  Result := Default(TAtlasDeliverySdk);
  Result.Needed := True;
  Result.Known := True;
  Result.Profile := 'ubuntu-build';
  Result.Present := APresent;
  Result.Assigned := AAssigned;
end;

function SdkInput(const APlatform: string; const ASdk: TAtlasDeliverySdk): TAtlasDeliveryInput;
begin
  Result := Default(TAtlasDeliveryInput);
  Result.Project := cProject;
  Result.Configuration := 'Release';
  Result.Platform := APlatform;
  Result.Sdk := ASdk;
end;

function LibraryFile(const AName: string; AOrigin: TAtlasDeliveryOrigin; const AFileName: string;
  ALine: Integer): TAtlasDeliveryFile;
begin
  Result := Default(TAtlasDeliveryFile);
  Result.Name := AName;
  Result.Origin := AOrigin;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function FilesInput(const APlatform: string; const AFiles: TAtlasDeliveryFiles): TAtlasDeliveryInput;
begin
  Result := Default(TAtlasDeliveryInput);
  Result.Project := cProject;
  Result.Configuration := 'Release';
  Result.Platform := APlatform;
  Result.Files := AFiles;
end;

function Project(const APlatform: string; AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProject;
  Result.Kind := AKind;
  Result.Configuration := 'Release';
  Result.Platform := APlatform;
end;

{ TAtlasDeliveryTests }

procedure TAtlasDeliveryTests.OnlyPlatformsOutsideWindowsNeedASdk;
begin
  Assert.IsFalse(TAtlasDelivery.NeedsSdk('Win32'));
  Assert.IsFalse(TAtlasDelivery.NeedsSdk('Win64'));
  Assert.IsFalse(TAtlasDelivery.NeedsSdk(''));
  Assert.IsTrue(TAtlasDelivery.NeedsSdk('Linux64'));
  Assert.IsTrue(TAtlasDelivery.NeedsSdk('OSXARM64'));
  Assert.IsTrue(TAtlasDelivery.NeedsSdk('Android64'));
  Assert.IsTrue(TAtlasDelivery.NeedsSdk('iOSDevice64'));
  Assert.IsTrue(TAtlasDelivery.RunsAfter(TAtlasDeliveryPart.Files, 'Win64'));
  Assert.IsFalse(TAtlasDelivery.RunsAfter(TAtlasDeliveryPart.Sdk, 'Win64'));
  Assert.IsFalse(TAtlasDelivery.RunsAfter(TAtlasDeliveryPart.Files, 'Linux64'));
end;

procedure TAtlasDeliveryTests.SettingsOfTheTwoSteps;
var
  mSdk, mFiles: TAtlasDeliverySettings;
  mLevel: TAtlasGateLevel;
begin
  mLevel := TAtlasGateBranches.Resolve(nil, '', TAtlasBuildGate.Block);
  mSdk := TAtlasDeliverySettings.ForSdk(True, mLevel, True);
  Assert.IsTrue(mSdk.Enabled);
  Assert.IsTrue(mSdk.Gate = TAtlasBuildGate.Block);
  Assert.IsTrue(mSdk.OverrideOffered);
  Assert.IsFalse(TAtlasDeliverySettings.ForSdk(False, mLevel, True).Enabled, 'sdkCheck aus: kein Schritt');
  mFiles := TAtlasDeliverySettings.ForFiles('warn', False);
  Assert.IsTrue(mFiles.Enabled);
  Assert.IsTrue(mFiles.Gate = TAtlasBuildGate.Warn);
  Assert.IsFalse(mFiles.Level.ByBranch, 'deploymentCheck kennt keine Zuordnung nach Branch');
  Assert.IsFalse(TAtlasDeliverySettings.ForFiles('off', False).Enabled, 'off: kein Schritt');
  Assert.IsTrue(TAtlasDeliverySettings.ForFiles('block', False).Gate = TAtlasBuildGate.Block);
  Assert.IsFalse(TAtlasDeliverySettings.ForFiles('unsinn', False).Enabled, 'Unbekanntes gilt wie off');
end;

procedure TAtlasDeliveryTests.MissingSdkIsReported;
var
  mFindings: TAtlasDeliveryFindings;
begin
  mFindings := TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', Linux64Sdk(False, False)));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.SdkMissing);
  Assert.AreEqual('delivery-sdk', mFindings[0].Rule);
  Assert.AreEqual('Linux64', mFindings[0].Platform);
  Assert.AreEqual('', mFindings[0].Value);
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', Linux64Sdk(True, True))))),
    'SDK da und zugeordnet: kein Befund');
end;

procedure TAtlasDeliveryTests.SdkNotAssignedAndMissingPaths;
var
  mSdk: TAtlasDeliverySdk;
  mFindings: TAtlasDeliveryFindings;
begin
  mFindings := TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', Linux64Sdk(True, False)));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.SdkNotAssigned);
  Assert.AreEqual('', mFindings[0].Value);
  mSdk := Linux64Sdk(True, True);
  mSdk.MissingPaths := ['C:\SDK\ubuntu\usr\lib', 'C:\SDK\ubuntu\lib'];
  mFindings := TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', mSdk));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.SdkPathMissing);
  Assert.AreEqual('C:\SDK\ubuntu\lib', mFindings[1].Value);
  Assert.AreEqual('ubuntu-build', mFindings[1].Profile, 'das SDK-Profil, zu dem der Pfad gehört');
end;

procedure TAtlasDeliveryTests.UnknownSdkOrWindowsGivesNoFinding;
var
  mSdk: TAtlasDeliverySdk;
begin
  mSdk := Linux64Sdk(False, False);
  mSdk.Known := False;
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateSdk(SdkInput('Linux64', mSdk)))),
    'die IDE weiß nichts (Starter-Edition): nicht raten');
  mSdk := Linux64Sdk(False, False);
  mSdk.Needed := False;
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateSdk(SdkInput('Win64', mSdk)))),
    'Windows braucht kein SDK');
end;

procedure TAtlasDeliveryTests.DeployedFilesMatchByFileName;
begin
  Assert.IsTrue(TAtlasDelivery.IsDeployed('sqlite3.dll', ['..\lib\SQLite3.DLL']));
  Assert.IsTrue(TAtlasDelivery.IsDeployed('sqlite3', ['libs/sqlite3.dll']), 'Name ohne Endung');
  Assert.IsTrue(TAtlasDelivery.IsDeployed('libfoo.so', ['out/libfoo.so.1']), 'Versionsendung');
  Assert.IsTrue(TAtlasDelivery.IsDeployed('config\app.ini', ['x\app.ini']), 'Pflichtdatei mit Pfad: nur der Name');
  Assert.IsFalse(TAtlasDelivery.IsDeployed('sqlite3.dll', ['libpq.dll']));
  Assert.IsFalse(TAtlasDelivery.IsDeployed('sqlite3.dll', nil));
end;

procedure TAtlasDeliveryTests.FilesMissingInTheDeploymentAreReportedWithTheirPlace;
var
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
begin
  mInput := FilesInput('Linux64', [LibraryFile('libsqlite3.so', TAtlasDeliveryOrigin.External, 'C:\P\Kasse.Db.Lite.pas', 14),
    LibraryFile('libssl.so', TAtlasDeliveryOrigin.Load, 'C:\P\Kasse.Net.pas', 8)]);
  mInput.HasDeployment := True;
  mInput.Deployed := ['libs/libssl.so.3'];
  mFindings := TAtlasDelivery.EvaluateFiles(mInput, nil);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.NotDeployed);
  Assert.AreEqual('delivery-files', mFindings[0].Rule);
  Assert.AreEqual('libsqlite3.so', mFindings[0].Value);
  Assert.IsTrue(mFindings[0].Origin = TAtlasDeliveryOrigin.External);
  Assert.AreEqual('C:\P\Kasse.Db.Lite.pas', mFindings[0].FileName);
  Assert.AreEqual(14, mFindings[0].Line);
  Assert.AreEqual('', mFindings[0].Folder);
end;

procedure TAtlasDeliveryTests.EachMissingFileIsReportedOnce;
var
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
begin
  mInput := FilesInput('Linux64', [LibraryFile('libpq.so', TAtlasDeliveryOrigin.Driver, 'C:\P\A.pas', 3),
    LibraryFile('LIBPQ.so.5', TAtlasDeliveryOrigin.Load, 'C:\P\B.pas', 9), LibraryFile('', TAtlasDeliveryOrigin.Load, '', 0)]);
  mInput.HasDeployment := True;
  mFindings := TAtlasDelivery.EvaluateFiles(mInput, nil);
  Assert.AreEqual(1, Integer(Length(mFindings)), 'dieselbe Datei in zwei Units: einmal, ohne Namen: gar nicht');
  Assert.AreEqual('C:\P\A.pas', mFindings[0].FileName, 'die erste Fundstelle');
end;

procedure TAtlasDeliveryTests.FilesNextToTheExe;
var
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
  mAsked: string;
begin
  mInput := FilesInput('Win64', [LibraryFile('sqlite3', TAtlasDeliveryOrigin.External, 'C:\P\Lite.pas', 14),
    LibraryFile('libcrypto-3.dll', TAtlasDeliveryOrigin.Load, 'C:\P\Net.pas', 20),
    LibraryFile('config/app.ini', TAtlasDeliveryOrigin.Required, '', 0)]);
  mInput.OutputFolder := 'C:\P\Win64\Release\';
  mFindings := TAtlasDelivery.EvaluateFiles(mInput,
    function(const APath: string): Boolean
    begin
      mAsked := mAsked + APath + ';';
      Result := SameText(APath, 'C:\P\Win64\Release\sqlite3.dll') or SameText(APath, 'C:\P\Win64\Release\config\app.ini');
    end);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.NotInOutput);
  Assert.AreEqual('libcrypto-3.dll', mFindings[0].Value);
  Assert.AreEqual('C:\P\Win64\Release\', mFindings[0].Folder);
  Assert.IsTrue(mAsked.Contains('C:\P\Win64\Release\sqlite3;'), 'zuerst der Name, wie er dasteht');
  Assert.IsTrue(mAsked.Contains('C:\P\Win64\Release\config\app.ini;'), '/ wird zu \');
end;

procedure TAtlasDeliveryTests.WithoutFolderOrListNothingIsReported;
var
  mInput: TAtlasDeliveryInput;
begin
  mInput := FilesInput('Win64', [LibraryFile('sqlite3.dll', TAtlasDeliveryOrigin.External, 'C:\P\Lite.pas', 14)]);
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateFiles(mInput,
    function(const APath: string): Boolean
    begin
      Result := False;
    end))), 'ohne Ordner nicht bestimmbar');
  mInput.OutputFolder := 'C:\P\Win64\Release';
  Assert.AreEqual(0, Integer(Length(TAtlasDelivery.EvaluateFiles(mInput, nil))), 'ohne Dateisystem nicht bestimmbar');
end;

procedure TAtlasDeliveryTests.FindingsKeyIsStable;
var
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
begin
  mInput := SdkInput('Linux64', Linux64Sdk(False, False));
  mFindings := TAtlasDelivery.EvaluateSdk(mInput);
  Assert.AreEqual(TAtlasDelivery.FindingsKey(TAtlasDeliveryPart.Sdk, mInput, mFindings),
    TAtlasDelivery.FindingsKey(TAtlasDeliveryPart.Sdk, mInput, TAtlasDelivery.EvaluateSdk(mInput)));
  Assert.AreNotEqual(TAtlasDelivery.FindingsKey(TAtlasDeliveryPart.Sdk, mInput, mFindings),
    TAtlasDelivery.FindingsKey(TAtlasDeliveryPart.Files, mInput, mFindings), 'je Schritt ein anderer Schlüssel');
end;

{ Ablauf über die Compile-Ereignisse }

type
  /// <summary>Bricht jeden Build ab, bevor der Teilnehmer an die Reihe kommt (er läuft dann nicht).</summary>
  TCancelEverything = class(TAtlasCompileParticipant)
  public
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
  end;

  TDeliveryRun = class
  public
    Part: TAtlasDeliveryPart;
    CancelFirst: Boolean;
    Sdk: TAtlasDeliverySdk;
    Files: TAtlasDeliveryFiles;
    Deployed: TArray<string>;
    HasDeployment: Boolean;
    Gate: TAtlasBuildGate;
    Enabled: Boolean;
    Readable: Boolean;
    OverrideOffered: Boolean;
    OutputFolder: string;
    ExistingFiles: string;
    Clock: Int64;
    Reported: string;
    ReportAsking: string;
    Asked: string;
    Steps: string;
    Added: string;
    Grants: TAtlasGateOverrideGrants;
    constructor Create(APart: TAtlasDeliveryPart);
    destructor Destroy; override;
    function Make: TAtlasCompileEvents;
    function SettingsOf: TAtlasDeliverySettings;
    function InputOf(const AProject: TAtlasCompileProject; out AInput: TAtlasDeliveryInput): Boolean;
    function ReportOf(const AInfo: TAtlasDeliveryRunInfo; AAsking: Boolean): string;
    function StepOf(const AInfo: TAtlasDeliveryRunInfo; ARan: Boolean): TAtlasBuildStep;
    procedure Ask(const AAsk: TAtlasGateOverrideAsk);
  end;

const
  cOutcomeNames: array[TAtlasDeliveryOutcome] of string = ('passed', 'reported', 'blocked', 'overridden');

function TCancelEverything.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  AReason := 'abgebrochen';
  Result := True;
end;

constructor TDeliveryRun.Create(APart: TAtlasDeliveryPart);
begin
  inherited Create;
  Part := APart;
  Enabled := True;
  Readable := True;
  Gate := TAtlasBuildGate.Warn;
  Sdk := Linux64Sdk(False, False);
  Grants := TAtlasGateOverrideGrants.Create(
    function: Int64
    begin
      Result := Clock;
    end);
end;

destructor TDeliveryRun.Destroy;
begin
  Grants.Free;
  inherited;
end;

function TDeliveryRun.Make: TAtlasCompileEvents;
var
  mParticipant: TAtlasDeliveryParticipant;
begin
  Result := TAtlasCompileEvents.Create(
    function: Int64
    begin
      Result := Clock;
    end);
  mParticipant := TAtlasDeliveryParticipant.Create(Part,
    function(const AProject: TAtlasCompileProject): TAtlasDeliverySettings
    begin
      Result := SettingsOf;
    end,
    function(const AProject: TAtlasCompileProject; APart: TAtlasDeliveryPart; out AInput: TAtlasDeliveryInput): Boolean
    begin
      Result := InputOf(AProject, AInput);
    end,
    function(const AProject: TAtlasCompileProject; const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel;
      AAsking: Boolean): string
    begin
      Result := ReportOf(AInfo, AAsking);
    end,
    function(const APath: string): Boolean
    begin
      Result := Pos(';' + UpperCase(APath) + ';', ';' + UpperCase(ExistingFiles) + ';') > 0;
    end,
    function: Int64
    begin
      Result := Clock;
    end);
  mParticipant.OnStep :=
    function(const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel; ARan: Boolean): TAtlasBuildStep
    begin
      Result := StepOf(AInfo, ARan);
    end;
  mParticipant.OnAddStep :=
    procedure(const AProject: TAtlasCompileProject; const AStep: TAtlasBuildStep)
    begin
      Added := Added + AStep.Text + ' ';
    end;
  mParticipant.Grants := Grants;
  mParticipant.OnBlocked :=
    procedure(const AAsk: TAtlasGateOverrideAsk)
    begin
      Ask(AAsk);
    end;
  if CancelFirst then
  begin
    Result.Add(TCancelEverything.Create);
  end;
  Result.Add(mParticipant);
end;

function TDeliveryRun.SettingsOf: TAtlasDeliverySettings;
begin
  Result := TAtlasDeliverySettings.ForSdk(Enabled, TAtlasGateBranches.Resolve(nil, '', Gate), OverrideOffered);
end;

function TDeliveryRun.InputOf(const AProject: TAtlasCompileProject; out AInput: TAtlasDeliveryInput): Boolean;
begin
  Result := Readable;
  AInput := Default(TAtlasDeliveryInput);
  AInput.Project := AProject.FileName;
  AInput.Configuration := AProject.Configuration;
  AInput.Platform := AProject.Platform;
  AInput.Sdk := Sdk;
  AInput.Files := Files;
  AInput.HasDeployment := HasDeployment;
  AInput.Deployed := Deployed;
  AInput.OutputFolder := OutputFolder;
end;

function TDeliveryRun.ReportOf(const AInfo: TAtlasDeliveryRunInfo; AAsking: Boolean): string;
const
  cAsking: array[Boolean] of string = ('N', 'Y');
begin
  ReportAsking := ReportAsking + cAsking[AAsking];
  Reported := Reported + cOutcomeNames[AInfo.Outcome] + ':' + IntToStr(Length(AInfo.Findings)) + ' ';
  Result := '';
  if AInfo.Outcome = TAtlasDeliveryOutcome.Blocked then
  begin
    Result := Format('%d Befunde', [Length(AInfo.Findings)]);
  end;
end;

function TDeliveryRun.StepOf(const AInfo: TAtlasDeliveryRunInfo; ARan: Boolean): TAtlasBuildStep;
const
  cResults: array[Boolean] of TAtlasBuildStepResult = (TAtlasBuildStepResult.Passed, TAtlasBuildStepResult.Cancelled);
begin
  Steps := Steps + Format('%s/%d/%s ', [cOutcomeNames[AInfo.Outcome], Length(AInfo.Findings), BoolToStr(ARan, True)]);
  Result := TAtlasBuildStep.Make('delivery', 'Schritt', cResults[AInfo.Outcome = TAtlasDeliveryOutcome.Blocked],
    IntToStr(Length(AInfo.Findings)));
end;

procedure TDeliveryRun.Ask(const AAsk: TAtlasGateOverrideAsk);
var
  mKind: TAtlasProjectGateKind;
begin
  Asked := Asked + Format('%d %s', [AAsk.Count, BoolToStr(AAsk.Source = TAtlasGateOverrideSource.Delivery, True)]);
  for mKind in AAsk.Kinds do
  begin
    Asked := Asked + Format(' %s=%d', [mKind.Rule, mKind.Count]);
  end;
  Asked := Asked + ' | ';
end;

{ TAtlasDeliveryParticipantTests }

procedure TAtlasDeliveryParticipantTests.BlockCancelsTheBuildAndWarnOnlyReports;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'block: der Build startet nicht');
      Assert.AreEqual('Kasse.dproj: 1 Befunde', mReason);
      Assert.AreEqual('blocked:1 ', mRun.Reported);
      mRun.Reported := '';
      mRun.Gate := TAtlasBuildGate.Warn;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Make), False, mReason));
      mRun.Gate := TAtlasBuildGate.Off;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Make), False, mReason));
      Assert.AreEqual('reported:1 reported:1 ', mRun.Reported, 'warn und off melden nur');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.DisabledBackgroundAndOtherKindsAreSkipped;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mEvents := mRun.Make;
    try
      mRun.Enabled := False;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'sdkCheck aus: kein Schritt');
      mRun.Enabled := True;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Check), False, mReason),
        'Syntaxprüfung: keine Prüfung');
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Clean), False, mReason), 'Clean');
      mEvents.Background := True;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'Hintergrundprüfung (#548)');
      Assert.AreEqual('', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.WindowsHasNoSdkStepAndNoStepBeforeTheBuild;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Win64', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('', mRun.Steps, 'Windows: kein SDK-Schritt');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Files);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mRun.Files := [LibraryFile('sqlite3.dll', TAtlasDeliveryOrigin.External, 'C:\P\Lite.pas', 14)];
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Win64', TAtlasCompileKind.Build), False, mReason),
        'Windows prüft die Dateien erst nach dem Bauen');
      Assert.AreEqual('', mRun.Steps);
      Assert.AreEqual('', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.UnreadableInputGivesNoStep;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mRun.Readable := False;
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'nicht lesbar: der Build läuft (#493)');
      Assert.AreEqual('', mRun.Reported);
      Assert.AreEqual('', mRun.Steps);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.StepsOfPassedCancelledAndSkippedRuns;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Sdk := Linux64Sdk(True, True);
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('passed/0/True ', mRun.Steps, 'ohne Befund: ein Schritt „bestanden“');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('blocked/1/True ', mRun.Steps, 'block: der Schritt bricht ab');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.CancelFirst := True;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('passed/0/False ', mRun.Steps, 'ein Teilnehmer davor hat abgebrochen: nicht gelaufen');
      Assert.AreEqual('', mRun.Reported, 'und nichts geprüft');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.SecondBuildWithinTenSecondsRunsWithoutOverrideDialog;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason));
      mRun.Clock := 1000 + TAtlasGateRepeat.cRepeatMs;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'derselbe Befund binnen 10 s: bewusst übergangen');
      Assert.AreEqual('blocked:1 overridden:1 ', mRun.Reported);
      mRun.Clock := 2000 + TAtlasGateRepeat.cRepeatMs * 2;
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'nach der Frist wird wieder geprüft');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.OverrideOfferedAsksAfterTheCancelAndNeverForJobs;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mRun.OverrideOffered := True;
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('1 True delivery-sdk=1 | ', mRun.Asked, 'nach dem Abbruch gefragt, Quelle Delivery');
      Assert.AreEqual('Y', mRun.ReportAsking, 'die Meldung weiß, dass Atlas fragt');
      mRun.Clock := 1000 + TAtlasGateRepeat.cRepeatMs;
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'mit der Frage kein stilles Übergehen binnen 10 s');
      mRun.Asked := '';
      mEvents.RequestedBy := 'mcp';
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'Auftrag: Abbruch bleibt');
      Assert.AreEqual('', mRun.Asked, 'Aufträge ohne Benutzer bekommen keinen Dialog');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.GrantLetsExactlyOneBuildRun;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Sdk);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mRun.OverrideOffered := True;
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      mRun.Grants.Grant(cProject);
      Assert.IsFalse(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'mit Erlaubnis läuft der Build');
      Assert.AreEqual('overridden:1 ', mRun.Reported);
      mEvents.ProjectStarted(Project('Linux64', TAtlasCompileKind.Build));
      mEvents.ProjectFinished(cProject, True);
      Assert.IsFalse(mRun.Grants.Active(cProject), 'die Erlaubnis gilt nur für diesen Build');
      Assert.IsTrue(mEvents.BeforeCompile(Project('Linux64', TAtlasCompileKind.Build), False, mReason),
        'der nächste Build wird wieder geprüft');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.WindowsFilesAreCheckedAfterASuccessfulBuild;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Files);
  try
    mRun.Gate := TAtlasBuildGate.Block;
    mRun.Files := [LibraryFile('sqlite3.dll', TAtlasDeliveryOrigin.External, 'C:\P\Lite.pas', 14)];
    mRun.OutputFolder := 'C:\P\Win64\Release';
    mEvents := mRun.Make;
    try
      mEvents.ProjectStarted(Project('Win64', TAtlasCompileKind.Build));
      mEvents.ProjectFinished(cProject, True);
      Assert.AreEqual('reported:1 ', mRun.Reported, 'nach dem Bauen gibt es nichts mehr abzubrechen: nur Meldung');
      Assert.AreEqual('reported/1/True ', mRun.Steps);
      Assert.AreEqual('1 ', mRun.Added, 'der Schritt hängt am Ablauf des Builds');
      mRun.Reported := '';
      mRun.Added := '';
      mRun.ExistingFiles := 'C:\P\Win64\Release\sqlite3.dll';
      mEvents.ProjectStarted(Project('Win64', TAtlasCompileKind.Build));
      mEvents.ProjectFinished(cProject, True);
      Assert.AreEqual('', mRun.Reported, 'alles da: keine Meldung');
      Assert.AreEqual('0 ', mRun.Added, 'aber der Schritt „bestanden“');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasDeliveryParticipantTests.FailedBuildIsNotCheckedAfterwards;
var
  mRun: TDeliveryRun;
  mEvents: TAtlasCompileEvents;
begin
  mRun := TDeliveryRun.Create(TAtlasDeliveryPart.Files);
  try
    mRun.Files := [LibraryFile('sqlite3.dll', TAtlasDeliveryOrigin.External, 'C:\P\Lite.pas', 14)];
    mRun.OutputFolder := 'C:\P\Win64\Release';
    mEvents := mRun.Make;
    try
      mEvents.ProjectStarted(Project('Win64', TAtlasCompileKind.Build));
      mEvents.ProjectFinished(cProject, False);
      Assert.AreEqual('', mRun.Reported, 'ohne erfolgreichen Build gibt es keinen Ordner zu prüfen');
      Assert.AreEqual('', mRun.Added);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

end.
