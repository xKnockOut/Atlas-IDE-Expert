/// <summary>Teilwurzel Befehle der Komposition: workspace/executeCommand, Befehle am Server und am Editor,
/// Unit-Suche.</summary>
/// <remarks>
/// Teilwurzel Befehle der Komposition: workspace/executeCommand mit Status und Fehlerbericht, Befehlen am Server, am
/// Editor und der Unit-Suche. Sie meldet auch die Befehle der übrigen Teilwurzeln an, in der Reihenfolge, in der der
/// Client sie sieht. Die Komposition reicht nur, was erst nach ihr entsteht oder nur sie kennt (Compilerläufe,
/// Projektwahl, Absturzfälle, Protokoll), in den Diensten der Teile herein.</remarks>
unit Shell.Composition.CommandArea;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Adapters.EditorCommands,
  Lsp.Adapters.Commands,
  Lsp.Contract.Editor,
  Core.Workspace,
  Core.Workspace.Visits,
  Shell.Composition.Core,
  Shell.Composition.Editing,
  Shell.Composition.CodeArea,
  Shell.Composition.AnalysisArea,
  Core.StatusReports.Services,
  Core.StatusReports,
  Shell.Composition.ServerCommands,
  Shell.Composition.UnitSearch,
  Shell.Composition.RuntimeReport,
  Adapters.Lsp.UnitSearch;

type
  /// <summary>Was die Teilwurzel Befehle von der Komposition braucht. In Status, Server, Editor und UnitSearch
  /// füllt die Komposition nur, was nicht aus Kern und Teilwurzeln kommt; den Rest setzt die Teilwurzel.</summary>
  TShellCommandAreaServices = record
    Logger: ILogger;
    Dispatcher: TJsonRpcDispatcher;
    Status: TCoreStatusServices;
    Server: TShellServerCommandServices;
    Editor: TEditingEditorCommandServices;
    /// <summary>Schreibt einen resourcestring in eine andere Unit (#473); über den Host der Schnellbefehle.</summary>
    ResourceStringWrite: TLspResourceStringWrite;
    UnitSearch: TUnitSearchSourceServices;
    /// <summary>Speicher und Neumeldung der Diagnosen aus Laufzeitberichten (#74).</summary>
    RuntimeReport: TShellRuntimeReportServices;
  end;

  /// <summary>Hält die Befehle und ihre Teile; meldet alle Befehle am Verteiler an.</summary>
  TShellCommandArea = class
  private
    FCore: TShellCore;
    FCode: TShellCodeArea;
    FAnalysis: TShellAnalysisArea;
    FEditing: TShellEditing;
    FServices: TShellCommandAreaServices;
    FCommands: TLspCommands;
    /// <summary>Features aus RegisterHostFeatures; die Anmeldung hält sie nicht.</summary>
    FHostFeatures: TArray<IServerCommandFeature>;
    /// <summary>Status (#28, #1356), Prozesse (#62), Fehlerbericht (#108) und Diagnosepaket (#1356).</summary>
    FStatusReports: TCoreStatusReports;
    /// <summary>Befehle am Server selbst: Status, Einstellungen, Bau, Index, Build und Projekt wählen.</summary>
    FServerCommands: TShellServerCommands;
    /// <summary>Befehle des Plugins am Editor (#698, #712, #689, #660, #768, #473).</summary>
    FMemberCommands: IServerCommandFeature;
    FTextCommands: IServerCommandFeature;
    /// <summary>Daten des Fensters „Units suchen“ im Plugin (#777).</summary>
    FUnitSearch: TShellUnitSearch;
    /// <summary>Liest den Text von AFileName wie der Kern.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Dateien der geladenen Projekte.</summary>
    function ProjectFiles: TArray<string>;
    /// <summary>Namespaces des Projekts.</summary>
    function Namespaces: TArray<string>;
    /// <summary>Ruft AVisit für jeden Arbeitsbereich auf.</summary>
    procedure VisitWorkspaces(const AVisit: TCoreWorkspacesProc);
    /// <summary>Arbeitsbereich von AUri, mit '' alle.</summary>
    function CommandWorkspaces(const AUri: string): TArray<TCoreWorkspace>;
    /// <summary>Stand des Namensindex der Bibliothek (#4020) in dem Projekt, das die Symbolsuche ohne Datei nimmt.
    /// </summary>
    function LibraryNames: TLibraryNameStage;
    /// <summary>Dienste für die Statusberichte.</summary>
    function StatusServices: TCoreStatusServices;
    /// <summary>Dienste für die Befehle am Server.</summary>
    function ServerServices: TShellServerCommandServices;
    /// <summary>Dienste für die Befehle am Editor.</summary>
    function EditorServices: TEditingEditorCommandServices;
    /// <summary>Dienste für die Unit-Suche.</summary>
    function UnitSearchServices: TUnitSearchSourceServices;
    /// <summary>Eigenschaftsregeln anwenden in Formularen.</summary>
    function NewDfmPropertyRules: IServerCommandFeature;
    /// <summary>Quelltext einer eigenen Datei; False für RTL, VCL und Bibliotheken.</summary>
    function ReadOwnText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Befehl atlas.server.ruleGaps: Regellücken nach einem Delphi-Bau (#3933).</summary>
    function NewRuleGaps: IServerCommandFeature;
    /// <summary>Befehle am Cursor, zu Eigenschaftsregeln, Regellücken, Lecks, Laufzeitberichten, Laufzeitdateien,
    /// Größe der exe, Besitz und
    /// Commit-Nachricht.</summary>
    procedure RegisterHostFeatures;
    /// <summary>Befehle am Cursor (Austrittspunkte, Typ eines Ausdrucks, Literale …) zum Anmelden.</summary>
    function NewEditorFeature: IServerCommandFeature;
    /// <summary>Befehl atlas.server.ownership zum Anmelden.</summary>
    function NewOwnership: IServerCommandFeature;
    /// <summary>Befehle der Schnellbefehle: Einordnen, Erzeugen-Menü, Testunit, Unit-Suche.</summary>
    procedure RegisterSlashCommands;
  public
    /// <summary>Legt die Teile an und meldet alle Befehle an AServices.Dispatcher an; Kern, Teilwurzeln und Editor
    /// müssen bestehen.</summary>
    constructor Create(ACore: TShellCore; ACode: TShellCodeArea; AAnalysis: TShellAnalysisArea;
      AEditing: TShellEditing; const AServices: TShellCommandAreaServices);
    /// <summary>Gibt Befehle am Editor, am Server, Status, Unit-Suche und zuletzt die Befehlsliste frei.</summary>
    destructor Destroy; override;
    /// <summary>Befehle für workspace/executeCommand.</summary>
    property Commands: TLspCommands read FCommands;
    /// <summary>Statusberichte.</summary>
    property StatusReports: TCoreStatusReports read FStatusReports;
    /// <summary>Befehle am Server.</summary>
    property ServerCommands: TShellServerCommands read FServerCommands;
    /// <summary>Unit-Suche.</summary>
    property UnitSearch: TShellUnitSearch read FUnitSearch;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.Contract,
  Shell.Composition.FileOptions,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Index.Scheduler,
  Atlas.Common.Diagnostics.ServerActivity,
  Core.LibraryNames,
  Rules.Contract.CheckContext,
  Rules.Contract.Api,
  Rules.Providers.OwnershipReport,
  Lsp.Contract,
  Lsp.Adapters.Ownership,
  Lsp.Adapters.EditorCommands,
  Adapters.Lsp.OwnershipReport,
  Shell.Composition.DfmPropertyRules,
  Shell.Composition.RuleGaps,
  Shell.Composition.LeakSetup,
  Shell.Composition.LeakCandidates,
  Shell.Composition.CommitCommands,
  Shell.Composition.Instructions,
  Shell.Composition.RuntimeFiles,
  Shell.Composition.ExeSize;

/// <summary>Ausführlicher Status von AReports als Funktion für die Aktivität des Servers.</summary>
function DetailsOf(AReports: TCoreStatusReports): TServerDetailsFunc;
begin
  Result :=
    function: TServerDetails
    begin
      Result := AReports.FileDetails;
    end;
end;

{ TShellCommandArea }

constructor TShellCommandArea.Create(ACore: TShellCore; ACode: TShellCodeArea; AAnalysis: TShellAnalysisArea;
  AEditing: TShellEditing; const AServices: TShellCommandAreaServices);
begin
  inherited Create;
  FCore := ACore;
  FCode := ACode;
  FAnalysis := AAnalysis;
  FEditing := AEditing;
  FServices := AServices;
  FCommands := TLspCommands.Create;
  FCommands.ReadText := ReadText;
  FStatusReports := TCoreStatusReports.Create(StatusServices);
  // Ausführlicher Status in der Statusdatei (#1901); TShellParts meldet ihn beim Beenden zuerst ab.
  TServerActivity.Shared.SetDetails(DetailsOf(FStatusReports));
  FServerCommands := TShellServerCommands.Create(ServerServices);
  FServerCommands.RegisterConvertCommand(FCommands);
  TShellInstructions.Attach(FCommands, FCore.Workspaces, FServices.Logger);
  RegisterHostFeatures;
  FCode.TestUnits.RegisterCaseCommands(FCommands);
  FCode.Refactorings.Register(FCommands);
  FCode.CodeActions.RegisterCommands(FCommands);
  FAnalysis.Analysis.RegisterReportCommands(FCommands);
  FAnalysis.Overviews.RegisterReportCommands(FCommands);
  FAnalysis.Overviews.RegisterUnitCommands(FCommands);
  FAnalysis.Search.RegisterCommands(FCommands);
  TShellCommitCommands.AttachSplit(FCommands, FCore.Settings, FCore.Workspaces.Encodings);
  FMemberCommands := TEditingMemberCommands.Create(EditorServices);
  FMemberCommands.RegisterCommands(FCommands);
  FAnalysis.Baselines.RegisterCommands(FCommands);
  FAnalysis.ChangesCheck.RegisterCommand(FCommands);
  RegisterSlashCommands;
  FTextCommands := TEditingTextCommands.Create(EditorServices);
  FTextCommands.RegisterCommands(FCommands);
  // Reine Lesebefehle laufen nebenläufig (#874), auch der Fehlerbericht und das Diagnosepaket.
  FServerCommands.RegisterReadCommands(FCommands);
  FStatusReports.RegisterCommands(FCommands);
  FServerCommands.RegisterActionCommands(FCommands);
  FCommands.Attach(FServices.Dispatcher);
end;

destructor TShellCommandArea.Destroy;
begin
  TServerActivity.Shared.SetDetails(nil);
  FreeAndNil(FServerCommands);
  FreeAndNil(FStatusReports);
  FreeAndNil(FUnitSearch);
  FreeAndNil(FCommands);
  // Erst nach der Befehlstabelle: Ihre Handler rufen die Features; die letzte Referenz wartet auf laufende Aufträge.
  FHostFeatures := nil;
  FMemberCommands := nil;
  FTextCommands := nil;
  inherited;
end;

function TShellCommandArea.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FCore.ReadText(AFileName, AText);
end;

function TShellCommandArea.ProjectFiles: TArray<string>;
begin
  Result := FCore.ProjectFiles;
end;

function TShellCommandArea.Namespaces: TArray<string>;
begin
  Result := FCode.Navigation.Namespaces;
end;

procedure TShellCommandArea.VisitWorkspaces(const AVisit: TCoreWorkspacesProc);
begin
  FCore.Workspaces.Visit(AVisit);
end;

function TShellCommandArea.CommandWorkspaces(const AUri: string): TArray<TCoreWorkspace>;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := nil;
  System.TMonitor.Enter(FCore.Workspaces.Lock);
  try
    if AUri = '' then
    begin
      Result := FCore.Workspaces.Items.ToArray;
    end
    else
    begin
      mWorkspace := FCore.Workspaces.WorkspaceOf(TDocumentUris.ToPath(AUri));
      if mWorkspace <> nil then
      begin
        Result := [mWorkspace];
      end;
    end;
  finally
    System.TMonitor.Exit(FCore.Workspaces.Lock);
  end;
end;

function TShellCommandArea.LibraryNames: TLibraryNameStage;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := Default(TLibraryNameStage);
  System.TMonitor.Enter(FCore.Workspaces.Lock);
  try
    mWorkspace := FCore.Workspaces.Preferred;
    if mWorkspace <> nil then
    begin
      Result := TCoreLibraryNames.StageOf(mWorkspace);
    end;
  finally
    System.TMonitor.Exit(FCore.Workspaces.Lock);
  end;
end;

function TShellCommandArea.StatusServices: TCoreStatusServices;
var
  mCore: TShellCore;
begin
  mCore := FCore;
  Result := FServices.Status;
  Result.Logger := FServices.Logger;
  Result.VisitWorkspaces := VisitWorkspaces;
  Result.LibraryNames := LibraryNames;
  Result.SourceOf := mCore.Directives.Sources();
  Result.EditorSettings :=
    function: string
    begin
      Result := mCore.Settings.EditorSettings;
    end;
  Result.IsSelectedProject :=
    function(AWorkspace: TCoreWorkspace): Boolean
    begin
      Result := mCore.Workspaces.IsSelected(AWorkspace);
    end;
  Result.IndexQueue :=
    function: TIndexSchedulerQueue
    begin
      Result := mCore.Folders.Scheduler.Queue;
    end;
end;

function TShellCommandArea.ServerServices: TShellServerCommandServices;
var
  mCore: TShellCore;
  mStatus: TCoreStatusReports;
begin
  mCore := FCore;
  mStatus := FStatusReports;
  Result := FServices.Server;
  Result.Encodings := FCore.Workspaces.Encodings;
  Result.Core.Logger := FServices.Logger;
  Result.Core.Status :=
    function(AAnonymize: Boolean): TJSONObject
    begin
      Result := mStatus.StatusJson(AAnonymize);
    end;
  Result.GlobalSettingsFile :=
    function: string
    begin
      Result := mCore.Configuration.GlobalSettingsFile;
    end;
  Result.Core.ProjectSourceFiles := ProjectFiles;
  Result.ReadText := ReadText;
  Result.Core.Workspaces := CommandWorkspaces;
  Result.VisitWorkspaces := VisitWorkspaces;
  Result.VisitHeldWorkspaces :=
    procedure(const AVisit: TCoreWorkspacesProc)
    begin
      mCore.Workspaces.VisitHeld(AVisit);
    end;
  Result.ProjectSettings :=
    function(const AProject: string; out ASettings: TServerSettings): Boolean
    begin
      Result := mCore.Workspaces.SettingsOf(AProject, ASettings);
    end;
  Result.Core.IsSelectedProject :=
    function(AWorkspace: TCoreWorkspace): Boolean
    begin
      Result := mCore.Workspaces.IsSelected(AWorkspace);
    end;
end;

function TShellCommandArea.EditorServices: TEditingEditorCommandServices;
var
  mCore: TShellCore;
begin
  mCore := FCore;
  Result := FServices.Editor;
  Result.EnsureUnit := mCore.Folders.EnsureUnitFunc();
  Result.SourceOf := mCore.Directives.Sources();
  Result.Namespaces := Namespaces;
  Result.Options.SettingsFor :=
    function(const AUri: string): TServerSettings
    begin
      Result := mCore.Settings.SettingsFor(AUri);
    end;
  Result.Options.StyleWith :=
    function(const AUri: string; const AEditorOptions: TJSONValue): TFormatStyle
    begin
      Result := mCore.FileOptions.ResolvedFormatStyleWith(AUri, AEditorOptions);
    end;
  Result.Options.NewNamesFor :=
    function(const AUri: string): TPascalNamePrefixes
    begin
      Result := mCore.FileOptions.NewNamesFor(AUri);
    end;
  Result.Options.ProjectOf :=
    function(const AUri: string; out AKey: string): TArray<string>
    begin
      Result := mCore.FileOptions.ProjectFilesOf(AUri, AKey);
    end;
  Result.Options.ReadFile :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TShellFileOptions.ReadFileText(AFileName, AText);
    end;
end;

function TShellCommandArea.UnitSearchServices: TUnitSearchSourceServices;
begin
  Result := FServices.UnitSearch;
  Result.Logger := FServices.Logger;
  Result.VisitWorkspaces := VisitWorkspaces;
  Result.ReadText := ReadText;
end;

function TShellCommandArea.NewDfmPropertyRules: IServerCommandFeature;
var
  mServices: TShellDfmPropertyRulesServices;
begin
  mServices := Default(TShellDfmPropertyRulesServices);
  mServices.Logger := FServices.Logger;
  mServices.Workspaces := FCore.Workspaces;
  mServices.RuleContext := FCore.RuleContext;
  mServices.ReadText := ReadText;
  Result := TShellDfmPropertyRules.NewFeature(mServices);
end;

function TShellCommandArea.ReadOwnText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  System.TMonitor.Enter(FCore.Workspaces.Lock);
  try
    Result := not FCore.Workspaces.IsLibrarySource(AFileName);
  finally
    System.TMonitor.Exit(FCore.Workspaces.Lock);
  end;
  Result := Result and ReadText(AFileName, AText);
end;

function TShellCommandArea.NewRuleGaps: IServerCommandFeature;
var
  mCore: TShellCore;
  mServices: TShellRuleGapServices;
begin
  mCore := FCore;
  mServices := Default(TShellRuleGapServices);
  mServices.Logger := FServices.Logger;
  mServices.ReadText := ReadOwnText;
  // Closure: Free Pascal bricht ab, wenn eine Methode einer Klasse aus einer anderen Unit als Referenz geht.
  mServices.RuleContextFor :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      Result := mCore.RuleContext.LiveRuleContextFor(AUri, AContext);
    end;
  mServices.TrapsFor := FCode.TrapCatalogFunc();
  mServices.StoreFile := TPath.Combine(TIndexCacheDirectory.DefaultRoot, 'regelluecken.json');
  Result := TShellRuleGaps.NewFeature(mServices);
end;

procedure TShellCommandArea.RegisterHostFeatures;
var
  mServices: TShellLeakSetupServices;
  mFeature: IServerCommandFeature;
begin
  mServices := Default(TShellLeakSetupServices);
  mServices.Logger := FServices.Logger;
  mServices.Workspaces := FCore.Workspaces;
  mServices.ReadText := ReadText;
  FHostFeatures := TArray<IServerCommandFeature>.Create(
    NewEditorFeature,
    NewDfmPropertyRules,
    NewRuleGaps,
    TShellLeakSetup.NewFeature(mServices),
    TShellLeakCandidates.NewFeature(mServices),
    TShellRuntimeReport.NewFeature(mServices, FServices.RuntimeReport),
    TShellRuntimeFiles.NewFeature(FCore.Workspaces, FServices.Logger),
    TShellExeSize.NewFeature(FCore.Workspaces, FServices.Logger),
    NewOwnership,
    TShellCommitCommands.NewMessageFeature(FCore.Settings, FCore.Workspaces.Encodings, FServices.Logger));
  for mFeature in FHostFeatures do
  begin
    mFeature.RegisterCommands(FCommands);
  end;
end;

function TShellCommandArea.NewEditorFeature: IServerCommandFeature;
var
  mCore: TShellCore;
  mServices: TLspEditorCommandServices;
begin
  mCore := FCore;
  mServices := Default(TLspEditorCommandServices);
  mServices.Base.Logger := FServices.Logger;
  mServices.Base.Documents := FServices.Editor.Documents;
  mServices.Base.Index := FServices.Editor.Index;
  mServices.Base.EnsureUnit := mCore.Folders.EnsureUnitFunc();
  mServices.Base.Namespaces := Namespaces;
  mServices.Base.ReadText := ReadText;
  mServices.Base.SourceOf := mCore.Directives.Sources();
  mServices.SettingsFor := mCore.LspSettings();
  mServices.LanguageLevelFor :=
    function(const AUri: string): string
    begin
      Result := mCore.FileOptions.LanguageLevelFor(AUri);
    end;
  mServices.ResourceStringWrite := FServices.ResourceStringWrite;
  Result := TLspEditorCommands.Create(mServices);
end;

function TShellCommandArea.NewOwnership: IServerCommandFeature;
var
  mCore: TShellCore;
  mInput: TRuleOwnershipInput;
  mReport: IRuleOwnershipReport;
  mLspReport: ILspOwnershipReport;
begin
  mCore := FCore;
  // Closure: Free Pascal bricht ab, wenn eine Methode einer Klasse aus einer anderen Unit als Referenz geht.
  mInput :=
    function(const AUri: string; out AText: string; out ARules: TRuleCheckContext): Boolean
    begin
      ARules := Default(TRuleCheckContext);
      Result := ReadText(TDocumentUris.ToPath(AUri), AText);
      if Result and not mCore.RuleContext.RuleContextFor(AUri, ARules) then
      begin
        ARules := Default(TRuleCheckContext);
      end;
    end;
  mReport := TRuleOwnershipReport.Create(mInput);
  mLspReport := TLspOwnershipReportAdapter.Wrap(mReport);
  Result := TLspOwnership.Create(mLspReport);
end;


procedure TShellCommandArea.RegisterSlashCommands;
begin
  FEditing.RegisterCommands(FCommands);
  FCode.TestUnits.RegisterCommand(FCommands);
  FUnitSearch := TShellUnitSearch.Create(UnitSearchServices);
  FUnitSearch.RegisterCommands(FCommands);
end;

end.
