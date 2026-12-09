unit Demo.Findings;

// Demo-Projekt des Selbsttests (#3638): eine Unit mit gewollten Befunden. Die Szenarien "problems.*" erwarten sie;
// wer hier etwas ändert, zieht die Szenarien nach. Die Befunde sind Absicht und kein Fehler im Repository.

interface

/// <summary>Gibt die Summe zurück; AUnused wird nie gelesen.</summary>
function SumUp(const AFirst, ASecond, AUnused: Integer): Integer;

implementation

function SumUp(const AFirst, ASecond, AUnused: Integer): Integer;
var
  mNeverUsed: Integer;
begin
  Result := AFirst + ASecond;
end;

end.
