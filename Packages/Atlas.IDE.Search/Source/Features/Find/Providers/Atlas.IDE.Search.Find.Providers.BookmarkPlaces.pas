/// <summary>Treffer einer Suche über Dateien als Stellen einer Lesezeichengruppe (#2557).</summary>
/// <remarks>Je Treffer eine Stelle (Datei, Zeile 0-basiert) für den Vertrag IAtlasBookmarkGroups
/// (Atlas.IDE.Base.Foundation.BookmarkGroups), den das Modul Lesezeichen erfüllt; mehrere Treffer in einer Zeile
/// ergeben eine Stelle. Ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.Search.Find.Providers.BookmarkPlaces;

interface

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Contract.BookmarkPlaces;

type
  /// <summary>IAtlasSearchBookmarkPlaces ohne Zustand; erzeugt die Shell.</summary>
  TAtlasSearchBookmarkPlaces = class(TInterfacedObject, IAtlasSearchBookmarkPlaces)
  public
    /// <inheritdoc/>
    function Places(const AResults: TArray<TAtlasFileHits>): TArray<TAtlasBookmarkGroupPlace>;
    /// <inheritdoc/>
    function SearchText(const AQuery: TAtlasSearchQuery): string;
  end;

implementation

function TAtlasSearchBookmarkPlaces.Places(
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

function TAtlasSearchBookmarkPlaces.SearchText(const AQuery: TAtlasSearchQuery): string;
begin
  Result := AQuery.Text;
  // Ausdruck und Wert stehen in der Zeile anders da als im Suchfeld.
  if AQuery.Options.Regex or AQuery.Options.Value then
  begin
    Result := '';
  end;
end;

end.
