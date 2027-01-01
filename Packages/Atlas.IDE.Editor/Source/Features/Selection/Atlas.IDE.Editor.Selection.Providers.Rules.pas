/// <summary>IAtlasSelectionRules über die Rechnung in Atlas.IDE.Editor.Selection.Internals.</summary>
/// <remarks>Die Composition des Features reicht die Instanz dem Hosting.</remarks>
unit Atlas.IDE.Editor.Selection.Providers.Rules;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Selection.Contract;

type
  /// <summary>Rechnung der Auswahl über die Internals.</summary>
  TAtlasSelectionRulesProvider = class(TInterfacedObject, IAtlasSelectionRules)
  public
    /// <inheritdoc/>
    function Expand(const AChain: TArray<TLspRange>; const ACurrent: TLspRange; out ANext: TLspRange): Boolean;
    /// <inheritdoc/>
    function Shrink(const AChain: TArray<TLspRange>; const ACurrent: TLspRange; out ANext: TLspRange): Boolean;
    /// <inheritdoc/>
    function ChainPosition(const ACurrent: TLspRange; AHasAnchor: Boolean;
      const AAnchor: TLspTextPosition): TLspTextPosition;
    /// <inheritdoc/>
    function Find(const ALines: TArray<string>; const ANeedle: string; const AFrom: TLspTextPosition;
      ABackward: Boolean; out AFound: TLspRange): Boolean;
  end;

implementation

uses
  Atlas.IDE.Editor.Selection.Internals.Search,
  Atlas.IDE.Editor.Selection.Internals.Steps;

{ TAtlasSelectionRulesProvider }

function TAtlasSelectionRulesProvider.Expand(const AChain: TArray<TLspRange>; const ACurrent: TLspRange;
  out ANext: TLspRange): Boolean;
begin
  Result := TAtlasSelectionSteps.Expand(AChain, ACurrent, ANext);
end;

function TAtlasSelectionRulesProvider.Shrink(const AChain: TArray<TLspRange>; const ACurrent: TLspRange;
  out ANext: TLspRange): Boolean;
begin
  Result := TAtlasSelectionSteps.Shrink(AChain, ACurrent, ANext);
end;

function TAtlasSelectionRulesProvider.ChainPosition(const ACurrent: TLspRange; AHasAnchor: Boolean;
  const AAnchor: TLspTextPosition): TLspTextPosition;
begin
  Result := TAtlasSelectionSteps.ChainPosition(ACurrent, AHasAnchor, AAnchor);
end;

function TAtlasSelectionRulesProvider.Find(const ALines: TArray<string>; const ANeedle: string;
  const AFrom: TLspTextPosition; ABackward: Boolean; out AFound: TLspRange): Boolean;
begin
  Result := TAtlasSelectionSearch.Find(ALines, ANeedle, AFrom, ABackward, AFound);
end;

end.
