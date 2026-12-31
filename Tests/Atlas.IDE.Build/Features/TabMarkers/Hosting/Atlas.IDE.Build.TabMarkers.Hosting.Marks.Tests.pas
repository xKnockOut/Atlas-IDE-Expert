unit Atlas.IDE.Build.TabMarkers.Hosting.Marks.Tests;

// Marken an den Editor-Reitern (#563): Zählung der Fehler und Warnungen je Modus (all, compiler, off), die Marke zur
// Zählung und die Namen der Einstellung build.tabMarkers, gleich der Liste der Optionsseite.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Build.TabMarkers.Contract.Marks,
  Atlas.IDE.Build.TabMarkers.Hosting.Marks;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTabMarksTests = class
  private
    function Problem(const ASource: string; ASeverity: TAtlasProblemSeverity): TAtlasProblem;
    function Mixed: TArray<TAtlasProblem>;
  public
    [Test]
    procedure AllCountsCompilerAndAtlasErrorsAndWarnings;
    [Test]
    procedure CompilerModeCountsOnlyTheCompiler;
    [Test]
    procedure ConfirmedFindingStandsForTheCompilerMessage;
    [Test]
    procedure OffCountsNothing;
    [Test]
    procedure HintsAndInformationDoNotCount;
    [Test]
    procedure InactiveBranchesIdeErrorsAndTestsDoNotCount;
    [Test]
    procedure NoProblemsMeansNoMark;
    [Test]
    procedure ErrorBeatsWarning;
    [Test]
    procedure WarningsWithoutErrorsGiveYellow;
    [Test]
    procedure AddSumsTheCounts;
    [Test]
    procedure ModeOfKnowsTheNamesAndDefaultsToAll;
    [Test]
    procedure NamesAreTheListOfTheOptionsPage;
  end;

implementation

uses
  Atlas.Plugin.Settings.Exchange;

{ TAtlasTabMarksTests }

function TAtlasTabMarksTests.Problem(const ASource: string; ASeverity: TAtlasProblemSeverity): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Source := ASource;
  Result.Severity := ASeverity;
end;

function TAtlasTabMarksTests.Mixed: TArray<TAtlasProblem>;
begin
  Result := [Problem('dcc', TAtlasProblemSeverity.Error), Problem('dcc', TAtlasProblemSeverity.Warning),
    Problem('dcc', TAtlasProblemSeverity.Warning), Problem('Atlas', TAtlasProblemSeverity.Error),
    Problem('Atlas', TAtlasProblemSeverity.Warning)];
end;

procedure TAtlasTabMarksTests.AllCountsCompilerAndAtlasErrorsAndWarnings;
var
  mCounts: TAtlasTabCounts;
begin
  mCounts := TAtlasTabMarks.Count(Mixed, TAtlasTabMarkMode.All);
  Assert.AreEqual(2, mCounts.Errors);
  Assert.AreEqual(3, mCounts.Warnings);
end;

procedure TAtlasTabMarksTests.CompilerModeCountsOnlyTheCompiler;
var
  mCounts: TAtlasTabCounts;
begin
  mCounts := TAtlasTabMarks.Count(Mixed, TAtlasTabMarkMode.Compiler);
  Assert.AreEqual(1, mCounts.Errors);
  Assert.AreEqual(2, mCounts.Warnings);
end;

procedure TAtlasTabMarksTests.ConfirmedFindingStandsForTheCompilerMessage;
var
  mFinding: TAtlasProblem;
  mCounts: TAtlasTabCounts;
begin
  // Mit problems.compilerMerge entfällt die Compilermeldung, der bestätigte Atlas-Befund bleibt.
  mFinding := Problem('Atlas', TAtlasProblemSeverity.Error);
  mFinding.Confirmed := True;
  mCounts := TAtlasTabMarks.Count([mFinding], TAtlasTabMarkMode.Compiler);
  Assert.AreEqual(1, mCounts.Errors, 'der bestätigte Befund zählt als Meldung des Compilers');
end;

procedure TAtlasTabMarksTests.OffCountsNothing;
var
  mCounts: TAtlasTabCounts;
begin
  mCounts := TAtlasTabMarks.Count(Mixed, TAtlasTabMarkMode.Off);
  Assert.AreEqual(0, mCounts.Errors);
  Assert.AreEqual(0, mCounts.Warnings);
  Assert.AreEqual(Ord(TAtlasTabMark.None), Ord(TAtlasTabMarks.MarkOf(mCounts)));
end;

procedure TAtlasTabMarksTests.HintsAndInformationDoNotCount;
var
  mCounts: TAtlasTabCounts;
begin
  mCounts := TAtlasTabMarks.Count([Problem('dcc', TAtlasProblemSeverity.Hint),
    Problem('Atlas', TAtlasProblemSeverity.Information)], TAtlasTabMarkMode.All);
  Assert.AreEqual(0, mCounts.Errors);
  Assert.AreEqual(0, mCounts.Warnings);
end;

procedure TAtlasTabMarksTests.InactiveBranchesIdeErrorsAndTestsDoNotCount;
var
  mInactive: TAtlasProblem;
  mCounts: TAtlasTabCounts;
begin
  mInactive := Problem('Atlas', TAtlasProblemSeverity.Warning);
  mInactive.Unnecessary := True;
  mCounts := TAtlasTabMarks.Count([mInactive, Problem('IDE', TAtlasProblemSeverity.Error),
    Problem('DUnitX', TAtlasProblemSeverity.Error), Problem('build', TAtlasProblemSeverity.Error)],
    TAtlasTabMarkMode.All);
  Assert.AreEqual(0, mCounts.Errors, 'Error Insight, Tests und Aufgaben zählen nicht');
  Assert.AreEqual(0, mCounts.Warnings, 'inaktive Bereiche zählen nicht');
end;

procedure TAtlasTabMarksTests.NoProblemsMeansNoMark;
var
  mCounts: TAtlasTabCounts;
begin
  mCounts := TAtlasTabMarks.Count(nil, TAtlasTabMarkMode.All);
  Assert.AreEqual(Ord(TAtlasTabMark.None), Ord(TAtlasTabMarks.MarkOf(mCounts)));
end;

procedure TAtlasTabMarksTests.ErrorBeatsWarning;
var
  mCounts: TAtlasTabCounts;
begin
  mCounts := TAtlasTabMarks.Count(Mixed, TAtlasTabMarkMode.All);
  Assert.AreEqual(Ord(TAtlasTabMark.Error), Ord(TAtlasTabMarks.MarkOf(mCounts)));
end;

procedure TAtlasTabMarksTests.WarningsWithoutErrorsGiveYellow;
var
  mCounts: TAtlasTabCounts;
begin
  mCounts := TAtlasTabMarks.Count([Problem('dcc', TAtlasProblemSeverity.Warning)], TAtlasTabMarkMode.All);
  Assert.AreEqual(Ord(TAtlasTabMark.Warning), Ord(TAtlasTabMarks.MarkOf(mCounts)));
end;

procedure TAtlasTabMarksTests.AddSumsTheCounts;
var
  mLeft, mRight, mSum: TAtlasTabCounts;
begin
  mLeft := Default(TAtlasTabCounts);
  mLeft.Errors := 1;
  mLeft.Warnings := 2;
  mRight := Default(TAtlasTabCounts);
  mRight.Errors := 3;
  mRight.Warnings := 4;
  mSum := TAtlasTabMarks.Add(mLeft, mRight);
  Assert.AreEqual(4, mSum.Errors);
  Assert.AreEqual(6, mSum.Warnings);
end;

procedure TAtlasTabMarksTests.ModeOfKnowsTheNamesAndDefaultsToAll;
begin
  Assert.AreEqual(Ord(TAtlasTabMarkMode.All), Ord(TAtlasTabMarks.ModeOf('all')));
  Assert.AreEqual(Ord(TAtlasTabMarkMode.Compiler), Ord(TAtlasTabMarks.ModeOf(' Compiler ')));
  Assert.AreEqual(Ord(TAtlasTabMarkMode.Off), Ord(TAtlasTabMarks.ModeOf('OFF')));
  Assert.AreEqual(Ord(TAtlasTabMarkMode.All), Ord(TAtlasTabMarks.ModeOf('')));
  Assert.AreEqual(Ord(TAtlasTabMarkMode.All), Ord(TAtlasTabMarks.ModeOf('rot')), 'Unbekanntes = Vorgabe');
end;

procedure TAtlasTabMarksTests.NamesAreTheListOfTheOptionsPage;
var
  mMode: TAtlasTabMarkMode;
  mIndex: Integer;
begin
  // Die Optionsseite führt die Namen in cBuildTabMarkerNames (Base kennt das Modul nicht); beide Listen sind gleich.
  Assert.AreEqual(Integer(Length(cBuildTabMarkerNames)), Ord(High(TAtlasTabMarkMode)) + 1);
  for mMode := Low(TAtlasTabMarkMode) to High(TAtlasTabMarkMode) do
  begin
    mIndex := Ord(mMode);
    Assert.AreEqual(TAtlasTabMarks.cModeNames[mMode], cBuildTabMarkerNames[mIndex]);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTabMarksTests);

end.
