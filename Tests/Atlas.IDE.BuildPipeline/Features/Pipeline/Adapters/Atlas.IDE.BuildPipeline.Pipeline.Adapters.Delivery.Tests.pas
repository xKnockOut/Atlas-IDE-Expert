unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.Delivery.Tests;

// Tests für den Teilnehmer der Prüfung von SDK und Bereitstellung (#2659) mit gefälschten Angaben, ohne IDE und
// Server: warn und block, einmaliges Übersteuern, der Schritt der Übersicht und die Prüfung nach dem Bauen unter
// Windows, alles über die Compile-Ereignisse (#527).

interface

uses
  DUnitX.TestFramework;

type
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
  Atlas.IDE.BuildPipeline.Pipeline.Internals.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.Delivery;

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

function LibraryFile(const AName: string; AOrigin: TAtlasDeliveryOrigin; const AFileName: string;
  ALine: Integer): TAtlasDeliveryFile;
begin
  Result := Default(TAtlasDeliveryFile);
  Result.Name := AName;
  Result.Origin := AOrigin;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function Project(const APlatform: string; AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProject;
  Result.Kind := AKind;
  Result.Configuration := 'Release';
  Result.Platform := APlatform;
end;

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
    Grants: IAtlasGateOverrideGrants;
    constructor Create(APart: TAtlasDeliveryPart);
    function Make: TAtlasCompileEvents;
    function SettingsOf: TAtlasDeliveryConfig;
    function InputOf(const AProject: TAtlasCompileProject; out AInput: TAtlasDeliveryInput): Boolean;
    function ReportOf(const AInfo: TAtlasDeliveryRunInfo; AAsking: Boolean): string;
    function StepOf(const AInfo: TAtlasDeliveryRunInfo; ARan: Boolean): TAtlasBuildStep;
    procedure Ask(const AAsk: TAtlasGateOverrideAsk);
  end;

const
  /// <summary>Werte von buildPipeline.deploymentCheck je Stufe.</summary>
  cDeploymentChecks: array[TAtlasBuildGate] of string = ('off', 'warn', 'block');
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
    function(const AProject: TAtlasCompileProject): TAtlasDeliveryConfig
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

function TDeliveryRun.SettingsOf: TAtlasDeliveryConfig;
begin
  // Der SDK-Schritt liest Enabled und Level, der Bereitstellungsschritt nur DeploymentCheck.
  Result.Enabled := Enabled;
  Result.Level := TAtlasGateBranches.Resolve(nil, '', Gate);
  Result.DeploymentCheck := cDeploymentChecks[Gate];
  if not Enabled then
  begin
    Result.DeploymentCheck := cDeploymentChecks[TAtlasBuildGate.Off];
  end;
  Result.OverrideOffered := OverrideOffered;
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeliveryParticipantTests);

end.
