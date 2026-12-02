unit Atlas.IDE.Search.Find.TestSupport;

// Gemeinsame Hilfen der Such-Tests (Atlas.IDE.Search.Find.*.Tests).

interface

uses
  Atlas.IDE.Search.Find.Matching,
  Atlas.IDE.Search.Find.Contract;

/// <summary>"Zeile:Zeichen+Länge" je Treffer, durch Leerzeichen getrennt.</summary>
function Describe(const AHits: TArray<TAtlasSearchHit>): string;

implementation

uses
  System.SysUtils;

function Describe(const AHits: TArray<TAtlasSearchHit>): string;
var
  mHit: TAtlasSearchHit;
begin
  Result := '';
  for mHit in AHits do
  begin
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + Format('%d:%d+%d', [mHit.Line, mHit.Character, mHit.Length]);
  end;
end;

end.
