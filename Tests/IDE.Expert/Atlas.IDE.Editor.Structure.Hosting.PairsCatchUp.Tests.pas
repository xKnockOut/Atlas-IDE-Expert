unit Atlas.IDE.Editor.Structure.Hosting.PairsCatchUp.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasPairsCatchUpTests = class
  public
    /// <summary>Die erste Abweichung lässt neu zeichnen, weitere zum selben Stand nicht (keine Schleife).</summary>
    [Test]
    procedure RepaintsOncePerAnalysis;
    /// <summary>Nach einer neuen Analyse (z. B. /helper eingefügt) lässt die nächste Abweichung wieder neu
    /// zeichnen.</summary>
    [Test]
    procedure NewAnalysisAllowsAnotherRepaint;
    /// <summary>Auch vor der ersten Analyse wird einmal nachgeholt.</summary>
    [Test]
    procedure MismatchBeforeFirstAnalysisRepaints;
  end;

implementation

uses
  Atlas.IDE.Editor.Structure.Hosting.PairsCatchUp;

procedure TAtlasPairsCatchUpTests.RepaintsOncePerAnalysis;
var
  mCatchUp: TAtlasPairsCatchUp;
begin
  mCatchUp := Default(TAtlasPairsCatchUp);
  mCatchUp.Analyzed;
  Assert.IsTrue(mCatchUp.RepaintAfterMismatch);
  Assert.IsFalse(mCatchUp.RepaintAfterMismatch);
  Assert.IsFalse(mCatchUp.RepaintAfterMismatch);
end;

procedure TAtlasPairsCatchUpTests.NewAnalysisAllowsAnotherRepaint;
var
  mCatchUp: TAtlasPairsCatchUp;
begin
  mCatchUp := Default(TAtlasPairsCatchUp);
  mCatchUp.Analyzed;
  Assert.IsTrue(mCatchUp.RepaintAfterMismatch);
  mCatchUp.Analyzed;
  Assert.IsTrue(mCatchUp.RepaintAfterMismatch);
  Assert.IsFalse(mCatchUp.RepaintAfterMismatch);
end;

procedure TAtlasPairsCatchUpTests.MismatchBeforeFirstAnalysisRepaints;
var
  mCatchUp: TAtlasPairsCatchUp;
begin
  mCatchUp := Default(TAtlasPairsCatchUp);
  Assert.IsTrue(mCatchUp.RepaintAfterMismatch);
  Assert.IsFalse(mCatchUp.RepaintAfterMismatch);
end;

end.
