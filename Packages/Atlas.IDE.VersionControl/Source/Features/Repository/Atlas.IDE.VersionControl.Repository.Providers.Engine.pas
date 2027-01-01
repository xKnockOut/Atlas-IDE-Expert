/// <summary>Dienst der Versionsverwaltung in der IDE: Zustand und Abläufe hinter IAtlasVcsEngine, eine Instanz je
/// Modul.</summary>
/// <remarks>
/// Versionsverwaltung in der IDE (#571): Einstieg für alle Funktionen des
/// Plugins, die Branch, Revision, geänderte Dateien, Dateiinhalt einer
/// Revision oder Zeilenherkunft brauchen (Willkommensseite: Projektzustand
/// #592, nicht gesicherte Arbeit #762 …).
///   - ForFolder: Umsetzung für einen Ordner nach vcs.provider aus
///     %APPDATA%\Atlas\settings.json (neu gelesen, wenn sich die Datei ändert);
///     prüft nur Dateien und darf im Hauptthread laufen
///   - vcs.git.path, vcs.svn.path und vcs.timeoutSeconds (#1285) kommen aus
///     derselben Datei: Die Pfade gehen an TAtlasVcsTools.Configure (ein neuer
///     Pfad gilt ohne Neustart), das Zeitlimit gilt für jeden Aufruf ohne
///     eigenes Limit
///   - vcs.projects und der Abschnitt vcs der .atlas (#1286): Art und
///     Hauptbranch je Projekt bzw. Ordner über TAtlasVcsProjects (gemeinsame
///     Auflösung mit der Tracker-Zuordnung). ForFolder löst je Ordner auf
///     (.atlas über dem Ordner, längste passende Zeile, sonst vcs.provider);
///     die .atlas wird je Datei nach Zeitstempel gemerkt. Ob die .atlas gilt
///     (Einstellung TeamFile), übernimmt der Hauptthread bei Start und Reload,
///     weil ForFolder auch in Hintergrund-Threads läuft
///   - Run: Aufruf im Hintergrund, Ergebnis im Hauptthread; der Prozessläufer
///     lehnt den Hauptthread ab, beendet git bzw. svn nach dem Zeitlimit und
///     beim Entladen (TAtlasShutdown)
///   - Serverzugang (#1287): CheckServer prüft auf Klick einmal im
///     Hintergrund (Atlas.VersionControl.Repository.ServerCheck), das Ergebnis merkt sich die
///     Sitzung je Ordner (nur im Speicher); OpenServerLogin öffnet eine
///     sichtbare Konsole mit git fetch bzw. svn info ^/ und meldet ihr Ende
///     (über Repository.Hosting.LoginWatch, den die Shell einsetzt)
///   - fehlt git bzw. svn bei einer gefundenen Arbeitskopie, steht das einmal
///     je Sitzung in der Meldungsansicht und im Protokoll (bei eigenem Pfad mit
///     dem Pfad, nur in der Meldungsansicht); Atlas arbeitet ohne
///     Versionsangaben weiter
/// Die Shell erzeugt die eine Instanz mit der Umsetzung des Kerns (TAtlasIdeVcsBackend) und ruft Start und Stop beim
/// Laden bzw. Entladen; IAtlasVcsService von Base stellt Repository.Adapters.Service davor. Was aus settings.json und
/// .atlas gemerkt ist, hält Repository.Internals.SettingsCache.</remarks>
unit Atlas.IDE.VersionControl.Repository.Providers.Engine;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.LentRunner,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.IDE.VersionControl.Framework.Projects.Mappings,
  Atlas.IDE.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Repository.Internals.SettingsCache;

type
  /// <summary>IAtlasVcsEngine über git und svn.</summary>
  TAtlasVcsEngine = class(TInterfacedObject, IAtlasVcsEngine)
  private
    FBackend: TAtlasIdeVcsBackend;
    /// <summary>Zeigt eine Zeile in der Meldungsansicht; nil vor Start und nach Stop. Nur im Hauptthread.</summary>
    FMessage: TAtlasIdeVcsMessage;
    /// <summary>Lief Start schon einmal? Vorher gibt es keine Umsetzung.</summary>
    FReady: Boolean;
    /// <summary>settings.json und .atlas, bis sie sich ändern.</summary>
    FSettings: TAtlasVcsSettingsCache;
    /// <summary>Hintergrundaufrufe; nil vor Start und nach Stop.</summary>
    FWorker: TAtlasBackgroundJobs;
    /// <summary>Prozessläufer, der beim Entladen abbricht; nil vor Start und nach Stop.</summary>
    FRunner: IAtlasVcsRunner;
    /// <summary>Schützt FLent: ForFolder läuft auch im Hintergrund.</summary>
    FLentLock: TCriticalSection;
    /// <summary>Läufer aller herausgegebenen Umsetzungen. Andere Module halten sie länger, als dieses geladen ist; Stop
    /// nimmt ihnen deshalb den Läufer mit dem Code dieses Moduls.</summary>
    FLent: IAtlasVcsLentRunner;
    /// <summary>Serverzugang je Ordner, nur in dieser Sitzung (#1287); nur im Hauptthread.</summary>
    FServerStates: TDictionary<string, TAtlasVcsServerCheck>;
    /// <summary>Fragt, ob die .atlas gilt; vor dem ersten Start nein. Nur im Hauptthread.</summary>
    procedure ReadTeamSwitch;
    /// <summary>git bzw. svn fehlt: eine Zeile im Protokoll und in der Meldungsansicht; aus jedem Thread.</summary>
    procedure ToolMissing(AKind: TAtlasVcsKind);
    /// <summary>Läufer für eine Umsetzung, die das Modul verlässt; nach Stop einer ohne Abbruch.</summary>
    function LentRunner: IAtlasVcsRunner;
    /// <summary>Nimmt den verliehenen Läufer zurück; der nächste Aufruf von LentRunner verleiht einen neuen.</summary>
    procedure TakeBackRunner;
    /// <summary>Umsetzung für AFolder mit der Art AProvider; nil vor dem ersten Start.</summary>
    function OpenFolder(const AFolder: string; AProvider: TAtlasVcsProvider;
      ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <summary>Was für den Ordner AFolder gilt (#1286): Art, Hauptbranch und woher; nur Dateiprüfung.</summary>
    function ForFolderResolution(const AFolder: string): TAtlasVcsProjectResolution;
    /// <summary>Was für das Projekt AProjectFile (.dproj) mit geöffneter .groupproj AGroupFile ('' = keine) gilt
    /// (#1286, Reihenfolge .atlas → .dproj → .groupproj → längster Ordner → vcs.provider).</summary>
    function ForProjectResolution(const AProjectFile, AGroupFile: string): TAtlasVcsProjectResolution;
  public
    /// <summary>ABackend: was die Shell aus dem Kern einsetzt.</summary>
    constructor Create(const ABackend: TAtlasIdeVcsBackend);
    /// <summary>Hält an wie Stop.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start(const AMessage: TAtlasIdeVcsMessage);
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    procedure Report(const AText: string);
    /// <inheritdoc/>
    function Provider: TAtlasVcsProvider;
    /// <inheritdoc/>
    function TimeoutMs: Cardinal;
    /// <inheritdoc/>
    function AtLeast(AMinimumMs: Cardinal): Cardinal;
    /// <inheritdoc/>
    procedure Reload;
    /// <inheritdoc/>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <inheritdoc/>
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    /// <inheritdoc/>
    function Projects: TArray<TAtlasVcsProjectMapping>;
    /// <inheritdoc/>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <inheritdoc/>
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    /// <inheritdoc/>
    function CheckTool(AKind: TAtlasVcsKind; const APath: string;
      const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    /// <inheritdoc/>
    function QueryProject(const AProjectFile, AGroupFile: string;
      const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    /// <inheritdoc/>
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    /// <inheritdoc/>
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
    /// <inheritdoc/>
    function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Text.ProjectMatching,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.VersionControl.Repository.Internals.Settings,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.VersionControl.Repository.Detection,
  Atlas.VersionControl.Repository.ServerCheck,
  Atlas.VersionControl.Repository.ToolCheck,
  Atlas.VersionControl.Repository.Tools,
  Atlas.IDE.VersionControl.Repository.Internals.Plan,
  Atlas.IDE.VersionControl.Repository.Internals.Texts;

{ TAtlasVcsEngine }

constructor TAtlasVcsEngine.Create(const ABackend: TAtlasIdeVcsBackend);
begin
  inherited Create;
  FBackend := ABackend;
  FLentLock := TCriticalSection.Create;
  FSettings := TAtlasVcsSettingsCache.Create(ABackend.SettingsFile);
  FServerStates := TDictionary<string, TAtlasVcsServerCheck>.Create;
end;

destructor TAtlasVcsEngine.Destroy;
begin
  Stop;
  FServerStates.Free;
  FSettings.Free;
  FLentLock.Free;
  inherited Destroy;
end;

procedure TAtlasVcsEngine.ReadTeamSwitch;
begin
  FSettings.TeamFileOn := FReady and Assigned(FBackend.TeamFileWanted) and FBackend.TeamFileWanted();
end;

procedure TAtlasVcsEngine.Report(const AText: string);
var
  mText: string;
  mKeep: IInterface;
begin
  mText := AText;
  // Hält den Dienst, bis die Zeile an der Reihe war.
  mKeep := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Status,
    procedure
    begin
      if (mKeep <> nil) and Assigned(FMessage) and not TAtlasShutdown.Signalled then
      begin
        FMessage(mText);
      end;
    end);
end;

procedure TAtlasVcsEngine.Stop;
begin
  if FReady and Assigned(FBackend.SetToolMissing) then
  begin
    FBackend.SetToolMissing(nil);
  end;
  FMessage := nil;
  if FWorker <> nil then
  begin
    FWorker.Stop(TAtlasShutdown.cStopMs);
  end;
  FreeAndNil(FWorker);
  FRunner := nil;
  TakeBackRunner;
end;

procedure TAtlasVcsEngine.TakeBackRunner;
begin
  FLentLock.Enter;
  try
    if FLent <> nil then
    begin
      FLent.TakeBack;
    end;
    FLent := nil;
  finally
    FLentLock.Leave;
  end;
end;

function TAtlasVcsEngine.LentRunner: IAtlasVcsRunner;
var
  mRunner: IAtlasVcsRunner;
begin
  FLentLock.Enter;
  try
    if FLent = nil then
    begin
      mRunner := FRunner;
      if mRunner = nil then
      begin
        mRunner := FBackend.NewRunner(nil);
      end;
      FLent := TAtlasVcsLentRunner.Create(mRunner);
    end;
    Result := FLent;
  finally
    FLentLock.Leave;
  end;
end;

function TAtlasVcsEngine.Provider: TAtlasVcsProvider;
begin
  Result := FSettings.Current.Provider;
end;

function TAtlasVcsEngine.TimeoutMs: Cardinal;
begin
  Result := FSettings.Current.TimeoutMs;
end;

function TAtlasVcsEngine.AtLeast(AMinimumMs: Cardinal): Cardinal;
begin
  Result := TAtlasVcsPlan.AtLeast(TimeoutMs, AMinimumMs);
end;

procedure TAtlasVcsEngine.Reload;
begin
  // Hauptthread: ob die .atlas gilt, kann sich mit den Einstellungen geändert haben.
  ReadTeamSwitch;
  FSettings.Forget;
  FSettings.Current;
end;

function TAtlasVcsEngine.ForFolderResolution(const AFolder: string): TAtlasVcsProjectResolution;
var
  mSettings: TAtlasVcsPluginSettings;
  mTeam: TAtlasTeamVcs;
begin
  mSettings := FSettings.Current;
  mTeam := FSettings.TeamOf(AFolder);
  Result := TAtlasVcsProjects.ResolveFolder(mTeam.Provider, mTeam.MainBranch, mSettings.Projects,
    mSettings.Provider, AFolder);
end;

function TAtlasVcsEngine.OpenFolder(const AFolder: string; AProvider: TAtlasVcsProvider;
  ATimeoutMs: Cardinal): IAtlasVersionControl;
var
  mTimeoutMs: Cardinal;
begin
  Result := nil;
  if not FReady or not Assigned(FBackend.Open) then
  begin
    Exit;
  end;
  mTimeoutMs := ATimeoutMs;
  if mTimeoutMs = 0 then
  begin
    mTimeoutMs := FSettings.Current.TimeoutMs;
  end;
  Result := FBackend.Open(AFolder, AProvider, LentRunner, mTimeoutMs);
end;

procedure TAtlasVcsEngine.ToolMissing(AKind: TAtlasVcsKind);
var
  mName, mText, mConfigured: string;
begin
  mName := AtlasVcsKindName(AKind);
  TAtlasGuard.Log(Format('Versionsverwaltung: %s nicht gefunden, weiter ohne', [mName]));
  // Eigener Pfad (#1285): Der Pfad steht nur in der Meldungsansicht, nie im Protokoll.
  mConfigured := TAtlasVcsTools.Configured(AKind);
  if mConfigured <> '' then
  begin
    mText := Format(TAtlasVcsRepositoryTexts.Text(TAtlasVcsRepositoryTextId.VcsToolConfiguredMissing), [mName,
      mConfigured]);
  end
  else
  begin
    mText := Format(TAtlasVcsRepositoryTexts.Text(TAtlasVcsRepositoryTextId.VcsToolMissing), [mName, mName]);
  end;
  Report(mText);
end;

procedure TAtlasVcsEngine.Start(const AMessage: TAtlasIdeVcsMessage);
begin
  FMessage := AMessage;
  FReady := True;
  ReadTeamSwitch;
  if FRunner = nil then
  begin
    // Nach einem Stop kann ein Läufer ohne Abbruch verliehen sein.
    TakeBackRunner;
    FRunner := FBackend.NewRunner(
      function: Boolean
      begin
        Result := TAtlasShutdown.Signalled;
      end);
  end;
  if FWorker = nil then
  begin
    FWorker := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Status);
  end;
  FBackend.SetToolMissing(ToolMissing);
end;

function TAtlasVcsEngine.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  // Vor dem ersten Start ist keine Umsetzung eingesetzt. Art je Ordner (#1286): „Aus“ liefert die leere Umsetzung.
  Result := OpenFolder(AFolder, ForFolderResolution(AFolder).Provider, ATimeoutMs);
end;

function TAtlasVcsEngine.ForProjectResolution(const AProjectFile,
  AGroupFile: string): TAtlasVcsProjectResolution;
var
  mSettings: TAtlasVcsPluginSettings;
  mTeam: TAtlasTeamVcs;
begin
  mSettings := FSettings.Current;
  mTeam := FSettings.TeamOf(ExtractFileDir(AProjectFile));
  Result := TAtlasVcsProjects.Resolve(mTeam.Provider, mTeam.MainBranch, mSettings.Projects, mSettings.Provider,
    AProjectFile, AGroupFile);
end;

function TAtlasVcsEngine.MainBranchOf(const AProjectFile, AGroupFile: string): string;
begin
  Result := '';
  if AProjectFile <> '' then
  begin
    Result := ForProjectResolution(AProjectFile, AGroupFile).MainBranch;
  end;
end;

function TAtlasVcsEngine.Projects: TArray<TAtlasVcsProjectMapping>;
begin
  Result := FSettings.Current.Projects;
end;

function TAtlasVcsEngine.Run(const AWork, ADone: TProc): Boolean;
begin
  Result := (FWorker <> nil) and FWorker.Run(AWork, ADone);
end;

function TAtlasVcsEngine.Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
begin
  Result := TAtlasVcsTools.Probe(AKind, APath);
end;

function TAtlasVcsEngine.CheckTool(AKind: TAtlasVcsKind; const APath: string;
  const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
var
  mRunner: IAtlasVcsRunner;
  mLocation: TAtlasVcsToolLocation;
  mCheck: TAtlasVcsToolCheck;
begin
  mRunner := FRunner;
  if (mRunner = nil) or (AKind = TAtlasVcsKind.None) then
  begin
    Exit(False);
  end;
  mLocation := Locate(AKind, APath);
  mCheck := TAtlasVcsToolChecks.Missing(AKind, mLocation);
  // Arbeit und Ergebnis teilen sich mCheck; das Ergebnis kommt erst nach der Arbeit.
  Result := Run(
    procedure
    begin
      mCheck := TAtlasVcsToolChecks.Check(AKind, mLocation, mRunner);
    end,
    procedure
    begin
      ADone(mCheck);
    end);
end;

function TAtlasVcsEngine.CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
var
  mRunner: IAtlasVcsRunner;
  mCopy: TAtlasVcsWorkingCopy;
  mExecutable, mKey: string;
  mCheck: TAtlasVcsServerCheck;
begin
  mRunner := FRunner;
  if mRunner = nil then
  begin
    Exit(False);
  end;
  mKey := TPathKeys.KeyOf(AFolder);
  // Art und Wurzel ohne Prozess; „Aus“ und keine Arbeitskopie: sofort „kein Server“.
  mCopy := ForFolder(AFolder, 0).WorkingCopy;
  mExecutable := '';
  if mCopy.Kind <> TAtlasVcsKind.None then
  begin
    mExecutable := TAtlasVcsTools.Find(mCopy.Kind);
  end;
  mCheck := TAtlasVcsServerCheck.Empty;
  if mCopy.Kind = TAtlasVcsKind.None then
  begin
    mCheck := TAtlasVcsServerChecks.Check(mRunner, mCopy.Kind, mExecutable, mCopy.Root,
      TAtlasVcsServerChecks.cTimeoutMs, Now);
    FServerStates.AddOrSetValue(mKey, mCheck);
    ADone(mCheck);
    Exit(True);
  end;
  // Arbeit und Ergebnis teilen sich mCheck; das Ergebnis kommt erst nach der Arbeit.
  Result := Run(
    procedure
    begin
      mCheck := TAtlasVcsServerChecks.Check(mRunner, mCopy.Kind, mExecutable, mCopy.Root,
        TAtlasVcsServerChecks.cTimeoutMs, Now);
    end,
    procedure
    begin
      FServerStates.AddOrSetValue(mKey, mCheck);
      ADone(mCheck);
    end);
end;

function TAtlasVcsEngine.ServerState(const AFolder: string): TAtlasVcsServerCheck;
begin
  if not FServerStates.TryGetValue(TPathKeys.KeyOf(AFolder), Result) then
  begin
    Result := TAtlasVcsServerCheck.Empty;
  end;
end;

function TAtlasVcsEngine.OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
var
  mShell, mCommandLine: string;
begin
  Result := False;
  if (FRunner = nil) or not Assigned(FBackend.OpenLogin) or not ACheck.CanLogin or
    not DirectoryExists(ACheck.Root) then
  begin
    Exit;
  end;
  mShell := GetEnvironmentVariable('ComSpec');
  if mShell = '' then
  begin
    mShell := 'cmd.exe';
  end;
  mCommandLine := TAtlasVcsServerChecks.LoginCommandLine(mShell, TAtlasVcsTools.Find(ACheck.Kind), ACheck.Kind,
    ACheck.Remote);
  if mCommandLine = '' then
  begin
    Exit;
  end;
  Result := FBackend.OpenLogin(mCommandLine, ACheck.Root, AClosed);
end;

/// <summary>Art, Wurzel und Outcome ohne Prozess; die leere Umsetzung kennt sie nicht, die Erkennung schon.</summary>
procedure LocalState(const AFolder: string; const AVcs: IAtlasVersionControl; var AState: TAtlasVcsProjectState);
var
  mVcsKind: TAtlasVcsKind;
begin
  if AState.Provider <> TAtlasVcsProvider.Off then
  begin
    AState.WorkingCopy := TAtlasVcsDetection.Find(AFolder, AState.Provider);
  end;
  mVcsKind := TAtlasVcsKind.None;
  if AVcs <> nil then
  begin
    mVcsKind := AVcs.Kind;
  end;
  AState.Outcome := TAtlasVcsPlan.LocalOutcome(AState.Provider, AState.WorkingCopy.Kind, mVcsKind);
end;

function TAtlasVcsEngine.QueryProject(const AProjectFile, AGroupFile: string;
  const ADone: TProc<TAtlasVcsProjectState>): Boolean;
var
  mState: TAtlasVcsProjectState;
  mResolution: TAtlasVcsProjectResolution;
  mVcs: IAtlasVersionControl;
  mHead: TAtlasVcsHead;
  mOutcome: TAtlasVcsOutcome;
  mFolder: string;
begin
  mState := TAtlasVcsProjectState.Empty;
  mState.ProjectFile := TAtlasProjectMatching.CurrentMatch(AProjectFile, AGroupFile);
  if AProjectFile = '' then
  begin
    mState.Provider := Provider;
    ADone(mState);
    Exit(True);
  end;
  // Welche Zeile gilt (#1286): .atlas, .dproj, .groupproj, längster Ordner, sonst vcs.provider.
  mResolution := ForProjectResolution(AProjectFile, AGroupFile);
  mState.Provider := mResolution.Provider;
  mState.Source := mResolution.Source;
  mState.SourceMatch := mResolution.SourceMatch;
  mState.MainBranch := mResolution.MainBranch;
  mFolder := ExtractFileDir(AProjectFile);
  mVcs := OpenFolder(mFolder, mState.Provider, 0);
  LocalState(mFolder, mVcs, mState);
  if mState.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    ADone(mState);
    Exit(True);
  end;
  mHead := TAtlasVcsHead.Empty;
  mOutcome := TAtlasVcsOutcome.Failed;
  Result := Run(
    procedure
    begin
      mOutcome := mVcs.Head(mHead);
    end,
    procedure
    begin
      mState.Outcome := mOutcome;
      mState.Head := mHead;
      ADone(mState);
    end);
end;

end.
