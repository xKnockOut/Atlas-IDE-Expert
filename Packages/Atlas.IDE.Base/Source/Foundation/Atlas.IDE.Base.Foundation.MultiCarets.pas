/// <summary>Vertrag zwischen den Modulen: Mehrfachmarken in der vorderen Datei setzen.</summary>
/// <remarks>
/// Vertrag zwischen den Modulen (Modulregel 6, #2284): Mehrfachmarken in der vorderen Datei setzen. Das Modul Editor
/// stellt IAtlasMultiCarets mit seinen Mehrfachmarken (#589) bereit; die Suchleiste setzt darüber an jeden Treffer
/// eine Marke, ohne das Modul Editor zu kennen. Fehlt der Vertrag (Modul Editor nicht geladen), gibt es keine Marken.
/// Nur Typen, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.MultiCarets;

interface

type
  /// <summary>Eine Marke mit Markierung, 0-basiert (Zeile, Zeichenindex im String; Tab = 1 Zeichen). Die Marke steht
  /// an Line/Character, die Markierung reicht vom Anker bis dorthin; Anker = Marke heißt ohne Markierung.</summary>
  TAtlasCaretSpan = record
    AnchorLine, AnchorCharacter: Integer;
    Line, Character: Integer;
  end;

  /// <summary>Stellt das Modul Editor bereit: Mehrfachmarken setzen. Nur im Hauptthread.</summary>
  IAtlasMultiCarets = interface
    ['{3782C6F9-99CF-41DB-B2CE-2A2E528DEBBA}']
    /// <summary>Sind Mehrfachmarken eingeschaltet (editor.multiCursor)?</summary>
    function Available: Boolean;
    /// <summary>Setzt in AFileName je Eintrag von ASpans eine Marke, [0] wird die Hauptmarke (Cursor der IDE); die
    /// übrigen bleiben bis Esc. False, wenn die Datei nicht vorn im Editor steht, schreibgeschützt ist, Marken aus
    /// sind oder ASpans leer ist.</summary>
    function Place(const AFileName: string; const ASpans: TArray<TAtlasCaretSpan>): Boolean;
  end;

implementation

end.
