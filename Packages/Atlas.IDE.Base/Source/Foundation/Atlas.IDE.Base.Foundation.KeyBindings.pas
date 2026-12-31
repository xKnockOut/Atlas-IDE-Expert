/// <summary>Vertrag zwischen den Features von Base und den Modulen: Tasten von Atlas in der IDE belegen.</summary>
/// <remarks>
/// Vertrag zwischen den Features von Base und den Modulen (#3093): Tasten von Atlas in der IDE belegen (#494), ohne
/// die Befehle von Base (Atlas.IDE.Base.Commands.Hosting.IdeKeys) einzubinden. Vor dem Belegen prüft Base, ob die
/// IDE oder eine andere Erweiterung die Taste schon nutzt; ohne Vorrang bleibt die fremde Belegung aktiv und Base
/// meldet den Konflikt einmal in der Meldungsansicht.
/// Base stellt IAtlasKeyBindings ab der Unit-Initialisierung in der Registry bereit; die Shell eines Moduls bzw.
/// von Base holt es und reicht es ihren Features.
/// Nur Interfaces, kein Code. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Foundation.KeyBindings;

interface

uses
  System.SysUtils;

type
  /// <summary>Eine Taste von Atlas für eine Aktion; die letzte Referenz meldet sie bei der IDE ab.</summary>
  IAtlasKeyBinding = interface
    ['{9A690789-5EDD-4DF1-B873-DA9C7438E37E}']
    /// <summary>AKey (0 = keine) belegen, bei fremder Belegung nur mit APriority; AWhat für die Meldung.</summary>
    procedure Rebind(AKey: Word; APriority: Boolean; const AWhat: string);
    /// <summary>Belegte Taste; 0 ohne.</summary>
    function Key: Word;
  end;

  /// <summary>Stellt Base bereit: Tasten von Atlas belegen und fremde Belegungen erfragen.</summary>
  IAtlasKeyBindings = interface
    ['{C9D4FAFF-83C9-49BA-A4C4-6A1483E34A51}']
    /// <summary>Neue Taste AName (Anzeige ADisplayName) für AAction, noch ohne Belegung (Rebind). Ausnahmen in
    /// AAction sichert der Aufrufer (TAtlasGuard.Wrap).</summary>
    function NewBinding(const AName, ADisplayName: string; const AAction: TProc): IAtlasKeyBinding;
    /// <summary>Wer belegt AShortCut außer Atlas? '' wenn frei.</summary>
    function Owner(AShortCut: Word): string;
    /// <summary>Soll Atlas AShortCut für AWhat belegen? Meldet einen Konflikt einmal je Taste und Besitzer.</summary>
    function Decide(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean;
    /// <summary>Geladene Erweiterungen mit eigener Vervollständigung (Seite „Tastenkonflikte“).</summary>
    function ForeignCompletions: TArray<string>;
    /// <summary>Taste zu jedem Befehl der Befehlspalette, wie Atlas sie gerade hält (Menütext, '' ohne); die Auskunft
    /// gilt für einen Durchgang und wird nicht aufgehoben.</summary>
    function CommandShortCuts: TFunc<string, string>;
  end;

implementation

end.
