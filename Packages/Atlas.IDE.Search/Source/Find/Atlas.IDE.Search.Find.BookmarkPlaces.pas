/// <summary>Treffer einer Suche über Dateien als Stellen einer Lesezeichengruppe.</summary>
/// <remarks>
/// Treffer einer Suche über Dateien als Stellen einer Lesezeichengruppe (#2557): je Treffer eine Stelle (Datei,
/// Zeile 0-basiert) für den Vertrag IAtlasBookmarkGroups (Atlas.IDE.Base.Foundation.BookmarkGroups), den das Modul
/// Lesezeichen erfüllt; mehrere Treffer in einer Zeile ergeben eine Stelle. Ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.Search.Find.BookmarkPlaces;

interface

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasSearchBookmarkPlaces = class
  public
    /// <summary>Stellen der Treffer in AResults, in der Reihenfolge der Dateien und Treffer.</summary>
    class function Places(const AResults: TArray<TAtlasFileHits>): TArray<TAtlasBookmarkGroupPlace>; static;
    /// <summary>Suchtext, an dem die Lesezeichen erkennen, ob eine Stelle erledigt ist; '' bei regulärem
    /// Ausdruck (der Text steht dann nicht wörtlich in der Zeile).</summary>
    class function SearchText(const AQuery: TAtlasSearchQuery): string; static;
  end;

implementation

class function TAtlasSearchBookmarkPlaces.Places(
  const AResults: TArray<TAtlasFileHits>): TArray<TAtlasBookmarkGroupPlace>;
var
  mFile: TAtlasFileHits;
  mHit: TAtlasSearchHit;
  mPlace: TAtlasBookmarkGroupPlace;
  mLast: Integer;
begin
  Result := nil;
  for mFile in AResults do
  begin
    mLast := -1;
    for mHit in mFile.Hits do
    begin
      if mHit.Line = mLast then
      begin
        Continue;
      end;
      mLast := mHit.Line;
      mPlace := Default(TAtlasBookmarkGroupPlace);
      mPlace.FileName := mFile.FileName;
      mPlace.Line := mHit.Line;
      Result := Result + [mPlace];
    end;
  end;
end;

class function TAtlasSearchBookmarkPlaces.SearchText(const AQuery: TAtlasSearchQuery): string;
begin
  Result := AQuery.Text;
  if AQuery.Options.Regex then
  begin
    Result := '';
  end;
end;

end.
