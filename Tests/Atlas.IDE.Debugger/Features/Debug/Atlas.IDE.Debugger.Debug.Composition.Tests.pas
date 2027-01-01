unit Atlas.IDE.Debugger.Debug.Composition.Tests;

// Tests der Composition des Debuggers (#3093): NewDebugLogic liefert dem Hosting die Logik aller Bereiche.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugCompositionTests = class
  private
    FLogic: TAtlasDebugLogicSet;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CallStackLogicWorks;
    [Test]
    procedure EveryBreakpointLogicIsSet;
    [Test]
    procedure EvaluateLogicWorks;
    [Test]
    procedure VariablesLogicWorks;
    [Test]
    procedure DialogsLogicWorks;
    [Test]
    procedure VisualizersLogicWorks;
    [Test]
    procedure EditValueLogicWorks;
    [Test]
    procedure InlineValuesLogicWorks;
    [Test]
    procedure PinsLogicWorks;
    [Test]
    procedure ValueSeriesLogicWorks;
    [Test]
    procedure ObjectMarksLogicWorks;
    [Test]
    procedure ObjectCountLogicWorks;
    [Test]
    procedure DataSetTableLogicWorks;
    [Test]
    procedure HoverTreeLogicWorks;
    /// <summary>Haltepunktbereiche (Prüfung, Regeln, Etiketten, Methoden) rechnen wie die Internals.</summary>
    [Test]
    procedure BreakpointLogicFollowsInternals;
    /// <summary>Logpunkte, „Ausführen bis“ und nächste Anweisung rechnen wie die Internals.</summary>
    [Test]
    procedure RunLogicFollowsInternals;
    /// <summary>Daten-, Objekt- und Ereignishaltepunkte rechnen wie die Internals.</summary>
    [Test]
    procedure WatchLogicFollowsInternals;
    /// <summary>Anker und Haltepunktsätze rechnen wie die Internals.</summary>
    [Test]
    procedure AnchorsAndSetsFollowInternals;
    [Test]
    procedure ReturnValuesLogicWorks;
    [Test]
    procedure ParallelWatchLogicWorks;
    [Test]
    procedure UnavailableLogicWorks;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Unavailable,
  Atlas.IDE.Debugger.Debug.Contract.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Contract.ReturnValues,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.HoverTree,
  Atlas.IDE.Debugger.Debug.Contract.DataSetTable,
  Atlas.IDE.Debugger.Debug.Contract.ObjectCount,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Contract.EditValue,
  Atlas.IDE.Debugger.Debug.Contract.InlineValues,
  Atlas.IDE.Debugger.Debug.Contract.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Contract.Pins,
  Atlas.IDE.Debugger.Debug.Contract.ValueSeries,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Variables,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointTags,
  Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.IDE.Debugger.Debug.Contract.RunTo,
  Atlas.IDE.Debugger.Debug.Contract.NextStatement,
  Atlas.IDE.Debugger.Debug.Contract.DataBreak,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Internals.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Internals.MethodGroupFlow,
  Atlas.IDE.Debugger.Debug.Internals.CodeBlocks,
  Atlas.IDE.Debugger.Debug.Internals.RunTo,
  Atlas.IDE.Debugger.Debug.Internals.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Internals.EventBreak,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Composition,
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Contract.Threads;

procedure TAtlasDebugCompositionTests.Setup;
begin
  FLogic := NewDebugLogic;
end;

procedure TAtlasDebugCompositionTests.TearDown;
begin
  FLogic := Default(TAtlasDebugLogicSet);
end;

procedure TAtlasDebugCompositionTests.CallStackLogicWorks;
var
  mFrames: TAtlasDebugFrames;
begin
  Assert.IsNotNull(FLogic.CallStack);
  Assert.AreEqual('Unit1.TForm1.Button1Click',
    FLogic.CallStack.RoutineOf('Unit1.TForm1.Button1Click(Self=$02A3F2C0)'));
  mFrames := [TAtlasDebugFrame.Create(':00401000 Project1.exe', '', 0),
    TAtlasDebugFrame.Create('Unit1.Laden', 'C:\P\Unit1.pas', 12)];
  Assert.AreEqual(1, FLogic.CallStack.FirstWithSource(mFrames));
end;

procedure TAtlasDebugCompositionTests.EveryBreakpointLogicIsSet;
begin
  Assert.IsNotNull(FLogic.Breakpoints.BreakpointCheck, 'BreakpointCheck');
  Assert.IsNotNull(FLogic.Breakpoints.BreakpointRules, 'BreakpointRules');
  Assert.IsNotNull(FLogic.Breakpoints.BreakpointTags, 'BreakpointTags');
  Assert.IsNotNull(FLogic.Breakpoints.MethodBreakpoints, 'MethodBreakpoints');
  Assert.IsNotNull(FLogic.Breakpoints.Logpoint, 'Logpoint');
  Assert.IsNotNull(FLogic.Breakpoints.RunTo, 'RunTo');
  Assert.IsNotNull(FLogic.Breakpoints.NextStatement, 'NextStatement');
  Assert.IsNotNull(FLogic.Breakpoints.DataBreak, 'DataBreak');
  Assert.IsNotNull(FLogic.Breakpoints.DataBreakpoint, 'DataBreakpoint');
  Assert.IsNotNull(FLogic.Breakpoints.InstanceBreakpoint, 'InstanceBreakpoint');
  Assert.IsNotNull(FLogic.Breakpoints.EventBreak, 'EventBreak');
  Assert.IsNotNull(FLogic.Breakpoints.BreakpointAnchors, 'BreakpointAnchors');
  Assert.IsNotNull(FLogic.Breakpoints.BreakpointSets, 'BreakpointSets');
end;

procedure TAtlasDebugCompositionTests.BreakpointLogicFollowsInternals;
var
  mProblems: TAtlasBreakpointProblems;
  mTags: IAtlasBreakpointTagStore;
  mStore: IAtlasMethodGroupStore;
begin
  mProblems := [Default(TAtlasBreakpointProblem), Default(TAtlasBreakpointProblem)];
  mProblems[1].Reason := TAtlasBreakpointReason.NoCode;
  mProblems[1].Line := 3;
  mProblems[1].NextLine := 5;
  Assert.AreEqual(1, FLogic.Breakpoints.BreakpointCheck.Movable(mProblems));
  Assert.IsTrue(FLogic.Breakpoints.BreakpointRules.NewSession('fehlt').IsEmpty);
  Assert.IsFalse(FLogic.Breakpoints.BreakpointTags.List.NewHits.HasRun);
  mTags := FLogic.Breakpoints.BreakpointTags.Load(IncludeTrailingPathDelimiter(GetCurrentDir) + 'fehlt-' +
    IntToStr(Random(MaxInt)));
  try
    Assert.IsNotNull(mTags);
    Assert.AreEqual(Integer(0), Integer(Length(mTags.AllTags('Projekt'))));
  finally
    mTags := nil;
  end;
  Assert.AreEqual(TAtlasMethodBreakpoints.GroupName('TKunde.*'),
    FLogic.Breakpoints.MethodBreakpoints.GroupName('TKunde.*'));
  mStore := FLogic.Breakpoints.MethodBreakpoints.NewStore();
  try
    Assert.AreEqual(Integer(0), Integer(Length(mStore.Groups('Projekt'))));
  finally
    mStore := nil;
  end;
  Assert.IsTrue(FLogic.Breakpoints.MethodBreakpoints.ToggleTo(TArray<Boolean>.Create(True, False)));
  Assert.AreEqual(TAtlasMethodGroupFlow.HitNames(nil), FLogic.Breakpoints.MethodBreakpoints.HitNames(nil));
end;

procedure TAtlasDebugCompositionTests.RunLogicFollowsInternals;
const
  cRoutine = 'procedure P;'#13#10'begin'#13#10'  X := 1;'#13#10'end;';
var
  mMerger: IAtlasLogpointMerger;
  mCode: IAtlasRunToCode;
  mCheck: IAtlasNextStatementCheck;
begin
  Assert.IsTrue(FLogic.Breakpoints.Logpoint.Parse('x={x}').Valid);
  mMerger := FLogic.Breakpoints.Logpoint.NewMerger('[LOG]');
  try
    Assert.AreEqual('[LOG]', mMerger.Prefix);
  finally
    mMerger := nil;
  end;
  Assert.AreEqual(TAtlasRunTo.ToJson(Default(TAtlasRunToState)),
    FLogic.Breakpoints.RunTo.ToJson(Default(TAtlasRunToState)));
  mCode := FLogic.Breakpoints.RunTo.CodeOf(cRoutine);
  try
    Assert.AreEqual(TAtlasCodeBlocks.CodeLine(cRoutine, 2), mCode.IsCode(2));
    Assert.AreEqual(TAtlasCodeBlocks.CodeLine(cRoutine, 0), mCode.IsCode(0));
  finally
    mCode := nil;
  end;
  mCheck := FLogic.Breakpoints.NextStatement.NewCheck('');
  try
    Assert.IsNotNull(mCheck);
  finally
    mCheck := nil;
  end;
end;

procedure TAtlasDebugCompositionTests.AnchorsAndSetsFollowInternals;
var
  mUnusable: TArray<string>;
begin
  Assert.IsFalse(FLogic.Breakpoints.BreakpointAnchors.NewStore('fehlt').Dirty);
  Assert.AreEqual(TAtlasBreakpointSets.ValidName('Kunde'), FLogic.Breakpoints.BreakpointSets.ValidName('Kunde'));
  Assert.AreEqual(0, Integer(Length(FLogic.Breakpoints.BreakpointSets.NewStore('fehlt').Load(mUnusable))));
  Assert.AreEqual(-1, FLogic.Breakpoints.BreakpointSets.IndexOfName(nil, 'Kunde'));
end;

procedure TAtlasDebugCompositionTests.WatchLogicFollowsInternals;
var
  mWatch: IAtlasDataWatch;
begin
  mWatch := FLogic.Breakpoints.DataBreak.NewWatch();
  try
    Assert.IsFalse(mWatch.Active);
  finally
    mWatch := nil;
  end;
  Assert.AreEqual(TAtlasDataBreakpoint.FreeSlots(1), FLogic.Breakpoints.DataBreakpoint.FreeSlots(1));
  Assert.AreEqual(TAtlasInstanceBreakpoint.AddressText($10), FLogic.Breakpoints.InstanceBreakpoint.AddressText($10));
  Assert.AreEqual(TAtlasEventBreak.FormCountExpression, FLogic.Breakpoints.EventBreak.FormCountExpression());
  Assert.AreEqual(TAtlasEventBreak.Unquote('''a'''), FLogic.Breakpoints.EventBreak.Unquote('''a'''));
end;

procedure TAtlasDebugCompositionTests.EvaluateLogicWorks;
var
  mList: IAtlasEvalList;
begin
  Assert.IsNotNull(FLogic.Values.Evaluate);
  Assert.AreEqual('Summe', FLogic.Values.Evaluate.ExpressionAt('  Summe := Kunde.Adresse;', 2));
  mList := FLogic.Values.Evaluate.NewList();
  Assert.IsNotNull(mList);
  Assert.IsNotNull(FLogic.Values.Evaluate.NewStore);
end;

procedure TAtlasDebugCompositionTests.VariablesLogicWorks;
var
  mStore: IAtlasWatchStore;
begin
  Assert.IsNotNull(FLogic.Values.Variables);
  Assert.IsNotNull(FLogic.Values.Variables.NewSearch());
  mStore := FLogic.Values.Variables.NewWatchStore(5);
  Assert.IsNotNull(mStore);
end;

procedure TAtlasDebugCompositionTests.DialogsLogicWorks;
var
  mHistory: IAtlasExpressionHistory;
begin
  Assert.IsNotNull(FLogic.Values.Dialogs);
  Assert.AreEqual('Kun', FLogic.Values.Dialogs.PrefixAt('Kunde', 3));
  mHistory := FLogic.Values.Dialogs.NewHistory(3);
  Assert.AreEqual(3, mHistory.Limit);
  // Beide lesen erst mit Load; hier bleibt die Platte unberührt.
  Assert.IsFalse(FLogic.Values.Dialogs.NewUserFile('debug-test.json').Writable);
  Assert.AreEqual(0, Integer(Length(FLogic.Values.Dialogs.NewStore('debug-test.json', 'Test', 3).Items(''))));
end;

procedure TAtlasDebugCompositionTests.VisualizersLogicWorks;
var
  mRules: IAtlasDisplayRules;
begin
  Assert.IsNotNull(FLogic.Values.Visualizers);
  Assert.IsTrue(FLogic.Values.Visualizers.IsStructured('(Name:''Meier''; Ort:''Bonn'')'));
  Assert.AreEqual(2, FLogic.Values.Visualizers.HexLineCount(20));
  mRules := FLogic.Values.Visualizers.NewDisplayRules();
  Assert.AreEqual(0, Integer(mRules.Count));
end;

procedure TAtlasDebugCompositionTests.EditValueLogicWorks;
var
  mNew: string;
  mChanges: IAtlasEditChanges;
begin
  Assert.IsNotNull(FLogic.Values.EditValue);
  Assert.IsTrue(FLogic.Values.EditValue.Toggled('True', mNew));
  Assert.AreEqual('False', mNew);
  mChanges := FLogic.Values.EditValue.NewChanges();
  Assert.AreEqual(0, Integer(mChanges.Count));
end;

procedure TAtlasDebugCompositionTests.InlineValuesLogicWorks;
var
  mValues: IAtlasInlineValues;
begin
  Assert.IsNotNull(FLogic.Values.InlineValues);
  Assert.IsTrue(FLogic.Values.InlineValues.IsPlainIdentifier('FCount'));
  Assert.AreEqual(TAtlasDebugCallStack.RoutineOf('Unit1.TForm1.Button1Click(Self=$1234)'),
    FLogic.Values.InlineValues.RoutineOf('Unit1.TForm1.Button1Click(Self=$1234)'));
  mValues := FLogic.Values.InlineValues.NewValues();
  Assert.IsFalse(mValues.Active);
end;

procedure TAtlasDebugCompositionTests.PinsLogicWorks;
var
  mPins: IAtlasDebugPins;
begin
  Assert.IsNotNull(FLogic.Values.Pins);
  Assert.IsTrue(FLogic.Values.Pins.ReportLimit(False, cAtlasDebugPinLimit));
  mPins := FLogic.Values.Pins.NewPins();
  Assert.IsTrue(mPins.Add(TAtlasDebugPin.Create('P', 'A.pas', 3, 'Count')));
  Assert.AreEqual(1, Integer(mPins.Count));
end;

procedure TAtlasDebugCompositionTests.ValueSeriesLogicWorks;
var
  mSet: IAtlasValueSeriesSet;
  mPoint: TAtlasValuePoint;
begin
  Assert.IsNotNull(FLogic.Values.ValueSeries);
  Assert.IsTrue(FLogic.Values.ValueSeries.CanRecord('Wert {A}'));
  Assert.IsTrue(FLogic.Values.ValueSeries.PointOf('Offen: {X}', 'Offen: 48', 100, '7', 'Zeile', mPoint));
  Assert.AreEqual(Double(48), mPoint.Value, 1E-9);
  mSet := FLogic.Values.ValueSeries.NewSeriesSet();
  mSet.Ensure('A.pas:1', 'Offen', 100).Add(mPoint);
  Assert.AreEqual(1, Integer(mSet.Count));
end;

procedure TAtlasDebugCompositionTests.ObjectMarksLogicWorks;
var
  mMarks: IAtlasObjectMarks;
  mAddress: UInt64;
begin
  Assert.IsNotNull(FLogic.Values.ObjectMarks);
  mAddress := $0A3F1C20;
  Assert.AreEqual('Kunden.pas:42', FLogic.Values.ObjectMarks.PlaceText('C:\Src\Kunden.pas', 42));
  Assert.AreEqual('Kunde Meier', FLogic.Values.ObjectMarks.Suggest('TKunde', '''Meier'''));
  mMarks := FLogic.Values.ObjectMarks.NewMarks();
  Assert.IsTrue(mMarks.Mark(mAddress, 'Kunde', 'TKunde', 'K', 'A.pas:1'));
  Assert.AreEqual('Kunde', mMarks.CaptionOf(mAddress));
end;

procedure TAtlasDebugCompositionTests.ObjectCountLogicWorks;
var
  mCurrent: TAtlasObjectCount;
  mRows: TArray<TAtlasObjectCountRow>;
begin
  Assert.IsNotNull(FLogic.Values.ObjectCount);
  mCurrent := Default(TAtlasObjectCount);
  SetLength(mCurrent.Classes, 1);
  mCurrent.Classes[0].Name := 'TA';
  mCurrent.Classes[0].Count := 2;
  mRows := FLogic.Values.ObjectCount.Rows(Default(TAtlasObjectCount), mCurrent, False, '');
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('TA', mRows[0].Name);
end;

procedure TAtlasDebugCompositionTests.DataSetTableLogicWorks;
var
  mRows: TArray<TAtlasDataSetRow>;
  mInfo: TAtlasDataSetInfo;
begin
  Assert.IsNotNull(FLogic.Values.DataSetTable);
  Assert.AreEqual(Ord(TAtlasDataSetMoveCursor.Always),
    Ord(FLogic.Values.DataSetTable.MoveCursorOf('always')));
  mInfo := Default(TAtlasDataSetInfo);
  Assert.AreEqual(Ord(TAtlasDataSetWay.CurrentOnly),
    Ord(FLogic.Values.DataSetTable.WayFor(mInfo, TAtlasDataSetMoveCursor.Never, False)));
  SetLength(mRows, 1);
  mRows[0].RecNo := 1;
  mRows[0].Cells := TArray<string>.Create('1');
  mRows[0].Nulls := TArray<Boolean>.Create(False);
  Assert.AreEqual('Nr' + sLineBreak + '1' + sLineBreak,
    FLogic.Values.DataSetTable.ToCsv(TArray<string>.Create('Nr'), mRows));
end;

procedure TAtlasDebugCompositionTests.HoverTreeLogicWorks;
var
  mChanges: IAtlasValueChanges;
  mTree: IAtlasHoverTree;
begin
  Assert.IsNotNull(FLogic.Values.HoverTree);
  mChanges := FLogic.Values.HoverTree.NewChanges();
  mChanges.BeginStop('T1');
  Assert.AreEqual('', mChanges.Observe('X', '1'));
  mTree := FLogic.Values.HoverTree.NewTree(mChanges);
  mTree.SetMaxChildren(5);
  mTree.Bind('K', '(FA: 1)');
  Assert.AreEqual(0, Integer(Length(mTree.Rows)));
  Assert.AreEqual(0, Integer(Length(FLogic.Values.HoverTree.PropertiesOf(''))));
end;

procedure TAtlasDebugCompositionTests.ReturnValuesLogicWorks;
var
  mValues: IAtlasReturnValues;
  mFlow: IAtlasReturnFlow;
  mWatch: TAtlasReturnWatch;
begin
  Assert.IsNotNull(FLogic.Values.ReturnValues);
  mValues := FLogic.Values.ReturnValues.NewValues();
  mWatch := Default(TAtlasReturnWatch);
  mWatch.Name := 'Netto';
  mWatch.FileName := 'A.pas';
  mValues.Add(mWatch, '1', 0);
  Assert.AreEqual(1, Integer(Length(mValues.Entries)));
  mFlow := FLogic.Values.ReturnValues.NewFlow();
  Assert.IsFalse(mFlow.Active);
  Assert.AreEqual(Ord(TAtlasReturnAction.Pass), Ord(mFlow.Stopped(TAtlasReturnStop.Create('A.pas', 1, 0))));
end;

procedure TAtlasDebugCompositionTests.ParallelWatchLogicWorks;
var
  mRows: TAtlasParallelRows;
begin
  Assert.AreEqual(TAtlasParallelTable.Automatic(3), FLogic.Values.ParallelWatch.Automatic(3));
  mRows := FLogic.Values.ParallelWatch.Rows(nil, 2, Default(TAtlasDebugThreadSet));
  Assert.AreEqual(Integer(0), Integer(Length(mRows)));
  Assert.AreEqual(Integer(0), Integer(Length(FLogic.Values.ParallelWatch.View(mRows, True,
    TAtlasParallelFilter.None, TAtlasParallelOrder.None))));
end;

procedure TAtlasDebugCompositionTests.UnavailableLogicWorks;
var
  mFacts: TAtlasUnavailableFacts;
begin
  Assert.IsNotNull(FLogic.Values.Unavailable);
  Assert.AreEqual('Self', FLogic.Values.Unavailable.RootName('Self.FList.Count'));
  Assert.IsFalse(FLogic.Values.Unavailable.OptionOn('false', True));
  mFacts := TAtlasUnavailableFacts.Create(Default(TAtlasUnavailableLaunch), False);
  FLogic.Values.Unavailable.ReadServer(mFacts, nil);
  Assert.IsFalse(mFacts.Server);
  Assert.AreEqual(TAtlasUnavailableOptions.cOptimizeOption,
    FLogic.Values.Unavailable.OptionOf(TAtlasUnavailableCause.Optimization));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionTests);

end.
