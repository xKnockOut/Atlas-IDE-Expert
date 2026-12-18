/// <summary>Vertrag zwischen Base und den Editor-Funktionen: Probleme der offenen Dateien und ihre
/// Korrekturen.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2935): Base besitzt die Probleme der offenen
/// Dateien (Problem-Controller des CodeInsight-Managers) und stellt sie über IAtlasProblemsAt bereit, etwa für den
/// Hover über einem Befund. Fehlt die Anmeldung (Server aus), zeigt der Hover keine Befunde. Umgekehrt wenden die
/// Editor-Funktionen Code-Aktionen an einem Befund an (IAtlasProblemFixes), etwa aus dem Fenster „Atlas-Prüfung“;
/// ohne sie bietet das Fenster keine an. Fenster und Prüfen der Datei rufen die Editor-Funktionen über
/// IAtlasProblemsCommands, die Befunde der Dateien für Rand, Übersicht und Dimmen über IAtlasProblemStore (#2929).
/// Nur Interfaces, kein Code; die Records stehen in Atlas.Plugin.Problems.Contract.</remarks>
unit Atlas.IDE.Base.Foundation.Problems;

interface

uses
  Atlas.Plugin.Problems.Contract;

type
  /// <summary>Stellt Base bereit: Probleme an einer Stelle. Aus jedem Thread.</summary>
  IAtlasProblemsAt = interface
    ['{308A47B8-3B42-4C16-B1BA-557FD1FD0ED9}']
    /// <summary>Probleme in AFileName, die ALine/ACharacter (0-basiert) überdecken; leer, wenn keine.</summary>
    function ProblemsAt(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>;
  end;

  /// <summary>Stellen die Editor-Funktionen bereit: Code-Aktion an einem Befund. Nur im Hauptthread.</summary>
  IAtlasProblemFixes = interface
    ['{91A00B10-6F37-4CA4-8CC1-1D8324F3C104}']
    /// <summary>Code-Aktion mit Kennung ATag am Bereich von AProblem in der oberen Datei anwenden.</summary>
    procedure ApplyTagged(const AProblem: TAtlasProblem; const ATag: string);
  end;

  /// <summary>Stellt Base bereit: Befunde der offenen Dateien aus dem Problemspeicher des laufenden Controllers.
  /// Ohne Controller (Server aus) ist Available False und alle Abfragen sind leer. Nur im Hauptthread.</summary>
  IAtlasProblemStore = interface
    ['{C77286C4-3E93-4697-B196-E799361356BC}']
    /// <summary>Läuft ein Controller mit Problemspeicher?</summary>
    function Available: Boolean;
    /// <summary>Wächst mit jeder Änderung des Speichers; -1 ohne Controller.</summary>
    function Version: Integer;
    /// <summary>Alle Befunde der Datei.</summary>
    function ForFile(const AFileName: string): TArray<TAtlasProblem>;
    /// <summary>Stand der Befunde der Datei (für die Zeilenzuordnung, #1818); 0 ohne Eintrag.</summary>
    function Stamp(const AFileName: string): Integer;
    /// <summary>Zeile ALine (0-basiert) des geprüften Textes; False, wenn er nicht bekannt ist.</summary>
    function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    /// <summary>Inaktive {$IFDEF}-Zweige der Datei (#615).</summary>
    function Inactive(const AFileName: string): TArray<TAtlasProblem>;
    /// <summary>Ungenutzte uses-Einträge der Datei (#621).</summary>
    function UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
    /// <summary>Spalten inaktiver Bereiche in der Zeile (0-basiert); ATabWidth löst Tabs auf.</summary>
    function InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    /// <summary>Spalten ungenutzter uses-Einträge in der Zeile (0-basiert).</summary>
    function UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    /// <summary>Spalten der uses-Einträge im interface, die nur die implementation braucht (#2465).</summary>
    function MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
  end;

  /// <summary>Stellt Base bereit: Fenster „Atlas-Prüfung“ und Prüfen der Datei. Nur im Hauptthread.</summary>
  IAtlasProblemsCommands = interface
    ['{293C6576-7B8A-44D6-B5E7-B5CFA2182333}']
    /// <summary>Fenster „Atlas-Prüfung“ zeigen (#909).</summary>
    procedure ShowWindow;
    /// <summary>Nächster bzw. vorheriger Befund in der gefilterten Liste des sichtbaren Fensters; False, wenn das
    /// Fenster nicht sichtbar ist oder keinen Befund hat.</summary>
    function StepWindow(AForward: Boolean): Boolean;
    /// <summary>Obere Datei jetzt prüfen (#1744).</summary>
    procedure CheckFileNow;
  end;

implementation

end.
