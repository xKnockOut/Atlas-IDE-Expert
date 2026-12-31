/// <summary>Treffer einer Suche als Lesezeichengruppe für andere Module: erfüllt IAtlasBookmarkGroups.</summary>
/// <remarks>
/// Treffer einer Suche als Lesezeichengruppe (#2557) für andere Module: erfüllt den Vertrag IAtlasBookmarkGroups
/// (Atlas.IDE.Base.Foundation.BookmarkGroups), den die Composition über den Scope des Moduls bereitstellt. Die
/// Atlas-Suche reicht darüber ihre Treffer weiter, ohne das Modul Lesezeichen zu kennen. Aufrufe laufen abgesichert
/// (TAtlasGuard, #493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Adapters.BookmarkGroups;

interface

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups;

type
  TAtlasBookmarkGroupsAdapter = class(TInterfacedObject, IAtlasBookmarkGroups)
  public
    /// <summary>True, wenn Lesezeichengruppen gerade angelegt werden können.</summary>
    function Available: Boolean;
    /// <summary>Legt aus den Fundstellen APlaces eine Gruppe AName an (abgesichert); Anzahl der angelegten
    /// Lesezeichen.</summary>
    function AddGroup(const AName, ASearchText: string; const APlaces: TArray<TAtlasBookmarkGroupPlace>): Integer;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Bookmarks.Marks.GroupService;

{ TAtlasBookmarkGroupsAdapter }

function TAtlasBookmarkGroupsAdapter.Available: Boolean;
begin
  Result := TAtlasIdeBookmarkGroups.Available;
end;

function TAtlasBookmarkGroupsAdapter.AddGroup(const AName, ASearchText: string;
  const APlaces: TArray<TAtlasBookmarkGroupPlace>): Integer;
var
  mName, mSearch: string;
  mPlaces: TArray<TAtlasBookmarkGroupPlace>;
  mCount: Integer;
begin
  mName := AName;
  mSearch := ASearchText;
  mPlaces := APlaces;
  mCount := 0;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      mCount := TAtlasIdeBookmarkGroups.AddGroup(mName, mSearch, mPlaces);
    end);
  Result := mCount;
end;

end.
