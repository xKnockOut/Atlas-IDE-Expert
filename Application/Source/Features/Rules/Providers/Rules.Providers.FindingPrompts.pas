/// <summary>Anbieter von IRuleFindingPrompts: Aufträge an KI-Assistenten zu einem oder mehreren Befunden.</summary>
/// <remarks>
/// Anbieter von IRuleFindingPrompts (Rules.Contract.Api): Auftrag zu einem Befund über
/// TFindingPrompt.Markdown mit dem deutschen Regelkatalog wie bisher bei explain_finding, Auftrag aus mehreren Befunden
/// über TFindingPrompt.Many mit dem gemeinsamen Regelkatalog und dem üblichen Ausschnitt.
/// </remarks>
unit Rules.Providers.FindingPrompts;

interface

uses
  Atlas.Common.Findings.Contract,
  Rules.Contract.Api;

type
  TRuleFindingPromptsProvider = class(TInterfacedObject, IRuleFindingPrompts)
  public
    /// <inheritdoc/>
    function MarkdownOf(const AFinding: TRuleFinding; const AFileName, AText: string): string;
    /// <inheritdoc/>
    function Markdown(const AItems: TArray<TFindingPromptItem>; ALimit: Integer): string;
    /// <inheritdoc/>
    function DefaultLimit: Integer;
  end;

implementation

uses
  Rules.Internals.Catalog,
  Rules.Internals.Prompt;

{ TRuleFindingPromptsProvider }

function TRuleFindingPromptsProvider.MarkdownOf(const AFinding: TRuleFinding; const AFileName, AText: string): string;
var
  mCatalog: TRuleCatalog;
begin
  mCatalog := TFindingPrompt.GermanCatalog;
  try
    Result := TFindingPrompt.Markdown(AFinding, AFileName, AText, mCatalog);
  finally
    mCatalog.Free;
  end;
end;

function TRuleFindingPromptsProvider.Markdown(const AItems: TArray<TFindingPromptItem>; ALimit: Integer): string;
begin
  Result := TFindingPrompt.Many(AItems, TFindingPrompt.SharedCatalog, TFindingPrompt.cDefaultContext, ALimit);
end;

function TRuleFindingPromptsProvider.DefaultLimit: Integer;
begin
  Result := TFindingPrompt.cDefaultLimit;
end;

end.
