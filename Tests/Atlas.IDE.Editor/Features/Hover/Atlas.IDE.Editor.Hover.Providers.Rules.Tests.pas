unit Atlas.IDE.Editor.Hover.Providers.Rules.Tests;

// Die Entscheidungen des Hover-Tooltips über den Vertrag (IAtlasHoverRules): Der Provider reicht an Plan, Tasten,
// Verlauf und Help Insight weiter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHoverRulesTests = class
  public
    [Test]
    procedure FindsWordAndKeyUnderMouse;
    [Test]
    procedure ExampleIdFallsBackToRule;
    [Test]
    procedure NewHistoryStartsEmptyAndRemembers;
    [Test]
    procedure KnowsHelpInsightWindow;
    [Test]
    procedure ContentNeedsFindingProblemOrDebugValue;
    [Test]
    procedure ReassignedOnlyForChosenTarget;
    [Test]
    procedure TypeChainStartsWithDeclaredType;
    [Test]
    procedure FailedValueWithoutNoteNeedsExplanation;
    [Test]
    procedure SubjectIsSelectedRowOrValue;
    [Test]
    procedure VisualizeKeyFollowsType;
    [Test]
    procedure CopiesSelectionMembersOrDeclaration;
    [Test]
    procedure ActionTagsNameTheAction;
    [Test]
    procedure OpensOnlyWebAndMailLinks;
    [Test]
    procedure EscapeClosesShownTooltip;
    [Test]
    procedure OtherKeyClosesUnlessPinnedOrModifier;
    [Test]
    procedure TrackAndHideSteps;
    [Test]
    procedure ReportsUnseenHelpInsight;
    /// <summary>Die Antwort des Servers wird zum Inhalt und danach freigegeben; nil gibt leeren Inhalt.</summary>
    [Test]
    procedure ReadsServerResponse;
  end;

implementation

uses
  System.Classes,
  System.JSON,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.IDE.Editor.Hover.Internals.Plan,
  Atlas.IDE.Editor.Hover.Providers.Rules;

function Rules: IAtlasHoverRules;
begin
  Result := TAtlasHoverRules.Create;
end;

{ TAtlasHoverRulesTests }

procedure TAtlasHoverRulesTests.FindsWordAndKeyUnderMouse;
var
  mRules: IAtlasHoverRules;
  mStart: Integer;
  mStop: Integer;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.WordAt('  Form1.Caption := X;', 10, mStart, mStop));
  Assert.AreEqual(8, mStart);
  Assert.AreEqual(15, mStop);
  Assert.AreEqual('a.pas|3|7', mRules.WordKey('a.pas', 3, 7));
  Assert.AreEqual('a.pas|3|p7', mRules.ProblemKey('a.pas', 3, 7));
end;

procedure TAtlasHoverRulesTests.ExampleIdFallsBackToRule;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.AreEqual('empty-except', mRules.ExampleId('empty-except', ''), 'ohne Katalogeintrag die Regel');
  Assert.AreEqual('W1035', mRules.ExampleId('empty-except', 'W1035'));
end;

procedure TAtlasHoverRulesTests.NewHistoryStartsEmptyAndRemembers;
var
  mHistory: IAtlasHoverHistory;
  mData: TAtlasHoverData;
begin
  mHistory := Rules.NewHistory;
  Assert.AreEqual(0, Integer(mHistory.Count));
  Assert.IsFalse(mHistory.CanGoBack);
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'procedure Foo;';
  mHistory.Start(mData);
  Assert.AreEqual(1, Integer(mHistory.Count));
  mHistory.Pinned := True;
  Assert.IsTrue(mHistory.Pinned);
  mHistory.Clear;
  Assert.AreEqual(0, Integer(mHistory.Count));
end;

procedure TAtlasHoverRulesTests.KnowsHelpInsightWindow;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.AreEqual('THelpInsightWindowImpl', mRules.HelpInsightClass);
  Assert.IsTrue(mRules.IsHelpInsightWindow(mRules.HelpInsightClass));
  Assert.IsTrue(mRules.HidesHelpInsight(mRules.HelpInsightClass, True, True));
  Assert.IsFalse(mRules.HidesHelpInsight(mRules.HelpInsightClass, False, True));
  Assert.AreEqual('B.pas', mRules.HelpInsightFile('B.pas', 'A.pas'));
end;

procedure TAtlasHoverRulesTests.ContentNeedsFindingProblemOrDebugValue;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.IsFalse(mRules.HasContent(False, 0, False), 'nichts gefunden, kein Problem, kein Wert');
  Assert.IsTrue(mRules.HasContent(True, 0, False), 'Fundstelle');
  Assert.IsTrue(mRules.HasContent(False, 1, False), 'Problem');
  Assert.IsTrue(mRules.HasContent(False, 0, True), 'Wert des Debuggers');
end;

procedure TAtlasHoverRulesTests.ReassignedOnlyForChosenTarget;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.ShowsReassigned(True, 'locals,varParams', 'locals'));
  Assert.IsFalse(mRules.ShowsReassigned(True, 'varParams', 'locals'), 'nicht gewählt');
  Assert.IsFalse(mRules.ShowsReassigned(False, 'locals', 'locals'), 'abgeschaltet');
end;

procedure TAtlasHoverRulesTests.TypeChainStartsWithDeclaredType;
var
  mData: TAtlasHoverData;
  mChain: TArray<string>;
begin
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'var Items: TStringList';
  SetLength(mData.Ancestors, 1);
  mData.Ancestors[0].Name := 'TStrings';
  mChain := Rules.TypeChain(mData);
  Assert.AreEqual(2, Integer(Length(mChain)));
  Assert.AreEqual('TStringList', mChain[0]);
  Assert.AreEqual('TStrings', mChain[1]);
end;

procedure TAtlasHoverRulesTests.FailedValueWithoutNoteNeedsExplanation;
var
  mRules: IAtlasHoverRules;
  mValue: TAtlasDebugValue;
begin
  mRules := Rules;
  mValue := TAtlasDebugValue.Failed('X', 'inaccessible');
  Assert.IsTrue(mRules.NeedsExplanation(mValue));
  mValue.Note.Caption := 'note';
  Assert.IsFalse(mRules.NeedsExplanation(mValue), 'schon erklärt');
  Assert.IsFalse(mRules.NeedsExplanation(TAtlasDebugValue.Evaluated('X', '1')), 'Wert');
end;

procedure TAtlasHoverRulesTests.SubjectIsSelectedRowOrValue;
var
  mRules: IAtlasHoverRules;
  mValue: TAtlasDebugValue;
begin
  mRules := Rules;
  mValue := TAtlasDebugValue.Evaluated('List', '(Count: 1)');
  SetLength(mValue.Rows, 1);
  mValue.Rows[0].Expression := 'List[0]';
  mValue.Rows[0].Text := '42';
  Assert.AreEqual('List[0]', mRules.Subject(mValue, 0).Expression);
  Assert.AreEqual('42', mRules.Subject(mValue, 0).Text);
  Assert.AreEqual('List', mRules.Subject(mValue, -1).Expression, 'ohne Zeile der Wert');
  Assert.AreEqual('List', mRules.Subject(mValue, 1).Expression, 'hinter den Zeilen der Wert');
end;

procedure TAtlasHoverRulesTests.VisualizeKeyFollowsType;
var
  mRules: IAtlasHoverRules;
  mValue: TAtlasDebugValue;
begin
  mRules := Rules;
  mValue := TAtlasDebugValue.Evaluated('Color', '255');
  Assert.AreEqual(mRules.VisualizeKey(mValue, 'var Color: TColor'), mRules.VisualizeKey(mValue, 'var Color: TColor'));
  Assert.AreNotEqual(mRules.VisualizeKey(mValue, 'var Color: TColor'),
    mRules.VisualizeKey(mValue, 'var Color: Integer'));
end;

procedure TAtlasHoverRulesTests.CopiesSelectionMembersOrDeclaration;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.AreEqual<TAtlasHoverCopySource>(TAtlasHoverCopySource.Selection, mRules.CopySource(True, 3));
  Assert.AreEqual<TAtlasHoverCopySource>(TAtlasHoverCopySource.Members, mRules.CopySource(False, 3));
  Assert.AreEqual<TAtlasHoverCopySource>(TAtlasHoverCopySource.Declaration, mRules.CopySource(False, 0));
end;

procedure TAtlasHoverRulesTests.ActionTagsNameTheAction;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.AreEqual('rule.fix', mRules.ProblemActionTag(TAtlasHoverProblemAction.Fix, 0));
  Assert.AreEqual('related:2', mRules.ProblemActionTag(TAtlasHoverProblemAction.Related, 2));
  Assert.AreEqual('', mRules.ProblemActionTag(TAtlasHoverProblemAction.Example, 0));
end;

procedure TAtlasHoverRulesTests.OpensOnlyWebAndMailLinks;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.OpensUrl('https://docwiki.embarcadero.com'));
  Assert.IsTrue(mRules.OpensUrl('mailto:a@b.c'));
  Assert.IsFalse(mRules.OpensUrl('file:///C:/Windows/notepad.exe'));
end;

procedure TAtlasHoverRulesTests.EscapeClosesShownTooltip;
var
  mRules: IAtlasHoverRules;
  mState: TAtlasHoverKeyState;
begin
  mRules := Rules;
  mState := Default(TAtlasHoverKeyState);
  Assert.AreEqual<TAtlasHoverKeyCommand>(TAtlasHoverKeyCommand.None,
    mRules.KeyCommand(TAtlasHoverKeys.cVkEscape, [], mState), 'nicht gezeigt');
  mState.Shown := True;
  Assert.AreEqual<TAtlasHoverKeyCommand>(TAtlasHoverKeyCommand.Close,
    mRules.KeyCommand(TAtlasHoverKeys.cVkEscape, [], mState));
  Assert.AreEqual<TAtlasHoverKeyCommand>(TAtlasHoverKeyCommand.None,
    mRules.KeyCommand(TAtlasHoverKeys.cVkEscape, [ssShift], mState), 'mit Umschalt');
end;

procedure TAtlasHoverRulesTests.OtherKeyClosesUnlessPinnedOrModifier;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.ClosesAfter(Ord('A'), False, False));
  Assert.IsFalse(mRules.ClosesAfter(Ord('A'), True, False), 'genommen');
  Assert.IsFalse(mRules.ClosesAfter(Ord('A'), False, True), 'angeheftet');
  Assert.IsTrue(mRules.IsModifier(TAtlasHoverKeys.cVkMenu));
  Assert.IsFalse(mRules.IsModifier(TAtlasHoverKeys.cVkEscape));
end;

procedure TAtlasHoverRulesTests.TrackAndHideSteps;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.AreEqual<TAtlasHoverTrack>(TAtlasHoverTrack.Leave, mRules.Track('', 'a', 'a'));
  Assert.AreEqual<TAtlasHoverTrack>(TAtlasHoverTrack.Stay, mRules.Track('a', 'a', 'b'));
  Assert.AreEqual<TAtlasHoverTrack>(TAtlasHoverTrack.Restart, mRules.Track('b', 'a', 'a'));
  Assert.AreEqual<TAtlasHoverHideStep>(TAtlasHoverHideStep.Close, mRules.HideStep(True, False, False, True));
  Assert.AreEqual<TAtlasHoverHideStep>(TAtlasHoverHideStep.KeepPinned, mRules.HideStep(True, True, False, True));
  Assert.AreEqual<TAtlasHoverHideStep>(TAtlasHoverHideStep.Recheck, mRules.HideStep(True, False, True, True));
end;

procedure TAtlasHoverRulesTests.ReportsUnseenHelpInsight;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.HelpInsightUnseen(True, True, False));
  Assert.IsFalse(mRules.HelpInsightUnseen(True, True, True), 'gesehen');
  Assert.IsFalse(mRules.HelpInsightUnseen(True, False, False), 'nie gezeigt');
end;

procedure TAtlasHoverRulesTests.ReadsServerResponse;
var
  mRules: IAtlasHoverRules;
  mData: TAtlasHoverData;
begin
  mRules := TAtlasHoverRules.Create;
  mData := mRules.ReadResponse(TJSONObject.ParseJSONValue(
    '{"contents": "x", "atlas": {"declaration": "var Zahl: Integer", "unit": "Haupt"}}'));
  Assert.AreEqual('var Zahl: Integer', mData.Declaration);
  Assert.AreEqual('Haupt', mData.UnitName);
  Assert.IsFalse(mRules.ReadResponse(nil).Found, 'ohne Antwort nichts');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHoverRulesTests);

end.
