unit Atlas.IDE.Debugger.Debug.Composition.Tests;

// Tests der Composition des Debuggers (#3093): Logik des Hostings setzen und zurücknehmen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugCompositionTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UseSetsCallStackLogic;
    [Test]
    procedure ReleaseClearsLogic;
    [Test]
    procedure UseSetsEvaluateLogic;
    [Test]
    procedure UseSetsVariablesLogic;
    [Test]
    procedure UseSetsDialogsLogic;
    [Test]
    procedure UseSetsVisualizersLogic;
    [Test]
    procedure UseSetsEditValueLogic;
    [Test]
    procedure UseSetsInlineValuesLogic;
    [Test]
    procedure UseSetsPinsLogic;
    [Test]
    procedure UseSetsValueSeriesLogic;
    [Test]
    procedure UseSetsObjectMarksLogic;
    [Test]
    procedure UseSetsObjectCountLogic;
    [Test]
    procedure UseSetsDataSetTableLogic;
    [Test]
    procedure UseSetsHoverTreeLogic;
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
    procedure UseSetsReturnValuesLogic;
    [Test]
    procedure UseSetsParallelWatchLogic;
    [Test]
    procedure UseSetsUnavailableLogic;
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
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Internals.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Internals.MethodGroupFlow,
  Atlas.IDE.Debugger.Debug.Internals.RunTo,
  Atlas.IDE.Debugger.Debug.Internals.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Internals.EventBreak,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Composition,
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Contract.Threads;

procedure TAtlasDebugCompositionTests.TearDown;
begin
  // Andere Tests des Hostings erwarten die Logik (Atlas.Tests.DebugLogic).
  UseDebugLogic;
end;

procedure TAtlasDebugCompositionTests.UseSetsCallStackLogic;
var
  mFrames: TAtlasDebugFrames;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugCallStackSlot.Assigned);
  Assert.AreEqual('Unit1.TForm1.Button1Click',
    TAtlasDebugCallStackSlot.Get.RoutineOf('Unit1.TForm1.Button1Click(Self=$02A3F2C0)'));
  mFrames := [TAtlasDebugFrame.Create(':00401000 Project1.exe', '', 0),
    TAtlasDebugFrame.Create('Unit1.Laden', 'C:\P\Unit1.pas', 12)];
  Assert.AreEqual(1, TAtlasDebugCallStackSlot.Get.FirstWithSource(mFrames));
end;

procedure TAtlasDebugCompositionTests.ReleaseClearsLogic;
var
  mLogic: IAtlasDebugCallStackLogic;
begin
  UseDebugLogic;
  ReleaseDebugLogic;
  Assert.IsFalse(TAtlasDebugCallStackSlot.Assigned);
  mLogic := TAtlasDebugCallStackSlot.Get;
  Assert.IsNull(mLogic);
  Assert.IsFalse(TAtlasDebugBreakpointCheckSlot.Assigned);
  Assert.IsFalse(TAtlasDebugBreakpointRulesSlot.Assigned);
  Assert.IsFalse(TAtlasDebugBreakpointTagsSlot.Assigned);
  Assert.IsFalse(TAtlasDebugMethodBreakpointsSlot.Assigned);
  Assert.IsFalse(TAtlasDebugLogpointSlot.Assigned);
  Assert.IsFalse(TAtlasDebugRunToSlot.Assigned);
  Assert.IsFalse(TAtlasDebugNextStatementSlot.Assigned);
  Assert.IsFalse(TAtlasDebugDataBreakSlot.Assigned);
  Assert.IsFalse(TAtlasDebugDataBreakpointSlot.Assigned);
  Assert.IsFalse(TAtlasDebugInstanceBreakpointSlot.Assigned);
  Assert.IsFalse(TAtlasDebugEventBreakSlot.Assigned);
  Assert.IsFalse(TAtlasDebugBreakpointAnchorsSlot.Assigned);
  Assert.IsFalse(TAtlasDebugBreakpointSetsSlot.Assigned);
end;

procedure TAtlasDebugCompositionTests.BreakpointLogicFollowsInternals;
var
  mProblems: TAtlasBreakpointProblems;
  mTags: IAtlasBreakpointTagStore;
  mStore: IAtlasMethodGroupStore;
begin
  UseDebugLogic;
  mProblems := [Default(TAtlasBreakpointProblem), Default(TAtlasBreakpointProblem)];
  mProblems[1].Reason := TAtlasBreakpointReason.NoCode;
  mProblems[1].Line := 3;
  mProblems[1].NextLine := 5;
  Assert.AreEqual(1, TAtlasDebugBreakpointCheckSlot.Get.Movable(mProblems));
  Assert.AreEqual(TAtlasBreakpointRules.Key('Unit1.pas', 7), TAtlasDebugBreakpointRulesSlot.Get.Key('Unit1.pas', 7));
  mTags := TAtlasDebugBreakpointTagsSlot.Get.Load(IncludeTrailingPathDelimiter(GetCurrentDir) + 'fehlt-' +
    IntToStr(Random(MaxInt)));
  try
    Assert.IsNotNull(mTags);
    Assert.AreEqual(Integer(0), Integer(Length(mTags.AllTags('Projekt'))));
  finally
    mTags := nil;
  end;
  Assert.AreEqual(TAtlasMethodBreakpoints.GroupName('TKunde.*'),
    TAtlasDebugMethodBreakpointsSlot.Get.GroupName('TKunde.*'));
  mStore := TAtlasDebugMethodBreakpointsSlot.Get.NewStore();
  try
    Assert.AreEqual(Integer(0), Integer(Length(mStore.Groups('Projekt'))));
  finally
    mStore := nil;
  end;
  Assert.IsTrue(TAtlasDebugMethodBreakpointsSlot.Get.ToggleTo(TArray<Boolean>.Create(True, False)));
  Assert.AreEqual(TAtlasMethodGroupFlow.HitNames(nil), TAtlasDebugMethodBreakpointsSlot.Get.HitNames(nil));
end;

procedure TAtlasDebugCompositionTests.RunLogicFollowsInternals;
const
  cRoutine = 'procedure P;'#13#10'begin'#13#10'  X := 1;'#13#10'end;';
var
  mMerger: IAtlasLogpointMerger;
  mCode: IAtlasRunToCode;
  mCheck: IAtlasNextStatementCheck;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugLogpointSlot.Get.Parse('x={x}').Valid);
  mMerger := TAtlasDebugLogpointSlot.Get.NewMerger('[LOG]');
  try
    Assert.AreEqual('[LOG]', mMerger.Prefix);
  finally
    mMerger := nil;
  end;
  Assert.AreEqual(TAtlasRunTo.ToJson(Default(TAtlasRunToState)),
    TAtlasDebugRunToSlot.Get.ToJson(Default(TAtlasRunToState)));
  mCode := TAtlasDebugRunToSlot.Get.CodeOf(cRoutine);
  try
    Assert.AreEqual(TAtlasRunTo.CodeLine(cRoutine, 2), mCode.IsCode(2));
    Assert.AreEqual(TAtlasRunTo.CodeLine(cRoutine, 0), mCode.IsCode(0));
  finally
    mCode := nil;
  end;
  mCheck := TAtlasDebugNextStatementSlot.Get.NewCheck('');
  try
    Assert.IsNotNull(mCheck);
  finally
    mCheck := nil;
  end;
end;

procedure TAtlasDebugCompositionTests.AnchorsAndSetsFollowInternals;
const
  cSource = 'procedure P;'#13#10'begin'#13#10'  X := 1;'#13#10'end;';
var
  mText: IAtlasAnchorText;
  mItem: TAtlasAnchoredBreakpoint;
  mResult: TAtlasAnchorResult;
begin
  UseDebugLogic;
  Assert.AreEqual(TAtlasBreakpointAnchors.Key('Unit1.pas', 2), TAtlasDebugBreakpointAnchorsSlot.Get.Key('Unit1.pas',
    2));
  mText := TAtlasDebugBreakpointAnchorsSlot.Get.NewText(cSource);
  try
    mItem := mText.Capture('Unit1.pas', 2);
    Assert.AreEqual(2, mItem.Line);
    mResult := mText.Follow(mItem);
    Assert.AreEqual(Ord(TAtlasBreakpointAnchors.Follow(cSource, mItem).Step), Ord(mResult.Step));
    Assert.AreEqual(Ord(TAtlasAnchorStep.Keep), Ord(mResult.Step));
  finally
    mText := nil;
  end;
  Assert.AreEqual(TAtlasBreakpointSets.ValidName('Kunde'), TAtlasDebugBreakpointSetsSlot.Get.ValidName('Kunde'));
  Assert.AreEqual(TAtlasBreakpointSets.Folder('C:\P'), TAtlasDebugBreakpointSetsSlot.Get.Folder('C:\P'));
  Assert.AreEqual(-1, TAtlasDebugBreakpointSetsSlot.Get.IndexOfName(nil, 'Kunde'));
end;

procedure TAtlasDebugCompositionTests.WatchLogicFollowsInternals;
var
  mWatch: IAtlasDataWatch;
begin
  UseDebugLogic;
  mWatch := TAtlasDebugDataBreakSlot.Get.NewWatch();
  try
    Assert.IsFalse(mWatch.Active);
  finally
    mWatch := nil;
  end;
  Assert.AreEqual(TAtlasDataBreakpoint.FreeSlots(1), TAtlasDebugDataBreakpointSlot.Get.FreeSlots(1));
  Assert.AreEqual(TAtlasInstanceBreakpoint.AddressText($10), TAtlasDebugInstanceBreakpointSlot.Get.AddressText($10));
  Assert.AreEqual(TAtlasEventBreak.FormCountExpression, TAtlasDebugEventBreakSlot.Get.FormCountExpression());
  Assert.AreEqual(TAtlasEventBreak.Unquote('''a'''), TAtlasDebugEventBreakSlot.Get.Unquote('''a'''));
end;

procedure TAtlasDebugCompositionTests.UseSetsEvaluateLogic;
var
  mList: IAtlasEvalList;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugEvaluateSlot.Assigned);
  Assert.AreEqual('Summe', TAtlasDebugEvaluateSlot.Get.ExpressionAt('  Summe := Kunde.Adresse;', 2));
  mList := TAtlasDebugEvaluateSlot.Get.NewList();
  Assert.IsNotNull(mList);
  Assert.IsNotNull(TAtlasDebugEvaluateSlot.Get.NewStore);
end;

procedure TAtlasDebugCompositionTests.UseSetsVariablesLogic;
var
  mStore: IAtlasWatchStore;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugVariablesSlot.Assigned);
  Assert.IsNotNull(TAtlasDebugVariablesSlot.Get.NewSearch());
  mStore := TAtlasDebugVariablesSlot.Get.NewWatchStore(5);
  Assert.IsNotNull(mStore);
end;

procedure TAtlasDebugCompositionTests.UseSetsDialogsLogic;
var
  mHistory: IAtlasExpressionHistory;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugDialogsSlot.Assigned);
  Assert.AreEqual('Kun', TAtlasDebugDialogsSlot.Get.PrefixAt('Kunde', 3));
  mHistory := TAtlasDebugDialogsSlot.Get.NewHistory(3);
  Assert.AreEqual(3, mHistory.Limit);
  // Beide lesen erst mit Load; hier bleibt die Platte unberührt.
  Assert.IsFalse(TAtlasDebugDialogsSlot.Get.NewUserFile('debug-test.json').Writable);
  Assert.AreEqual(0, Integer(Length(TAtlasDebugDialogsSlot.Get.NewStore('debug-test.json', 'Test', 3).Items(''))));
end;

procedure TAtlasDebugCompositionTests.UseSetsVisualizersLogic;
var
  mRules: IAtlasDisplayRules;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugVisualizersSlot.Assigned);
  Assert.IsTrue(TAtlasDebugVisualizersSlot.Get.IsStructured('(Name:''Meier''; Ort:''Bonn'')'));
  Assert.AreEqual(2, TAtlasDebugVisualizersSlot.Get.HexLineCount(20));
  mRules := TAtlasDebugVisualizersSlot.Get.NewDisplayRules();
  Assert.AreEqual(0, Integer(mRules.Count));
end;

procedure TAtlasDebugCompositionTests.UseSetsEditValueLogic;
var
  mNew: string;
  mChanges: IAtlasEditChanges;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugEditValueSlot.Assigned);
  Assert.IsTrue(TAtlasDebugEditValueSlot.Get.Toggled('True', mNew));
  Assert.AreEqual('False', mNew);
  mChanges := TAtlasDebugEditValueSlot.Get.NewChanges();
  Assert.AreEqual(0, Integer(mChanges.Count));
end;

procedure TAtlasDebugCompositionTests.UseSetsInlineValuesLogic;
var
  mValues: IAtlasInlineValues;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugInlineValuesSlot.Assigned);
  Assert.IsTrue(TAtlasDebugInlineValuesSlot.Get.IsPlainIdentifier('FCount'));
  Assert.AreEqual(TAtlasDebugCallStack.RoutineOf('Unit1.TForm1.Button1Click(Self=$1234)'),
    TAtlasDebugInlineValuesSlot.Get.RoutineOf('Unit1.TForm1.Button1Click(Self=$1234)'));
  mValues := TAtlasDebugInlineValuesSlot.Get.NewValues();
  Assert.IsFalse(mValues.Active);
end;

procedure TAtlasDebugCompositionTests.UseSetsPinsLogic;
var
  mPins: IAtlasDebugPins;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugPinsSlot.Assigned);
  Assert.IsTrue(TAtlasDebugPinsSlot.Get.ReportLimit(False, cAtlasDebugPinLimit));
  mPins := TAtlasDebugPinsSlot.Get.NewPins();
  Assert.IsTrue(mPins.Add(TAtlasDebugPin.Create('P', 'A.pas', 3, 'Count')));
  Assert.AreEqual(1, Integer(mPins.Count));
end;

procedure TAtlasDebugCompositionTests.UseSetsValueSeriesLogic;
var
  mSet: IAtlasValueSeriesSet;
  mPoint: TAtlasValuePoint;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugValueSeriesSlot.Assigned);
  Assert.IsTrue(TAtlasDebugValueSeriesSlot.Get.CanRecord('Wert {A}'));
  Assert.IsTrue(TAtlasDebugValueSeriesSlot.Get.PointOf('Offen: {X}', 'Offen: 48', 100, '7', 'Zeile', mPoint));
  Assert.AreEqual(Double(48), mPoint.Value, 1E-9);
  mSet := TAtlasDebugValueSeriesSlot.Get.NewSeriesSet();
  mSet.Ensure('A.pas:1', 'Offen', 100).Add(mPoint);
  Assert.AreEqual(1, Integer(mSet.Count));
end;

procedure TAtlasDebugCompositionTests.UseSetsObjectMarksLogic;
var
  mMarks: IAtlasObjectMarks;
  mAddress: UInt64;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugObjectMarksSlot.Assigned);
  mAddress := $0A3F1C20;
  Assert.AreEqual('Kunden.pas:42', TAtlasDebugObjectMarksSlot.Get.PlaceText('C:\Src\Kunden.pas', 42));
  Assert.AreEqual('Kunde Meier', TAtlasDebugObjectMarksSlot.Get.Suggest('TKunde', '''Meier'''));
  mMarks := TAtlasDebugObjectMarksSlot.Get.NewMarks();
  Assert.IsTrue(mMarks.Mark(mAddress, 'Kunde', 'TKunde', 'K', 'A.pas:1'));
  Assert.AreEqual('Kunde', mMarks.CaptionOf(mAddress));
end;

procedure TAtlasDebugCompositionTests.UseSetsObjectCountLogic;
var
  mCurrent: TAtlasObjectCount;
  mRows: TArray<TAtlasObjectCountRow>;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugObjectCountSlot.Assigned);
  mCurrent := Default(TAtlasObjectCount);
  SetLength(mCurrent.Classes, 1);
  mCurrent.Classes[0].Name := 'TA';
  mCurrent.Classes[0].Count := 2;
  mRows := TAtlasDebugObjectCountSlot.Get.Rows(Default(TAtlasObjectCount), mCurrent, False, '');
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('TA', mRows[0].Name);
end;

procedure TAtlasDebugCompositionTests.UseSetsDataSetTableLogic;
var
  mRows: TArray<TAtlasDataSetRow>;
  mInfo: TAtlasDataSetInfo;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugDataSetTableSlot.Assigned);
  Assert.AreEqual(Ord(TAtlasDataSetMoveCursor.Always),
    Ord(TAtlasDebugDataSetTableSlot.Get.MoveCursorOf('always')));
  mInfo := Default(TAtlasDataSetInfo);
  Assert.AreEqual(Ord(TAtlasDataSetWay.CurrentOnly),
    Ord(TAtlasDebugDataSetTableSlot.Get.WayFor(mInfo, TAtlasDataSetMoveCursor.Never, False)));
  SetLength(mRows, 1);
  mRows[0].RecNo := 1;
  mRows[0].Cells := TArray<string>.Create('1');
  mRows[0].Nulls := TArray<Boolean>.Create(False);
  Assert.AreEqual('Nr' + sLineBreak + '1' + sLineBreak,
    TAtlasDebugDataSetTableSlot.Get.ToCsv(TArray<string>.Create('Nr'), mRows));
end;

procedure TAtlasDebugCompositionTests.UseSetsHoverTreeLogic;
var
  mChanges: IAtlasValueChanges;
  mTree: IAtlasHoverTree;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugHoverTreeSlot.Assigned);
  mChanges := TAtlasDebugHoverTreeSlot.Get.NewChanges();
  mChanges.BeginStop('T1');
  Assert.AreEqual('', mChanges.Observe('X', '1'));
  mTree := TAtlasDebugHoverTreeSlot.Get.NewTree(mChanges);
  mTree.SetMaxChildren(5);
  mTree.Bind('K', '(FA: 1)');
  Assert.AreEqual(0, Integer(Length(mTree.Rows)));
  Assert.AreEqual(0, Integer(Length(TAtlasDebugHoverTreeSlot.Get.PropertiesOf(''))));
end;

procedure TAtlasDebugCompositionTests.UseSetsReturnValuesLogic;
var
  mValues: IAtlasReturnValues;
  mFlow: IAtlasReturnFlow;
  mWatch: TAtlasReturnWatch;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugReturnValuesSlot.Assigned);
  mValues := TAtlasDebugReturnValuesSlot.Get.NewValues();
  mWatch := Default(TAtlasReturnWatch);
  mWatch.Name := 'Netto';
  mWatch.FileName := 'A.pas';
  mValues.Add(mWatch, '1', 0);
  Assert.AreEqual(1, Integer(Length(mValues.Entries)));
  mFlow := TAtlasDebugReturnValuesSlot.Get.NewFlow();
  Assert.IsFalse(mFlow.Active);
  Assert.AreEqual(Ord(TAtlasReturnAction.Pass), Ord(mFlow.Stopped(TAtlasReturnStop.Create('A.pas', 1, 0))));
end;

procedure TAtlasDebugCompositionTests.UseSetsParallelWatchLogic;
var
  mRows: TAtlasParallelRows;
begin
  UseDebugLogic;
  Assert.AreEqual(TAtlasParallelTable.Automatic(3), TAtlasDebugParallelWatchSlot.Get.Automatic(3));
  mRows := TAtlasDebugParallelWatchSlot.Get.Rows(nil, 2, Default(TAtlasDebugThreadSet));
  Assert.AreEqual(Integer(0), Integer(Length(mRows)));
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasDebugParallelWatchSlot.Get.View(mRows, True,
    TAtlasParallelFilter.None, TAtlasParallelOrder.None))));
end;

procedure TAtlasDebugCompositionTests.UseSetsUnavailableLogic;
var
  mFacts: TAtlasUnavailableFacts;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugUnavailableSlot.Assigned);
  Assert.AreEqual('Self', TAtlasDebugUnavailableSlot.Get.RootName('Self.FList.Count'));
  Assert.IsFalse(TAtlasDebugUnavailableSlot.Get.OptionOn('false', True));
  mFacts := TAtlasUnavailableFacts.Create(Default(TAtlasUnavailableLaunch), False);
  TAtlasDebugUnavailableSlot.Get.ReadServer(mFacts, nil);
  Assert.IsFalse(mFacts.Server);
  Assert.AreEqual(TAtlasUnavailableOptions.cOptimizeOption,
    TAtlasDebugUnavailableSlot.Get.OptionOf(TAtlasUnavailableCause.Optimization));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionTests);

end.
