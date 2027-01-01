/// <summary>Gemeinsames der Tests zum Falten großer Blöcke (#2795).</summary>
unit Atlas.IDE.Editor.Folds.TestSupport;

interface

uses
  Atlas.Plugin.Editor.Contract;

/// <summary>AEdits von hinten in AText einsetzen, damit die Versätze davor gelten.</summary>
function Applied(const AText: string; const AEdits: TAtlasTextEdits): string;

implementation

function Applied(const AText: string; const AEdits: TAtlasTextEdits): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := High(AEdits) downto 0 do
  begin
    Result := Copy(Result, 1, AEdits[mIndex].Start) + AEdits[mIndex].Insert +
      Copy(Result, AEdits[mIndex].Start + AEdits[mIndex].Count + 1, MaxInt);
  end;
end;

end.
