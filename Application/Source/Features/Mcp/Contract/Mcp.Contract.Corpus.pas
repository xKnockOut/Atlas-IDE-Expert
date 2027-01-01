/// <summary>Was run_corpus vom Host braucht: Korpusläufe im Hintergrund starten, verfolgen und abbrechen.</summary>
/// <remarks>
/// Was run_corpus (#3857) vom Host braucht: Regelqualität an fremden Delphi-Projekten messen. Der Host startet dazu den
/// eigenen Server mit --run-corpus im Hintergrund (Adapters.Mcp.Corpus, Core.Linter.CorpusJob); die MCP-Werkzeuge
/// kennen nur diese Unit.</remarks>
unit Mcp.Contract.Corpus;

interface

uses
  System.SysUtils;

type
  /// <summary>Anfrage aus den Argumenten von run_corpus.</summary>
  TMcpCorpusQuery = record
    /// <summary>Korpusliste (absoluter, geprüfter Pfad im Arbeitsordner); '' bei Stand oder Abbruch ohne Liste.
    /// </summary>
    ListFile: string;
    /// <summary>Ablage eines früheren Laufs zum Vergleich (absoluter, geprüfter Pfad); '' = der letzte Lauf.
    /// </summary>
    CompareFile: string;
    /// <summary>Nur den Stand nennen, nichts starten.</summary>
    StatusOnly: Boolean;
    /// <summary>Den laufenden Korpuslauf abbrechen.</summary>
    Cancel: Boolean;
    /// <summary>Prüft den Ordner jedes Projekts, auch die Kopie eines Repositorys, und löst eine Ausnahme aus, wenn er
    /// außerhalb des Arbeitsbereichs liegt; nil = alle erlaubt.</summary>
    CheckFolder: TProc<string>;
  end;

  /// <summary>Korpuslauf des Hosts für run_corpus.</summary>
  IMcpCorpus = interface
    ['{2F6B0C94-8E1D-4A37-B5C2-7D9E3F1A6048}']
    /// <summary>Startet einen Korpuslauf, bricht ihn ab oder nennt den Stand; AFailed bei Fehlern des Aufrufs und nach
    /// einem gescheiterten Lauf.</summary>
    function Run(const AQuery: TMcpCorpusQuery; out AFailed: Boolean): string;
  end;

implementation

end.
