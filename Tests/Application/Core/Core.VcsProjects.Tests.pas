unit Core.VcsProjects.Tests;

// Tests des Hauptbranchs aus vcs.projects (#3637): längster passender Ordner, Zeilen einer .dproj unterhalb des
// Ordners nur bei einer einheitlichen Angabe, ohne Zeile, ohne Hauptbranch und bei ungültigem Text leer.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreVcsProjectsTests = class
  public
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
  Core.VcsProjects;

const
  cKasse = '{"match": "C:\\Projekte\\Kasse\\Src\\Kasse.dproj", "provider": "git", "mainBranch": "develop"}';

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
