/// <summary>Teilwurzel Analyse der Komposition: Analysen, Übersichten, Baselines und betroffene Tests.</summary>
/// <remarks>
/// Teilwurzel Analyse der Komposition: Analysen (Signaturhilfe, Hierarchien, Auswirkungen, Metriken …), Übersichten
/// (Architektur, Code-Abfragen, Hotspots …), Baselines und betroffene Tests. Sie bekommt den Kern und die wenigen
/// Dienste, die nur die Komposition kennt.</remarks>
unit Shell.Composition.AnalysisArea;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.History.Contract,
  Atlas.Common.Findings.Output,
  Lsp.SignatureHelp,
  Lsp.SyntaxDiagnostics,
  Atlas.Common.Semantics.Impact,
  Shell.Composition.Core,
  Shell.Composition.Analysis,
  Shell.Composition.Overviews,
  Shell.Composition.SearchCommands,
  Shell.Composition.Baselines,
  Shell.Composition.ChangesCheck,
  Shell.Composition.AffectedTests,
  Shell.Composition.DocBrowser;

type
  /// <summary>Zeitlimit einer Anfrage in Millisekunden; kann sich mit den Einstellungen ändern.</summary>
  TShellAnalysisTimeoutFunc = reference to function: Cardinal;

  /// <summary>Was die Analyse außer dem Kern von der Komposition braucht.</summary>
  TShellAnalysisAreaServices = record
    Logger: ILogger;
    Dispatcher: TJsonRpcDispatcher;
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    /// <summary>Gemeinsamer Index samt Ersatz-Units der IDE für Hover, Vervollständigung und Parameterhilfe.
    /// </summary>
    EditorIndex: ISymbolIndex;
    FormatRoutinesFor: TFormatRoutinesFunc;
    UsesContextFor: TUsesContextProvider;
    RefreshLater: TShellRefreshProc;
    TestUnitContext: TShellAffectedTestUnitFunc;
    RequestTimeout: TShellAnalysisTimeoutFunc;
    /// <summary>Wartet auf das Ende der Prüfung offener Dateien (atlas/coveredBy); nil = nicht warten.</summary>
    AwaitBackground: TShellAwaitBackground;
  end;

  /// <summary>Hält Analysen, Übersichten und Baselines; meldet sie und die betroffenen Tests am Verteiler an.</summary>
  TShellAnalysisArea = class
  private
    FCore: TShellCore;
    FServices: TShellAnalysisAreaServices;
    FAnalysis: TShellAnalysis;
    FOverviews: TShellOverviews;
    /// <summary>Befehle der Atlas-Suche im Plugin (Werte #2607, Bedeutung #2294).</summary>
    FSearch: TShellSearchCommands;
    FBaselines: TShellBaselines;
    /// <summary>Prüfung der Änderungen vor dem Commit (#2585).</summary>
    FChangesCheck: TShellChangesCheck;
    FDocServer: TShellDocServer;
    FDocTree: TShellDocTree;
    /// <summary>Liest den Text von AFileName wie der Kern (offener Puffer oder Datei).</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Dateien der geladenen Projekte.</summary>
    function ProjectFiles: TArray<string>;
    /// <summary>Namespaces des Projekts.</summary>
    function Namespaces: TArray<string>;
    /// <summary>Dienste für die Analysen.</summary>
    function AnalysisServices: TShellAnalysisServices;
    /// <summary>Dienste für die Übersichten.</summary>
    function OverviewServices: TShellOverviewServices;
    /// <summary>Dienste für die Suchbefehle.</summary>
    function SearchServices: TShellSearchServices;
    /// <summary>navigation.meaningSynonyms der Einstellungen zu AUri (#2294).</summary>
    function MeaningSynonyms(AUri: string): TArray<string>;
    /// <summary>deployment.required der Einstellungen zu AProjectFile (#2659) als JSON-Objekt-Text.</summary>
    function RequiredFiles(const AProjectFile: string): string;
    /// <summary>Git bzw. SVN zu AFileName nach vcs.* ihrer Einstellungen (#2289); False mit AError ohne.</summary>
    function HistoryVcs(const AFileName: string; out AVcs: ISymbolHistoryVcs; out AError: string): Boolean;
    /// <summary>Zeitlimit einer Anfrage in ms.</summary>
    function RequestTimeoutMs: Cardinal;
    /// <summary>Fehlende Begleitänderungen der nicht eingecheckten Änderungen zum Projekt AProjectFile (#3921);
    /// False mit AReason, wenn die Versionsverwaltung keine Änderungen nennen kann.</summary>
    function MissingCoChanges(const AProjectFile: string; out AFiles: TArray<TCheckedFile>; out AReason: string):
      Boolean;
    /// <summary>Dienste für die Baselines.</summary>
    function BaselineServices: TShellBaselineServices;
    /// <summary>Dienste für die Prüfung der Änderungen.</summary>
    function ChangesCheckServices: TShellChangesCheckServices;
    /// <summary>Dienste für die betroffenen Tests.</summary>
    function AffectedTestsServices: TShellAffectedTestsServices;
  public
    /// <summary>Legt die drei Teile an und meldet sie an AServices.Dispatcher an; ACore muss bestehen.</summary>
    constructor Create(ACore: TShellCore; const AServices: TShellAnalysisAreaServices);
    /// <summary>Gibt Analysen, Übersichten, Baselines und die Webseiten des Doku-Browsers in dieser Reihenfolge frei.
    /// </summary>
    destructor Destroy; override;
    /// <summary>Optionen der Auswirkungsanalyse: Tiefe und Verweise aus den Einstellungen, vier Fünftel des
    /// Zeitlimits, Testunits aus dem Testprogramm.</summary>
    function ImpactOptionsFor(const AUri: string): TImpactOptions;
    /// <summary>Analysen am Quelltext.</summary>
    property Analysis: TShellAnalysis read FAnalysis;
    /// <summary>Übersichten wie Architektur, Code-Abfragen und Hotspots.</summary>
    property Overviews: TShellOverviews read FOverviews;
    /// <summary>Suchbefehle.</summary>
    property Search: TShellSearchCommands read FSearch;
    /// <summary>Baselines, Sammelkorrektur und Probeläufe der Regeln.</summary>
    property Baselines: TShellBaselines read FBaselines;
    /// <summary>Prüfung der Änderungen vor dem Commit.</summary>
    property ChangesCheck: TShellChangesCheck read FChangesCheck;
  end;

implementation

uses
  Rules.Contract.CheckContext,
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Core.SymbolHistory,
  Core.CoChange,
  Editing.TestUnits.Protocol,
  Shell.Composition.Platform,
  Shell.Composition.CoveredBy,
  Shell.Composition.ChangedLines,
  Lsp.InlayHints.Settings,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Semantics.Navigation.Settings,
  Atlas.Common.Semantics.Hints.Settings;

{ TShellAnalysisArea }

constructor TShellAnalysisArea.Create(ACore: TShellCore; const AServices: TShellAnalysisAreaServices);
begin
  inherited Create;
  FCore := ACore;
  FServices := AServices;
  FAnalysis := TShellAnalysis.Create(AnalysisServices);
  FAnalysis.Attach(FServices.Dispatcher);
  TShellAffectedTestsRequest.Attach(FServices.Dispatcher, AffectedTestsServices);
  TShellCoveredByRequest.Attach(FServices.Dispatcher, AffectedTestsServices);
  TShellChangedLinesRequest.Attach(FServices.Dispatcher, AffectedTestsServices);
  // Webseiten des Doku-Browsers (#2430) erst auf Anfrage; sie enden mit dieser Teilwurzel.
  FDocServer := TShellDocServer.Create(AffectedTestsServices, TShellPlatformAdapters.HttpListeners(),
    FServices.Logger);
  // Baum des Doku-Fensters im Hintergrund: Die Abdeckung großer Projektgruppen dauert länger als eine Anfrage darf.
  FDocTree := TShellDocTree.Create(AffectedTestsServices);
  TShellDocBrowserRequest.Attach(FServices.Dispatcher, AffectedTestsServices, FDocTree, FDocServer);
  FOverviews := TShellOverviews.Create(OverviewServices);
  FOverviews.Attach(FServices.Dispatcher);
  FSearch := TShellSearchCommands.Create(SearchServices);
  FBaselines := TShellBaselines.Create(BaselineServices);
  FChangesCheck := TShellChangesCheck.Create(ChangesCheckServices);
end;

destructor TShellAnalysisArea.Destroy;
begin
  FreeAndNil(FAnalysis);
  FreeAndNil(FOverviews);
  FreeAndNil(FSearch);
  FreeAndNil(FBaselines);
  FreeAndNil(FChangesCheck);
  FreeAndNil(FDocServer);
  FreeAndNil(FDocTree);
  inherited;
end;

function TShellAnalysisArea.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FCore.ReadText(AFileName, AText);
end;

function TShellAnalysisArea.ProjectFiles: TArray<string>;
begin
  Result := FCore.ProjectFiles;
end;

function TShellAnalysisArea.Namespaces: TArray<string>;
begin
  Result := FAnalysis.Namespaces;
end;

function TShellAnalysisArea.AnalysisServices: TShellAnalysisServices;
var
  mCore: TShellCore;
begin
  mCore := FCore;
  Result := Default(TShellAnalysisServices);
  Result.Documents := FServices.Documents;
  Result.Index := FServices.Index;
  Result.EditorIndex := FServices.EditorIndex;
  Result.ReadText := ReadText;
  Result.ProjectFiles := ProjectFiles;
  Result.EnsureUnit := mCore.Folders.EnsureUnitFunc();
  Result.FormatRoutinesFor := FServices.FormatRoutinesFor;
  Result.ReferenceSettingsFor :=
    function(const AUri: string): TReferenceSettings
    begin
      Result := mCore.Settings.References(AUri);
    end;
  Result.ImpactOptionsFor := ImpactOptionsFor;
  Result.HintsFor :=
    function(const AUri: string): THintSettings
    begin
      Result := mCore.Settings.Hints(AUri);
    end;
  Result.InlayHintSettingsFor :=
    function(const AUri: string): TInlayHintSettings
    begin
      Result := mCore.Settings.InlayHints(AUri);
    end;
  Result.CodeLensMetricsFor := mCore.Sources.CodeLensMetrics();
  Result.MetricsSourceFor := mCore.Sources.MetricsSource();
end;

function TShellAnalysisArea.OverviewServices: TShellOverviewServices;
begin
  Result := Default(TShellOverviewServices);
  Result.Index := FServices.Index;
  Result.ReadText := ReadText;
  Result.DefinesOf := FCore.Directives.UsesDefines();
  Result.EnsureUnit := FCore.Folders.EnsureUnitFunc();
  Result.MetricsSourceFor := FCore.Sources.MetricsSource();
  Result.UsesContextFor := FServices.UsesContextFor;
  Result.ArchitectureSourceFor := FCore.Sources.ArchitectureSource();
  Result.QuerySource := FCore.Sources.QuerySource();
  Result.QuerySettingsFor := FCore.Sources.QuerySettings();
  Result.HotspotSourceFor := FCore.Sources.HotspotSource();
  Result.UnitRelationsOptionsFor := FCore.Sources.UnitRelationsOptions();
  Result.SymbolPathSourceFor := FCore.Sources.SymbolPathSource();
  Result.Namespaces := Namespaces;
end;

function TShellAnalysisArea.SearchServices: TShellSearchServices;
var
  mCore: TShellCore;
begin
  mCore := FCore;
  Result := Default(TShellSearchServices);
  Result.Index := FServices.Index;
  Result.ReadText := ReadText;
  Result.MeaningSynonyms := MeaningSynonyms;
  Result.RequiredFiles := RequiredFiles;
  Result.HistorySource := HistoryVcs;
  Result.RequestTimeout := RequestTimeoutMs;
  Result.CoChange := MissingCoChanges;
  Result.Indexing :=
    function: Boolean
    begin
      Result := mCore.Workspaces.ProjectIndexPending;
    end;
end;

function TShellAnalysisArea.HistoryVcs(const AFileName: string; out AVcs: ISymbolHistoryVcs;
  out AError: string): Boolean;
var
  mRoot: string;
begin
  Result := TCoreSymbolHistoryVcs.DetectHistory(TShellPlatformAdapters.VcsAccess, ExtractFileDir(AFileName),
    FCore.Settings.ProjectSettingsOf(AFileName, mRoot), AVcs, AError);
end;

function TShellAnalysisArea.RequestTimeoutMs: Cardinal;
begin
  Result := FServices.RequestTimeout();
end;

function TShellAnalysisArea.RequiredFiles(const AProjectFile: string): string;
var
  mRoot: string;
begin
  Result := FCore.Settings.ProjectSettingsOf(AProjectFile, mRoot).DeploymentRequired;
end;

function TShellAnalysisArea.MissingCoChanges(const AProjectFile: string; out AFiles: TArray<TCheckedFile>;
  out AReason: string): Boolean;
var
  mSettings: TServerSettings;
  mRoot: string;
begin
  AFiles := nil;
  AReason := '';
  mSettings := FCore.Settings.ProjectSettingsOf(AProjectFile, mRoot);
  // Ohne Arbeitsbereich gibt es keine atlas.json und damit keine Regeln.
  Result := (mRoot = '') or TCoreCoChange.Run(TShellPlatformAdapters.VcsAccess, mSettings, mRoot, AFiles,
    AReason);
end;

function TShellAnalysisArea.MeaningSynonyms(AUri: string): TArray<string>;
begin
  Result := TNavigationSettings.From(FCore.Settings.SettingsFor(AUri)).MeaningSynonyms;
end;

function TShellAnalysisArea.BaselineServices: TShellBaselineServices;
var
  mCore: TShellCore;
begin
  mCore := FCore;
  Result := Default(TShellBaselineServices);
  Result.MetricsSourceFor := mCore.Sources.MetricsSource();
  Result.ReadText := ReadText;
  Result.RuleContextFor :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      Result := mCore.RuleContext.RuleContextFor(AUri, AContext);
    end;
  Result.DefinesFor := mCore.Directives.Defines();
  Result.IncludeResolverFor :=
    function(const AUri: string): TIncludeResolver
    begin
      Result := mCore.Directives.IncludeResolver(AUri);
    end;
  Result.RefreshLater := FServices.RefreshLater;
  Result.Logger := FServices.Logger;
end;

function TShellAnalysisArea.ChangesCheckServices: TShellChangesCheckServices;
var
  mCore: TShellCore;
begin
  mCore := FCore;
  Result := Default(TShellChangesCheckServices);
  Result.Logger := FServices.Logger;
  Result.Documents := FServices.Documents;
  Result.RuleContextFor :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      Result := mCore.RuleContext.RuleContextFor(AUri, AContext);
    end;
  Result.IndexPending :=
    function: Boolean
    begin
      Result := mCore.Workspaces.IndexPending;
    end;
end;

function TShellAnalysisArea.AffectedTestsServices: TShellAffectedTestsServices;
begin
  Result := Default(TShellAffectedTestsServices);
  Result.Workspaces := FCore.Workspaces;
  Result.Settings := FCore.Settings;
  Result.Index := FServices.Index;
  Result.EnsureUnit := FCore.Folders.EnsureUnitFunc();
  Result.Namespaces := Namespaces;
  Result.ReadText := ReadText;
  Result.Documents := FServices.Documents;
  Result.ProjectFiles := ProjectFiles;
  Result.TestUnitContext := FServices.TestUnitContext;
  Result.ImpactOptions := ImpactOptionsFor;
  Result.AwaitBackground := FServices.AwaitBackground;
end;

function TShellAnalysisArea.ImpactOptionsFor(const AUri: string): TImpactOptions;
var
  mContext: TTestUnitContext;
  mText: string;
begin
  Result := TImpactOptions.Default;
  Result.Depth := TNavigationSettings.From(FCore.Settings.SettingsFor(AUri)).ImpactDepth;
  Result.References := FCore.Settings.References(AUri);
  // Vier Fünftel des Zeitlimits der Anfrage: Danach bräche der Watchdog sie ohne Ergebnis ab.
  Result.TimeoutMs := Integer(FServices.RequestTimeout() div 5 * 4);
  if FServices.TestUnitContext(AUri, mContext) then
  begin
    mText := '';
    if (mContext.TestProgram <> '') and not ReadText(mContext.TestProgram, mText) then
    begin
      mText := '';
    end;
    Result.Tests := TImpactTestScope.FromProgram(mContext.Settings.Pattern, mText);
  end;
end;

end.
