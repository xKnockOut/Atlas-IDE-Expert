unit Atlas.IDE.Base.Foundation.Problems;

// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2935): Base besitzt die Probleme der offenen
// Dateien (Problem-Controller des CodeInsight-Managers) und stellt sie über IAtlasProblemsAt bereit, etwa für den
// Hover über einem Befund. Fehlt die Anmeldung (Server aus), zeigt der Hover keine Befunde. Umgekehrt wenden die
// Editor-Funktionen Code-Aktionen an einem Befund an (IAtlasProblemFixes), etwa aus dem Fenster „Atlas-Prüfung“;
// ohne sie bietet das Fenster keine an. Fenster und Prüfen der Datei rufen die Editor-Funktionen über
// IAtlasProblemsCommands (#2929). Nur Interfaces, kein Code; die Records stehen in Atlas.Plugin.Problems.Contract.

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
