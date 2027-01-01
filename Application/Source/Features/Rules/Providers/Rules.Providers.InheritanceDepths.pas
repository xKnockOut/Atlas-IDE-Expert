/// <summary>Anbieter von IRuleInheritanceDepths: Vererbungstiefen wie die Regel metric-inheritance-depth.</summary>
/// <remarks>
/// Anbieter von IRuleInheritanceDepths (Rules.Contract.Api): dieselbe Rechnung wie die Regel
/// metric-inheritance-depth (TMetricRules.InheritanceDepths) über den Syntaxbaum aus dem Zwischenspeicher.
/// </remarks>
unit Rules.Providers.InheritanceDepths;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Metrics.Contract,
  Rules.Contract.Api;

type
  TRuleInheritanceDepths = class(TInterfacedObject, IRuleInheritanceDepths)
  private
    FSourceOf: TPascalSourceFunc;
  public
    /// <summary>Vererbungstiefen mit den Symbolen je Datei aus ASourceOf; nil = Vordefinitionen.</summary>
    constructor Create(const ASourceOf: TPascalSourceFunc);
    /// <inheritdoc/>
    function Depths(const AFileName, AText: string; const AIndex: ISymbolIndex): TArray<TStructureMetrics>;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Extractor,
  Rules.Internals.Builtin.Metrics;

{ TRuleInheritanceDepths }

constructor TRuleInheritanceDepths.Create(const ASourceOf: TPascalSourceFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
end;

function TRuleInheritanceDepths.Depths(const AFileName, AText: string;
  const AIndex: ISymbolIndex): TArray<TStructureMetrics>;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.ParseFile(AFileName, AText, FSourceOf);
  try
    Result := TMetricRules.InheritanceDepths(mTree, AIndex, TIndexExtractor.Extract(mTree, AFileName));
  finally
    mTree.Free;
  end;
end;

end.
