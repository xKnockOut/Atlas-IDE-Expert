/// <summary>Kern der Komposition: Arbeitsbereiche, Einstellungen, Ordner, Regelkontext, Quellen und
/// Direktiven.</summary>
/// <remarks>
/// Kern der Komposition: Arbeitsbereiche, Einstellungen, atlas.json, Ordner, Regelkontext, Quellen, Direktiven und
/// Vorgaben je Datei. Die Bereiche der Komposition bekommen den Kern statt einzelner Felder.</remarks>
unit Shell.Composition.Core;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Framework.Server,
  Core.ProjectFindings,
  Core.ProjectFindings.Sources,
  Core.Workspace,
  Lsp.Contract.Editor,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Shell.Composition.Configuration,
  Core.Workspace.Folders,
  Adapters.Checks.ProjectFindings,
  Adapters.Rules.CheckContext,
  Core.Workspace.Sources,
  Shell.Composition.Sources,
  Shell.Composition.Directives,
  Shell.Composition.FileOptions,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Projects.Contract.Group,
  Rules.Contract.CheckContext;

type
  TShellUsesGraphFunc = reference to function: TUsesGraphService;

  /// <summary>Was der Kern von der Komposition braucht. Die Funktionen fragen erst beim Aufruf; was sie liefern,
  /// entsteht nach dem Kern.</summary>
  TShellCoreServices = record
    Logger: ILogger;
    Transport: IJsonRpcTransport;
    Documents: IDocumentStore;
    /// <summary>Vorgabe-Kodierungen je Ordner (#121), in die die Arbeitsbereiche ihre eintragen; nil = UTF-8.</summary>
    Encodings: IFolderEncodings;
    Index: TCoreFoldersIndexFunc;
    UsesGraph: TShellUsesGraphFunc;
    Queries: TRuleContextQueriesFunc;
    /// <summary>Gewähltes Projekt einer Projektgruppe (#648).</summary>
    SelectedProject: TCoreRegistrySelectedFunc;
    /// <summary>Aktives Projekt der IDE.</summary>
    ActiveProject: TCoreRegistryActiveFunc;
    IdeProject: TCoreFoldersIdeProjectFunc;
    /// <summary>Typen der laufenden IDE (atlas/ideTypes).</summary>
    IdeTypes: TCoreFoldersIdeTypesFunc;
    /// <summary>Kurztext zu den Typen der IDE; ändert sich mit ihnen.</summary>
    IdeTypesKey: TProjectFindingsText;
    /// <summary>Text einer Ersatz-Unit der IDE ("atlas-ide:…"); False für andere Pfade.</summary>
    IdeText: TCoreFoldersReadText;
    Selection: TCoreFoldersSelectionFunc;
    Anonymizer: TCoreFoldersAnonymizerFunc;
    ClientName: TCoreFoldersTextFunc;
    ProjectLoaded: TProc;
    IndexStageDone: TProc<Boolean>;
    IndexEvent: TProc<string>;
    SettingsChanged: TProc<TServerSettings>;
    /// <summary>Beobachtete Dateien geändert; im Thread der Nachrichtenschleife verarbeiten.</summary>
    FilesChanged: TFileWatcherChanged;
    /// <summary>Arbeit hinter den eingegangenen Nachrichten in die Nachrichtenschleife (Projekte einer Gruppe).
    /// </summary>
    RunLater: TCoreFoldersRunLater;
  end;

  /// <summary>Hält die Arbeitsbereiche und alles, was je Datei aus ihnen folgt.</summary>
  TShellCore = class
  private
    FServices: TShellCoreServices;
    FWorkspaces: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FConfiguration: TShellConfiguration;
    FFolders: TCoreWorkspaceFolders;
    FFindings: IProjectFindingsCache;
    FRuleContext: IRuleContextSource;
    FSources: TShellSources;
    FDirectives: TShellDirectives;
    FFileOptions: TShellFileOptions;
    /// <summary>Dienste für die Liste der Arbeitsbereiche.</summary>
    function RegistryServices: TCoreWorkspaceRegistryServices;
    /// <summary>Dienste für die Einstellungsdateien.</summary>
    function ConfigurationServices: TShellConfigurationServices;
    /// <summary>Dienste für die Ordner.</summary>
    function FoldersServices: TCoreFoldersServices;
    /// <summary>Dateien der Projekte AProjects für Regeln über die Gruppe (#1102).</summary>
    function ProjectFilesOf(const AProjects: TArray<TGroupProject>;
      const AComplete: TProjectGroupComplete): IProjectGroupFiles;
    /// <summary>Dienste für das Umfeld der Prüfregeln.</summary>
    function RuleContextServices: TRuleContextServices;
    /// <summary>Dienste für den Befund-Cache der Projektprüfung.</summary>
    function FindingsServices: TCoreProjectFindingsServices;
    /// <summary>Dienste für die Quellen.</summary>
    function SourcesServices: TCoreSourcesServices;
    /// <summary>Noch nicht gesehene Projektdateien von AWorkspace, mit excludeTests ohne Testunits.</summary>
    function FilesOf(AWorkspace: TCoreWorkspace; ASeen: TDictionary<string, Boolean>): TArray<string>;
    /// <summary>Hat die Unit laut Index ein Test-Framework im uses?</summary>
    function IsIndexedTestUnit(const AFileName: string): Boolean;
  public
    /// <summary>Kern mit den Diensten AServices; legt alle Teile an.</summary>
    constructor Create(const AServices: TShellCoreServices);
    /// <summary>Gibt Vorgaben, Regelkontext, Einstellungen, Arbeitsbereiche, Ordner und atlas.json frei; vorher
    /// FreeWorkspaces.</summary>
    destructor Destroy; override;
    /// <summary>Quelle von AFileName aus den Projekten von ACore; ohne ACore (noch nicht angelegt oder schon
    /// freigegeben) die Vordefinitionen.</summary>
    class function SourceIn(ACore: TShellCore; const AFileName: string): TPascalSource; static;
    /// <summary>atlas.json am Verteiler.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Beenden: Index-Threads aller Ordner anhalten.</summary>
    procedure StopIndexThreads;
    /// <summary>Beenden: gibt die Ordner frei, solange Index und Syntaxprüfung noch leben.</summary>
    procedure FreeWorkspaces;
    /// <summary>Text einer Datei; geöffnete Dokumente haben Vorrang vor der Platte.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Ist AFileName im Editor geöffnet (im Dokumentspeicher)?</summary>
    function IsOpen(const AFileName: string): Boolean;
    /// <summary>Projektdateien aller Ordner und geöffnete Dateien außerhalb der Projekte.</summary>
    function ProjectFiles: TArray<string>;
    /// <summary>Dateien der Projektprüfung: ProjectFiles ohne Testunits, wenn excludeTests gilt.</summary>
    function CheckFiles: TArray<string>;
    /// <summary>Einstellungen je Datei als Rückruf für das Feature Lsp, das seine Abschnitte selbst liest.</summary>
    function LspSettings: TLspSettingsFunc;
    /// <summary>Liste der Arbeitsbereiche.</summary>
    property Workspaces: TCoreWorkspaceRegistry read FWorkspaces;
    /// <summary>Einstellungen je Datei und Arbeitsbereich.</summary>
    property Settings: TCoreWorkspaceSettings read FSettings;
    /// <summary>Einstellungsdateien.</summary>
    property Configuration: TShellConfiguration read FConfiguration;
    /// <summary>Ordner und Projekte der Arbeitsbereiche.</summary>
    property Folders: TCoreWorkspaceFolders read FFolders;
    /// <summary>Befund-Cache der Projektprüfung (#3957).</summary>
    property Findings: IProjectFindingsCache read FFindings;
    /// <summary>Kontext der Prüfregeln.</summary>
    property RuleContext: IRuleContextSource read FRuleContext;
    /// <summary>Quellen für Prüfung, Metriken und Abfragen.</summary>
    property Sources: TShellSources read FSources;
    /// <summary>Direktiven je Datei.</summary>
    property Directives: TShellDirectives read FDirectives;
    /// <summary>Vorgaben je Datei.</summary>
    property FileOptions: TShellFileOptions read FFileOptions;
  end;

implementation

uses
  Shell.Composition.ProjectFindings,
  Atlas.Text.PathKeys,
  Atlas.Common.Findings.Providers.Memo,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Index.Contract,
  Core.Bootstrap,
  Atlas.Common.Checks.Contract.Refactorings,
  Shell.Composition.CheckRefactorings,
  Shell.Composition.Platform,
  Shell.Composition.Rules,
  Rules.Contract,
  Atlas.Common.Architecture.Adapters.GroupFiles;

/// <summary>Meldungen der Eigenschaftsregeln (#309) aus dem Regelkatalog für neue Arbeitsbereiche.</summary>
function RuleIssuesFunc: TCoreFoldersRuleIssuesFunc;
begin
  Result :=
    function(const ASettings: TServerSettings; const AIndex: ISymbolIndex;
      const AReadBytes: TCoreFoldersReadBytes): TArray<TConfigurationIssue>
    var
      mReader: TRuleFileReader;
    begin
      // Eigene Variable: Gleich gebaute Methodenreferenzen zweier Units sind unter Delphi 12 verschiedene Typen.
      mReader :=
        function(const AFileName: string; out AData: TBytes): Boolean
        begin
          Result := AReadBytes(AFileName, AData);
        end;
      Result := TShellRules.Settings.DfmPropertyIssues(TShellRules.Settings.DfmPropertyRules(ASettings), AIndex,
        mReader);
    end;
end;

{ TShellCore }

constructor TShellCore.Create(const AServices: TShellCoreServices);
begin
  inherited Create;
  FServices := AServices;
  FWorkspaces := TCoreWorkspaceRegistry.Create(RegistryServices);
  FSettings := TCoreWorkspaceSettings.Create(FWorkspaces,
    function(const AUri: string): string
    begin
      Result := FFileOptions.LanguageLevelFor(AUri);
    end);
  FConfiguration := TShellConfiguration.Create(ConfigurationServices);
  FDirectives := TShellDirectives.Create(FWorkspaces, FServices.Index);
  FFolders := TCoreWorkspaceFolders.Create(FoldersServices);
  FFindings := TShellProjectFindings.NewStore(FindingsServices);
  FRuleContext := TRuleContextSource.Create(RuleContextServices);
  FSources := TShellSources.Create(SourcesServices, FServices.Encodings);
  FFileOptions := TShellFileOptions.Create(FWorkspaces, FSettings);
end;

destructor TShellCore.Destroy;
begin
  FreeAndNil(FFileOptions);
  FreeAndNil(FDirectives);
  FreeAndNil(FSources);
  FRuleContext := nil;
  FFindings := nil;
  FreeAndNil(FSettings);
  FreeAndNil(FWorkspaces);
  // Nach den Ordnern: Ihre Index-Threads sind beendet und abgemeldet.
  FreeAndNil(FFolders);
  FreeAndNil(FConfiguration);
  FServices := Default(TShellCoreServices);
  inherited Destroy;
end;

function TShellCore.RegistryServices: TCoreWorkspaceRegistryServices;
begin
  Result := Default(TCoreWorkspaceRegistryServices);
  Result.Logger := FServices.Logger;
  Result.SelectedProject := FServices.SelectedProject;
  Result.ActiveProject := FServices.ActiveProject;
  Result.ReadText := ReadText;
  Result.Encodings := FServices.Encodings;
end;

function TShellCore.ConfigurationServices: TShellConfigurationServices;
begin
  Result := Default(TShellConfigurationServices);
  Result.Logger := FServices.Logger;
  Result.Workspaces := FWorkspaces;
  Result.Settings := FSettings;
  Result.Documents := FServices.Documents;
  Result.Transport := FServices.Transport;
  Result.FilesChanged := FServices.FilesChanged;
end;

function TShellCore.FoldersServices: TCoreFoldersServices;
begin
  Result := Default(TCoreFoldersServices);
  Result.Logger := FServices.Logger;
  Result.Transport := FServices.Transport;
  Result.Documents := FServices.Documents;
  Result.Workspaces := FWorkspaces;
  Result.Settings := FSettings;
  Result.UpdateWatchedFiles :=
    procedure
    begin
      FConfiguration.UpdateWatchedFiles;
    end;
  Result.Factories := TShellPlatformAdapters.WorkspaceFactories(FServices.Encodings);
  Result.Refactorings :=
    function: TCheckRefactorings
    begin
      Result := TShellCheckRefactorings.Create;
    end;
  Result.HasRules :=
    function(const ASettings: TServerSettings): Boolean
    begin
      Result := Length(TShellRules.Settings.DfmPropertyRules(ASettings)) > 0;
    end;
  Result.RuleIssues := RuleIssuesFunc();
  Result.Index := FServices.Index;
  Result.IdeProject := FServices.IdeProject;
  Result.IdeTypes := FServices.IdeTypes;
  Result.Selection := FServices.Selection;
  Result.Anonymizer := FServices.Anonymizer;
  Result.ClientName := FServices.ClientName;
  Result.ReadText := ReadText;
  Result.ProjectLoaded := FServices.ProjectLoaded;
  Result.IndexStageDone := FServices.IndexStageDone;
  Result.IndexEvent := FServices.IndexEvent;
  Result.SettingsChanged := FServices.SettingsChanged;
  Result.RunLater := FServices.RunLater;
end;

function TShellCore.ProjectFilesOf(const AProjects: TArray<TGroupProject>;
  const AComplete: TProjectGroupComplete): IProjectGroupFiles;
begin
  Result := TProjectGroupFiles.Create(AProjects, FServices.Index(), ReadText, AComplete, FServices.UsesGraph());
end;

function TShellCore.RuleContextServices: TRuleContextServices;
begin
  Result := Default(TRuleContextServices);
  Result.Logger := FServices.Logger;
  Result.Workspaces := FWorkspaces;
  Result.Settings := FSettings;
  Result.Rules.Selection := TShellRules.Selection;
  Result.Rules.Settings := TShellRules.Settings;
  Result.Rules.FolderFiles := TShellRules.FolderFiles;
  Result.Refactorings := TShellCheckRefactorings.Create;
  Result.Index :=
    function: ISymbolIndex
    begin
      Result := FServices.Index();
    end;
  Result.ProjectFiles := ProjectFilesOf;
  Result.Queries := FServices.Queries;
  Result.EnsureUnit := FFolders.EnsureUnitFunc();
  Result.ReadText := ReadText;
  Result.SourceOf := FDirectives.Sources();
  Result.IsOpen := IsOpen;
  Result.Memo := TRuleFindingsMemo.CreateForOpenFiles(IsOpen);
  Result.Findings := FFindings;
end;

function TShellCore.FindingsServices: TCoreProjectFindingsServices;
begin
  Result := Default(TCoreProjectFindingsServices);
  Result.Logger := FServices.Logger;
  Result.Source := TCoreProjectFindingsSource.OfRegistry(FWorkspaces);
  Result.Index :=
    function: ISymbolIndex
    begin
      Result := FServices.Index();
    end;
  Result.IdeTypesKey := FServices.IdeTypesKey;
  Result.ReadText := ReadText;
end;

function TShellCore.SourcesServices: TCoreSourcesServices;
begin
  Result := Default(TCoreSourcesServices);
  Result.Workspaces := FWorkspaces;
  Result.Settings := FSettings;
  Result.Index :=
    function: ISymbolIndex
    begin
      Result := FServices.Index();
    end;
  Result.EnsureUnit := FFolders.EnsureUnitFunc();
  Result.ReadText := ReadText;
  Result.SourceOf := FDirectives.Sources();
  Result.ActiveProject :=
    function: string
    begin
      Result := FServices.ActiveProject();
    end;
end;

function TShellCore.FilesOf(AWorkspace: TCoreWorkspace;
  ASeen: TDictionary<string, Boolean>): TArray<string>;
var
  mFileName: string;
begin
  Result := nil;
  for mFileName in AWorkspace.State.ProjectFiles do
  begin
    if ASeen.ContainsKey(TPathKeys.KeyOf(mFileName)) then
    begin
      Continue;
    end;
    ASeen.Add(TPathKeys.KeyOf(mFileName), True);
    if not (AWorkspace.Configuration.Settings.ExcludeTests and IsIndexedTestUnit(mFileName)) then
    begin
      Result := Result + [mFileName];
    end;
  end;
end;

function TShellCore.IsIndexedTestUnit(const AFileName: string): Boolean;
var
  mIndexed: TUnitIndex;
  mIndex: ISymbolIndex;
begin
  mIndex := FServices.Index();
  Result := (mIndex <> nil) and mIndex.FindFile(AFileName, mIndexed) and
    TPascalUses.UsesTestFramework(mIndexed.InterfaceUses + mIndexed.ImplementationUses);
end;

class function TShellCore.SourceIn(ACore: TShellCore; const AFileName: string): TPascalSource;
begin
  if ACore = nil then
  begin
    Exit(TPascalSource.Create(AFileName, nil, nil));
  end;
  Result := ACore.Directives.PascalSourceOf(AFileName);
end;

procedure TShellCore.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FConfiguration.Attach(ADispatcher);
end;

procedure TShellCore.StopIndexThreads;
var
  mWorkspace: TCoreWorkspace;
begin
  for mWorkspace in FWorkspaces.Items do
  begin
    mWorkspace.Stop;
  end;
end;

procedure TShellCore.FreeWorkspaces;
begin
  FWorkspaces.FreeWorkspaces;
end;

function TShellCore.IsOpen(const AFileName: string): Boolean;
var
  mDocument: ITextDocument;
begin
  Result := (FServices.Documents <> nil) and FServices.Documents.TryGet(TDocumentUris.FromPath(AFileName), mDocument);
end;

function TShellCore.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mDocument: ITextDocument;
begin
  // Ersatz-Units der IDE gibt es nur im Speicher.
  if Assigned(FServices.IdeText) and FServices.IdeText(AFileName, AText) then
  begin
    Exit(True);
  end;
  // Geöffnete Dokumente haben Vorrang vor der Datei auf der Platte.
  if FServices.Documents.TryGet(TDocumentUris.FromPath(AFileName), mDocument) then
  begin
    AText := mDocument.Text;
    Exit(True);
  end;
  Result := TCoreBootstrap.ReadSourceText(AFileName, FServices.Encodings, AText);
end;

function TShellCore.LspSettings: TLspSettingsFunc;
var
  mSettings: TCoreWorkspaceSettings;
begin
  mSettings := FSettings;
  Result :=
    function(const AUri: string): TServerSettings
    begin
      Result := mSettings.SettingsFor(AUri);
    end;
end;

function TShellCore.ProjectFiles: TArray<string>;
var
  mWorkspace: TCoreWorkspace;
  mDocument: ITextDocument;
  mFileName: string;
begin
  Result := nil;
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    for mWorkspace in FWorkspaces.Items do
    begin
      for mFileName in mWorkspace.State.ProjectFiles do
      begin
        Result := Result + [mFileName];
      end;
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
  // Geöffnete Dateien außerhalb des Projekts zählen mit.
  for mDocument in FServices.Documents.Documents do
  begin
    Result := Result + [TDocumentUris.ToPath(mDocument.Uri)];
  end;
end;

function TShellCore.CheckFiles: TArray<string>;
var
  mWorkspace: TCoreWorkspace;
  mDocument: ITextDocument;
  mSeen: TDictionary<string, Boolean>;
begin
  // Wie ProjectSourceFiles, aber mit excludeTests ohne Testunits: Sonst stehen sie in der Warteschlange der
  // Projektprüfung, werden gezählt und eingelesen und erst in der Regel-Engine übersprungen. Ob eine Unit eine
  // Testunit ist, sagt ihr uses im Index; nicht indizierte Dateien bleiben drin (die Engine entscheidet dann).
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    System.TMonitor.Enter(FWorkspaces.Lock);
    try
      for mWorkspace in FWorkspaces.Items do
      begin
        Result := Result + FilesOf(mWorkspace, mSeen);
      end;
    finally
      System.TMonitor.Exit(FWorkspaces.Lock);
    end;
  finally
    mSeen.Free;
  end;
  // Geöffnete Dateien außerhalb des Projekts zählen mit; geöffnete Testunits prüft der Editor ohnehin.
  for mDocument in FServices.Documents.Documents do
  begin
    Result := Result + [TDocumentUris.ToPath(mDocument.Uri)];
  end;
end;

end.
