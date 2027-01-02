unit Atlas.Common.Licenses.Policy.Tests;

// Tests der Lizenzregeln (#3615): Muster aus sbom.licenses.deny und .review (Atlas.Common.Licenses.Policy) und die
// Stufe von Lizenzausdrücken mit OR, AND und WITH (TSpdxExpression.Rate).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLicensePolicyTests = class
  public
    [Test]
    procedure PatternMatchesExactIdIgnoringCase;
    [Test]
    procedure StarAtTheEndMeansBeginsWith;
    [Test]
    procedure PlusCountsAsOrLater;
    [Test]
    procedure PatternWithoutStarDoesNotMatchLongerId;
    [Test]
    procedure UsablePatternsAreTold;
    [Test]
    procedure UnknownPatternsAreTold;
    [Test]
    procedure SimpleIdIsRatedByItsPattern;
    [Test]
    procedure DeniedBeatsReview;
    [Test]
    procedure OrTakesTheMildestAlternative;
    [Test]
    procedure AndTakesTheStrictestPart;
    [Test]
    procedure ExceptionDoesNotLiftDeny;
    [Test]
    procedure BracketsGroup;
    [Test]
    procedure EmptyExpressionIsAllowed;
    [Test]
    procedure VerdictNamesTheDecidingIdAndPattern;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Licenses.Contract,
  Atlas.Common.Licenses.Policy;

const
  cDeny: array[0..1] of string = ('GPL-*', 'AGPL-*');
  cReview: array[0..1] of string = ('LGPL-*', 'MPL-*');

function Decide(const AExpression: string): TLicenseVerdict;
begin
  Result := TLicensePolicy.Decide(AExpression, TArray<string>.Create(cDeny[0], cDeny[1]),
    TArray<string>.Create(cReview[0], cReview[1]));
end;

procedure TLicensePolicyTests.PatternMatchesExactIdIgnoringCase;
begin
  Assert.IsTrue(TLicensePolicy.Matches('MIT', 'MIT'));
  Assert.IsTrue(TLicensePolicy.Matches('mit', 'MIT'));
  Assert.IsTrue(TLicensePolicy.Matches(' Apache-2.0 ', 'apache-2.0'));
  Assert.IsFalse(TLicensePolicy.Matches('MIT', 'BSD-3-Clause'));
  Assert.IsFalse(TLicensePolicy.Matches('', 'MIT'));
  Assert.IsFalse(TLicensePolicy.Matches('MIT', ''));
end;

procedure TLicensePolicyTests.StarAtTheEndMeansBeginsWith;
begin
  Assert.IsTrue(TLicensePolicy.Matches('GPL-*', 'GPL-3.0-only'));
  Assert.IsTrue(TLicensePolicy.Matches('GPL-*', 'GPL-2.0-or-later'));
  Assert.IsTrue(TLicensePolicy.Matches('LGPL-2.1*', 'LGPL-2.1-only'));
  Assert.IsTrue(TLicensePolicy.Matches('LGPL-2.1*', 'LGPL-2.1'));
  Assert.IsFalse(TLicensePolicy.Matches('GPL-*', 'LGPL-3.0-only'), 'LGPL beginnt nicht mit GPL-');
  Assert.IsFalse(TLicensePolicy.Matches('GPL-*', 'AGPL-3.0-only'));
end;

procedure TLicensePolicyTests.PlusCountsAsOrLater;
begin
  Assert.IsTrue(TLicensePolicy.Matches('GPL-2.0-or-later', 'GPL-2.0+'));
  Assert.IsTrue(TLicensePolicy.Matches('GPL-2.0+', 'GPL-2.0+'));
  Assert.IsTrue(TLicensePolicy.Matches('GPL-*', 'GPL-2.0+'));
  Assert.IsFalse(TLicensePolicy.Matches('GPL-3.0-or-later', 'GPL-2.0+'));
end;

procedure TLicensePolicyTests.PatternWithoutStarDoesNotMatchLongerId;
begin
  Assert.IsFalse(TLicensePolicy.Matches('GPL-3.0', 'GPL-3.0-only'));
  Assert.IsTrue(TLicensePolicy.Matches('GPL-3.0', 'GPL-3.0'));
end;

procedure TLicensePolicyTests.UsablePatternsAreTold;
begin
  Assert.IsTrue(TLicensePolicy.IsPattern('GPL-*'));
  Assert.IsTrue(TLicensePolicy.IsPattern('MIT'));
  Assert.IsTrue(TLicensePolicy.IsPattern('LicenseRef-Firma'));
  Assert.IsFalse(TLicensePolicy.IsPattern(''), 'leer');
  Assert.IsFalse(TLicensePolicy.IsPattern('  '), 'nur Leerzeichen');
  Assert.IsFalse(TLicensePolicy.IsPattern('*'), 'alles verbieten ist kein Muster');
  Assert.IsFalse(TLicensePolicy.IsPattern('G*PL'), '* nur am Ende');
  Assert.IsFalse(TLicensePolicy.IsPattern('GPL-2.0 OR MIT'), 'Ausdruck statt Kennung');
  Assert.IsFalse(TLicensePolicy.IsPattern('(MIT)'));
end;

procedure TLicensePolicyTests.UnknownPatternsAreTold;
begin
  Assert.IsTrue(TLicensePolicy.IsKnown('GPL-*'));
  Assert.IsTrue(TLicensePolicy.IsKnown('MIT'));
  Assert.IsTrue(TLicensePolicy.IsKnown('LicenseRef-Firma'));
  Assert.IsTrue(TLicensePolicy.IsKnown('MPL-2.0+'), '+ für „oder neuer“');
  Assert.IsFalse(TLicensePolicy.IsKnown('GLP-3.0+'), 'Tippfehler mit +');
  Assert.IsFalse(TLicensePolicy.IsKnown('+'));
  Assert.IsFalse(TLicensePolicy.IsKnown('GLP-*'), 'Tippfehler');
  Assert.IsFalse(TLicensePolicy.IsKnown('Nonsense'));
end;

procedure TLicensePolicyTests.SimpleIdIsRatedByItsPattern;
begin
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(Decide('GPL-3.0-only').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(Decide('AGPL-3.0-or-later').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Review), Ord(Decide('LGPL-2.1-only').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Review), Ord(Decide('MPL-1.1').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(Decide('MIT').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(Decide('Apache-2.0').Level));
end;

procedure TLicensePolicyTests.DeniedBeatsReview;
var
  mVerdict: TLicenseVerdict;
begin
  mVerdict := TLicensePolicy.Decide('LGPL-2.1-only', TArray<string>.Create('LGPL-*'), TArray<string>.Create('LGPL-*'));
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(mVerdict.Level), 'in beiden Listen gilt deny');
end;

procedure TLicensePolicyTests.OrTakesTheMildestAlternative;
begin
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(Decide('GPL-2.0-only OR MIT').Level),
    'eine Alternative ist erlaubt');
  Assert.AreEqual(Ord(TLicenseLevel.Review), Ord(Decide('MPL-1.1 OR LGPL-2.1-or-later').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Review), Ord(Decide('GPL-3.0-only OR MPL-2.0').Level),
    'die mildere Alternative ist zu prüfen');
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(Decide('GPL-2.0-only OR AGPL-3.0-only').Level));
end;

procedure TLicensePolicyTests.AndTakesTheStrictestPart;
begin
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(Decide('MIT AND GPL-3.0-only').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Review), Ord(Decide('MIT AND MPL-2.0').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(Decide('MIT AND Apache-2.0').Level));
end;

procedure TLicensePolicyTests.ExceptionDoesNotLiftDeny;
begin
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(Decide('GPL-2.0-only WITH Classpath-exception-2.0').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(Decide('MIT WITH Classpath-exception-2.0').Level));
end;

procedure TLicensePolicyTests.BracketsGroup;
begin
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(Decide('(GPL-2.0-only OR MIT) AND Apache-2.0').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(Decide('GPL-2.0-only OR (MIT AND AGPL-3.0-only)').Level));
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(Decide('(GPL-2.0-only OR AGPL-3.0-only) AND MIT').Level));
end;

procedure TLicensePolicyTests.EmptyExpressionIsAllowed;
begin
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(Decide('').Level));
  Assert.AreEqual('', Decide('').Pattern);
end;

procedure TLicensePolicyTests.VerdictNamesTheDecidingIdAndPattern;
var
  mVerdict: TLicenseVerdict;
begin
  mVerdict := Decide('MIT AND GPL-3.0-only');
  Assert.AreEqual('GPL-3.0-only', mVerdict.Id);
  Assert.AreEqual('GPL-*', mVerdict.Pattern);
  mVerdict := Decide('MPL-1.1 OR LGPL-2.1-or-later');
  Assert.AreEqual('MPL-1.1', mVerdict.Id, 'bei gleicher Stufe bestimmt die erste Kennung');
  Assert.AreEqual('MPL-*', mVerdict.Pattern);
  mVerdict := Decide('MIT');
  Assert.AreEqual('MIT', mVerdict.Id);
  Assert.AreEqual('', mVerdict.Pattern);
end;

initialization
  TDUnitX.RegisterTestFixture(TLicensePolicyTests);

end.
