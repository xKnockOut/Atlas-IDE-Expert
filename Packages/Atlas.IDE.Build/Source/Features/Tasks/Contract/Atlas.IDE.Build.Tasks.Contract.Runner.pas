/// <summary>Verträge des Läufers der Projektaufgaben: was Befehle, Menü, Takt und Compile-Ereignisse von ihm
/// brauchen.</summary>
/// <remarks>
/// Der Läufer (Atlas.IDE.Build.Tasks.Providers.Runner) lädt die Aufgaben des aktiven Projekts und führt sie aus; die
/// Shell hält ihn als IAtlasTaskRunner, ebenso der Teilnehmer der Compile-Ereignisse
/// (Atlas.IDE.Build.Tasks.Adapters.Participant). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Tasks.Contract.Runner;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Steps,
  Atlas.IDE.Build.Tasks.Contract;

type
  /// <summary>Eintrag im Untermenü Atlas › Aufgaben.</summary>
  TAtlasTaskMenuItem = record
    Name: string;
    Caption: string;
  end;

  /// <summary>Ein Lauf ist fertig (Projekt-.dproj, '' ohne Projekt).</summary>
  TAtlasTasksFinishedProc = reference to procedure(const AProject: string; const ARun: TAtlasTaskRun);
  /// <summary>Build von AProject neu starten; False mit Grund, sonst kommt ADone (darf nil sein) am Ende des Builds.
  /// </summary>
  TAtlasTasksRebuildFunc = reference to function(const AProject: TAtlasCompileProject; const ADone: TProc;
    out AReason: string): Boolean;
  /// <summary>Zeile in der Meldungsansicht (Gruppe Atlas); AShow holt die Ansicht nach vorn.</summary>
  TAtlasTaskSay = reference to procedure(const AText: string; AShow: Boolean);

  /// <summary>Läufer der Projektaufgaben.</summary>
  IAtlasTaskRunner = interface
    ['{5E1B7C94-2D3A-4F86-A7C1-90B4D86E2F35}']
    /// <summary>Takt der Shell (alle 2 s): Projektwechsel und geänderte Dateien merken.</summary>
    procedure Tick;
    /// <summary>Aufgaben des aktiven Projekts (lädt neu, wenn sich etwas geändert hat).</summary>
    function Definitions: TAtlasTaskDefinitions;
    /// <summary>Namen der Aufgaben von AProject (Schnellaktion „Aufgaben ▾“); neu gelesen nur nach Änderung der
    /// atlas.json bzw. der globalen Datei.</summary>
    function TaskNamesOf(const AProject: string): TArray<string>;
    /// <summary>Palettenfenster „Aufgabe ausführen …“.</summary>
    procedure Choose;
    /// <summary>Aufgabe AName des Projekts AProject (Schnellaktion, auch nicht geöffnete Projekte). ATrigger: Auslöser
    /// für die Kopfzeile (z. B. „nach Speichern von A.pas“, #2299); mit Auslöser startet eine laufende Aufgabe neu,
    /// statt zu scheitern, und die zuletzt gestartete Aufgabe bleibt, wie sie ist.
    /// AKind: Auslöser; außer Manual startet die Aufgabe von selbst und nur mit Zustimmung des Benutzers (F-13,
    /// IAtlasTaskTrust), sonst AReason.</summary>
    function RunInProject(const AProject, AName, ATrigger: string; out AReason: string;
      AKind: TAtlasTaskTrustKind): Boolean;
    /// <summary>Startet alle Prüfungen (Gruppe check) des aktiven Projekts.</summary>
    procedure RunChecks;
    /// <summary>Startet die zuletzt einzeln gestartete Aufgabe erneut.</summary>
    procedure RepeatLast;
    /// <summary>Bricht alle laufenden Aufgaben ab und meldet, wie viele es waren.</summary>
    procedure CancelAll;
    /// <summary>„nur Befunde“ / „ganze Ausgabe“ umschalten (tasks.onlyFindings).</summary>
    procedure ToggleOutput;
    /// <summary>Palette: Befunde je Aufgabe ein- oder ausblenden.</summary>
    procedure ChooseFindings;
    /// <summary>Einträge des Untermenüs Atlas › Aufgaben für das aktive Projekt: Name und Text („Gruppe: Name
    /// (letzter Lauf)“ mit Taste).</summary>
    function MenuItems: TArray<TAtlasTaskMenuItem>;
    /// <summary>Aufgabe AName aus dem Menü starten; ein Grund für „nicht gestartet“ erscheint in der
    /// Meldungsansicht.</summary>
    procedure RunFromMenu(const AName: string);
    /// <summary>Vor einem Compile (Compile-Ereignisse): True bricht ab, AReason für das Meldungsfenster. AStep ist
    /// der Schritt für die Schrittübersicht (#2302), was der Build mit den Aufgaben tat; Id leer ohne Aufgaben.
    /// ADecide = False entscheidet nichts und startet nichts (ein Teilnehmer davor hat abgebrochen): AStep ist dann
    /// „nicht gelaufen“, wenn die Aufgaben vor dem Build etwas bewirkt hätten.</summary>
    function BeforeCompile(const AProject: TAtlasCompileProject; ADecide: Boolean; out AReason: string;
      out AStep: TAtlasBuildStep): Boolean;
    /// <summary>Einstellungen übernehmen (tasks.onlyFindings, Tasten).</summary>
    procedure ApplySettings;
  end;

implementation

end.
