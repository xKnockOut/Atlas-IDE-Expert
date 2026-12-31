/// <summary>Vertrag von „Strg+Z nimmt zuerst nur die Einrückung zurück“: Puffer des Editors und die
/// Rücknahme.</summary>
/// <remarks>
/// Vertrag von „Strg+Z nimmt zuerst nur die Einrückung zurück“ (#3325): Nach Enter schreibt die Einrückung beim
/// Tippen (#1827) ihre Änderung als eigenen Rückgängig-Schritt. Je nach „Gruppiertes Rückgängig“ legt die IDE ihn mit
/// dem Zeilenumbruch zusammen oder schiebt einen Cursorsprung davor. Das erste Strg+Z direkt danach geht darum an
/// Atlas: Es nimmt genau die Einrückung zurück, das zweite den Zeilenumbruch. Gerechnet wird in
/// Atlas.IDE.Editor.Typing.Providers.IndentUndo an einem IAtlasIndentUndoSurface; der Editorteil ist
/// Atlas.IDE.Editor.Typing.Hosting.SmartIndent.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.IndentUndo;

interface

type
  /// <summary>Puffer, an dem zurückgenommen wird; im Editor der IOTAEditBuffer, in Tests eine Attrappe.</summary>
  IAtlasIndentUndoSurface = interface
    ['{6E0F3B92-1C47-4D8A-9B25-7A3E5D1C08F4}']
    /// <summary>Ganzer Text des Puffers.</summary>
    function Text: string;
    /// <summary>Einen Schritt der IDE zurücknehmen (ARedo False) bzw. wiederherstellen; False, wenn es keinen mehr
    /// gibt.</summary>
    function Step(ARedo: Boolean): Boolean;
    /// <summary>Schreibt den Unterschied von AOld (Stand jetzt) zu ANew als einen eigenen Rückgängig-Schritt.
    /// </summary>
    procedure Replace(const AOld, ANew: string);
  end;

  /// <summary>Merkt sich die letzte Einrückung nach Enter und nimmt sie beim ersten Strg+Z allein zurück.</summary>
  IAtlasIndentUndo = interface
    ['{A42D7C15-83E6-4F09-B1D8-2C95E6407B3A}']
    /// <summary>Atlas hat in AFileName ABefore (Text nach dem Zeilenumbruch der IDE) zu AAfter geändert.</summary>
    procedure Remember(const AFileName, ABefore, AAfter: string);
    /// <summary>Vergessen (Abmelden, andere Änderung).</summary>
    procedure Forget;
    /// <summary>Gehört das nächste Strg+Z in AFileName Atlas?</summary>
    function Pending(const AFileName: string): Boolean;
    /// <summary>Strg+Z in AFileName an ASurface. True: Atlas hat zurückgenommen; False: Die Taste bleibt bei der IDE.
    /// </summary>
    function Undo(const AFileName: string; const ASurface: IAtlasIndentUndoSurface): Boolean;
  end;

implementation

end.
