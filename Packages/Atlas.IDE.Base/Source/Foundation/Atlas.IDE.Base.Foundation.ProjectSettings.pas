/// <summary>Vertrag zwischen Base und den Modulen: atlas.json des aktiven Projekts lesen, schreiben und im Dialog
/// bearbeiten.</summary>
/// <remarks>
/// Module lesen und schreiben damit einzelne Werte der atlas.json und öffnen die Dialoge der Einstellungsdateien
/// (#227), ohne das Hosting der Einstellungen einzubinden. Den Inhalt gibt es als Text; ihn zu lesen ist Sache des
/// Aufrufers (Atlas.Plugin.Settings.JsonText), weil über die Package-Grenze keine Klassen gehen. Base stellt
/// IAtlasProjectSettings ab der Unit-Initialisierung in der Registry bereit.
/// Nur Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.ProjectSettings;

interface

type
  /// <summary>Stellt Base bereit: Einstellungsdatei des aktiven Projekts und ihre Dialoge. Nur im
  /// Hauptthread.</summary>
  IAtlasProjectSettings = interface
    ['{2F9B64D8-0A7C-4E13-B6F5-91C83A5E7D04}']
    /// <summary>atlas.json des aktiven Projekts; '' ohne Projekt.</summary>
    function FileName: string;
    /// <summary>Inhalt der atlas.json ohne BOM; '' ohne Projekt oder ohne Datei.</summary>
    function Text: string;
    /// <summary>Setzt APath auf AJson; Kommentare, Reihenfolge und Kodierung bleiben. False ohne Projekt.</summary>
    function WriteValue(const APath, AJson: string): Boolean;
    /// <summary>Dialog für atlas.json zeigen und Änderungen schreiben; ohne Projekt nur ein Hinweis.</summary>
    procedure Edit;
    /// <summary>Dialog für die globale settings.json zeigen und Änderungen schreiben.</summary>
    procedure EditGlobal;
    /// <summary>Dialog des Projekts, ohne Projekt der globale, mit markierter Regel ARuleId (#909).</summary>
    procedure ShowRule(const ARuleId: string);
  end;

implementation

end.
