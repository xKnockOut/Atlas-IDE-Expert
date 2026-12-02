unit Atlas.IDE.Build.StartProfiles.Coordinator.Tests;

// Tests für den Ablauf der Startprofile mit der IDE (#575, #764) ohne IDE: Einträge der Auswahl, Profil setzen
// über die Auswahl, Statusfeld nach Start und Stop, Start für die Willkommensseite.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Build.StartProfiles.Coordinator;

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
    function NewCoordinator: TAtlasStartProfileCoordinator;
    /// <summary>Startoptionen und .atlas der Fälschung.</summary>
    procedure AddAccess(var AHost: TAtlasStartProfileHost);
    /// <summary>Projekt, Debugger, Start und Auswahl der Fälschung.</summary>
    procedure AddProjects(var AHost: TAtlasStartProfileHost);
    procedure AddRun(var AHost: TAtlasStartProfileHost);
    procedure RemoveFolder;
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
    /// <summary>Kurzbeschreibung der Startoptionen.</summary>
    [Test]
    procedure SummaryNamesOptions;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Build.StartProfiles.Picker;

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
end;

procedure TAtlasStartProfileCoordinatorTests.TearDown;
begin
  RemoveFolder;
  FFolder := '';
  FOptions := Default(TAtlasStartOptions);
  FSaid := nil;
  FPicked := nil;
  FStatus := '';
end;

procedure TAtlasStartProfileCoordinatorTests.RemoveFolder;
var
  mFile: string;
begin
  if not DirectoryExists(FFolder) then
  begin
    Exit;
  end;
  for mFile in TDirectory.GetFiles(FFolder) do
  begin
    System.SysUtils.DeleteFile(mFile);
  end;
  RemoveDir(FFolder);
end;

procedure TAtlasStartProfileCoordinatorTests.AddAccess(var AHost: TAtlasStartProfileHost);
begin
  AHost.Access.Folder := FFolder;
  AHost.Access.TeamOf :=
    function(const AProject: string): TAtlasTeamSettings
    begin
      Result := TAtlasTeamFile.Parse(cTeam, 'C:\Repo\App\.atlas', 'C:\Repo');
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
end;

function TAtlasStartProfileCoordinatorTests.NewCoordinator: TAtlasStartProfileCoordinator;
var
  mHost: TAtlasStartProfileHost;
begin
  mHost := Default(TAtlasStartProfileHost);
  AddAccess(mHost);
  AddProjects(mHost);
  AddRun(mHost);
  Result := TAtlasStartProfileCoordinator.Create(mHost);
end;

procedure TAtlasStartProfileCoordinatorTests.PickerListsProfilesAndActions;
var
  mCoordinator: TAtlasStartProfileCoordinator;
begin
  mCoordinator := NewCoordinator;
  try
    mCoordinator.ShowPicker;
    Assert.AreEqual(4, Integer(Length(FPicked)));
    Assert.AreEqual(TAtlasStartProfilePicker.ProfileId('Demo'), FPicked[0]);
    Assert.AreEqual(TAtlasStartProfilePicker.cSaveId, FPicked[1], 'ohne aktives Profil kein „Kein Startprofil“');
    Assert.AreEqual(TAtlasStartProfilePicker.cEditTeamId, FPicked[3]);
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
    Assert.AreEqual(5, Integer(Length(mCommands)));
    Assert.AreEqual(TAtlasStartProfilePicker.cNoneId, mCommands[1].Id);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasStartProfileCoordinatorTests);

end.
