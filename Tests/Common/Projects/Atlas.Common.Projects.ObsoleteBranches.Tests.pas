unit Atlas.Common.Projects.ObsoleteBranches.Tests;

// Sammler der veralteten Versionszweige eines Projekts (#574): Dateien der .dproj, äußere Zweige, die Einstellung
// versions.minimum und unlesbare Dateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TObsoleteBranchScanTests = class
  public
    [Test]
    procedure FindsOuterBranchesInEveryProjectFile;
    [Test]
    procedure NestedBranchesBelongToTheirOuterBranch;
    [Test]
    procedure NamesTheOldestSupportedVersion;
    [Test]
    procedure MinimumDecidesWhatIsObsolete;
    [Test]
    procedure FilesWithoutObsoleteBranchesAreSkipped;
    [Test]
    procedure UnreadableUnitIsSkipped;
    [Test]
    procedure UnreadableProjectRaises;
    [Test]
    procedure ReplacementsResolveTheBranches;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.VersionBranches,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.ObsoleteBranches,
  Atlas.Tests.ObsoleteProject;

function Collect(const AMinimum: string = ''; const AHidden: TArray<string> = nil): TObsoleteScan;
begin
  Result := TObsoleteBranchScan.Collect(cProjectFile, AMinimum, TObsoleteProject.Exists(AHidden),
    TObsoleteProject.Reader(AHidden));
end;

function BranchesOf(const AScan: TObsoleteScan; const AFileName: string): Integer;
var
  mFile: TObsoleteFile;
begin
  Result := 0;
  for mFile in AScan.Files do
  begin
    if SameText(ExtractFileName(StringReplace(mFile.FileName, '\', '/', [rfReplaceAll])),
      ExtractFileName(StringReplace(AFileName, '\', '/', [rfReplaceAll]))) then
    begin
      Result := Length(mFile.Branches);
    end;
  end;
end;

{ TObsoleteBranchScanTests }

procedure TObsoleteBranchScanTests.FindsOuterBranchesInEveryProjectFile;
var
  mScan: TObsoleteScan;
begin
  mScan := Collect;
  Assert.AreEqual(cProjectFile, mScan.Project);
  Assert.AreEqual(2, Integer(Length(mScan.Files)), 'Main.pas und Alt.pas');
  Assert.AreEqual(2, BranchesOf(mScan, cMainFile));
  Assert.AreEqual(1, BranchesOf(mScan, cAltFile));
  Assert.AreEqual(3, mScan.BranchCount);
end;

procedure TObsoleteBranchScanTests.NestedBranchesBelongToTheirOuterBranch;
var
  mScan: TObsoleteScan;
  mBranch: TObsoleteBranch;
begin
  mScan := Collect;
  for mBranch in mScan.Files[0].Branches do
  begin
    Assert.IsFalse(mBranch.Nested);
  end;
end;

procedure TObsoleteBranchScanTests.NamesTheOldestSupportedVersion;
begin
  Assert.AreEqual('Delphi 12', Collect.Minimum, 'ohne Einstellung');
  Assert.AreEqual('Delphi 11', Collect('11').Minimum);
  Assert.AreEqual('Delphi 12', Collect('23.0').Minimum, 'BDS-Version der Registry');
end;

procedure TObsoleteBranchScanTests.MinimumDecidesWhatIsObsolete;
var
  mScan: TObsoleteScan;
begin
  // Delphi 11 kennt Compilerversion 36 nicht: Der Zweig darin wird nicht aufgelöst, UNICODE schon.
  mScan := Collect('11');
  Assert.AreEqual(2, BranchesOf(mScan, cMainFile));
  Assert.IsTrue(Pos('CompilerVersion >= 36', mScan.Files[0].Branches[1].Replacement) > 0,
    'der Zweig bleibt im aufgelösten Text');
  Assert.IsTrue(Pos('CompilerVersion >= 36', Collect.Files[0].Branches[1].Replacement) = 0);
end;

procedure TObsoleteBranchScanTests.FilesWithoutObsoleteBranchesAreSkipped;
var
  mScan: TObsoleteScan;
begin
  mScan := Collect('', ['Alt.pas']);
  Assert.AreEqual(1, Integer(Length(mScan.Files)), 'Plain.pas und App.dpr haben keine');
  Assert.AreEqual(2, mScan.BranchCount);
end;

procedure TObsoleteBranchScanTests.UnreadableUnitIsSkipped;
begin
  Assert.AreEqual(1, Integer(Length(Collect('', ['Main.pas']).Files)));
end;

procedure TObsoleteBranchScanTests.UnreadableProjectRaises;
var
  mScan: TObsoleteScan;
begin
  Assert.WillRaise(
    procedure
    begin
      mScan := Collect('', ['App.dproj']);
    end, EProjectError);
  Assert.AreEqual(0, Integer(Length(mScan.Files)));
end;

procedure TObsoleteBranchScanTests.ReplacementsResolveTheBranches;
var
  mScan: TObsoleteScan;
begin
  mScan := Collect;
  Assert.AreEqual('', mScan.Files[0].Branches[0].Replacement, 'nie wahr, kein {$ELSE}');
  Assert.AreEqual('procedure Modern;'#13#10'begin'#13#10'end;'#13#10, mScan.Files[0].Branches[1].Replacement);
  Assert.AreEqual('string', mScan.Files[1].Branches[0].Replacement);
end;

end.
