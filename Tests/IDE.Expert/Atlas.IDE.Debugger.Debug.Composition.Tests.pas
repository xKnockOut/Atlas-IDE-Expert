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
  end;

implementation

uses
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
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Composition;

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
  mLogic: TAtlasDebugCallStackLogic;
begin
  UseDebugLogic;
  ReleaseDebugLogic;
  Assert.IsFalse(TAtlasDebugCallStackSlot.Assigned);
  mLogic := TAtlasDebugCallStackSlot.Get;
  Assert.IsFalse(Assigned(mLogic.RoutineOf));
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
  Assert.AreEqual(0, mRules.Count);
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
  Assert.AreEqual(0, mChanges.Count);
end;

procedure TAtlasDebugCompositionTests.UseSetsInlineValuesLogic;
var
  mValues: IAtlasInlineValues;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugInlineValuesSlot.Assigned);
  Assert.IsTrue(TAtlasDebugInlineValuesSlot.Get.IsPlainIdentifier('FCount'));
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
  Assert.AreEqual(1, mPins.Count);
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
  Assert.AreEqual(1, mSet.Count);
end;

procedure TAtlasDebugCompositionTests.UseSetsObjectMarksLogic;
var
  mMarks: IAtlasObjectMarks;
  mAddress: UInt64;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugObjectMarksSlot.Assigned);
  Assert.IsTrue(TAtlasDebugObjectMarksSlot.Get.TryParseAddress('$0A3F1C20', mAddress));
  Assert.AreEqual('$0A3F1C20', TAtlasDebugObjectMarksSlot.Get.AddressText(mAddress));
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
  mTree.MaxChildren := 5;
  mTree.Bind('K', '(FA: 1)');
  Assert.AreEqual(0, Integer(Length(mTree.Rows)));
  Assert.AreEqual(0, Integer(Length(TAtlasDebugHoverTreeSlot.Get.PropertiesOf(''))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionTests);

end.
