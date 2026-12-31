/// <summary>Vertrag für die Treffer einer Suche über Dateien als Stellen einer Lesezeichengruppe (#2557).</summary>
/// <remarks>Die Shell reicht die Stellen an den Vertrag IAtlasBookmarkGroups
/// (Atlas.IDE.Base.Foundation.BookmarkGroups), den das Modul Lesezeichen erfüllt. Die Umsetzung
/// (Atlas.IDE.Search.Find.Providers.BookmarkPlaces) erzeugt die Shell.</remarks>
unit Atlas.IDE.Search.Find.Contract.BookmarkPlaces;

interface

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Stellen und Suchtext einer Lesezeichengruppe aus den Treffern.</summary>
  IAtlasSearchBookmarkPlaces = interface
    ['{E459ADCC-8E66-45FA-94B0-4F0DAFFCD6B0}']
    /// <summary>Stellen der Treffer in AResults, in der Reihenfolge der Dateien und Treffer.</summary>
    function Places(const AResults: TArray<TAtlasFileHits>): TArray<TAtlasBookmarkGroupPlace>;
    /// <summary>Suchtext, an dem die Lesezeichen erkennen, ob eine Stelle erledigt ist; '' bei regulärem
    /// Ausdruck (der Text steht dann nicht wörtlich in der Zeile).</summary>
    function SearchText(const AQuery: TAtlasSearchQuery): string;
  end;

implementation

end.
