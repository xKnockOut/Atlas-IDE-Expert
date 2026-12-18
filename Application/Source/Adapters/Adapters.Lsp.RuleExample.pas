/// <summary>Adapter zwischen Rules und Lsp: atlas.server.ruleExample holt den Vorschlag von den Prüfregeln.</summary>
/// <remarks>
/// Host-Adapter zwischen Rules und Lsp: atlas.server.ruleExample fragt ILspRuleExample; den Vorschlag liefern die
/// Prüfregeln über IRuleWorkspaceExample (#2609). Erzeugt nur in Shell.Composition.*; kennt nur die beiden Contracts.
/// </remarks>
unit Adapters.Lsp.RuleExample;

interface

uses
  Lsp.Contract,
  Rules.Contract.Api;

type
  /// <summary>ILspRuleExample über die API der Prüfregeln.</summary>
  TLspRuleExampleAdapter = class(TInterfacedObject, ILspRuleExample)
  private
    FExample: IRuleWorkspaceExample;
  public
    /// <summary>Adapter um die Vorschläge AExample der Prüfregeln.</summary>
    constructor Create(const AExample: IRuleWorkspaceExample);
    /// <inheritdoc/>
    function Suggest(const AFileName: string; ALine, ACharacter: Integer;
      out ASuggestion: TLspRuleExampleSuggestion): Boolean;
    /// <summary>Adapter über AExample; nil ohne.</summary>
    class function Wrap(const AExample: IRuleWorkspaceExample): ILspRuleExample; static;
  end;

implementation

const
  cKindNames: array[TRuleExampleKind] of string = ('none', 'symbol', 'uses');

constructor TLspRuleExampleAdapter.Create(const AExample: IRuleWorkspaceExample);
begin
  inherited Create;
  FExample := AExample;
end;

function TLspRuleExampleAdapter.Suggest(const AFileName: string; ALine, ACharacter: Integer;
  out ASuggestion: TLspRuleExampleSuggestion): Boolean;
var
  mSuggestion: TRuleExampleSuggestion;
begin
  ASuggestion := Default(TLspRuleExampleSuggestion);
  Result := FExample.Suggest(AFileName, ALine, ACharacter, mSuggestion);
  ASuggestion.Kind := cKindNames[mSuggestion.Kind];
  ASuggestion.Name := mSuggestion.Name;
  ASuggestion.Written := mSuggestion.Written;
  ASuggestion.SymbolKind := mSuggestion.SymbolKind;
  ASuggestion.FirstArgument := mSuggestion.FirstArgument;
  ASuggestion.Overloads := mSuggestion.Overloads;
  ASuggestion.DeclaringUnit := mSuggestion.DeclaringUnit;
end;

class function TLspRuleExampleAdapter.Wrap(const AExample: IRuleWorkspaceExample): ILspRuleExample;
begin
  Result := nil;
  if AExample <> nil then
  begin
    Result := TLspRuleExampleAdapter.Create(AExample);
  end;
end;

end.
