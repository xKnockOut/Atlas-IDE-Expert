/// <summary>Analysen am Quelltext: Signaturhilfe, Hierarchien, Auswirkungen, Datenfluss, Inlay-Hinweise, Code-Linsen
/// und Metriken.</summary>
/// <remarks>
/// Host-Rolle Shell: Analysen am Quelltext. Signaturhilfe, Hierarchien, Auswirkungen, Datenfluss (#690),
/// Zugriffsketten (#865), Implementierungen, Inlay-Hinweise, Code-Linsen, Code-Metriken (#66), TODO-Übersicht
/// (#68) und semantische Hervorhebung. Die Komposition reicht Dokumente, Index, Quelltext, Projektdateien und
/// die Einstellungen der Arbeitsbereiche als Dienste herein.</remarks>
unit Shell.Composition.Analysis;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.Commands,
  Atlas.Common.Semantics.References,
  Lsp.Adapters.SignatureHelp,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Semantics.Contract,
  Lsp.Contract.Metrics,
  Lsp.Contract.Editor;

type
  TShellAnalysisReadText = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Was die Analysen von der Komposition brauchen.</summary>
  TShellAnalysisServices = record
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    /// <summary>Index für Hover und Parameterhilfe: der gemeinsame samt Ersatz-Units der IDE; nil = Index.
    /// </summary>
    EditorIndex: ISymbolIndex;
    ReadText: TShellAnalysisReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    ProjectFiles: TReferenceFilesProvider;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Platzhalter von Format und eigenen Formatroutinen (#451).</summary>
    FormatRoutinesFor: TFormatRoutinesFunc;
    /// <summary>Einstellungen je Datei.</summary>
    SettingsFor: TLspSettingsFunc;
    ReferenceSettingsFor: TReferenceSettingsProvider;
    ImpactOptionsFor: TImpactOptionsProvider;
    /// <summary>Einstellungen, Wurzel und Dateien des Projektmodells für Metriken und TODOs (#14).</summary>
    MetricsSourceFor: TLspMetricsSourceFunc;
  end;

  /// <summary>Analysen mit ihren Anfragen und den Befehlen der Metriken und TODOs.</summary>
  TShellAnalysis = class
  private
    FServices: TShellAnalysisServices;
    /// <summary>Analysen, die Namen auflösen: Hierarchien, Auswirkungen (#1120), Datenfluss (#690), Zugriffsketten
    /// (#865), Implementierungen, Inlay-Hinweise und semantische Farben.</summary>
    FViews: TArray<INamespaceFeature>;
    /// <summary>Code-Metriken (#66) und TODO-Übersicht (#68).</summary>
    FReports: TArray<IServerCommandFeature>;
    /// <summary>Quelltext über den Dienst; als eigene Methode an alle Leser mit ihren eigenen Typen.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Namespaces des Projekts aus der Auswirkungsanalyse.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Legt die Ansichten an, die Verweise auswerten (Signaturhilfe, Hierarchien, Auswirkungen und
    /// weitere).</summary>
    procedure CreateReferenceViews;
    /// <summary>Legt die Ansichten im Editor an (Inlay-Hinweise, Code-Linsen, Metriken und weitere).</summary>
    procedure CreateEditorViews;
  public
    /// <summary>Analysen mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellAnalysisServices);
    destructor Destroy; override;
    /// <summary>Anfragen der Analysen am Dispatcher.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Befehle atlas.server.metrics und atlas.server.todos.</summary>
    procedure RegisterReportCommands(ACommands: TLspCommands);
    /// <summary>Namensräume des Projekts an alle Analysen, die Namen auflösen.</summary>
    procedure SetNamespaces(const ANamespaces: TArray<string>);
    /// <summary>Zuletzt gesetzte Namensräume.</summary>
    property Namespaces: TArray<string> read GetNamespaces;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract,
  Lsp.Adapters.DataFlow,
  Lsp.Adapters.AccessChains,
  Lsp.Adapters.Hierarchies,
  Lsp.Adapters.Impact,
  Lsp.Adapters.Implementations,
  Lsp.Adapters.Todos,
  Lsp.Adapters.SemanticTokens,
  Lsp.Adapters.Metrics,
  Lsp.Adapters.InlayHints,
  Lsp.Adapters.CodeLens,
  Rules.Contract.Api,
  Rules.Providers.InheritanceDepths,
  Adapters.Lsp.InheritanceDepths,
  Editing.Adapters.RefactoringCommands,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver;

/// <summary>Stellen der Marke „braucht kein Self“ aus Editing; eigene Routine, damit die anonyme Methode
/// nichts aus dem Konstruktor einfängt.</summary>
function MethodWithoutSelfMarkers: TInlayMethodMarkers;
begin
  Result :=
    function(AResolver: TNameResolver; ATree: TSyntaxTree; const ATreeText, AFileName: string;
      const ARange: TTextRange; const AReadText: TDocumentReadText): TArray<TTextPosition>
    begin
      Result := TEditingRefactoringCommands.MethodMarkers(AResolver, ATree, ATreeText, AFileName, ARange,
        AReadText);
    end;
end;

{ TShellAnalysis }

constructor TShellAnalysis.Create(const AServices: TShellAnalysisServices);
begin
  inherited Create;
  FServices := AServices;
  CreateReferenceViews;
  CreateEditorViews;
end;

destructor TShellAnalysis.Destroy;
begin
  FViews := nil;
  FReports := nil;
  inherited Destroy;
end;

function TShellAnalysis.GetNamespaces: TArray<string>;
begin
  Result := FViews[0].Namespaces;
end;

function TShellAnalysis.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FServices.ReadText(AFileName, AText);
end;

procedure TShellAnalysis.CreateReferenceViews;
var
  mSignatureHelp: TLspSignatureHelp;
  mHierarchies: TLspHierarchies;
  mImpact: TLspImpact;
begin
  mSignatureHelp := TLspSignatureHelp.Create(FServices.Documents, FServices.SourceOf, FServices.EditorIndex, ReadText,
    FServices.EnsureUnit);
  mSignatureHelp.FormatRoutinesFor := FServices.FormatRoutinesFor;
  mSignatureHelp.SettingsFor := FServices.SettingsFor;
  mHierarchies := TLspHierarchies.Create(FServices.Documents, FServices.SourceOf, FServices.Index, ReadText,
    FServices.ProjectFiles,
    FServices.EnsureUnit);
  mHierarchies.SettingsFor := FServices.ReferenceSettingsFor;
  mImpact := TLspImpact.Create(FServices.Documents, FServices.SourceOf, FServices.Index, ReadText,
    FServices.ProjectFiles,
    FServices.EnsureUnit);
  mImpact.OptionsFor := FServices.ImpactOptionsFor;
  FViews := TArray<INamespaceFeature>.Create(mHierarchies, mImpact, mSignatureHelp,
    TLspDataFlow.Create(FServices.Documents, FServices.SourceOf, FServices.Index, ReadText, FServices.ProjectFiles,
      FServices.EnsureUnit),
    TLspAccessChains.Create(FServices.Documents, FServices.SourceOf, FServices.Index, ReadText, FServices.EnsureUnit),
    TLspImplementations.Create(FServices.Documents, FServices.SourceOf, FServices.Index, FServices.EnsureUnit));
end;

procedure TShellAnalysis.CreateEditorViews;
var
  mRuleDepths: IRuleInheritanceDepths;
  mDepths: ILspInheritanceDepths;
  mHints: TLspInlayHints;
  mCodeLens: TLspCodeLens;
  mMetrics: TLspMetrics;
begin
  // Vererbungstiefe (#980) für Code Lens und die Metrik-Linse des Plugins: gerechnet von den Prüfregeln, über den
  // Host-Adapter.
  mRuleDepths := TRuleInheritanceDepths.Create(FServices.SourceOf);
  mDepths := TLspInheritanceDepthsAdapter.Wrap(mRuleDepths);
  mHints := TLspInlayHints.Create(FServices.Documents, FServices.SourceOf, FServices.Index, ReadText,
    FServices.SettingsFor, FServices.EnsureUnit);
  // Marke „braucht kein Self“ (#686): Editing meldet die Stellen an, Lsp kennt Editing nicht.
  mHints.MethodMarkers := MethodWithoutSelfMarkers();
  mCodeLens := TLspCodeLens.Create(FServices.Documents, FServices.SourceOf, FServices.Index, ReadText,
    FServices.ProjectFiles,
    FServices.EnsureUnit);
  mCodeLens.MetricsSourceFor := FServices.MetricsSourceFor;
  mCodeLens.InheritanceDepths := mDepths;
  mMetrics := TLspMetrics.Create(FServices.MetricsSourceFor, ReadText, FServices.SourceOf);
  // Vererbungstiefe in der Metrik-Linse des Plugins (#980).
  mMetrics.Index := FServices.Index;
  mMetrics.InheritanceDepths := mDepths;
  FReports := TArray<IServerCommandFeature>.Create(mMetrics,
    TLspTodos.Create(FServices.MetricsSourceFor, ReadText));
  FViews := FViews + TArray<INamespaceFeature>.Create(mHints, mCodeLens,
    TLspSemanticTokens.Create(FServices.Documents, FServices.SourceOf, FServices.Index, FServices.EnsureUnit));
end;

procedure TShellAnalysis.Attach(ADispatcher: TJsonRpcDispatcher);
var
  mView: INamespaceFeature;
begin
  for mView in FViews do
  begin
    mView.Attach(ADispatcher);
  end;
end;

procedure TShellAnalysis.RegisterReportCommands(ACommands: TLspCommands);
var
  mReport: IServerCommandFeature;
begin
  for mReport in FReports do
  begin
    mReport.RegisterCommands(ACommands);
  end;
end;

procedure TShellAnalysis.SetNamespaces(const ANamespaces: TArray<string>);
var
  mView: INamespaceFeature;
begin
  for mView in FViews do
  begin
    mView.Namespaces := ANamespaces;
  end;
end;

end.
