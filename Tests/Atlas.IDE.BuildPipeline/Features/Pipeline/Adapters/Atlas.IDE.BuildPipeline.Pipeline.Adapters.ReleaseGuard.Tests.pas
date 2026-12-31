unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.ReleaseGuard.Tests;

// Tests für den Teilnehmer des Release-Build-Wächters (#533) an den Compile-Ereignissen (#527) mit gefälschten
// Projektoptionen, ohne IDE: build.gate, bewusstes Übergehen, einmaliges Übersteuern, Stufe je Branch, gemerkte
// Version und der Schritt der Übersicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasReleaseGuardParticipantTests = class
  public
    /// <summary>build.gate = block: derselbe Build startet nicht; warn und off melden nur.</summary>
    [Test]
    procedure GateBlocksBuild;
    /// <summary>#3616: Antwortet OSV.dev nicht, meldet der Wächter das auch mit block nur; mit einem weiteren
    /// Verstoß bricht er ab.</summary>
    [Test]
    procedure MissingAnswerFromOsvNeverBlocks;
    /// <summary>Ebenso, wenn der Server zur ganzen Stückliste keine brauchbare Antwort gab.</summary>
    [Test]
    procedure UncheckedBillOfMaterialsNeverBlocks;
    /// <summary>Zweiter Build mit denselben Verstößen binnen 10 s läuft (bewusst übergangen).</summary>
    [Test]
    procedure SecondBuildWithinOverrideRuns;
    /// <summary>#2639: Mit build.gateOverride fragt der Wächter nach dem Abbruch und übergeht nicht mehr still;
    /// ein Auftrag ohne Benutzer wird blockiert, ohne dass gefragt wird.</summary>
    [Test]
    procedure OverrideOfferedAsksAfterTheCancelAndNeverForJobs;
    /// <summary>#2639: Mit Erlaubnis läuft genau ein Build trotz block, der Wächter meldet ihn als übersteuert; der
    /// nächste Build wird wieder geprüft.</summary>
    [Test]
    procedure GrantLetsExactlyOneBuildRun;
    [Test]
    procedure RemembersVersionAfterSuccess;
    /// <summary>#4569: Bricht ein anderer Teilnehmer den geprüften Release-Build ab, gilt der nächste Debug-Build
    /// nicht als Release.</summary>
    [Test]
    procedure CancelledReleaseIsForgotten;
    /// <summary>#4569: Ebenso, wenn der Release-Build ohne Ende und ohne Abbruch-Meldung blieb.</summary>
    [Test]
    procedure DebugBuildForgetsAnUnfinishedRelease;
    [Test]
    procedure DebugBuildIsNotRead;
    /// <summary>build.gateByBranch (#2634): Dieselbe Stufe wie bei der Prüfung vor dem Compile; der Bericht nennt
    /// den Branch.</summary>
    [Test]
    procedure BranchMappingSetsTheGate;
    /// <summary>#2302: Ein blockierter Release-Build meldet einen abbrechenden Schritt, der Compile steht als nicht
    /// gelaufen dahinter.</summary>
    [Test]
    procedure StepOfBlockedBuildCancels;
    /// <summary>#2302: Für eine Debug-Konfiguration meldet der Wächter keinen Schritt.</summary>
    [Test]
    procedure NoStepForDebugConfiguration;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.ReleaseGuard,
  Atlas.Tests.PipelineSamples;

function Project(const AConfiguration: string; AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := CompileProject('C:\P\Kasse.dproj', AConfiguration, 'Win64', AKind);
end;

const
  cOutcomeNames: array[TAtlasReleaseOutcome] of string = ('passed', 'reported', 'blocked', 'overridden');

type
  TGuardRun = class
  public
    Options: TAtlasReleaseOptions;
    Gate: string;
    /// <summary>build.gateByBranch in der Textform und der Branch der Arbeitskopie (#2634).</summary>
    Mapping: string;
    Branch: string;
    Reported: string;
    Remembered: string;
    Reads: Integer;
    Clock: Int64;
    /// <summary>#2302: Ergebnis des Schritts als Text „Ausgang/Verstöße“.</summary>
    StepInfo: string;
    /// <summary>#2639: build.gateOverride, die Erlaubnisse und die gestellten Fragen als Text.</summary>
    OverrideOffered: Boolean;
    Grants: IAtlasGateOverrideGrants;
    Asked: string;
    /// <summary>#2639: je Meldung „Y“, wenn Atlas nach dem Abbruch fragt, sonst „N“.</summary>
    ReportAsking: string;
    constructor Create;
    function Make: TAtlasCompileEvents;
    /// <summary>Hält die Meldung des Wächters fest und liefert deren Text.</summary>
    function ReportOf(const AFindings: TAtlasReleaseFindings; AOutcome: TAtlasReleaseOutcome;
      const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
    /// <summary>Hält die Frage „Build blockiert“ fest.</summary>
    procedure Ask(const AAsk: TAtlasGateOverrideAsk);
    function StepOf(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel; ARan: Boolean): TAtlasBuildStep;
  end;

{ TGuardRun }

constructor TGuardRun.Create;
begin
  inherited Create;
  Grants := TAtlasGateOverrideGrants.Create(
    function: Int64
    begin
      Result := Clock;
    end);
end;

function TGuardRun.StepOf(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel;
  ARan: Boolean): TAtlasBuildStep;
const
  cResults: array[Boolean] of TAtlasBuildStepResult = (TAtlasBuildStepResult.Passed, TAtlasBuildStepResult.Cancelled);
begin
  StepInfo := Format('%s/%d', [cOutcomeNames[AInfo.Outcome], Length(AInfo.Findings)]);
  Result := TAtlasBuildStep.Make('releaseGuard', 'Wächter', cResults[AInfo.Outcome = TAtlasReleaseOutcome.Blocked],
    IntToStr(Length(AInfo.Findings)));
end;

function TGuardRun.Make: TAtlasCompileEvents;
var
  mParticipant: TAtlasReleaseGuardParticipant;
begin
  Result := TAtlasCompileEvents.Create(
    function: Int64
    begin
      Result := Clock;
    end);
  mParticipant := TAtlasReleaseGuardParticipant.Create(
    function(const AProject: TAtlasCompileProject): TAtlasReleaseConfig
    begin
      Result.Enabled := True;
      Result.Level := TAtlasGateBranches.Resolve(TAtlasGateBranches.Parse(Mapping), Branch,
        TAtlasBuildPipelineSettings.GateOf(Gate));
      Result.Configurations := 'Release';
      Result.Checks := '';
      Result.DebugUnits := TAtlasBuildPipelineSettings.cDefaultDebugUnits;
      Result.OverrideOffered := OverrideOffered;
    end,
    function(const AProject: TAtlasCompileProject; out AOptions: TAtlasReleaseOptions): Boolean
    begin
      Inc(Reads);
      AOptions := Options;
      Result := True;
    end,
    function(const AOptions: TAtlasReleaseOptions; const AFindings: TAtlasReleaseFindings;
      AOutcome: TAtlasReleaseOutcome; const ALevel: TAtlasGateLevel; AAsking: Boolean): string
    begin
      Result := ReportOf(AFindings, AOutcome, ALevel, AAsking);
    end,
    procedure(const AOptions: TAtlasReleaseOptions; const AVersion: string)
    begin
      Remembered := Remembered + AOptions.Configuration + '/' + AOptions.Platform + '=' + AVersion + ' ';
    end,
    function: Int64
    begin
      Result := Clock;
    end);
  mParticipant.OnStep := StepOf;
  mParticipant.Grants := Grants;
  mParticipant.OnBlocked :=
    procedure(const AAsk: TAtlasGateOverrideAsk)
    begin
      Ask(AAsk);
    end;
  Result.Add(mParticipant);
end;

function TGuardRun.ReportOf(const AFindings: TAtlasReleaseFindings; AOutcome: TAtlasReleaseOutcome;
  const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
const
  cAsking: array[Boolean] of string = ('N', 'Y');
begin
  ReportAsking := ReportAsking + cAsking[AAsking];
  Reported := Reported + cOutcomeNames[AOutcome];
  if ALevel.ByBranch then
  begin
    Reported := Reported + '[' + ALevel.Branch + ']';
  end;
  Reported := Reported + ':' + Issues(AFindings) + ' ';
  Result := Format('%d Verstöße', [Length(AFindings)]);
end;

procedure TGuardRun.Ask(const AAsk: TAtlasGateOverrideAsk);
var
  mKind: TAtlasProjectGateKind;
begin
  Asked := Asked + Format('%d', [AAsk.Count]);
  for mKind in AAsk.Kinds do
  begin
    Asked := Asked + Format(' %s=%d', [mKind.Rule, mKind.Count]);
  end;
  Asked := Asked + ' | ';
end;

/// <summary>Hinweis AKind der Stückliste wird mit build.gate = block nur gemeldet; mit einem weiteren Verstoß bricht
/// der Wächter ab.</summary>
procedure CheckNoticeNeverBlocks(AKind: TAtlasReleaseSbomKind);
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
  mProblem: TAtlasReleaseSbomProblem;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mProblem := Default(TAtlasReleaseSbomProblem);
    mProblem.Kind := AKind;
    mProblem.Detail := 'OSV.dev nicht erreichbar';
    mRun.Options.SbomProblems := [mProblem];
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.StartsWith('reported:', mRun.Reported);
      mRun.Options.Defines := ['DEBUG'];
      mRun.Clock := 60000;
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

type
  /// <summary>Teilnehmer nach dem Wächter, der jeden Build abbricht, solange Active gilt.</summary>
  TCancelling = class(TAtlasCompileParticipant)
  public
    Active: Boolean;
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
  end;

function TCancelling.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  AReason := 'andere Prüfung';
  Result := Active;
end;

/// <summary>Was der Wächter nach einem geprüften, nicht beendeten Release-Build und einem erfolgreichen Debug-Build
/// merkt. ACancelled: Ein anderer Teilnehmer bricht den Release-Build ab.</summary>
function RememberedAfterDebug(ACancelled: Boolean): string;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mOther: TCancelling;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      mOther := TCancelling.Create;
      mOther.Active := ACancelled;
      mEvents.Add(mOther);
      Assert.AreEqual(ACancelled, mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('passed: ', mRun.Reported);
      mOther.Active := False;
      if ACancelled then
      begin
        // Ohne neue Prüfung: Schon die Meldung des Abbruchs muss den Build vergessen.
        mEvents.ProjectStarted(Project('Debug', TAtlasCompileKind.Build));
      end
      else
      begin
        Assert.IsFalse(mEvents.BeforeCompile(Project('Debug', TAtlasCompileKind.Build), False, mReason));
        mEvents.ProjectStarted(Project('Debug', TAtlasCompileKind.Build));
      end;
      mEvents.ProjectFinished('C:\P\Kasse.dproj', True);
      Result := mRun.Remembered;
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

{ TAtlasReleaseGuardParticipantTests }

procedure TAtlasReleaseGuardParticipantTests.CancelledReleaseIsForgotten;
begin
  Assert.AreEqual('', RememberedAfterDebug(True));
end;

procedure TAtlasReleaseGuardParticipantTests.DebugBuildForgetsAnUnfinishedRelease;
begin
  Assert.AreEqual('', RememberedAfterDebug(False));
end;

procedure TAtlasReleaseGuardParticipantTests.GateBlocksBuild;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'block: der Build startet nicht');
      Assert.AreEqual('Kasse.dproj: 1 Verstöße', mReason);
      Assert.AreEqual('blocked:DCC_Define ', mRun.Reported);
      mRun.Reported := '';
      mRun.Gate := 'warn';
      mRun.Clock := 60000;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mRun.Gate := 'off';
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('reported:DCC_Define reported:DCC_Define ', mRun.Reported, 'warn und off melden nur');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardParticipantTests.MissingAnswerFromOsvNeverBlocks;
begin
  CheckNoticeNeverBlocks(TAtlasReleaseSbomKind.VulnerabilitiesUnchecked);
end;

procedure TAtlasReleaseGuardParticipantTests.UncheckedBillOfMaterialsNeverBlocks;
begin
  CheckNoticeNeverBlocks(TAtlasReleaseSbomKind.NotChecked);
end;

procedure TAtlasReleaseGuardParticipantTests.SecondBuildWithinOverrideRuns;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mRun.Clock := 1000 + TAtlasReleaseGuard.cOverrideMs;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'zweiter Build binnen 10 s');
      // Danach gilt wieder block, ebenso nach Ablauf der Frist oder mit anderen Verstößen.
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mRun.Clock := mRun.Clock + TAtlasReleaseGuard.cOverrideMs + 1;
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason), 'Frist um');
      mRun.Options.Assertions := 'true';
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'andere Verstöße');
      Assert.AreEqual('blocked:DCC_Define overridden:DCC_Define blocked:DCC_Define blocked:DCC_Define ' +
        'blocked:DCC_Define,DCC_AssertionsAtRuntime ', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardParticipantTests.OverrideOfferedAsksAfterTheCancelAndNeverForJobs;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mRun.OverrideOffered := True;
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('1 release-debug-define=1 | ', mRun.Asked, 'nach dem Abbruch gefragt');
      Assert.AreEqual('Y', mRun.ReportAsking, 'die Meldung weiß, dass Atlas fragt');
      mRun.Clock := 1000 + TAtlasReleaseGuard.cOverrideMs;
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'kein stilles Übergehen binnen 10 s');
      mRun.Asked := '';
      mRun.ReportAsking := '';
      // Der Läufer der Builds auf Auftrag nennt den Auftraggeber an den Ereignissen (#261).
      mEvents.RequestedBy := 'mcp';
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'Auftrag: Abbruch bleibt');
      Assert.AreEqual('', mRun.Asked, 'Aufträge ohne Benutzer bekommen keinen Dialog');
      Assert.AreEqual('N', mRun.ReportAsking, 'Aufträge: die Meldung nennt nichts von einer Frage');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardParticipantTests.GrantLetsExactlyOneBuildRun;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mRun.OverrideOffered := True;
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mRun.Grants.Grant(mRun.Options.Project);
      mRun.Reported := '';
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'einmal trotzdem');
      Assert.AreEqual('overridden:DCC_Define ', mRun.Reported);
      mEvents.ProjectStarted(Project('Release', TAtlasCompileKind.Build));
      mEvents.ProjectFinished(mRun.Options.Project, True);
      Assert.IsFalse(mRun.Grants.Active(mRun.Options.Project), 'nach dem Build erloschen');
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'der nächste Build wird wieder geprüft');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardParticipantTests.RemembersVersionAfterSuccess;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mEvents.ProjectStarted(Project('Release', TAtlasCompileKind.Build));
      mEvents.ProjectFinished('C:\P\Kasse.dproj', False);
      Assert.AreEqual('', mRun.Remembered, 'fehlgeschlagener Build');
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mEvents.ProjectStarted(Project('Release', TAtlasCompileKind.Build));
      mEvents.ProjectFinished('C:\P\Kasse.dproj', True);
      Assert.AreEqual('Release/Win64=1.2.0.0 ', mRun.Remembered);
      Assert.AreEqual('passed: passed: ', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardParticipantTests.DebugBuildIsNotRead;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Debug', TAtlasCompileKind.Build), False, mReason));
      mEvents.ProjectStarted(Project('Debug', TAtlasCompileKind.Build));
      mEvents.ProjectFinished('C:\P\Kasse.dproj', True);
      // Hintergrundprüfung (#548): Events.Background gilt schon vor dem Compile.
      mEvents.Background := True;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Make), False, mReason));
      mEvents.Background := False;
      Assert.AreEqual(0, mRun.Reads, 'keine Optionen gelesen');
      Assert.AreEqual('', mRun.Reported);
      Assert.AreEqual('', mRun.Remembered);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardParticipantTests.BranchMappingSetsTheGate;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'warn';
    mRun.Mapping := 'release/*=block; claude/*=off';
    mRun.Branch := 'release/2.5';
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'block auf dem Release-Branch');
      Assert.AreEqual('blocked[release/2.5]:DCC_Define ', mRun.Reported);
      mRun.Reported := '';
      mRun.Branch := 'claude/x';
      mRun.Clock := 60000;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'off auf dem claude-Branch: der Wächter meldet nur');
      Assert.AreEqual('reported[claude/x]:DCC_Define ', mRun.Reported);
      mRun.Reported := '';
      mRun.Branch := 'feature/y';
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'ohne Treffer gilt build.gate = warn');
      Assert.AreEqual('reported:DCC_Define ', mRun.Reported, 'ohne Zuordnung kein Branch im Bericht');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardParticipantTests.StepOfBlockedBuildCancels;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
  mSteps: TAtlasBuildSteps;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('blocked/1', mRun.StepInfo);
      mSteps := mEvents.StepsOf('C:\P\Kasse.dproj');
      Assert.AreEqual(2, Integer(Length(mSteps)));
      Assert.AreEqual('releaseGuard', mSteps[0].Id);
      Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mSteps[0].Result));
      Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mSteps[1].Result), 'Compile nicht gelaufen');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardParticipantTests.NoStepForDebugConfiguration;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Debug', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('', mRun.StepInfo);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasReleaseGuardParticipantTests);

end.
