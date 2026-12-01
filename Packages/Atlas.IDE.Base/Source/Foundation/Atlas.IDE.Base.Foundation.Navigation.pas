unit Atlas.IDE.Base.Foundation.Navigation;

// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): im Code springen über den Verlauf der
// Sprünge (#1102, Zurück, Vor, letzte Änderung) und zwischen den Austrittspunkten einer Routine (#1011). Base
// stellt IAtlasNavigationCommands ab der Unit-Initialisierung bereit (TAtlasIdeNavHistory, TAtlasIdeExitPoints);
// Tasten und Editorleiste der Editor-Funktionen rufen darüber, ohne die Units von Base einzubinden. Nur
// Interfaces, kein Code.

interface

type
  /// <summary>Stellt Base bereit: Sprünge im Verlauf und zwischen Austrittspunkten. Nur im Hauptthread.</summary>
  IAtlasNavigationCommands = interface
    ['{432B03CB-F15B-40B5-A845-DD83FB3535B9}']
    /// <summary>Im Verlauf zurück springen.</summary>
    procedure GoBack;
    /// <summary>Im Verlauf vor springen.</summary>
    procedure GoForward;
    /// <summary>Zur letzten Änderung springen.</summary>
    procedure GoLastEdit;
    /// <summary>Gibt es einen Schritt zurück?</summary>
    function CanGoBack: Boolean;
    /// <summary>Gibt es einen Schritt vor?</summary>
    function CanGoForward: Boolean;
    /// <summary>Zum nächsten (ABackward: vorherigen) Austrittspunkt der Routine am Cursor; False ohne Sprung.
    /// </summary>
    function TryExitPointJump(ABackward: Boolean): Boolean;
  end;

implementation

end.
