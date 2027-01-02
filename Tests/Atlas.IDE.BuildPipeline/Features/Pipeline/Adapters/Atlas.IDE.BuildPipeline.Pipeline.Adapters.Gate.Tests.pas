unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.Gate.Tests;

// Tests für den Teilnehmer der Prüfung vor dem Kompilieren (#529) ohne IDE: die Modi warn und block, bewusstes
// Übergehen, einmaliges Übersteuern, Begleitänderungen, das Zeitlimit und der Schritt der Übersicht, alles über die
// Compile-Ereignisse (#527) mit gefälschten Units, Prüfer und Uhr.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildGateParticipantTests = class
  public
    /// <summary>block mit Syntaxfehler: Der Compile startet nicht, der Treffer wird gemeldet.</summary>
    [Test]
    procedure BlockStopsCompileOnSyntaxError;
    /// <summary>warn: Der Compile startet, der Treffer wird trotzdem gemeldet.</summary>
    [Test]
    procedure WarnReportsAndCompiles;
    /// <summary>Ein Regeltreffer mit Schweregrad Warnung blockiert nie.</summary>
    [Test]
    procedure WarningNeverBlocks;
    /// <summary>Zweiter Compile ohne Änderung binnen 10 s läuft; nach einer Änderung wieder block.</summary>
    [Test]
    procedure SecondCompileWithinOverrideRuns;
    /// <summary>Ein verlangsamter Prüflauf (1 s) hält den Compile höchstens build.gateTimeoutMs auf.</summary>
    [Test]
    procedure SlowCheckStopsAtTimeout;
    /// <summary>Das Zeitlimit wird einmal je Sitzung gemeldet.</summary>
    [Test]
    procedure TimeoutNotifiedOncePerSession;
    /// <summary>Nach einem erfolgreichen Compile prüft der nächste nur noch, was sich seither geändert hat; ein
    /// gescheiterter oder abgebrochener Compile merkt nichts.</summary>
    [Test]
    procedure RemembersStampsOnlyAfterSuccess;
    /// <summary>build.gateByBranch (#2634): Die Stufe des Branchs ersetzt build.gate, auch strenger.</summary>
    [Test]
    procedure BranchMappingMakesGateStricter;
    /// <summary>Die Zuordnung kann auch abschwächen: off auf dem Branch, dort wird nichts geprüft.</summary>
    [Test]
    procedure BranchMappingCanTurnTheCheckOff;
    /// <summary>Ohne passende Zeile gilt build.gate; der Bericht nennt dann keinen Branch.</summary>
    [Test]
    procedure NoMatchKeepsGateWithoutBranch;
    /// <summary>#2302: Ein blockierter Lauf meldet einen abbrechenden Schritt mit der Zahl der Befunde, der Compile
    /// steht als nicht gelaufen dahinter.</summary>
    [Test]
    procedure StepOfBlockedRunCancels;
    /// <summary>#2302: Ohne geänderte Unit lief die Prüfung nicht; sie meldet es als Schritt.</summary>
    [Test]
    procedure StepWithoutChangesDidNotRun;
    /// <summary>#4320: Das eigene Zeitlimit der Begleitänderungen gilt für einen Gruppenlauf insgesamt; danach
    /// bekommen weitere Projekte nur die Restzeit. Der nächste Lauf beginnt neu.</summary>
    [Test]
    procedure CoChangeTimeIsSharedByTheGroup;
    /// <summary>#3921: Fehlende Begleitänderungen als Warnung meldet die Prüfung, bricht aber auch bei block nicht
    /// ab; gefragt wird mit dem eigenen Zeitlimit (#4320).</summary>
    [Test]
    procedure CoChangeWarningNeverBlocks;
    /// <summary>#3921: Mit Schweregrad Fehler zählen sie wie jeder Fehler, auch ohne geänderte Unit.</summary>
    [Test]
    procedure CoChangeErrorBlocksWithoutChangedUnits;
    /// <summary>#3921: Schalter aus, Clean oder Zeitlimit verbraucht: keine Frage an den Server.</summary>
    [Test]
    procedure CoChangeNotAskedWhenOff;
    /// <summary>Reicht die Zeit schon für die Units nicht, prüft Atlas die Begleitänderungen trotzdem mit ihrem
    /// eigenen Zeitlimit, und ein Fehler blockiert (#4320); der zweite Versuch läuft durch.</summary>
    [Test]
    procedure CoChangeBlocksAlthoughUnitsTimedOut;
    /// <summary>#2302: Hat ein Teilnehmer davor abgebrochen, steht die Prüfung als nicht gelaufen im Ablauf.</summary>
    [Test]
    procedure StepAfterEarlierCancelIsSkipped;
    /// <summary>#2302: Mit build.gate off meldet die Prüfung keinen Schritt.</summary>
    [Test]
    procedure NoStepWhenGateIsOff;
    /// <summary>#2639: Mit build.gateOverride fragt Atlas nach dem Abbruch (Befundarten, Zahl, Branch) und übergeht
    /// nicht mehr still, auch nicht binnen 10 s.</summary>
    [Test]
    procedure OverrideOfferedAsksAfterTheCancelInsteadOfSilentOverride;
    /// <summary>#2639: Ohne build.gateOverride bleibt alles wie vor dem Dialog: keine Frage, stilles Übergehen.
    /// </summary>
    [Test]
    procedure WithoutTheSettingThereIsNoQuestion;
    /// <summary>#2639: Mit Erlaubnis läuft genau ein Build trotz block; danach prüft das Gate wieder.</summary>
    [Test]
    procedure GrantLetsExactlyOneBuildRun;
    /// <summary>#2639: Bricht ein anderer Teilnehmer den Build ab, verfällt die Erlaubnis.</summary>
    [Test]
    procedure GrantEndsWhenAnotherParticipantCancels;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.Gate,
  Atlas.Tests.PipelineSamples;

const
  cProjectFile = 'C:\P\Kasse.dproj';
  cMainUnit = 'C:\P\Main.pas';
  cDataUnit = 'C:\P\Daten.pas';
  cOutcomeNames: array[TAtlasGateOutcome] of string = ('passed', 'reported', 'blocked', 'overridden', 'timedOut');

function Project(AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := CompileProject(cProjectFile, 'Debug', 'Win32', AKind);
end;

function UnitOf(const AFileName, AStamp: string; AModifiedAt: TDateTime): TAtlasGateUnit;
begin
  Result.FileName := AFileName;
  Result.Stamp := AStamp;
  Result.ModifiedAt := AModifiedAt;
end;

type
  /// <summary>Bricht jeden Compile vor der Prüfung ab (#2302).</summary>
  TCancelFirst = class(TAtlasCompileParticipant)
  public
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
  end;

function TCancelFirst.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  AReason := 'vorher';
  Result := True;
end;

type
  TGateRun = class
  public
    Gate: string;
    TimeoutMs: Integer;
    /// <summary>build.gateByBranch in der Textform und der Branch der Arbeitskopie (#2634).</summary>
    Mapping: string;
    Branch: string;
    Units: TAtlasGateUnits;
    OutputTime: TDateTime;
    /// <summary>Befunde je Datei (groß geschrieben).</summary>
    Problems: TDictionary<string, TArray<TAtlasProblem>>;
    /// <summary>So lange braucht eine Prüfung (ms), ohne Zeitlimit.</summary>
    CheckMs: Integer;
    Clock: Int64;
    Checked: string;
    Reported: string;
    Notified: Integer;
    /// <summary>#2302: Schritt der Prüfung als Text „ran/Befunde“; leer, solange der Teilnehmer keinen meldet.
    /// </summary>
    StepInfo: string;
    /// <summary>#2302: Ein Teilnehmer vor der Prüfung bricht jeden Compile ab.</summary>
    CancelBefore: Boolean;
    /// <summary>#2639: build.gateOverride, die Erlaubnisse und die gestellten Fragen als Text.</summary>
    OverrideOffered: Boolean;
    Grants: IAtlasGateOverrideGrants;
    Asked: string;
    /// <summary>#2639: je Meldung „Y“, wenn Atlas nach dem Abbruch fragt, sonst „N“.</summary>
    ReportAsking: string;
    /// <summary>#3921: build.gateCoChange, die Antwort des Servers und die gestellten Fragen (Restzeit in ms).
    /// </summary>
    CoChange: Boolean;
    CoChangeAnswer: TAtlasGateCoChangeAnswer;
    CoChangeAsked: string;
    /// <summary>#4320: So lange braucht der Server für die Begleitänderungen (ms).</summary>
    CoChangeMs: Integer;
    /// <summary>#3921: offene Begleitänderungen, die der Schritt bekommt.</summary>
    StepCoChange: Integer;
    constructor Create;
    destructor Destroy; override;
    function Make: TAtlasCompileEvents;
    /// <summary>Prüft AFileName wie der Server mit Zeitlimit: höchstens ATimeoutMs warten.</summary>
    function CheckFile(const AFileName: string; ATimeoutMs: Integer; out AProblems: TArray<TAtlasProblem>): Boolean;
    /// <summary>Hält die Frage „Build blockiert“ fest.</summary>
    procedure Ask(const AAsk: TAtlasGateOverrideAsk);
    function SettingsFor(const AProject: TAtlasCompileProject): TAtlasGateConfig;
    /// <summary>Schaltet die Prüfung der Begleitänderungen mit CoChangeAnswer als Antwort ein (#3921).</summary>
    procedure AddCoChangeCheck(AParticipant: TAtlasBuildGateParticipant);
    /// <summary>Begleitänderung an AFileName mit dem Schweregrad ASeverity in die Antwort aufnehmen.</summary>
    procedure AddCoChange(const AFileName: string; ASeverity: TAtlasProblemSeverity);
    function StepOf(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel; ARan: Boolean): TAtlasBuildStep;
    function ReportOf(const AFindings: TAtlasGateFindings; AOutcome: TAtlasGateOutcome; ANotifyTimeout: Boolean;
      const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
  end;

{ TGateRun }

constructor TGateRun.Create;
begin
  inherited Create;
  Gate := 'block';
  TimeoutMs := 300;
  Problems := TDictionary<string, TArray<TAtlasProblem>>.Create;
  Grants := TAtlasGateOverrideGrants.Create(
    function: Int64
    begin
      Result := Clock;
    end);
end;

destructor TGateRun.Destroy;
begin
  Problems.Free;
  inherited;
end;

function TGateRun.StepOf(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel;
  ARan: Boolean): TAtlasBuildStep;
const
  cResults: array[Boolean] of TAtlasBuildStepResult = (TAtlasBuildStepResult.Passed, TAtlasBuildStepResult.Cancelled);
begin
  StepCoChange := AInfo.CoChange.Open;
  StepInfo := Format('%s/%d/%s', [BoolToStr(AInfo.Ran, True), Length(AInfo.Findings), cOutcomeNames[AInfo.Outcome]]);
  Result := TAtlasBuildStep.Make('gate', 'Gate', cResults[AInfo.Outcome = TAtlasGateOutcome.Blocked],
    IntToStr(Length(AInfo.Findings)));
end;

function TGateRun.Make: TAtlasCompileEvents;
var
  mParticipant: TAtlasBuildGateParticipant;
begin
  Result := TAtlasCompileEvents.Create(
    function: Int64
    begin
      Result := Clock;
    end);
  mParticipant := TAtlasBuildGateParticipant.Create(
    function(const AProject: TAtlasCompileProject): TAtlasGateConfig
    begin
      Result := SettingsFor(AProject);
    end,
    function(const AProject: TAtlasCompileProject; out AUnits: TAtlasGateUnits; out AOutputTime: TDateTime): Boolean
    begin
      AUnits := Units;
      AOutputTime := OutputTime;
      Result := True;
    end,
    function(const AFileName: string; ATimeoutMs: Integer; out AProblems: TArray<TAtlasProblem>): Boolean
    begin
      Result := CheckFile(AFileName, ATimeoutMs, AProblems);
    end,
    function(const AProject: TAtlasCompileProject; const AFindings: TAtlasGateFindings; ACheckedUnits: Integer;
      AOutcome: TAtlasGateOutcome; ANotifyTimeout: Boolean; const ALevel: TAtlasGateLevel; AAsking: Boolean): string
    begin
      Result := ReportOf(AFindings, AOutcome, ANotifyTimeout, ALevel, AAsking);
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
  AddCoChangeCheck(mParticipant);
  if CancelBefore then
  begin
    Result.Add(TCancelFirst.Create);
  end;
  Result.Add(mParticipant);
end;

function TGateRun.CheckFile(const AFileName: string; ATimeoutMs: Integer;
  out AProblems: TArray<TAtlasProblem>): Boolean;
begin
  Checked := Checked + ExtractFileName(AFileName) + ' ';
  if CheckMs > ATimeoutMs then
  begin
    Inc(Clock, ATimeoutMs);
    AProblems := nil;
    Exit(False);
  end;
  Inc(Clock, CheckMs);
  if not Problems.TryGetValue(UpperCase(AFileName), AProblems) then
  begin
    AProblems := nil;
  end;
  Result := True;
end;

procedure TGateRun.Ask(const AAsk: TAtlasGateOverrideAsk);
var
  mKind: TAtlasProjectGateKind;
begin
  Asked := Asked + IntToStr(AAsk.Count);
  for mKind in AAsk.Kinds do
  begin
    Asked := Asked + Format(' %s=%d', [mKind.Rule, mKind.Count]);
  end;
  Asked := Asked + ' | ';
end;

function TGateRun.SettingsFor(const AProject: TAtlasCompileProject): TAtlasGateConfig;
begin
  Result.TimeoutMs := TimeoutMs;
  Result.Level := TAtlasGateBranches.Resolve(TAtlasGateBranches.Parse(Mapping), Branch,
    TAtlasBuildPipelineSettings.GateOf(Gate));
  Result.OverrideOffered := OverrideOffered;
  Result.CoChange := CoChange;
end;

procedure TGateRun.AddCoChangeCheck(AParticipant: TAtlasBuildGateParticipant);
begin
  AParticipant.UseCoChange(
    function(const AProject: TAtlasCompileProject; ATimeoutMs: Integer; out AAnswer: TAtlasGateCoChangeAnswer): Boolean
    begin
      CoChangeAsked := CoChangeAsked + IntToStr(ATimeoutMs) + ' ';
      Inc(Clock, CoChangeMs);
      AAnswer := CoChangeAnswer;
      AAnswer.HasRules := True;
      Result := True;
    end,
    procedure(const AProject: TAtlasCompileProject; const AAnswer: TAtlasGateCoChangeAnswer)
    begin
      Reported := Reported + Format('offen:%d ', [Length(AAnswer.Findings)]);
    end);
end;

procedure TGateRun.AddCoChange(const AFileName: string; ASeverity: TAtlasProblemSeverity);
var
  mFinding: TAtlasGateFinding;
begin
  mFinding.FileName := AFileName;
  mFinding.Problem := Problem(ASeverity, 'co-change-missing', 'Atlas', 0);
  CoChangeAnswer.Findings := CoChangeAnswer.Findings + [mFinding];
end;

function TGateRun.ReportOf(const AFindings: TAtlasGateFindings; AOutcome: TAtlasGateOutcome; ANotifyTimeout: Boolean;
  const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
const
  cAsking: array[Boolean] of string = ('N', 'Y');
var
  mFinding: TAtlasGateFinding;
begin
  ReportAsking := ReportAsking + cAsking[AAsking];
  Reported := Reported + cOutcomeNames[AOutcome];
  if ALevel.ByBranch then
  begin
    Reported := Reported + '[' + ALevel.Branch + ']';
  end;
  Reported := Reported + ':';
  for mFinding in AFindings do
  begin
    Reported := Reported + ExtractFileName(mFinding.FileName) + '/' + mFinding.Problem.Code + ',';
  end;
  Reported := Reported + ' ';
  if ANotifyTimeout then
  begin
    Inc(Notified);
  end;
  Result := Format('%d Fehler', [Length(AFindings)]);
end;

{ TAtlasBuildGateParticipantTests }

procedure TAtlasBuildGateParticipantTests.BlockStopsCompileOnSyntaxError;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100), UnitOf(cDataUnit, 'd:50', 50)];
    mRun.OutputTime := 80;
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'block');
      Assert.AreEqual('Kasse.dproj: 1 Fehler', mReason);
      Assert.AreEqual('blocked:Main.pas/syntax, ', mRun.Reported);
      Assert.AreEqual('Main.pas ', mRun.Checked, 'nur die geänderte Unit');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.WarnReportsAndCompiles;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Gate := 'warn';
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'empty-except', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Build), False, mReason), 'warn');
      Assert.AreEqual('', mReason);
      Assert.AreEqual('reported:Main.pas/empty-except, ', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.WarningNeverBlocks;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Warning, 'empty-except', 'Atlas', 3),
      Problem(TAtlasProblemSeverity.Error, 'E2003', 'dcc', 4)]);
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Assert.AreEqual('', mRun.Reported, 'nichts zu melden');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.SecondCompileWithinOverrideRuns;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Inc(mRun.Clock, 5000);
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason),
        'zweiter Compile binnen 10 s läuft');
      Assert.AreEqual('blocked:Main.pas/syntax, overridden:Main.pas/syntax, ', mRun.Reported);
      // Danach wieder block; ebenso nach einer Änderung der Unit.
      mRun.Reported := '';
      Inc(mRun.Clock, 1000);
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Inc(mRun.Clock, 1000);
      mRun.Units := [UnitOf(cMainUnit, 'b:2', 100)];
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'Unit geändert');
      // Zu spät: nach mehr als 10 s wieder block.
      Inc(mRun.Clock, TAtlasBuildGateCheck.cOverrideMs + 1);
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'nach 10 s');
      Assert.AreEqual('blocked:Main.pas/syntax, blocked:Main.pas/syntax, blocked:Main.pas/syntax, ', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.SlowCheckStopsAtTimeout;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
  mBefore: Int64;
begin
  mRun := TGateRun.Create;
  try
    mRun.CheckMs := 1000;
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100), UnitOf(cDataUnit, 'b:2', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      mBefore := mRun.Clock;
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason),
        'Zeitlimit: der Compile läuft ungehindert');
      Assert.IsTrue(mRun.Clock - mBefore <= 300, Format('höchstens 300 ms, waren %d', [mRun.Clock - mBefore]));
      Assert.AreEqual('Main.pas ', mRun.Checked, 'nach dem Zeitlimit keine weitere Unit');
      Assert.AreEqual('timedOut: ', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.TimeoutNotifiedOncePerSession;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.CheckMs := 1000;
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mEvents := mRun.Make;
    try
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      Assert.AreEqual(1, mRun.Notified);
      Assert.AreEqual('timedOut: ', mRun.Reported, 'ohne Treffer nur das erste Mal gemeldet');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.RemembersStampsOnlyAfterSuccess;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100), UnitOf(cDataUnit, 'd:50', 100)];
    mEvents := mRun.Make;
    try
      // Gescheitert: nichts gemerkt.
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      mEvents.ProjectStarted(Project(TAtlasCompileKind.Make));
      mEvents.ProjectFinished(cProjectFile, False);
      Assert.AreEqual('Main.pas Daten.pas ', mRun.Checked);
      // Erfolgreich: Stände gemerkt, der nächste Compile prüft nur die geänderte Unit.
      mRun.Checked := '';
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      mEvents.ProjectStarted(Project(TAtlasCompileKind.Make));
      mEvents.ProjectFinished(cProjectFile, True);
      Assert.AreEqual('Main.pas Daten.pas ', mRun.Checked);
      mRun.Checked := '';
      mRun.Units := [UnitOf(cMainUnit, 'b:2', 100), UnitOf(cDataUnit, 'd:50', 100)];
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Assert.AreEqual('Main.pas ', mRun.Checked);
      // Abgebrochen (hier: block): der Stand b:3 gilt nicht als kompiliert.
      mRun.Units := [UnitOf(cMainUnit, 'b:3', 100), UnitOf(cDataUnit, 'd:50', 100)];
      mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      mEvents.ProjectFinished(cProjectFile, True);
      mRun.Checked := '';
      mRun.Problems.Clear;
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Assert.AreEqual('Main.pas ', mRun.Checked, 'b:3 weiter geändert gegenüber b:2');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.BranchMappingMakesGateStricter;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Gate := 'warn';
    mRun.Mapping := 'main=block; claude/*=off';
    mRun.Branch := 'main';
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'block auf main');
      Assert.AreEqual('blocked[main]:Main.pas/syntax, ', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.BranchMappingCanTurnTheCheckOff;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Gate := 'block';
    mRun.Mapping := 'main=block; claude/*=off';
    mRun.Branch := 'claude/project-thread-1';
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'off auf dem Branch');
      Assert.AreEqual('', mRun.Checked, 'es wird nichts geprüft');
      Assert.AreEqual('', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.NoMatchKeepsGateWithoutBranch;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Gate := 'block';
    mRun.Mapping := 'main=warn';
    mRun.Branch := 'feature/x';
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'build.gate = block');
      Assert.AreEqual('blocked:Main.pas/syntax, ', mRun.Reported, 'ohne Zuordnung kein Branch im Bericht');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.StepOfBlockedRunCancels;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
  mSteps: TAtlasBuildSteps;
begin
  mRun := TGateRun.Create;
  try
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Assert.AreEqual('True/1/blocked', mRun.StepInfo);
      mSteps := mEvents.StepsOf(cProjectFile);
      Assert.AreEqual(2, Integer(Length(mSteps)));
      Assert.AreEqual('gate', mSteps[0].Id);
      Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mSteps[0].Result));
      Assert.AreEqual('1', mSteps[0].Text);
      Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mSteps[1].Result), 'Compile nicht gelaufen');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.StepWithoutChangesDidNotRun;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      mEvents.ProjectStarted(Project(TAtlasCompileKind.Make));
      mEvents.ProjectFinished(cProjectFile, True);
      Assert.AreEqual('False/0/passed', mRun.StepInfo, 'nichts geprüft');
      Assert.AreEqual('gate', mEvents.StepsOf(cProjectFile)[0].Id, 'trotzdem eine Zeile im Ablauf');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.CoChangeWarningNeverBlocks;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.CoChange := True;
    mRun.CheckMs := 100;
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.AddCoChange('C:\P\README.md', TAtlasProblemSeverity.Warning);
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'block, aber nur Warnung');
      mEvents.ProjectStarted(Project(TAtlasCompileKind.Make));
      mEvents.ProjectFinished(cProjectFile, True);
      Assert.AreEqual('3000 ', mRun.CoChangeAsked, 'eigenes Zeitlimit, nicht die Restzeit von 200 ms');
      Assert.AreEqual('offen:1 ', mRun.Reported);
      Assert.AreEqual('True/0/passed', mRun.StepInfo);
      Assert.AreEqual(1, mRun.StepCoChange, 'der Schritt nennt sie');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.CoChangeTimeIsSharedByTheGroup;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.CoChange := True;
    mRun.CoChangeMs := 2000;
    mEvents := mRun.Make;
    try
      mEvents.GroupStarted(TAtlasCompileKind.Make);
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      mEvents.GroupFinished(True);
      Assert.AreEqual('3000 1000 300 ', mRun.CoChangeAsked, 'ein Lauf');
      mRun.CoChangeAsked := '';
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      mEvents.GroupStarted(TAtlasCompileKind.Make);
      mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason);
      Assert.AreEqual('3000 3000 3000 ', mRun.CoChangeAsked, 'einzeln und neuer Lauf');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.CoChangeErrorBlocksWithoutChangedUnits;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.CoChange := True;
    mRun.AddCoChange('C:\P\schema.json', TAtlasProblemSeverity.Error);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Assert.AreEqual('Kasse.dproj: 1 Fehler', mReason);
      Assert.AreEqual('blocked:schema.json/co-change-missing, ', mRun.Reported);
      Assert.AreEqual('True/1/blocked', mRun.StepInfo);
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'bewusst übergangen');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.CoChangeBlocksAlthoughUnitsTimedOut;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.CoChange := True;
    mRun.AddCoChange('C:\P\schema.json', TAtlasProblemSeverity.Error);
    mRun.CheckMs := 900;
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'blockiert');
      Assert.AreEqual('3000 ', mRun.CoChangeAsked);
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'bewusst übergangen');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.CoChangeNotAskedWhenOff;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.AddCoChange('C:\P\schema.json', TAtlasProblemSeverity.Error);
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'build.gateCoChange aus');
      mRun.CoChange := True;
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Clean), False, mReason), 'Clean prüft nie');
      Assert.AreEqual('', mRun.CoChangeAsked);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.StepAfterEarlierCancelIsSkipped;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
  mSteps: TAtlasBuildSteps;
begin
  mRun := TGateRun.Create;
  try
    mRun.CancelBefore := True;
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Assert.AreEqual('', mRun.Checked, 'die Prüfung lief nicht');
      mSteps := mEvents.StepsOf(cProjectFile);
      Assert.AreEqual(3, Integer(Length(mSteps)), 'abbrechender Teilnehmer, Prüfung, Compile');
      Assert.AreEqual('other', mSteps[0].Id);
      Assert.AreEqual('gate', mSteps[1].Id);
      Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mSteps[1].Result));
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.NoStepWhenGateIsOff;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Gate := 'off';
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      mEvents.ProjectStarted(Project(TAtlasCompileKind.Make));
      mEvents.ProjectFinished(cProjectFile, True);
      Assert.AreEqual('', mRun.StepInfo);
      Assert.AreEqual(1, Integer(Length(mEvents.StepsOf(cProjectFile))), 'nur der Compile');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.OverrideOfferedAsksAfterTheCancelInsteadOfSilentOverride;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.OverrideOffered := True;
    mRun.Mapping := 'main=block';
    mRun.Branch := 'main';
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3),
      Problem(TAtlasProblemSeverity.Error, 'unused-uses', 'Atlas', 4),
      Problem(TAtlasProblemSeverity.Error, 'unused-uses', 'Atlas', 5)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Assert.AreEqual('3 unused-uses=2 syntax=1 | ', mRun.Asked, 'nach dem Abbruch, häufigste Art zuerst');
      Inc(mRun.Clock, 5000);
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason),
        'kein stilles Übergehen binnen 10 s');
      Assert.AreEqual('blocked[main]:Main.pas/syntax,Main.pas/unused-uses,Main.pas/unused-uses, ' +
        'blocked[main]:Main.pas/syntax,Main.pas/unused-uses,Main.pas/unused-uses, ', mRun.Reported);
      Assert.AreEqual(2, Integer(Length(mRun.Asked.Split(['|']))) - 1, 'jedes Mal gefragt');
      Assert.AreEqual('YY', mRun.ReportAsking, 'die Meldung weiß, dass Atlas fragt');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.WithoutTheSettingThereIsNoQuestion;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason));
      Inc(mRun.Clock, 5000);
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'stilles Übergehen');
      Assert.AreEqual('', mRun.Asked, 'keine Frage');
      Assert.AreEqual('NN', mRun.ReportAsking, 'die Meldung nennt das Übergehen binnen 10 s');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.GrantLetsExactlyOneBuildRun;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.OverrideOffered := True;
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mRun.Problems.Add(UpperCase(cMainUnit), [Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 3)]);
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'blockiert');
      mRun.Grants.Grant(cProjectFile);
      mRun.Reported := '';
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'einmal trotzdem');
      Assert.AreEqual('overridden:Main.pas/syntax, ', mRun.Reported, 'der Befund wird trotzdem gemeldet');
      Assert.AreEqual(1, Integer(Length(mRun.Asked.Split(['|']))) - 1, 'der übersteuerte Build fragt nicht erneut');
      mEvents.ProjectStarted(Project(TAtlasCompileKind.Make));
      mEvents.ProjectFinished(cProjectFile, True);
      Assert.IsFalse(mRun.Grants.Active(cProjectFile), 'nach dem Build erloschen');
      // Das Gate blieb an: Der nächste Build prüft wieder und blockiert.
      mRun.Units := [UnitOf(cMainUnit, 'b:2', 100)];
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'Gate bleibt an');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateParticipantTests.GrantEndsWhenAnotherParticipantCancels;
var
  mRun: TGateRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGateRun.Create;
  try
    mRun.OverrideOffered := True;
    mRun.CancelBefore := True;
    mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
    mEvents := mRun.Make;
    try
      mRun.Grants.Grant(cProjectFile);
      Assert.IsTrue(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'vorher abgebrochen');
      Assert.IsFalse(mRun.Grants.Active(cProjectFile), 'die Erlaubnis verfällt mit dem Abbruch');
      Assert.AreEqual('', mRun.Asked, 'die Prüfung lief nicht, also keine Frage');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildGateParticipantTests);

end.
