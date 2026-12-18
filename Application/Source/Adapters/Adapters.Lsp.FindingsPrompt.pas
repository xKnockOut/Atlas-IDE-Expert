/// <summary>Adapter zwischen Rules und Lsp: atlas.server.findingsPrompt holt den Auftragstext der Prüfregeln.</summary>
/// <remarks>
/// Host-Adapter zwischen Rules und Lsp: atlas.server.findingsPrompt fragt ILspFindingsPrompt; den Text liefern die
/// Prüfregeln über IRuleFindingPrompts. Erzeugt nur in Shell.Composition.*; kennt nur die beiden Contracts.</remarks>
unit Adapters.Lsp.FindingsPrompt;

interface

uses
  Atlas.Common.Findings.Contract,
  Lsp.Contract,
  Rules.Contract.Api;

type
  /// <summary>ILspFindingsPrompt über die API der Prüfregeln.</summary>
  TLspFindingsPromptAdapter = class(TInterfacedObject, ILspFindingsPrompt)
  private
    FPrompts: IRuleFindingPrompts;
  public
    /// <summary>Adapter um die Auftragstexte APrompts der Prüfregeln.</summary>
    constructor Create(const APrompts: IRuleFindingPrompts);
    /// <inheritdoc/>
    function Markdown(const AItems: TArray<TFindingPromptItem>; ALimit: Integer): string;
    /// <inheritdoc/>
    function DefaultLimit: Integer;
    /// <summary>Adapter über APrompts; nil ohne.</summary>
    class function Wrap(const APrompts: IRuleFindingPrompts): ILspFindingsPrompt; static;
  end;

implementation

constructor TLspFindingsPromptAdapter.Create(const APrompts: IRuleFindingPrompts);
begin
  inherited Create;
  FPrompts := APrompts;
end;

function TLspFindingsPromptAdapter.Markdown(const AItems: TArray<TFindingPromptItem>; ALimit: Integer): string;
begin
  Result := FPrompts.Markdown(AItems, ALimit);
end;

function TLspFindingsPromptAdapter.DefaultLimit: Integer;
begin
  Result := FPrompts.DefaultLimit;
end;

class function TLspFindingsPromptAdapter.Wrap(const APrompts: IRuleFindingPrompts): ILspFindingsPrompt;
begin
  Result := nil;
  if APrompts <> nil then
  begin
    Result := TLspFindingsPromptAdapter.Create(APrompts);
  end;
end;

end.
