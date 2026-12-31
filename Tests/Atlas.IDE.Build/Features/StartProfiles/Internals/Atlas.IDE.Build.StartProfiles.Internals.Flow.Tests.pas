unit Atlas.IDE.Build.StartProfiles.Internals.Flow.Tests;

// Tests für den Ablauf der Startprofile (#575) ohne IDE: Profil setzen und
// merken, zurücksetzen auf die Startoptionen von vorher, gemerktes Profil
// erneut setzen, Fehler beim Schreiben und beim Speichern, aktuelle
// Startoptionen als persönliches Profil speichern, Statusfeld.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Build.StartProfiles.Internals.Flow;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartProfileFlowTests = class
  private
    FFolder: string;
    FTeamText: string;
    FOpen: Boolean;
    FFailWrite: Boolean;
    FOptions: TAtlasStartOptions;
    FWrites: Integer;
    function NewFlow: TAtlasStartProfileFlow;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ActivateWritesOptionsAndRemembersBefore;
    [Test]
    procedure NoProfileRestoresOptionsFromBefore;
    [Test]
    procedure UnknownProfileWritesNothing;
    [Test]
    procedure ClosedProjectIsReported;
    [Test]
    procedure FailedWriteKeepsLocalFile;
    [Test]
    procedure ReapplyWritesRememberedProfile;
    [Test]
    procedure SaveCurrentAddsPersonalProfile;
    [Test]
    procedure SaveCurrentKeepsWhatTheIdeDoesNotKnow;
    [Test]
    procedure ReplacePersonalKeepsProfilesHiddenByTeamAndFollowsActive;
    [Test]
    procedure StatusNamesActiveAndMissingProfile;
    [Test]
    procedure PersonalFileIsCreated;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.Settings.TeamFile.Reader,
  Atlas.IDE.Build.StartProfiles.Internals.Picker,
  Atlas.Tests.TempFolder;

const
  cProject = 'C:\Repo\App\App.dproj';
  cTeam = '{"version": 1, "startProfiles": [{"name": "Demo", "parameters": "-demo"}]}';

{ TAtlasStartProfileFlowTests }

procedure TAtlasStartProfileFlowTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasStartProfileFlow' + IntToStr(Random(1000000)));
  FTeamText := cTeam;
  FOpen := True;
  FFailWrite := False;
  FOptions := Default(TAtlasStartOptions);
  FOptions.Parameters := '-vorher';
  FWrites := 0;
end;

procedure TAtlasStartProfileFlowTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FTeamText := '';
  FOptions := Default(TAtlasStartOptions);
end;

function TAtlasStartProfileFlowTests.NewFlow: TAtlasStartProfileFlow;
var
  mAccess: TAtlasStartProfileAccess;
begin
  mAccess := Default(TAtlasStartProfileAccess);
  mAccess.Folder := FFolder;
  mAccess.TeamOf :=
    function(const AProject: string): TAtlasTeamSettings
    begin
      Result := TAtlasTeamFileParser.Parse(FTeamText, 'C:\Repo\App\.atlas', 'C:\Repo');
    end;
  mAccess.ReadOptions :=
    function(const AProject: string; out AOptions: TAtlasStartOptions): Boolean
    begin
      AOptions := FOptions;
      Result := FOpen;
    end;
  mAccess.WriteOptions :=
    function(const AProject: string; const AOptions: TAtlasStartOptions; out AReason: string): Boolean
    begin
      AReason := '';
      Result := not FFailWrite;
      if Result then
      begin
        FOptions := AOptions;
        Inc(FWrites);
      end
      else
      begin
        AReason := 'gesperrt';
      end;
    end;
  Result := TAtlasStartProfileFlow.Create(mAccess);
end;

procedure TAtlasStartProfileFlowTests.ActivateWritesOptionsAndRemembersBefore;
var
  mFlow: TAtlasStartProfileFlow;
  mResult: TAtlasStartProfileResult;
  mState: TAtlasStartProfileState;
begin
  mFlow := NewFlow;
  try
    mResult := mFlow.Activate(cProject, 'demo');
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Applied, mResult.Outcome);
    Assert.IsTrue(mResult.Succeeded);
    Assert.AreEqual('Demo', mResult.Name, 'Name wie im Profil');
    Assert.AreEqual('-demo', mResult.Options.Parameters);
    Assert.AreEqual('-demo', FOptions.Parameters, 'geschrieben');
    Assert.AreEqual('Demo', mFlow.ActiveName(cProject), 'gemerkt');
    mState := TAtlasStartProfiles.Load(FFolder, cProject);
    Assert.IsTrue(mState.HasOriginal);
    Assert.AreEqual('-vorher', mState.Original.Parameters, 'Startoptionen von vorher gemerkt');
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.NoProfileRestoresOptionsFromBefore;
var
  mFlow: TAtlasStartProfileFlow;
  mResult: TAtlasStartProfileResult;
begin
  mFlow := NewFlow;
  try
    mFlow.Activate(cProject, 'Demo');
    mResult := mFlow.Activate(cProject, '  ');
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Restored, mResult.Outcome);
    Assert.AreEqual('-vorher', FOptions.Parameters, 'zurückgesetzt');
    Assert.AreEqual('', mFlow.ActiveName(cProject));
    FWrites := 0;
    mResult := mFlow.Activate(cProject, '');
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Restored,
      mResult.Outcome, 'ohne gemerkte bleiben die jetzigen');
    Assert.AreEqual(0, FWrites, 'nichts geschrieben');
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.UnknownProfileWritesNothing;
var
  mFlow: TAtlasStartProfileFlow;
  mResult: TAtlasStartProfileResult;
begin
  mFlow := NewFlow;
  try
    mResult := mFlow.Activate(cProject, 'Fehlt');
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Unknown, mResult.Outcome);
    Assert.IsFalse(mResult.Succeeded);
    Assert.AreEqual('Fehlt', mResult.Name);
    Assert.AreEqual(0, FWrites);
    Assert.AreEqual('', mFlow.ActiveName(cProject));
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.ClosedProjectIsReported;
var
  mFlow: TAtlasStartProfileFlow;
begin
  FOpen := False;
  mFlow := NewFlow;
  try
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.NotOpen,
      mFlow.Activate(cProject, 'Demo').Outcome);
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.NotOpen,
      mFlow.SaveCurrent(cProject, 'Neu').Outcome);
    Assert.AreEqual(0, FWrites);
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.FailedWriteKeepsLocalFile;
var
  mFlow: TAtlasStartProfileFlow;
  mResult: TAtlasStartProfileResult;
begin
  FFailWrite := True;
  mFlow := NewFlow;
  try
    mResult := mFlow.Activate(cProject, 'Demo');
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.WriteFailed, mResult.Outcome);
    Assert.AreEqual('gesperrt', mResult.Reason);
    Assert.AreEqual('', mFlow.ActiveName(cProject), 'nichts gemerkt');
    Assert.IsFalse(FileExists(TAtlasStartProfiles.FileFor(FFolder, cProject)));
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.ReapplyWritesRememberedProfile;
var
  mFlow: TAtlasStartProfileFlow;
  mResult: TAtlasStartProfileResult;
begin
  mFlow := NewFlow;
  try
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Done,
      mFlow.Reapply(cProject).Outcome, 'ohne aktives nichts');
    Assert.AreEqual(0, FWrites);
    mFlow.Activate(cProject, 'Demo');
    FOptions := Default(TAtlasStartOptions);
    mResult := mFlow.Reapply(cProject);
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Done, mResult.Outcome);
    Assert.AreEqual('-demo', FOptions.Parameters, 'erneut gesetzt');
    FFailWrite := True;
    mResult := mFlow.Reapply(cProject);
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.WriteFailed, mResult.Outcome);
    Assert.AreEqual('gesperrt', mResult.Reason);
    FTeamText := '{"version": 1}';
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Done,
      mFlow.Reapply(cProject).Outcome, 'Profil fehlt: nichts');
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.SaveCurrentAddsPersonalProfile;
var
  mFlow: TAtlasStartProfileFlow;
  mResult: TAtlasStartProfileResult;
  mEntries: TArray<TAtlasStartProfileEntry>;
begin
  mFlow := NewFlow;
  try
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.InvalidName,
      mFlow.SaveCurrent(cProject, '   ').Outcome);
    mResult := mFlow.SaveCurrent(cProject, ' Lokal ');
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Saved, mResult.Outcome);
    Assert.AreEqual('Lokal', mResult.Name);
    mEntries := mFlow.Profiles(cProject);
    Assert.AreEqual(2, Integer(Length(mEntries)), 'gemeinsam und persönlich');
    Assert.AreEqual('Lokal', mEntries[1].Profile.Name);
    Assert.AreEqual('-vorher', mEntries[1].Profile.Parameters);
    Assert.AreEqual('', mFlow.ActiveName(cProject), 'erst Activate macht es aktiv');
    Assert.AreEqual(0, Integer(Length(mFlow.Profiles(''))), 'ohne Projekt');
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.SaveCurrentKeepsWhatTheIdeDoesNotKnow;
var
  mFlow: TAtlasStartProfileFlow;
  mState: TAtlasStartProfileState;
  mProfile: TAtlasStartProfile;
begin
  mFlow := NewFlow;
  try
    mState := TAtlasStartProfiles.Load(FFolder, cProject);
    mProfile := Default(TAtlasStartProfile);
    mProfile.Name := 'Lokal';
    mProfile.Parameters := '-alt';
    mProfile.Before := 'prüfen.cmd';
    mProfile.After := 'aufräumen.cmd';
    mProfile.LogFiles := TArray<string>.Create('Logs\app.log');
    TAtlasStartProfiles.PutPersonal(mState, mProfile);
    TAtlasStartProfiles.Save(FFolder, mState);
    mFlow.SaveCurrent(cProject, 'lokal');
    mState := TAtlasStartProfiles.Load(FFolder, cProject);
    Assert.AreEqual(1, Integer(Length(mState.Profiles)), 'gleichnamig: ersetzt');
    Assert.AreEqual('-vorher', mState.Profiles[0].Parameters, 'aus den Startoptionen der IDE');
    Assert.AreEqual('prüfen.cmd', mState.Profiles[0].Before);
    Assert.AreEqual('aufräumen.cmd', mState.Profiles[0].After);
    Assert.AreEqual('Logs\app.log', string.Join('|', mState.Profiles[0].LogFiles));
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.ReplacePersonalKeepsProfilesHiddenByTeamAndFollowsActive;
var
  mFlow: TAtlasStartProfileFlow;
  mState: TAtlasStartProfileState;
  mProfile: TAtlasStartProfile;
  mEntries: TArray<TAtlasStartProfileEntry>;
begin
  mFlow := NewFlow;
  try
    // Persönlich: „Lokal“ und ein „Demo“, das das gemeinsame „Demo“ verdeckt (die Auswahl zeigt es nicht).
    mFlow.SaveCurrent(cProject, 'Lokal');
    mState := TAtlasStartProfiles.Load(FFolder, cProject);
    mProfile := Default(TAtlasStartProfile);
    mProfile.Name := 'Demo';
    mProfile.Parameters := '-mein-demo';
    TAtlasStartProfiles.PutPersonal(mState, mProfile);
    TAtlasStartProfiles.Save(FFolder, mState);
    Assert.AreEqual('Lokal', mFlow.Activate(cProject, 'Lokal').Name);
    // Der Dialog liefert „Lokal“ umbenannt und mit einem Parameter, dazu ein neues Profil.
    mProfile := Default(TAtlasStartProfile);
    mProfile.Name := 'Lokal 2';
    mProfile.Parameters := '-neu';
    mEntries := nil;
    Assert.AreEqual<TAtlasStartProfileOutcome>(TAtlasStartProfileOutcome.Saved,
      mFlow.ReplacePersonal(cProject, TArray<TAtlasStartProfile>.Create(mProfile), 'Lokal 2').Outcome);
    mState := TAtlasStartProfiles.Load(FFolder, cProject);
    Assert.AreEqual(2, Integer(Length(mState.Profiles)), 'das verdeckte „Demo“ bleibt, „Lokal“ ist ersetzt');
    Assert.AreEqual('Demo', mState.Profiles[0].Name);
    Assert.AreEqual('-mein-demo', mState.Profiles[0].Parameters);
    Assert.AreEqual('Lokal 2', mState.Profiles[1].Name);
    Assert.AreEqual('Lokal 2', mState.Active, 'aktives Profil folgt der Umbenennung');
    Assert.IsTrue(mState.HasOriginal, 'Startoptionen von vorher bleiben gemerkt');
    mEntries := mFlow.Profiles(cProject);
    Assert.AreEqual(2, Integer(Length(mEntries)), 'gemeinsames „Demo“ und „Lokal 2“');
    Assert.AreEqual('-demo', mEntries[0].Profile.Parameters, 'das gemeinsame gilt weiter');
    // Ohne aktives Profil bleibt es dabei, auch wenn der Aufrufer einen Namen nennt.
    mFlow.Activate(cProject, '');
    mFlow.ReplacePersonal(cProject, nil, 'Lokal 2');
    mState := TAtlasStartProfiles.Load(FFolder, cProject);
    Assert.AreEqual('', mState.Active);
    Assert.AreEqual(1, Integer(Length(mState.Profiles)), 'nur das verdeckte „Demo“ bleibt');
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.StatusNamesActiveAndMissingProfile;
var
  mFlow: TAtlasStartProfileFlow;
  mStatus: TAtlasStartProfileStatus;
begin
  mFlow := NewFlow;
  try
    Assert.AreEqual<TAtlasStartProfileStatusKind>(TAtlasStartProfileStatusKind.Hidden, mFlow.Status('').Kind);
    Assert.AreEqual<TAtlasStartProfileStatusKind>(TAtlasStartProfileStatusKind.NoneActive, mFlow.Status(cProject).Kind);
    mFlow.Activate(cProject, 'Demo');
    mStatus := mFlow.Status(cProject);
    Assert.AreEqual<TAtlasStartProfileStatusKind>(TAtlasStartProfileStatusKind.Active, mStatus.Kind);
    Assert.AreEqual('Demo', mStatus.Entry.Profile.Name);
    FTeamText := '{"version": 1}';
    mStatus := mFlow.Status(cProject);
    Assert.AreEqual<TAtlasStartProfileStatusKind>(TAtlasStartProfileStatusKind.Missing, mStatus.Kind);
    Assert.AreEqual('Demo', mStatus.Active);
  finally
    mFlow.Free;
  end;
end;

procedure TAtlasStartProfileFlowTests.PersonalFileIsCreated;
var
  mFlow: TAtlasStartProfileFlow;
  mFileName: string;
begin
  mFlow := NewFlow;
  try
    Assert.IsTrue(mFlow.PersonalFile(cProject, mFileName));
    Assert.IsTrue(FileExists(mFileName));
    Assert.AreEqual(TAtlasStartProfiles.FileFor(FFolder, cProject), mFileName);
    Assert.IsTrue(mFlow.PersonalFile(cProject, mFileName), 'vorhandene Datei bleibt');
  finally
    mFlow.Free;
  end;
end;

end.
