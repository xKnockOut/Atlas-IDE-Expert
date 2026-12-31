/// <summary>Pull Requests zu einem Commit: Verträge für den Anbieter und den Hover der Zeilenhistorie.</summary>
/// <remarks>
/// Pull Requests zu einem Commit (#2588): Der Hover der Zeilenhistorie nennt
/// zum Commit den Pull Request, der ihn gebracht hat, und die dort genannten
/// Issues.
/// - IAtlasTrackerCommitPulls: optionale Fähigkeit eines Anbieters, neben
///   IAtlasTrackerPullRequests; nur GitHub hat sie.
/// - IAtlasCommitPulls: was der Hover fragt. View liest nur den Speicher und
///   stößt die Abfrage im Hintergrund an; gezeichnet wird ohne Netz.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.CommitPulls;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks;

type
  /// <summary>Pull Request, zu dem ein Commit gehört.</summary>
  TAtlasCommitPull = record
    /// <summary>Nummer im Repository.</summary>
    Number: Integer;
    /// <summary>Titel.</summary>
    Title: string;
    /// <summary>Ganze Beschreibung.</summary>
    Body: string;
    /// <summary>Issues, die der Pull Request laut Anbieter schließt, auch von Hand verknüpfte: "owner/repo#42".
    /// </summary>
    Linked: TArray<string>;
    /// <summary>Der Anbieter hat zu Linked nicht geantwortet (Zeitgrenze, Serverfehler, Kontingent, Token): Leer heißt
    /// dann nicht „keine“.</summary>
    LinkedUnknown: Boolean;
    /// <summary>Offen, Entwurf, gemergt oder geschlossen.</summary>
    State: TAtlasTrackerPullState;
  end;

  /// <summary>Optionale Fähigkeit eines Anbieters: Pull Requests zu einem Commit.</summary>
  IAtlasTrackerCommitPulls = interface
    ['{8E0B6E0C-3B5B-4B8E-9C0D-5C1D7F2A9E44}']
    /// <summary>Pull Requests, zu denen ACommit (ganzer Hash) im Repository von ACall gehört; leer ohne. False mit
    /// AError, wenn die Abfrage scheiterte. Im Hintergrund.</summary>
    function CommitPulls(const ACall: TAtlasTrackerCall; const ACommit: string;
      out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Frage des Hovers zu einem Commit.</summary>
  TAtlasCommitPullAsk = record
    /// <summary>Ordner der Datei; seine Arbeitskopie nennt das GitHub-Repository.</summary>
    Folder: string;
    /// <summary>Ganzer Hash des Commits.</summary>
    Commit: string;
    /// <summary>Zeit des Commits (UTC); 0 = unbekannt.</summary>
    Date: TDateTime;
    /// <summary>Tracker des Projekts.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Muster der Kennungen dieses Trackers.</summary>
    Pattern: TAtlasIssueKeyPattern;
    /// <summary>Kennungen aus der Commit-Nachricht.</summary>
    Keys: TArray<TAtlasIssueKeyMatch>;
  end;

  /// <summary>Antwort für den Hover: was bis jetzt bekannt ist.</summary>
  TAtlasCommitPullView = record
    /// <summary>GitHub-Repository der Pull Requests.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Pull Requests zum Commit; leer ohne oder solange nichts bekannt ist.</summary>
    Pulls: TArray<TAtlasCommitPull>;
    /// <summary>Kennungen aus der Commit-Nachricht und den Pull Requests ohne Doppelte; die Nummern der gezeigten
    /// Pull Requests fehlen.</summary>
    Keys: TArray<TAtlasIssueKeyMatch>;
  end;

  /// <summary>Pull Requests zu einem Commit für den Hover der Zeilenhistorie.</summary>
  IAtlasCommitPulls = interface
    ['{4A5D2B37-61F8-4C0B-8D92-0F7E3B6C1A58}']
    /// <summary>Was zu AAsk bekannt ist, ohne Netz. Fehlt etwas oder ist es veraltet, läuft eine Abfrage im
    /// Hintergrund an; brachte sie etwas Neues, folgt AChanged im Hauptthread. Fehler bleiben still.</summary>
    function View(const AAsk: TAtlasCommitPullAsk; const AChanged: TProc): TAtlasCommitPullView;
  end;

implementation

end.
