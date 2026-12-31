/// <summary>Lesezeichen im Quelltext (#306) für die Symbolsuche.</summary>
/// <remarks>Kommentare "// @bookmark Name" bzw. "{ @bookmark Name }". Erzeugt in Editing.Composition.</remarks>
unit Editing.Contract.Bookmarks;

interface

uses
  Atlas.Common.Documents.Contract;

type
  /// <summary>Lesezeichen in einer Datei.</summary>
  TBookmark = record
    Name: string;
    /// <summary>Bereich des Kommentars.</summary>
    Range: TTextRange;
  end;

  /// <summary>Lesezeichen samt seiner Datei.</summary>
  TBookmarkHit = record
    FileName: string;
    Bookmark: TBookmark;
  end;

  /// <summary>Lesezeichen der Projektdateien, threadsicher.</summary>
  IEditingBookmarks = interface
    ['{5C8A21F4-0E67-4B9D-A3D2-97C14E6B80FA}']
    /// <summary>Lesezeichen in AFileNames; liest nur Dateien, die sich seit dem letzten Aufruf geändert haben, und
    /// vergisst alle übrigen. nil ohne.</summary>
    function Collect(const AFileNames: TArray<string>): TArray<TBookmarkHit>;
  end;

implementation

end.
