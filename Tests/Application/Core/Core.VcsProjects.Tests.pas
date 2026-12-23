unit Core.VcsProjects.Tests;

// Tests des Hauptbranchs aus vcs.projects (#3637): längster passender Ordner, Zeilen einer .dproj unterhalb des
// Ordners nur bei einer einheitlichen Angabe, ohne Zeile, ohne Hauptbranch und bei ungültigem Text leer. Vor
// vcs.projects geht die Teamdatei .atlas im Ordner oder darüber bis zur Wurzel der Arbeitskopie.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreVcsProjectsTests = class
  private
    FFolder: string;
    /// <summary>Schreibt die Teamdatei mit dem Text AText in den Unterordner AFolder ('' = die Wurzel).</summary>
    procedure WriteTeam(const AFolder, AText: string);
    /// <summary>Hauptbranch von FFolder\Src\Kasse mit einer Zeile in vcs.projects, die main nennt.</summary>
    function BranchOfKasse: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die .atlas im Ordner geht vcs.projects vor, die nähere der ferneren.</summary>
    [Test]
    procedure TeamFileWins;
    /// <summary>Gesucht wird aufwärts bis zur Wurzel der Arbeitskopie und nicht darüber; Kommentare in der Datei stören
    /// nicht.</summary>
    [Test]
    procedure TeamFileAboveCountsUpToTheRoot;
    /// <summary>Ohne brauchbare Angabe in der .atlas (fehlt, Leerraum im Namen, kein JSON, ein Ordner dieses Namens)
    /// gilt vcs.projects.</summary>
    [Test]
    procedure TeamFileWithoutBranchFallsBack;
    /// <summary>Zeile für den Ordner, für einen Ordner darüber und für die .dproj im Ordner.</summary>
    [Test]
    procedure RowOfTheFolderCounts;
    /// <summary>Der längste passende Ordner gewinnt, auch wenn seine Zeile keinen Hauptbranch nennt.</summary>
    [Test]
    procedure LongestFolderWins;
    /// <summary>Gilt keine Zeile für den Ordner selbst, zählen die Projekte darunter, wenn sie sich einig sind.
    /// </summary>
    [Test]
    procedure ProjectsBelowCountWhenTheyAgree;
    /// <summary>Leere Liste, fremde Ordner und ungültiger Text: ''.</summary>
    [Test]
    procedure WithoutRowEmpty;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Core.VcsProjects;

const
  cKasse = '{"match": "C:\\Projekte\\Kasse\\Src\\Kasse.dproj", "provider": "git", "mainBranch": "develop"}';

procedure TCoreVcsProjectsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasVcsProjects-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(TPath.Combine(TPath.Combine(FFolder, 'Repo'), '.git'));
  TDirectory.CreateDirectory(TPath.Combine(TPath.Combine(FFolder, 'Repo'), 'Kasse'));
end;

procedure TCoreVcsProjectsTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TCoreVcsProjectsTests.WriteTeam(const AFolder, AText: string);
begin
  TFile.WriteAllText(TPath.Combine(TPath.Combine(FFolder, AFolder), '.atlas'), AText, TEncoding.UTF8);
end;

function TCoreVcsProjectsTests.BranchOfKasse: string;
var
  mFolder: string;
begin
  mFolder := TPath.Combine(TPath.Combine(FFolder, 'Repo'), 'Kasse');
  Result := TCoreVcsProjects.MainBranchFor('[{"match": "' + mFolder.Replace('\', '\\') +
    '", "mainBranch": "main"}]', mFolder);
end;

procedure TCoreVcsProjectsTests.TeamFileWins;
begin
  Assert.AreEqual('main', BranchOfKasse);
  WriteTeam(TPath.Combine('Repo', 'Kasse'), '{"version": 1, "vcs": {"mainBranch": " develop "}}');
  Assert.AreEqual('develop', BranchOfKasse);
  WriteTeam('Repo', '{"vcs": {"mainBranch": "trunk"}}');
  Assert.AreEqual('develop', BranchOfKasse);
end;

procedure TCoreVcsProjectsTests.TeamFileAboveCountsUpToTheRoot;
begin
  WriteTeam('', '{"vcs": {"mainBranch": "fremd"}}');
  Assert.AreEqual('main', BranchOfKasse, 'über der Wurzel');
  WriteTeam('Repo', '{'#10'  // für alle'#10'  "vcs": {"mainBranch": "develop"} /* Team */'#10'}');
  Assert.AreEqual('develop', BranchOfKasse);
end;

procedure TCoreVcsProjectsTests.TeamFileWithoutBranchFallsBack;
begin
  WriteTeam('Repo', '{"vcs": {"provider": "git"}}');
  Assert.AreEqual('main', BranchOfKasse);
  WriteTeam('Repo', '{"vcs": {"mainBranch": "zwei Wörter"}}');
  Assert.AreEqual('main', BranchOfKasse);
  WriteTeam('Repo', 'kein JSON');
  Assert.AreEqual('main', BranchOfKasse);
  TFile.Delete(TPath.Combine(TPath.Combine(FFolder, 'Repo'), '.atlas'));
  TDirectory.CreateDirectory(TPath.Combine(TPath.Combine(FFolder, 'Repo'), '.atlas'));
  Assert.AreEqual('main', BranchOfKasse);
end;

procedure TCoreVcsProjectsTests.RowOfTheFolderCounts;
begin
  Assert.AreEqual('develop', TCoreVcsProjects.MainBranchOf('[' + cKasse + ']', 'C:\Projekte\Kasse\Src'));
  Assert.AreEqual('develop', TCoreVcsProjects.MainBranchOf('[' + cKasse + ']', 'c:/projekte/kasse/src/Lager/'));
  Assert.AreEqual('trunk', TCoreVcsProjects.MainBranchOf('[{"match": "C:\\Projekte", "mainBranch": " trunk "}]',
    'C:\Projekte\Kasse'));
end;

procedure TCoreVcsProjectsTests.LongestFolderWins;
const
  cRows = '[{"match": "C:\\Projekte", "mainBranch": "main"}, {"match": "C:\\Projekte\\Kasse", "mainBranch": "%s"}]';
begin
  Assert.AreEqual('develop', TCoreVcsProjects.MainBranchOf(Format(cRows, ['develop']),
    'C:\Projekte\Kasse'));
  Assert.AreEqual('', TCoreVcsProjects.MainBranchOf(Format(cRows, ['']), 'C:\Projekte\Kasse'));
end;

procedure TCoreVcsProjectsTests.ProjectsBelowCountWhenTheyAgree;
const
  cLager = '{"match": "C:\\Projekte\\Kasse\\Lager\\Lager.groupproj", "mainBranch": "%s"}';
begin
  Assert.AreEqual('develop', TCoreVcsProjects.MainBranchOf('[' + cKasse + ']', 'C:\Projekte\Kasse'));
  Assert.AreEqual('develop', TCoreVcsProjects.MainBranchOf('[' + cKasse + ', ' + Format(cLager, ['Develop']) + ']',
    'C:\Projekte\Kasse'));
  Assert.AreEqual('develop', TCoreVcsProjects.MainBranchOf('[' + cKasse + ', ' + Format(cLager, ['']) +
    ']', 'C:\Projekte\Kasse'), 'Zeile ohne Hauptbranch zählt nicht');
  Assert.AreEqual('', TCoreVcsProjects.MainBranchOf('[' + cKasse + ', ' + Format(cLager, ['main']) + ']',
    'C:\Projekte\Kasse'), 'verschiedene Angaben');
end;

procedure TCoreVcsProjectsTests.WithoutRowEmpty;
begin
  Assert.AreEqual('', TCoreVcsProjects.MainBranchOf('', 'C:\Projekte\Kasse'));
  Assert.AreEqual('', TCoreVcsProjects.MainBranchOf('[]', 'C:\Projekte\Kasse'));
  Assert.AreEqual('', TCoreVcsProjects.MainBranchOf('kein JSON', 'C:\Projekte\Kasse'));
  Assert.AreEqual('', TCoreVcsProjects.MainBranchOf('[' + cKasse + ', 5]', 'C:\Projekte\Kassenbuch'));
  Assert.AreEqual('', TCoreVcsProjects.MainBranchOf('[' + cKasse + ']', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreVcsProjectsTests);

end.
