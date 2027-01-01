/// <summary>Code-Aktionen eines Dokuments aus Syntaxfehlern und Regeltreffern.</summary>
/// <remarks>
/// Umsetzung von IRuleDocumentActions über das Umfeld der Datei: Syntaxfehler mit Korrektur (#1022), die Treffer der
/// Prüfregeln aus dem gemeinsamen Speicher (#1761, #2008), ihre Korrekturen (TRuleCodeActions) und der Auftrag für
/// KI-Assistenten (TFindingPrompt). Der Anbieter Rules.Providers.DocumentActions legt sie je Dokument an.
/// </remarks>
unit Rules.Internals.DocumentActions;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract.Api,
  Rules.Contract.CheckContext;

type
  /// <summary>Aktionen eines Dokuments über das Umfeld AContext.</summary>
  TRuleDocumentActions = class(TInterfacedObject, IRuleDocumentActions)
  private
    FContext: TRuleCheckContext;
    FWaitCancelled: TRuleCancelled;
  public
    /// <summary>AWaitCancelled beendet nur das Warten auf einen fremden Lauf, nicht den eigenen.</summary>
    constructor Create(const AContext: TRuleCheckContext; const AWaitCancelled: TRuleCancelled);
    /// <inheritdoc/>
    function SyntaxFindings(const ADocument: ITextDocument): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function SharedRuleFindings(const ADocument: ITextDocument): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function CachedRuleFindings(const ADocument: ITextDocument; out AFindings: TArray<TRuleFinding>): Boolean;
    /// <inheritdoc/>
    function Fixes(const AFindings: TArray<TRuleFinding>; const ADocument: ITextDocument; const ARange: TTextRange;
      const AStyle: TFormatStyle; ATryFinally: Boolean): TArray<TCodeAction>;
    /// <inheritdoc/>
    function FixAll(const AFindings: TArray<TRuleFinding>; out AAction: TCodeAction): Boolean;
    /// <inheritdoc/>
    function UnitSummary(const ADocument: ITextDocument; out AFixable, ABaselined: Integer): Boolean;
    /// <inheritdoc/>
    function Prompt(const AFinding: TRuleFinding; const AFileName, AText: string): string;
    /// <inheritdoc/>
    function Index: ISymbolIndex;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Internals.Checker,
  Rules.Internals.CodeActions,
  Rules.Internals.Prompt,
  Rules.Internals.CheckContext;

{ TRuleDocumentActions }

constructor TRuleDocumentActions.Create(const AContext: TRuleCheckContext; const AWaitCancelled: TRuleCancelled);
begin
  inherited Create;
  FContext := AContext;
  FWaitCancelled := AWaitCancelled;
end;

function TRuleDocumentActions.SyntaxFindings(const ADocument: ITextDocument): TArray<TRuleFinding>;
begin
  Result := TFileChecker.SyntaxFindings(TSyntaxTreeCache.Get(ADocument, FContext.Services.SourceOf).Tree.Diagnostics,
    FContext.Settings);
end;

function TRuleDocumentActions.SharedRuleFindings(const ADocument: ITextDocument): TArray<TRuleFinding>;
begin
  if Length(FContext.Rules) = 0 then
  begin
    Exit(nil);
  end;
  Result := FContext.SharedFindings(ADocument.Text, TSyntaxTreeCache.Get(ADocument, FContext.Services.SourceOf).Tree,
    FWaitCancelled);
end;

function TRuleDocumentActions.CachedRuleFindings(const ADocument: ITextDocument;
  out AFindings: TArray<TRuleFinding>): Boolean;
begin
  AFindings := nil;
  if Length(FContext.Rules) = 0 then
  begin
    Exit(True);
  end;
  Result := FContext.CachedFindings(ADocument.Text, TSyntaxTreeCache.Get(ADocument, FContext.Services.SourceOf).Tree,
    FWaitCancelled,
    AFindings);
end;

function TRuleDocumentActions.Fixes(const AFindings: TArray<TRuleFinding>; const ADocument: ITextDocument;
  const ARange: TTextRange; const AStyle: TFormatStyle; ATryFinally: Boolean): TArray<TCodeAction>;
begin
  if ATryFinally then
  begin
    Result := TRuleCodeActions.ForRange(AFindings, ADocument.Text,
      TSyntaxTreeCache.Get(ADocument, FContext.Services.SourceOf).Tree, ARange,
      AStyle);
  end
  else
  begin
    Result := TRuleCodeActions.ForFindings(AFindings, ADocument.Text, ARange);
  end;
end;

function TRuleDocumentActions.FixAll(const AFindings: TArray<TRuleFinding>; out AAction: TCodeAction): Boolean;
begin
  Result := TRuleCodeActions.FixAll(AFindings, AAction);
end;

function TRuleDocumentActions.UnitSummary(const ADocument: ITextDocument; out AFixable, ABaselined: Integer): Boolean;
var
  mAll, mShown: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  AFixable := 0;
  ABaselined := 0;
  Result := CachedRuleFindings(ADocument, mAll);
  if not Result then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.Get(ADocument, FContext.Services.SourceOf).Tree;
  mShown := FContext.WithoutBaseline(ADocument.Text, mTree, mAll);
  ABaselined := Length(mAll) - Length(mShown);
  AFixable := TRuleCodeActions.FixableCount(SyntaxFindings(ADocument) + mShown);
end;

function TRuleDocumentActions.Prompt(const AFinding: TRuleFinding; const AFileName, AText: string): string;
begin
  Result := TFindingPrompt.Markdown(AFinding, AFileName, AText, TFindingPrompt.SharedCatalog);
end;

function TRuleDocumentActions.Index: ISymbolIndex;
begin
  Result := FContext.Services.Index;
end;

end.
