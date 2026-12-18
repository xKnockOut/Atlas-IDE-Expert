/// <summary>Adapter zwischen Rules und Lsp: Vererbungstiefe für Code Lens und atlas.server.metrics aus den
/// Prüfregeln.</summary>
/// <remarks>
/// Host-Adapter zwischen Rules und Lsp: Code Lens und atlas.server.metrics zeigen die Vererbungstiefe (#980) über
/// ILspInheritanceDepths; gerechnet wird sie wie bei der Regel metric-inheritance-depth über IRuleInheritanceDepths.
/// Erzeugt nur in Shell.Composition.*; kennt nur die beiden Contracts.</remarks>
unit Adapters.Lsp.InheritanceDepths;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Metrics.Contract,
  Lsp.Contract,
  Rules.Contract.Api;

type
  /// <summary>ILspInheritanceDepths über die API der Prüfregeln.</summary>
  TLspInheritanceDepthsAdapter = class(TInterfacedObject, ILspInheritanceDepths)
  private
    FDepths: IRuleInheritanceDepths;
  public
    /// <summary>Adapter um die Berechnung ADepths der Prüfregeln; nil liefert keine Tiefen.</summary>
    constructor Create(const ADepths: IRuleInheritanceDepths);
    /// <inheritdoc/>
    function Depths(const AFileName, AText: string; const AIndex: ISymbolIndex): TArray<TStructureMetrics>;
    /// <summary>Adapter über ADepths; nil ohne.</summary>
    class function Wrap(const ADepths: IRuleInheritanceDepths): ILspInheritanceDepths; static;
  end;

implementation

{ TLspInheritanceDepthsAdapter }

constructor TLspInheritanceDepthsAdapter.Create(const ADepths: IRuleInheritanceDepths);
begin
  inherited Create;
  FDepths := ADepths;
end;

function TLspInheritanceDepthsAdapter.Depths(const AFileName, AText: string;
  const AIndex: ISymbolIndex): TArray<TStructureMetrics>;
begin
  Result := nil;
  if FDepths <> nil then
  begin
    Result := FDepths.Depths(AFileName, AText, AIndex);
  end;
end;

class function TLspInheritanceDepthsAdapter.Wrap(const ADepths: IRuleInheritanceDepths): ILspInheritanceDepths;
begin
  Result := nil;
  if ADepths <> nil then
  begin
    Result := TLspInheritanceDepthsAdapter.Create(ADepths);
  end;
end;

end.
