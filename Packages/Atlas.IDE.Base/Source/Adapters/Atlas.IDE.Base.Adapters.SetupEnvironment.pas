/// <summary>Zustand und Knöpfe der Einrichtung in der IDE: IAtlasSetupEnvironment über Open Tools API und
/// VCL.</summary>
/// <remarks>
/// Zustand und Knöpfe der Einrichtung (#625) in der IDE (IAtlasSetupEnvironment aus
/// Atlas.IDE.Base.Framework.Setup.Contract): Snapshot sammelt im Hauptthread Pfad und Phase des Servers, Version der
/// IDE, Plattform und Projekte der Gruppe, Error Insight, Atlas-Probleme und die Belegung der Atlas-Tasten; die Knöpfe
/// wählen und speichern den Server-Pfad, starten den Server, bauen den Index neu auf, schalten Error Insight, öffnen
/// die Tastenkonflikte und holen für „Ganze Liste“ den Bericht aller Index-Lücken (#2993), den sie als Markdown-Datei
/// im Temp-Ordner im Editor öffnen.
/// Ein gewählter Pfad, der der mitgelieferte Server ist, wird nicht fest gespeichert: Sonst bliebe das Plugin nach
/// einem Update am alten Ort, falls er sich ändert (#3164).
/// Erzeugt nur die Kompositionswurzel; Atlas.IDE.Base.Setup.Hosting.Checklist bekommt es über die
/// Schnittstelle.</remarks>
unit Atlas.IDE.Base.Adapters.SetupEnvironment;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Status.Lines,
  Atlas.IDE.Base.Framework.Setup.Checklist,
  Atlas.IDE.Base.Framework.Setup.Contract;

type
  /// <summary>Wird gerade indexiert? APercent: Fortschritt, -1 unbekannt.</summary>
  TAtlasSetupIndexingFunc = reference to function(out APercent: Integer): Boolean;

  /// <summary>Befehl des Servers im Hintergrund; ADone bekommt die Antwort ('' bei Fehler oder Zeitlimit) aus einem
  /// beliebigen Thread. False = nicht gestartet (kein Server).</summary>
  TAtlasSetupRunCommand = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Verbindung zum Code Insight-Manager und zum Statusfeld; gesetzt von der Komposition.</summary>
  TAtlasSetupHooks = record
    /// <summary>Titel der Dateiauswahl für AtlasServer.exe.</summary>
    ChooseTitle: TFunc<string>;
    ServerInfo: TFunc<TAtlasServerInfo>;
    Indexing: TAtlasSetupIndexingFunc;
    /// <summary>Fortschritt eines Projekts über sein $/progress-Token (#2142); nil = nur aus dem Status.</summary>
    IndexingOf: TAtlasSetupTokenIndexingFunc;
    /// <summary>Letzte Antwort von atlas.server.status ('' ohne).</summary>
    StatusJson: TFunc<string>;
    /// <summary>Server starten (False) bzw. neu starten (True); True, wenn er läuft.</summary>
    StartServer: TFunc<Boolean, Boolean>;
    /// <summary>Befehl an den Server im Hintergrund abschicken (#874); False ohne Server.</summary>
    ServerCommand: TFunc<string, Boolean>;
    /// <summary>Befehl an den Server im Hintergrund mit Antwort, für „Ganze Liste“ der Index-Lücken (#2993); nil =
    /// ohne Server.</summary>
    RunServerCommand: TAtlasSetupRunCommand;
    /// <summary>Pfad der AtlasServer.exe nach den Einstellungen ('' ohne Haken: statt Import des
    /// Code Insight-Managers).</summary>
    ServerPath: TFunc<string>;
    /// <summary>Pfad des mitgelieferten Servers, der ohne eingestellten Pfad gilt und den das Update ersetzt
    /// (#3164).</summary>
    DefaultServerPath: TFunc<string>;
    /// <summary>Belegung der Atlas-Tasten aus der Tastenkürzel-Übersicht (#520); nil = keine.</summary>
    Keys: TFunc<TArray<TAtlasSetupKey>>;
    /// <summary>Ist Error Insight der IDE an?</summary>
    ErrorInsight: TFunc<Boolean>;
    /// <summary>Wurde Error Insight seit dem Start umgeschaltet (wirkt erst nach Neustart)?</summary>
    ErrorInsightChanged: TFunc<Boolean>;
    /// <summary>Error Insight schalten; True bei Erfolg.</summary>
    SetErrorInsight: TFunc<Boolean, Boolean>;
  end;

  /// <summary>Was die Knöpfe in der IDE tun; Snapshot sammelt den Zustand.</summary>
  TAtlasIdeSetupEnvironment = class(TInterfacedObject, IAtlasSetupEnvironment)
  private
    FHooks: TAtlasSetupHooks;
    FKeys: TArray<TAtlasSetupKey>;
    FKeysAt: UInt64;
    FKeysRead: Boolean;
    FModules: TArray<string>;
    FModulesAt: UInt64;
    FModulesRead: Boolean;
    /// <summary>Belegung der Atlas-Tasten aus FHooks.Keys; höchstens alle cKeysMaxAgeMs neu gelesen.</summary>
    function Keys: TArray<TAtlasSetupKey>;
    /// <summary>Geladene Module der IDE; wie die Tasten höchstens alle cKeysMaxAgeMs neu gelesen.</summary>
    function Modules: TArray<string>;
    /// <summary>Pfad des mitgelieferten Servers aus FHooks.DefaultServerPath; '' ohne Rückruf.</summary>
    function DefaultServerPath: string;
  public
    /// <summary>Knöpfe und Zustand über die Rückrufe AHooks; ein fehlender Rückruf heißt „nicht möglich“.</summary>
    constructor Create(const AHooks: TAtlasSetupHooks);
    /// <summary>Tasten beim nächsten Snapshot neu lesen („Erneut prüfen“, nach den Tastenkonflikten).</summary>
    procedure ForgetKeys;
    /// <inheritdoc/>
    function Snapshot: TAtlasSetupInput;
    /// <inheritdoc/>
    function ChooseServerPath(out APath: string): Boolean;
    /// <inheritdoc/>
    procedure SaveServerPath(const APath: string);
    /// <inheritdoc/>
    function StartServer(ARestart: Boolean): Boolean;
    /// <inheritdoc/>
    function RebuildIndex: Boolean;
    /// <inheritdoc/>
    function SetErrorInsight(AEnabled: Boolean): Boolean;
    /// <inheritdoc/>
    procedure OpenKeyConflicts;
    /// <inheritdoc/>
    function ShowIndexGaps: Boolean;
    /// <inheritdoc/>
    function ShowResolution: Boolean;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Projects.OptionValues,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Processes.LoadedModules,
  Atlas.IDE.Base.Framework.Setup.Extensions,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access;

const
  /// <summary>Tasten und geladene Module höchstens so oft neu lesen (Aktionsliste der IDE).</summary>
  cKeysMaxAgeMs = 30000;

{ TAtlasIdeSetupEnvironment }

constructor TAtlasIdeSetupEnvironment.Create(const AHooks: TAtlasSetupHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasIdeSetupEnvironment.Keys: TArray<TAtlasSetupKey>;
begin
  if FKeysRead and (TThread.GetTickCount64 - FKeysAt < cKeysMaxAgeMs) then
  begin
    Exit(FKeys);
  end;
  // Gemeinsame Quelle mit der Tastenkürzel-Übersicht (#520): auch Editorbefehle, Undo/Redo, das Suchfeld der
  // Willkommensseite und Tastaturbelegungen anderer Erweiterungen.
  FKeys := nil;
  if Assigned(FHooks.Keys) then
  begin
    FKeys := FHooks.Keys();
  end;
  FKeysAt := TThread.GetTickCount64;
  FKeysRead := True;
  Result := FKeys;
end;

function TAtlasIdeSetupEnvironment.Modules: TArray<string>;
begin
  if not FModulesRead or (TThread.GetTickCount64 - FModulesAt >= cKeysMaxAgeMs) then
  begin
    FModules := TAtlasLoadedModules.Names;
    FModulesAt := TThread.GetTickCount64;
    FModulesRead := True;
  end;
  Result := FModules;
end;

/// <summary>Was Atlas gerade selbst zeichnet und eine andere Erweiterung auch könnte (#3380).</summary>
function OwnDisplays(const ASettings: TAtlasPluginSettings): TAtlasOwnDisplays;
begin
  Result := [];
  if ASettings.PairGuides then
  begin
    Include(Result, TAtlasOwnDisplay.Guides);
  end;
  if ASettings.PairColors then
  begin
    Include(Result, TAtlasOwnDisplay.Brackets);
  end;
  // Atlas-Vervollständigung (completion.enabled).
  if ASettings.Enabled then
  begin
    Include(Result, TAtlasOwnDisplay.Completion);
  end;
end;

function TAtlasIdeSetupEnvironment.DefaultServerPath: string;
begin
  Result := '';
  if Assigned(FHooks.DefaultServerPath) then
  begin
    Result := FHooks.DefaultServerPath();
  end;
end;

procedure TAtlasIdeSetupEnvironment.ForgetKeys;
begin
  FKeysRead := False;
end;

/// <summary>Plattform des aktiven Projekts und Namen der .dproj der Projektgruppe.</summary>
procedure ReadProjects(var APlatform: string; var AProjects: TArray<string>);
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  if mModules.GetActiveProject <> nil then
  begin
    APlatform := mModules.GetActiveProject.CurrentPlatform;
  end;
  mGroup := mModules.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    if SameText(ExtractFileExt(mGroup.Projects[mIndex].FileName), '.dproj') then
    begin
      AProjects := AProjects + [TAtlasSetupChecklist.ProjectName(mGroup.Projects[mIndex].FileName)];
    end;
  end;
end;

function TAtlasIdeSetupEnvironment.Snapshot: TAtlasSetupInput;
var
  mSettings: TAtlasPluginSettings;
  mServices: IOTAServices;
  mPath, mBundled: string;
  mPercent: Integer;
begin
  Result := Default(TAtlasSetupInput);
  mSettings := TAtlasSettings.Current;
  mPath := '';
  if Assigned(FHooks.ServerPath) then
  begin
    mPath := FHooks.ServerPath();
  end;
  Result.ServerFound := (mPath <> '') and FileExists(mPath);
  mBundled := DefaultServerPath;
  Result.BundledServerElsewhere := TAtlasSetupServerSource.BundledElsewhere(mSettings.ServerPath, mPath, mBundled,
    (mBundled <> '') and FileExists(mBundled));
  if Assigned(FHooks.ServerInfo) then
  begin
    Result.Server := FHooks.ServerInfo();
  end;
  Result.PluginVersion := TAtlasPluginVersion.cVersion;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Result.BdsVersion := TAtlasProjectOptionValues.VersionOfRegistryKey(mServices.GetBaseRegistryKey);
  end;
  ReadProjects(Result.Platform, Result.Projects);
  Result.IndexPercent := -1;
  if (Result.Server.Phase = TAtlasServerPhase.Running) and Assigned(FHooks.Indexing) then
  begin
    Result.Indexing := FHooks.Indexing(mPercent);
    Result.IndexPercent := mPercent;
  end;
  if Assigned(FHooks.StatusJson) and (Result.Server.Phase = TAtlasServerPhase.Running) then
  begin
    // Prozent je Projekt live aus $/progress, Stufe und Warten aus dem Status (#2142).
    Result.Status := TAtlasSetupServerStatus.Parse(FHooks.StatusJson()).WithLiveProgress(FHooks.IndexingOf);
  end;
  Result.ErrorInsight := Assigned(FHooks.ErrorInsight) and FHooks.ErrorInsight();
  Result.ErrorInsightRestart := Assigned(FHooks.ErrorInsightChanged) and FHooks.ErrorInsightChanged();
  Result.AtlasProblems := mSettings.Enabled and mSettings.Problems;
  Result.Keys := Keys;
  Result.Overlaps := TAtlasExtensionOverlaps.Find(Modules, OwnDisplays(mSettings));
end;

function TAtlasIdeSetupEnvironment.ChooseServerPath(out APath: string): Boolean;
var
  mDialog: TOpenDialog;
begin
  APath := '';
  mDialog := TOpenDialog.Create(nil);
  try
    if Assigned(FHooks.ChooseTitle) then
    begin
      mDialog.Title := FHooks.ChooseTitle();
    end;
    mDialog.Filter := TAtlasStrings.Text(TAtlasTextId.SettingsServerFilter);
    mDialog.Options := mDialog.Options + [ofFileMustExist];
    if Assigned(FHooks.ServerPath) then
    begin
      mDialog.InitialDir := ExtractFilePath(FHooks.ServerPath());
    end;
    Result := mDialog.Execute;
    if Result then
    begin
      APath := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasIdeSetupEnvironment.SaveServerPath(const APath: string);
var
  mSettings: TAtlasPluginSettings;
begin
  // Wie die Optionsseite: gespeicherte Werte, ohne Sitzungswerte der Schnellschalter.
  mSettings := TAtlasSettings.Stored;
  mSettings.ServerPath := TAtlasSetupServerSource.PathToStore(APath, DefaultServerPath);
  TAtlasSettings.Update(mSettings);
  TAtlasGuard.Log('Einrichtung: Server-Pfad gewählt (#625)'); // german-ok Protokoll
end;

function TAtlasIdeSetupEnvironment.StartServer(ARestart: Boolean): Boolean;
begin
  Result := Assigned(FHooks.StartServer) and FHooks.StartServer(ARestart);
end;

function TAtlasIdeSetupEnvironment.RebuildIndex: Boolean;
begin
  // Abschicken genügt (#874): Auf die Antwort zu warten hielte die IDE an, solange der Server indexiert.
  Result := Assigned(FHooks.ServerCommand) and FHooks.ServerCommand(TAtlasStatusLines.cRebuildIndexCommand);
end;

function TAtlasIdeSetupEnvironment.SetErrorInsight(AEnabled: Boolean): Boolean;
begin
  Result := Assigned(FHooks.SetErrorInsight) and FHooks.SetErrorInsight(AEnabled);
end;

procedure TAtlasIdeSetupEnvironment.OpenKeyConflicts;
var
  mOptions: IOTAEnvironmentOptions140;
  mServices: IOTAServices;
begin
  // Seite „Atlas.Tastenkonflikte“ (#494) unter Tools › Optionen; danach Tasten neu lesen.
  if Supports(BorlandIDEServices, IOTAServices, mServices) and
    Supports(mServices.GetEnvironmentOptions, IOTAEnvironmentOptions140, mOptions) then
  begin
    mOptions.EditOptions('', 'Atlas.' + TAtlasStrings.Text(TAtlasTextId.KeysTitle));
  end;
  ForgetKeys;
end;

const
  /// <summary>Höchstens so lange wartet die IDE auf einen Bericht; die Lücken lesen alle uses-Listen.</summary>
  cReportTimeoutMs = 60000;
  cIndexGapsFileName = 'Atlas-Index-Luecken.md';
  cResolutionFileName = 'Atlas-Aufloesung.md';

/// <summary>Bericht AText als Datei AName im Temp-Ordner schreiben und im Editor öffnen; eine schon offene ältere
/// Fassung wird vorher geschlossen, damit der Editor nicht nach dem Neuladen fragt. Nur im Hauptthread.</summary>
procedure OpenReport(const AText, AName: string);
var
  mFileName: string;
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mContent: TAtlasTextFileContent;
begin
  mFileName := TPath.Combine(TPath.GetTempPath, AName);
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mModule := mModules.FindModule(mFileName);
    if mModule <> nil then
    begin
      mModule.CloseModule(True);
    end;
  end;
  mContent.Text := AText;
  mContent.Encoding := TAtlasTextEncoding.Utf8Bom;
  mContent.CodePage := 0;
  TAtlasTextFile.Save(mFileName, mContent);
  TAtlasIdeNavigation.OpenInIde(mFileName);
  TAtlasGuard.Log(Format('Einrichtung: Bericht %s geöffnet (#2993, #3958)', [AName])); // german-ok Protokoll
end;

/// <summary>Eigene Routine: Die Methodenreferenz fängt nur den Dateinamen AName ein, nicht die Umgebung.</summary>
function ReportDone(const AName: string): TProc<string>;
var
  mName: string;
begin
  mName := AName;
  Result :=
    procedure(AAnswer: string)
    var
      mText: string;
    begin
      mText := TAtlasSetupChecklist.IndexCoverageMarkdown(AAnswer);
      if mText = '' then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Settings,
        procedure
        begin
          OpenReport(mText, mName);
        end);
    end;
end;

function TAtlasIdeSetupEnvironment.ShowIndexGaps: Boolean;
begin
  Result := Assigned(FHooks.RunServerCommand) and FHooks.RunServerCommand(TAtlasSetupChecklist.cIndexCoverageCommand,
    '[]', cReportTimeoutMs, ReportDone(cIndexGapsFileName));
end;

function TAtlasIdeSetupEnvironment.ShowResolution: Boolean;
begin
  Result := Assigned(FHooks.RunServerCommand) and FHooks.RunServerCommand(TAtlasSetupChecklist.cIndexCoverageCommand,
    TAtlasSetupChecklist.cResolutionArguments, cReportTimeoutMs, ReportDone(cResolutionFileName));
end;

end.
