/// <summary>Vertrag zwischen Base und den Modulen: Tools › Optionen auf einer Seite oder Einstellung öffnen.</summary>
/// <remarks>
/// Module öffnen damit die Optionsseite, ohne das Hosting der Einstellungen einzubinden: „Einstellungen dazu …“ (#628),
/// eine Vorgabe für den Abschnitt eines Moduls (#1261), den Zugang eines Servers der Versionsverwaltung (#1287) und
/// eine Seite der IDE. Base stellt IAtlasSettingsPages ab der Unit-Initialisierung in der Registry bereit. Ausnahmen
/// sichert der Aufrufer (TAtlasGuard).
/// Nur Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.SettingsPages;

interface

type
  /// <summary>Stellt Base bereit: Optionsdialog öffnen und darin springen. Nur im Hauptthread.</summary>
  IAtlasSettingsPages = interface
    ['{6E0C1B7A-93D4-4F5E-8A21-5D7C40E9B8F3}']
    /// <summary>Tools › Optionen öffnen und die Einstellung AKey (Name der Plugin-Einstellung) zeigen und markieren.
    /// AArgument: Vorgabe für den Abschnitt des Moduls, dem AKey gehört; '' = keine.</summary>
    procedure ShowSetting(const AKey, AArgument: string);
    /// <summary>Tools › Optionen auf der Seite Versionsverwaltung öffnen und den Serverzugang für AFolder
    /// prüfen.</summary>
    procedure ShowVcsServer(const AFolder: string);
    /// <summary>Seite ACaption der IDE-Optionen zeigen: im offenen Optionsdialog nur den Knoten wählen, sonst den
    /// Dialog öffnen. False, wenn es nicht ging.</summary>
    function ShowIdePage(const ACaption: string): Boolean;
    /// <summary>Im offenen Optionsdialog den Knoten des Moduls mit dem Schalter ASwitch (x-module im Schema) wählen;
    /// False, wenn er sich nicht finden lässt.</summary>
    function ShowModulePage(const ASwitch: string): Boolean;
  end;

implementation

end.
