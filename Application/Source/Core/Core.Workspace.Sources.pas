/// <summary>Datenquellen der Übersichten und Analysen aus den Arbeitsbereichen.</summary>
/// <remarks>
/// Host-Rolle Core: Quellen für Metriken (#66), Architektur (#1118), Hotspots (#1354), Code-Abfragen (#1351),
/// Unit-Beziehungen (#593), Weg zwischen Symbolen (#1117) und Begründungen (#1123). Der Umfang Projekt oder
/// Projektgruppe (#648) entscheidet sich hier; Shell.Composition.Sources reicht die Quellen an die Features weiter.
/// </remarks>
unit Core.Workspace.Sources;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Hotspots.Service,
  Atlas.Common.Architecture.Service,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Service,
  Atlas.Common.Query.Requests,
  Atlas.Common.Semantics.Rationale,
  Core.Workspace,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Atlas.Common.Semantics.References,
  Atlas.Common.Architecture.Contract;

type
  TCoreSourcesIndexFunc = reference to function: ISymbolIndex;
  TCoreSourcesActiveProjectFunc = reference to function: string;

  /// <summary>Versionsverwaltung der Hotspots zu ARoot; ohne Arbeitskopie nil und der Grund in AError.</summary>
  TCoreSourcesHotspotVcsProc = reference to procedure(const ARoot: string; const ASettings: TServerSettings;
    out AVcs: IHotspotVcs; out AError: string);

  /// <summary>Einstellungen, Wurzel, Titel und Dateien eines Arbeitsbereichs.</summary>
  TCoreProjectSource = record
    Settings: TServerSettings;
    Root: string;
    /// <summary>Name des Projekts, ohne Projekt der des Ordners.</summary>
    Title: string;
    /// <summary>Dateien des Projekts; leer, wenn nur eine Datei gefragt ist.</summary>
    Files: TArray<string>;
  end;

  /// <summary>Was die Datenquellen von der Komposition brauchen.</summary>
  TCoreSourcesServices = record
    Workspaces: TCoreWorkspaceRegistry;
    Settings: TCoreWorkspaceSettings;
    /// <summary>Symbolindex; entsteht nach den Quellen.</summary>
    Index: TCoreSourcesIndexFunc;
    EnsureUnit: TEnsureUnitFunc;
    ReadText: TReferenceReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>In der IDE aktives Projekt ('' ohne).</summary>
    ActiveProject: TCoreSourcesActiveProjectFunc;
    HotspotVcs: TCoreSourcesHotspotVcsProc;
  end;

  /// <summary>Datenquellen der Übersichten und Analysen je Datei bzw. Projekt.</summary>
  TCoreWorkspaceSources = class
  private
    FServices: TCoreSourcesServices;
    /// <summary>Arbeitsbereich für Metriken: Projekt der Projektdatei, sonst der der Datei bzw. der einzige.
    /// Aufrufer hält die Sperre.</summary>
    function MetricsWorkspaceOf(const AFileName: string): TCoreWorkspace;
    /// <summary>Arbeitsbereich, dessen Projekt AFileName ist (.dproj, .dpr, .dpk). Aufrufer hält die Sperre.
    /// </summary>
    function ProjectWorkspaceOf(const AFileName: string): TCoreWorkspace;
    /// <summary>Arbeitsbereich zu AFileName bzw. der einzige. Aufrufer hält die Sperre.</summary>
    function WorkspaceNear(const AFileName: string): TCoreWorkspace;
    /// <summary>Projektdateien aller Arbeitsbereiche. Aufrufer hält die Sperre.</summary>
    function AllProjectFiles: TArray<string>;
    /// <summary>Code-Abfragen: alle Projekte der Gruppe, Wurzel und Namensräume des gewählten Arbeitsbereichs.
    /// </summary>
    function QuerySourceOf(out ASource: TQuerySource): Boolean;
    /// <summary>Arbeitsbereich der Abfragen: aktiv in der IDE, sonst ausgewählt, sonst der erste. Aufrufer hält
    /// die Sperre.</summary>
    function QueryWorkspace: TCoreWorkspace;
    /// <summary>Einstellungen und Wurzel für Code-Abfragen über AFileName; False ohne Arbeitsbereich.</summary>
    function QuerySettingsFor(const AFileName: string; out ASettings: TServerSettings; out ARoot: string): Boolean;
  public
    /// <summary>Quellen mit den Diensten AServices.</summary>
    constructor Create(const AServices: TCoreSourcesServices);
    /// <summary>Einstellungen, Wurzel und Dateien für die Code-Metriken: Datei, Projekt (.dproj/.dpr/.dpk),
    /// Ordner oder '' (einziger Arbeitsbereich).</summary>
    function MetricsSourceFor(const AFileName: string; AProject: Boolean; out ASource: TCoreProjectSource): Boolean;
    /// <summary>Architekturübersicht: Einstellungen, Wurzel, Titel, Namensräume und Dateien des Projekts
    /// (AScope "project") bzw. aller Projekte (sonst; leer = architecture.scope).</summary>
    function ArchitectureSourceFor(const AFileName, AScope: string; out ARequest: TArchitectureRequest;
      out ASettings: TServerSettings): Boolean;
    /// <summary>Hotspots: Umfang wie die Architekturübersicht mit architecture.scope.</summary>
    function HotspotSourceFor(const AFileName: string; out ARequest: THotspotRequest; out ASettings: TServerSettings;
      out AVcs: IHotspotVcs; out AError: string): Boolean;
    /// <summary>Wurzel und Namensräume des Projekts der Datei, ohne Ausschlüsse der Architektur, damit „Wird
    /// verwendet von“ vollständig bleibt.</summary>
    function UnitRelationsOptionsFor(const AFileName: string): TUsesGraphOptions;
    /// <summary>Einstellungen und Namespaces für den Weg zwischen Symbolen in AFileName; False ohne
    /// Arbeitsbereich.</summary>
    function SymbolPathSourceFor(const AFileName: string; out ASettings: TServerSettings;
      out ANamespaces: TArray<string>): Boolean;
    /// <summary>hints.rationale, Marken, TODO-Marken und ADR-Ordner des Arbeitsbereichs.</summary>
    function RationaleOptionsFor(const AUri: string): TRationaleOptions;
    /// <summary>Quelle der Code-Abfragen als Funktion.</summary>
    function QuerySource: TQuerySourceFunc;
    /// <summary>Einstellungen der Code-Abfragen als Funktion.</summary>
    function QuerySettings: TQueryRequestSettingsFunc;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Architecture.Settings,
  Atlas.Common.Hotspots.Settings;

{ TCoreWorkspaceSources }

constructor TCoreWorkspaceSources.Create(const AServices: TCoreSourcesServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TCoreWorkspaceSources.MetricsSourceFor(const AFileName: string; AProject: Boolean;
  out ASource: TCoreProjectSource): Boolean;
var
  mWorkspace: TCoreWorkspace;
  mProject: TProjectInfo;
begin
  ASource := Default(TCoreProjectSource);
  ASource.Settings := TServerSettings.Default;
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    mWorkspace := MetricsWorkspaceOf(AFileName);
    if mWorkspace = nil then
    begin
      Exit(False);
    end;
    ASource.Settings := mWorkspace.Configuration.Settings;
    ASource.Root := mWorkspace.Root;
    if mWorkspace.State.Project(mProject) then
    begin
      ASource.Title := ChangeFileExt(ExtractFileName(mProject.FileName), '');
    end
    else
    begin
      ASource.Title := mWorkspace.Name;
    end;
    if AProject then
    begin
      ASource.Files := mWorkspace.State.ProjectFiles;
    end;
    Result := True;
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
end;

function TCoreWorkspaceSources.MetricsWorkspaceOf(const AFileName: string): TCoreWorkspace;
begin
  Result := nil;
  // Projektdatei: der Arbeitsbereich dieses Projekts (Projektgruppe, #648).
  if MatchText(ExtractFileExt(AFileName), ['.dproj', '.dpr', '.dpk']) then
  begin
    Result := ProjectWorkspaceOf(AFileName);
  end;
  if (Result = nil) and (AFileName <> '') then
  begin
    Result := FServices.Workspaces.WorkspaceOf(AFileName);
  end;
  Result := TCoreWorkspaces.Choose(Result, FServices.Workspaces.Items);
end;

function TCoreWorkspaceSources.ProjectWorkspaceOf(const AFileName: string): TCoreWorkspace;
var
  mCandidate: TCoreWorkspace;
  mProject: TProjectInfo;
begin
  for mCandidate in FServices.Workspaces.Items do
  begin
    if (mCandidate.State.Project(mProject) and (TPathKeys.Same(mProject.FileName, AFileName) or
      TPathKeys.Same(mProject.MainSource, AFileName) or TPathKeys.Same(ChangeFileExt(mProject.FileName, '.dproj'),
      ChangeFileExt(AFileName, '.dproj')))) or TPathKeys.Same(mCandidate.Setup.ProjectFile, AFileName) then
    begin
      Exit(mCandidate);
    end;
  end;
  Result := nil;
end;

function TCoreWorkspaceSources.WorkspaceNear(const AFileName: string): TCoreWorkspace;
begin
  Result := nil;
  if AFileName <> '' then
  begin
    Result := FServices.Workspaces.WorkspaceOf(AFileName);
  end;
  Result := TCoreWorkspaces.Choose(Result, FServices.Workspaces.Items);
end;

function TCoreWorkspaceSources.ArchitectureSourceFor(const AFileName, AScope: string;
  out ARequest: TArchitectureRequest; out ASettings: TServerSettings): Boolean;
var
  mSource: TCoreProjectSource;
  mWorkspace: TCoreWorkspace;
begin
  ARequest := Default(TArchitectureRequest);
  ASettings := TServerSettings.Default;
  Result := MetricsSourceFor(AFileName, True, mSource);
  if not Result then
  begin
    Exit;
  end;
  ASettings := mSource.Settings;
  ARequest := TArchitectureRequest.FromSettings(ASettings);
  ARequest.Scope := AScope;
  if ARequest.Scope = '' then
  begin
    ARequest.Scope := TArchitectureSettings.From(ASettings).Scope;
  end;
  ARequest.Root := mSource.Root;
  ARequest.Title := mSource.Title;
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    if ARequest.Scope = 'project' then
    begin
      ARequest.Files := mSource.Files;
    end
    else
    begin
      // Projektgruppe (#648): die Dateien aller geladenen Projekte.
      ARequest.Files := AllProjectFiles;
    end;
    ARequest.Namespaces := nil;
    mWorkspace := WorkspaceNear(AFileName);
    if mWorkspace <> nil then
    begin
      ARequest.Namespaces := mWorkspace.State.Namespaces;
    end;
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
  // Zuletzt berechneter Stand je Projekt bzw. Projektgruppe für die Angleichung (#1367).
  ARequest.PreviousFile := TIndexCacheDirectory.ArchitectureFileFor(TIndexCacheDirectory.DefaultRoot,
    ARequest.ScopeKey);
end;

function TCoreWorkspaceSources.AllProjectFiles: TArray<string>;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := nil;
  for mWorkspace in FServices.Workspaces.Items do
  begin
    Result := Result + mWorkspace.State.ProjectFiles;
  end;
end;

function TCoreWorkspaceSources.QueryWorkspace: TCoreWorkspace;
var
  mCandidate: TCoreWorkspace;
  mActive: string;
begin
  // Projektgruppe: Choose liefert nur bei genau einem Arbeitsbereich etwas; sonst hieß es "Kein Projekt
  // geladen". Wurzel, Namensräume und Einstellungen vom in der IDE aktiven Projekt, sonst vom ausgewählten,
  // sonst vom ersten.
  Result := nil;
  mActive := FServices.ActiveProject();
  for mCandidate in FServices.Workspaces.Items do
  begin
    if (mCandidate.State.ProjectFileName <> '') and TPathKeys.Same(mCandidate.State.ProjectFileName, mActive) then
    begin
      Result := mCandidate;
    end;
  end;
  if Result <> nil then
  begin
    Exit;
  end;
  for mCandidate in FServices.Workspaces.Items do
  begin
    if FServices.Workspaces.IsSelected(mCandidate) then
    begin
      Exit(mCandidate);
    end;
  end;
  if FServices.Workspaces.Items.Count > 0 then
  begin
    Result := FServices.Workspaces.Items[0];
  end;
end;

function TCoreWorkspaceSources.QuerySettingsFor(const AFileName: string; out ASettings: TServerSettings;
  out ARoot: string): Boolean;
var
  mSource: TCoreProjectSource;
begin
  Result := MetricsSourceFor(AFileName, False, mSource);
  ASettings := mSource.Settings;
  ARoot := mSource.Root;
end;

function TCoreWorkspaceSources.HotspotSourceFor(const AFileName: string; out ARequest: THotspotRequest;
  out ASettings: TServerSettings; out AVcs: IHotspotVcs; out AError: string): Boolean;
var
  mArchitecture: TArchitectureRequest;
begin
  ARequest := Default(THotspotRequest);
  AVcs := nil;
  AError := '';
  Result := ArchitectureSourceFor(AFileName, '', mArchitecture, ASettings);
  if not Result then
  begin
    Exit;
  end;
  ARequest := THotspotRequest.FromSettings(ASettings);
  ARequest.Title := mArchitecture.Title;
  ARequest.Root := mArchitecture.Root;
  ARequest.Namespaces := mArchitecture.Namespaces;
  ARequest.Files := mArchitecture.Files;
  // Ohne Hotspots kein Prozess; ohne Arbeitskopie meldet die Antwort den Grund statt einer leeren Liste.
  if THotspotSettings.From(ASettings).Enabled then
  begin
    FServices.HotspotVcs(mArchitecture.Root, ASettings, AVcs, AError);
  end;
end;

function TCoreWorkspaceSources.UnitRelationsOptionsFor(const AFileName: string): TUsesGraphOptions;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := TUsesGraphOptions.Default;
  Result.IncludeLibrary := True;
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    mWorkspace := WorkspaceNear(AFileName);
    if mWorkspace <> nil then
    begin
      Result.Root := mWorkspace.Root;
      Result.Namespaces := mWorkspace.State.Namespaces;
    end;
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
end;

function TCoreWorkspaceSources.SymbolPathSourceFor(const AFileName: string; out ASettings: TServerSettings;
  out ANamespaces: TArray<string>): Boolean;
var
  mSource: TCoreProjectSource;
  mWorkspace: TCoreWorkspace;
begin
  ASettings := TServerSettings.Default;
  ANamespaces := nil;
  Result := MetricsSourceFor(AFileName, True, mSource);
  if not Result then
  begin
    Exit;
  end;
  ASettings := mSource.Settings;
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    mWorkspace := WorkspaceNear(AFileName);
    if mWorkspace <> nil then
    begin
      ANamespaces := mWorkspace.State.Namespaces;
    end;
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
end;

function TCoreWorkspaceSources.RationaleOptionsFor(const AUri: string): TRationaleOptions;
var
  mWorkspace: TCoreWorkspace;
begin
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    mWorkspace := FServices.Workspaces.Pick(TDocumentUris.ToPath(AUri));
    // ADR-Ordner relativ zum Arbeitsbereich; ohne Arbeitsbereich nur ein absoluter.
    if mWorkspace = nil then
    begin
      Result := TRationaleOptions.FromSettings(FServices.Settings.Loose, '');
    end
    else
    begin
      Result := TRationaleOptions.FromSettings(mWorkspace.Configuration.Settings, mWorkspace.Root);
    end;
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
end;

function TCoreWorkspaceSources.QuerySource: TQuerySourceFunc;
begin
  Result := QuerySourceOf;
end;

function TCoreWorkspaceSources.QuerySettings: TQueryRequestSettingsFunc;
begin
  Result := QuerySettingsFor;
end;

/// <summary>Eingaben der Abfrage-Datenquelle aus den einzelnen Teilen.</summary>
function QueryInput(const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc; const ARoot: string;
  const AFiles, ANamespaces: TArray<string>; const AReadText: TReferenceReadText;
  const ASourceOf: TPascalSourceFunc): TQueryRequestInput;
begin
  Result.Index := AIndex;
  Result.EnsureUnit := AEnsureUnit;
  Result.Root := ARoot;
  Result.Files := AFiles;
  Result.Namespaces := ANamespaces;
  Result.ReadText := AReadText;
  Result.SourceOf := ASourceOf;
end;

function TCoreWorkspaceSources.QuerySourceOf(out ASource: TQuerySource): Boolean;
var
  mWorkspace, mCandidate: TCoreWorkspace;
  mFiles, mNamespaces: TArray<string>;
  mRoot: string;
  mReferences: TReferenceSettings;
begin
  ASource := Default(TQuerySource);
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    mWorkspace := QueryWorkspace;
    if mWorkspace = nil then
    begin
      Exit(False);
    end;
    mNamespaces := mWorkspace.State.Namespaces;
    // Wurzel für die Spalte "Datei": gemeinsamer Ordner aller Projekte der Gruppe (bei Atlas der Stamm des
    // Repositorys). Mit der Wurzel des aktiven Projekts stand für jede Unit der anderen Projekte der volle Pfad da.
    mRoot := mWorkspace.Root;
    for mCandidate in FServices.Workspaces.Items do
    begin
      mRoot := TProjectPaths.CommonFolder(mRoot, mCandidate.Root);
    end;
    mReferences := TReferenceSettings.From(mWorkspace.Configuration.Settings);
    // Projektgruppe (#648): die Dateien aller geladenen Projekte.
    mFiles := AllProjectFiles;
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
  ASource := TQueryRequests.Source(QueryInput(FServices.Index(), FServices.EnsureUnit, mRoot, mFiles, mNamespaces,
    FServices.ReadText, FServices.SourceOf), mReferences);
  Result := True;
end;

end.
