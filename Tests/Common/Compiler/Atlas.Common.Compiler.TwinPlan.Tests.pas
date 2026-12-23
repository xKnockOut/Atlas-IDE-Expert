unit Atlas.Common.Compiler.TwinPlan.Tests;

// Tests des Ablaufplans des Bau-Zwillings (#2303): Wahl des Wegs nach Compiler und Edition, Ziele und Auslöser
// aus den Einstellungen, Reihenfolge der Schritte (Ziele × Projekte, Tests zuletzt), Überspringen abhängiger
// Projekte nach einem Fehler, Urteil nach der 0/0/0-Regel, Abbruch, Auslöser-Entscheidung (gleicher Stand,
// neuer Stand während des Laufs) und Schlüssel des Stands.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Compiler.TwinPlan;

type
  [TestFixture]
  TTwinPlanTests = class
  private
    function Plan(const ADepends: TTwinDependsFunc): TTwinPlan;
  public
    [Test]
    procedure CommandLineCompilerUsesDcc;
    [Test]
    procedure StarterEditionUsesSecondIdeWhenAllowed;
    [Test]
    procedure BackendOffNeverStartsSecondIde;
    [Test]
    procedure WithoutPermissionThereIsNoWayAndNoGuess;
    [Test]
    procedure WishForCompilerNeverStartsSecondIde;
    [Test]
    procedure WishForIdeIgnoresCompiler;
    [Test]
    procedure ReasonNamesTheWayOut;
    /// <summary>Der Grund rät nur zu einem Weg, der dann auch baut.</summary>
    [Test]
    procedure AdviceNamesOnlyWaysThatBuild;
    /// <summary>Der Grund nennt auch die Schalter der Kommandozeile.</summary>
    [Test]
    procedure ReasonNamesTheSwitches;
    [Test]
    procedure ParsesWish;
    [Test]
    procedure ParsesTargetsAndDropsInvalidOnes;
    [Test]
    procedure ParsesTrigger;
    [Test]
    procedure VerdictFollowsZeroZeroZero;
    [Test]
    procedure StepsRunTargetByTargetWithTestsLast;
    [Test]
    procedure ErrorSkipsDependentsOfSameTarget;
    [Test]
    procedure WithoutDependencyInfoAllLaterProjectsAreSkipped;
    [Test]
    procedure TransitiveDependenciesAreFollowed;
    /// <summary>Kreise und viele Wege zum selben Projekt halten die Suche nicht auf.</summary>
    [Test]
    procedure CyclesAreFollowedOnce;
    [Test]
    procedure TestsAreSkippedAfterAnyFailure;
    [Test]
    procedure RedTestsCountAsFailed;
    [Test]
    procedure SummarySucceedsOnlyWhenAllPassed;
    [Test]
    procedure CancelMarksOpenStepsAndIsIncomplete;
    [Test]
    procedure CoordinatorIgnoresSameStateAndRestartsOnNewOne;
    [Test]
    procedure AbortedRunMayBeStartedAgain;
    [Test]
    procedure SnapshotKeyIgnoresFileOrder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Compiler.Edition,
  Atlas.Common.Configuration.Contract;

function Targets(const AEntries: array of string): TArray<TTwinTarget>;
var
  mList: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mList, Length(AEntries));
  for mIndex := 0 to High(AEntries) do
  begin
    mList[mIndex] := AEntries[mIndex];
  end;
  Result := TTwinWays.ParseTargets(mList);
end;

function TTwinPlanTests.Plan(const ADepends: TTwinDependsFunc): TTwinPlan;
begin
  Result := TTwinPlan.Create(TArray<string>.Create('Common', 'Base', 'Search', 'Tracker'),
    Targets(['Win64/Debug', 'Win32/Debug']), 'Tests', ADepends);
end;

procedure TTwinPlanTests.CommandLineCompilerUsesDcc;
var
  mChoice: TTwinWayChoice;
begin
  mChoice := TTwinWays.Choose(TCompilerBackends.Choose(TCompilerBackendSetting.Auto, TCompilerEdition.CommandLine),
    TCompilerEdition.CommandLine, True);
  Assert.AreEqual(Ord(TTwinWay.Dcc), Ord(mChoice.Way));
  Assert.AreEqual('', mChoice.Reason);
end;

procedure TTwinPlanTests.StarterEditionUsesSecondIdeWhenAllowed;
var
  mChoice: TTwinWayChoice;
begin
  mChoice := TTwinWays.Choose(TCompilerBackends.Choose(TCompilerBackendSetting.Auto, TCompilerEdition.NoCommandLine),
    TCompilerEdition.NoCommandLine, True);
  Assert.AreEqual(Ord(TTwinWay.SecondIde), Ord(mChoice.Way));
end;

procedure TTwinPlanTests.BackendOffNeverStartsSecondIde;
var
  mChoice: TTwinWayChoice;
begin
  mChoice := TTwinWays.Choose(TCompilerBackends.Choose(TCompilerBackendSetting.Off, TCompilerEdition.CommandLine),
    TCompilerEdition.CommandLine, True);
  Assert.AreEqual(Ord(TTwinWay.None), Ord(mChoice.Way));
  Assert.AreNotEqual('', mChoice.Reason, 'Grund des Compilers');
end;

procedure TTwinPlanTests.WithoutPermissionThereIsNoWayAndNoGuess;
var
  mChoice: TTwinWayChoice;
begin
  mChoice := TTwinWays.Choose(TCompilerBackends.Choose(TCompilerBackendSetting.Auto, TCompilerEdition.NoCommandLine),
    TCompilerEdition.NoCommandLine, False);
  Assert.AreEqual(Ord(TTwinWay.None), Ord(mChoice.Way));
  Assert.AreNotEqual('', mChoice.Reason);
  mChoice := TTwinWays.Choose(TCompilerBackends.Choose(TCompilerBackendSetting.Auto, TCompilerEdition.Missing),
    TCompilerEdition.Missing, True);
  Assert.AreEqual(Ord(TTwinWay.SecondIde), Ord(mChoice.Way), 'ohne dcc: zweite IDE');
end;

/// <summary>Weg für den Wunsch AWish bei compiler.backend ASetting und der Ausgabe AEdition.</summary>
function Wished(AWish: TTwinWish; ASetting: TCompilerBackendSetting; AEdition: TCompilerEdition;
  ASecondIdeAllowed: Boolean): TTwinWayChoice;
begin
  Result := TTwinWays.ChooseWished(AWish, TCompilerBackends.Choose(ASetting, AEdition), AEdition, ASecondIdeAllowed);
end;

procedure TTwinPlanTests.WishForCompilerNeverStartsSecondIde;
var
  mChoice: TTwinWayChoice;
begin
  mChoice := Wished(TTwinWish.Compiler, TCompilerBackendSetting.Auto, TCompilerEdition.CommandLine, True);
  Assert.AreEqual(Ord(TTwinWay.Dcc), Ord(mChoice.Way));
  mChoice := Wished(TTwinWish.Compiler, TCompilerBackendSetting.Auto, TCompilerEdition.NoCommandLine, True);
  Assert.AreEqual(Ord(TTwinWay.None), Ord(mChoice.Way));
  Assert.Contains(mChoice.Reason, 'build.twin.way');
end;

procedure TTwinPlanTests.WishForIdeIgnoresCompiler;
var
  mChoice: TTwinWayChoice;
begin
  mChoice := Wished(TTwinWish.SecondIde, TCompilerBackendSetting.Auto, TCompilerEdition.CommandLine, True);
  Assert.AreEqual(Ord(TTwinWay.SecondIde), Ord(mChoice.Way));
  Assert.AreEqual('', mChoice.Reason);
  mChoice := Wished(TTwinWish.SecondIde, TCompilerBackendSetting.Off, TCompilerEdition.CommandLine, True);
  Assert.AreEqual(Ord(TTwinWay.SecondIde), Ord(mChoice.Way), 'compiler.backend gilt nur für den Compiler');
  mChoice := Wished(TTwinWish.SecondIde, TCompilerBackendSetting.Auto, TCompilerEdition.CommandLine, False);
  Assert.AreEqual(Ord(TTwinWay.None), Ord(mChoice.Way));
  Assert.Contains(mChoice.Reason, 'Build-Ide.ps1');
end;

procedure TTwinPlanTests.ReasonNamesTheWayOut;
var
  mChoice: TTwinWayChoice;
begin
  // Ohne Compiler und ohne Skript fehlt beides; der Satz nennt das Skript, denn das kann der Benutzer ändern.
  mChoice := Wished(TTwinWish.Auto, TCompilerBackendSetting.Auto, TCompilerEdition.NoCommandLine, False);
  Assert.AreEqual(Ord(TTwinWay.None), Ord(mChoice.Way));
  Assert.Contains(mChoice.Reason, 'Build-Ide.ps1');
  Assert.Contains(mChoice.Reason, TCompilerEditions.Describe(TCompilerEdition.NoCommandLine));
  // Der Compiler ist abgeschaltet: build.twin.way "ide" ist der Ausweg.
  mChoice := Wished(TTwinWish.Auto, TCompilerBackendSetting.Off, TCompilerEdition.CommandLine, True);
  Assert.AreEqual(Ord(TTwinWay.None), Ord(mChoice.Way));
  Assert.Contains(mChoice.Reason, 'compiler.backend');
  Assert.Contains(mChoice.Reason, 'build.twin.way');
end;

procedure TTwinPlanTests.AdviceNamesOnlyWaysThatBuild;
var
  mChoice: TTwinWayChoice;
begin
  // Bei abgeschaltetem Compiler baut "auto" ebenso wenig; der Rat führte nur zur nächsten Ablehnung.
  mChoice := Wished(TTwinWish.Compiler, TCompilerBackendSetting.Off, TCompilerEdition.Unknown, True);
  Assert.AreEqual(Ord(TTwinWay.None), Ord(mChoice.Way));
  Assert.Contains(mChoice.Reason, 'compiler.backend');
  Assert.Contains(mChoice.Reason, '"ide"');
  Assert.DoesNotContain(mChoice.Reason, '"auto"');
  mChoice := Wished(TTwinWish.Compiler, TCompilerBackendSetting.Auto, TCompilerEdition.NoCommandLine, True);
  Assert.Contains(mChoice.Reason, '"auto"');
end;

procedure TTwinPlanTests.ReasonNamesTheSwitches;
const
  cAuto = TCompilerBackendSetting.Auto;
begin
  // AtlasServer --build liest nur Schalter, build.twin.* gibt es nur im Plugin.
  Assert.Contains(Wished(TTwinWish.SecondIde, cAuto, TCompilerEdition.CommandLine, False).Reason, '--build-script');
  Assert.Contains(Wished(TTwinWish.Auto, cAuto, TCompilerEdition.NoCommandLine, False).Reason, '--build-script');
  Assert.Contains(Wished(TTwinWish.Compiler, cAuto, TCompilerEdition.NoCommandLine, True).Reason, '--build-way');
  Assert.Contains(Wished(TTwinWish.Auto, TCompilerBackendSetting.Off, TCompilerEdition.Unknown, True).Reason,
    '--build-way');
end;

procedure TTwinPlanTests.ParsesWish;
var
  mWish: TTwinWish;
begin
  Assert.IsTrue(TTwinWays.TryParseWish('', mWish));
  Assert.AreEqual(Ord(TTwinWish.Auto), Ord(mWish));
  Assert.IsTrue(TTwinWays.TryParseWish(' Compiler ', mWish));
  Assert.AreEqual(Ord(TTwinWish.Compiler), Ord(mWish));
  Assert.IsTrue(TTwinWays.TryParseWish('ide', mWish));
  Assert.AreEqual(Ord(TTwinWish.SecondIde), Ord(mWish));
  Assert.IsFalse(TTwinWays.TryParseWish('dcc', mWish));
end;

procedure TTwinPlanTests.ParsesTargetsAndDropsInvalidOnes;
var
  mTargets: TArray<TTwinTarget>;
begin
  mTargets := Targets([' Win64 / Debug ', 'win64/debug', 'Win32', '/Release', 'Win32/Release', '']);
  Assert.AreEqual(2, Integer(Length(mTargets)));
  Assert.AreEqual('Win64/Debug', mTargets[0].Text);
  Assert.AreEqual('Win32/Release', mTargets[1].Text);
  Assert.AreEqual(0, Integer(Length(Targets([]))));
end;

procedure TTwinPlanTests.ParsesTrigger;
begin
  Assert.AreEqual(Ord(TTwinTrigger.Commit), Ord(TTwinWays.ParseTrigger('Commit')));
  Assert.AreEqual(Ord(TTwinTrigger.Idle), Ord(TTwinWays.ParseTrigger(' idle ')));
  Assert.AreEqual(Ord(TTwinTrigger.Manual), Ord(TTwinWays.ParseTrigger('manual')));
  Assert.AreEqual(Ord(TTwinTrigger.Manual), Ord(TTwinWays.ParseTrigger('später')), 'unbekannt: manuell');
  Assert.AreEqual('idle', TTwinWays.TriggerText(TTwinTrigger.Idle));
  Assert.AreEqual('commit', TTwinWays.TriggerText(TTwinTrigger.Commit));
  Assert.AreEqual('manual', TTwinWays.TriggerText(TTwinTrigger.Manual));
end;

procedure TTwinPlanTests.VerdictFollowsZeroZeroZero;
begin
  Assert.AreEqual(Ord(TTwinVerdict.Passed), Ord(TTwinWays.VerdictOf(0, 0, 0)));
  Assert.AreEqual(Ord(TTwinVerdict.Findings), Ord(TTwinWays.VerdictOf(0, 1, 0)));
  Assert.AreEqual(Ord(TTwinVerdict.Findings), Ord(TTwinWays.VerdictOf(0, 0, 3)));
  Assert.AreEqual(Ord(TTwinVerdict.Failed), Ord(TTwinWays.VerdictOf(1, 5, 5)));
end;

procedure TTwinPlanTests.StepsRunTargetByTargetWithTestsLast;
var
  mPlan: TTwinPlan;
  mIndex: Integer;
begin
  mPlan := Plan(nil);
  try
    Assert.AreEqual(9, Integer(mPlan.Count), '2 Ziele × 4 Projekte + Tests');
    Assert.AreEqual('Common', mPlan.Step(0).Project);
    Assert.AreEqual('Win64/Debug', mPlan.Step(0).Target.Text);
    Assert.AreEqual('Win32/Debug', mPlan.Step(4).Target.Text);
    Assert.AreEqual('Tests', mPlan.Step(8).Project);
    Assert.IsTrue(mPlan.Step(8).IsTests);
    Assert.AreEqual('Win64/Debug', mPlan.Step(8).Target.Text, 'Tests mit dem ersten Ziel');
    Assert.IsTrue(mPlan.Next(mIndex));
    Assert.AreEqual(0, mIndex);
    mPlan.Start(0);
    Assert.AreEqual(Ord(TTwinStepState.Running), Ord(mPlan.Step(0).State));
    Assert.IsTrue(mPlan.Next(mIndex));
    Assert.AreEqual(0, mIndex, 'laufender Schritt steht noch an');
    mPlan.Report(0, 0, 0, 0, 1200);
    Assert.IsTrue(mPlan.Next(mIndex));
    Assert.AreEqual(1, mIndex);
    Assert.AreEqual(Ord(TTwinVerdict.Passed), Ord(mPlan.Step(0).Verdict));
    Assert.AreEqual(Int64(1200), mPlan.Step(0).DurationMs);
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.ErrorSkipsDependentsOfSameTarget;
var
  mPlan: TTwinPlan;
  mIndex: Integer;
begin
  // Search verwendet Base; Tracker nur Common.
  mPlan := Plan(
    function(const AProject: string): TArray<string>
    begin
      Result := nil;
      if AProject = 'Base' then
      begin
        Result := TArray<string>.Create('Common');
      end
      else if AProject = 'Search' then
      begin
        Result := TArray<string>.Create('Base');
      end
      else if AProject = 'Tracker' then
      begin
        Result := TArray<string>.Create('Common');
      end;
    end);
  try
    mPlan.Report(0, 0, 0, 0, 10);
    mPlan.Report(1, 2, 0, 0, 10);
    Assert.AreEqual(Ord(TTwinStepState.Skipped), Ord(mPlan.Step(2).State), 'Search hängt von Base ab');
    Assert.AreEqual('Base', mPlan.Step(2).SkippedBecause);
    Assert.AreEqual(Ord(TTwinStepState.Pending), Ord(mPlan.Step(3).State), 'Tracker hängt nur von Common ab');
    Assert.AreEqual(Ord(TTwinStepState.Pending), Ord(mPlan.Step(5).State), 'anderes Ziel: Base dort noch offen');
    Assert.AreEqual(Ord(TTwinStepState.Skipped), Ord(mPlan.Step(8).State), 'Tests hängen von allem ab');
    Assert.IsTrue(mPlan.Next(mIndex));
    Assert.AreEqual(3, mIndex);
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.WithoutDependencyInfoAllLaterProjectsAreSkipped;
var
  mPlan: TTwinPlan;
begin
  mPlan := Plan(nil);
  try
    mPlan.Report(1, 1, 0, 0, 10);
    Assert.AreEqual(Ord(TTwinStepState.Skipped), Ord(mPlan.Step(2).State));
    Assert.AreEqual(Ord(TTwinStepState.Skipped), Ord(mPlan.Step(3).State));
    Assert.AreEqual(Ord(TTwinStepState.Pending), Ord(mPlan.Step(4).State), 'anderes Ziel läuft weiter');
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.TransitiveDependenciesAreFollowed;
var
  mPlan: TTwinPlan;
begin
  // Tracker → Search → Base: fällt Base aus, entfällt auch Tracker; ein Kreis hält nicht auf.
  mPlan := Plan(
    function(const AProject: string): TArray<string>
    begin
      Result := nil;
      if AProject = 'Tracker' then
      begin
        Result := TArray<string>.Create('Search');
      end
      else if AProject = 'Search' then
      begin
        Result := TArray<string>.Create('Base', 'Tracker');
      end;
    end);
  try
    mPlan.Report(1, 1, 0, 0, 10);
    Assert.AreEqual(Ord(TTwinStepState.Skipped), Ord(mPlan.Step(2).State));
    Assert.AreEqual(Ord(TTwinStepState.Skipped), Ord(mPlan.Step(3).State));
    Assert.AreEqual('Base', mPlan.Step(3).SkippedBecause);
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.CyclesAreFollowedOnce;
var
  mAsked: Integer;
  mPlan: TTwinPlan;
  mTarget: TTwinTarget;
begin
  mAsked := 0;
  mTarget := Default(TTwinTarget);
  mTarget.Platform := 'Win64';
  mPlan := TTwinPlan.Create(['X', 'A', 'B', 'C'], TArray<TTwinTarget>.Create(mTarget), '',
    function(const AProject: string): TArray<string>
    begin
      Inc(mAsked);
      Result := nil;
      if AProject <> 'X' then
      begin
        Result := ['A', 'B', 'C'];
      end;
    end);
  try
    mPlan.Report(0, 1, 0, 0, 0);
    Assert.AreEqual(Ord(TTwinStepState.Pending), Ord(mPlan.Step(3).State), 'niemand braucht X');
    Assert.IsTrue(mAsked <= 12, IntToStr(mAsked) + ' Fragen');
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.TestsAreSkippedAfterAnyFailure;
var
  mPlan: TTwinPlan;
begin
  mPlan := Plan(
    function(const AProject: string): TArray<string>
    begin
      Result := nil;
    end);
  try
    mPlan.Report(3, 1, 0, 0, 10);
    Assert.AreEqual(Ord(TTwinStepState.Skipped), Ord(mPlan.Step(8).State));
    Assert.AreEqual('Tracker', mPlan.Step(8).SkippedBecause);
    Assert.AreEqual(Ord(TTwinStepState.Pending), Ord(mPlan.Step(2).State), 'ohne Abhängigkeit unberührt');
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.RedTestsCountAsFailed;
var
  mPlan: TTwinPlan;
begin
  mPlan := Plan(nil);
  try
    mPlan.ReportTests(8, 98, 100, 5000);
    Assert.AreEqual(Ord(TTwinVerdict.Failed), Ord(mPlan.Step(8).Verdict));
    Assert.AreEqual(98, mPlan.Step(8).TestsPassed);
    Assert.AreEqual(100, mPlan.Step(8).TestsTotal);
    mPlan.ReportTests(8, 100, 100, 5000);
    Assert.AreEqual(Ord(TTwinVerdict.Passed), Ord(mPlan.Step(8).Verdict));
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.SummarySucceedsOnlyWhenAllPassed;
var
  mPlan: TTwinPlan;
  mIndex: Integer;
  mSummary: TTwinSummary;
begin
  mPlan := Plan(nil);
  try
    Assert.IsFalse(mPlan.Summary.Complete);
    for mIndex := 0 to 7 do
    begin
      mPlan.Report(mIndex, 0, 0, 0, 10);
    end;
    mPlan.ReportTests(8, 5, 5, 10);
    mSummary := mPlan.Summary;
    Assert.IsTrue(mSummary.Complete);
    Assert.IsTrue(mSummary.Succeeded);
    Assert.AreEqual(9, mSummary.Finished);
  finally
    mPlan.Free;
  end;
  mPlan := Plan(nil);
  try
    mPlan.Report(0, 3, 0, 0, 10);
    mSummary := mPlan.Summary;
    Assert.AreEqual(1, mSummary.Failed);
    Assert.AreEqual(3, mSummary.Errors);
    Assert.AreEqual(4, mSummary.Skipped, 'Base, Search, Tracker und Tests');
    Assert.IsFalse(mSummary.Succeeded);
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.CancelMarksOpenStepsAndIsIncomplete;
var
  mPlan: TTwinPlan;
  mIndex: Integer;
begin
  mPlan := Plan(nil);
  try
    mPlan.Report(0, 0, 0, 0, 10);
    mPlan.Start(1);
    mPlan.Cancel;
    Assert.AreEqual(Ord(TTwinStepState.Done), Ord(mPlan.Step(0).State), 'Fertiges bleibt');
    Assert.AreEqual(Ord(TTwinStepState.Cancelled), Ord(mPlan.Step(1).State));
    Assert.AreEqual(Ord(TTwinStepState.Cancelled), Ord(mPlan.Step(8).State));
    Assert.IsFalse(mPlan.Next(mIndex));
    Assert.IsFalse(mPlan.Summary.Complete);
    Assert.IsFalse(mPlan.Summary.Succeeded);
  finally
    mPlan.Free;
  end;
end;

procedure TTwinPlanTests.CoordinatorIgnoresSameStateAndRestartsOnNewOne;
var
  mCoordinator: TTwinCoordinator;
begin
  mCoordinator := TTwinCoordinator.Create;
  try
    Assert.AreEqual(Ord(TTwinAction.Start), Ord(mCoordinator.Trigger('a')));
    Assert.IsTrue(mCoordinator.Running);
    Assert.AreEqual(Ord(TTwinAction.Ignore), Ord(mCoordinator.Trigger('a')), 'derselbe Stand läuft schon');
    Assert.AreEqual(Ord(TTwinAction.Restart), Ord(mCoordinator.Trigger('b')), 'neuer Stand: abbrechen, neu');
    mCoordinator.Finished;
    Assert.IsFalse(mCoordinator.Running);
    Assert.AreEqual(Ord(TTwinAction.Ignore), Ord(mCoordinator.Trigger('b')), 'fertig und unverändert');
    Assert.AreEqual(Ord(TTwinAction.Start), Ord(mCoordinator.Trigger('c')));
  finally
    mCoordinator.Free;
  end;
end;

procedure TTwinPlanTests.AbortedRunMayBeStartedAgain;
var
  mCoordinator: TTwinCoordinator;
begin
  mCoordinator := TTwinCoordinator.Create;
  try
    Assert.AreEqual(Ord(TTwinAction.Start), Ord(mCoordinator.Trigger('a')));
    mCoordinator.Aborted;
    Assert.AreEqual(Ord(TTwinAction.Start), Ord(mCoordinator.Trigger('a')));
  finally
    mCoordinator.Free;
  end;
end;

procedure TTwinPlanTests.SnapshotKeyIgnoresFileOrder;
begin
  Assert.AreEqual(TTwinSnapshot.Key('abc', TArray<string>.Create('a.pas|1', 'b.pas|2')),
    TTwinSnapshot.Key('abc', TArray<string>.Create('b.pas|2', 'a.pas|1')));
  Assert.AreNotEqual(TTwinSnapshot.Key('abc', TArray<string>.Create('a.pas|1')),
    TTwinSnapshot.Key('abc', TArray<string>.Create('a.pas|2')));
  Assert.AreNotEqual(TTwinSnapshot.Key('abc', nil), TTwinSnapshot.Key('abd', nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TTwinPlanTests);

end.
