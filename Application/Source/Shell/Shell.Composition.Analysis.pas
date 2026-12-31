/// <summary>Analysen am Quelltext: Signaturhilfe, Hierarchien, Auswirkungen, Datenfluss, Inlay-Hinweise, Code-Linsen
/// und Metriken.</summary>
/// <remarks>
/// Internals-Rolle Shell: Analysen am Quelltext. Signaturhilfe, Hierarchien, Auswirkungen, Datenfluss (#690),
/// Zugriffsketten (#865), Implementierungen, Inlay-Hinweise, Code-Linsen, Code-Metriken (#66), TODO-Übersicht
/// (#68) und semantische Hervorhebung. Die Komposition reicht Dokumente, Index, Quelltext, Projektdateien und
/// die Einstellungen der Arbeitsbereiche als Dienste herein.</remarks>
unit Shell.Composition.Analysis;

interface

uses
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.Commands,
  Atlas.Common.Semantics.References,
  Lsp.SignatureHelp,
  Lsp.Documentation,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.Impact,
  Lsp.DataFlow,
  Lsp.AccessChains,
  Lsp.Implementations,
  Lsp.InlayHints,
  Lsp.CodeLens,
  Lsp.Metrics,
  Lsp.Todos,
  Lsp.SemanticTokens;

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
    ProjectFiles: TReferenceFilesProvider;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Platzhalter von Format und eigenen Formatroutinen (#451).</summary>
    FormatRoutinesFor: TFormatRoutinesFunc;
    /// <summary>Einstellungen "hints" für die Doku am Rumpf in der Parameterhilfe (#2426).</summary>
    HintsFor: TDocHintsProvider;
    ReferenceSettingsFor: TReferenceSettingsProvider;
    ImpactOptionsFor: TImpactOptionsProvider;
    InlayHintSettingsFor: TInlayHintSettingsProvider;
    CodeLensMetricsFor: TCodeLensMetricsFunc;
    /// <summary>Einstellungen, Wurzel und Dateien des Projektmodells für Metriken und TODOs (#14).</summary>
    MetricsSourceFor: TLspMetricsSourceFunc;
  end;

  /// <summary>Analysen mit ihren Anfragen und den Befehlen der Metriken und TODOs.</summary>
  TShellAnalysis = class
  private
    FServices: TShellAnalysisServices;
    FSignatureHelp: TLspSignatureHelp;
    FHierarchies: THierarchies;
    FImpact: TImpactAnalysis;
    // Datenfluss „Woher/Wohin geht der Wert?“ (#690).
    FDataFlow: TLspDataFlow;
    // Zugriffsketten am Ausführungspunkt (#865).
    FAccessChains: TLspAccessChains;
    FImplementations: TLspImplementations;
    FInlayHints: TLspInlayHints;
    FCodeLens: TLspCodeLens;
    /// <summary>Code-Metriken (#66): Befehl atlas.server.metrics mit Zwischenspeicher je Datei.</summary>
    FMetrics: TLspMetrics;
    /// <summary>TODO-Übersicht (#68): Befehl atlas.server.todos.</summary>
    FTodos: TLspTodos;
    FSemanticTokens: TLspSemanticTokens;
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
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Lsp.Contract,
  Rules.Contract.Api,
  Rules.Providers.InheritanceDepths,
  Adapters.Lsp.InheritanceDepths,
  Editing.MethodWithoutSelf.Protocol,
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
      Result := TMethodWithoutSelfProtocol.MarkerPositions(AResolver, ATree, ATreeText, AFileName, ARange,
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
  FreeAndNil(FSemanticTokens);
  FreeAndNil(FCodeLens);
  FreeAndNil(FMetrics);
  FreeAndNil(FTodos);
  FreeAndNil(FInlayHints);
  FreeAndNil(FImplementations);
  FreeAndNil(FImpact);
  FreeAndNil(FAccessChains);
  FreeAndNil(FDataFlow);
  FreeAndNil(FHierarchies);
  FreeAndNil(FSignatureHelp);
  inherited Destroy;
end;

function TShellAnalysis.GetNamespaces: TArray<string>;
begin
  Result := FImpact.Namespaces;
end;

function TShellAnalysis.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FServices.ReadText(AFileName, AText);
end;

procedure TShellAnalysis.CreateReferenceViews;
begin
  FSignatureHelp := TLspSignatureHelp.Create(FServices.Documents, FServices.EditorIndex, ReadText,
    FServices.EnsureUnit);
  FSignatureHelp.FormatRoutinesFor := FServices.FormatRoutinesFor;
  FSignatureHelp.HintsFor := FServices.HintsFor;
  FHierarchies := THierarchies.Create(FServices.Documents, FServices.Index, ReadText, FServices.ProjectFiles,
    FServices.EnsureUnit);
  FHierarchies.SettingsFor := FServices.ReferenceSettingsFor;
  FImpact := TImpactAnalysis.Create(FServices.Documents, FServices.Index, ReadText, FServices.ProjectFiles,
    FServices.EnsureUnit);
  FImpact.OptionsFor := FServices.ImpactOptionsFor;
  FDataFlow := TLspDataFlow.Create(FServices.Documents, FServices.Index, ReadText, FServices.ProjectFiles,
    FServices.EnsureUnit);
  FAccessChains := TLspAccessChains.Create(FServices.Documents, FServices.Index, ReadText, FServices.EnsureUnit);
  FImplementations := TLspImplementations.Create(FServices.Documents, FServices.Index, FServices.EnsureUnit);
end;

procedure TShellAnalysis.CreateEditorViews;
var
  mRuleDepths: IRuleInheritanceDepths;
  mDepths: ILspInheritanceDepths;
begin
  // Vererbungstiefe (#980) für Code Lens und die Metrik-Linse des Plugins: gerechnet von den Prüfregeln, über den
  // Host-Adapter.
  mRuleDepths := TRuleInheritanceDepths.Create;
  mDepths := TLspInheritanceDepthsAdapter.Wrap(mRuleDepths);
  FInlayHints := TLspInlayHints.Create(FServices.Documents, FServices.Index, ReadText,
    FServices.InlayHintSettingsFor, FServices.EnsureUnit);
  // Marke „braucht kein Self“ (#686): Editing meldet die Stellen an, Lsp kennt Editing nicht.
  FInlayHints.MethodMarkers := MethodWithoutSelfMarkers();
  FCodeLens := TLspCodeLens.Create(FServices.Documents, FServices.Index, ReadText, FServices.ProjectFiles,
    FServices.EnsureUnit);
  FCodeLens.MetricsFor := FServices.CodeLensMetricsFor;
  FCodeLens.InheritanceDepths := mDepths;
  FMetrics := TLspMetrics.Create(FServices.MetricsSourceFor, ReadText);
  // Vererbungstiefe in der Metrik-Linse des Plugins (#980).
  FMetrics.Index := FServices.Index;
  FMetrics.InheritanceDepths := mDepths;
  FTodos := TLspTodos.Create(FServices.MetricsSourceFor, ReadText);
  FSemanticTokens := TLspSemanticTokens.Create(FServices.Documents, FServices.Index, FServices.EnsureUnit);
end;

procedure TShellAnalysis.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FSignatureHelp.Attach(ADispatcher);
  FHierarchies.Attach(ADispatcher);
  FImpact.Attach(ADispatcher);
  FDataFlow.Attach(ADispatcher);
  FAccessChains.Attach(ADispatcher);
  FImplementations.Attach(ADispatcher);
  FInlayHints.Attach(ADispatcher);
  FCodeLens.Attach(ADispatcher);
  FSemanticTokens.Attach(ADispatcher);
end;

procedure TShellAnalysis.RegisterReportCommands(ACommands: TLspCommands);
begin
  // Nebenläufig: Quelle unter der Sperre der Arbeitsbereiche, Zwischenspeicher des Sammlers threadsicher.
  ACommands.RegisterConcurrent(TLspMetrics.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FMetrics.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspTodos.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FTodos.Execute(AArguments);
    end);
end;

procedure TShellAnalysis.SetNamespaces(const ANamespaces: TArray<string>);
begin
  FSignatureHelp.Namespaces := ANamespaces;
  FHierarchies.Namespaces := ANamespaces;
  FImpact.Namespaces := ANamespaces;
  FDataFlow.Namespaces := ANamespaces;
  FAccessChains.Namespaces := ANamespaces;
  FImplementations.Namespaces := ANamespaces;
  FInlayHints.Namespaces := ANamespaces;
  FCodeLens.Namespaces := ANamespaces;
  FSemanticTokens.Namespaces := ANamespaces;
end;

end.
