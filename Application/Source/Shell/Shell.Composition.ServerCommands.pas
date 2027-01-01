/// <summary>Befehle am Server selbst: Status, Prozesse, Einstellungen, Kompilieren, Index und Projektdateien.</summary>
/// <remarks>
/// Host-Rolle Shell: meldet die Befehle am Server selbst an und verdrahtet sie mit den Arbeitsbereichen; die Abläufe
/// stehen in Core.Commands.Server. Status (#28) und Prozesse (#62), Prüfung und Katalog der
/// Einstellungen (#227), Formulare umwandeln, Kompilieren (#261), Index neu aufbauen (#49) oder löschen (#492),
/// übersprungene Datei erneut versuchen (#1355), alles neu prüfen (#1231), Build und Projekt wählen (#46). Die
/// Komposition reicht Arbeitsbereiche, Compiler, Projektwahl und Logger als Dienste herein.</remarks>
unit Shell.Composition.ServerCommands;

interface

uses
  Editing.Adapters.ObsoleteBranches,
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands,
  Lsp.Adapters.Processes,
  Lsp.Adapters.MentionNames,
  Lsp.Adapters.ConditionalOverview,
  Adapters.Lsp.Sbom,
  Core.Commands.Server,
  Core.Workspace,
  Core.Workspace.Visits,
  Atlas.Common.Documents.Contract;

type
  TShellServerTextFunc = reference to function: string;
  TShellServerReadTextFunc = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Was die Befehle am Server von der Komposition brauchen.</summary>
  TShellServerCommandServices = record
    /// <summary>Dienste der Abläufe in Core; Arbeitsbereiche, aktives Projekt und Logger gelten für alle Befehle.
    /// </summary>
    Core: TCoreServerCommandServices;
    /// <summary>Globale Benutzerdatei der Einstellungen ('' ohne).</summary>
    GlobalSettingsFile: TShellServerTextFunc;
    /// <summary>Ruft den Besucher mit allen Arbeitsbereichen auf; die Sperre hält, bis er fertig ist. Für kurze Zugriffe
    /// aus nebenläufigen Befehlen: Hinter Workspaces kann ein Arbeitsbereich schon freigegeben sein.</summary>
    VisitWorkspaces: TCoreVisitWorkspacesProc;
    /// <summary>Wie VisitWorkspaces ohne die Sperre, für Zugriffe auf Dateien und Prozesse: Bis der Besucher fertig
    /// ist, wird kein Arbeitsbereich freigegeben.</summary>
    VisitHeldWorkspaces: TCoreVisitWorkspacesProc;
    /// <summary>Einstellungen des geladenen Projekts für die Stückliste (#3617).</summary>
    ProjectSettings: TLspSbomSettingsFunc;
    /// <summary>Quelltext einer Datei: offener Puffer des Servers, sonst die Platte.</summary>
    ReadText: TShellServerReadTextFunc;
    /// <summary>Vorgabe-Kodierungen je Ordner (#121); nil = UTF-8.</summary>
    Encodings: IFolderEncodings;
  end;

  /// <summary>Befehle am Server selbst.</summary>
  TShellServerCommands = class
  private
    FServices: TShellServerCommandServices;
    /// <summary>Abläufe hinter Status, Bau, Index und Projektwahl.</summary>
    FServerCommands: TCoreServerCommands;
    /// <summary>Reine Lesebefehle zu Projekten, Einstellungen, Stückliste und Prozessen.</summary>
    FReadFeatures: TArray<IServerCommandFeature>;
    /// <summary>Erzeugt die Befehle zu den Projektdateien; sie lesen von der Platte, ein Projekt muss nicht geladen
    /// sein.</summary>
    function FileFeatures: TArray<IServerCommandFeature>;
    /// <summary>Erzeugt die Befehle zu den geladenen Projekten, den Einstellungen und den Prozessen.</summary>
    function WorkspaceFeatures: TArray<IServerCommandFeature>;
    /// <summary>Quellen der bedingten Symbole (#572) zum Stand der Anfrage.</summary>
    function ConditionalSources: TLspConditionalSources;
    /// <summary>Index und Arbeitsbereiche für Namen aus Issue-Texten (#2139); unter der Sperre gelesen.</summary>
    procedure ReadMentionSource(out AIndex: ISymbolIndex; out AWorkspaces: TArray<TLspMentionWorkspace>);
    /// <summary>Regelkatalog in ALanguage; experimentelle Regeln (#834) markiert die Einstellungsseite (#909) aus
    /// "profiles" (#145).</summary>
    function SettingsCatalog(const ALanguage: string): TJSONObject;
    /// <summary>Befehl veraltete Versionszweige des Projekts (#574).</summary>
    function NewObsoleteBranches: IServerCommandFeature;
    /// <summary>Quellen dieses Befehls zum Zeitpunkt des Aufrufs.</summary>
    function ObsoleteBranchesSources: TObsoleteBranchesSources;
    /// <summary>Symbole von außen für das Projekt AProject; ohne geladenes Projekt keine.</summary>
    function ExternalConditionalsOf(const AProject: string): TArray<string>;
    /// <summary>Einstellungen des Arbeitsbereichs, der AProject geladen hat; sonst die Vorgaben.</summary>
    function SettingsOf(const AProject: string): TServerSettings;
    /// <summary>Unit-Suche und Index des Projekts AProject; False, wenn es nicht geladen ist.</summary>
    function UnitSourcesOf(const AProject: string; out ALookup: IUnitLookup; out AIndex: ISymbolIndex): Boolean;
    /// <summary>Arbeitsbereiche mit Index-Cache und den Prozessen daran (#62).</summary>
    function CollectProcesses: TArray<TLspProcessWorkspace>;
  public
    /// <summary>Befehle am Server mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellServerCommandServices);
    /// <summary>Wartet auf eine laufende Rechnung der Komponenten.</summary>
    destructor Destroy; override;
    /// <summary>Reine Lesebefehle, nebenläufig (#874): Status, Prozesse, Prüfung und Katalog der Einstellungen.
    /// </summary>
    procedure RegisterReadCommands(ACommands: TLspCommands);
    /// <summary>Befehle, die etwas anstoßen: Kompilieren, Index, Neuprüfen, Build und Projekt wählen.</summary>
    procedure RegisterActionCommands(ACommands: TLspCommands);
    /// <summary>Formulare in Text umwandeln (Logik in Core.Commands.Build).</summary>
    procedure RegisterConvertCommand(ACommands: TLspCommands);
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Index.Cache,
  Atlas.Common.Projects.GroupOrder,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.DcuCheck,
  Atlas.Common.JsonRpc.ServerStatus,
  Lsp.Adapters.SettingsCommands,
  Lsp.Adapters.ProjectChanges,
  Lsp.Adapters.GroupOrder,
  Lsp.Adapters.DcuCheck,
  Core.DcuFiles,
  Lsp.Adapters.SbomDetails,
  Shell.Composition.Platform,
  Lsp.Adapters.ProjectOptionSearch,
  Lsp.Adapters.UnitSources,
  Lsp.Adapters.VersionCompare,
  Core.Linter.Files,
  Shell.Composition.Rules,
  Lsp.Adapters.PullDiagnostics,
  Lsp.Adapters.ProjectOptions,
  Lsp.Adapters.Sbom,
  Lsp.Contract.Projects,
  Lsp.Contract,
  Framework.Server,
  Atlas.Common.Projects.Conditionals.Settings,
  Core.Bootstrap;

/// <summary>Liest Projektdateien und Quelltexte von der Platte.</summary>
function DiskReader(const AEncodings: IFileEncodings): TLspProjectTextReader;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AEncodings, AText);
    end;
end;

function GroupReader(const AEncodings: IFileEncodings): TGroupReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AEncodings, AText);
    end;
end;

function DcuFeature: IServerCommandFeature;
var
  mList: TDcuListFolder;
  mHeader: TDcuReadHeader;
begin
  // Anonyme Methoden: FPC stürzt ab, wenn eine Methode direkt an eine Methodenreferenz übergeben wird.
  mList :=
    function(const AFolder: string): TArray<TDcuListing>
    begin
      Result := TCoreDcuFiles.ListFolder(AFolder);
    end;
  mHeader :=
    function(const AFileName: string; ACount: Integer): TBytes
    begin
      Result := TCoreDcuFiles.ReadHeader(AFileName, ACount);
    end;
  Result := TLspDcuCheck.Create(mList, mHeader);
end;

{ TShellServerCommands }

constructor TShellServerCommands.Create(const AServices: TShellServerCommandServices);
begin
  inherited Create;
  FServices := AServices;
  FServerCommands := TCoreServerCommands.Create(AServices.Core);
  FReadFeatures := FileFeatures + WorkspaceFeatures + [NewObsoleteBranches()];
end;

destructor TShellServerCommands.Destroy;
begin
  FReadFeatures := nil;
  FreeAndNil(FServerCommands);
  inherited Destroy;
end;

function TShellServerCommands.FileFeatures: TArray<IServerCommandFeature>;
begin
  Result := TArray<IServerCommandFeature>.Create(
    // Optionen der Projektdateien nebeneinander (#525), Änderungen zwischen zwei Ständen (#561), Suche (#792).
    TLspProjectOptions.Create(DiskReader(FServices.Encodings)),
    TLspProjectChanges.Create(DiskReader(FServices.Encodings)),
    TLspProjectOptionSearch.Create(DiskReader(FServices.Encodings)),
    // Kompilierreihenfolge der Projektgruppe (#557); geschrieben wird im Plugin.
    TLspGroupOrder.Create(GroupReader(FServices.Encodings)),
    // Veraltete, doppelte und fremde .dcu im Suchpfad (#552).
    DcuFeature,
    // Stückliste (#3617) und Fenster „Atlas Components“ (#3618); die Einstellungen kommen vom geladenen Projekt.
    TLspSbom.Create(TLspSbomAdapter.Runner(FServices.ProjectSettings,
      TShellPlatformAdapters.SbomSession(FServices.Encodings)),
      DiskReader(FServices.Encodings)),
    TLspSbomDetails.Create,
    // Zwei Fassungen eines Formulars (#2583) und einer Unit (#3954).
    TLspVersionCompare.Create);
end;

function TShellServerCommands.WorkspaceFeatures: TArray<IServerCommandFeature>;
begin
  Result := TArray<IServerCommandFeature>.Create(
    // Prozesse am selben Index-Cache (#62): Sperre, Stand, Prozesse und Ereignisse.
    TLspProcesses.Create(CollectProcesses, TServerPlatform.CurrentProcessId, FServices.Core.Logger),
    // Einstellungsdialog des Plugins (#227): Prüfung mit dem Parser des Servers und Regelkatalog.
    TLspSettingsCommands.Create(SettingsCatalog),
    // Suchpfad-Doktor (#2624), Namen aus Issue-Texten (#2139), bedingte Symbole (#572).
    TLspUnitSources.Create(UnitSourcesOf),
    TLspMentionNames.Create(ReadMentionSource),
    TLspConditionalOverview.Create(ConditionalSources));
end;

function TShellServerCommands.SettingsCatalog(const ALanguage: string): TJSONObject;
begin
  Result := TShellRules.Catalog.SettingsJson(ALanguage, FServices.GlobalSettingsFile());
end;

function TShellServerCommands.UnitSourcesOf(const AProject: string; out ALookup: IUnitLookup;
  out AIndex: ISymbolIndex): Boolean;
var
  mProject: string;
  mLookup: IUnitLookup;
  mIndex: ISymbolIndex;
begin
  mLookup := nil;
  mIndex := nil;
  mProject := AProject;
  if mProject = '' then
  begin
    mProject := FServices.Core.ActiveProject();
  end;
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
    begin
      for mWorkspace in AWorkspaces do
      begin
        if (mWorkspace.State.ProjectFileName <> '') and
          ((mProject = '') or TProjectPaths.Same(mWorkspace.State.ProjectFileName, mProject)) then
        begin
          mLookup := mWorkspace.State.UnitLookup;
          mIndex := mWorkspace.Index;
          Break;
        end;
      end;
    end);
  ALookup := mLookup;
  AIndex := mIndex;
  Result := ALookup <> nil;
end;

procedure TShellServerCommands.ReadMentionSource(out AIndex: ISymbolIndex;
  out AWorkspaces: TArray<TLspMentionWorkspace>);
var
  mIndex: ISymbolIndex;
  mItems: TArray<TLspMentionWorkspace>;
begin
  mIndex := nil;
  mItems := nil;
  // Unter der Sperre: Der Befehl läuft nebenläufig, die Nachrichtenschleife kann derweil einen Arbeitsbereich entfernen.
  // Der Index lebt danach über seine Referenz weiter.
  FServices.VisitWorkspaces(
    procedure(const AVisited: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
      mItem: TLspMentionWorkspace;
      mReason: string;
    begin
      for mWorkspace in AVisited do
      begin
        // Erst Indexed, dann Ready: Wird das Projekt dazwischen geladen, gilt die Antwort als unvollständig.
        mItem.Indexed := not mWorkspace.State.WithoutProject;
        mItem.Ready := mWorkspace.RuleReady(mReason);
        mItem.Project := mWorkspace.State.ProjectFileName;
        mItem.Files := mWorkspace.State.OwnFiles;
        mItems := mItems + [mItem];
        // Alle Arbeitsbereiche teilen sich einen Index.
        mIndex := mWorkspace.Index;
      end;
    end);
  AIndex := mIndex;
  AWorkspaces := mItems;
end;

function TShellServerCommands.SettingsOf(const AProject: string): TServerSettings;
var
  mProject: string;
  mSettings: TServerSettings;
begin
  // Die Einstellungen des Arbeitsbereichs, der das Projekt geladen hat; sonst die Vorgaben.
  mSettings := TServerSettings.Default;
  // const-Parameter lassen sich nicht einfangen.
  mProject := AProject;
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
    begin
      for mWorkspace in AWorkspaces do
      begin
        if (mWorkspace.State.ProjectFileName <> '') and
          TProjectPaths.Same(mWorkspace.State.ProjectFileName, mProject) then
        begin
          mSettings := mWorkspace.Configuration.Settings;
          Break;
        end;
      end;
    end);
  Result := mSettings;
end;

function TShellServerCommands.ExternalConditionalsOf(const AProject: string): TArray<string>;
begin
  // Ohne geladenes Projekt gibt es keine Symbole von außen.
  Result := TConditionalSettings.From(SettingsOf(AProject)).External;
end;

function TShellServerCommands.NewObsoleteBranches: IServerCommandFeature;
begin
  Result := TObsoleteBranchesProtocol.Create(
    function: TObsoleteBranchesSources
    begin
      Result := ObsoleteBranchesSources();
    end);
end;

function TShellServerCommands.ObsoleteBranchesSources: TObsoleteBranchesSources;
begin
  // Veraltete Versionszweige des Projekts (#574): gelesen wird über die offenen Puffer, sonst von der Platte.
  Result := Default(TObsoleteBranchesSources);
  Result.DefaultProject := FServices.Core.ActiveProject();
  Result.Minimum :=
    function(const AProject: string): string
    begin
      Result := SettingsOf(AProject).SupportedMinimum;
    end;
  Result.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := FServices.ReadText(AFileName, AText);
    end;
end;

function TShellServerCommands.ConditionalSources: TLspConditionalSources;
begin
  // Gelesen wird von der Platte, ein Projekt muss nicht geladen sein.
  Result := Default(TLspConditionalSources);
  Result.DefaultProject := FServices.Core.ActiveProject();
  Result.External := ExternalConditionalsOf;
  Result.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
  Result.ReadText := TCoreBootstrap.SourceReader(FServices.Encodings);
end;

/// <summary>Prozesse am Index-Cache von AWorkspace; False ohne Cache.</summary>
function ProcessesOf(AWorkspace: TCoreWorkspace; out AItem: TLspProcessWorkspace): Boolean;
var
  mStatus: TWorkspaceStatus;
begin
  AItem := Default(TLspProcessWorkspace);
  Result := AWorkspace.Cache.Processes(AItem.CacheFile, AItem.Processes);
  if not Result then
  begin
    Exit;
  end;
  mStatus := AWorkspace.IndexStatus;
  AItem.Name := AWorkspace.Name;
  AItem.Project := mStatus.Project;
  AItem.FormatVersion := TIndexCache.cFormatVersion;
  AItem.Units := mStatus.Parsed + mStatus.FromCache;
  if TFile.Exists(AItem.CacheFile) then
  begin
    AItem.Saved := TFile.GetLastWriteTime(AItem.CacheFile);
  end;
end;

function TShellServerCommands.CollectProcesses: TArray<TLspProcessWorkspace>;
var
  mItems: TArray<TLspProcessWorkspace>;
begin
  mItems := nil;
  FServices.VisitHeldWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
      mItem: TLspProcessWorkspace;
    begin
      for mWorkspace in AWorkspaces do
      begin
        if ProcessesOf(mWorkspace, mItem) then
        begin
          mItems := mItems + [mItem];
        end;
      end;
    end);
  Result := mItems;
end;

procedure TShellServerCommands.RegisterReadCommands(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
begin
  // Sie warten so nicht hinter einem Neuladen, während das Plugin auf die Antwort wartet.
  // Status (#28); Argument optional {"anonymize": true} (#1356, Fenster „Atlas-Server“ und Diagnosepaket).
  FServerCommands.RegisterStatusCommand(ACommands);
  for mFeature in FReadFeatures do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
end;

procedure TShellServerCommands.RegisterActionCommands(ACommands: TLspCommands);
begin
  FServerCommands.RegisterActionCommands(ACommands, TLspPullDiagnostics.cRecheckCommand);
end;

procedure TShellServerCommands.RegisterConvertCommand(ACommands: TLspCommands);
begin
  FServerCommands.RegisterConvertCommand(ACommands, TLspFormCommand.cConvertBinary);
end;

end.
