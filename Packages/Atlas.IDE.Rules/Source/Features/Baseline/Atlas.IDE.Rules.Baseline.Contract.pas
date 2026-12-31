/// <summary>Verträge für Baseline und Unterdrückungen des aktiven Projekts im Modul Prüfregeln.</summary>
/// <remarks>
/// Baseline und Unterdrückungen des aktiven Projekts (#97, #147, #1755): was die Wartung von Base braucht und was sie
/// der Shell anbietet, umgesetzt in Atlas.IDE.Rules.Baseline.Providers.Maintenance, und die Befehle zur Baseline (#97,
/// #530), umgesetzt in Atlas.IDE.Rules.Baseline.Providers.Update.</remarks>
unit Atlas.IDE.Rules.Baseline.Contract;

interface

uses
  Atlas.IDE.Base.Foundation.Rules,
  System.SysUtils;

type
  /// <summary>AtlasServer.exe mit AArguments im Projektordner ausführen; Fehlermeldung oder '', AOutput ist die
  /// Ausgabe.</summary>
  TAtlasBaselineRunTool = reference to function(const AArguments: string; out AOutput: string): string;

  /// <summary>Was die Wartung von Base braucht; die Shell des Moduls reicht es herein.</summary>
  TAtlasBaselineMaintenanceServices = record
    /// <summary>Datei der Projekteinstellungen (.atlas); '' ohne Projekt.</summary>
    SettingsFile: TFunc<string>;
    /// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
    CurrentProject: TFunc<string>;
    RunTool: TAtlasBaselineRunTool;
  end;

  /// <summary>Baseline und Unterdrückungen des aktiven Projekts: zählen, neu erzeugen, löschen und auswerten. Ohne
  /// Dienste melden alle Aktionen „kein Projekt“.</summary>
  IAtlasBaselineMaintenance = interface
    ['{9A32C173-BEE3-44FF-9E2E-38F103EC6DB3}']
    /// <summary>atlas-baseline.json des aktiven Projekts (oder der alte Name, wenn nur er existiert); '' ohne
    /// Projekt.</summary>
    function BaselineFile: string;
    /// <summary>Stand der Baseline als Text für die Seite.</summary>
    function BaselineText: string;
    /// <summary>Baseline über --check … --update-baseline neu erzeugen; danach der Stand oder die Fehlermeldung.
    /// </summary>
    function UpdateBaseline: string;
    /// <summary>Baseline löschen; danach der Stand.</summary>
    function DeleteBaseline: string;
    /// <summary>Unterdrückungen je Regel (--suppression-stats) als Zeilen; sonst eine Zeile mit der Meldung.
    /// </summary>
    function Suppressions: TArray<string>;
    /// <summary>Muster in Unterdrückungen und Baseline (--suppression-patterns, #2614) als JSON-Text in AAnswer; die
    /// Fehlermeldung oder ''.</summary>
    function Patterns(out AAnswer: string): string;
    /// <summary>Baseline-Datei von AProject (Ansicht „Baseline“, #2606): beim aktiven Projekt neben der Datei der
    /// Projekteinstellungen, sonst im Ordner des Projekts (oder der alte Name, wenn nur er existiert); '' ohne
    /// AProject.</summary>
    function BaselineFileOf(const AProject: string): string;
    /// <summary>Bewertung der Baseline von AProject (--baseline-report) als JSON-Text in AAnswer; die Fehlermeldung
    /// oder ''.</summary>
    function BaselineReport(const AProject: string; out AAnswer: string): string;
    /// <summary>Einträge ohne Treffer aus der Baseline von AProject entfernen (--prune-baseline); Fehlermeldung oder
    /// ''.</summary>
    function PruneBaseline(const AProject: string): string;
    /// <summary>Baseline von AProject anlegen bzw. neu erzeugen (--update-baseline); Fehlermeldung oder ''.</summary>
    function CreateBaseline(const AProject: string): string;
  end;

  /// <summary>Befehle zur Baseline des aktiven Projekts in der Palette (#97, #530).</summary>
  IAtlasBaselineCommands = interface
    ['{D0B7A6C4-6E0F-4C7B-9C53-2F1B8E5A7D19}']
    /// <summary>baseline.update an.</summary>
    function Enabled: Boolean;
    /// <summary>Lässt den Server die Baseline von AProject schreiben, wie IAtlasBaselineSource.StartUpdate; '' =
    /// gestartet, sonst der Grund.</summary>
    function StartUpdate(const AProject: string; const ADone: TAtlasBaselineUpdateDone): string;
    /// <summary>„Baseline des Projekts aktualisieren“ für das aktive Projekt.</summary>
    procedure UpdateActiveProject;
    /// <summary>„Aktuelle Compilermeldungen in die Basislinie“ für das aktive Projekt.</summary>
    procedure AddCompilerMessages;
  end;

implementation

end.
