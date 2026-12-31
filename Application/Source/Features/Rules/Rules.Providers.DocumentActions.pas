/// <summary>Anbieter von IRuleCodeActions: Code-Aktionen im Editor aus Syntaxfehlern und Regeltreffern.</summary>
/// <remarks>
/// Anbieter von IRuleCodeActions (Rules.Contract.Api) für die Code-Aktionen im Editor: Das Umfeld je
/// Datei liefert die Komposition (TRuleContextProvider) wie bei der Diagnose. Daraus kommen die Syntaxfehler mit
/// Korrektur (#1022), die Treffer der Prüfregeln aus dem gemeinsamen Speicher (#1761, #2008), ihre Korrekturen
/// (TRuleCodeActions) und der Auftrag für KI-Assistenten (TFindingPrompt).
/// </remarks>
unit Rules.Providers.DocumentActions;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract.Api,
  Rules.Contract.CheckContext;

type
  TRuleCodeActionsProvider = class(TInterfacedObject, IRuleCodeActions)
  private
    FProvider: TRuleContextProvider;
  public
    /// <summary>AProvider nil = nie ein Umfeld.</summary>
    constructor Create(const AProvider: TRuleContextProvider);
    /// <inheritdoc/>
    function ForDocument(const AUri: string; const ACancelled: TRuleCancelled): IRuleDocumentActions;
  end;

implementation

uses
  Rules.Internals.DocumentActions,
  Rules.Internals.CheckContext;

{ TRuleCodeActionsProvider }

constructor TRuleCodeActionsProvider.Create(const AProvider: TRuleContextProvider);
begin
  inherited Create;
  FProvider := AProvider;
end;

function TRuleCodeActionsProvider.ForDocument(const AUri: string;
  const ACancelled: TRuleCancelled): IRuleDocumentActions;
var
  mContext: TRuleCheckContext;
begin
  TRuleContexts.Lookup(FProvider, AUri, mContext);
  Result := TRuleDocumentActions.Create(mContext, ACancelled);
end;

end.
