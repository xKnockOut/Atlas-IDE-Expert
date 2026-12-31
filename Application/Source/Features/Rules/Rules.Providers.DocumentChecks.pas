/// <summary>Anbieter von IRuleDocumentChecks: Diagnose im Editor aus Syntaxfehlern, Sprachmerkmalen und
/// Regeltreffern.</summary>
/// <remarks>
/// Anbieter von IRuleDocumentChecks (Rules.Contract.Api) für die Diagnose im Editor: Das Umfeld je
/// Datei liefert die Komposition (TRuleContextProvider); daraus kommen Syntaxfehler und Sprachmerkmale als Treffer
/// (TFileChecker), die Treffer der Prüfregeln über den gemeinsamen Speicher ohne die Baseline (#97) und die
/// Schalter für die Darstellung auffälliger uses (#1135, #1136).
/// </remarks>
unit Rules.Providers.DocumentChecks;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract.Api,
  Rules.Contract.CheckContext;

type
  TRuleDocumentChecks = class(TInterfacedObject, IRuleDocumentChecks)
  private
    FProvider: TRuleContextProvider;
    FCatalog: IRuleCatalogInfo;
  public
    /// <summary>AProvider nil = nie ein Umfeld; ACatalog für die Anzeige der Treffer, nil = ohne.</summary>
    constructor Create(const AProvider: TRuleContextProvider; const ACatalog: IRuleCatalogInfo);
    /// <inheritdoc/>
    function ForDocument(const AUri: string; const ACancelled: TRuleCancelled): IRuleDocumentCheck;
  end;

  /// <summary>Prüfung eines Dokuments über das Umfeld AContext.</summary>
  TRuleDocumentCheck = class(TInterfacedObject, IRuleDocumentCheck)
  private
    FContext: TRuleCheckContext;
    FHasContext: Boolean;
    FCatalog: IRuleCatalogInfo;
    function RuleOn(const ARuleId: string): Boolean;
  public
    /// <summary>AHasContext False: Vorgaben, keine Regeln.</summary>
    constructor Create(const AContext: TRuleCheckContext; AHasContext: Boolean; const ACatalog: IRuleCatalogInfo);
    /// <inheritdoc/>
    function SyntaxFindings(const ADocument: ITextDocument; const ADefines: TArray<string>): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function LanguageFeatureFindings(const ADocument: ITextDocument; const ADefines: TArray<string>;
      const ADelphiVersion: string; const AInactive: TArray<TTextRange>): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function RuleFindings(const ADocument: ITextDocument; const ADefines: TArray<string>;
      const AInterim: TRuleInterim): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function UnusedUsesShown: Boolean;
    /// <inheritdoc/>
    function OnlyImplementationShown: Boolean;
    /// <inheritdoc/>
    function Catalog: IRuleCatalogInfo;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.TreeCache,
  Rules.Internals.Engine,
  Rules.Internals.Checker,
  Rules.Internals.Builtin.DeadCode,
  Rules.Internals.CheckContext;

{ TRuleDocumentChecks }

constructor TRuleDocumentChecks.Create(const AProvider: TRuleContextProvider; const ACatalog: IRuleCatalogInfo);
begin
  inherited Create;
  FProvider := AProvider;
  FCatalog := ACatalog;
end;

function TRuleDocumentChecks.ForDocument(const AUri: string; const ACancelled: TRuleCancelled): IRuleDocumentCheck;
var
  mContext: TRuleCheckContext;
  mHasContext: Boolean;
begin
  mHasContext := TRuleContexts.Lookup(FProvider, AUri, mContext);
  mContext.Cancelled := ACancelled;
  Result := TRuleDocumentCheck.Create(mContext, mHasContext, FCatalog);
end;

{ TRuleDocumentCheck }

constructor TRuleDocumentCheck.Create(const AContext: TRuleCheckContext; AHasContext: Boolean;
  const ACatalog: IRuleCatalogInfo);
begin
  inherited Create;
  FContext := AContext;
  FHasContext := AHasContext;
  FCatalog := ACatalog;
end;

function TRuleDocumentCheck.SyntaxFindings(const ADocument: ITextDocument;
  const ADefines: TArray<string>): TArray<TRuleFinding>;
begin
  Result := TFileChecker.SyntaxFindings(TSyntaxTreeCache.GetFor(ADocument, ADefines).Tree.Diagnostics,
    FContext.Settings);
end;

function TRuleDocumentCheck.LanguageFeatureFindings(const ADocument: ITextDocument;
  const ADefines: TArray<string>; const ADelphiVersion: string; const AInactive: TArray<TTextRange>): TArray<TRuleFinding>;
var
  mTree: ISharedSyntaxTree;
begin
  mTree := TSyntaxTreeCache.GetFor(ADocument, ADefines);
  Result := TFileChecker.LanguageFeatureFindings(mTree.Tree, FContext.Settings, ADelphiVersion, AInactive);
end;

/// <summary>AInterim mit den Treffern ohne die Baseline von AContext; nil bleibt nil.</summary>
function InterimWithoutBaseline(const AContext: TRuleCheckContext; const AText: string; const ATree: ISharedSyntaxTree;
  const AInterim: TRuleInterim): TRuleInterim;
begin
  Result := nil;
  if Assigned(AInterim) then
  begin
    Result :=
      procedure(const AFindings: TArray<TRuleFinding>)
      begin
        AInterim(AContext.WithoutBaseline(AText, ATree.Tree, AFindings));
      end;
  end;
end;

function TRuleDocumentCheck.RuleFindings(const ADocument: ITextDocument; const ADefines: TArray<string>;
  const AInterim: TRuleInterim): TArray<TRuleFinding>;
var
  mTree: ISharedSyntaxTree;
  mText: string;
  mContext: TRuleCheckContext;
begin
  if Length(FContext.Rules) = 0 then
  begin
    Exit(nil);
  end;
  // Derselbe Baum wie bei der Diagnose (nur aktive Zweige, #845): aus dem gemeinsamen Zwischenspeicher.
  mTree := TSyntaxTreeCache.GetFor(ADocument, ADefines);
  mText := ADocument.Text;
  mContext := FContext;
  mContext.Interim := InterimWithoutBaseline(FContext, mText, mTree, AInterim);
  Result := FContext.WithoutBaseline(mText, mTree.Tree,
    mContext.SharedFindings(mText, mTree.Tree, FContext.Cancelled));
end;

/// <summary>Ist die Regel ARuleId für die Datei an (Einstellungen, exclude, Gruppen)? Ohne Umfeld ja.</summary>
function TRuleDocumentCheck.RuleOn(const ARuleId: string): Boolean;
begin
  Result := not FHasContext or TRuleEngine.RuleOn(ARuleId, FContext.Settings, FContext.RelativePath,
    ChangeFileExt(ExtractFileName(FContext.FileName), ''));
end;

function TRuleDocumentCheck.UnusedUsesShown: Boolean;
begin
  Result := RuleOn(cUnusedUsesRuleId);
end;

function TRuleDocumentCheck.OnlyImplementationShown: Boolean;
begin
  Result := RuleOn(cUsesOnlyInImplementationRuleId);
end;

function TRuleDocumentCheck.Catalog: IRuleCatalogInfo;
begin
  Result := FCatalog;
end;

end.
