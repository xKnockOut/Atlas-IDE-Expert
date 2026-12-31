unit Atlas.IDE.Tests.Testing.Internals.Bisect.Tests;

// Tests der Suche nach dem Verursacher eines reihenfolgeabhängigen Fehlschlags (#2400) ohne IDE: Die Halbierung läuft
// gegen ein Orakel („der Zieltest ist rot, wenn alle Verursacher in der Menge der Vorgänger sind“), geprüft werden
// einzelner Verursacher, Paar, Dreiergruppe, kein Verursacher, nicht reproduzierbar, Wiederholung je Schritt, Abbruch
// und die Zahl der Läufe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestBisectTests = class
  public
    [Test]
    procedure FindsASingleCulpritAtAnyPosition;
    [Test]
    procedure NeedsAboutLogarithmicManyRuns;
    [Test]
    procedure FindsPairInDifferentHalves;
    [Test]
    procedure FindsPairInTheSameHalf;
    [Test]
    procedure FindsTripleAsSmallestGroup;
    [Test]
    procedure NoRunNamesTheSameSetTwice;
    [Test]
    procedure TargetFailingAloneIsNotOrderDependent;
    [Test]
    procedure GreenWithAllPredecessorsIsNotReproducible;
    [Test]
    procedure WidensToTestsAfterTheTargetOnce;
    [Test]
    procedure FindsCulpritAmongTheWidenedTests;
    [Test]
    procedure NoPredecessorsEndsWithoutRuns;
    [Test]
    procedure SinglePredecessorIsTheCulpritWithoutExtraRun;
    [Test]
    procedure RunsAlwaysEndWithTheTargetAndKeepTheOrder;
    [Test]
    procedure DuplicatesAndTheTargetAreDropped;
    [Test]
    procedure RepeatsGiveAFlakyCulpritMoreChances;
    [Test]
    procedure RepeatsStopAtTheFirstRedRun;
    [Test]
    procedure GroupThatTurnsGreenIsUnstable;
    [Test]
    procedure CancelStopsTheSearch;
    [Test]
    procedure PlannedRunsGrowWithTheCandidates;
    [Test]
    procedure ReportAfterTheEndChangesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.Lists,
  Atlas.IDE.Tests.Testing.Internals.Bisect,
  Atlas.IDE.Tests.Testing.Internals.BisectGroup;

type
  /// <summary>Ist der Zieltest bei den Namen ANames rot (Zieltest steht am Ende)?</summary>
  TOracle = reference to function(const ANames: TArray<string>): Boolean;

const
  cTarget = 'Unit.Z.Target';

function Predecessors(ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to ACount do
  begin
    Result := Result + [Format('Unit.A.T%.4d', [mIndex])];
  end;
end;

/// <summary>Rot, wenn alle Verursacher ACulprits unter den Namen sind.</summary>
function RedWith(const ACulprits: TArray<string>): TOracle;
var
  mCulprits: TArray<string>;
begin
  mCulprits := ACulprits;
  Result :=
    function(const ANames: TArray<string>): Boolean
    var
      mCulprit: string;
    begin
      Result := True;
      for mCulprit in mCulprits do
      begin
        Result := Result and TTestLists.Contains(ANames, mCulprit);
      end;
    end;
end;

/// <summary>Spielt die Suche gegen AOracle ab; die Namen jedes Laufs landen in ALog. Gibt die Zahl der Läufe zurück.
/// </summary>
function Play(ABisect: TAtlasTestBisect; const AOracle: TOracle; var ALog: TArray<TArray<string>>): Integer;
var
  mNames: TArray<string>;
begin
  Result := 0;
  ALog := nil;
  while ABisect.NextNames(mNames) do
  begin
    ALog := ALog + [mNames];
    Inc(Result);
    ABisect.Report(AOracle(mNames));
    Assert.IsTrue(Result < 1000, 'die Suche endet');
  end;
end;

function Joined(const ANames: TArray<string>): string;
begin
  Result := string.Join('|', ANames);
end;

procedure TAtlasTestBisectTests.FindsASingleCulpritAtAnyPosition;
var
  mIndex: Integer;
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mPredecessors: TArray<string>;
begin
  mPredecessors := Predecessors(37);
  for mIndex in [0, 1, 18, 35, 36] do
  begin
    mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
    try
      Play(mBisect, RedWith([mPredecessors[mIndex]]), mLog);
      Assert.AreEqual(Ord(TAtlasBisectOutcome.Culprit), Ord(mBisect.Outcome), 'Position ' + IntToStr(mIndex));
      Assert.AreEqual(1, Integer(Length(mBisect.Culprits)));
      Assert.AreEqual(mPredecessors[mIndex], mBisect.Culprits[0]);
    finally
      mBisect.Free;
    end;
  end;
end;

procedure TAtlasTestBisectTests.NeedsAboutLogarithmicManyRuns;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mPredecessors: TArray<string>;
begin
  mPredecessors := Predecessors(1024);
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    // Allein, alle Vorgänger, zehn Halbierungen, eine Gegenprobe.
    Assert.AreEqual(13, Play(mBisect, RedWith([mPredecessors[700]]), mLog));
    Assert.AreEqual(mPredecessors[700], mBisect.Culprits[0]);
    Assert.AreEqual(13, mBisect.Runs);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.FindsPairInDifferentHalves;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mPredecessors: TArray<string>;
begin
  mPredecessors := Predecessors(20);
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    Play(mBisect, RedWith([mPredecessors[3], mPredecessors[15]]), mLog);
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Group), Ord(mBisect.Outcome));
    Assert.AreEqual(2, Integer(Length(mBisect.Culprits)));
    Assert.IsTrue(TTestLists.Contains(mBisect.Culprits, mPredecessors[3]));
    Assert.IsTrue(TTestLists.Contains(mBisect.Culprits, mPredecessors[15]));
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.FindsPairInTheSameHalf;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mPredecessors: TArray<string>;
begin
  mPredecessors := Predecessors(20);
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    Play(mBisect, RedWith([mPredecessors[2], mPredecessors[5]]), mLog);
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Group), Ord(mBisect.Outcome));
    Assert.AreEqual(Joined([mPredecessors[2], mPredecessors[5]]), Joined(mBisect.Culprits), 'in Reihenfolge der Läufe');
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.FindsTripleAsSmallestGroup;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mPredecessors: TArray<string>;
begin
  mPredecessors := Predecessors(40);
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    Play(mBisect, RedWith([mPredecessors[1], mPredecessors[22], mPredecessors[39]]), mLog);
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Group), Ord(mBisect.Outcome));
    Assert.AreEqual(Joined([mPredecessors[1], mPredecessors[22], mPredecessors[39]]), Joined(mBisect.Culprits));
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.NoRunNamesTheSameSetTwice;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mPredecessors: TArray<string>;
  mFirst, mSecond: Integer;
begin
  mPredecessors := Predecessors(16);
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    // Ein Paar zwingt zur vollständigen Suche; ihre Läufe wiederholen sich nicht.
    Play(mBisect, RedWith([mPredecessors[1], mPredecessors[14]]), mLog);
    for mFirst := 0 to High(mLog) do
    begin
      for mSecond := mFirst + 1 to High(mLog) do
      begin
        // Die Gegenprobe der Gruppe am Ende läuft bewusst noch einmal.
        if mSecond < High(mLog) then
        begin
          Assert.AreNotEqual(Joined(mLog[mFirst]), Joined(mLog[mSecond]),
            Format('Lauf %d und %d', [mFirst + 1, mSecond + 1]));
        end;
      end;
    end;
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.TargetFailingAloneIsNotOrderDependent;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(10), nil, 1);
  try
    Assert.AreEqual(1, Play(mBisect,
      function(const ANames: TArray<string>): Boolean
      begin
        Result := True;
      end, mLog));
    Assert.AreEqual(Ord(TAtlasBisectOutcome.FailsAlone), Ord(mBisect.Outcome));
    Assert.AreEqual(1, Integer(Length(mLog[0])), 'zuerst der Zieltest allein');
    Assert.AreEqual(cTarget, mLog[0][0]);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.GreenWithAllPredecessorsIsNotReproducible;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(10), nil, 1);
  try
    Assert.AreEqual(2, Play(mBisect,
      function(const ANames: TArray<string>): Boolean
      begin
        Result := False;
      end, mLog));
    Assert.AreEqual(Ord(TAtlasBisectOutcome.NotReproducible), Ord(mBisect.Outcome));
    Assert.AreEqual(11, Integer(Length(mLog[1])), 'zweiter Lauf: alle Vorgänger und der Zieltest');
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.WidensToTestsAfterTheTargetOnce;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(4), TArray<string>.Create('Unit.B.U1', 'Unit.B.U2'), 1);
  try
    Assert.AreEqual(3, Play(mBisect,
      function(const ANames: TArray<string>): Boolean
      begin
        Result := False;
      end, mLog));
    Assert.AreEqual(Ord(TAtlasBisectOutcome.NotReproducible), Ord(mBisect.Outcome));
    Assert.AreEqual(5, Integer(Length(mLog[1])), 'erst die Vorgänger laut Bericht');
    Assert.AreEqual(7, Integer(Length(mLog[2])), 'dann auch die Tests nach dem Zieltest');
    Assert.IsTrue(mBisect.Widened);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.FindsCulpritAmongTheWidenedTests;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
begin
  // Der Bericht nannte die Reihenfolge falsch: Der Verursacher stand dort hinter dem Zieltest.
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(4), TArray<string>.Create('Unit.B.U1', 'Unit.B.U2'), 1);
  try
    Play(mBisect, RedWith(['Unit.B.U2']), mLog);
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Culprit), Ord(mBisect.Outcome));
    Assert.AreEqual('Unit.B.U2', mBisect.Culprits[0]);
    Assert.IsTrue(mBisect.Widened);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.NoPredecessorsEndsWithoutRuns;
var
  mBisect: TAtlasTestBisect;
  mNames: TArray<string>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, nil, nil, 1);
  try
    Assert.IsFalse(mBisect.NextNames(mNames));
    Assert.AreEqual(Ord(TAtlasBisectOutcome.NoPredecessors), Ord(mBisect.Outcome));
    Assert.AreEqual(0, mBisect.Runs);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.SinglePredecessorIsTheCulpritWithoutExtraRun;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(1), nil, 1);
  try
    // Allein grün, mit dem einen Vorgänger rot: Dieser ist der Verursacher; eine Gegenprobe wäre derselbe Lauf.
    Assert.AreEqual(2, Play(mBisect, RedWith([Predecessors(1)[0]]), mLog));
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Culprit), Ord(mBisect.Outcome));
    Assert.AreEqual(Predecessors(1)[0], mBisect.Culprits[0]);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.RunsAlwaysEndWithTheTargetAndKeepTheOrder;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mRun: TArray<string>;
  mIndex: Integer;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(30), nil, 1);
  try
    Play(mBisect, RedWith([Predecessors(30)[9], Predecessors(30)[25]]), mLog);
    for mRun in mLog do
    begin
      Assert.AreEqual(cTarget, mRun[High(mRun)], 'der Zieltest steht am Ende');
      for mIndex := 1 to High(mRun) - 1 do
      begin
        Assert.IsTrue(mRun[mIndex - 1] < mRun[mIndex], 'Reihenfolge der Vorgänger bleibt');
      end;
    end;
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.DuplicatesAndTheTargetAreDropped;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, TArray<string>.Create('Unit.A.T1', cTarget, 'Unit.A.T1', 'Unit.A.T2'),
    TArray<string>.Create('Unit.A.T2'), 1);
  try
    Play(mBisect,
      function(const ANames: TArray<string>): Boolean
      begin
        Result := False;
      end, mLog);
    Assert.AreEqual(3, Integer(Length(mLog[1])), 'T1, T2 und der Zieltest, jeder einmal');
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.RepeatsGiveAFlakyCulpritMoreChances;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mPredecessors: TArray<string>;
  mCalls: Integer;
begin
  mPredecessors := Predecessors(8);
  mCalls := 0;
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 2);
  try
    // Der Verursacher wirkt nur bei jedem zweiten Lauf, der ihn enthält.
    Play(mBisect,
      function(const ANames: TArray<string>): Boolean
      begin
        Result := False;
        if TTestLists.Contains(ANames, mPredecessors[5]) then
        begin
          Inc(mCalls);
          Result := Odd(mCalls) = False;
        end;
      end, mLog);
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Culprit), Ord(mBisect.Outcome));
    Assert.AreEqual(mPredecessors[5], mBisect.Culprits[0]);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.RepeatsStopAtTheFirstRedRun;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(2), nil, 3);
  try
    // Ein roter Zieltest allein ist sofort entschieden; ein grüner wird dreimal geprüft.
    Assert.AreEqual(1, Play(mBisect,
      function(const ANames: TArray<string>): Boolean
      begin
        Result := True;
      end, mLog));
  finally
    mBisect.Free;
  end;
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(2), nil, 3);
  try
    Assert.AreEqual(6, Play(mBisect,
      function(const ANames: TArray<string>): Boolean
      begin
        Result := False;
      end, mLog), 'allein dreimal grün, mit allen dreimal grün');
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.GroupThatTurnsGreenIsUnstable;
var
  mBisect: TAtlasTestBisect;
  mLog: TArray<TArray<string>>;
  mPredecessors: TArray<string>;
  mSeen: string;
begin
  mPredecessors := Predecessors(8);
  mSeen := '';
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    // Jede Menge ist nur beim ersten Lauf rot: Die Gegenprobe der gefundenen Gruppe kommt grün zurück.
    Play(mBisect,
      function(const ANames: TArray<string>): Boolean
      var
        mKey: string;
      begin
        mKey := '<' + Joined(ANames) + '>';
        Result := TTestLists.Contains(ANames, mPredecessors[1]) and TTestLists.Contains(ANames, mPredecessors[6]) and
          (Pos(mKey, mSeen) = 0);
        mSeen := mSeen + mKey;
      end, mLog);
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Unstable), Ord(mBisect.Outcome));
    Assert.AreEqual(2, Integer(Length(mBisect.Culprits)), 'die gefundene Gruppe bleibt sichtbar');
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.CancelStopsTheSearch;
var
  mBisect: TAtlasTestBisect;
  mNames: TArray<string>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(10), nil, 1);
  try
    Assert.IsTrue(mBisect.NextNames(mNames));
    mBisect.Cancel;
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Cancelled), Ord(mBisect.Outcome));
    Assert.IsFalse(mBisect.NextNames(mNames));
    Assert.IsTrue(mBisect.Finished);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasTestBisectTests.PlannedRunsGrowWithTheCandidates;
var
  mSmall, mBig: TAtlasTestBisect;
begin
  mSmall := TAtlasTestBisect.Create(cTarget, Predecessors(8), nil, 1);
  mBig := TAtlasTestBisect.Create(cTarget, Predecessors(2000), nil, 1);
  try
    // Allein, alle, dann log2 Halbierungen und eine Gegenprobe.
    Assert.AreEqual(2 + 3 + 1, mSmall.Planned);
    Assert.AreEqual(2 + 11 + 1, mBig.Planned);
    Assert.AreEqual(8, mSmall.Candidates);
  finally
    mSmall.Free;
    mBig.Free;
  end;
end;

procedure TAtlasTestBisectTests.ReportAfterTheEndChangesNothing;
var
  mBisect: TAtlasTestBisect;
  mNames: TArray<string>;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(3), nil, 1);
  try
    mBisect.Cancel;
    mBisect.Report(True);
    Assert.AreEqual(Ord(TAtlasBisectOutcome.Cancelled), Ord(mBisect.Outcome));
    Assert.AreEqual(0, mBisect.Runs);
    Assert.IsFalse(mBisect.NextNames(mNames));
  finally
    mBisect.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestBisectTests);

end.
