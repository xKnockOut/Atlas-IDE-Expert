unit Atlas.IDE.Base.Foundation.PluginSettings;

// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): die Einstellungen des Plugins lesen und
// speichern, ohne TAtlasIdeSettings zu kennen. Base stellt IAtlasPluginSettings ab der Unit-Initialisierung bereit;
// Revision zählt jede Änderung der wirksamen Werte, damit häufige Abfragen beim Zeichnen eine Kopie behalten
// können. Nur Interfaces, kein Code.

interface

uses
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Stellt Base bereit: Einstellungen des Plugins. Current und Revision nur im Hauptthread.</summary>
  IAtlasPluginSettings = interface
    ['{C7308EC6-4783-4826-8987-DB2462D8A256}']
    /// <summary>Wirksame Werte: gespeichert, darüber die Sitzungswerte der Schnellschalter (#604).</summary>
    function Current: TAtlasPluginSettings;
    /// <summary>Gespeicherte Werte ohne Sitzungswerte; Grundlage für Update.</summary>
    function Stored: TAtlasPluginSettings;
    /// <summary>Übernimmt und speichert ASettings (gespeicherte Werte, ohne Sitzungswerte).</summary>
    procedure Update(const ASettings: TAtlasPluginSettings);
    /// <summary>Wächst mit jeder Änderung der wirksamen Werte; gleich bleibende Revision heißt gleiches Current.
    /// </summary>
    function Revision: Cardinal;
  end;

implementation

end.
