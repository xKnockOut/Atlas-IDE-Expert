/// <summary>Vertrag zwischen Base und den Modulen: Zählung der Befehlsnutzung und Zustand der Tipps.</summary>
/// <remarks>
/// Module lesen damit, wie oft ein Befehl lief (#600), und legen ihren Zustand zu den Tipps in einem eigenen Abschnitt
/// von shortcut-tips.json ab (#757), ohne das Hosting der Befehle einzubinden. Base stellt IAtlasCommandUsage ab der
/// Unit-Initialisierung in der Registry bereit; gezählt wird erst, wenn die Sitzung läuft (Available).
/// Nur Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.CommandUsage;

interface

type
  /// <summary>Stellt Base bereit: gemeinsame Zählung der Befehle und Tipps. Nur im Hauptthread.</summary>
  IAtlasCommandUsage = interface
    ['{B4D17E92-5C38-4A60-9E7F-03A6F2C8D51B}']
    /// <summary>Läuft die Zählung der Sitzung? False vor dem Laden und im Minimalmodus.</summary>
    function Available: Boolean;
    /// <summary>Aufrufe von AId insgesamt und der letzte (Ortszeit, 0 = nie); ohne laufende Zählung 0.</summary>
    function UsesOf(const AId: string; out ALastUsed: TDateTime): Integer;
    /// <summary>Abschnitt AName von shortcut-tips.json als JSON-Text; '' ohne. Ohne laufende Zählung aus der
    /// Datei.</summary>
    function Section(const AName: string): string;
    /// <summary>Abschnitt AName setzen und speichern: ANow sofort, sonst gesammelt nach kurzer Zeit. Ohne laufende
    /// Zählung immer sofort in die Datei.</summary>
    procedure SetSection(const AName, AJson: string; ANow: Boolean);
    /// <summary>„Zählung zurücksetzen“: alle Zähler auf null und sofort speichern.</summary>
    procedure ResetCounts;
    /// <summary>Taste einer Atlas-Funktion ohne Befehl der Befehlspalette; False, wenn AId keine solche ist.</summary>
    function KeyOnlyText(const AId: string; out AKeyText: string): Boolean;
    /// <summary>Ordner mit tips.json und den Beispielen dazu; '' ohne Datei oder ohne laufende Zählung.</summary>
    function TipsFolder: string;
  end;

implementation

end.
