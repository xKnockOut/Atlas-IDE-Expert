/// <summary>Ablauf der Startprofile in der IDE ohne VCL und Open Tools API: Auswahl, Startoptionen setzen, Statusfeld
/// und Start.</summary>
/// <remarks>
/// Startprofile in der IDE (#575), Ablauf ohne VCL und Open Tools API: Auswahl, Setzen der Startoptionen des
/// Projekts, Statusfeld und Start für die Willkommensseite (#764). Lesen, Zusammenführen und die lokale Datei in
/// Atlas.Plugin.StartProfiles.Store, Profil setzen, zurücksetzen und speichern in
/// Atlas.IDE.Build.StartProfiles.Internals.Flow; diese Unit verbindet beides mit der IDE und macht aus den Ergebnissen
/// Meldungen und Einträge der Auswahl.
/// - Was die IDE kann (Projekte, Startoptionen, „Start“, Meldungsansicht, Auswahlfenster, Namensabfrage), reicht
///   die Shell als TAtlasStartProfileHost herein: Base (Atlas.ToolsApi.Projects.StartOptions, .TeamFile) und
///   Atlas.IDE.Build.StartProfiles.Hosting.Service.
/// - Auswahl (Befehl „Startprofil: …“, Atlas.StartProfile, und Klick auf das Statusfeld): Profile des aktiven
///   Projekts (erst aus .atlas, dann persönliche), „Kein Startprofil“, der Dialog „Startprofile bearbeiten …“
///   (#2300, Modell in Atlas.IDE.Build.StartProfiles.Internals.Edit.Model), „Aktuelle Startoptionen als persönliches
/// Profil
///   speichern …“ und die Dateien zum Bearbeiten.
/// - Setzen: Parameter, Arbeitsordner, Host-Anwendung und Umgebungsvariablen in die aktive Konfiguration für die
///   aktive Plattform (wie Start › Parameter, #396). Die Startoptionen von vor dem ersten Profil merkt sich die
///   lokale Datei; „Kein Startprofil“ setzt sie zurück.
/// - Tick (jede Sekunde, solange ein Projekt offen ist) prüft, ob sich aktives Projekt, Konfiguration, Plattform,
///   .atlas oder die lokale Datei geändert haben. Dann setzt er das gemerkte aktive Profil erneut (nur wenn die
///   Startoptionen abweichen) und meldet Text und Tooltip des Statusfelds (Text '' = kein Feld).
/// - Solange vorübergehende Startparameter gelten (Test debuggen, #585), setzt Tick das aktive Profil nicht
///   wieder; einen liegengebliebenen Eintrag stellt er beim nächsten Mal zurück.
/// - Meldungen in der Meldungsansicht (Gruppe Atlas), nie als Dialog; das Protokoll bekommt keine Parameter oder
///   Pfade.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Build.StartProfiles.Coordinator;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Build.StartProfiles.Internals.Flow,
  Atlas.IDE.Build.StartProfiles.Edit.Contract,
  Atlas.IDE.Build.StartProfiles.Internals.Edit.Model,
  Atlas.IDE.Build.StartProfiles.Internals.Texts;

type
  /// <summary>Aktives Projekt der IDE; FileName '' = keins.</summary>
  TAtlasStartProject = record
    FileName: string;
    Configuration: string;
    Platform: string;
  end;

  TAtlasStartActiveProject = reference to function: TAtlasStartProject;
  /// <summary>Geöffnetes Projekt zu AFileName (AOpened in der Schreibweise der IDE); False, wenn es nicht offen ist.
  /// </summary>
  TAtlasStartOpenProject = reference to function(const AFileName: string; out AOpened: string): Boolean;
  /// <summary>„Start“ (ADebugger) bzw. „Ohne Debugger starten“ für das aktive Projekt; False mit Grund.</summary>
  TAtlasStartExecute = reference to function(ADebugger: Boolean; out AReason: string): Boolean;
  /// <summary>Namen abfragen; False bei Abbruch.</summary>
  TAtlasStartAskName = reference to function(const ATitle, APrompt: string; var AName: string): Boolean;
  /// <summary>Namen der Projektaufgaben von AProject (before und after wählbar); leer ohne Aufgaben.</summary>
  TAtlasStartTaskNames = reference to function(const AProject: string): TArray<string>;
  /// <summary>Dialog „Startprofile bearbeiten“ (#2300) für AModel zeigen; AProjectName ist der Name der Projektdatei.
  /// </summary>
  TAtlasStartEditShow = reference to function(const AModel: IAtlasStartEditModel; const AProjectName: string):
    TAtlasStartEditOutcome;
  /// <summary>Auswahlfenster mit ACommands zeigen; AOnPick bekommt die Kennung des gewählten Eintrags.</summary>
  TAtlasStartShowPicker = reference to procedure(const ACommands: TArray<TAtlasCommand>;
    const AOnPick: TProc<string>);
  /// <summary>Text und Tooltip des Statusfelds; AText '' = kein Feld.</summary>
  TAtlasStartProfileStatusProc = reference to procedure(const AText, AHint: string);

  /// <summary>Was der Ablauf von der IDE braucht; setzt die Shell.</summary>
  TAtlasStartProfileHost = record
    /// <summary>Ordner der lokalen Dateien, .atlas und Startoptionen des geöffneten Projekts.</summary>
    Access: TAtlasStartProfileAccess;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Say: TProc<string>;
    ActiveProject: TAtlasStartActiveProject;
    OpenProject: TAtlasStartOpenProject;
    /// <summary>Projekt mit vorübergehenden Startparametern (#585); '' ohne.</summary>
    TemporaryProject: TFunc<string>;
    /// <summary>Liegengebliebene vorübergehende Startparameter des geöffneten Projekts zurückstellen.</summary>
    RecoverTemporary: TProc<string>;
    Debugging: TFunc<Boolean>;
    /// <summary>Geöffnetes Projekt zum aktiven machen.</summary>
    MakeActive: TProc<string>;
    Execute: TAtlasStartExecute;
    /// <summary>Projektdatei .atlas im Editor öffnen.</summary>
    OpenTeamFile: TProc;
    /// <summary>Datei im Editor öffnen.</summary>
    OpenFile: TProc<string>;
    AskName: TAtlasStartAskName;
    ShowPicker: TAtlasStartShowPicker;
    /// <summary>Projektaufgaben für before und after im Dialog; nil = keine.</summary>
    TaskNames: TAtlasStartTaskNames;
    /// <summary>Dialog „Startprofile bearbeiten“; nil = ohne Dialog.</summary>
    EditProfiles: TAtlasStartEditShow;
  end;

  TAtlasStartProfileCoordinator = class
  private
    FHost: TAtlasStartProfileHost;
    FFlow: TAtlasStartProfileFlow;
    FOnStatus: TAtlasStartProfileStatusProc;
    FStarted: Boolean;
    FStamp: string;
    /// <summary>Prüft das aktive Projekt und meldet das Statusfeld neu, wenn sich sein Stand geändert hat oder AForce
    /// gilt.</summary>
    procedure Check(AForce: Boolean);
    /// <summary>Meldet Text und Tooltip des Statusfelds für AProject.</summary>
    procedure Publish(const AProject: string);
    /// <summary>Stempel des Projekts aus Datei, Konfiguration, Plattform und dem Alter der Profildateien; ändert er
    /// sich, prüft Check neu.</summary>
    function StampOf(const AProject: TAtlasStartProject): string;
    /// <summary>Meldung „Projekt ist nicht geöffnet“ für AProject.</summary>
    function NotOpen(const AProject: string): string;
    /// <summary>Fragt nach einem Namen und speichert die jetzigen Startoptionen als persönliches Profil.</summary>
    procedure SaveCurrent(const AFileName: string);
    /// <summary>Ersetzt die persönlichen Profile durch die aus dem Dialog AModel und meldet das Ergebnis.</summary>
    procedure SaveEdited(const AFileName: string; const AModel: TAtlasStartEditModel);
    /// <summary>Öffnet die Datei der persönlichen Profile im Editor.</summary>
    procedure EditPersonal(const AFileName: string);
    /// <summary>Öffnet die Team-Datei, wenn sie eingeschaltet ist; sonst meldet es das.</summary>
    procedure OpenTeamFile;
    /// <summary>Setzt das Profil AName oder meldet den Grund, warum es nicht geht.</summary>
    procedure ActivateOrSay(const AFileName, AName: string);
    /// <summary>Eintrag der Auswahl für das Profil AEntry; das aktive (AActive) ist markiert.</summary>
    function ProfileCommand(const AEntry: TAtlasStartProfileEntry; const AActive: string): TAtlasCommand;
    /// <summary>Eintrag der Auswahl für die Aktion AId mit dem Text ATextId.</summary>
    class function ActionCommand(const AId: string; ATextId: TAtlasStartProfilesTextId): TAtlasCommand; static;
  public
    /// <summary>Merkt den Host und legt den Ablauf an.</summary>
    constructor Create(const AHost: TAtlasStartProfileHost);
    destructor Destroy; override;
    /// <summary>Feature StartProfiles an: gleich prüfen und das Statusfeld melden.</summary>
    procedure Start;
    /// <summary>Feature aus: Statusfeld leeren; Profile, Auswahl und Start bleiben nutzbar (#764).</summary>
    procedure Stop;
    /// <summary>Takt des Zeitgebers (nur nach Start).</summary>
    procedure Tick;
    /// <summary>Statusfeld neu melden (nach Einstellungsänderungen).</summary>
    procedure Refresh;
    /// <summary>Profile für AProject (.dproj) ohne offenes Projekt: aus .atlas (wenn die Projektdatei an ist),
    /// dann die persönlichen (Willkommensseite #764).</summary>
    function Profiles(const AProject: string): TArray<TAtlasStartProfileEntry>;
    /// <summary>Aktives Profil von AProject; '' ohne.</summary>
    function ActiveName(const AProject: string): string;
    /// <summary>Profil AName für das geöffnete AProject setzen und merken; AName '' = kein Profil (Startoptionen
    /// von vorher). False mit Grund, wenn das Projekt nicht offen ist, das Profil fehlt oder Schreiben scheitert.
    /// </summary>
    function Activate(const AProject, AName: string; out AReason: string): Boolean;
    /// <summary>Für #764: Profil setzen, AProject zum aktiven Projekt machen und „Start“ (ADebugger) bzw. „Ohne
    /// Debugger starten“ der IDE auslösen. Das Projekt muss geöffnet sein.</summary>
    function Run(const AProject, AName: string; ADebugger: Boolean; out AReason: string): Boolean;
    /// <summary>Auswahl für das aktive Projekt öffnen (Befehl und Statusfeld).</summary>
    procedure ShowPicker;
    /// <summary>Einträge der Auswahl für AFileName: Profile, „Kein Startprofil“ (nur mit aktivem), Aktionen.
    /// </summary>
    function PickerCommands(const AFileName: string): TArray<TAtlasCommand>;
    /// <summary>Eintrag AId der Auswahl für AFileName ausführen.</summary>
    procedure ExecutePicked(const AFileName, AId: string);
    /// <summary>Dialog „Startprofile bearbeiten“ für AFileName (#2300): persönliche Profile anlegen, ändern,
    /// kopieren und löschen, before und after wählen; gemeinsame Profile aus der .atlas nur lesen. Speichern
    /// ersetzt die persönlichen Profile und setzt das aktive Profil neu.</summary>
    procedure EditProfiles(const AFileName: string);
    /// <summary>Empfänger für Text und Tooltip des Statusfelds; nil = keiner. Meldet sofort, wenn das Feature
    /// läuft.</summary>
    procedure SetStatusHandler(const AValue: TAtlasStartProfileStatusProc);
    /// <summary>Meldung zu einem gescheiterten Schritt für AProject.</summary>
    class function Failure(const AResult: TAtlasStartProfileResult; const AProject: string): string; static;
    /// <summary>Kurzbeschreibung von Startoptionen: Parameter, Ordner, Host, Umgebung.</summary>
    class function Summary(const AOptions: TAtlasStartOptions): string; static;
    /// <summary>Ist das Feature gestartet?</summary>
    property Started: Boolean read FStarted;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Build.StartProfiles.Edit.Texts,
  Atlas.IDE.Build.StartProfiles.Internals.Picker;

{ TAtlasStartProfileCoordinator }

constructor TAtlasStartProfileCoordinator.Create(const AHost: TAtlasStartProfileHost);
begin
  inherited Create;
  FHost := AHost;
  FFlow := TAtlasStartProfileFlow.Create(AHost.Access);
end;

destructor TAtlasStartProfileCoordinator.Destroy;
begin
  Stop;
  FOnStatus := nil;
  FFlow.Free;
  inherited Destroy;
end;

procedure TAtlasStartProfileCoordinator.Start;
begin
  if FStarted then
  begin
    Exit;
  end;
  FStarted := True;
  FStamp := '';
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      Check(True);
    end);
end;

procedure TAtlasStartProfileCoordinator.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  FStamp := '';
  if Assigned(FOnStatus) then
  begin
    FOnStatus('', '');
  end;
end;

procedure TAtlasStartProfileCoordinator.Tick;
begin
  if FStarted then
  begin
    Check(False);
  end;
end;

procedure TAtlasStartProfileCoordinator.Refresh;
begin
  if FStarted then
  begin
    Check(True);
  end;
end;

/// <summary>Änderungszeit von AFileName für den Stempel.</summary>
function AgeOf(const AFileName: string): TAtlasStartProfileFileAge;
var
  mAge: TDateTime;
begin
  mAge := 0;
  Result := TAtlasStartProfileFileAge.Make((AFileName <> '') and FileAge(AFileName, mAge), mAge);
end;

function TAtlasStartProfileCoordinator.StampOf(const AProject: TAtlasStartProject): string;
var
  mTeamFile: string;
begin
  mTeamFile := FHost.Access.TeamOf(AProject.FileName).FileName;
  Result := TAtlasStartProfilePicker.Stamp(AProject.FileName, AProject.Configuration, AProject.Platform,
    mTeamFile, AgeOf(mTeamFile), AgeOf(TAtlasStartProfiles.FileFor(FHost.Access.Folder, AProject.FileName)));
end;

procedure TAtlasStartProfileCoordinator.Check(AForce: Boolean);
var
  mProject: TAtlasStartProject;
  mStamp: string;
  mResult: TAtlasStartProfileResult;
begin
  mProject := FHost.ActiveProject();
  mStamp := '';
  if mProject.FileName <> '' then
  begin
    mStamp := StampOf(mProject);
  end;
  if not AForce and (mStamp = FStamp) then
  begin
    Exit;
  end;
  FStamp := mStamp;
  // Gemerktes Profil für Projekt, Konfiguration und Plattform (wieder) setzen, wenn die Startoptionen abweichen;
  // nicht, solange vorübergehende Parameter gelten (#585). Ein liegengebliebener Eintrag wird zurückgestellt.
  if (mProject.FileName <> '') and not TPathKeys.Same(FHost.TemporaryProject(), mProject.FileName) then
  begin
    FHost.RecoverTemporary(mProject.FileName);
    mResult := FFlow.Reapply(mProject.FileName);
    if not mResult.Succeeded then
    begin
      FHost.Say(Failure(mResult, mProject.FileName));
    end;
  end;
  Publish(mProject.FileName);
end;

procedure TAtlasStartProfileCoordinator.Publish(const AProject: string);
var
  mStatus: TAtlasStartProfileStatus;
  mText, mHint: string;
begin
  if not Assigned(FOnStatus) then
  begin
    Exit;
  end;
  mText := '';
  mHint := '';
  mStatus := FFlow.Status(AProject);
  case mStatus.Kind of
    TAtlasStartProfileStatusKind.Hidden: ;
    TAtlasStartProfileStatusKind.NoneActive:
      begin
        mText := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.StatusNone);
        mHint := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.HintNone);
      end;
    TAtlasStartProfileStatusKind.Active:
      begin
        mText := TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Status, [mStatus.Entry.Profile.Name]);
        mHint := Summary(TAtlasStartProfiles.OptionsOf(mStatus.Entry));
      end;
    TAtlasStartProfileStatusKind.Missing:
      begin
        mText := TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.StatusMissing, [mStatus.Active]);
        mHint := TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.HintMissing, [mStatus.Active]);
      end;
  end;
  if mText <> '' then
  begin
    mHint := mHint + sLineBreak + TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.HintClick);
  end;
  FOnStatus(mText, mHint);
end;

function TAtlasStartProfileCoordinator.NotOpen(const AProject: string): string;
begin
  Result := TAtlasStrings.Fmt(TAtlasTextId.StartProfilesNotOpen, [ExtractFileName(AProject)]);
end;

class function TAtlasStartProfileCoordinator.Failure(const AResult: TAtlasStartProfileResult;
  const AProject: string): string;
begin
  case AResult.Outcome of
    TAtlasStartProfileOutcome.NotOpen:
      Result := TAtlasStrings.Fmt(TAtlasTextId.StartProfilesNotOpen, [ExtractFileName(AProject)]);
    TAtlasStartProfileOutcome.Unknown:
      Result := TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Unknown,
        [AResult.Name, ExtractFileName(AProject)]);
    TAtlasStartProfileOutcome.InvalidName:
      Result := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.InvalidName);
    TAtlasStartProfileOutcome.WriteFailed:
      Result := TAtlasStrings.Fmt(TAtlasTextId.StartProfilesWriteFailed, [AResult.Reason]);
    TAtlasStartProfileOutcome.SaveFailed:
      Result := TAtlasStrings.Text(TAtlasTextId.StartProfilesSaveFailed);
  else
    Result := '';
  end;
end;

class function TAtlasStartProfileCoordinator.Summary(const AOptions: TAtlasStartOptions): string;
var
  mParts: TArray<string>;
  mNames: string;
begin
  mParts := nil;
  if AOptions.Parameters <> '' then
  begin
    mParts := mParts + [TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Parameters, [AOptions.Parameters])];
  end
  else
  begin
    mParts := mParts + [TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.NoOptions)];
  end;
  if AOptions.WorkingDir <> '' then
  begin
    mParts := mParts + [TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.WorkingDir, [AOptions.WorkingDir])];
  end;
  if AOptions.Host <> '' then
  begin
    mParts := mParts + [TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Host, [AOptions.Host])];
  end;
  mNames := TAtlasStartProfilePicker.EnvironmentText(TAtlasStartProfiles.DecodeEnvironment(AOptions.Environment));
  if mNames <> '' then
  begin
    mParts := mParts + [TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Environment, [mNames])];
  end;
  Result := string.Join(' · ', mParts);
end;

procedure TAtlasStartProfileCoordinator.SaveCurrent(const AFileName: string);
var
  mName: string;
  mResult: TAtlasStartProfileResult;
  mReason: string;
begin
  mName := '';
  if not FHost.AskName(TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.NameTitle),
    TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.NamePrompt), mName) then
  begin
    Exit;
  end;
  mResult := FFlow.SaveCurrent(AFileName, mName);
  if not mResult.Succeeded then
  begin
    FHost.Say(Failure(mResult, AFileName));
    Exit;
  end;
  FHost.Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Saved, [mResult.Name]));
  // Gleich aktiv: Die Startoptionen bleiben dieselben, gemerkt wird das Profil.
  if not Activate(AFileName, mResult.Name, mReason) then
  begin
    FHost.Say(mReason);
  end;
end;

procedure TAtlasStartProfileCoordinator.SaveEdited(const AFileName: string; const AModel: TAtlasStartEditModel);
var
  mResult: TAtlasStartProfileResult;
begin
  mResult := FFlow.ReplacePersonal(AFileName, AModel.Personal, AModel.ActiveAfter(ActiveName(AFileName)));
  if not mResult.Succeeded then
  begin
    FHost.Say(Failure(mResult, AFileName));
    Exit;
  end;
  FHost.Say(TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.EditSaved));
  // Das aktive Profil kann sich geändert haben: gleich neu setzen und das Statusfeld melden.
  Refresh;
end;

procedure TAtlasStartProfileCoordinator.EditProfiles(const AFileName: string);
var
  mModel: TAtlasStartEditModel;
  mHold: IAtlasStartEditModel;
  mTasks: TArray<string>;
begin
  if not Assigned(FHost.EditProfiles) then
  begin
    Exit;
  end;
  mTasks := nil;
  if Assigned(FHost.TaskNames) then
  begin
    mTasks := FHost.TaskNames(AFileName);
  end;
  mModel := TAtlasStartEditModel.Create(Profiles(AFileName), mTasks,
    TAtlasStartEditTexts.Text(TAtlasStartEditTextId.NewName),
    TAtlasStartEditTexts.Text(TAtlasStartEditTextId.CopyFormat));
  // Die Schnittstelle hält das Modell am Leben, solange der Dialog und danach SaveEdited es brauchen.
  mHold := mModel;
  case FHost.EditProfiles(mHold, ExtractFileName(AFileName)) of
    TAtlasStartEditOutcome.Saved:
      SaveEdited(AFileName, mModel);
    TAtlasStartEditOutcome.OpenTeamFile:
      OpenTeamFile;
    TAtlasStartEditOutcome.Cancelled: ;
  end;
end;

procedure TAtlasStartProfileCoordinator.EditPersonal(const AFileName: string);
var
  mFileName: string;
begin
  if not FFlow.PersonalFile(AFileName, mFileName) then
  begin
    FHost.Say(TAtlasStrings.Text(TAtlasTextId.StartProfilesSaveFailed));
    Exit;
  end;
  FHost.OpenFile(mFileName);
end;

procedure TAtlasStartProfileCoordinator.OpenTeamFile;
begin
  if TAtlasSettings.Current.TeamFile then
  begin
    FHost.OpenTeamFile();
  end
  else
  begin
    FHost.Say(TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.TeamOff));
  end;
end;

procedure TAtlasStartProfileCoordinator.ActivateOrSay(const AFileName, AName: string);
var
  mReason: string;
begin
  if not Activate(AFileName, AName, mReason) then
  begin
    FHost.Say(mReason);
  end;
end;

class function TAtlasStartProfileCoordinator.ActionCommand(const AId: string;
  ATextId: TAtlasStartProfilesTextId): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Id := AId;
  Result.Caption := TAtlasStartProfilesTexts.Text(ATextId);
  Result.Path := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.Actions);
end;

function TAtlasStartProfileCoordinator.ProfileCommand(const AEntry: TAtlasStartProfileEntry;
  const AActive: string): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Id := TAtlasStartProfilePicker.ProfileId(AEntry.Profile.Name);
  Result.Caption := AEntry.Profile.Name;
  if AEntry.Source = TAtlasStartProfileSource.Team then
  begin
    Result.Path := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.Team);
  end
  else
  begin
    Result.Path := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.Personal);
  end;
  if SameText(AEntry.Profile.Name, AActive) then
  begin
    Result.ShortCut := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.ActiveMark);
  end;
  Result.Description := Summary(TAtlasStartProfiles.OptionsOf(AEntry));
end;

function TAtlasStartProfileCoordinator.PickerCommands(const AFileName: string): TArray<TAtlasCommand>;
var
  mActive: string;
  mEntry: TAtlasStartProfileEntry;
begin
  mActive := ActiveName(AFileName);
  Result := nil;
  for mEntry in Profiles(AFileName) do
  begin
    Result := Result + [ProfileCommand(mEntry, mActive)];
  end;
  if TAtlasStartProfilePicker.OffersNone(mActive) then
  begin
    Result := Result + [ActionCommand(TAtlasStartProfilePicker.cNoneId, TAtlasStartProfilesTextId.None)];
  end;
  Result := Result + [ActionCommand(TAtlasStartProfilePicker.cEditId, TAtlasStartProfilesTextId.EditDialog),
    ActionCommand(TAtlasStartProfilePicker.cSaveId, TAtlasStartProfilesTextId.SaveCurrent),
    ActionCommand(TAtlasStartProfilePicker.cEditPersonalId, TAtlasStartProfilesTextId.EditPersonal),
    ActionCommand(TAtlasStartProfilePicker.cEditTeamId, TAtlasStartProfilesTextId.EditTeam)];
end;

procedure TAtlasStartProfileCoordinator.ExecutePicked(const AFileName, AId: string);
var
  mOpened, mName: string;
begin
  // Das Projekt kann inzwischen geschlossen sein.
  if not FHost.OpenProject(AFileName, mOpened) then
  begin
    FHost.Say(NotOpen(AFileName));
    Exit;
  end;
  case TAtlasStartProfilePicker.Parse(AId, mName) of
    TAtlasStartProfilePick.NoProfile:
      ActivateOrSay(AFileName, '');
    TAtlasStartProfilePick.Edit:
      EditProfiles(AFileName);
    TAtlasStartProfilePick.SaveCurrent:
      SaveCurrent(mOpened);
    TAtlasStartProfilePick.EditPersonal:
      EditPersonal(AFileName);
    TAtlasStartProfilePick.EditTeam:
      OpenTeamFile;
    TAtlasStartProfilePick.Profile:
      ActivateOrSay(AFileName, mName);
    TAtlasStartProfilePick.Unknown: ;
  end;
end;

function TAtlasStartProfileCoordinator.Profiles(const AProject: string): TArray<TAtlasStartProfileEntry>;
begin
  Result := FFlow.Profiles(AProject);
end;

function TAtlasStartProfileCoordinator.ActiveName(const AProject: string): string;
begin
  Result := FFlow.ActiveName(AProject);
end;

function TAtlasStartProfileCoordinator.Activate(const AProject, AName: string; out AReason: string): Boolean;
var
  mOpened: string;
  mResult: TAtlasStartProfileResult;
begin
  AReason := '';
  if not FHost.OpenProject(AProject, mOpened) then
  begin
    AReason := NotOpen(AProject);
    Exit(False);
  end;
  mResult := FFlow.Activate(mOpened, AName);
  Result := mResult.Succeeded;
  case mResult.Outcome of
    TAtlasStartProfileOutcome.Applied:
      FHost.Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.Applied,
        [mResult.Name, Summary(mResult.Options)]));
    TAtlasStartProfileOutcome.Restored:
      FHost.Say(TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.Restored));
  else
    if not Result then
    begin
      AReason := Failure(mResult, mOpened);
    end;
  end;
  if Result then
  begin
    Refresh;
  end;
end;

function TAtlasStartProfileCoordinator.Run(const AProject, AName: string; ADebugger: Boolean;
  out AReason: string): Boolean;
var
  mOpened: string;
begin
  Result := False;
  AReason := '';
  if FHost.Debugging() then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.StartProfilesDebuggerRunning);
    Exit;
  end;
  if not FHost.OpenProject(AProject, mOpened) then
  begin
    AReason := NotOpen(AProject);
    Exit;
  end;
  // „Start“ der IDE startet das aktive Projekt.
  FHost.MakeActive(mOpened);
  if not Activate(mOpened, AName, AReason) then
  begin
    Exit;
  end;
  Result := FHost.Execute(ADebugger, AReason);
end;

/// <summary>Auswahl für AFileName ausführen; keine Exception an die IDE (#493).</summary>
function PickedHandler(ACoordinator: TAtlasStartProfileCoordinator; const AFileName: string): TProc<string>;
begin
  Result :=
    procedure(AId: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Build,
        procedure
        begin
          ACoordinator.ExecutePicked(AFileName, AId);
        end);
    end;
end;

procedure TAtlasStartProfileCoordinator.ShowPicker;
var
  mProject: TAtlasStartProject;
begin
  mProject := FHost.ActiveProject();
  if mProject.FileName = '' then
  begin
    FHost.Say(TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.NoProject));
    Exit;
  end;
  FHost.ShowPicker(PickerCommands(mProject.FileName), PickedHandler(Self, mProject.FileName));
end;

procedure TAtlasStartProfileCoordinator.SetStatusHandler(const AValue: TAtlasStartProfileStatusProc);
begin
  FOnStatus := AValue;
  Refresh;
end;

end.
