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
  end;

implementation

uses
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Providers.Rules;

function Rules: IAtlasSignatureRules;
begin
  Result := TAtlasSignatureRules.Create;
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasSignatureRulesTests);

end.
