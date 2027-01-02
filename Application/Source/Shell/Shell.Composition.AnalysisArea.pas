/// <summary>Teilwurzel Analyse der Komposition: Analysen, Übersichten, Suche, Baselines, Prüfung der
/// Änderungen, Doku-Browser und betroffene Tests.</summary>
/// <remarks>
/// Teilwurzel Analyse der Komposition: Analysen (Signaturhilfe, Hierarchien, Auswirkungen, Metriken …), Übersichten
/// (Architektur, Code-Abfragen, Hotspots …), Suchbefehle, Baselines, Prüfung der Änderungen, geänderte Zeilen,
/// Doku-Browser, „Getestet von“ und betroffene Tests. Sie bekommt den Kern und die wenigen
/// Dienste, die nur die Komposition kennt.</remarks>
unit Shell.Composition.AnalysisArea;

interface

uses
  Editing.Contract.TestUnits,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.History.Contract,
  Atlas.Common.Findings.Output,
  Lsp.Adapters.CoChange,
  Lsp.Adapters.SignatureHelp,
  Lsp.Contract.Diagnostics,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.JsonRpc.Contract,
  Shell.Composition.Core,
  Shell.Composition.Analysis,
  Shell.Composition.Overviews,
  Shell.Composition.SearchCommands,
  Shell.Composition.Baselines,
  Shell.Composition.ChangesCheck,
  Core.DocBrowser.Server,
  Core.DocBrowser.Source,
  Core.DocBrowser.Tree,
  Lsp.Contract,
  Adapters.JsonRpc.AffectedTests;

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
    TestProgramOf: TEditingTestProgramFunc;
    RequestTimeout: TShellAnalysisTimeoutFunc;
    /// <summary>Wartet auf das Ende der Prüfung offener Dateien (atlas/coveredBy); nil = nicht warten.</summary>
    AwaitBackground: TLspAwaitBackground;
  end;

  /// <summary>Hält Analysen, Übersichten und Baselines; meldet sie und die betroffenen Tests am Verteiler an.</summary>
  TShellAnalysisArea = class
  private
    FCore: TShellCore;
    FServices: TShellAnalysisAreaServices;
    FAnalysis: TShellAnalysis;
    /// <summary>„Getestet von“ und Steckbrief eines Tests; der Verteiler hält sie nicht.</summary>
    FCoveredBy: IJsonRpcFeature;
    FOverviews: TShellOverviews;
    /// <summary>Befehle der Atlas-Suche im Plugin (Werte #2607, Bedeutung #2294).</summary>
    FSearch: TShellSearchCommands;
    FBaselines: TShellBaselines;
    /// <summary>Prüfung der Änderungen vor dem Commit (#2585).</summary>
    FChangesCheck: TShellChangesCheck;
    FDocServer: TCoreDocServer;
    FDocTree: TCoreDocTree;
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
    /// <summary>Optionen der Regel ARuleId in den Einstellungen zu AProjectFile (#4320) als JSON-Objekt-Text; ''
    /// ohne.</summary>
    function RuleOptions(const AProjectFile, ARuleId: string): string;
    /// <summary>Fehlende Begleitänderungen der nicht eingecheckten und der im Editor ungespeicherten Änderungen
    /// AUnsaved zum Projekt AProjectFile (#3921, #4320).</summary>
    function MissingCoChanges(const AProjectFile: string; const AUnsaved: TArray<string>): TLspCoChangeAnswer;
    /// <summary>Dienste für die Baselines.</summary>
    function BaselineServices: TShellBaselineServices;
    /// <summary>Dienste für die Prüfung der Änderungen.</summary>
    function ChangesCheckServices: TShellChangesCheckServices;
    /// <summary>Dienste für die betroffenen Tests.</summary>
    function AffectedTestsServices: TAffectedTestsServices;
    /// <summary>Quelle des Doku-Browsers.</summary>
    function DocSource: TCoreDocSource;
  public
    /// <summary>Legt die Teile an und meldet sie an AServices.Dispatcher an; ACore muss bestehen.</summary>
    constructor Create(ACore: TShellCore; const AServices: TShellAnalysisAreaServices);
    /// <summary>Gibt die Teile frei, die Webseiten und den Baum des Doku-Browsers zuletzt.</summary>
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
  Atlas.Common.History.CoChange,
  Adapters.VersionControl.SymbolHistory,
  Core.CoChange,
  Shell.Composition.Platform,
  Shell.Composition.CoveredBy,
  Adapters.JsonRpc.ChangedLines,
  Adapters.JsonRpc.DocBrowser,
  Core.VersionControlChanges,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Semantics.Navigation.Settings;

{ TShellAnalysisArea }

constructor TShellAnalysisArea.Create(ACore: TShellCore; const AServices: TShellAnalysisAreaServices);
var
  // Die Handler am Verteiler halten nur die Dienste, nicht das Feature.
  mFeature: IJsonRpcFeature;
begin
  inherited Create;
  FCore := ACore;
  FServices := AServices;
  FAnalysis := TShellAnalysis.Create(AnalysisServices);
  FAnalysis.Attach(FServices.Dispatcher);
  mFeature := TAffectedTestsRequest.Create(AffectedTestsServices);
  mFeature.Attach(FServices.Dispatcher);
  FCoveredBy := TShellCoveredByRequest.NewFeature(AffectedTestsServices);
  FCoveredBy.Attach(FServices.Dispatcher);
  mFeature := TChangedLinesRequest.Create(AffectedTestsServices);
  mFeature.Attach(FServices.Dispatcher);
  // Webseiten des Doku-Browsers (#2430) erst auf Anfrage; sie enden mit dieser Teilwurzel.
  FDocServer := TCoreDocServer.Create(DocSource, TShellPlatformAdapters.HttpListeners(),
    FServices.Logger);
  // Baum des Doku-Fensters im Hintergrund: Die Abdeckung großer Projektgruppen dauert länger als eine Anfrage darf.
  FDocTree := TCoreDocTree.Create(DocSource);
  mFeature := TDocBrowserRequest.Create(DocSource, FDocTree, FDocServer);
  mFeature.Attach(FServices.Dispatcher);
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
  Result.SourceOf := FCore.Directives.Sources();
  Result.ProjectFiles := ProjectFiles;
  Result.EnsureUnit := mCore.Folders.EnsureUnitFunc();
  Result.FormatRoutinesFor := FServices.FormatRoutinesFor;
  Result.ReferenceSettingsFor :=
    function(const AUri: string): TReferenceSettings
    begin
      Result := mCore.Settings.References(AUri);
    end;
  Result.ImpactOptionsFor := ImpactOptionsFor;
  Result.SettingsFor := mCore.LspSettings();
  Result.MetricsSourceFor := mCore.Sources.MetricsSource();
end;

function TShellAnalysisArea.OverviewServices: TShellOverviewServices;
begin
  Result := Default(TShellOverviewServices);
  Result.Index := FServices.Index;
  Result.ReadText := ReadText;
  Result.SourceOf := FCore.Directives.Sources();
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
  Result.RuleOptions := RuleOptions;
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
  Result := TSymbolHistoryVcsTool.DetectHistory(TShellPlatformAdapters.VcsAccess(FCore.Workspaces.Encodings),
    ExtractFileDir(AFileName),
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

function TShellAnalysisArea.RuleOptions(const AProjectFile, ARuleId: string): string;
var
  mRoot: string;
begin
  Result := TRuleSetting.OptionsOf(FCore.Settings.ProjectSettingsOf(AProjectFile, mRoot).Rules, ARuleId);
end;

function TShellAnalysisArea.MissingCoChanges(const AProjectFile: string;
  const AUnsaved: TArray<string>): TLspCoChangeAnswer;
var
  mSettings: TServerSettings;
  mRoot: string;
begin
  Result := Default(TLspCoChangeAnswer);
  mSettings := FCore.Settings.ProjectSettingsOf(AProjectFile, mRoot);
  // Ohne Arbeitsbereich gibt es keine atlas.json und damit keine Regeln.
  Result.HasRules := (mRoot <> '') and TCoChange.HasRules(mSettings);
  if Result.HasRules then
  begin
    TCoreCoChange.Run(TShellPlatformAdapters.VcsAccess(FCore.Workspaces.Encodings), mSettings, mRoot, AUnsaved,
      Result.Files, Result.Reason);
  end;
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
  Result.SourceOf := FCore.Directives.Sources();
  Result.RuleContextFor :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      Result := mCore.RuleContext.RuleContextFor(AUri, AContext);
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
  Result.Encodings := FCore.Workspaces.Encodings;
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

function TShellAnalysisArea.AffectedTestsServices: TAffectedTestsServices;
begin
  Result := Default(TAffectedTestsServices);
  Result.Workspaces := FCore.Workspaces;
  Result.Settings := FCore.Settings;
  Result.Index := FServices.Index;
  Result.EnsureUnit := FCore.Folders.EnsureUnitFunc();
  Result.Namespaces := Namespaces;
  Result.ReadText := ReadText;
  Result.SourceOf := FCore.Directives.Sources();
  Result.Documents := FServices.Documents;
  Result.ProjectFiles := ProjectFiles;
  Result.TestProgramOf := FServices.TestProgramOf;
  Result.ImpactOptions := ImpactOptionsFor;
  Result.AwaitBackground := FServices.AwaitBackground;
  Result.VcsAccess :=
    function: TCoreVcsAccess
    begin
      Result := TShellPlatformAdapters.VcsAccess(FCore.Workspaces.Encodings);
    end;
end;

function TShellAnalysisArea.DocSource: TCoreDocSource;
begin
  Result := Default(TCoreDocSource);
  Result.Workspaces := FCore.Workspaces;
  Result.Settings := FCore.Settings;
  Result.Index := FServices.Index;
  Result.ProjectFiles := ProjectFiles;
  Result.ReadText := ReadText;
end;

function TShellAnalysisArea.ImpactOptionsFor(const AUri: string): TImpactOptions;
var
  mProgram: TEditingTestProgram;
  mText: string;
begin
  Result := TImpactOptions.Default;
  Result.Depth := TNavigationSettings.From(FCore.Settings.SettingsFor(AUri)).ImpactDepth;
  Result.References := FCore.Settings.References(AUri);
  // Vier Fünftel des Zeitlimits der Anfrage: Danach bräche der Watchdog sie ohne Ergebnis ab.
  Result.TimeoutMs := Integer(FServices.RequestTimeout() div 5 * 4);
  if FServices.TestProgramOf(AUri, mProgram) then
  begin
    mText := '';
    if (mProgram.FileName <> '') and not ReadText(mProgram.FileName, mText) then
    begin
      mText := '';
    end;
    Result.Tests := TImpactTestScope.FromProgram(mProgram.Pattern, mText);
  end;
end;

end.
