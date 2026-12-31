unit Atlas.IDE.Editor.Signature.Providers.Rules.Tests;

// Die Entscheidungen des Parameter-Hints über den Vertrag (IAtlasSignatureRules): Der Provider reicht an
// Aufrufsuche und Editorplan weiter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSignatureRulesTests = class
  public
    [Test]
    procedure ScansCallAndStaysAtIt;
    [Test]
    procedure EscapeDismissesOpenHint;
    [Test]
    procedure ShiftFollowsScroll;
    [Test]
    procedure StepFollowsTheCall;
    [Test]
    procedure TakesOverloadOnlyByNameInRange;
    [Test]
    procedure ReopensOnlyOtherCall;
    [Test]
    procedure RemovedParenOnSameLineWhileClosed;
    [Test]
    procedure FormatAsksAfterQuietTicks;
    [Test]
    procedure ParenRunStopsAtLineBreak;
    [Test]
    procedure FormatLineAndMarksOfPlaceholder;
    [Test]
    procedure CountsArgumentsAgainstOverloads;
    [Test]
    procedure GivesTextsAndBoundsOfTheHint;
    [Test]
    procedure NewControllerStartsClosed;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Providers.Rules;

function Rules: IAtlasSignatureRules;
begin
  Result := TAtlasSignatureRules.Create;
end;

function FoundSite(AOpenParen: Integer): TAtlasCallSite;
begin
  Result := Default(TAtlasCallSite);
  Result.Found := True;
  Result.OpenParen := AOpenParen;
end;

/// <summary>Format('%d', [Count]): ein Platzhalter für das einzige Argument, beide in Zeile 0.</summary>
function OnePlaceholder: TAtlasSignatureFormat;
begin
  Result := Default(TAtlasSignatureFormat);
  Result.Found := True;
  Result.ArgumentCount := 1;
  Result.ProblemPlaceholder := -1;
  Result.ProblemArgument := -1;
  SetLength(Result.Placeholders, 1);
  Result.Placeholders[0].Text := '%d';
  Result.Placeholders[0].TypeChar := 'd';
  Result.Placeholders[0].Valid := True;
  Result.Placeholders[0].WidthArgument := -1;
  Result.Placeholders[0].PrecisionArgument := -1;
  Result.Placeholders[0].HasRange := True;
  Result.Placeholders[0].Range.StartCharacter := 8;
  Result.Placeholders[0].Range.EndCharacter := 10;
  SetLength(Result.Arguments, 1);
  Result.Arguments[0].StartCharacter := 14;
  Result.Arguments[0].EndCharacter := 19;
end;

{ TAtlasSignatureRulesTests }

procedure TAtlasSignatureRulesTests.ScansCallAndStaysAtIt;
var
  mRules: IAtlasSignatureRules;
  mSite: TAtlasCallSite;
begin
  mRules := Rules;
  mSite := mRules.Scan('  myList := TStringList.Create(True', 35);
  Assert.IsTrue(mSite.Found);
  Assert.AreEqual('Create', mSite.Name);
  Assert.IsTrue(mRules.StillAtCall(mSite, mSite.OpenParen));
  Assert.IsFalse(mRules.StillAtCall(mSite, mSite.OpenParen + 1));
end;

procedure TAtlasSignatureRulesTests.EscapeDismissesOpenHint;
var
  mRules: IAtlasSignatureRules;
begin
  mRules := Rules;
  Assert.AreEqual<TAtlasSignatureKey>(TAtlasSignatureKey.Dismiss, mRules.Key($1B, [], True, 1));
  Assert.AreEqual<TAtlasSignatureKey>(TAtlasSignatureKey.None, mRules.Key($1B, [], False, 1), 'Hint geschlossen');
end;

procedure TAtlasSignatureRulesTests.ShiftFollowsScroll;
begin
  Assert.AreEqual(-32, Rules.ScrollShift(10, 12, 16));
end;

procedure TAtlasSignatureRulesTests.StepFollowsTheCall;
var
  mRules: IAtlasSignatureRules;
begin
  mRules := Rules;
  Assert.AreEqual<TAtlasSignatureStep>(TAtlasSignatureStep.Update, mRules.Step(FoundSite(5), 5));
  Assert.AreEqual<TAtlasSignatureStep>(TAtlasSignatureStep.Close, mRules.Step(Default(TAtlasCallSite), 5),
    'kein Aufruf');
  Assert.AreEqual<TAtlasSignatureStep>(TAtlasSignatureStep.Close, mRules.Step(FoundSite(9), 5), 'hinter dem Aufruf');
end;

procedure TAtlasSignatureRulesTests.TakesOverloadOnlyByNameInRange;
var
  mRules: IAtlasSignatureRules;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.TakesOverload('Create', 'create', 1, 3));
  Assert.IsFalse(mRules.TakesOverload('Create', 'Free', 1, 3), 'anderer Name');
  Assert.IsFalse(mRules.TakesOverload('Create', 'Create', 0, 3), 'schon die erste');
  Assert.IsFalse(mRules.TakesOverload('Create', 'Create', 3, 3), 'hinter der Liste');
end;

procedure TAtlasSignatureRulesTests.ReopensOnlyOtherCall;
var
  mRules: IAtlasSignatureRules;
  mDismissed: TAtlasSignatureDismissed;
begin
  mRules := Rules;
  mDismissed.FileName := 'C:\Src\A.pas';
  mDismissed.OpenParen := 7;
  Assert.IsFalse(mRules.Reopens(FoundSite(7), mDismissed, 'c:\src\a.pas'), 'weggeklickter Aufruf');
  Assert.IsTrue(mRules.Reopens(FoundSite(8), mDismissed, 'C:\Src\A.pas'));
  Assert.IsTrue(mRules.Reopens(FoundSite(7), mDismissed, 'C:\Src\B.pas'));
end;

procedure TAtlasSignatureRulesTests.RemovedParenOnSameLineWhileClosed;
var
  mRules: IAtlasSignatureRules;
  mLast: TAtlasSignatureLastLine;
begin
  mRules := Rules;
  mLast.FileName := 'A.pas';
  mLast.Line := 3;
  mLast.Text := '  Foo(1)';
  Assert.IsTrue(mRules.RemovedParen(mLast, 'a.pas', 3, '  Foo(1', False));
  Assert.IsFalse(mRules.RemovedParen(mLast, 'a.pas', 3, '  Foo(1', True), 'Hint offen');
  Assert.IsFalse(mRules.RemovedParen(mLast, 'a.pas', 4, '  Foo(1', False), 'andere Zeile');
end;

procedure TAtlasSignatureRulesTests.FormatAsksAfterQuietTicks;
var
  mRules: IAtlasSignatureRules;
  mState: TAtlasSignatureFormatState;
  mAsked: Integer;
  mTick: Integer;
begin
  mRules := Rules;
  mState.Text := 'Format(';
  mState.Caret := 7;
  mState.Due := 0;
  Assert.IsFalse(mRules.FormatDue(mState, 'Format(', 7), 'unverändert');
  mAsked := 0;
  for mTick := 1 to 20 do
  begin
    if mRules.FormatDue(mState, 'Format(''%d', 10) then
    begin
      Inc(mAsked);
    end;
  end;
  Assert.AreEqual(1, mAsked, 'nach der Ruhe genau einmal');
end;

procedure TAtlasSignatureRulesTests.ParenRunStopsAtLineBreak;
var
  mRules: IAtlasSignatureRules;
begin
  mRules := Rules;
  Assert.AreEqual('(a, ', mRules.ParenRun('  Foo(a, ', 9, 5, 9));
  Assert.AreEqual('', mRules.ParenRun('Foo('#13#10'  a, ', 10, 3, 4));
end;

procedure TAtlasSignatureRulesTests.FormatLineAndMarksOfPlaceholder;
var
  mRules: IAtlasSignatureRules;
  mLine: TAtlasFormatLine;
  mMarks: TArray<TAtlasFormatMark>;
begin
  mRules := Rules;
  mLine := mRules.FormatLine(OnePlaceholder, 0);
  Assert.AreEqual(Ord(TAtlasFormatLineKind.Placeholder), Ord(mLine.Kind));
  Assert.AreEqual('d', mLine.TypeChar);
  Assert.AreEqual(Ord(TAtlasFormatLineKind.None), Ord(mRules.FormatLine(Default(TAtlasSignatureFormat), 0).Kind));
  mMarks := mRules.FormatMarks(OnePlaceholder);
  Assert.AreEqual(2, Integer(Length(mMarks)), 'Platzhalter und Argument');
  Assert.AreEqual(8, mMarks[0].Start);
  Assert.AreEqual(14, mMarks[1].Start);
  Assert.AreEqual(mMarks[0].Slot, mMarks[1].Slot, 'gleiche Farbe');
end;

procedure TAtlasSignatureRulesTests.CountsArgumentsAgainstOverloads;
var
  mRules: IAtlasSignatureRules;
  mHelp: TAtlasSignatureHelp;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.CountFits(Default(TAtlasSignature), 0));
  Assert.IsFalse(mRules.CountFits(Default(TAtlasSignature), 1), 'ohne Parameter kein zweites Argument');
  mHelp := Default(TAtlasSignatureHelp);
  SetLength(mHelp.Signatures, 1);
  SetLength(mHelp.Signatures[0].Parameters, 1);
  Assert.IsFalse(mRules.TooManyArguments(mHelp, 0));
  Assert.IsTrue(mRules.TooManyArguments(mHelp, 1));
end;

procedure TAtlasSignatureRulesTests.GivesTextsAndBoundsOfTheHint;
var
  mRules: IAtlasSignatureRules;
  mHelp: TAtlasSignatureHelp;
  mWidth: TAtlasSignatureSpanWidth;
  mLine: TRect;
begin
  mRules := Rules;
  mHelp := Default(TAtlasSignatureHelp);
  SetLength(mHelp.Signatures, 1);
  mHelp.Signatures[0].Label_ := 'Add(S: string)';
  mHelp.Signatures[0].Documentation := 'Fügt ein.';
  SetLength(mHelp.Signatures[0].Parameters, 1);
  mHelp.Signatures[0].Parameters[0].Start := 4;
  mHelp.Signatures[0].Parameters[0].Stop := 13;
  Assert.AreEqual('S', mRules.ParameterDoc(mHelp, 0, 0).Name);
  Assert.AreEqual('Fügt ein.', mRules.Summary(mHelp, 0));
  Assert.AreEqual('Add(S: string). Werte', mRules.Spoken(mHelp, 0, 1, '', 'Werte'));
  Assert.AreEqual(2, Integer(Length(mRules.CrumbParts(TArray<string>.Create('A'), 'B'))));
  mWidth :=
    function(AStart, AStop: Integer): Integer
    begin
      Result := AStop - AStart;
    end;
  Assert.AreEqual(2, Integer(Length(mRules.LabelLines('P(A; B)', 5, 0, mWidth))));
  mLine := TRect.Create(10, 100, 20, 116);
  Assert.AreEqual(118, mRules.PopupBounds(mLine, TRect.Create(0, 0, 500, 500), False, 50, 20).Top);
end;

procedure TAtlasSignatureRulesTests.NewControllerStartsClosed;
var
  mController: IAtlasSignatureController;
begin
  mController := Rules.NewController(nil);
  Assert.IsNotNull(mController);
  Assert.IsFalse(mController.Active);
  Assert.AreEqual(0, Integer(Length(mController.Help.Signatures)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSignatureRulesTests);

end.
