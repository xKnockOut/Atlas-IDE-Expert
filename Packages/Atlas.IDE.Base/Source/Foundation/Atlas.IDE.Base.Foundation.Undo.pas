/// <summary>Vertrag zwischen Base und den Editor-Funktionen: letzte Änderung von Atlas zurücknehmen oder
/// wiederholen.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): die letzte Änderung von Atlas
/// rückgängig machen oder wiederholen (#721). Base stellt IAtlasUndoCommands ab der Unit-Initialisierung bereit
/// (TAtlasIdeUndo); Editormenü und Tasten der Editor-Funktionen rufen darüber, ohne
/// Atlas.IDE.Base.Platform.Undo.Changes einzubinden. Nur Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.Undo;

interface

type
  /// <summary>Stellt Base bereit: Rückgängig und Wiederholen über das Änderungsprotokoll. Nur im Hauptthread.
  /// </summary>
  IAtlasUndoCommands = interface
    ['{9345CC55-827E-4AF4-AF3A-97821EED6F49}']
    /// <summary>Letzte Änderung von Atlas rückgängig machen (mit Rückfrage und Vorschau).</summary>
    procedure UndoLast;
    /// <summary>Zuletzt rückgängig gemachte Änderung wiederholen.</summary>
    procedure RedoLast;
  end;

implementation

end.
