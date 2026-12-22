unit Atlas.IDE.BuildPipeline.Pipeline.Gate.Tests;

// Tests für die Prüfung vor dem Kompilieren (#529) ohne IDE: wann geprüft
// wird, welche Units als geändert gelten, welche Treffer zählen, die Modi warn
// und block, bewusstes Übergehen und das Zeitlimit, alles über die
// Compile-Ereignisse (#527) mit gefälschten Units, Prüfer und Uhr.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildGateTests = class
  public
    /// <summary>off, Syntaxprüfung, Clean, Hintergrundprüfung und Aufträge: keine Prüfung.</summary>
    [Test]
    procedure AppliesOnlyToUserMakeAndBuild;
    [Test]
    procedure SettingsClampTimeout;
    /// <summary>Ohne gemerkten Stand zählt die Ausgabedatei, sonst der Stand.</summary>
    [Test]
    procedure ChangedUnitsByStampOrOutputTime;
    /// <summary>Nur Fehler zählen, keine Warnungen, keine Compilermeldungen, keine inaktiven Bereiche.</summary>
    [Test]
    procedure OnlyErrorsCount;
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
    /// <summary>Die Einstellung trägt die ermittelte Stufe samt Herkunft.</summary>
    [Test]
    procedure SettingsCarryTheLevel;
    /// <summary>#2302: Ein blockierter Lauf meldet einen abbrechenden Schritt mit der Zahl der Befunde, der Compile
    /// steht als nicht gelaufen dahinter.</summary>
    [Test]
    procedure StepOfBlockedRunCancels;
    /// <summary>#2302: Ohne geänderte Unit lief die Prüfung nicht; sie meldet es als Schritt.</summary>
    [Test]
    procedure StepWithoutChangesDidNotRun;
    /// <summary>#3921: Fehlende Begleitänderungen als Warnung meldet die Prüfung, bricht aber auch bei block nicht
    /// ab; gefragt wird nur mit der Restzeit.</summary>
    [Test]
    procedure CoChangeWarningNeverBlocks;
    /// <summary>#3921: Mit Schweregrad Fehler zählen sie wie jeder Fehler, auch ohne geänderte Unit.</summary>
    [Test]
    procedure CoChangeErrorBlocksWithoutChangedUnits;
    /// <summary>#3921: Schalter aus, Clean oder Zeitlimit verbraucht: keine Frage an den Server.</summary>
    [Test]
    procedure CoChangeNotAskedWhenOffOrTimedOut;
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
  Atlas.IDE.BuildPipeline.Pipeline.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.CoChange,
  Atlas.IDE.BuildPipeline.Pipeline.Gate;

const
  cProjectFile = 'C:\P\Kasse.dproj';
  cMainUnit = 'C:\P\Main.pas';
  cDataUnit = 'C:\P\Daten.pas';
  cOutcomeNames: array[TAtlasGateOutcome] of string = ('passed', 'reported', 'blocked', 'overridden', 'timedOut');

function Project(AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProjectFile;
  Result.Kind := AKind;
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
end;

function UnitOf(const AFileName, AStamp: string; AModifiedAt: TDateTime): TAtlasGateUnit;
begin
  Result.FileName := AFileName;
  Result.Stamp := AStamp;
  Result.ModifiedAt := AModifiedAt;
end;

function Problem(ASeverity: TAtlasProblemSeverity; const ACode, ASource: string; ALine: Integer): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Source := ASource;
  Result.StartLine := ALine;
  Result.Message := ACode;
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
    Grants: TAtlasGateOverrideGrants;
    Asked: string;
    /// <summary>#2639: je Meldung „Y“, wenn Atlas nach dem Abbruch fragt, sonst „N“.</summary>
    ReportAsking: string;
    /// <summary>#3921: build.gateCoChange, die Antwort des Servers und die gestellten Fragen (Restzeit in ms).
    /// </summary>
    CoChange: Boolean;
    CoChangeAnswer: TAtlasGateCoChangeAnswer;
    CoChangeAsked: string;
    /// <summary>#3921: offene Begleitänderungen, die der Schritt bekommt.</summary>
    StepCoChange: Integer;
    constructor Create;
    destructor Destroy; override;
    function Make: TAtlasCompileEvents;
    /// <summary>Prüft AFileName wie der Server mit Zeitlimit: höchstens ATimeoutMs warten.</summary>
    function CheckFile(const AFileName: string; ATimeoutMs: Integer; out AProblems: TArray<TAtlasProblem>): Boolean;
    /// <summary>Hält die Frage „Build blockiert“ fest.</summary>
    procedure Ask(const AAsk: TAtlasGateOverrideAsk);
    function SettingsFor(const AProject: TAtlasCompileProject): TAtlasGateSettings;
    /// <summary>Prüfung der Begleitänderungen mit CoChangeAnswer als Antwort (#3921).</summary>
    function CoChangeCheck: TAtlasGateCoChange;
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
  Grants.Free;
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
    function(const AProject: TAtlasCompileProject): TAtlasGateSettings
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
  mParticipant.CoChange := CoChangeCheck;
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

function TGateRun.SettingsFor(const AProject: TAtlasCompileProject): TAtlasGateSettings;
var
  mPlain: TAtlasGateSettings;
begin
  mPlain := TAtlasGateSettings.Create(Gate, TimeoutMs);
  Result := mPlain.WithLevel(TAtlasGateBranches.Resolve(TAtlasGateBranches.Parse(Mapping), Branch, mPlain.Gate))
    .WithOverride(OverrideOffered).WithCoChange(CoChange);
end;

function TGateRun.CoChangeCheck: TAtlasGateCoChange;
begin
  Result := TAtlasGateCoChange.Create(
    function(const AProject: TAtlasCompileProject; ATimeoutMs: Integer; out AAnswer: TAtlasGateCoChangeAnswer): Boolean
    begin
      CoChangeAsked := CoChangeAsked + IntToStr(ATimeoutMs) + ' ';
      AAnswer := CoChangeAnswer;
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

{ TAtlasBuildGateTests }

procedure TAtlasBuildGateTests.AppliesOnlyToUserMakeAndBuild;
var
  mSettings: TAtlasGateSettings;
  mInfo: TAtlasCompileProject;
begin
  mSettings := TAtlasGateSettings.Create('warn', 300);
  Assert.IsTrue(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Make)));
  Assert.IsTrue(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Build)));
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Check)), 'Syntaxprüfung');
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Clean)), 'Clean');
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.MakeUnit)), 'eine Unit');
  mInfo := Project(TAtlasCompileKind.Make);
  mInfo.Background := True;
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, mInfo), 'Hintergrundprüfung #548');
  mInfo := Project(TAtlasCompileKind.Make);
  mInfo.RequestedBy := 'mcp';
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, mInfo), 'Auftrag von Claude Code #261');
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(TAtlasGateSettings.Create('off', 300), Project(TAtlasCompileKind.Make)),
    'build.gate = off');
end;

procedure TAtlasBuildGateTests.SettingsClampTimeout;
begin
  Assert.AreEqual(TAtlasBuildPipelineSettings.cGateMinTimeoutMs, TAtlasGateSettings.Create('block', 0).TimeoutMs);
  Assert.AreEqual(TAtlasBuildPipelineSettings.cGateMaxTimeoutMs, TAtlasGateSettings.Create('block', 999999).TimeoutMs);
  Assert.AreEqual(300, TAtlasGateSettings.Create('block', 300).TimeoutMs);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, TAtlasGateSettings.Create('BLOCK', 300).Gate);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, TAtlasGateSettings.Create('streng', 300).Gate);
end;

procedure TAtlasBuildGateTests.ChangedUnitsByStampOrOutputTime;
var
  mRemembered: TDictionary<string, string>;
  mUnits: TAtlasGateUnits;
  mChanged: TArray<string>;
begin
  mUnits := [UnitOf(cMainUnit, 'd:100', 100), UnitOf(cDataUnit, 'd:50', 50)];
  // Ohne Ausgabedatei: alles geändert.
  mChanged := TAtlasBuildGateCheck.Changed(mUnits, nil, 0);
  Assert.AreEqual(2, Integer(Length(mChanged)));
  // Ausgabedatei von 80: nur Main ist neuer.
  mChanged := TAtlasBuildGateCheck.Changed(mUnits, nil, 80);
  Assert.AreEqual(1, Integer(Length(mChanged)));
  Assert.AreEqual(cMainUnit, mChanged[0]);
  mRemembered := TDictionary<string, string>.Create;
  try
    mRemembered.Add(UpperCase(cMainUnit), 'd:100');
    mRemembered.Add(UpperCase(cDataUnit), 'd:40');
    // Gemerkter Stand gewinnt über die Zeit: Main gleich, Daten anders (auch wenn älter als die Ausgabe).
    mChanged := TAtlasBuildGateCheck.Changed(mUnits, mRemembered, 80);
    Assert.AreEqual(1, Integer(Length(mChanged)));
    Assert.AreEqual(cDataUnit, mChanged[0]);
  finally
    mRemembered.Free;
  end;
end;

procedure TAtlasBuildGateTests.OnlyErrorsCount;
var
  mItem: TAtlasProblem;
begin
  Assert.IsTrue(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 1)));
  Assert.IsTrue(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Error, 'x', TAtlasProblem.cConfirmedSource,
    1)), 'Atlas-Befund, vom Compiler bestätigt');
  Assert.IsFalse(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Warning, 'x', 'Atlas', 1)));
  Assert.IsFalse(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Hint, 'x', 'Atlas', 1)));
  Assert.IsFalse(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Error, 'E2003', 'dcc', 1)),
    'Compilermeldung des vorigen Builds');
  mItem := Problem(TAtlasProblemSeverity.Error, 'x', 'Atlas', 1);
  mItem.Unnecessary := True;
  Assert.IsFalse(TAtlasBuildGateCheck.Counts(mItem), 'inaktiver Bereich');
end;

procedure TAtlasBuildGateTests.BlockStopsCompileOnSyntaxError;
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

procedure TAtlasBuildGateTests.WarnReportsAndCompiles;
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

procedure TAtlasBuildGateTests.WarningNeverBlocks;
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

procedure TAtlasBuildGateTests.SecondCompileWithinOverrideRuns;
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

procedure TAtlasBuildGateTests.SlowCheckStopsAtTimeout;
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

procedure TAtlasBuildGateTests.TimeoutNotifiedOncePerSession;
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

procedure TAtlasBuildGateTests.RemembersStampsOnlyAfterSuccess;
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

procedure TAtlasBuildGateTests.BranchMappingMakesGateStricter;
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

procedure TAtlasBuildGateTests.BranchMappingCanTurnTheCheckOff;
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

procedure TAtlasBuildGateTests.NoMatchKeepsGateWithoutBranch;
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

procedure TAtlasBuildGateTests.SettingsCarryTheLevel;
var
  mSettings: TAtlasGateSettings;
begin
  mSettings := TAtlasGateSettings.Create('off', 300);
  Assert.IsFalse(mSettings.Level.ByBranch, 'ohne Zuordnung');
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, mSettings.Level.Gate);
  mSettings := mSettings.WithLevel(TAtlasGateBranches.Resolve(TAtlasGateBranches.Parse('release/*=block'),
    'release/2.0', mSettings.Gate));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mSettings.Gate);
  Assert.AreEqual('release/2.0', mSettings.Level.Branch);
  Assert.AreEqual(300, mSettings.TimeoutMs, 'das Zeitlimit bleibt');
  Assert.IsTrue(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Make)));
end;

procedure TAtlasBuildGateTests.StepOfBlockedRunCancels;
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

procedure TAtlasBuildGateTests.StepWithoutChangesDidNotRun;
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

procedure TAtlasBuildGateTests.CoChangeWarningNeverBlocks;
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
      Assert.AreEqual('200 ', mRun.CoChangeAsked, 'nur die Restzeit des gemeinsamen Zeitlimits');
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

procedure TAtlasBuildGateTests.CoChangeErrorBlocksWithoutChangedUnits;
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

procedure TAtlasBuildGateTests.CoChangeNotAskedWhenOffOrTimedOut;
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
      mRun.CheckMs := 900;
      mRun.Units := [UnitOf(cMainUnit, 'b:1', 100)];
      Assert.IsFalse(mEvents.BeforeCompile(Project(TAtlasCompileKind.Make), False, mReason), 'Zeitlimit verbraucht');
      Assert.AreEqual('', mRun.CoChangeAsked);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasBuildGateTests.StepAfterEarlierCancelIsSkipped;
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

procedure TAtlasBuildGateTests.NoStepWhenGateIsOff;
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

procedure TAtlasBuildGateTests.OverrideOfferedAsksAfterTheCancelInsteadOfSilentOverride;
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

procedure TAtlasBuildGateTests.WithoutTheSettingThereIsNoQuestion;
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

procedure TAtlasBuildGateTests.GrantLetsExactlyOneBuildRun;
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
      Assert.AreEqual(1, Integer(Length(mRun.Asked.Split(['|']))) - 1, 'der übersteuerte Build fragt nicht noch einmal');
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

procedure TAtlasBuildGateTests.GrantEndsWhenAnotherParticipantCancels;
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
  TDUnitX.RegisterTestFixture(TAtlasBuildGateTests);

end.
