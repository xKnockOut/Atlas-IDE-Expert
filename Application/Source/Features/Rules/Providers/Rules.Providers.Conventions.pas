/// <summary>Anbieter von IRuleConventions: Projektkonventionen mit den Regeln des Hosts und dem deutschen
/// Katalog.</summary>
/// <remarks>
/// Anbieter von IRuleConventions (Rules.Contract.Api): TRuleConventions mit den Regeln, die der Host
/// beim Anlegen mitgibt, und dem deutschen Regelkatalog wie bisher bei der MCP-Ressource atlas://conventions.
/// </remarks>
unit Rules.Providers.Conventions;

interface

uses
  Atlas.Common.Configuration.Contract,
  Rules.Contract,
  Rules.Contract.Api;

type
  TRuleConventionsProvider = class(TInterfacedObject, IRuleConventions)
  private
    FRules: TArray<IRule>;
  public
    /// <summary>Konventionen über die Regeln ARules.</summary>
    constructor Create(const ARules: TArray<IRule>);
    /// <inheritdoc/>
    function Markdown(const ASettings: TServerSettings): string;
  end;

implementation

uses
  Rules.Internals.Catalog,
  Rules.Internals.Prompt,
  Rules.Internals.Conventions;

{ TRuleConventionsProvider }

constructor TRuleConventionsProvider.Create(const ARules: TArray<IRule>);
begin
  inherited Create;
  FRules := ARules;
end;

function TRuleConventionsProvider.Markdown(const ASettings: TServerSettings): string;
var
  mCatalog: TRuleCatalog;
begin
  mCatalog := TFindingPrompt.GermanCatalog;
  try
    Result := TRuleConventions.Markdown(FRules, ASettings, mCatalog);
  finally
    mCatalog.Free;
  end;
end;

end.
