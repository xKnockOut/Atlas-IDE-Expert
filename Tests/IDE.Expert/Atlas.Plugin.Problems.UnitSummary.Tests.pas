unit Atlas.Plugin.Problems.UnitSummary.Tests;

// Leiste mit den Befundzahlen der Unit (#2571), die Entscheidung: wann sie erscheint (nach der ersten vollständigen
// Prüfung, nur wenn es etwas zu sagen gibt, nicht nach dem Schließen), was sie zählt, wie sich die Zahlen des Servers
// halten und dass geschlossene Units je Unit gelten.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.UnitSummary,
  Atlas.Plugin.Problems.UnitSummary;

type
  [TestFixture]
  TAtlasUnitSummaryTests = class
  private
    FLedger: TAtlasUnitFactsLedger;
    FDismissed: TAtlasUnitSummaryDismissed;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OnlyAFullResultIdIsAComplete;
    [Test]
    procedure NothingBeforeTheFirstCheck;
    [Test]
    procedure NothingWithoutFindings;
    [Test]
    procedure HintsCountTowardsTheMinimum;
    [Test]
    procedure MinimumBelowOneActsAsOne;
    [Test]
    procedure SwitchOffAndDismissedHideTheBar;
    [Test]
    procedure FixNeedsTheOfferAndFixableFindings;
    [Test]
    procedure CountOfNamesTheKinds;
    [Test]
    procedure ClickTargetIsTheTopmostFindingOfTheKind;
    [Test]
    procedure ClickTargetSkipsWhatTheBarDoesNotCount;
    [Test]
    procedure WithoutAFindingOfTheKindThereIsNoTarget;
    [Test]
    procedure ViewsAreTheSameOnlyWithEqualNumbers;
    [Test]
    procedure DismissedIsPerUnitAndIgnoresCase;
    [Test]
    procedure DismissedIsForgottenWithClear;
    [Test]
    procedure LedgerKeepsTheFactsOfAFile;
    [Test]
    procedure LedgerAsksOncePerCompleteResult;
    [Test]
    procedure LedgerDropsStaleFactsOfAChangedReport;
    [Test]
    procedure LedgerKeepsFactsOfAnUnchangedReport;
    [Test]
    procedure LedgerForgetsWhatIsNotWanted;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.InlineHints;

const
  cFile = 'C:\P\Unit1.pas';

function Counts(AErrors, AWarnings, AHints: Integer): TAtlasProblemCounts;
begin
  Result := Default(TAtlasProblemCounts);
  Result.Errors := AErrors;
  Result.Warnings := AWarnings;
  Result.Hints := AHints;
end;

function ViewOf(AErrors, AWarnings, AHints: Integer): TAtlasUnitSummaryView;
begin
  Result := TAtlasUnitSummaryView.Create(Counts(AErrors, AWarnings, AHints), TAtlasUnitFacts.Create(9, 31));
end;

function Finding(ALine, ACharacter: Integer; ASeverity: TAtlasProblemSeverity): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ALine;
  Result.StartCharacter := ACharacter;
  Result.Severity := ASeverity;
  Result.Code := 'unused-local';
  Result.Source := 'atlas';
end;

procedure TAtlasUnitSummaryTests.Setup;
begin
  FLedger := TAtlasUnitFactsLedger.Create;
  FDismissed := TAtlasUnitSummaryDismissed.Create;
end;

procedure TAtlasUnitSummaryTests.TearDown;
begin
  FreeAndNil(FLedger);
  FreeAndNil(FDismissed);
end;

procedure TAtlasUnitSummaryTests.OnlyAFullResultIdIsAComplete;
begin
  Assert.IsFalse(TAtlasUnitSummaryPlan.Complete(''), 'noch keine Prüfung');
  Assert.IsFalse(TAtlasUnitSummaryPlan.Complete('r7:partial'), 'Teilergebnis des Servers');
  Assert.IsTrue(TAtlasUnitSummaryPlan.Complete('r7'));
end;

procedure TAtlasUnitSummaryTests.NothingBeforeTheFirstCheck;
begin
  Assert.IsFalse(TAtlasUnitSummaryPlan.Shown(True, 1, False, False, ViewOf(2, 7, 12)));
  Assert.IsTrue(TAtlasUnitSummaryPlan.Shown(True, 1, True, False, ViewOf(2, 7, 12)));
end;

procedure TAtlasUnitSummaryTests.NothingWithoutFindings;
begin
  Assert.IsFalse(TAtlasUnitSummaryPlan.Shown(True, 1, True, False, ViewOf(0, 0, 0)), 'es gibt nichts zu sagen');
  Assert.IsTrue(TAtlasUnitSummaryPlan.Shown(True, 1, True, False, ViewOf(0, 0, 1)));
end;

procedure TAtlasUnitSummaryTests.HintsCountTowardsTheMinimum;
begin
  Assert.IsTrue(TAtlasUnitSummaryPlan.Shown(True, 5, True, False, ViewOf(0, 0, 5)), 'fünf Hinweise reichen');
  Assert.IsFalse(TAtlasUnitSummaryPlan.Shown(True, 5, True, False, ViewOf(1, 1, 2)), 'vier sind zu wenig');
  Assert.IsTrue(TAtlasUnitSummaryPlan.Shown(True, 5, True, False, ViewOf(1, 1, 3)));
end;

procedure TAtlasUnitSummaryTests.MinimumBelowOneActsAsOne;
begin
  Assert.IsFalse(TAtlasUnitSummaryPlan.Shown(True, 0, True, False, ViewOf(0, 0, 0)));
  Assert.IsTrue(TAtlasUnitSummaryPlan.Shown(True, -3, True, False, ViewOf(1, 0, 0)));
end;

procedure TAtlasUnitSummaryTests.SwitchOffAndDismissedHideTheBar;
begin
  Assert.IsFalse(TAtlasUnitSummaryPlan.Shown(False, 1, True, False, ViewOf(2, 7, 12)), 'problems.unitSummary aus');
  Assert.IsFalse(TAtlasUnitSummaryPlan.Shown(True, 1, True, True, ViewOf(2, 7, 12)), 'vom Benutzer geschlossen');
end;

procedure TAtlasUnitSummaryTests.FixNeedsTheOfferAndFixableFindings;
var
  mView: TAtlasUnitSummaryView;
begin
  mView := ViewOf(2, 7, 12);
  Assert.IsFalse(TAtlasUnitSummaryPlan.CanFix(mView), 'Sammelkorrektur nicht angeboten');
  mView.FixOffered := True;
  Assert.IsTrue(TAtlasUnitSummaryPlan.CanFix(mView));
  mView.Facts := TAtlasUnitFacts.Create(0, 31);
  Assert.IsFalse(TAtlasUnitSummaryPlan.CanFix(mView), 'nichts behebbar');
  mView.Facts := Default(TAtlasUnitFacts);
  Assert.IsFalse(TAtlasUnitSummaryPlan.CanFix(mView), 'Zahlen des Servers unbekannt');
end;

procedure TAtlasUnitSummaryTests.CountOfNamesTheKinds;
var
  mView: TAtlasUnitSummaryView;
begin
  mView := ViewOf(2, 7, 12);
  Assert.AreEqual(2, TAtlasUnitSummaryPlan.CountOf(mView, TAtlasFindingKind.Error));
  Assert.AreEqual(7, TAtlasUnitSummaryPlan.CountOf(mView, TAtlasFindingKind.Warning));
  Assert.AreEqual(12, TAtlasUnitSummaryPlan.CountOf(mView, TAtlasFindingKind.Info), 'Info sind die Hinweise');
end;

procedure TAtlasUnitSummaryTests.ClickTargetIsTheTopmostFindingOfTheKind;
var
  mProblems: TArray<TAtlasProblem>;
  mTarget: TAtlasProblem;
begin
  mProblems := TArray<TAtlasProblem>.Create(Finding(30, 2, TAtlasProblemSeverity.Hint),
    Finding(12, 9, TAtlasProblemSeverity.Information), Finding(12, 4, TAtlasProblemSeverity.Hint),
    Finding(0, 0, TAtlasProblemSeverity.Warning), Finding(5, 0, TAtlasProblemSeverity.Error));
  Assert.IsTrue(TAtlasUnitSummaryPlan.TargetOf(mProblems, TAtlasFindingKind.Info, mTarget));
  Assert.AreEqual(12, mTarget.StartLine);
  Assert.AreEqual(4, mTarget.StartCharacter, 'in der Zeile der linke');
  Assert.IsTrue(TAtlasUnitSummaryPlan.TargetOf(mProblems, TAtlasFindingKind.Warning, mTarget));
  Assert.AreEqual(0, mTarget.StartLine, 'auch ganz am Anfang der Datei');
end;

procedure TAtlasUnitSummaryTests.ClickTargetSkipsWhatTheBarDoesNotCount;
var
  mCompiler, mTarget: TAtlasProblem;
begin
  mCompiler := Finding(3, 0, TAtlasProblemSeverity.Hint);
  mCompiler.Source := TAtlasProblem.cCompilerSource;
  Assert.IsTrue(TAtlasUnitSummaryPlan.TargetOf(TArray<TAtlasProblem>.Create(mCompiler,
    Finding(8, 0, TAtlasProblemSeverity.Hint)), TAtlasFindingKind.Info, mTarget));
  Assert.AreEqual(8, mTarget.StartLine, 'Compilermeldungen zählt die Leiste nicht');
end;

procedure TAtlasUnitSummaryTests.WithoutAFindingOfTheKindThereIsNoTarget;
var
  mTarget: TAtlasProblem;
begin
  Assert.IsFalse(TAtlasUnitSummaryPlan.TargetOf(nil, TAtlasFindingKind.Info, mTarget));
  Assert.IsFalse(TAtlasUnitSummaryPlan.TargetOf(TArray<TAtlasProblem>.Create(
    Finding(8, 0, TAtlasProblemSeverity.Hint)), TAtlasFindingKind.Error, mTarget));
end;

procedure TAtlasUnitSummaryTests.ViewsAreTheSameOnlyWithEqualNumbers;
var
  mA, mB: TAtlasUnitSummaryView;
begin
  mA := ViewOf(2, 7, 12);
  mB := ViewOf(2, 7, 12);
  Assert.IsTrue(mA.SameAs(mB));
  mB := ViewOf(2, 7, 13);
  Assert.IsFalse(mA.SameAs(mB), 'ein Hinweis mehr');
  mB := ViewOf(2, 7, 12);
  mB.Facts := TAtlasUnitFacts.Create(9, 30);
  Assert.IsFalse(mA.SameAs(mB), 'Baseline anders');
  mB := ViewOf(2, 7, 12);
  mB.Facts := Default(TAtlasUnitFacts);
  Assert.IsFalse(mA.SameAs(mB), 'Zahlen des Servers noch unbekannt');
  mB := ViewOf(2, 7, 12);
  mB.FixOffered := True;
  Assert.IsFalse(mA.SameAs(mB), 'Knopf kommt hinzu');
end;

procedure TAtlasUnitSummaryTests.DismissedIsPerUnitAndIgnoresCase;
begin
  Assert.IsFalse(FDismissed.Contains(cFile));
  FDismissed.Dismiss(cFile);
  Assert.IsTrue(FDismissed.Contains(cFile));
  Assert.IsTrue(FDismissed.Contains('c:\p\UNIT1.PAS'), 'ohne Groß-/Kleinschreibung');
  Assert.IsFalse(FDismissed.Contains('C:\P\Unit2.pas'), 'andere Unit bleibt');
end;

procedure TAtlasUnitSummaryTests.DismissedIsForgottenWithClear;
begin
  FDismissed.Dismiss(cFile);
  FDismissed.Clear;
  Assert.IsFalse(FDismissed.Contains(cFile));
end;

procedure TAtlasUnitSummaryTests.LedgerKeepsTheFactsOfAFile;
begin
  Assert.IsFalse(FLedger.Facts(cFile).Known, 'noch nichts');
  FLedger.Take(cFile, 'r1', True, False, TAtlasUnitFacts.Create(9, 31));
  Assert.IsTrue(FLedger.Facts(cFile).Known);
  Assert.AreEqual(9, FLedger.Facts('c:\p\unit1.pas').Fixable, 'ohne Groß-/Kleinschreibung');
  Assert.AreEqual(31, FLedger.Facts(cFile).Baselined);
  FLedger.Clear;
  Assert.IsFalse(FLedger.Facts(cFile).Known);
end;

procedure TAtlasUnitSummaryTests.LedgerAsksOncePerCompleteResult;
begin
  Assert.IsFalse(FLedger.Due(cFile, ''), 'ohne Prüfung nichts zu fragen');
  Assert.IsFalse(FLedger.Due(cFile, 'r1:partial'), 'Teilergebnis');
  Assert.IsTrue(FLedger.Due(cFile, 'r1'), 'vollständig, nie gefragt');
  // Der Server war noch nicht bereit: Dieselbe Prüfung wird nicht jeden Takt neu gefragt.
  FLedger.Take(cFile, 'r1', True, True, Default(TAtlasUnitFacts));
  Assert.IsFalse(FLedger.Due(cFile, 'r1'));
  Assert.IsTrue(FLedger.Due(cFile, 'r2'), 'eine neue Prüfung fragt wieder');
  FLedger.Take(cFile, 'r2', True, False, TAtlasUnitFacts.Create(1, 0));
  Assert.IsFalse(FLedger.Due(cFile, 'r2'), 'Zahlen sind da');
  Assert.IsFalse(FLedger.Due(cFile, 'r3'), 'Zahlen sind da, bis eine Antwort sie verwirft');
end;

procedure TAtlasUnitSummaryTests.LedgerDropsStaleFactsOfAChangedReport;
begin
  FLedger.Take(cFile, 'r1', True, False, TAtlasUnitFacts.Create(9, 31));
  FLedger.Take(cFile, 'r2', True, False, Default(TAtlasUnitFacts));
  Assert.IsFalse(FLedger.Facts(cFile).Known, 'der Text hat sich geändert: alte Zahlen wären falsch');
  Assert.IsFalse(FLedger.Due(cFile, 'r2'), 'gefragt, keine Antwort');
end;

procedure TAtlasUnitSummaryTests.LedgerKeepsFactsOfAnUnchangedReport;
begin
  FLedger.Take(cFile, 'r1', True, False, TAtlasUnitFacts.Create(9, 31));
  FLedger.Take(cFile, 'r1', True, True, Default(TAtlasUnitFacts));
  Assert.IsTrue(FLedger.Facts(cFile).Known, 'unverändert: die Zahlen gelten weiter');
  Assert.AreEqual(9, FLedger.Facts(cFile).Fixable);
end;

procedure TAtlasUnitSummaryTests.LedgerForgetsWhatIsNotWanted;
begin
  FLedger.Take(cFile, 'r1', True, False, TAtlasUnitFacts.Create(9, 31));
  FLedger.Take(cFile, 'r2', False, False, Default(TAtlasUnitFacts));
  Assert.IsFalse(FLedger.Facts(cFile).Known, 'Leiste aus: nach der Änderung wären die Zahlen veraltet');
  Assert.IsTrue(FLedger.Due(cFile, 'r2'), 'später wieder einschalten fragt erneut');
  FLedger.Take(cFile, 'r2', True, False, TAtlasUnitFacts.Create(1, 1));
  FLedger.Forget(cFile);
  Assert.IsFalse(FLedger.Facts(cFile).Known);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSummaryTests);

end.
