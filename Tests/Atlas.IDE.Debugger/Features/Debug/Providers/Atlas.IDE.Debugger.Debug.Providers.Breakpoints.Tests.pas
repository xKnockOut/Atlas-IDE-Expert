unit Atlas.IDE.Debugger.Debug.Providers.Breakpoints.Tests;

// Tests der Composition für Haltepunkte (#3990): Sätze, Anker, Regeln, Prüfung und Methodenhaltepunkte, die das
// Hosting bekommt, rufen die passende Funktion der Internals.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugProvidersBreakpointsTests = class
  public
    /// <summary>Haltepunktsätze: Datei, JSON, Erfassen, Zweig, Auflösen, Plan wie TAtlasBreakpointSets.</summary>
    [Test]
    procedure SetsFollowInternals;
    /// <summary>Ablauf der Sätze (Zweig behalten, andere Sätze, Orte, Alter) wie TAtlasBreakpointSetFlow.</summary>
    [Test]
    procedure SetFlowFollowsInternals;
    /// <summary>Anker: externe Änderung, Reihenfolge, JSON und Ablauf wie die Internals.</summary>
    [Test]
    procedure AnchorsFollowInternals;
    /// <summary>Regeln: Entscheiden, Scharfschalten, JSON, Suchen, Setzen, Verschieben wie die Internals.</summary>
    [Test]
    procedure RulesFollowInternals;
    /// <summary>Prüfung: Abfrage, Antwort, nicht im Projekt, Sortierung wie TAtlasBreakpointCheck.</summary>
    [Test]
    procedure CheckFollowsInternals;
    /// <summary>Methodenhaltepunkte: Gruppe, Abfrage, Antwort, neue Treffer, Muster wie die Internals.</summary>
    [Test]
    procedure MethodsFollowInternals;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Anchors.Contract,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSetFlow,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Internals.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Internals.MethodGroupFlow,
  Atlas.IDE.Debugger.Debug.Providers.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Providers.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Providers.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Providers.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Providers.MethodBreakpoints;

const
  cSource = 'unit Kunden;'#13#10'implementation'#13#10'procedure Lies;'#13#10'begin'#13#10'  X := 1;'#13#10 +
    'end;'#13#10'end.';

function SourceText(const AFileName: string; out AText: string): Boolean;
begin
  AText := cSource;
  Result := True;
end;

procedure TAtlasDebugProvidersBreakpointsTests.SetsFollowInternals;
var
  mLogic: IAtlasBreakpointSetsLogic;
  mSet, mRead: TAtlasBreakpointSet;
  mResolved: TAtlasResolvedBreakpoints;
begin
  mLogic := TAtlasBreakpointSetsLogic.Create;
  Assert.AreEqual(TAtlasBreakpointSets.FileFor('C:\P', 'Import'), mLogic.FileFor('C:\P', 'Import'));
  mSet := Default(TAtlasBreakpointSet);
  mSet.Name := 'Import';
  mSet.Branch := 'main';
  mSet.Entries := [mLogic.Capture('C:\P\Kunden.pas', cSource, 5, TAtlasBreakpointProps.Default)];
  Assert.AreEqual('C:\P\Kunden.pas', mSet.Entries[0].FileName);
  Assert.AreEqual(TAtlasBreakpointSets.ToJson(mSet, 'C:\P'), mLogic.ToJson(mSet, 'C:\P'));
  Assert.IsTrue(mLogic.Parse(mLogic.ToJson(mSet, 'C:\P'), 'C:\P', 'Standard', mRead));
  Assert.AreEqual('Import', mRead.Name);
  Assert.AreEqual(1, Integer(Length(mRead.Entries)));
  Assert.IsFalse(mLogic.Parse('kein JSON', 'C:\P', 'Standard', mRead));
  Assert.AreEqual(TAtlasBreakpointSets.ForBranch([mSet], 'main'), mLogic.ForBranch([mSet], 'main'));
  Assert.AreEqual(-1, mLogic.ForBranch([mSet], 'fremd'));
  mResolved := mLogic.Resolve(mSet.Entries, SourceText);
  Assert.AreEqual(1, Integer(Length(mResolved)));
  Assert.AreEqual(TAtlasBreakpointSets.Resolve(mSet.Entries, SourceText)[0].Line, mResolved[0].Line);
  Assert.AreEqual(Integer(Length(TAtlasBreakpointSets.Plan(nil, mResolved, nil, True))),
    Integer(Length(mLogic.Plan(nil, mResolved, nil, True))));
  Assert.IsTrue(mLogic.Plan(nil, mResolved, nil, True)[0].Kind = TAtlasBreakpointSetActionKind.Create);
end;

procedure TAtlasDebugProvidersBreakpointsTests.SetFlowFollowsInternals;
var
  mLogic: IAtlasBreakpointSetsLogic;
  mSets: TAtlasBreakpointSetList;
  mPlaces: TStringList;
begin
  mLogic := TAtlasBreakpointSetsLogic.Create;
  SetLength(mSets, 2);
  mSets[0].Name := 'Import';
  mSets[0].Entries := [TAtlasBreakpointSets.Capture('C:\P\Kunden.pas', cSource, 5, TAtlasBreakpointProps.Default)];
  mSets[1].Name := 'Export';
  mSets[1].Branch := 'dev';
  mSets[1].Entries := [TAtlasBreakpointSets.Capture('C:\P\Kunden.pas', cSource, 3, TAtlasBreakpointProps.Default)];
  Assert.AreEqual(TAtlasBreakpointSetFlow.KeepBranch(mSets, 'Export', 'dev', 'main'),
    mLogic.KeepBranch(mSets, 'Export', 'dev', 'main'));
  Assert.AreEqual(TAtlasBreakpointSetFlow.KeepBranch(mSets, 'Neu', '', 'main'),
    mLogic.KeepBranch(mSets, 'Neu', '', 'main'));
  Assert.AreEqual(1, Integer(Length(mLogic.OthersOf(mSets, 0, True))));
  Assert.AreEqual(Integer(Length(TAtlasBreakpointSetFlow.OthersOf(mSets, 0, False))),
    Integer(Length(mLogic.OthersOf(mSets, 0, False))));
  mPlaces := TStringList.Create;
  try
    mLogic.FillPlaces(mPlaces, mSets, SourceText);
    Assert.IsTrue(mPlaces.Count > 0);
  finally
    mPlaces.Free;
  end;
  Assert.IsTrue(mLogic.PlacesStale(False, 10, 0, 1000));
  Assert.IsFalse(mLogic.PlacesStale(True, 10, 0, 1000));
  Assert.IsTrue(mLogic.PlacesStale(True, 5000, 0, 1000));
end;

procedure TAtlasDebugProvidersBreakpointsTests.AnchorsFollowInternals;
var
  mLogic: IAtlasBreakpointAnchorsLogic;
  mMoves: TAtlasAnchorMoves;
  mItems, mRead: TAtlasAnchoredBreakpoints;
  mSeen: TAtlasAnchorFileSeen;
  mOrphan: TAtlasAnchorOrphan;
begin
  mLogic := TAtlasBreakpointAnchorsLogic.Create;
  Assert.AreEqual(TAtlasBreakpointAnchors.IsExternal(True, True, 10, 12), mLogic.IsExternal(True, True, 10, 12));
  Assert.IsTrue(mLogic.IsExternal(False, False, 10, 10));
  Assert.IsFalse(mLogic.IsExternal(True, False, 10, 11));
  mMoves := [TAtlasAnchorMove.Create('A.pas', 3, 9), TAtlasAnchorMove.Create('A.pas', 7, 8)];
  Assert.AreEqual(TAtlasBreakpointAnchors.Ordered(mMoves)[0].FromLine, mLogic.Ordered(mMoves)[0].FromLine);
  Assert.AreEqual(TAtlasBreakpointAnchors.Reversed(mMoves)[0].FromLine, mLogic.Reversed(mMoves)[0].FromLine);
  Assert.AreNotEqual(mLogic.Ordered(mMoves)[0].FromLine, mLogic.Reversed(mMoves)[0].FromLine);
  mItems := [TAtlasAnchoredBreakpoint.Create('C:\P\Kunden.pas', 5, Default(TAtlasMethodAnchor))];
  Assert.AreEqual(TAtlasBreakpointAnchors.ToJson(mItems), mLogic.ToJson(mItems));
  Assert.IsTrue(mLogic.Parse(mLogic.ToJson(mItems), mRead));
  Assert.AreEqual(5, mRead[0].Line);
  mSeen := Default(TAtlasAnchorFileSeen);
  mSeen.Hash := 7;
  Assert.AreEqual(TAtlasBreakpointAnchorFlow.Changed(True, mSeen, 8), mLogic.Changed(True, mSeen, 8));
  Assert.AreEqual(TAtlasBreakpointAnchorFlow.Changed(True, mSeen, 7), mLogic.Changed(True, mSeen, 7));
  Assert.IsTrue(mLogic.CaseOf(True, False, True) = TAtlasBreakpointAnchorFlow.CaseOf(True, False, True));
  Assert.IsTrue(mLogic.CaseOf(False, True, False) = TAtlasBreakpointAnchorFlow.CaseOf(False, True, False));
  Assert.IsTrue(mLogic.OutcomeOf(TAtlasAnchorStep.Orphan, True, True) =
    TAtlasBreakpointAnchorFlow.OutcomeOf(TAtlasAnchorStep.Orphan, True, True));
  Assert.IsTrue(mLogic.SaveDue(True, 5000, 0, 1000));
  Assert.IsFalse(mLogic.SaveDue(False, 5000, 0, 1000));
  mOrphan := Default(TAtlasAnchorOrphan);
  mOrphan.Item := mItems[0];
  Assert.AreEqual(TAtlasBreakpointAnchorFlow.KeepsOrphan(mOrphan, [mOrphan]), mLogic.KeepsOrphan(mOrphan, [mOrphan]));
  Assert.AreEqual(TAtlasBreakpointAnchorFlow.KeepsOrphan(mOrphan, nil), mLogic.KeepsOrphan(mOrphan, nil));
end;

procedure TAtlasDebugProvidersBreakpointsTests.RulesFollowInternals;
var
  mLogic: IAtlasBreakpointRulesLogic;
  mRule: TAtlasBreakpointRule;
  mState: TAtlasRuleState;
  mRules, mRead: TAtlasBreakpointRuleList;
begin
  mLogic := TAtlasBreakpointRulesLogic.Create;
  mRule := Default(TAtlasBreakpointRule);
  mRule.FileName := 'C:\P\Kunden.pas';
  mRule.Line := 5;
  mRule.Hit := TAtlasHitMode.AtLeast;
  mRule.HitCount := 2;
  mState := TAtlasRuleState.Start(mRule);
  Assert.IsTrue(mLogic.Decide(mRule, mState, TAtlasStopThread.Create('Main', 1, 1)) = TAtlasRuleDecision.Continue);
  Assert.IsTrue(mLogic.Decide(mRule, mState, TAtlasStopThread.Create('Main', 1, 1)) = TAtlasRuleDecision.Stop);
  Assert.AreEqual(TAtlasBreakpointRules.Arm(mRule, mState), mLogic.Arm(mRule, mState));
  Assert.AreEqual(TAtlasBreakpointRules.ShouldBeEnabled(mRule, mState), mLogic.ShouldBeEnabled(mRule, mState));
  mRules := nil;
  mLogic.Put(mRules, mRule);
  Assert.AreEqual(1, Integer(Length(mRules)));
  Assert.AreEqual(0, mLogic.IndexOf(mRules, 'C:\P\Kunden.pas', 5));
  mLogic.Moved(mRules, 'C:\P\Kunden.pas', 5, 9);
  Assert.AreEqual(9, mRules[0].Line);
  Assert.AreEqual(-1, mLogic.IndexOf(mRules, 'C:\P\Kunden.pas', 5));
  Assert.AreEqual(TAtlasBreakpointRules.ToJson(mRules), mLogic.ToJson(mRules));
  Assert.IsTrue(mLogic.Parse(mLogic.ToJson(mRules), mRead));
  Assert.AreEqual(2, mRead[0].HitCount);
end;

procedure TAtlasDebugProvidersBreakpointsTests.CheckFollowsInternals;
var
  mLogic: IAtlasBreakpointCheckLogic;
  mSpots: TAtlasBreakpointSpots;
  mProblems, mUnsorted: TAtlasBreakpointProblems;
  mJson: TJSONValue;
begin
  mLogic := TAtlasBreakpointCheckLogic.Create;
  mSpots := [TAtlasBreakpointSpot.Create('C:\P\Kunden.pas', 'file:///C:/P/Kunden.pas', 5)];
  Assert.AreEqual(TAtlasBreakpointCheck.Arguments(mSpots), mLogic.Arguments(mSpots));
  mJson := TJsonRead.Parse('{"format":1,"results":[]}');
  try
    Assert.AreEqual(TAtlasBreakpointCheck.ReadAnswer(mJson, mSpots, mProblems),
      mLogic.ReadAnswer(mJson, mSpots, mProblems));
  finally
    mJson.Free;
  end;
  Assert.AreEqual(TAtlasBreakpointCheck.NotInProject('C:\P\Kunden.pas', 'C:\P', False, True),
    mLogic.NotInProject('C:\P\Kunden.pas', 'C:\P', False, True));
  Assert.IsFalse(mLogic.NotInProject('C:\P\Kunden.pas', 'C:\P', True, False));
  Assert.IsTrue(mLogic.NotInProjectProblem(mSpots[0]).Reason = TAtlasBreakpointReason.NotInProject);
  Assert.AreEqual(5, mLogic.NotInProjectProblem(mSpots[0]).Line);
  SetLength(mUnsorted, 2);
  mUnsorted[0].FileName := 'C:\P\Z.pas';
  mUnsorted[0].Line := 3;
  mUnsorted[1].FileName := 'C:\P\A.pas';
  mUnsorted[1].Line := 9;
  Assert.AreEqual(TAtlasBreakpointCheck.Sorted(mUnsorted)[0].FileName, mLogic.Sorted(mUnsorted)[0].FileName);
  Assert.AreEqual('C:\P\A.pas', mLogic.Sorted(mUnsorted)[0].FileName);
end;

procedure TAtlasDebugProvidersBreakpointsTests.MethodsFollowInternals;
var
  mLogic: IAtlasMethodBreakpointsLogic;
  mGroup: TAtlasMethodGroup;
  mHits: TAtlasMethodHits;
  mAnswer: TAtlasMethodAnswer;
  mJson: TJSONValue;
begin
  mLogic := TAtlasMethodBreakpointsLogic.Create;
  mGroup := mLogic.StartGroup(Default(TAtlasMethodGroup), 'TKunde.*');
  Assert.AreEqual(TAtlasMethodGroupFlow.StartGroup(Default(TAtlasMethodGroup), 'TKunde.*').Pattern, mGroup.Pattern);
  mLogic.MergeKnown(mGroup, ['a', 'b']);
  Assert.IsTrue(mGroup.Knows('a'));
  Assert.AreEqual(TAtlasMethodBreakpoints.Arguments(TAtlasMethodQuery.Create('TKunde.*', True, False)),
    mLogic.Arguments(TAtlasMethodQuery.Create('TKunde.*', True, False)));
  mJson := TJsonRead.Parse('{"format":1,"hits":[],"truncated":true}');
  try
    Assert.AreEqual(TAtlasMethodBreakpoints.ReadAnswer(mJson, nil, mAnswer),
      mLogic.ReadAnswer(mJson, nil, mAnswer));
  finally
    mJson.Free;
  end;
  SetLength(mHits, 1);
  mHits[0].FileName := 'C:\P\Kunden.pas';
  mHits[0].Container := 'TKunde';
  mHits[0].Name := 'Lies';
  mHits[0].Line := 5;
  Assert.AreEqual(1, Integer(Length(mLogic.NewHits(mGroup, mHits))));
  mLogic.Learn(mGroup, mHits);
  Assert.AreEqual(0, Integer(Length(mLogic.NewHits(mGroup, mHits))));
  Assert.AreEqual(TAtlasMethodBreakpoints.StartPattern('Kunde.Lies', '  Kunde.Lies(1);'),
    mLogic.StartPattern('Kunde.Lies', '  Kunde.Lies(1);'));
  Assert.AreEqual(TAtlasMethodBreakpoints.IsBreakpointList('Breakpoint List', 'TBreakpointWindow'),
    mLogic.IsBreakpointList('Breakpoint List', 'TBreakpointWindow'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugProvidersBreakpointsTests);

end.
