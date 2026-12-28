unit Atlas.Plugin.StartProfiles.LogFiles.Tests;

// Logdateien je Startprofil (#4002): Liste und Text, welche Liste für den nächsten Start gilt (aktives Profil, .atlas
// oder ohne Profil), Speichern und volle Pfade mit Makros. Programme einer Debug-Sitzung mit und ohne Startverbund.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.Plugin.StartProfiles.LogFiles;

type
  [TestFixture]
  TAtlasStartLogFilesTests = class
  private
    const
      cProject = 'C:\Repo\App\App.dproj';
      cTeamFileName = 'C:\Repo\.atlas';
    /// <summary>Stand mit den persönlichen Profilen „Lokal“ (log\a.log) und „Demo“ (ohne Logdatei), AActive aktiv.
    /// </summary>
    function State(const AActive: string): TAtlasStartProfileState;
    /// <summary>Projektdatei mit dem Profil „Demo“, das log\team.log mitliest.</summary>
    function Team: TAtlasTeamSettings;
  public
    [Test]
    procedure ParseSplitsLinesAndSemicolonsWithoutDuplicates;
    [Test]
    procedure TextJoinsTheListAndParseReadsItBack;
    [Test]
    procedure PersonalProfileReadsFromTheProjectFolder;
    [Test]
    procedure EntryIsRelativeBelowTheBaseFolder;
    [Test]
    procedure TeamProfileHidesThePersonalOneAndIsReadOnly;
    [Test]
    procedure WithoutProfileTheProjectListCounts;
    /// <summary>Ein Startverbund startet mit dem Profil seines Eintrags, nicht mit dem aktiven.</summary>
    [Test]
    procedure NamedProfileGoesBeforeTheActiveOne;
    [Test]
    procedure PutChangesTheActivePersonalProfile;
    [Test]
    procedure PutWithoutProfileChangesTheProjectList;
    [Test]
    procedure ResolveExpandsMacrosAndRelativePaths;
    [Test]
    procedure ResolveNamesTheUnknownMacro;
    [Test]
    procedure ResolveListsAFileOnce;
  end;

  /// <summary>Programme einer Debug-Sitzung, deren Logdateien mitgelesen werden.</summary>
  [TestFixture]
  TAtlasStartLogProgramsTests = class
  private
    const
      cServer = 'C:\Repo\Server\Server.dproj';
      cClient = 'C:\Repo\Client\Client.dproj';
    /// <summary>Programme, die APrograms noch liefert, als „Name:Profil“, durch „|“ getrennt.</summary>
    function Rest(var APrograms: TAtlasStartLogPrograms): string;
  public
    [Test]
    procedure WithoutGroupTheProjectOfTheIdeCounts;
    [Test]
    procedure GroupReplacesTheProjectOfTheIde;
    [Test]
    procedure FurtherProgramJoinsTheSession;
    /// <summary>Endet das erste Programm, bevor das zweite da ist, beginnt eine neue Sitzung.</summary>
    [Test]
    procedure AnnouncedProgramSurvivesTheEndOfTheSession;
    [Test]
    procedure WithdrawnProgramsBelongOnlyToTheirSession;
    [Test]
    procedure RestartGivesAllProgramsAgain;
    [Test]
    procedure SharedFileIsReadOnce;
    [Test]
    procedure FirstIsTheProgramToEdit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.TeamFile.Reader;

{ TAtlasStartLogFilesTests }

function TAtlasStartLogFilesTests.State(const AActive: string): TAtlasStartProfileState;
begin
  Result := TAtlasStartProfiles.Empty(cProject);
  Result.Active := AActive;
  SetLength(Result.Profiles, 2);
  Result.Profiles[0].Name := 'Lokal';
  Result.Profiles[0].LogFiles := TArray<string>.Create('log\a.log');
  Result.Profiles[1].Name := 'Demo';
end;

function TAtlasStartLogFilesTests.Team: TAtlasTeamSettings;
begin
  Result := TAtlasTeamFileParser.Parse(
    '{"version": 1, "startProfiles": [{"name": "Demo", "logFiles": ["log/team.log"]}]}', cTeamFileName, 'C:\Repo');
end;

procedure TAtlasStartLogFilesTests.ParseSplitsLinesAndSemicolonsWithoutDuplicates;
var
  mFiles: TArray<string>;
begin
  mFiles := TAtlasStartLogFiles.Parse('  log\a.log '#13#10#13#10'C:\Log\b.log; ;LOG\A.log'#10'$(TEMP)\c.log');
  Assert.AreEqual('log\a.log|C:\Log\b.log|$(TEMP)\c.log', string.Join('|', mFiles));
  Assert.AreEqual(0, Integer(Length(TAtlasStartLogFiles.Parse('  ; '#13#10))));
end;

procedure TAtlasStartLogFilesTests.TextJoinsTheListAndParseReadsItBack;
var
  mText: string;
begin
  mText := TAtlasStartLogFiles.Text(TArray<string>.Create('log\a.log', 'C:\Log\b.log'));
  Assert.AreEqual('log\a.log; C:\Log\b.log', mText);
  Assert.AreEqual(2, Integer(Length(TAtlasStartLogFiles.Parse(mText))));
  Assert.AreEqual('', TAtlasStartLogFiles.Text(nil));
end;

procedure TAtlasStartLogFilesTests.PersonalProfileReadsFromTheProjectFolder;
var
  mList: TAtlasStartLogFileList;
begin
  mList := TAtlasStartLogFiles.Current(Default(TAtlasTeamSettings), State('lokal'));
  Assert.AreEqual('Lokal', mList.Profile);
  Assert.IsFalse(mList.Team);
  Assert.AreEqual('C:\Repo\App', mList.BaseFolder);
  Assert.AreEqual('log\a.log', string.Join('|', mList.Files));
end;

procedure TAtlasStartLogFilesTests.EntryIsRelativeBelowTheBaseFolder;
begin
  Assert.AreEqual('log\a.log', TAtlasStartLogFiles.EntryFor('C:\Repo\App', 'c:\repo\app\log\a.log'));
  Assert.AreEqual('C:\Repo\Apps\a.log', TAtlasStartLogFiles.EntryFor('C:\Repo\App', 'C:\Repo\Apps\a.log'));
  Assert.AreEqual('D:\a.log', TAtlasStartLogFiles.EntryFor('', 'D:\a.log'));
end;

procedure TAtlasStartLogFilesTests.TeamProfileHidesThePersonalOneAndIsReadOnly;
var
  mList: TAtlasStartLogFileList;
  mState: TAtlasStartProfileState;
begin
  mState := State('Demo');
  mList := TAtlasStartLogFiles.Current(Team, mState);
  Assert.AreEqual('Demo', mList.Profile);
  Assert.IsTrue(mList.Team);
  Assert.AreEqual('C:\Repo', mList.BaseFolder, 'ab dem Ordner der .atlas');
  Assert.AreEqual(1, Integer(Length(mList.Files)));
  Assert.IsFalse(TAtlasStartLogFiles.Put(mState, mList, TArray<string>.Create('x.log')), 'steht in der .atlas');
  Assert.AreEqual(0, Integer(Length(mState.Profiles[1].LogFiles)));
end;

procedure TAtlasStartLogFilesTests.WithoutProfileTheProjectListCounts;
var
  mState: TAtlasStartProfileState;
  mList: TAtlasStartLogFileList;
begin
  mState := State('');
  mState.LogFiles := TArray<string>.Create('ohne.log');
  mList := TAtlasStartLogFiles.Current(Team, mState);
  Assert.AreEqual('', mList.Profile);
  Assert.IsFalse(mList.Team);
  Assert.AreEqual('C:\Repo\App', mList.BaseFolder);
  Assert.AreEqual('ohne.log', string.Join('|', mList.Files));
  mState.Active := 'Gelöscht';
  Assert.AreEqual('ohne.log', string.Join('|', TAtlasStartLogFiles.Current(Team, mState).Files),
    'ein aktives Profil, das es nicht mehr gibt, zählt wie keins');
end;

procedure TAtlasStartLogFilesTests.NamedProfileGoesBeforeTheActiveOne;
var
  mList: TAtlasStartLogFileList;
begin
  mList := TAtlasStartLogFiles.ForProfile(Team, State('Lokal'), ' demo ');
  Assert.AreEqual('Demo', mList.Profile);
  Assert.AreEqual('C:\Repo', mList.BaseFolder);
  Assert.AreEqual('log\team.log', string.Join('|', mList.Files).Replace('/', '\'));
  mList := TAtlasStartLogFiles.ForProfile(Team, State(''), 'Lokal');
  Assert.AreEqual('log\a.log', string.Join('|', mList.Files), 'auch ohne aktives Profil');
  Assert.AreEqual('Lokal', TAtlasStartLogFiles.ForProfile(Team, State('Lokal'), '').Profile, 'ohne Angabe');
  Assert.AreEqual('Lokal', TAtlasStartLogFiles.ForProfile(Team, State('Lokal'), 'fehlt').Profile,
    'der Verbund startet dann mit den Startoptionen des Projekts');
end;

procedure TAtlasStartLogFilesTests.PutChangesTheActivePersonalProfile;
var
  mState: TAtlasStartProfileState;
  mList: TAtlasStartLogFileList;
begin
  mState := State('Lokal');
  mList := TAtlasStartLogFiles.Current(Default(TAtlasTeamSettings), mState);
  Assert.IsTrue(TAtlasStartLogFiles.Put(mState, mList, TArray<string>.Create('neu.log', 'zwei.log')));
  Assert.AreEqual('neu.log|zwei.log', string.Join('|', mState.Profiles[0].LogFiles));
  Assert.AreEqual(0, Integer(Length(mState.LogFiles)));
end;

procedure TAtlasStartLogFilesTests.PutWithoutProfileChangesTheProjectList;
var
  mState: TAtlasStartProfileState;
  mList: TAtlasStartLogFileList;
begin
  mState := State('');
  mList := TAtlasStartLogFiles.Current(Default(TAtlasTeamSettings), mState);
  Assert.IsTrue(TAtlasStartLogFiles.Put(mState, mList, TArray<string>.Create('neu.log')));
  Assert.AreEqual('neu.log', string.Join('|', mState.LogFiles));
  Assert.AreEqual('log\a.log', string.Join('|', mState.Profiles[0].LogFiles), 'Profile bleiben, wie sie sind');
end;

procedure TAtlasStartLogFilesTests.ResolveExpandsMacrosAndRelativePaths;
var
  mList: TAtlasStartLogFileList;
  mFiles: TArray<TAtlasStartLogFile>;
begin
  mList := Default(TAtlasStartLogFileList);
  mList.BaseFolder := 'C:\Repo\App';
  mList.Files := TArray<string>.Create('$(OUTPUTDIR)log\kasse.log', '..\Log\b.log', 'D:\c.log');
  mFiles := TAtlasStartLogFiles.Resolve(mList,
    function(const AName: string): string
    begin
      Result := '';
      if AName = 'OUTPUTDIR' then
      begin
        Result := 'C:\Out\';
      end;
    end);
  Assert.AreEqual(3, Integer(Length(mFiles)));
  Assert.AreEqual('$(OUTPUTDIR)log\kasse.log', mFiles[0].Entry);
  Assert.AreEqual('C:\Out\log\kasse.log', mFiles[0].FileName);
  Assert.AreEqual('C:\Repo\Log\b.log', mFiles[1].FileName);
  Assert.AreEqual('D:\c.log', mFiles[2].FileName);
  Assert.AreEqual('', mFiles[2].UnknownMacro);
end;

procedure TAtlasStartLogFilesTests.ResolveNamesTheUnknownMacro;
var
  mList: TAtlasStartLogFileList;
  mFiles: TArray<TAtlasStartLogFile>;
begin
  mList := Default(TAtlasStartLogFileList);
  mList.BaseFolder := 'C:\Repo';
  mList.Files := TArray<string>.Create('$(FEHLT)\a.log', 'b.log');
  mFiles := TAtlasStartLogFiles.Resolve(mList, nil);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('', mFiles[0].FileName);
  Assert.AreEqual('FEHLT', mFiles[0].UnknownMacro);
  Assert.AreEqual('C:\Repo\b.log', mFiles[1].FileName);
end;

procedure TAtlasStartLogFilesTests.ResolveListsAFileOnce;
var
  mList: TAtlasStartLogFileList;
begin
  mList := Default(TAtlasStartLogFileList);
  mList.BaseFolder := 'C:\Repo';
  mList.Files := TArray<string>.Create('log\a.log', 'C:\repo\LOG\a.log');
  Assert.AreEqual(1, Integer(Length(TAtlasStartLogFiles.Resolve(mList, nil))), 'zweimal dieselbe Datei');
end;

{ TAtlasStartLogProgramsTests }

function TAtlasStartLogProgramsTests.Rest(var APrograms: TAtlasStartLogPrograms): string;
var
  mProgram: TAtlasStartLogProgram;
  mNames: TArray<string>;
begin
  mNames := nil;
  while APrograms.Next(mProgram) do
  begin
    mNames := mNames + [mProgram.Project.Substring(mProgram.Project.LastIndexOf('\') + 1) + ':' + mProgram.Profile];
  end;
  Result := string.Join('|', mNames);
end;

procedure TAtlasStartLogProgramsTests.WithoutGroupTheProjectOfTheIdeCounts;
var
  mPrograms: TAtlasStartLogPrograms;
begin
  mPrograms := Default(TAtlasStartLogPrograms);
  mPrograms.StartSession(cServer);
  Assert.AreEqual('Server.dproj:', Rest(mPrograms));
  Assert.AreEqual('', Rest(mPrograms), 'jedes einmal');
  mPrograms.StartSession('');
  Assert.AreEqual('', Rest(mPrograms), 'angehängt: kein Projekt');
end;

procedure TAtlasStartLogProgramsTests.GroupReplacesTheProjectOfTheIde;
var
  mPrograms: TAtlasStartLogPrograms;
begin
  mPrograms := Default(TAtlasStartLogPrograms);
  mPrograms.Announce(TAtlasStartLogProgram.Create(cServer, 'Lokal'), False);
  Assert.AreEqual('', Rest(mPrograms), 'noch keine Sitzung');
  mPrograms.StartSession(cClient);
  Assert.AreEqual('Server.dproj:Lokal', Rest(mPrograms), 'das Projekt der IDE kann von früher sein');
end;

procedure TAtlasStartLogProgramsTests.FurtherProgramJoinsTheSession;
var
  mPrograms: TAtlasStartLogPrograms;
begin
  mPrograms := Default(TAtlasStartLogPrograms);
  mPrograms.Announce(TAtlasStartLogProgram.Create(cServer, 'Lokal'), False);
  mPrograms.StartSession('');
  Assert.AreEqual('Server.dproj:Lokal', Rest(mPrograms));
  mPrograms.Announce(TAtlasStartLogProgram.Create(cClient, ''), True);
  Assert.AreEqual('Client.dproj:', Rest(mPrograms), 'nur das neue');
end;

procedure TAtlasStartLogProgramsTests.AnnouncedProgramSurvivesTheEndOfTheSession;
var
  mPrograms: TAtlasStartLogPrograms;
begin
  mPrograms := Default(TAtlasStartLogPrograms);
  mPrograms.Announce(TAtlasStartLogProgram.Create(cServer, ''), False);
  mPrograms.StartSession('');
  mPrograms.Announce(TAtlasStartLogProgram.Create(cClient, 'Test'), True);
  Rest(mPrograms);
  mPrograms.StartSession(cServer);
  Assert.AreEqual('Server.dproj:|Client.dproj:Test', Rest(mPrograms));
end;

procedure TAtlasStartLogProgramsTests.WithdrawnProgramsBelongOnlyToTheirSession;
var
  mPrograms: TAtlasStartLogPrograms;
begin
  mPrograms := Default(TAtlasStartLogPrograms);
  mPrograms.Announce(TAtlasStartLogProgram.Create(cServer, 'Lokal'), False);
  mPrograms.StartSession('');
  mPrograms.Withdraw;
  Assert.AreEqual('Server.dproj:Lokal', Rest(mPrograms), 'die laufende Sitzung behält es');
  mPrograms.StartSession(cClient);
  Assert.AreEqual('Client.dproj:', Rest(mPrograms), 'danach startet wieder die IDE');
end;

procedure TAtlasStartLogProgramsTests.RestartGivesAllProgramsAgain;
var
  mPrograms: TAtlasStartLogPrograms;
begin
  mPrograms := Default(TAtlasStartLogPrograms);
  mPrograms.Announce(TAtlasStartLogProgram.Create(cServer, ''), False);
  mPrograms.StartSession('');
  mPrograms.Announce(TAtlasStartLogProgram.Create(cClient, ''), True);
  mPrograms.Withdraw;
  Rest(mPrograms);
  Assert.IsTrue(mPrograms.AddFile('C:\a.log'));
  mPrograms.Restart;
  Assert.AreEqual('Server.dproj:|Client.dproj:', Rest(mPrograms));
  Assert.IsTrue(mPrograms.AddFile('C:\a.log'), 'und seine Dateien');
end;

procedure TAtlasStartLogProgramsTests.SharedFileIsReadOnce;
var
  mPrograms: TAtlasStartLogPrograms;
begin
  mPrograms := Default(TAtlasStartLogPrograms);
  mPrograms.StartSession(cServer);
  Assert.IsTrue(mPrograms.AddFile('C:\Log\a.log'));
  Assert.IsFalse(mPrograms.AddFile('c:\log\A.log'), 'beide Programme nennen dieselbe Datei');
  Assert.IsTrue(mPrograms.AddFile('C:\Log\b.log'));
  mPrograms.StartSession(cServer);
  Assert.IsTrue(mPrograms.AddFile('C:\Log\a.log'), 'neue Sitzung');
end;

procedure TAtlasStartLogProgramsTests.FirstIsTheProgramToEdit;
var
  mPrograms: TAtlasStartLogPrograms;
  mProgram: TAtlasStartLogProgram;
begin
  mPrograms := Default(TAtlasStartLogPrograms);
  Assert.IsFalse(mPrograms.First(mProgram));
  mPrograms.Announce(TAtlasStartLogProgram.Create(cServer, 'Lokal'), False);
  Assert.IsFalse(mPrograms.First(mProgram), 'nur angekündigt');
  mPrograms.StartSession(cClient);
  Rest(mPrograms);
  Assert.IsTrue(mPrograms.First(mProgram));
  Assert.AreEqual(cServer, mProgram.Project);
  Assert.AreEqual('Lokal', mProgram.Profile);
end;

end.
