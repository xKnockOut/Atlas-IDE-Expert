/// <summary>Stellt die Paaranalyse je Zeile als IAtlasPairAnalysis bereit (#514).</summary>
unit Atlas.IDE.Editor.Structure.Providers.PairLines;

interface

uses
  Atlas.IDE.Editor.Structure.Contract.PairLines;

type
  TAtlasPairAnalysisProvider = class(TInterfacedObject, IAtlasPairAnalysis)
  public
    /// <inheritdoc/>
    function Analyze(const ASource: TAtlasPairSource): IAtlasPairLines;
  end;

implementation

uses
  Atlas.IDE.Editor.Structure.Internals.PairLines;

{ TAtlasPairAnalysisProvider }

function TAtlasPairAnalysisProvider.Analyze(const ASource: TAtlasPairSource): IAtlasPairLines;
begin
  Result := TAtlasPairLines.Create(ASource);
end;

end.
