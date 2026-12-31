unit Atlas.IDE.Editor.InlayHints.Providers.Rules.Tests;

// Die Entscheidungen der Inlay-Hints über den Vertrag (IAtlasInlayRules): Der Provider reicht an den Plan weiter
// und legt Speicher und gemerkte Flächen an.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasInlayRulesTests = class
  public
    [Test]
    procedure KnowsSourceFiles;
    [Test]
    procedure NewStoreKnowsNothingYet;
    [Test]
    procedure NewHitsStartEmpty;
    [Test]
    procedure StoreFetchesMissingLinesOnce;
    [Test]
    procedure StoreKnowsMethodMarkAndStoredLine;
    [Test]
    procedure HitsFindRememberedArea;
    [Test]
    procedure FetchWaitsForQuietAndView;
    [Test]
    procedure VisibleLinesFromTopRow;
    [Test]
    procedure KeepShownDropsKindsTurnedOff;
    [Test]
    procedure LinesCompareWithTabs;
    [Test]
    procedure FontAndClick;
    [Test]
    procedure HitStillShownByKind;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.IDE.Editor.InlayHints.Contract,
  Atlas.IDE.Editor.InlayHints.Internals.Store,
  Atlas.IDE.Editor.InlayHints.Providers.Rules,
  Atlas.IDE.Editor.InlayHints.TestSupport;

function Rules: IAtlasInlayRules;
begin
  Result := TAtlasInlayRules.Create;
end;

{ TAtlasInlayRulesTests }

procedure TAtlasInlayRulesTests.KnowsSourceFiles;
var
  mRules: IAtlasInlayRules;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.IsSource('C:\P\Main.PAS'));
  Assert.IsFalse(mRules.IsSource('Main.dfm'));
end;

procedure TAtlasInlayRulesTests.NewStoreKnowsNothingYet;
var
  mStore: IAtlasInlayHintStore;
  mText: string;
begin
  mStore := Rules.NewStore;
  Assert.IsFalse(mStore.LineText('A.pas', 1, mText));
  mStore.SetText('A.pas', 'unit A;');
  mStore.Clear;
  Assert.IsFalse(mStore.LineText('A.pas', 1, mText));
end;

procedure TAtlasInlayRulesTests.NewHitsStartEmpty;
var
  mHits: IAtlasInlayPillHits;
begin
  mHits := Rules.NewHits;
  Assert.AreEqual(0, Integer(mHits.Count));
  mHits.Clear;
  Assert.AreEqual(0, Integer(mHits.Count));
end;

procedure TAtlasInlayRulesTests.StoreFetchesMissingLinesOnce;
var
  mStore: IAtlasInlayHintStore;
  mText: string;
  mFrom, mTo: Integer;
begin
  mStore := Rules.NewStore;
  mText := 'unit A;' + sLineBreak + 'begin' + sLineBreak + 'end.';
  mStore.SetText('A.pas', mText);
  Assert.IsTrue(mStore.Missing('A.pas', 0, 2, mFrom, mTo));
  Assert.AreEqual(0, mFrom);
  Assert.AreEqual(2, mTo, 'letzte Zeile der Datei');
  mStore.Put('A.pas', mText, mFrom, mTo, nil);
  Assert.IsFalse(mStore.Missing('A.pas', 0, 2, mFrom, mTo), 'schon geholt');
  Assert.IsFalse(mStore.Missing('B.pas', 0, 2, mFrom, mTo), 'unbekannte Datei');
end;

procedure TAtlasInlayRulesTests.StoreKnowsMethodMarkAndStoredLine;
var
  mStore: IAtlasInlayHintStore;
  mText: string;
  mHints: TArray<TAtlasInlayHint>;
  mCharacter: Integer;
  mTexts: TAtlasInlayTexts;
  mLine: TAtlasInlayLine;
begin
  mStore := Rules.NewStore;
  mText := 'unit U;' + sLineBreak + 'function TA.Mal(N: Integer): Integer;' + sLineBreak + 'end;';
  mHints := [H(1, 37, 'x')];
  mHints[0].MethodHint := True;
  mStore.SetText('A.pas', mText);
  mStore.Put('A.pas', mText, 0, 3, mHints);
  Assert.IsTrue(mStore.MethodOnLine('A.pas', 1, mCharacter));
  Assert.AreEqual(37, mCharacter);
  Assert.IsFalse(mStore.MethodOnLine('A.pas', 0, mCharacter), 'Zeile ohne Marke');
  mTexts := Default(TAtlasInlayTexts);
  mTexts.MethodWithoutSelf := 'no Self';
  Assert.IsTrue(mStore.StoredLine('A.pas', 1, mTexts, mLine));
  Assert.AreEqual(1, Integer(Length(mLine.Rows)));
  Assert.AreEqual<TAtlasInlayKind>(TAtlasInlayKind.Method, mLine.Rows[0].Kind);
  Assert.AreEqual('no Self', mLine.Rows[0].Labels[0]);
  Assert.IsFalse(mStore.StoredLine('B.pas', 1, mTexts, mLine), 'andere Datei');
end;

procedure TAtlasInlayRulesTests.HitsFindRememberedArea;
var
  mHits: IAtlasInlayPillHits;
  mHit, mFound: TAtlasInlayPillHit;
  mShown: TAtlasInlayHitShownFunc;
begin
  mHits := Rules.NewHits;
  mHit := Default(TAtlasInlayPillHit);
  mHit.FileName := 'A.pas';
  mHit.Line := 2;
  mHit.TopRow := 1;
  mHit.Rect := TRect.Create(10, 20, 50, 36);
  mHits.Remember(mHit);
  Assert.AreEqual(1, Integer(mHits.Count));
  mShown :=
    function(const AHit: TAtlasInlayPillHit): Boolean
    begin
      Result := True;
    end;
  Assert.IsTrue(mHits.Find('A.pas', 1, Point(10, 20), mShown, mFound));
  Assert.AreEqual(2, mFound.Line);
  Assert.IsFalse(mHits.Find('A.pas', 2, Point(10, 20), mShown, mFound), 'gescrollt');
  Assert.IsFalse(mHits.Find('A.pas', 1, Point(50, 20), mShown, mFound), 'rechter Rand');
end;

procedure TAtlasInlayRulesTests.FetchWaitsForQuietAndView;
var
  mRules: IAtlasInlayRules;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.FetchDue(True, False, 5000, True, True));
  Assert.IsFalse(mRules.FetchDue(False, False, 5000, True, True), 'ohne Ansicht');
  Assert.IsFalse(mRules.FetchDue(True, True, 5000, True, True), 'eben geändert');
  Assert.IsFalse(mRules.FetchDue(True, False, 0, True, True), 'Tipp-Pause');
  Assert.IsFalse(mRules.FetchDue(True, False, 5000, False, True), 'Wartezeit nach Fehler');
  Assert.IsFalse(mRules.FetchDue(True, False, 5000, True, False), 'Designer vorn');
end;

procedure TAtlasInlayRulesTests.VisibleLinesFromTopRow;
var
  mFirst, mLast: Integer;
begin
  Rules.VisibleLines(11, 40, mFirst, mLast);
  Assert.AreEqual(10, mFirst);
  Assert.AreEqual(50, mLast);
end;

procedure TAtlasInlayRulesTests.KeepShownDropsKindsTurnedOff;
var
  mRules: IAtlasInlayRules;
  mLine: TAtlasInlayLine;
begin
  mRules := Rules;
  mLine := Default(TAtlasInlayLine);
  SetLength(mLine.Rows, 1);
  mLine.Rows[0].Kind := TAtlasInlayKind.InferredTypes;
  mLine.Rows[0].Labels := ['Integer'];
  Assert.IsTrue(mRules.KeepShown(mLine, [TAtlasInlayKind.InferredTypes], False, nil));
  Assert.AreEqual(1, Integer(Length(mLine.Rows)));
  Assert.IsFalse(mRules.KeepShown(mLine, [], False, nil), 'alles aus');
end;

procedure TAtlasInlayRulesTests.LinesCompareWithTabs;
var
  mRules: IAtlasInlayRules;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.SameLine(#9'F(1);  ', '  F(1);', 2));
  Assert.IsFalse(mRules.SameLine(#9'F(1);', '  F(2);', 2));
  Assert.AreEqual(8, mRules.TailColumn('F(1);   ', 4));
end;

procedure TAtlasInlayRulesTests.FontAndClick;
var
  mRules: IAtlasInlayRules;
begin
  mRules := Rules;
  Assert.AreEqual(9, mRules.FontSize(10));
  Assert.AreEqual(6, mRules.FontSize(6));
  Assert.IsTrue(mRules.CountsAsClick(True, []));
  Assert.IsFalse(mRules.CountsAsClick(False, []), 'rechts');
  Assert.IsFalse(mRules.CountsAsClick(True, [ssCtrl]), 'Strg');
end;

procedure TAtlasInlayRulesTests.HitStillShownByKind;
var
  mRules: IAtlasInlayRules;
  mHit: TAtlasInlayPillHit;
begin
  mRules := Rules;
  mHit := Default(TAtlasInlayPillHit);
  Assert.IsTrue(mRules.HitStillShown(mHit, True, False, False, -1), 'Blockende an');
  Assert.IsFalse(mRules.HitStillShown(mHit, False, True, True, 0), 'Blockende aus');
  mHit.Actions := True;
  mHit.TargetCharacter := 37;
  Assert.IsTrue(mRules.HitStillShown(mHit, False, True, True, 37));
  Assert.IsFalse(mRules.HitStillShown(mHit, True, True, True, 30), 'Kopf geändert');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInlayRulesTests);

end.
