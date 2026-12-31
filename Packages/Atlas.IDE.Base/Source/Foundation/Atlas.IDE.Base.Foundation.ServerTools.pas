/// <summary>Verträge zwischen Base und den Modulen: Werkzeuge des Servers in einem eigenen Serverprozess und
/// AtlasServer.exe als Kommandozeilenprogramm ausführen.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Modulen (Modulregel 6, #3932, #4003): ein MCP-Werkzeug des Atlas-Servers in einem
/// eigenen Serverprozess ausführen, für Läufe von Minuten bis Stunden mit Fortschritt und Abbrechen. Der Server der
/// Sitzung bleibt dabei frei, und die IDE zeigt dasselbe Ergebnis wie ein MCP-Client.
/// Base stellt IAtlasServerTools ab der Unit-Initialisierung in der Registry bereit. Endet das Modul, endet auch
/// sein Serverprozess, und keiner der Rückrufe kommt mehr.
/// IAtlasServerProgram ruft AtlasServer.exe mit Argumenten auf und wartet auf das Ende (Baseline, Unterdrückungen).
/// Nur Interfaces, Records und Aufzählungen, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.ServerTools;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  {$SCOPEDENUMS ON}
  /// <summary>Wie ein Aufruf endete.</summary>
  TAtlasServerToolOutcome = (
    /// <summary>Das Werkzeug hat geantwortet, auch nach Cancel.</summary>
    Answered,
    /// <summary>Der Server hat den Aufruf abgelehnt; Text nennt den Grund.</summary>
    Failed,
    /// <summary>Der Server endete ohne Antwort.</summary>
    Disconnected,
    /// <summary>Nach Cancel zu Ende, ohne dass das Werkzeug noch geantwortet hat.</summary>
    Cancelled);
  {$SCOPEDENUMS OFF}

  /// <summary>Ergebnis eines Aufrufs.</summary>
  TAtlasServerToolAnswer = record
    /// <summary>Wie der Aufruf endete.</summary>
    Outcome: TAtlasServerToolOutcome;
    /// <summary>Antwort des Werkzeugs bzw. Grund der Ablehnung; '' ohne Antwort.</summary>
    Text: string;
  end;

  /// <summary>Aufruf eines Werkzeugs. Beide Rückrufe laufen im Hauptthread; Ausnahmen darin sichert Base.</summary>
  TAtlasServerToolCall = record
    /// <summary>Ordner, den der Server als Projektordner öffnet.</summary>
    Folder: string;
    /// <summary>Name des Werkzeugs, z. B. find_breaking_commit.</summary>
    Tool: string;
    /// <summary>Argumente als JSON-Objekt.</summary>
    ArgumentsJson: string;
    /// <summary>Rückfragen des Servers mit der ersten Antwort bestätigen, weil der Benutzer genau diese Aktion
    /// ausgelöst hat; sonst lehnt Base sie ab.</summary>
    Confirmed: Boolean;
    /// <summary>Fortschritt: erledigte und geplante Schritte (0 = unbekannt); darf fehlen.</summary>
    OnProgress: TProc<Integer, Integer>;
    /// <summary>Ergebnis, genau einmal; nie nach dem Abmelden des Moduls.</summary>
    OnDone: TProc<TAtlasServerToolAnswer>;
  end;

  /// <summary>Laufender Aufruf; ihn loszulassen beendet ihn nicht.</summary>
  IAtlasServerToolRun = interface
    ['{0B8A7C52-6D1E-4C0B-9B1B-6E5C6A2B3F47}']
    /// <summary>Werkzeug abbrechen. OnDone kommt, sobald der Server aufgeräumt und geantwortet hat. Ein zweiter Aufruf
    /// wartet darauf nicht mehr: OnDone kommt sofort, der Server räumt im Hintergrund fertig auf. Weitere schaden
    /// nicht.</summary>
    procedure Cancel;
  end;

  /// <summary>Stellt Base bereit: Werkzeuge des Servers ausführen. Nur im Hauptthread.</summary>
  IAtlasServerTools = interface
    ['{C3D7E0F4-1B29-4E8A-8F63-2A9D54B7E116}']
    /// <summary>Server für ACall starten; der Aufruf gehört dem Modul von AScope. nil, wenn nichts startet:
    /// AReason nennt den Grund ('' = das Modul ist abgemeldet), OnDone kommt dann nicht.</summary>
    function Start(const AScope: IAtlasModuleScope; const ACall: TAtlasServerToolCall;
      out AReason: string): IAtlasServerToolRun;
  end;

  /// <summary>Stellt Base bereit: AtlasServer.exe als Kommandozeilenprogramm. Nur im Hauptthread.</summary>
  IAtlasServerProgram = interface
    ['{D85A2F10-7B4E-4C96-A3D1-6F08E5B97C42}']
    /// <summary>Pfad der AtlasServer.exe nach den Einstellungen, auch wenn es sie nicht gibt; '' vor dem
    /// Laden.</summary>
    function Path: string;
    /// <summary>AArguments im Ordner des aktiven Projekts ausführen und bis zum Ende warten, höchstens zehn Minuten.
    /// '' bei Erfolg, sonst die Meldung in der Sprache der Oberfläche; AOutput: Ausgabe des Programms.</summary>
    function Run(const AArguments: string; out AOutput: string): string;
  end;

implementation

end.
