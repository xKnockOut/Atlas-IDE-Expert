unit Demo.Clean;

// Demo-Projekt des Selbsttests (#3638): eine Unit ohne Befunde. Das Szenario "problems.clean" erwartet für sie eine
// leere Liste; was hier hineinkommt, muss ohne Befund bleiben.

interface

/// <summary>Zählt, wie oft AChar in AText vorkommt.</summary>
function CountChar(const AText: string; AChar: Char): Integer;

implementation

function CountChar(const AText: string; AChar: Char): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = AChar then
    begin
      Inc(Result);
    end;
  end;
end;

end.
