/// <summary>Vertrag der Issues in der Zeilenhistorie: gemeinsame Typen und die Regeln der Auswertung für den
/// Editor.</summary>
/// <remarks>
/// Issues in der Zeilenhistorie (#1275): Typen, die Editor und Auswertung teilen, und die Regeln der Auswertung für
/// den Editor (IAtlasBlameRules). Die Auswertung (Atlas.IDE.Tracker.Issues.Providers.BlameLinks,
/// Atlas.IDE.Tracker.Issues.Internals.BlamePlan) setzt die Regeln um, die Shell reicht sie dem Editor.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Blame;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks;

const
  /// <summary>Befehle im Menü der Randanzeige; Anzeigen und Browser wie bei einer Kennung im Code.</summary>
  cAtlasBlameShow = cAtlasCodeLinkShow;
  cAtlasBlameBrowse = cAtlasCodeLinkBrowse;
  cAtlasBlameCopy = 3;
  cAtlasBlameScope = 4;

type
  /// <summary>Issue mit den Commits, die einen Bereich geändert haben.</summary>
  TAtlasBlameIssue = record
    /// <summary>Erste Fundstelle der Kennung (Key, IssueKey, IssueTarget).</summary>
    Match: TAtlasIssueKeyMatch;
    /// <summary>Indizes in TAtlasBlameIssueList.Commits, neueste zuerst.</summary>
    Commits: TArray<Integer>;
    /// <summary>Zeit des neuesten Commits (UTC).</summary>
    LastDate: TDateTime;
  end;

  TAtlasBlameIssueList = record
    /// <summary>Alle Commits des Bereichs, neueste zuerst.</summary>
    Commits: TArray<TAtlasVcsLineCommit>;
    Issues: TArray<TAtlasBlameIssue>;
    /// <summary>Commits ohne Kennung.</summary>
    Unlinked: Integer;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Ergebnis von History: gelesen, Datei nicht im Repository, git bzw. svn gescheitert.</summary>
  TAtlasBlameHistoryOutcome = (Ok, NotCommitted, Failed);
  /// <summary>Stand einer Kennung im Hover.</summary>
  TAtlasBlameKeyState = (Loading, Found, NotFound, Failed);
{$SCOPEDENUMS OFF}

  TAtlasBlameHistory = record
    Outcome: TAtlasBlameHistoryOutcome;
    /// <summary>Grund bei Failed.</summary>
    VcsOutcome: TAtlasVcsOutcome;
    /// <summary>Commits des Bereichs, neueste zuerst; leer, wenn der Bereich noch nicht übernommen ist.</summary>
    Commits: TArray<TAtlasVcsLineCommit>;
  end;

  /// <summary>Auswertung der Zeilenhistorie für den Editor: Kennungen der Commit-Nachrichten, Bereich und Commits
  /// von „Issues zu dieser Methode“, Stände im Hover, Menü und Klicks. Ohne Zustand; History auch im Hintergrund.
  /// </summary>
  IAtlasBlameRules = interface
    ['{F46F7EE1-9286-4140-B04C-5A4679AE66C5}']
    /// <summary>Kennungen in AMessage ohne Doppelte, in der Reihenfolge des Auftretens.</summary>
    function Keys(const APattern: TAtlasIssueKeyPattern; const AMessage: string): TArray<TAtlasIssueKeyMatch>;
    /// <summary>" · ATL-97" bzw. " · ATL-97, ATL-98" für die Randanzeige; '' ohne Kennung.</summary>
    function CaptionSuffix(const AKeys: TArray<TAtlasIssueKeyMatch>): string;
    /// <summary>ACommits (neueste zuerst) nach Kennung gruppiert.</summary>
    function Group(const APattern: TAtlasIssueKeyPattern; const ACommits: TArray<TAtlasVcsLineCommit>):
      TAtlasBlameIssueList;
    /// <summary>Bereich für ALine (0-basiert) in AText: innerster Methodenrumpf (True, AName voll qualifiziert)
    /// oder die ganze Unit (False, AName '').</summary>
    function Scope(const AText: string; ALine: Integer; out AFirst, ALast: Integer; out AName: string): Boolean;
    /// <summary>Commits, die AFirst..ALast (0-basiert in ABuffer, dem Puffer von AFileName) geändert haben,
    /// höchstens AMaxRevisions; ruft git bzw. svn auf (nur im Hintergrund).</summary>
    function History(const AVcs: IAtlasVersionControl; const AFileName: string; const ABuffer: TArray<string>;
      AFirst, ALast, AMaxRevisions: Integer): TAtlasBlameHistory;
    /// <summary>Arbeitskopie zu AFolder; ohne Versionsverwaltung eine leere (Kind None, nie nil).</summary>
    function Vcs(const AFolder: string): IAtlasVersionControl;
    /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Ganze Nachrichten zu den Revisionen aus blame (ALines) der Datei AFileName; leer, wenn AVcs keine
    /// liefert: Die Randanzeige bleibt dann beim Betreff aus blame. Ruft git bzw. svn auf (nur im Hintergrund).
    /// </summary>
    function Messages(const AVcs: IAtlasVersionControl; const AFileName: string;
      const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>;
    /// <summary>Kurzform: Git 7 Zeichen, SVN „r123“.</summary>
    function ShortRevision(AKind: TAtlasVcsKind; const ARevision: string): string;
    /// <summary>Erste nicht leere Zeile von AMessage.</summary>
    function Subject(const AMessage: string): string;
    /// <summary>Schlüssel des Stands einer Kennung (Muster|Kennung).</summary>
    function StateKey(const APatternKey, AKey: string): string;
    /// <summary>Schlüssel der Zählung: Bereich, Stand der Arbeitskopie (AMarker) und Muster.</summary>
    function CountKey(const AFileName: string; AFirst, ALast: Integer; const AName, AMarker,
      APatternKey: string): string;
    /// <summary>Stand nach der Antwort des Trackers.</summary>
    function LookupState(ASucceeded: Boolean; AError: TAtlasCiFetchError): TAtlasBlameKeyState;
    /// <summary>Was der Hover zeigt: AKnown/AState: gemerkter Stand, ACached: Details im Zwischenspeicher.</summary>
    function ShownState(AKnown: Boolean; AState: TAtlasBlameKeyState; ACached: Boolean): TAtlasBlameKeyState;
    /// <summary>Fehler zur Anzeige: nur bei „nicht gefunden“ und Fehler der gemerkte AError.</summary>
    function ShownError(AShown: TAtlasBlameKeyState; AError: TAtlasCiFetchError): TAtlasCiFetchError;
    /// <summary>Menüeintrag aus Kennung (Index) und Befehl, und zurück.</summary>
    function MenuTag(AKey, ACommand: Integer): Integer;
    /// <summary>Befehl aus dem Menüeintrag ATag (Umkehrung von MenuTag).</summary>
    function MenuCommand(ATag: Integer): Integer;
    /// <summary>Kennung (Index) aus dem Menüeintrag ATag (Umkehrung von MenuTag).</summary>
    function MenuKey(ATag: Integer): Integer;
    /// <summary>Fängt Atlas den Klick ab? Wie bei den Kennungen im Code.</summary>
    function Catches(ALeft, ARight, ACtrl, AShift: Boolean): Boolean;
    /// <summary>Befehl zum Strg+Klick: Anzeigen, mit Umschalt der Browser.</summary>
    function ClickCommand(AShift: Boolean): Integer;
  end;

implementation

end.
