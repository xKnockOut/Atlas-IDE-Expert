/// <summary>Tests der Zahlen einer eigenen Kachel: Befunde je Projektordner, Tests und TODOs.</summary>
unit Atlas.IDE.Welcome.Page.OwnTileNumbers.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Store;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileNumbersTests = class
  private
    FStore: TAtlasProblemStore;
    FLine: Integer;
    /// <summary>Befund der Quelle ASource mit der Schwere ASeverity, jeder in einer eigenen Zeile: Gleiche an einer
    /// Stelle führt der Speicher zusammen.</summary>
    function Problem(const ASource: string; ASeverity: TAtlasProblemSeverity): TAtlasProblem;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CountsWhatTheProblemsWindowCounts;
    [Test]
    procedure OnlyFilesBelowTheProjectFolderCount;
    [Test]
    procedure UncheckedProjectHasNoNumbers;
    [Test]
    procedure TestsComeFromTheFirstKnownRun;
    [Test]
    procedure TodosNeverComeFromTheTestProject;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.OwnTileNumbers;

const
  cFolder = 'C:\Repo\App';

{ TAtlasOwnTileNumbersTests }

procedure TAtlasOwnTileNumbersTests.Setup;
begin
  FStore := TAtlasProblemStore.Create;
end;

procedure TAtlasOwnTileNumbersTests.TearDown;
begin
  FreeAndNil(FStore);
end;

function TAtlasOwnTileNumbersTests.Problem(const ASource: string; ASeverity: TAtlasProblemSeverity): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Source := ASource;
  Result.Code := 'x';
  Result.Severity := ASeverity;
  Inc(FLine);
  Result.StartLine := FLine;
  Result.EndLine := FLine;
end;

procedure TAtlasOwnTileNumbersTests.CountsWhatTheProblemsWindowCounts;
var
  mNumbers: TAtlasOwnTileNumbers;
  mUses, mInactive: TAtlasProblem;
  mFinding: TAtlasFinding;
  mErrors, mWarnings: Integer;
begin
  mUses := Problem('Atlas', TAtlasProblemSeverity.Warning);
  mUses.UsesUnit := 'System.Types';
  mUses.UsesState := TAtlasProblem.cUsesUnused;
  mInactive := Problem('Atlas', TAtlasProblemSeverity.Warning);
  mInactive.Unnecessary := True;
  FStore.Update(cFolder + '\Main.pas', '', False, [Problem('Atlas', TAtlasProblemSeverity.Error),
    Problem(TAtlasProblem.cCompilerSource, TAtlasProblemSeverity.Error),
    Problem('Atlas', TAtlasProblemSeverity.Warning), Problem('Atlas', TAtlasProblemSeverity.Hint), mUses, mInactive,
    Problem(TAtlasProblemStore.cTestSource, TAtlasProblemSeverity.Error)], '', True);
  mNumbers := Default(TAtlasOwnTileNumbers);
  TAtlasOwnTileCounts.CountFindings(FStore, cFolder, mNumbers);
  Assert.IsTrue(mNumbers.FindingsKnown);
  Assert.AreEqual(2, mNumbers.Errors);
  Assert.AreEqual(1, mNumbers.Warnings);
  // Dieselben Zahlen wie im Fenster „Atlas-Prüfung“.
  mErrors := 0;
  mWarnings := 0;
  for mFinding in TAtlasFindings.FromStore(FStore, nil, nil) do
  begin
    Inc(mErrors, Ord(mFinding.Kind = TAtlasFindingKind.Error));
    Inc(mWarnings, Ord(mFinding.Kind = TAtlasFindingKind.Warning));
  end;
  Assert.AreEqual(mErrors, mNumbers.Errors);
  Assert.AreEqual(mWarnings, mNumbers.Warnings);
end;

procedure TAtlasOwnTileNumbersTests.OnlyFilesBelowTheProjectFolderCount;
var
  mNumbers: TAtlasOwnTileNumbers;
begin
  FStore.Update(cFolder + '\Sub\Daten.pas', '', False, [Problem('Atlas', TAtlasProblemSeverity.Error)], '', True);
  FStore.Update('C:\Repo\Lib\Util.pas', '', False, [Problem('Atlas', TAtlasProblemSeverity.Error)], '', True);
  mNumbers := Default(TAtlasOwnTileNumbers);
  TAtlasOwnTileCounts.CountFindings(FStore, cFolder, mNumbers);
  Assert.AreEqual(1, mNumbers.Errors);
end;

procedure TAtlasOwnTileNumbersTests.UncheckedProjectHasNoNumbers;
var
  mNumbers: TAtlasOwnTileNumbers;
begin
  mNumbers := Default(TAtlasOwnTileNumbers);
  TAtlasOwnTileCounts.CountFindings(nil, cFolder, mNumbers);
  Assert.IsFalse(mNumbers.FindingsKnown, 'keine Prüfung');
  FStore.Update('C:\Repo\Lib\Util.pas', '', False, [Problem('Atlas', TAtlasProblemSeverity.Error)], '', True);
  TAtlasOwnTileCounts.CountFindings(FStore, cFolder, mNumbers);
  Assert.IsFalse(mNumbers.FindingsKnown, 'nur fremde Dateien');
  FStore.Update(cFolder + '\Sauber.pas', '', False, [], '', True);
  TAtlasOwnTileCounts.CountFindings(FStore, cFolder, mNumbers);
  Assert.IsTrue(mNumbers.FindingsKnown, 'geprüft, ohne Befund');
  Assert.AreEqual(0, mNumbers.Errors);
end;

procedure TAtlasOwnTileNumbersTests.TestsComeFromTheFirstKnownRun;
var
  mNumbers: TAtlasOwnTileNumbers;
  mActive, mTests, mGroup: TAtlasProjectSummary;
begin
  mActive := TAtlasProjectSummary.Create('C:\Repo\App\App.dproj');
  mTests := TAtlasProjectSummary.Create('C:\Repo\App\App.Tests.dproj');
  mGroup := TAtlasProjectSummary.Create('C:\Repo\App.groupproj');
  mNumbers := Default(TAtlasOwnTileNumbers);
  TAtlasOwnTileCounts.TakeSummaries(mActive, mTests, mGroup, mNumbers);
  Assert.IsFalse(mNumbers.TestsKnown);
  mGroup.Tests.Known := True;
  mGroup.Tests.Passed := 1;
  TAtlasOwnTileCounts.TakeSummaries(mActive, mTests, mGroup, mNumbers);
  Assert.IsTrue(mNumbers.TestsKnown);
  Assert.AreEqual(1, mNumbers.TestsPassed);
  mTests.Tests.Known := True;
  mTests.Tests.Passed := 212;
  mTests.Tests.Failed := 1;
  mTests.Tests.Errors := 1;
  TAtlasOwnTileCounts.TakeSummaries(mActive, mTests, mGroup, mNumbers);
  Assert.AreEqual(212, mNumbers.TestsPassed);
  Assert.AreEqual(214, mNumbers.TestsTotal);
end;

procedure TAtlasOwnTileNumbersTests.TodosNeverComeFromTheTestProject;
var
  mNumbers: TAtlasOwnTileNumbers;
  mActive, mTests, mGroup: TAtlasProjectSummary;
begin
  mActive := TAtlasProjectSummary.Create('C:\Repo\App\App.dproj');
  mTests := TAtlasProjectSummary.Create('C:\Repo\App\App.Tests.dproj');
  mGroup := TAtlasProjectSummary.Create('C:\Repo\App.groupproj');
  mTests.Todos.Known := True;
  mTests.Todos.Open := 5;
  mNumbers := Default(TAtlasOwnTileNumbers);
  TAtlasOwnTileCounts.TakeSummaries(mActive, mTests, mGroup, mNumbers);
  Assert.IsFalse(mNumbers.TodosKnown);
  mActive.Todos.Known := True;
  mActive.Todos.Open := 17;
  TAtlasOwnTileCounts.TakeSummaries(mActive, mTests, mGroup, mNumbers);
  Assert.AreEqual(17, mNumbers.Todos);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileNumbersTests);

end.
