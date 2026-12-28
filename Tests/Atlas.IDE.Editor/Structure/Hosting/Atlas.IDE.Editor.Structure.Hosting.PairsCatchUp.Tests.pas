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
    /// <summary>Eine nicht passende Analyse reiht genau ein Neuzeichnen ein; es läuft erst im Hauptthread.
    /// </summary>
    [Test]
    procedure MismatchQueuesOneRepaint;
    /// <summary>Solange ein Neuzeichnen wartet, reiht auch ein zweiter Editor keines ein; danach wieder.</summary>
    [Test]
    procedure PendingRepaintBlocksFurtherQueueing;
    /// <summary>Verwirft das Abmelden des Moduls ein wartendes Neuzeichnen, wird nach dem Wieder-Anmelden wieder
    /// neu gezeichnet (#3926).</summary>
    [Test]
    procedure WorksAgainAfterModuleCameBack;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.MainThread,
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

procedure TAtlasPairsCatchUpTests.MismatchQueuesOneRepaint;
var
  mCatchUp: TAtlasPairsCatchUp;
  mCount: Integer;
begin
  mCount := 0;
  mCatchUp := Default(TAtlasPairsCatchUp);
  mCatchUp.Analyzed;
  mCatchUp.Mismatched(
    procedure
    begin
      Inc(mCount);
    end);
  Assert.AreEqual(0, mCount, 'erst im Hauptthread');
  CheckSynchronize;
  Assert.AreEqual(1, mCount, 'einmal neu gezeichnet');
  mCatchUp.Mismatched(
    procedure
    begin
      Inc(mCount);
    end);
  CheckSynchronize;
  Assert.AreEqual(1, mCount, 'ohne neue Analyse kein zweites Mal');
end;

procedure TAtlasPairsCatchUpTests.PendingRepaintBlocksFurtherQueueing;
var
  mFirst, mSecond: TAtlasPairsCatchUp;
  mCount: Integer;
  mRepaint: TThreadProcedure;
begin
  mCount := 0;
  mRepaint :=
    procedure
    begin
      Inc(mCount);
    end;
  mFirst := Default(TAtlasPairsCatchUp);
  mSecond := Default(TAtlasPairsCatchUp);
  mFirst.Mismatched(mRepaint);
  mSecond.Mismatched(mRepaint);
  CheckSynchronize;
  Assert.AreEqual(1, mCount, 'ein wartendes Neuzeichnen genügt');
  mFirst.Analyzed;
  mFirst.Mismatched(mRepaint);
  CheckSynchronize;
  Assert.AreEqual(2, mCount, 'nach dem Neuzeichnen wieder eingereiht');
end;

procedure TAtlasPairsCatchUpTests.WorksAgainAfterModuleCameBack;
var
  mCatchUp: TAtlasPairsCatchUp;
  mCount: Integer;
  mRepaint: TThreadProcedure;
begin
  mCount := 0;
  mRepaint :=
    procedure
    begin
      Inc(mCount);
    end;
  mCatchUp := Default(TAtlasPairsCatchUp);
  mCatchUp.Mismatched(mRepaint);
  // Wie beim Ab- und Anmelden des Moduls: Was noch wartet, entfällt.
  TAtlasMainThread.CloseModule(TAtlasMainThread.ModuleOf(mRepaint));
  TAtlasMainThread.OpenModule(TAtlasMainThread.ModuleOf(mRepaint));
  CheckSynchronize;
  Assert.AreEqual(0, mCount, 'verworfen');
  TAtlasPairsCatchUp.Reset;
  mCatchUp := Default(TAtlasPairsCatchUp);
  mCatchUp.Mismatched(mRepaint);
  CheckSynchronize;
  Assert.AreEqual(1, mCount, 'nach dem Anmelden wieder neu gezeichnet');
end;

end.
