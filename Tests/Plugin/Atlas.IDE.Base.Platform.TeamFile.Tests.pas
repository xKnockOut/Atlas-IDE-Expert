unit Atlas.IDE.Base.Platform.TeamFile.Tests;

// Projektdatei .atlas im Plugin (Atlas.IDE.Base.Platform.TeamFile, #3536): Das Testprogramm läuft außerhalb der IDE
// (BorlandIDEServices = nil), also ohne aktives Projekt und ohne Projektgruppe. Geprüft werden, wann die Datei gilt
// (Hauptschalter und Einstellung TeamFile), Start und Stop mit der Versionszählung, das Finden und Lesen der Datei
// für ein beliebiges Projekt (ForProject, Read, LocateFor) und die Antworten ohne Projekt. Die Einstellungen kommen
// aus einer festen Quelle (TTestSettings.Fixed), die Dateien aus einem Ordner unter dem Temp-Pfad mit .git als
// Wurzel des Repositorys, damit die Suche nicht darüber hinaus läuft.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TIdeTeamFileTests = class
  private
    FFolder: string;
    FProject: string;
    FSource: TAtlasSettingsSource;
    procedure UseSettings(AEnabled, ATeamFile: Boolean);
    procedure PutTeamFile(const AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WantedNeedsTheSwitchAndTheTeamFileSetting;
    [Test]
    procedure WantedIsFalseWhenThePluginIsOff;
    [Test]
    procedure WantedIsFalseWhenTeamFileIsOff;
    [Test]
    procedure CurrentIsEmptyBeforeStart;
    [Test]
    procedure StartAndStopChangeStartedAndCountTheVersion;
    [Test]
    procedure StartTwiceKeepsTheInstance;
    [Test]
    procedure StopWithoutStartCountsTheVersionToo;
    [Test]
    procedure CurrentWithoutProjectIsEmpty;
    [Test]
    procedure NoActiveGroupWithoutIde;
    [Test]
    procedure LocateForWithoutProjectIsEmpty;
    [Test]
    procedure LocateForFindsTheFileNextToTheProject;
    [Test]
    procedure LocateForFindsTheFileInAFolderAbove;
    [Test]
    procedure LocateForWithoutFileIsEmpty;
    [Test]
    procedure ReadWithoutProjectIsEmpty;
    [Test]
    procedure ReadParsesTheFile;
    [Test]
    procedure ReadWorksWithTheSettingOff;
    [Test]
    procedure ReadOfABrokenFileIsInvalid;
    [Test]
    procedure ReadWithoutFileIsEmptyForTheProject;
    [Test]
    procedure ForProjectReadsOnlyWhenWanted;
    [Test]
    procedure ForProjectWithTheSettingOffKeepsTheProjectName;
    [Test]
    procedure ForProjectIgnoresTheSwitchOff;
    [Test]
    procedure TargetFileWithoutProjectIsEmpty;
    [Test]
    procedure RefreshWithoutStartIsHarmless;
    [Test]
    procedure RefreshAfterStartIsHarmless;
    [Test]
    procedure OpenInEditorWithoutProjectChangesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Base.Platform.TeamFile;

{ TIdeTeamFileTests }

procedure TIdeTeamFileTests.UseSettings(AEnabled, ATeamFile: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Enabled := AEnabled;
  mSettings.TeamFile := ATeamFile;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TIdeTeamFileTests.PutTeamFile(const AText: string);
begin
  TFile.WriteAllText(TPath.Combine(FFolder, TAtlasTeamFile.cFileName), AText, TEncoding.UTF8);
end;

procedure TIdeTeamFileTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasPluginTests_' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TPath.Combine(FFolder, '.git'));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'App'));
  FProject := TPath.Combine(TPath.Combine(FFolder, 'App'), 'App.dproj');
  UseSettings(True, True);
end;

procedure TIdeTeamFileTests.TearDown;
begin
  TAtlasIdeTeamFile.Stop;
  TAtlasSettings.Use(FSource);
  TTestTempFolder.Remove(FFolder);
  FProject := '';
end;

procedure TIdeTeamFileTests.WantedNeedsTheSwitchAndTheTeamFileSetting;
begin
  Assert.IsTrue(TAtlasIdeTeamFile.Wanted);
end;

procedure TIdeTeamFileTests.WantedIsFalseWhenThePluginIsOff;
begin
  UseSettings(False, True);
  Assert.IsFalse(TAtlasIdeTeamFile.Wanted);
end;

procedure TIdeTeamFileTests.WantedIsFalseWhenTeamFileIsOff;
begin
  UseSettings(True, False);
  Assert.IsFalse(TAtlasIdeTeamFile.Wanted);
end;

procedure TIdeTeamFileTests.CurrentIsEmptyBeforeStart;
begin
  Assert.IsFalse(TAtlasIdeTeamFile.Started);
  Assert.IsFalse(TAtlasIdeTeamFile.Current.Exists);
  Assert.AreEqual('', TAtlasIdeTeamFile.Current.FileName);
  Assert.AreEqual('', TAtlasIdeTeamFile.Current.Project);
end;

procedure TIdeTeamFileTests.StartAndStopChangeStartedAndCountTheVersion;
var
  mVersion: Integer;
begin
  mVersion := TAtlasIdeTeamFile.Version;
  TAtlasIdeTeamFile.Start;
  Assert.IsTrue(TAtlasIdeTeamFile.Started);
  Assert.IsTrue(TAtlasIdeTeamFile.Version > mVersion, 'Der erste Stand zählt');
  mVersion := TAtlasIdeTeamFile.Version;
  TAtlasIdeTeamFile.Stop;
  Assert.IsFalse(TAtlasIdeTeamFile.Started);
  Assert.IsTrue(TAtlasIdeTeamFile.Version > mVersion, 'Auch das Beenden zählt');
end;

procedure TIdeTeamFileTests.StartTwiceKeepsTheInstance;
var
  mVersion: Integer;
begin
  TAtlasIdeTeamFile.Start;
  mVersion := TAtlasIdeTeamFile.Version;
  TAtlasIdeTeamFile.Start;
  Assert.IsTrue(TAtlasIdeTeamFile.Started);
  Assert.AreEqual(mVersion, TAtlasIdeTeamFile.Version, 'Das zweite Starten liest nicht neu');
end;

procedure TIdeTeamFileTests.StopWithoutStartCountsTheVersionToo;
var
  mVersion: Integer;
begin
  mVersion := TAtlasIdeTeamFile.Version;
  TAtlasIdeTeamFile.Stop;
  Assert.IsFalse(TAtlasIdeTeamFile.Started);
  Assert.IsTrue(TAtlasIdeTeamFile.Version > mVersion);
end;

procedure TIdeTeamFileTests.CurrentWithoutProjectIsEmpty;
begin
  TAtlasIdeTeamFile.Start;
  Assert.IsFalse(TAtlasIdeTeamFile.Current.Exists);
  Assert.AreEqual('', TAtlasIdeTeamFile.Current.Project);
end;

procedure TIdeTeamFileTests.NoActiveGroupWithoutIde;
begin
  Assert.AreEqual('', TAtlasIdeTeamFile.ActiveGroupFolder);
end;

procedure TIdeTeamFileTests.LocateForWithoutProjectIsEmpty;
begin
  PutTeamFile('{"version": 1}');
  Assert.AreEqual('', TAtlasIdeTeamFile.LocateFor(''));
end;

procedure TIdeTeamFileTests.LocateForFindsTheFileNextToTheProject;
var
  mFile: string;
begin
  mFile := TPath.Combine(TPath.GetDirectoryName(FProject), TAtlasTeamFile.cFileName);
  TFile.WriteAllText(mFile, '{"version": 1}', TEncoding.UTF8);
  Assert.AreEqual(mFile, TAtlasIdeTeamFile.LocateFor(FProject));
end;

procedure TIdeTeamFileTests.LocateForFindsTheFileInAFolderAbove;
begin
  PutTeamFile('{"version": 1}');
  Assert.AreEqual(TPath.Combine(FFolder, TAtlasTeamFile.cFileName), TAtlasIdeTeamFile.LocateFor(FProject));
end;

procedure TIdeTeamFileTests.LocateForWithoutFileIsEmpty;
begin
  Assert.AreEqual('', TAtlasIdeTeamFile.LocateFor(FProject));
end;

procedure TIdeTeamFileTests.ReadWithoutProjectIsEmpty;
begin
  PutTeamFile('{"version": 1, "snippets": "Vorlagen"}');
  Assert.IsFalse(TAtlasIdeTeamFile.Read('').Exists);
  Assert.AreEqual('', TAtlasIdeTeamFile.Read('').Project);
end;

procedure TIdeTeamFileTests.ReadParsesTheFile;
var
  mTeam: TAtlasTeamSettings;
begin
  PutTeamFile('{"version": 1, "snippets": "Vorlagen"}');
  mTeam := TAtlasIdeTeamFile.Read(FProject);
  Assert.IsTrue(mTeam.Exists);
  Assert.IsTrue(mTeam.Valid);
  Assert.AreEqual(FProject, mTeam.Project);
  Assert.AreEqual(TPath.Combine(FFolder, TAtlasTeamFile.cFileName), mTeam.FileName);
  Assert.AreEqual('Vorlagen', mTeam.Snippets);
  Assert.AreEqual(0, Integer(Length(mTeam.Issues)));
end;

procedure TIdeTeamFileTests.ReadWorksWithTheSettingOff;
begin
  UseSettings(True, False);
  PutTeamFile('{"version": 1, "snippets": "Vorlagen"}');
  Assert.AreEqual('Vorlagen', TAtlasIdeTeamFile.Read(FProject).Snippets);
end;

procedure TIdeTeamFileTests.ReadOfABrokenFileIsInvalid;
var
  mTeam: TAtlasTeamSettings;
begin
  PutTeamFile('{ das ist kein JSON');
  mTeam := TAtlasIdeTeamFile.Read(FProject);
  Assert.IsTrue(mTeam.Exists, 'Die Datei gibt es');
  Assert.IsFalse(mTeam.Valid, 'Es gelten die persönlichen Einstellungen');
  Assert.IsTrue(Length(mTeam.Issues) > 0, 'Der Fehler wird gemeldet');
  Assert.AreEqual<TAtlasTeamIssueKind>(TAtlasTeamIssueKind.Syntax, mTeam.Issues[0].Kind);
end;

procedure TIdeTeamFileTests.ReadWithoutFileIsEmptyForTheProject;
var
  mTeam: TAtlasTeamSettings;
begin
  mTeam := TAtlasIdeTeamFile.Read(FProject);
  Assert.IsFalse(mTeam.Exists);
  Assert.AreEqual(FProject, mTeam.Project);
end;

procedure TIdeTeamFileTests.ForProjectReadsOnlyWhenWanted;
begin
  PutTeamFile('{"version": 1, "snippets": "Vorlagen"}');
  Assert.AreEqual('Vorlagen', TAtlasIdeTeamFile.ForProject(FProject).Snippets);
end;

procedure TIdeTeamFileTests.ForProjectWithTheSettingOffKeepsTheProjectName;
var
  mTeam: TAtlasTeamSettings;
begin
  UseSettings(True, False);
  PutTeamFile('{"version": 1, "snippets": "Vorlagen"}');
  mTeam := TAtlasIdeTeamFile.ForProject(FProject);
  Assert.IsFalse(mTeam.Exists);
  Assert.AreEqual('', mTeam.Snippets);
  Assert.AreEqual(FProject, mTeam.Project);
end;

procedure TIdeTeamFileTests.ForProjectIgnoresTheSwitchOff;
begin
  UseSettings(False, True);
  PutTeamFile('{"version": 1, "snippets": "Vorlagen"}');
  Assert.IsFalse(TAtlasIdeTeamFile.ForProject(FProject).Exists);
end;

procedure TIdeTeamFileTests.TargetFileWithoutProjectIsEmpty;
begin
  Assert.AreEqual('', TAtlasIdeTeamFile.TargetFile);
end;

procedure TIdeTeamFileTests.RefreshWithoutStartIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeTeamFile.Refresh;
    end);
  Assert.IsFalse(TAtlasIdeTeamFile.Started);
end;

procedure TIdeTeamFileTests.RefreshAfterStartIsHarmless;
begin
  TAtlasIdeTeamFile.Start;
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeTeamFile.Refresh;
    end);
  Assert.IsTrue(TAtlasIdeTeamFile.Started);
end;

procedure TIdeTeamFileTests.OpenInEditorWithoutProjectChangesNothing;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeTeamFile.OpenInEditor;
    end);
  Assert.IsFalse(TFile.Exists(TPath.Combine(FFolder, TAtlasTeamFile.cFileName)));
  Assert.IsFalse(TFile.Exists(TPath.Combine(TPath.GetDirectoryName(FProject), TAtlasTeamFile.cFileName)));
end;

end.
