/// <summary>Vertrag zwischen Base und den Editor-Funktionen: im Code springen über den Verlauf und die
/// Austrittspunkte.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): im Code springen über den Verlauf der
/// Sprünge (#1102, Zurück, Vor, letzte Änderung) und zwischen den Austrittspunkten einer Routine (#1011). Base
/// stellt IAtlasNavigationCommands ab der Unit-Initialisierung bereit (TAtlasIdeNavHistory, TAtlasIdeExitPoints);
/// dazu IAtlasNavigationWindows für Schnellöffnen, Vorschau, Meldungen, Brotkrumenleiste und Gegenstück. Tasten und
/// Editorleiste der Editor-Funktionen rufen darüber, ohne die Units von Base einzubinden. Nur Interfaces, kein Code.
/// </remarks>
unit Atlas.IDE.Base.Foundation.Navigation;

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

  /// <summary>Stellt Base bereit: Fenster und Leisten zum Navigieren. Nur im Hauptthread.</summary>
  IAtlasNavigationWindows = interface
    ['{15461C94-2D1D-449D-BD4A-926BC0D96E7C}']
    /// <summary>Schnellöffnen (#1097).</summary>
    procedure ShowQuickOpen;
    /// <summary>Vorschau der Deklaration am Cursor (#593).</summary>
    procedure PeekDefinition;
    /// <summary>Vorschau der Verwendungen am Cursor.</summary>
    procedure PeekReferences;
    /// <summary>Liste der Meldungen von Atlas.</summary>
    procedure ShowNotifications;
    /// <summary>Brotkrumenleiste fokussieren (#590).</summary>
    procedure FocusBreadcrumbs;
    /// <summary>Neue Zeile am Ende des Abschnitts am Cursor (#1768).</summary>
    procedure AppendSectionLine;
    /// <summary>Gegenstück neben dem vordersten Editor ein- bzw. ausschalten (#2564).</summary>
    procedure ToggleCounterpart;
  end;

implementation

end.
