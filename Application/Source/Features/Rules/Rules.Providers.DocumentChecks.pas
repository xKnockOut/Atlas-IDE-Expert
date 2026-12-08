unit Rules.Providers.DocumentChecks;

// Anbieter von IRuleDocumentChecks (Rules.Contract.Api) für die Diagnose im Editor: Das Umfeld je
// Datei liefert die Komposition (TRuleContextProvider); daraus kommen Syntaxfehler und Sprachmerkmale als Treffer
// (TFileChecker), die Treffer der Prüfregeln über den gemeinsamen Speicher ohne die Baseline (#97) und die
// Schalter für die Darstellung auffälliger uses (#1135, #1136).

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract.Api,
  Rules.CheckContext;

type
  TRuleDocumentChecks = class(TInterfacedObject, IRuleDocumentChecks)
  private
    FProvider: TRuleContextProvider;
    FCatalog: IRuleCatalogInfo;
  public
    /// <summary>AProvider nil = nie ein Umfeld; ACatalog für die Anzeige der Treffer, nil = ohne.</summary>
    constructor Create(const AProvider: TRuleContextProvider; const ACatalog: IRuleCatalogInfo);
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
    function SyntaxFindings(const ADocument: ITextDocument; const ADefines: TArray<string>): TArray<TRuleFinding>;
    function LanguageFeatureFindings(const ADocument: ITextDocument; const ADefines: TArray<string>;
      const ADelphiVersion: string; const AInactive: TArray<TTextRange>): TArray<TRuleFinding>;
    function RuleFindings(const ADocument: ITextDocument; const ADefines: TArray<string>;
      const AInterim: TRuleInterim): TArray<TRuleFinding>;
    function UnusedUsesShown: Boolean;
    function OnlyImplementationShown: Boolean;
    function Catalog: IRuleCatalogInfo;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Engine,
  Rules.Checker,
  Atlas.Common.Findings.Scopes,
  Rules.Builtin.DeadCode;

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

/// <summary>AFindings ohne die bekannten der Baseline von AContext; Routinen aus ATree für deren Schlüssel.
/// </summary>
function WithoutBaseline(const AContext: TRuleCheckContext; const AText: string; ATree: TSyntaxTree;
  const AFindings: TArray<TRuleFinding>): TArray<TRuleFinding>;
begin
  Result := AFindings;
  if AContext.Baseline <> nil then
  begin
    Result := AContext.Baseline.Filter(AContext.RelativePath, AText, TFindingScopes.FromTree(ATree), AFindings);
  end;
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
        AInterim(WithoutBaseline(AContext, AText, ATree.Tree, AFindings));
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
  Result := WithoutBaseline(FContext, mText, mTree.Tree,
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
