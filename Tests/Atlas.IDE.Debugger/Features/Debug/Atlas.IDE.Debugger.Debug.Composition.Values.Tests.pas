unit Atlas.IDE.Debugger.Debug.Composition.Values.Tests;

// Tests der Composition für Werte (#3990): Visualisierer, Wert ändern, Auswerten, Dialoge, Variablen, Inline-Werte,
// Pins und weitere Wertebereiche bekommen im Hosting eine Logik, die die passende Root-Funktion ruft.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugCompositionValuesTests = class
  public
    /// <summary>Visualisierer: Typen, Ersatztext, Ansicht, Format und Ablauf wie die Root.</summary>
    [Test]
    procedure VisualizersFollowRoot;
    /// <summary>Wert ändern: Abfrage, Antwort, Prüfung, Farben, Setter und Rückgängig wie die Root.</summary>
    [Test]
    procedure EditValueFollowsRoot;
    /// <summary>Auswerten und Dialoge (Ausdrucksanfang, Darstellung, Feld, Eingabe) wie die Root.</summary>
    [Test]
    procedure EvaluateAndDialogsFollowRoot;
    /// <summary>Variablen, Inline-Werte und Pins wie die Root.</summary>
    [Test]
    procedure VariablesInlinePinsFollowRoot;
    /// <summary>Kleinere Wertebereiche (Objekte, Rückgabewerte, nächste Anweisung, „Ausführen bis“, Reihen).</summary>
    [Test]
    procedure SmallValueAreasFollowRoot;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Contract.EditValue,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Contract.Variables,
  Atlas.IDE.Debugger.Debug.Contract.InlineValues,
  Atlas.IDE.Debugger.Debug.Contract.Pins,
  Atlas.IDE.Debugger.Debug.Contract.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Contract.ReturnValues,
  Atlas.IDE.Debugger.Debug.Contract.NextStatement,
  Atlas.IDE.Debugger.Debug.Contract.RunTo,
  Atlas.IDE.Debugger.Debug.Contract.ValueSeries,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers.Format,
  Atlas.IDE.Debugger.Debug.Internals.VisualizerFlow,
  Atlas.IDE.Debugger.Debug.Internals.EditValue,
  Atlas.IDE.Debugger.Debug.Internals.EditValueFlow,
  Atlas.IDE.Debugger.Debug.Internals.Evaluate,
  Atlas.IDE.Debugger.Debug.Internals.DialogCompletion,
  Atlas.IDE.Debugger.Debug.Internals.DialogInput,
  Atlas.IDE.Debugger.Debug.Internals.Variables,
  Atlas.IDE.Debugger.Debug.Internals.VariablesFlow,
  Atlas.IDE.Debugger.Debug.Internals.WatchScopes,
  Atlas.IDE.Debugger.Debug.Internals.InlineValuesFlow,
  Atlas.IDE.Debugger.Debug.Internals.PinsFlow,
  Atlas.IDE.Debugger.Debug.Internals.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Internals.ReturnValues,
  Atlas.IDE.Debugger.Debug.Internals.NextStatement,
  Atlas.IDE.Debugger.Debug.Internals.RunTo,
  Atlas.IDE.Debugger.Debug.Internals.Logpoint,
  Atlas.IDE.Debugger.Debug.Internals.ValueSeries,
  Atlas.IDE.Debugger.Debug.Providers.Visualizers,
  Atlas.IDE.Debugger.Debug.Providers.EditValue,
  Atlas.IDE.Debugger.Debug.Providers.Evaluate,
  Atlas.IDE.Debugger.Debug.Providers.Dialogs,
  Atlas.IDE.Debugger.Debug.Providers.Variables,
  Atlas.IDE.Debugger.Debug.Providers.InlineValues,
  Atlas.IDE.Debugger.Debug.Providers.Pins,
  Atlas.IDE.Debugger.Debug.Providers.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Providers.ReturnValues,
  Atlas.IDE.Debugger.Debug.Providers.NextStatement,
  Atlas.IDE.Debugger.Debug.Providers.RunTo,
  Atlas.IDE.Debugger.Debug.Providers.ValueSeries;

procedure TAtlasDebugCompositionValuesTests.VisualizersFollowRoot;
var
  mLogic: TAtlasDebugVisualizersLogic;
  mKind: TAtlasVisualizerKind;
  mOptions: TAtlasVisualizerOptions;
  mContext: TAtlasVisualizerContext;
begin
  mLogic := VisualizersLogic;
  Assert.AreEqual(Integer(Length(TAtlasVisualizers.SupportedTypes(TAtlasVisualizerKind.Geometry))),
    Integer(Length(mLogic.SupportedTypes(TAtlasVisualizerKind.Geometry))));
  Assert.IsTrue(mLogic.KindOfChain(['TKundenTabelle', 'TFDQuery', 'TDataSet'], mKind));
  Assert.IsTrue(mKind = TAtlasVisualizerKind.DataSets);
  Assert.IsFalse(mLogic.KindOfChain(['TKunde', 'TObject'], mKind));
  mOptions := Default(TAtlasVisualizerOptions);
  mContext := Default(TAtlasVisualizerContext);
  Assert.AreEqual(TAtlasVisualizers.Replacement(TAtlasVisualizerKind.Geometry, 'R', 'TRect',
    '(Left: 1; Top: 2; Right: 5; Bottom: 7)', mOptions, mContext), mLogic.Replacement(TAtlasVisualizerKind.Geometry,
    'R', 'TRect', '(Left: 1; Top: 2; Right: 5; Bottom: 7)', mOptions, mContext));
  Assert.AreEqual(TAtlasVisualizers.ObjectSummary('K', 'TKunde', '()', mOptions, mContext),
    mLogic.ObjectSummary('K', 'TKunde', '()', mOptions, mContext));
  Assert.IsTrue(mLogic.View(TAtlasVisualizerKind.Geometry, 'R', 'TRect', '()', mOptions, mContext).Mode =
    TAtlasVisualizers.View(TAtlasVisualizerKind.Geometry, 'R', 'TRect', '()', mOptions, mContext).Mode);
  Assert.AreEqual('abc', mLogic.Unquote('''abc'''));
  Assert.AreEqual(TAtlasVisualizerFormat.HexLineAt(TBytes.Create(65, 66), 0),
    mLogic.HexLineAt(TBytes.Create(65, 66), 0));
  Assert.IsTrue(mLogic.RgbToColor($112233) = TAtlasVisualizerFormat.RgbToColor($112233));
  Assert.AreEqual(TAtlasVisualizerFlow.HasViewer(TAtlasVisualizerKind.Geometry),
    mLogic.HasViewer(TAtlasVisualizerKind.Geometry));
  Assert.AreEqual(TAtlasVisualizerFlow.NeedsReregister(True, 'a', 'b'), mLogic.NeedsReregister(True, 'a', 'b'));
  Assert.IsFalse(mLogic.NeedsReregister(True, 'a', 'a'));
  Assert.IsFalse(mLogic.Wants(False, TAtlasVisualizerKind.Geometry, [TAtlasVisualizerKind.Geometry]));
  Assert.AreEqual(TAtlasVisualizerFlow.Shown('eigen', 'ide'), mLogic.Shown('eigen', 'ide'));
  Assert.AreEqual(TAtlasVisualizerFlow.Shown('', 'ide'), mLogic.Shown('', 'ide'));
  Assert.IsTrue(mLogic.ValidType(0, 1));
  Assert.IsFalse(mLogic.ValidType(1, 1));
end;

procedure TAtlasDebugCompositionValuesTests.EditValueFollowsRoot;
var
  mLogic: TAtlasDebugEditValueLogic;
  mInfo: TAtlasEditInfo;
  mColor: Integer;
  mPlace, mExpectedPlace: TAtlasEditPlace;
  mChange: TAtlasEditChange;
begin
  mLogic := EditValueLogic;
  Assert.AreEqual(TAtlasEditValue.Arguments('file:///C:/P/A.pas', 5, 'X'),
    mLogic.Arguments('file:///C:/P/A.pas', 5, 'X'));
  mInfo := mLogic.ReadAnswerText('kein JSON', 'X');
  Assert.AreEqual(TAtlasEditValue.ReadAnswerText('kein JSON', 'X').Expression, mInfo.Expression);
  Assert.IsTrue(mLogic.Check(mInfo, '5').Problem = TAtlasEditValue.Check(mInfo, '5').Problem);
  Assert.AreEqual(TAtlasEditValue.SetText(mInfo, ['a']), mLogic.SetText(mInfo, ['a']));
  // #RRGGBB wird zu $00BBGGRR.
  Assert.IsTrue(mLogic.ColorOf('#FF0000', mColor));
  Assert.AreEqual($0000FF, mColor);
  Assert.AreEqual(TAtlasEditValue.ColorText(mColor), mLogic.ColorText(mColor));
  Assert.AreEqual(TAtlasEditValue.SetterCall(mInfo, '5'), mLogic.SetterCall(mInfo, '5'));
  Assert.AreEqual(TAtlasEditValueFlow.OwnAction(1), mLogic.OwnAction(1));
  Assert.IsTrue(mLogic.Current(2, 2, True));
  Assert.IsFalse(mLogic.Current(1, 2, True));
  Assert.AreEqual(TAtlasEditValueFlow.Final('a', 'b', Default(TAtlasEditCheck)),
    mLogic.Final('a', 'b', Default(TAtlasEditCheck)));
  Assert.AreEqual(TAtlasEditValueFlow.Refused('a', Default(TAtlasEditCheck)),
    mLogic.Refused('a', Default(TAtlasEditCheck)));
  mPlace := Default(TAtlasEditPlace);
  mChange := mLogic.ChangeOf(mPlace, '5', 'ok');
  Assert.AreEqual(TAtlasEditValueFlow.ChangeOf(mPlace, '5', 'ok').NewValue, mChange.NewValue);
  mExpectedPlace := mPlace;
  TAtlasEditValueFlow.ApplyUndo(mExpectedPlace, mChange);
  mLogic.ApplyUndo(mPlace, mChange);
  Assert.IsTrue(mExpectedPlace.Undoing = mPlace.Undoing);
  Assert.AreEqual(mExpectedPlace.Value, mPlace.Value);
end;

procedure TAtlasDebugCompositionValuesTests.EvaluateAndDialogsFollowRoot;
var
  mEvaluate: TAtlasDebugEvaluateLogic;
  mDialogs: TAtlasDebugDialogsLogic;
  mText, mExpected: string;
  mExpressionField, mLineField: Atlas.IDE.Debugger.Debug.Contract.Dialogs.TAtlasDebugField;
begin
  // Visualizers.Format hat einen gleichnamigen Record; hier ist das Feld der Dialoge gemeint.
  mExpressionField := Atlas.IDE.Debugger.Debug.Contract.Dialogs.TAtlasDebugField.Expression;
  mLineField := Atlas.IDE.Debugger.Debug.Contract.Dialogs.TAtlasDebugField.LineNumber;
  mEvaluate := EvaluateLogic;
  Assert.AreEqual(TAtlasEvalText.ExpressionStartAt('  X := Kunde.Name;', 15),
    mEvaluate.ExpressionStartAt('  X := Kunde.Name;', 15));
  Assert.IsTrue(mEvaluate.IsStructured('(A: 1; B: 2)'));
  Assert.IsFalse(mEvaluate.IsStructured('42'));
  Assert.IsTrue(mEvaluate.IsSimple('42'));
  Assert.AreEqual(TAtlasEvalText.FieldExpression('Kunde', 'Name'), mEvaluate.FieldExpression('Kunde', 'Name'));
  Assert.AreEqual(TAtlasEvalText.Render('''a''', TAtlasEvalView.Hex, mExpected),
    mEvaluate.Render('''a''', TAtlasEvalView.Hex, mText));
  Assert.AreEqual(mExpected, mText);
  mDialogs := DialogsLogic;
  Assert.IsTrue(mDialogs.DialogOf('TInspectorForm', 'x') = TAtlasDebugDialogs.DialogOf('TInspectorForm', 'x'));
  Assert.IsTrue(mDialogs.FieldOf(TAtlasDebugDialog.Breakpoint, 'Condition') =
    TAtlasDebugDialogs.FieldOf(TAtlasDebugDialog.Breakpoint, 'Condition'));
  Assert.AreEqual(TAtlasDebugDialogs.Completes(mExpressionField),
    mDialogs.Completes(mExpressionField));
  Assert.IsFalse(mDialogs.Completes(mLineField));
  Assert.AreEqual(TAtlasDebugDialogs.ScopeLine('Unit1.pas(41)'), mDialogs.ScopeLine('Unit1.pas(41)'));
  Assert.AreEqual(TAtlasExpressionEdit.OpensAfter('Kunde', 'Kunde.', 6), mDialogs.OpensAfter('Kunde', 'Kunde.', 6));
  Assert.AreEqual(TAtlasDialogInput.NearestLabel(nil, Rect(0, 0, 10, 10)),
    mDialogs.NearestLabel(nil, Rect(0, 0, 10, 10)));
  Assert.IsTrue(mDialogs.AllSelected('abc', 0, 3));
  Assert.IsFalse(mDialogs.AllSelected('abc', 1, 3));
  Assert.AreEqual(TAtlasDialogInput.MemberTrigger('Kunde.', 6, ''), mDialogs.MemberTrigger('Kunde.', 6, ''));
  Assert.IsTrue(mDialogs.Follow(True, False, True) = TAtlasDialogInput.Follow(True, False, True));
  Assert.IsTrue(mDialogs.Follow(False, True, False) = TAtlasDialogInput.Follow(False, True, False));
  Assert.AreEqual(TAtlasDialogInput.WantsKey(Default(TAtlasDialogKeyInput)),
    mDialogs.WantsKey(Default(TAtlasDialogKeyInput)));
  Assert.AreEqual(TAtlasDialogInput.Commit('Kunde.Na', 8, 6, 'Name', False).Caret,
    mDialogs.Commit('Kunde.Na', 8, 6, 'Name', False).Caret);
end;

procedure TAtlasDebugCompositionValuesTests.VariablesInlinePinsFollowRoot;
var
  mVariables: TAtlasDebugVariablesLogic;
  mInline: TAtlasDebugInlineValuesLogic;
  mPins: TAtlasDebugPinsLogic;
  mAnswer: TAtlasVariablesAnswer;
  mPin: TAtlasDebugPin;
begin
  mVariables := VariablesLogic;
  Assert.AreEqual(TAtlasVariables.Arguments('file:///C:/P/A.pas', 5, 3),
    mVariables.Arguments('file:///C:/P/A.pas', 5, 3));
  Assert.IsFalse(mVariables.ReadAnswerText('kein JSON', mAnswer));
  Assert.AreEqual(TAtlasWatchScopes.PlaceFromFrame('Kunden.TKunde.Lies', 'C:\P\Kunden.pas').UnitName,
    mVariables.PlaceFromFrame('Kunden.TKunde.Lies', 'C:\P\Kunden.pas').UnitName);
  Assert.AreEqual(TAtlasVariablesFlow.PreviousLine('C:\P\A.pas', 3, 'C:\P\A.pas'),
    mVariables.PreviousLine('C:\P\A.pas', 3, 'C:\P\A.pas'));
  Assert.AreEqual(TAtlasVariablesFlow.PreviousLine('C:\P\A.pas', 3, 'C:\P\B.pas'),
    mVariables.PreviousLine('C:\P\A.pas', 3, 'C:\P\B.pas'));
  mInline := InlineValuesLogic;
  Assert.AreEqual(TAtlasInlineValuesFlow.ContextOf('C:\P\A.pas', 'P'), mInline.ContextOf('C:\P\A.pas', 'P'));
  Assert.IsTrue(mInline.DeferredExpired(5000, 1000));
  Assert.IsFalse(mInline.DeferredExpired(10, 1000));
  Assert.AreEqual(TAtlasInlineValuesFlow.SliceDone('X', False), mInline.SliceDone('X', False));
  Assert.AreEqual(TAtlasInlineValuesFlow.SliceDone('', True), mInline.SliceDone('', True));
  Assert.AreEqual(TAtlasInlineValuesFlow.ColumnOf(#9'X := 1;', 2, 4), mInline.ColumnOf(#9'X := 1;', 2, 4));
  Assert.IsTrue(mInline.SameLine(#9'X := 1;', '    X := 1;', 4));
  Assert.IsFalse(mInline.SameLine('X := 1;', 'X := 2;', 4));
  mPins := PinsLogic;
  Assert.IsTrue(mPins.StillStopped(True, 2, 2, True));
  Assert.IsFalse(mPins.StillStopped(True, 1, 2, True));
  Assert.IsTrue(mPins.CanOffer(True, 'X'));
  Assert.IsFalse(mPins.CanOffer(True, ''));
  Assert.AreEqual(0, Integer(Length(mPins.OnLine(nil, 3))));
  Assert.AreEqual(TAtlasPinsFlow.WantsClick(True, True, True), mPins.WantsClick(True, True, True));
  Assert.IsFalse(mPins.WantsClick(True, True, False));
  Assert.IsFalse(mPins.HitAt(nil, Point(1, 1), mPin));
end;

procedure TAtlasDebugCompositionValuesTests.SmallValueAreasFollowRoot;
var
  mMarks: TAtlasDebugObjectMarksLogic;
  mReturn: TAtlasDebugReturnValuesLogic;
  mNext: TAtlasNextStatementLogic;
  mRunTo: TAtlasRunToLogic;
  mSeries: TAtlasDebugValueSeriesLogic;
  mWatch: TAtlasReturnWatch;
  mFirst, mLast: Integer;
  mState: TAtlasRunToState;
  mMessage, mPlace: string;
begin
  mMarks := ObjectMarksLogic;
  Assert.IsTrue(mMarks.LooksLikeObject('$02A3F2C0'));
  Assert.IsFalse(mMarks.LooksLikeObject('42'));
  Assert.AreEqual(TAtlasObjectMarks.Decorate('$1000', 'Kunde', '%s [%s]'), mMarks.Decorate('$1000', 'Kunde',
    '%s [%s]'));
  mReturn := ReturnValuesLogic;
  Assert.IsFalse(mReturn.FunctionAt('', 'C:\P\A.pas', 1, mWatch));
  Assert.AreEqual(TAtlasReturnValues.HistoryLine(Default(TAtlasReturnEntry)),
    mReturn.HistoryLine(Default(TAtlasReturnEntry)));
  mNext := NextStatementLogic;
  Assert.IsTrue(mNext.Effect(5, 3, mFirst, mLast) = TAtlasNextStatementEffect.Rerun);
  Assert.IsTrue(mNext.Effect(3, 5, mFirst, mLast) = TAtlasNextStatementEffect.Skip);
  mRunTo := RunToLogic;
  Assert.AreEqual(TAtlasRunTo.CodeLine('begin'#13#10'  X := 1;'#13#10'end;', 2),
    mRunTo.CodeLine('begin'#13#10'  X := 1;'#13#10'end;', 2));
  Assert.AreEqual(0, Integer(Length(mRunTo.ToDisable(nil, 'C:\P\A.pas', 5))));
  Assert.AreEqual(0, Integer(Length(mRunTo.Without(nil, nil))));
  Assert.IsFalse(mRunTo.Parse('kein JSON', mState));
  mSeries := ValueSeriesLogic;
  Assert.IsTrue(mSeries.Split('[LOG] x=1 @ A.pas:5', '[LOG]', mMessage, mPlace) =
    TAtlasLogpointValue.Split('[LOG] x=1 @ A.pas:5', '[LOG]', mMessage, mPlace));
  Assert.AreEqual(TAtlasValueText.Text(1.5, TFormatSettings.Invariant),
    mSeries.ValueText(1.5, TFormatSettings.Invariant));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionValuesTests);

end.
