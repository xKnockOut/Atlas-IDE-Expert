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

implementation

uses
  Rules.Internals.DocumentCheck,
  System.SysUtils,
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

end.
