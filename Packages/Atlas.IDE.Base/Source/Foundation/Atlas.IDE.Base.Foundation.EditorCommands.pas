/// <summary>Vertrag zwischen den Editor-Funktionen und anderen Modulen: Befehle am oberen Editor.</summary>
/// <remarks>
/// Vertrag zwischen den Editor-Funktionen und anderen Modulen (Modulregel 6, #2929): Befehle am oberen Editor, die
/// andere Module auslösen, etwa der Symbolpfad (Analysis), die Suche (Search) oder „Testunit …“ (Tests). Die
/// Editor-Funktionen stellen IAtlasEditorCommands bereit; ohne sie tun die Aufrufer nichts. Nur Interfaces, kein
/// Code.</remarks>
unit Atlas.IDE.Base.Foundation.EditorCommands;

interface

type
  /// <summary>Stellen die Editor-Funktionen bereit. Nur im Hauptthread.</summary>
  IAtlasEditorCommands = interface
    ['{5B0E7C2A-94D1-4F38-A6E5-2C81B07F3D94}']
    /// <summary>Qualifizierter Name des Symbols am Cursor (vom Server); False ohne Symbol oder Server.</summary>
    function QualifiedNameHere(out AName: string): Boolean;
    /// <summary>Nächste (ABackward: vorige) Fundstelle der Auswahl im oberen Editor anspringen; False, wenn es
    /// keine Auswahl gibt.</summary>
    function TryFindSelection(ABackward: Boolean): Boolean;
    /// <summary>Testunit zur ersten Klasse der Unit AFileName anlegen bzw. öffnen.</summary>
    procedure OpenTestUnitFor(const AFileName: string);
  end;

implementation

end.
