unit Atlas.Tests.SymbolIndex;

// Testhilfe: Symbolindex aus Quelltexten im Speicher, auch einer, der Suchen nach Nachfahren zählt.

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex;

type
  TTestIndex = record
  public
    /// <summary>Index mit den Units AUnits als Paare aus Quelltext und Dateiname.</summary>
    class function Build(const AUnits: array of string): ISymbolIndex; static;
  end;

  /// <summary>Zählt die Fragen nach Nachfahren: So viel Arbeit macht eine Suche nach Umsetzungen, unabhängig von der
  /// Geschwindigkeit des Rechners.</summary>
  TCountingIndex = class(TSymbolIndex, ISymbolIndex)
  private
    FSearches: Integer;
  public
    function Descendants(const ATypeName: string): TArray<TSymbolLocation>;
    property Searches: Integer read FSearches;
  end;

implementation

uses
  Atlas.Common.Index.Extractor;

{ TTestIndex }

class function TTestIndex.Build(const AUnits: array of string): ISymbolIndex;
var
  mIndex: Integer;
begin
  Result := TSymbolIndex.Create;
  mIndex := 0;
  while mIndex < High(AUnits) do
  begin
    Result.AddUnit(TIndexExtractor.ExtractText(AUnits[mIndex], AUnits[mIndex + 1], nil));
    Inc(mIndex, 2);
  end;
end;

{ TCountingIndex }

function TCountingIndex.Descendants(const ATypeName: string): TArray<TSymbolLocation>;
begin
  Inc(FSearches);
  Result := inherited Descendants(ATypeName);
end;

end.
