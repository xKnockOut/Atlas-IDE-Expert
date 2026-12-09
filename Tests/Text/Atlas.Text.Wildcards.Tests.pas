unit Atlas.Text.Wildcards.Tests;

// Tests für den Mustervergleich mit * (Atlas.Text.Wildcards): ohne Platzhalter, am Anfang, in der Mitte und am
// Ende, mehrere *, leeres Muster und leerer Text, Groß-/Kleinschreibung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextWildcardsTests = class
  public
    [Test]
    procedure WithoutStarWholeTextMustMatch;
    [Test]
    procedure StarAtEndMatchesPrefix;
    [Test]
    procedure StarAtStartMatchesSuffix;
    [Test]
    procedure StarInMiddleMatchesAnyRun;
    [Test]
    procedure StarMatchesEmptyRun;
    [Test]
    procedure SeveralStarsBacktrack;
    [Test]
    procedure EmptyPatternMatchesOnlyEmptyText;
    [Test]
    procedure OnlyStarMatchesEverything;
    [Test]
    procedure CaseOnlyIgnoredOnRequest;
  end;

implementation

uses
  Atlas.Text.Wildcards;

procedure TTextWildcardsTests.WithoutStarWholeTextMustMatch;
begin
  Assert.IsTrue(TTextWildcards.Match('main', 'main', False));
  Assert.IsFalse(TTextWildcards.Match('main', 'main-merging', False));
  Assert.IsFalse(TTextWildcards.Match('main', 'ma', False));
end;

procedure TTextWildcardsTests.StarAtEndMatchesPrefix;
begin
  Assert.IsTrue(TTextWildcards.Match('release/*', 'release/v2.5.0', False));
  Assert.IsTrue(TTextWildcards.Match('release/*', 'release/', False));
  Assert.IsFalse(TTextWildcards.Match('release/*', 'releases/v2', False));
end;

procedure TTextWildcardsTests.StarAtStartMatchesSuffix;
begin
  Assert.IsTrue(TTextWildcards.Match('*-merging', 'main-merging', False));
  Assert.IsFalse(TTextWildcards.Match('*-merging', 'main-merged', False));
end;

procedure TTextWildcardsTests.StarInMiddleMatchesAnyRun;
begin
  Assert.IsTrue(TTextWildcards.Match('feature/*/wip', 'feature/a/b/wip', False));
  Assert.IsFalse(TTextWildcards.Match('feature/*/wip', 'feature/a/b', False));
end;

procedure TTextWildcardsTests.StarMatchesEmptyRun;
begin
  Assert.IsTrue(TTextWildcards.Match('a*b', 'ab', False));
  Assert.IsTrue(TTextWildcards.Match('a*', 'a', False));
end;

procedure TTextWildcardsTests.SeveralStarsBacktrack;
begin
  Assert.IsTrue(TTextWildcards.Match('*a*b*', 'xxaxxbxx', False));
  Assert.IsTrue(TTextWildcards.Match('a*a*a', 'aaaa', False));
  Assert.IsFalse(TTextWildcards.Match('*a*b*', 'xxbxxaxx', False));
end;

procedure TTextWildcardsTests.EmptyPatternMatchesOnlyEmptyText;
begin
  Assert.IsTrue(TTextWildcards.Match('', '', False));
  Assert.IsFalse(TTextWildcards.Match('', 'x', False));
end;

procedure TTextWildcardsTests.OnlyStarMatchesEverything;
begin
  Assert.IsTrue(TTextWildcards.Match('*', '', False));
  Assert.IsTrue(TTextWildcards.Match('*', 'irgendwas/mit/Strichen', False));
  Assert.IsTrue(TTextWildcards.Match('**', 'x', False));
end;

procedure TTextWildcardsTests.CaseOnlyIgnoredOnRequest;
begin
  Assert.IsFalse(TTextWildcards.Match('Main', 'main', False));
  Assert.IsTrue(TTextWildcards.Match('Main', 'main', True));
  Assert.IsTrue(TTextWildcards.Match('RELEASE/*', 'release/v2', True));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextWildcardsTests);

end.
