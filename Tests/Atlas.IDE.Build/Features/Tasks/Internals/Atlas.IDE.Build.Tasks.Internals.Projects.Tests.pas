unit Atlas.IDE.Build.Tasks.Internals.Projects.Tests;

// Tests für Projekte und Dateien der Projektaufgaben (#900) ohne IDE: Schlüssel, Suchpfad, Aufgaben aus der
// atlas.json neben der .dproj und neben der .groupproj der geöffneten Gruppe (#2297) und die Namen je Projekt.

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
    /// <summary>Ordner der Gruppe (FFolder) mit der .groupproj; das Projekt liegt in FFolder\App.</summary>
    FGroupFile: string;
    procedure WriteTasks(const AJson: string);
    /// <summary>Gruppe: FFolder\Gruppe.groupproj und Projekt FFolder\App\App.dproj einrichten.</summary>
    procedure SetUpGroup;
    procedure WriteGroupTasks(const AJson: string);
    procedure WriteProjectTasks(const AJson: string);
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
    /// <summary>atlas.json neben der .groupproj gilt für jedes Projekt der Gruppe (#2297).</summary>
    [Test]
    procedure GroupFileReachesEveryProjectOfTheGroup;
    /// <summary>Gleicher Name: Projekt vor Gruppe vor global; die Herkunft bleibt an der Aufgabe.</summary>
    [Test]
    procedure ProjectBeatsGroupByName;
    /// <summary>Liegt das Projekt im Ordner der Gruppe, ist es dieselbe Datei: nicht doppelt, Herkunft Projekt.
    /// </summary>
    [Test]
    procedure GroupFileBesideTheProjectIsTheProjectFile;
    /// <summary>Ohne geöffnete Gruppe (nur ein Projekt) ändert sich nichts.</summary>
    [Test]
    procedure WithoutGroupOnlyProjectAndGlobalCount;
    /// <summary>Verworfene Einträge der Gruppendatei nennen die Datei.</summary>
    [Test]
    procedure DiscardedGroupEntriesNameTheFile;
    /// <summary>Eine geänderte Gruppendatei ändert den Stand, die Namen werden neu gelesen.</summary>
    [Test]
    procedure SignatureAndNamesFollowTheGroupFile;
    [Test]
    procedure GroupTasksFileNamesTheFileBesideTheGroup;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Definitions,
  Atlas.IDE.Build.Tasks.Internals.Projects;

const
  cGroupTasks =
    '{"tasks":[{"name":"AtlasTestCheck","command":"check.exe","group":"check"},' +
    '{"name":"AtlasTestShared","command":"gruppe.exe"}]}';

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

/// <summary>Namen der Aufgaben ATasks.</summary>
function NamesOfTasks(const ATasks: TAtlasTaskDefinitions): TArray<string>;
var
  mTask: TAtlasTaskDefinition;
begin
  Result := nil;
  for mTask in ATasks do
  begin
    Result := Result + [mTask.Name];
  end;
end;

{ TAtlasTaskProjectsTests }

procedure TAtlasTaskProjectsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasTaskProjects' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FProject := TPath.Combine(FFolder, 'App.dproj');
  FGroupFile := '';
end;

procedure TAtlasTaskProjectsTests.TearDown;
begin
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FProject := '';
  FGroupFile := '';
end;

procedure TAtlasTaskProjectsTests.WriteTasks(const AJson: string);
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), AJson, TEncoding.UTF8);
end;

procedure TAtlasTaskProjectsTests.SetUpGroup;
begin
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'App'));
  FProject := TPath.Combine(TPath.Combine(FFolder, 'App'), 'App.dproj');
  FGroupFile := TPath.Combine(FFolder, 'Gruppe.groupproj');
  TFile.WriteAllText(FGroupFile, '<Project/>', TEncoding.UTF8);
end;

procedure TAtlasTaskProjectsTests.WriteGroupTasks(const AJson: string);
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), AJson, TEncoding.UTF8);
end;

procedure TAtlasTaskProjectsTests.WriteProjectTasks(const AJson: string);
begin
  TFile.WriteAllText(TPath.Combine(ExtractFileDir(FProject), 'atlas.json'), AJson, TEncoding.UTF8);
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
  mTasks := TAtlasTaskProjects.DefinitionsOf(FProject, '', mIssues);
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
    mBefore := TAtlasTaskProjects.SignatureOf(FProject, '');
    Assert.IsFalse(HasName(mNames.NamesOf(FProject, ''), 'AtlasTestLint'), 'ohne atlas.json nicht da');
    WriteTasks('{"tasks":[{"name":"AtlasTestLint","command":"lint.exe"}]}');
    Assert.AreNotEqual(mBefore, TAtlasTaskProjects.SignatureOf(FProject, ''), 'neue Datei ändert den Stand');
    Assert.IsTrue(HasName(mNames.NamesOf(FProject, ''), 'AtlasTestLint'), 'nach Änderung neu gelesen');
  finally
    mNames.Free;
  end;
end;

/// <summary>Herkunft der Aufgabe AName in ATasks; Vorgabe Global, wenn sie fehlt (der Aufrufer prüft vorher).
/// </summary>
function OriginOf(const ATasks: TAtlasTaskDefinitions; const AName: string): TAtlasTaskOrigin;
var
  mTask: TAtlasTaskDefinition;
begin
  Result := TAtlasTaskOrigin.Global;
  for mTask in ATasks do
  begin
    if mTask.Name = AName then
    begin
      Exit(mTask.Origin);
    end;
  end;
end;

procedure TAtlasTaskProjectsTests.GroupFileReachesEveryProjectOfTheGroup;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TArray<string>;
begin
  SetUpGroup;
  WriteGroupTasks(cGroupTasks);
  // Das Projekt hat keine eigene atlas.json: Die Aufgaben der Gruppe stehen trotzdem bereit.
  mTasks := TAtlasTaskProjects.DefinitionsOf(FProject, FGroupFile, mIssues);
  Assert.IsTrue(HasName(NamesOfTasks(mTasks), 'AtlasTestCheck'), 'Aufgabe der Gruppe da');
  Assert.IsTrue(HasName(NamesOfTasks(mTasks), 'AtlasTestShared'));
  Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Group, OriginOf(mTasks, 'AtlasTestCheck'));
  // Ein zweites Projekt der Gruppe sieht dieselben Aufgaben.
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Zwei'));
  mTasks := TAtlasTaskProjects.DefinitionsOf(TPath.Combine(TPath.Combine(FFolder, 'Zwei'), 'Zwei.dproj'),
    FGroupFile, mIssues);
  Assert.IsTrue(HasName(NamesOfTasks(mTasks), 'AtlasTestCheck'));
end;

procedure TAtlasTaskProjectsTests.ProjectBeatsGroupByName;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TArray<string>;
  mIndex: Integer;
begin
  SetUpGroup;
  WriteGroupTasks(cGroupTasks);
  WriteProjectTasks('{"tasks":[{"name":"atlastestshared","command":"projekt.exe"}]}');
  mTasks := TAtlasTaskProjects.DefinitionsOf(FProject, FGroupFile, mIssues);
  mIndex := TAtlasTasks.IndexOf(mTasks, 'AtlasTestShared');
  Assert.IsTrue(mIndex >= 0);
  Assert.AreEqual('projekt.exe', mTasks[mIndex].Command, 'die nähere Quelle gewinnt');
  Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Project, mTasks[mIndex].Origin);
  Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Group, OriginOf(mTasks, 'AtlasTestCheck'),
    'die übrigen Aufgaben der Gruppe bleiben');
end;

procedure TAtlasTaskProjectsTests.GroupFileBesideTheProjectIsTheProjectFile;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TArray<string>;
  mCount: Integer;
  mTask: TAtlasTaskDefinition;
begin
  // Gruppe und Projekt im selben Ordner: eine atlas.json, also Herkunft Projekt und keine Doppelten.
  FGroupFile := TPath.Combine(FFolder, 'Gruppe.groupproj');
  TFile.WriteAllText(FGroupFile, '<Project/>', TEncoding.UTF8);
  WriteTasks(cGroupTasks);
  mTasks := TAtlasTaskProjects.DefinitionsOf(FProject, FGroupFile, mIssues);
  mCount := 0;
  for mTask in mTasks do
  begin
    if mTask.Name = 'AtlasTestCheck' then
    begin
      Inc(mCount);
    end;
  end;
  Assert.AreEqual(1, mCount);
  Assert.AreEqual<TAtlasTaskOrigin>(TAtlasTaskOrigin.Project, OriginOf(mTasks, 'AtlasTestCheck'));
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;

procedure TAtlasTaskProjectsTests.WithoutGroupOnlyProjectAndGlobalCount;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TArray<string>;
begin
  SetUpGroup;
  WriteGroupTasks(cGroupTasks);
  mTasks := TAtlasTaskProjects.DefinitionsOf(FProject, '', mIssues);
  Assert.IsFalse(HasName(NamesOfTasks(mTasks), 'AtlasTestCheck'), 'ohne geöffnete Gruppe keine Gruppendatei');
end;

procedure TAtlasTaskProjectsTests.DiscardedGroupEntriesNameTheFile;
var
  mIssues: TArray<string>;
begin
  SetUpGroup;
  WriteGroupTasks('{"tasks":[{"name":"Kaputt"}]}');
  TAtlasTaskProjects.DefinitionsOf(FProject, FGroupFile, mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(Pos('Gruppe.groupproj', mIssues[0]) > 0, 'nennt die Gruppe: ' + mIssues[0]);
  Assert.IsTrue(Pos('Kaputt', mIssues[0]) > 0, 'nennt die Aufgabe: ' + mIssues[0]);
end;

procedure TAtlasTaskProjectsTests.SignatureAndNamesFollowTheGroupFile;
var
  mNames: TAtlasTaskNames;
  mBefore: string;
begin
  SetUpGroup;
  mNames := TAtlasTaskNames.Create;
  try
    mBefore := TAtlasTaskProjects.SignatureOf(FProject, FGroupFile);
    Assert.IsFalse(HasName(mNames.NamesOf(FProject, FGroupFile), 'AtlasTestCheck'), 'ohne Gruppendatei nicht da');
    WriteGroupTasks(cGroupTasks);
    Assert.AreNotEqual(mBefore, TAtlasTaskProjects.SignatureOf(FProject, FGroupFile),
      'die Gruppendatei gehört zum Stand');
    Assert.IsTrue(HasName(mNames.NamesOf(FProject, FGroupFile), 'AtlasTestCheck'), 'nach Änderung neu gelesen');
    Assert.AreNotEqual(TAtlasTaskProjects.SignatureOf(FProject, FGroupFile),
      TAtlasTaskProjects.SignatureOf(FProject, ''), 'mit und ohne Gruppe verschieden');
  finally
    mNames.Free;
  end;
end;

procedure TAtlasTaskProjectsTests.GroupTasksFileNamesTheFileBesideTheGroup;
begin
  SetUpGroup;
  Assert.AreEqual(TPath.Combine(FFolder, 'atlas.json'), TAtlasTaskProjects.GroupTasksFile(FGroupFile, FProject));
  Assert.AreEqual('', TAtlasTaskProjects.GroupTasksFile('', FProject), 'ohne Gruppe keine Datei');
  Assert.AreEqual('', TAtlasTaskProjects.GroupTasksFile(FGroupFile, TPath.Combine(FFolder, 'Eins.dproj')),
    'im Ordner der Gruppe ist es die Datei des Projekts');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskProjectsTests);

end.
