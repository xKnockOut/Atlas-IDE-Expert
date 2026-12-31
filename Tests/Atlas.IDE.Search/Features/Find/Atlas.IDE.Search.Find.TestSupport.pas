unit Atlas.IDE.Search.Find.TestSupport;

// Gemeinsame Hilfen der Such-Tests (Atlas.IDE.Search.Find.*.Tests).

interface

uses
  Atlas.IDE.Search.Find.Internals.Matching,
  Atlas.IDE.Search.Find.Contract;

/// <summary>"Zeile:Zeichen+Länge" je Treffer, durch Leerzeichen getrennt.</summary>
function Describe(const AHits: TArray<TAtlasSearchHit>): string;
/// <summary>Text nach dem Ersetzen aller Treffer von AQuery durch AReplace.</summary>
function ReplaceAll(const AText: string; const AQuery: TAtlasSearchQuery; const AReplace: string): string;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Search.Find.Internals.Replace;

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

function ReplaceAll(const AText: string; const AQuery: TAtlasSearchQuery; const AReplace: string): string;
var
  mLines: TArray<string>;
  mHits: TArray<TAtlasSearchHit>;
begin
  mLines := TTextLines.SplitLines(AText);
  mHits := TAtlasTextSearch.FindAll(mLines, AQuery.Text, AQuery.Options, TAtlasSearchArea.Whole(mLines));
  Result := TLspEdits.Apply(AText, TAtlasSearchReplace.Edits(mLines, mHits, AQuery, AReplace));
end;

end.
