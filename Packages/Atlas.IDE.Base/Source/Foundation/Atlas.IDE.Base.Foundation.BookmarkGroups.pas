/// <summary>Vertrag zwischen Modulen: Treffer einer Suche als abhakbare Lesezeichengruppe.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#2557, Modulregeln 6 und 9): Treffer einer Suche als abhakbare Lesezeichengruppe. Das
/// Modul Lesezeichen stellt IAtlasBookmarkGroups über seinen Scope bereit; die Atlas-Suche reicht darüber die Treffer
/// einer Suche über Dateien weiter, ohne das Modul Lesezeichen zu kennen. Fehlt das Modul, steht der Vertrag nicht in
/// der Registry, und die Suche zeigt den Befehl nicht. Nur Typen und Interfaces, kein Code; alle Aufrufe im
/// Hauptthread der IDE.</remarks>
unit Atlas.IDE.Base.Foundation.BookmarkGroups;

interface

type
  /// <summary>Eine Fundstelle der Suche.</summary>
  TAtlasBookmarkGroupPlace = record
    /// <summary>Vollständiger Pfad der Datei.</summary>
    FileName: string;
    /// <summary>Zeile, 0-basiert.</summary>
    Line: Integer;
  end;

  /// <summary>Stellt das Modul Lesezeichen bereit: legt eine Gruppe mit einem Lesezeichen je Fundstelle an.</summary>
  IAtlasBookmarkGroups = interface
    ['{19A68CBA-1C53-49A4-8590-7B8E8BC6BD3F}']
    /// <summary>Kann gerade eine Gruppe angelegt werden (Lesezeichen eingeschaltet)?</summary>
    function Available: Boolean;
    /// <summary>Gruppe mit einem Lesezeichen je Stelle anlegen; AName ist der Vorschlag für den Namen (der Nutzer
    /// kann ihn ändern), ASearchText der gesuchte Text (zum automatischen Abhaken). Fragt bei vielen Stellen nach.
    /// Liefert die Zahl der angelegten Lesezeichen; 0, wenn nichts angelegt wurde (Abbruch, keine Stelle).</summary>
    function AddGroup(const AName, ASearchText: string; const APlaces: TArray<TAtlasBookmarkGroupPlace>): Integer;
  end;

implementation

end.
