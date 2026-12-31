unit Atlas.IDE.Build.StartProfiles.Providers.Coordinator.Tests;

// Tests für den Ablauf der Startprofile mit der IDE (#575, #764) ohne IDE: Einträge der Auswahl, Profil setzen
// über die Auswahl, Statusfeld nach Start und Stop, Start für die Willkommensseite, Dialog „Startprofile
// bearbeiten“ (#2300).

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Build.StartProfiles.Contract,
  Atlas.IDE.Build.StartProfiles.Contract.Edit,
  Atlas.IDE.Build.StartProfiles.Contract.Launch,
  Atlas.IDE.Build.StartProfiles.Providers.Coordinator;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartProfileCoordinatorTests = class
  private
    FFolder: string;
    FOpen: Boolean;
    FDebugging: Boolean;
    FOptions: TAtlasStartOptions;
    FSaid: TArray<string>;
    FPicked: TArray<string>;
    FStatus: string;
    FExecuted: Integer;
    FEditOutcome: TAtlasStartEditOutcome;
    FEditProject: string;
    FEditRows: Integer;
    FEditTasks: Integer;
    FEditCalls: Integer;
    FOpenedTeam: Integer;
    FTeam: string;
    FAskName: string;
    FAskResult: Boolean;
    FOpenedFiles: TArray<string>;
    FHint: string;
    /// <summary>Was der Dialog der Fälschung mit dem Stand tut, bevor er endet; nil = nichts.</summary>
    FOnEdit: TProc<IAtlasStartEditModel>;
    function NewCoordinator: TAtlasStartProfileCoordinator;
    /// <summary>Startoptionen und .atlas der Fälschung.</summary>
    procedure AddAccess(var AHost: TAtlasStartProfileHost);
    /// <summary>Projekt, Debugger, Start und Auswahl der Fälschung.</summary>
    procedure AddProjects(var AHost: TAtlasStartProfileHost);
    procedure AddRun(var AHost: TAtlasStartProfileHost);
    /// <summary>Frage nach dem Namen und Öffnen einer Datei.</summary>
    procedure AddFiles(var AHost: TAtlasStartProfileHost);
    /// <summary>Empfänger des Statusfelds: Text nach FStatus, Tooltip nach FHint.</summary>
    procedure WatchStatus(ACoordinator: TAtlasStartProfileCoordinator);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Auswahl: Profile aus .atlas, ohne aktives kein „Kein Startprofil“, dann die Aktionen.</summary>
    [Test]
    procedure PickerListsProfilesAndActions;
    /// <summary>Gewählter Eintrag setzt das Profil und meldet es; danach steht „Kein Startprofil“ in der Auswahl.
    /// </summary>
    [Test]
    procedure PickedProfileIsApplied;
    /// <summary>Statusfeld erst nach Start, Stop leert es.</summary>
    [Test]
    procedure StatusFollowsStartAndStop;
    /// <summary>Start für die Willkommensseite: nicht im Debugger, nur mit offenem Projekt.</summary>
    [Test]
    procedure RunNeedsOpenProjectWithoutDebugger;
    /// <summary>Namen der Profile für die Willkommensseite.</summary>
    [Test]
    procedure ProfileNamesListTheProfiles;
    /// <summary>Plan für den Start: ohne aktives Profil keiner (das Ziel wird nicht gefragt), mit Profil seine
    /// Aufgaben und der Name des Programms.</summary>
    [Test]
    procedure PlanOfNamesTasksAndProgram;
    /// <summary>Kurzbeschreibung der Startoptionen.</summary>
    [Test]
    procedure SummaryNamesOptions;
    /// <summary>Der Dialog bekommt die Profile der Auswahl und die Projektaufgaben; Abbrechen ändert nichts.</summary>
    [Test]
    procedure EditDialogGetsProfilesAndTasksAndCancelChangesNothing;
    /// <summary>Speichern ersetzt die persönlichen Profile und meldet es.</summary>
    [Test]
    procedure SavedEditReplacesPersonalProfiles;
    /// <summary>Wird das aktive Profil umbenannt und geändert, setzt Speichern es gleich neu.</summary>
    [Test]
    procedure SavedEditUpdatesTheActiveProfile;
    /// <summary>Team-Datei öffnen aus dem Dialog öffnet die Datei (oder meldet, dass die Projektdatei aus ist).
    /// </summary>
    [Test]
    procedure OpenTeamFileOutcomeOpensTheTeamFile;
    [Test]
    procedure FailureTextsNameTheOutcome;
    [Test]
    procedure SummaryWithoutOptionsSaysSo;
    /// <summary>„Aktuelle speichern“ fragt nach dem Namen, legt das Profil an und setzt es gleich aktiv.</summary>
    [Test]
    procedure SaveCurrentStoresAndActivatesTheProfile;
    /// <summary>Abgebrochene Frage speichert nichts; ein leerer Name wird gemeldet und nicht gespeichert.</summary>
    [Test]
    procedure SaveCurrentCancelledOrWithoutNameStoresNothing;
    /// <summary>„Persönliche bearbeiten“ legt die Datei an und öffnet sie.</summary>
    [Test]
    procedure EditPersonalOpensThePersonalFile;
    /// <summary>Lässt sich die persönliche Datei nicht anlegen, wird es gemeldet und nichts geöffnet.</summary>
    [Test]
    procedure EditPersonalWithoutFileSaysWhy;
    /// <summary>Projektdatei bearbeiten, unbekannte Kennung, geschlossenes Projekt.</summary>
    [Test]
    procedure PickedTeamUnknownAndClosedProject;
    /// <summary>Statusfeld: aktives Profil mit Kurzbeschreibung, dann gemerktes Profil, das es nicht mehr gibt.
    /// </summary>
    [Test]
    procedure StatusNamesActiveThenMissingProfile;
    /// <summary>Der Takt prüft nur nach Start und meldet bei unverändertem Stand nichts neu.</summary>
    [Test]
    procedure TickOnlyAfterStartAndOnChange;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.Settings.TeamFile.Reader,
  Atlas.IDE.Build.StartProfiles.Internals.Flow,
  Atlas.IDE.Build.StartProfiles.Internals.Picker,
  Atlas.IDE.Build.StartProfiles.Internals.Texts,
  Atlas.Tests.TempFolder;

const
  cProject = 'C:\Repo\App\App.dproj';
  cTeam = '{"version": 1, "startProfiles": [{"name": "Demo", "parameters": "-demo"}]}';

{ TAtlasStartProfileCoordinatorTests }

procedure TAtlasStartProfileCoordinatorTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasStartProfileCoordinator' + IntToStr(Random(1000000)));
  FOpen := True;
  FDebugging := False;
  FOptions := Default(TAtlasStartOptions);
  FSaid := nil;
  FPicked := nil;
  FStatus := '';
  FExecuted := 0;
  FEditOutcome := TAtlasStartEditOutcome.Cancelled;
  FEditProject := '';
  FEditRows := 0;
  FEditTasks := 0;
  FEditCalls := 0;
  FOpenedTeam := 0;
  FOnEdit := nil;
  FTeam := cTeam;
  FAskName := '';
  FAskResult := False;
  FOpenedFiles := nil;
  FHint := '';
end;

procedure TAtlasStartProfileCoordinatorTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FOptions := Default(TAtlasStartOptions);
  FSaid := nil;
  FPicked := nil;
  FStatus := '';
  FEditProject := '';
  FOnEdit := nil;
  FOpenedFiles := nil;
  FTeam := '';
  FAskName := '';
  FHint := '';
end;

procedure TAtlasStartProfileCoordinatorTests.AddAccess(var AHost: TAtlasStartProfileHost);
begin
  AHost.Access.Folder := FFolder;
  AHost.Access.TeamOf :=
    function(const AProject: string): TAtlasTeamSettings
    begin
      Result := TAtlasTeamFileParser.Parse(FTeam, 'C:\Repo\App\.atlas', 'C:\Repo');
    end;
  AHost.Access.ReadOptions :=
    function(const AProject: string; out AOptions: TAtlasStartOptions): Boolean
    begin
      AOptions := FOptions;
      Result := FOpen;
    end;
  AHost.Access.WriteOptions :=
    function(const AProject: string; const AOptions: TAtlasStartOptions; out AReason: string): Boolean
    begin
      AReason := '';
      FOptions := AOptions;
      Result := True;
    end;
end;

procedure TAtlasStartProfileCoordinatorTests.AddProjects(var AHost: TAtlasStartProfileHost);
begin
  AHost.ActiveProject :=
    function: TAtlasStartProject
    begin
      Result := Default(TAtlasStartProject);
      if FOpen then
      begin
        Result.FileName := cProject;
        Result.Configuration := 'Debug';
        Result.Platform := 'Win32';
      end;
    end;
  AHost.OpenProject :=
    function(const AFileName: string; out AOpened: string): Boolean
    begin
      Result := FOpen;
      AOpened := '';
      if Result then
      begin
        AOpened := cProject;
      end;
    end;
  AHost.TemporaryProject :=
    function: string
    begin
      Result := '';
    end;
  AHost.RecoverTemporary :=
    procedure(AFileName: string)
    begin
    end;
  AHost.MakeActive :=
    procedure(AFileName: string)
    begin
    end;
end;

procedure TAtlasStartProfileCoordinatorTests.AddRun(var AHost: TAtlasStartProfileHost);
begin
  AHost.Say :=
    procedure(AText: string)
    begin
      FSaid := FSaid + [AText];
    end;
  AHost.Debugging :=
    function: Boolean
    begin
      Result := FDebugging;
    end;
  AHost.Execute :=
    function(ADebugger: Boolean; out AReason: string): Boolean
    begin
      AReason := '';
      Inc(FExecuted);
      Result := True;
    end;
  AHost.ShowPicker :=
    procedure(const ACommands: TArray<TAtlasCommand>; const AOnPick: TProc<string>)
    var
      mCommand: TAtlasCommand;
    begin
      for mCommand in ACommands do
      begin
        FPicked := FPicked + [mCommand.Id];
      end;
    end;
  AHost.OpenTeamFile :=
    procedure
    begin
      Inc(FOpenedTeam);
    end;
  AHost.TaskNames :=
    function(const AProject: string): TArray<string>
    begin
      Result := TArray<string>.Create('Mock-Server starten', 'Protokolle einsammeln');
    end;
  AHost.EditProfiles :=
    function(const AModel: IAtlasStartEditModel; const ATexts: TAtlasStartEditDialogTexts;
      const AProjectName: string): TAtlasStartEditOutcome
    begin
      Assert.AreNotEqual('', ATexts.Title, 'Texte des Dialogs');
      Inc(FEditCalls);
      FEditProject := AProjectName;
      FEditRows := AModel.Count;
      FEditTasks := Length(AModel.Tasks);
      if Assigned(FOnEdit) then
      begin
        FOnEdit(AModel);
      end;
      Result := FEditOutcome;
    end;
end;

function TAtlasStartProfileCoordinatorTests.NewCoordinator: TAtlasStartProfileCoordinator;
var
  mHost: TAtlasStartProfileHost;
begin
  mHost := Default(TAtlasStartProfileHost);
  AddAccess(mHost);
  AddProjects(mHost);
  AddRun(mHost);
  AddFiles(mHost);
  Result := TAtlasStartProfileCoordinator.Create(mHost);
end;

procedure TAtlasStartProfileCoordinatorTests.AddFiles(var AHost: TAtlasStartProfileHost);
begin
  AHost.AskName :=
    function(const ATitle, APrompt: string; var AName: string): Boolean
    begin
      AName := FAskName;
      Result := FAskResult;
    end;
  AHost.OpenFile :=
    procedure(AFileName: string)
    begin
      FOpenedFiles := FOpenedFiles + [AFileName];
    end;
end;

procedure TAtlasStartProfileCoordinatorTests.WatchStatus(ACoordinator: TAtlasStartProfileCoordinator);
begin
  ACoordinator.SetStatusHandler(
    procedure(const AText, AHint: string)
    begin
      FStatus := AText;
      FHint := AHint;
    end);
end;

procedure TAtlasStartProfileCoordinatorTests.PickerListsProfilesAndActions;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    mCoordinator.ShowPicker;
    Assert.AreEqual(5, Integer(Length(FPicked)));
    Assert.AreEqual(TAtlasStartProfilePicker.ProfileId('Demo'), FPicked[0]);
    Assert.AreEqual(TAtlasStartProfilePicker.cEditId, FPicked[1], 'ohne aktives Profil kein „Kein Startprofil“');
    Assert.AreEqual(TAtlasStartProfilePicker.cSaveId, FPicked[2]);
    Assert.AreEqual(TAtlasStartProfilePicker.cEditTeamId, FPicked[4]);
    FOpen := False;
    FPicked := nil;
    mCoordinator.ShowPicker;
    Assert.AreEqual(0, Integer(Length(FPicked)), 'ohne Projekt keine Auswahl');
    Assert.AreEqual(1, Integer(Length(FSaid)), 'sondern eine Meldung');
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.PickedProfileIsApplied;
var
  mCoordinator: TAtlasStartProfileCoordinator;
  mCommands: TArray<TAtlasCommand>;
begin
  mCoordinator := NewCoordinator;
  try
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.ProfileId('Demo'));
    Assert.AreEqual('-demo', FOptions.Parameters);
    Assert.AreEqual('Demo', mCoordinator.ActiveName(cProject));
    Assert.AreEqual(1, Integer(Length(FSaid)), 'gesetztes Profil gemeldet');
    mCommands := mCoordinator.PickerCommands(cProject);
    Assert.AreEqual(6, Integer(Length(mCommands)));
    Assert.AreEqual(TAtlasStartProfilePicker.cNoneId, mCommands[1].Id);
    Assert.AreEqual(TAtlasStartProfilePicker.cEditId, mCommands[2].Id, 'Dialog gleich nach „Kein Startprofil“');
    Assert.AreNotEqual('', mCommands[0].ShortCut, 'aktives Profil markiert');
  finally
    mCoordinator.Free;
  end;
  mCommands := nil;
end;

procedure TAtlasStartProfileCoordinatorTests.StatusFollowsStartAndStop;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    mCoordinator.SetStatusHandler(
      procedure(const AText, AHint: string)
      begin
        FStatus := AText;
      end);
    Assert.AreEqual('', FStatus, 'vor Start nichts');
    mCoordinator.Start;
    Assert.IsTrue(mCoordinator.Started);
    Assert.AreNotEqual('', FStatus, 'Profile vorhanden: Feld mit „–“');
    mCoordinator.Stop;
    Assert.AreEqual('', FStatus, 'Stop leert das Feld');
    mCoordinator.SetStatusHandler(nil);
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.RunNeedsOpenProjectWithoutDebugger;
var
  mCoordinator: TAtlasStartProfileCoordinator;
  mReason: string;
begin
  mCoordinator := NewCoordinator;
  try
    FDebugging := True;
    Assert.IsFalse(mCoordinator.Run(cProject, 'Demo', True, mReason));
    Assert.AreNotEqual('', mReason);
    FDebugging := False;
    FOpen := False;
    Assert.IsFalse(mCoordinator.Run(cProject, 'Demo', True, mReason));
    Assert.AreNotEqual('', mReason);
    FOpen := True;
    Assert.IsTrue(mCoordinator.Run(cProject, 'Demo', False, mReason), mReason);
    Assert.AreEqual(1, FExecuted);
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.ProfileNamesListTheProfiles;
var
  mProfiles: IAtlasStartProfiles;
begin
  mProfiles := NewCoordinator;
  Assert.AreEqual('Demo', string.Join('|', mProfiles.ProfileNames(cProject)));
end;

procedure TAtlasStartProfileCoordinatorTests.PlanOfNamesTasksAndProgram;
var
  mAsked: Integer;
  mPlan: TAtlasStartPlan;
  mProfiles: IAtlasStartProfiles;
  mReason: string;
  mTarget: TFunc<string>;
begin
  FTeam := '{"version": 1, "startProfiles": [{"name": "Demo", "before": "Vor", "after": "Nach"}]}';
  mAsked := 0;
  mTarget :=
    function: string
    begin
      Inc(mAsked);
      Result := 'C:\Repo\App\Win32\Kasse.exe';
    end;
  mProfiles := NewCoordinator;
  Assert.IsFalse(mProfiles.PlanOf(cProject, mTarget, mPlan), 'ohne aktives Profil');
  Assert.AreEqual(0, mAsked);
  Assert.IsTrue(mProfiles.Run(cProject, 'Demo', False, mReason), mReason);
  Assert.IsTrue(mProfiles.PlanOf(cProject, mTarget, mPlan));
  Assert.AreEqual(cProject, mPlan.Project);
  Assert.AreEqual('Demo', mPlan.Profile);
  Assert.AreEqual('Vor', mPlan.Before);
  Assert.AreEqual('Nach', mPlan.After);
  Assert.AreEqual('Kasse.exe', mPlan.ProgramName);
end;

procedure TAtlasStartProfileCoordinatorTests.SummaryNamesOptions;
var
  mOptions: TAtlasStartOptions;
  mText: string;
begin
  mOptions := Default(TAtlasStartOptions);
  mOptions.Parameters := '-demo';
  mOptions.WorkingDir := 'C:\Daten';
  mText := TAtlasStartProfileCoordinator.Summary(mOptions);
  Assert.IsTrue(mText.Contains('-demo'));
  Assert.IsTrue(mText.Contains('C:\Daten'));
  mOptions := Default(TAtlasStartOptions);
end;

procedure TAtlasStartProfileCoordinatorTests.EditDialogGetsProfilesAndTasksAndCancelChangesNothing;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    FOnEdit :=
      procedure(AModel: IAtlasStartEditModel)
      begin
        AModel.AddNew;
      end;
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cEditId);
    Assert.AreEqual(1, FEditCalls);
    Assert.AreEqual('App.dproj', FEditProject, 'Name der Projektdatei');
    Assert.AreEqual(1, FEditRows, 'das gemeinsame „Demo“');
    Assert.AreEqual(2, FEditTasks);
    Assert.AreEqual(1, Integer(Length(mCoordinator.Profiles(cProject))), 'abgebrochen: nichts gespeichert');
    Assert.AreEqual(0, Integer(Length(FSaid)));
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.SavedEditReplacesPersonalProfiles;
var
  mCoordinator: TAtlasStartProfileCoordinator;
  mEntries: TArray<TAtlasStartProfileEntry>;
begin
  mCoordinator := NewCoordinator;
  try
    FEditOutcome := TAtlasStartEditOutcome.Saved;
    FOnEdit :=
      procedure(AModel: IAtlasStartEditModel)
      var
        mIndex: Integer;
      begin
        mIndex := AModel.AddNew;
        AModel.SetField(mIndex, TAtlasStartEditField.Name, 'Lokal');
        AModel.SetField(mIndex, TAtlasStartEditField.Parameters, '-x');
        AModel.SetField(mIndex, TAtlasStartEditField.Before, 'Mock-Server starten');
      end;
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cEditId);
    mEntries := mCoordinator.Profiles(cProject);
    Assert.AreEqual(2, Integer(Length(mEntries)), 'gemeinsames Demo und das neue');
    Assert.AreEqual('Lokal', mEntries[1].Profile.Name);
    Assert.AreEqual('-x', mEntries[1].Profile.Parameters);
    Assert.AreEqual('Mock-Server starten', mEntries[1].Profile.Before);
    Assert.IsTrue(mEntries[1].Source = TAtlasStartProfileSource.Personal);
    Assert.AreEqual(1, Integer(Length(FSaid)), 'Speichern gemeldet');
  finally
    mCoordinator.Free;
  end;
  mEntries := nil;
end;

procedure TAtlasStartProfileCoordinatorTests.SavedEditUpdatesTheActiveProfile;
var
  mCoordinator: TAtlasStartProfileCoordinator;
  mReason: string;
begin
  mCoordinator := NewCoordinator;
  try
    mCoordinator.Start;
    FEditOutcome := TAtlasStartEditOutcome.Saved;
    FOnEdit :=
      procedure(AModel: IAtlasStartEditModel)
      begin
        AModel.SetField(AModel.AddNew, TAtlasStartEditField.Parameters, '-a');
      end;
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cEditId);
    Assert.IsTrue(mCoordinator.Activate(cProject, 'Neues Profil', mReason), mReason);
    Assert.AreEqual('-a', FOptions.Parameters);
    FOnEdit :=
      procedure(AModel: IAtlasStartEditModel)
      begin
        AModel.SetField(1, TAtlasStartEditField.Name, 'Umbenannt');
        AModel.SetField(1, TAtlasStartEditField.Parameters, '-b');
      end;
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cEditId);
    Assert.AreEqual('Umbenannt', mCoordinator.ActiveName(cProject), 'das aktive Profil folgt der Umbenennung');
    Assert.AreEqual('-b', FOptions.Parameters, 'und gilt gleich in den Startoptionen');
    mCoordinator.Stop;
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.OpenTeamFileOutcomeOpensTheTeamFile;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    FEditOutcome := TAtlasStartEditOutcome.OpenTeamFile;
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cEditId);
    Assert.AreEqual(1, FOpenedTeam + Integer(Length(FSaid)), 'geöffnet, oder gemeldet, dass die Projektdatei aus ist');
    Assert.AreEqual(1, Integer(Length(mCoordinator.Profiles(cProject))), 'nichts gespeichert');
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.FailureTextsNameTheOutcome;
var
  mResult: TAtlasStartProfileResult;
begin
  mResult := TAtlasStartProfileResult.Make(TAtlasStartProfileOutcome.NotOpen, '');
  Assert.IsTrue(TAtlasStartProfileCoordinator.Failure(mResult, cProject).Contains('App.dproj'), 'nennt das Projekt');
  mResult := TAtlasStartProfileResult.Make(TAtlasStartProfileOutcome.Unknown, 'Gibtsnicht');
  Assert.IsTrue(TAtlasStartProfileCoordinator.Failure(mResult, cProject).Contains('Gibtsnicht'), 'nennt das Profil');
  mResult := TAtlasStartProfileResult.Make(TAtlasStartProfileOutcome.InvalidName, '');
  Assert.AreNotEqual('', TAtlasStartProfileCoordinator.Failure(mResult, cProject));
  mResult := TAtlasStartProfileResult.Make(TAtlasStartProfileOutcome.WriteFailed, '');
  mResult.Reason := 'Platte voll';
  Assert.IsTrue(TAtlasStartProfileCoordinator.Failure(mResult, cProject).Contains('Platte voll'), 'nennt den Grund');
  mResult := TAtlasStartProfileResult.Make(TAtlasStartProfileOutcome.SaveFailed, '');
  Assert.AreNotEqual('', TAtlasStartProfileCoordinator.Failure(mResult, cProject));
  mResult := TAtlasStartProfileResult.Make(TAtlasStartProfileOutcome.Applied, 'X');
  Assert.AreEqual('', TAtlasStartProfileCoordinator.Failure(mResult, cProject), 'Erfolg ist kein Fehler');
  mResult := Default(TAtlasStartProfileResult);
end;

procedure TAtlasStartProfileCoordinatorTests.SummaryWithoutOptionsSaysSo;
var
  mOptions: TAtlasStartOptions;
  mWith: string;
begin
  mOptions := Default(TAtlasStartOptions);
  Assert.AreNotEqual('', TAtlasStartProfileCoordinator.Summary(mOptions), 'ohne Angaben ein Hinweis');
  mOptions.Host := 'Server1';
  mWith := TAtlasStartProfileCoordinator.Summary(mOptions);
  Assert.IsTrue(mWith.Contains('Server1'), 'nennt den Host');
  mOptions := Default(TAtlasStartOptions);
end;

procedure TAtlasStartProfileCoordinatorTests.SaveCurrentStoresAndActivatesTheProfile;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  FAskResult := True;
  FAskName := ' Mein ';
  FOptions.Parameters := '-mein';
  mCoordinator := NewCoordinator;
  try
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cSaveId);
    Assert.AreEqual(2, Integer(Length(mCoordinator.Profiles(cProject))), 'Demo und Mein');
    Assert.AreEqual('Mein', mCoordinator.ActiveName(cProject), 'gleich aktiv, Name ohne Leerzeichen');
    Assert.AreEqual('-mein', FOptions.Parameters, 'Startoptionen bleiben');
    Assert.AreEqual(2, Integer(Length(FSaid)), 'gespeichert und gesetzt, keine leere Meldung');
    Assert.AreEqual(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Saved, ['Mein']), FSaid[0]);
    Assert.IsTrue(FSaid[1].Contains('Mein'), FSaid[1]);
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.SaveCurrentCancelledOrWithoutNameStoresNothing;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    FAskName := 'Mein';
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cSaveId);
    Assert.AreEqual(0, Integer(Length(FSaid)), 'abgebrochen: keine Meldung');
    FAskResult := True;
    FAskName := '   ';
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cSaveId);
    Assert.AreEqual(1, Integer(Length(FSaid)), 'leerer Name gemeldet');
    Assert.AreEqual(TAtlasStartProfileCoordinator.Failure(TAtlasStartProfileResult.Make(
      TAtlasStartProfileOutcome.InvalidName, ''), cProject), FSaid[0]);
    Assert.AreEqual(1, Integer(Length(mCoordinator.Profiles(cProject))), 'nichts gespeichert');
    Assert.AreEqual('', mCoordinator.ActiveName(cProject));
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.EditPersonalOpensThePersonalFile;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cEditPersonalId);
    Assert.AreEqual(1, Integer(Length(FOpenedFiles)));
    Assert.AreEqual(TAtlasStartProfiles.FileFor(FFolder, cProject), FOpenedFiles[0]);
    Assert.IsTrue(FileExists(FOpenedFiles[0]), 'angelegt');
    Assert.AreEqual(0, Integer(Length(FSaid)));
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.EditPersonalWithoutFileSaysWhy;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  // Der Ordner der Ablage ist eine Datei: Anlegen scheitert.
  TFile.WriteAllText(FFolder, 'x');
  mCoordinator := NewCoordinator;
  try
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cEditPersonalId);
    Assert.AreEqual(0, Integer(Length(FOpenedFiles)), 'nichts geöffnet');
    Assert.AreEqual(1, Integer(Length(FSaid)), 'gemeldet');
  finally
    mCoordinator.Free;
    TFile.Delete(FFolder);
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.PickedTeamUnknownAndClosedProject;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cEditTeamId);
    Assert.AreEqual(1, FOpenedTeam + Integer(Length(FSaid)), 'geöffnet, oder gemeldet, dass die Projektdatei aus ist');
    FSaid := nil;
    FOpenedTeam := 0;
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.ProfileId('Demo'));
    Assert.AreEqual('Demo', mCoordinator.ActiveName(cProject));
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.cNoneId);
    Assert.AreEqual('', mCoordinator.ActiveName(cProject), '„Kein Startprofil“');
    Assert.AreEqual('', FOptions.Parameters, 'Startoptionen von vorher');
    FSaid := nil;
    mCoordinator.ExecutePicked(cProject, 'gibt:es:nicht');
    Assert.AreEqual(0, FOpenedTeam + Integer(Length(FSaid)) + FEditCalls, 'unbekannt: nichts');
    FOpen := False;
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.ProfileId('Demo'));
    Assert.AreEqual(1, Integer(Length(FSaid)), 'Projekt geschlossen gemeldet');
    Assert.IsTrue(FSaid[0].Contains('App.dproj'), FSaid[0]);
    Assert.AreEqual('', mCoordinator.ActiveName(cProject), 'nichts gesetzt');
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.StatusNamesActiveThenMissingProfile;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    WatchStatus(mCoordinator);
    mCoordinator.Start;
    Assert.AreEqual(TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.StatusNone), FStatus);
    Assert.AreEqual(TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.HintNone) + sLineBreak +
      TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.HintClick), FHint);
    mCoordinator.ExecutePicked(cProject, TAtlasStartProfilePicker.ProfileId('Demo'));
    Assert.AreEqual(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Status, ['Demo']), FStatus);
    Assert.IsTrue(FHint.Contains('-demo'), 'Tooltip mit den Startoptionen: ' + FHint);
    Assert.IsTrue(FHint.EndsWith(sLineBreak + TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.HintClick)),
      FHint);
    FTeam := '{"version": 1, "startProfiles": [{"name": "Andere", "parameters": "-x"}]}';
    FSaid := nil;
    mCoordinator.Refresh;
    Assert.AreEqual(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.StatusMissing, ['Demo']), FStatus);
    Assert.AreEqual(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.HintMissing, ['Demo']) + sLineBreak +
      TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.HintClick), FHint);
    Assert.AreEqual(0, Integer(Length(FSaid)), 'fehlendes Profil: keine Meldung, nur das Statusfeld');
    mCoordinator.SetStatusHandler(nil);
  finally
    mCoordinator.Free;
  end;
end;

procedure TAtlasStartProfileCoordinatorTests.TickOnlyAfterStartAndOnChange;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    WatchStatus(mCoordinator);
    mCoordinator.Tick;
    Assert.AreEqual('', FStatus, 'vor Start nichts');
    mCoordinator.Start;
    Assert.AreNotEqual('', FStatus);
    FStatus := '';
    mCoordinator.Tick;
    Assert.AreEqual('', FStatus, 'unveränderter Stand: keine neue Meldung');
    FOpen := False;
    FStatus := 'alt';
    mCoordinator.Tick;
    Assert.AreEqual('', FStatus, 'Projekt geschlossen: Feld geleert');
    Assert.AreEqual('', FHint, 'ohne Feld kein Tooltip');
    mCoordinator.SetStatusHandler(nil);
  finally
    mCoordinator.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStartProfileCoordinatorTests);

end.
