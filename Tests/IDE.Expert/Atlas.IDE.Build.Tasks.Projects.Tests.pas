unit Atlas.IDE.Build.Tasks.Projects.Tests;

// Tests für Projekte und Dateien der Projektaufgaben (#900) ohne IDE: Schlüssel, Suchpfad, Aufgaben aus der
// atlas.json neben der .dproj und die Namen je Projekt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskProjectsTests = class
  private
    FFolder: string;
    FProject: string;
    procedure WriteTasks(const AJson: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Projekt der Schlüssel für globale Läufe.</summary>
    [Test]
    procedure KeyOfNamesGlobalRuns;
    /// <summary>Suchpfad: Makros weg, relative Einträge neben dem Projekt, absolute bleiben.</summary>
    [Test]
    procedure SearchPathSkipsMacros;
    /// <summary>Aufgaben aus atlas.json neben der .dproj; verworfene Einträge als Text.</summary>
    [Test]
    procedure DefinitionsFromProjectFile;
    /// <summary>Stand und Namen ändern sich mit der Datei.</summary>
    [Test]
    procedure NamesFollowFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Projects;

/// <summary>Die globale Datei des Rechners kann eigene Aufgaben haben: nur nach dem Namen fragen.</summary>
function HasName(const ANames: TArray<string>; const AName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in ANames do
  begin
    if mName = AName then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasTaskProjectsTests }

procedure TAtlasTaskProjectsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasTaskProjects' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FProject := TPath.Combine(FFolder, 'App.dproj');
end;

procedure TAtlasTaskProjectsTests.TearDown;
begin
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FProject := '';
end;

procedure TAtlasTaskProjectsTests.WriteTasks(const AJson: string);
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), AJson, TEncoding.UTF8);
end;

procedure TAtlasTaskProjectsTests.KeyOfNamesGlobalRuns;
begin
  Assert.AreEqual(TAtlasTaskProjects.cNoProject, TAtlasTaskProjects.KeyOf(''));
  Assert.AreEqual(FProject, TAtlasTaskProjects.KeyOf(FProject));
end;

procedure TAtlasTaskProjectsTests.SearchPathSkipsMacros;
var
  mPath: TArray<string>;
begin
  mPath := TAtlasTaskProjects.SearchPathOf(TArray<string>.Create('', '$(BDS)' + PathDelim + 'lib', 'Src', FFolder),
    FFolder);
  Assert.AreEqual(2, Integer(Length(mPath)));
  Assert.AreEqual(TPath.Combine(FFolder, 'Src'), mPath[0]);
  Assert.AreEqual(FFolder, mPath[1]);
end;

procedure TAtlasTaskProjectsTests.DefinitionsFromProjectFile;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TArray<string>;
begin
  WriteTasks('{"tasks":[{"name":"Lint","command":"lint.exe","group":"check"},{"command":"ohne Namen"}]}');
  mTasks := TAtlasTaskProjects.DefinitionsOf(FProject, mIssues);
  Assert.IsTrue(Length(mTasks) >= 1);
  Assert.AreEqual('Lint', mTasks[0].Name);
  Assert.IsTrue(Length(mIssues) >= 1, 'Eintrag ohne Namen verworfen');
end;

procedure TAtlasTaskProjectsTests.NamesFollowFile;
var
  mNames: TAtlasTaskNames;
  mBefore: string;
begin
  mNames := TAtlasTaskNames.Create;
  try
    mBefore := TAtlasTaskProjects.SignatureOf(FProject);
    Assert.IsFalse(HasName(mNames.NamesOf(FProject), 'AtlasTestLint'), 'ohne atlas.json nicht da');
    WriteTasks('{"tasks":[{"name":"AtlasTestLint","command":"lint.exe"}]}');
    Assert.AreNotEqual(mBefore, TAtlasTaskProjects.SignatureOf(FProject), 'neue Datei ändert den Stand');
    Assert.IsTrue(HasName(mNames.NamesOf(FProject), 'AtlasTestLint'), 'nach Änderung neu gelesen');
  finally
    mNames.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskProjectsTests);

end.
