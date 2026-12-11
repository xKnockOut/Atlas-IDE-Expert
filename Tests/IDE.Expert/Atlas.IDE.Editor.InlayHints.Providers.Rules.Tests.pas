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
  end;

implementation

uses
  Atlas.IDE.Editor.InlayHints.Contract,
  Atlas.IDE.Editor.InlayHints.Providers.Rules;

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

initialization
  TDUnitX.RegisterTestFixture(TAtlasInlayRulesTests);

end.
