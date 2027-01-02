unit Core.FindingsCache.Libraries.Tests;

// Tests des Stands der Bibliotheken im Befund-Cache (#3957): welche Ordner als Bibliothek zählen und dass Lizenztexte,
// ausgecheckter Commit und Tags ihn ändern, der eigene Commit nicht. Die Arbeitskopien bestehen nur aus den Dateien
// unter .git, die gelesen werden.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreFindingsLibrariesTests = class
  private
    FFolder: string;
    function Path(const AName: string): string;
    procedure Put(const AName, AText: string);
    /// <summary>Stand für das Projekt im Ordner Eigen/App mit Units in AFolder.</summary>
    function LinesFor(const AFolder: string): string;
    /// <summary>Schreibt AText nach AName und prüft, ob sich der Stand mit Units in Lib/Source ändert.</summary>
    procedure CheckPut(const AName, AText: string; AChanges: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FollowsLicenseAndReadme;
    [Test]
    procedure FollowsCheckedOutCommit;
    /// <summary>Tags und Branches nach git gc stehen in packed-refs.</summary>
    [Test]
    procedure FollowsPackedRefs;
    /// <summary>Submodul: .git ist eine Datei, der Commit steht im Repository darüber.</summary>
    [Test]
    procedure FollowsSubmodule;
    /// <summary>Worktree: Branches und Tags liegen im gemeinsamen Ordner.</summary>
    [Test]
    procedure FollowsWorktree;
    /// <summary>Ein eigener Commit und die eigene README ändern nichts.</summary>
    [Test]
    procedure OwnRepositoryDoesNotCount;
    /// <summary>Im eigenen Projekt kennzeichnet eine README keine Bibliothek, eine Lizenzdatei schon.</summary>
    [Test]
    procedure BundledLibraryNeedsLicense;
    [Test]
    procedure WithoutProjectNothingCounts;
    [Test]
    procedure OrderOfFoldersDoesNotCount;
    /// <summary>Suchpfade und Units einer .dproj führen zu Bibliotheken, auch ohne Arbeitsbereich (#4338).</summary>
    [Test]
    procedure FollowsLibrariesOfProject;
    /// <summary>Die Map-Datei neben der exe zählt mit Inhalt und damit, welche Quelldateien jünger sind (#4338).
    /// </summary>
    [Test]
    procedure FollowsMapBesideProgram;
    /// <summary>Auch eine jüngere .dpr macht die Map-Datei ungültig, bei gleichem Inhalt.</summary>
    [Test]
    procedure NewerMainSourceOutdatesMap;
    /// <summary>Eine .dproj, die sich nicht auswerten lässt, stört den Stand der übrigen nicht.</summary>
    [Test]
    procedure BrokenProjectDoesNotCount;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Tests.TempFolder,
  Core.FindingsCache.Libraries,
  Core.FindingsCache.Stamps;

const
  cFirst = '1111111111111111111111111111111111111111';
  cSecond = '2222222222222222222222222222222222222222';
  cHead = 'ref: refs/heads/main';

/// <summary>Stand für das eigene Projekt AOwn mit Units in AFolders.</summary>
function LinesOf(const AOwn: string; const AFolders: TArray<string>): string;
var
  mStamps: ICoreContentStamps;
  mLibraries: TCoreFindingsLibraries;
  mFolder: string;
begin
  mStamps := TCoreContentStamps.Create('');
  mLibraries := TCoreFindingsLibraries.Create(mStamps);
  try
    mLibraries.AddOwnFolder(AOwn);
    for mFolder in AFolders do
    begin
      mLibraries.AddFolder(mFolder);
    end;
    Result := string.Join(sLineBreak, mLibraries.Lines);
  finally
    mLibraries.Free;
  end;
end;

function TCoreFindingsLibrariesTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName.Replace('/', PathDelim));
end;

procedure TCoreFindingsLibrariesTests.Put(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText);
end;

function TCoreFindingsLibrariesTests.LinesFor(const AFolder: string): string;
begin
  Result := LinesOf(Path('Eigen/App'), [Path(AFolder)]);
end;

procedure TCoreFindingsLibrariesTests.CheckPut(const AName, AText: string; AChanges: Boolean);
var
  mBefore: string;
begin
  mBefore := LinesFor('Lib/Source');
  Put(AName, AText);
  if AChanges then
  begin
    Assert.AreNotEqual(mBefore, LinesFor('Lib/Source'), AName);
  end
  else
  begin
    Assert.AreEqual(mBefore, LinesFor('Lib/Source'), AName);
  end;
end;

procedure TCoreFindingsLibrariesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Libraries-' + TGUID.NewGuid.ToString.Substring(1, 8));
  Put('Eigen/.git/HEAD', cHead);
  Put('Eigen/.git/refs/heads/main', cFirst);
  Put('Eigen/README.md', 'Eigenes');
  Put('Eigen/App/App.dproj', '');
  Put('Lib/Source/Foo.pas', '');
end;

procedure TCoreFindingsLibrariesTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TCoreFindingsLibrariesTests.FollowsLicenseAndReadme;
begin
  CheckPut('Lib/LICENSE.txt', 'Alt', True);
  CheckPut('Lib/LICENSE.txt', 'Neu', True);
  CheckPut('Lib/COPYING', 'GPL', True);
  CheckPut('Lib/README.md', 'MIT or GPL-2.0', True);
  CheckPut('Lib/Notizen.txt', 'egal', False);
  CheckPut('Lib/Source/Foo.pas', 'egal', False);
end;

procedure TCoreFindingsLibrariesTests.FollowsCheckedOutCommit;
begin
  CheckPut('Lib/.git/HEAD', cHead, True);
  CheckPut('Lib/.git/refs/heads/main', cFirst, True);
  CheckPut('Lib/.git/refs/heads/main', cSecond, True);
  CheckPut('Lib/.git/refs/heads/anderer', cFirst, False);
  CheckPut('Lib/.git/refs/tags/v1/rc1', cSecond, True);
  CheckPut('Lib/.git/index', 'egal', False);
  CheckPut('Lib/.git/HEAD', cSecond, False);
  CheckPut('Lib/.git/HEAD', cFirst, True);
end;

procedure TCoreFindingsLibrariesTests.FollowsPackedRefs;
begin
  Put('Lib/.git/HEAD', cHead);
  CheckPut('Lib/.git/packed-refs', cFirst + ' refs/heads/main', True);
  CheckPut('Lib/.git/packed-refs', cSecond + ' refs/heads/main', True);
  CheckPut('Lib/.git/HEAD', 'ref: refs/heads/anderer', True);
end;

procedure TCoreFindingsLibrariesTests.FollowsSubmodule;
begin
  Put('Super/.git/modules/Lib/HEAD', cFirst);
  Put('Lib/.git', 'gitdir: ../Super/.git/modules/Lib'#10);
  CheckPut('Super/.git/modules/Lib/HEAD', cSecond, True);
  CheckPut('Super/.git/modules/Lib/refs/tags/v2', cSecond, True);
  CheckPut('Super/.git/HEAD', cSecond, False);
end;

procedure TCoreFindingsLibrariesTests.FollowsWorktree;
begin
  Put('Haupt/.git/worktrees/Lib/HEAD', cHead);
  Put('Haupt/.git/worktrees/Lib/commondir', '../..'#10);
  Put('Haupt/.git/refs/heads/main', cFirst);
  Put('Lib/.git', 'gitdir: ' + Path('Haupt/.git/worktrees/Lib'));
  CheckPut('Haupt/.git/refs/heads/main', cSecond, True);
  CheckPut('Haupt/.git/refs/tags/v2', cSecond, True);
end;

procedure TCoreFindingsLibrariesTests.OwnRepositoryDoesNotCount;
begin
  Assert.AreEqual('', LinesFor('Eigen/App/Source'));
  Put('Eigen/.git/refs/heads/main', cSecond);
  Put('Eigen/LICENSE', 'Eigene');
  Assert.AreEqual('', LinesFor('Eigen/App/Source'));
end;

procedure TCoreFindingsLibrariesTests.BundledLibraryNeedsLicense;
begin
  Put('Eigen/Vendor/Bar/README.md', 'Bar');
  Assert.AreEqual('', LinesFor('Eigen/Vendor/Bar/Source'));
  Put('Eigen/Vendor/Bar/LICENSE', 'Alt');
  Assert.Contains(LinesFor('Eigen/Vendor/Bar/Source'), Path('Eigen/Vendor/Bar') + '|LICENSE|');
end;

procedure TCoreFindingsLibrariesTests.WithoutProjectNothingCounts;
begin
  Put('Lib/LICENSE', 'Alt');
  Assert.AreEqual('', LinesOf('', [Path('Lib/Source')]));
end;

procedure TCoreFindingsLibrariesTests.OrderOfFoldersDoesNotCount;
begin
  Put('Lib/LICENSE', 'Alt');
  Put('Zwei/LICENSE', 'Alt');
  Assert.AreEqual(LinesOf(Path('Eigen'), [Path('Lib'), Path('Zwei')]),
    LinesOf(Path('Eigen'), [Path('Zwei'), Path('Lib')]));
end;

/// <summary>Stand für das eigene Projekt AOwn mit der Projektdatei AProjectFile und der Quelldatei ASource.</summary>
function LinesOfProject(const AOwn, AProjectFile, ASource: string): string;
var
  mStamps: ICoreContentStamps;
  mLibraries: TCoreFindingsLibraries;
begin
  mStamps := TCoreContentStamps.Create('');
  mLibraries := TCoreFindingsLibraries.Create(mStamps);
  try
    mLibraries.AddOwnFolder(AOwn);
    mLibraries.AddProject(AProjectFile);
    mLibraries.AddVariables([TPair<string, string>.Create('AUSGABE', 'Aus')]);
    mLibraries.AddSource(ASource);
    Result := string.Join(sLineBreak, mLibraries.Lines);
  finally
    mLibraries.Free;
  end;
end;

/// <summary>.dproj mit den Eigenschaften ASettings und der Unit AUnit.</summary>
function ProjectText(const ASettings, AUnit: string): string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>App.dpr</MainSource>' + ASettings + '</PropertyGroup><ItemGroup><DCCReference Include="' + AUnit +
    '"/></ItemGroup></Project>';
end;

procedure TCoreFindingsLibrariesTests.FollowsLibrariesOfProject;
var
  mLines: string;
begin
  Put('Eigen/App/App.dproj', ProjectText('<DCC_UnitSearchPath>..\..\Lib\Source</DCC_UnitSearchPath>',
    '..\..\Zwei\Source\Bar.pas'));
  Put('Lib/LICENSE', 'Alt');
  Put('Zwei/LICENSE', 'Alt');
  mLines := LinesOfProject(Path('Eigen'), Path('Eigen/App/App.dproj'), '');
  Assert.Contains(mLines, Path('Lib') + '|LICENSE|');
  Assert.Contains(mLines, Path('Zwei') + '|LICENSE|');
end;

procedure TCoreFindingsLibrariesTests.FollowsMapBesideProgram;
var
  mBefore, mAfter: string;
begin
  Put('Eigen/App/App.dproj', ProjectText('<DCC_ExeOutput>..\$(AUSGABE)</DCC_ExeOutput>', 'U.pas'));
  Put('Eigen/App/U.pas', '');
  Assert.AreEqual('', LinesOfProject(Path('Eigen'), Path('Eigen/App/App.dproj'), Path('Eigen/App/U.pas')));
  Put('Eigen/Aus/App.map', 'Alt');
  mBefore := LinesOfProject(Path('Eigen'), Path('Eigen/App/App.dproj'), Path('Eigen/App/U.pas'));
  Assert.Contains(mBefore, Path('Eigen/Aus/App.map'));
  Put('Eigen/Aus/App.map', 'Neu');
  mAfter := LinesOfProject(Path('Eigen'), Path('Eigen/App/App.dproj'), Path('Eigen/App/U.pas'));
  Assert.AreNotEqual(mBefore, mAfter, 'Inhalt');
  TFile.SetLastWriteTime(Path('Eigen/Aus/App.map'), Now - 1);
  Assert.AreNotEqual(mAfter, LinesOfProject(Path('Eigen'), Path('Eigen/App/App.dproj'), Path('Eigen/App/U.pas')),
    'älter als eine Quelldatei');
end;

procedure TCoreFindingsLibrariesTests.NewerMainSourceOutdatesMap;
var
  mBefore: string;
begin
  Put('Eigen/App/App.dproj', ProjectText('<MainSource>App.dpr</MainSource>', 'U.pas'));
  Put('Eigen/App/App.dpr', 'program App;');
  Put('Eigen/App/App.map', 'Alt');
  TFile.SetLastWriteTime(Path('Eigen/App/App.dpr'), Now - 1);
  mBefore := LinesOfProject(Path('Eigen'), Path('Eigen/App/App.dproj'), '');
  Assert.Contains(mBefore, Path('Eigen/App/App.map'));
  TFile.SetLastWriteTime(Path('Eigen/App/App.dpr'), Now + 1);
  Assert.AreNotEqual(mBefore, LinesOfProject(Path('Eigen'), Path('Eigen/App/App.dproj'), ''));
end;

procedure TCoreFindingsLibrariesTests.BrokenProjectDoesNotCount;
begin
  Put('Eigen/App/App.dproj', '<Project>');
  Assert.AreEqual('', LinesOfProject(Path('Eigen'), Path('Eigen/App/App.dproj'), ''));
  Assert.AreEqual('', LinesOfProject(Path('Eigen'), Path('Eigen/App/Fehlt.dproj'), ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreFindingsLibrariesTests);

end.
