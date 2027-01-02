/// <summary>Vertrag der Issue-Kennungen im Quelltext: Treffer, Regeln der Erkennung und Kurzabfrage des
/// Hovers.</summary>
/// <remarks>
/// Issue-Kennungen im Quelltext (#1265): Typen, die Editor und Erkennung teilen, die Regeln der Erkennung für den
/// Editor (IAtlasCodeLinkRules) und die Kurzabfrage des Hovers (IAtlasIssueLookups). Die Regeln setzt
/// Atlas.IDE.Tracker.Issues.Providers.CodeLinkRules um (Erkennung: Atlas.IDE.Tracker.Issues.Internals.CodeLinks,
/// Atlas.IDE.Tracker.Issues.Internals.CodeLinkPlan), die Shell reicht sie dem Editor.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.CodeLinks;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

const
  /// <summary>Befehle im Menü einer Kennung (auch zum Strg+Klick).</summary>
  cAtlasCodeLinkShow = 1;
  cAtlasCodeLinkBrowse = 2;
  cAtlasCodeLinkCopy = 3;
  cAtlasCodeLinkStart = 4;

type
{$SCOPEDENUMS ON}
  /// <summary>Zustand am Anfang einer Zeile: im Code oder in einem mehrzeiligen Kommentar, einer mehrzeiligen
  /// Direktive bzw. einer mehrzeiligen Zeichenkette.</summary>
  TAtlasCodeLinkState = (Code, BraceComment, ParenComment, BraceDirective, ParenDirective, MultilineText);
  /// <summary>Wo eine Kennung steht: Kommentar oder String-Literal.</summary>
  TAtlasCodeLinkPlace = (Comment, Literal);
{$SCOPEDENUMS OFF}

  /// <summary>Kommentar bzw. Literal einer Zeile: Zeichen ab 0, AStop ausschließlich; ohne Begrenzer.</summary>
  TAtlasCodeLinkRange = record
    Start: Integer;
    Stop: Integer;
    Place: TAtlasCodeLinkPlace;
  end;

  /// <summary>Wonach gesucht wird; aus dem Tracker des Projekts (IAtlasCodeLinkRules.PatternFor).</summary>
  TAtlasIssueKeyPattern = record
    /// <summary>"github" oder "youtrack"; '' = keine Erkennung.</summary>
    Provider: string;
    /// <summary>YouTrack: Kürzel der Projekte in Großbuchstaben.</summary>
    Projects: TArray<string>;
    /// <summary>GitHub: "owner/repo" des Projekts in Kleinbuchstaben.</summary>
    Repository: string;
    /// <summary>Muster ohne Tracker (erkennt nichts).</summary>
    class function Empty: TAtlasIssueKeyPattern; static;
    /// <summary>Ist ein Tracker eingestellt?</summary>
    function Active: Boolean;
    /// <summary>Für Vergleiche: Anbieter, Projekte und Repository.</summary>
    function Key: string;
  end;

  /// <summary>Gefundene Kennung.</summary>
  TAtlasIssueKeyMatch = record
    /// <summary>Erstes Zeichen ab 0 und Länge im durchsuchten Text.</summary>
    Character: Integer;
    Length: Integer;
    /// <summary>Wie gezeigt und kopiert: "ATL-123" (Kürzel wie im Muster), "#42", "owner/repo#42".</summary>
    Key: string;
    /// <summary>Nummer der Kennung.</summary>
    Number: Integer;
    /// <summary>GitHub "owner/repo" einer fremden Kennung ("owner/repo#42"); '' im eigenen Repository und bei
    /// YouTrack.</summary>
    Repository: string;
    Place: TAtlasCodeLinkPlace;
    /// <summary>Kennung im Tracker von IssueTarget: "ATL-123" bzw. "#42".</summary>
    function IssueKey: string;
    /// <summary>Tracker der Kennung: ATarget, für "owner/repo#42" dasselbe GitHub mit owner/repo als Projekt.
    /// </summary>
    function IssueTarget(const ATarget: TAtlasTrackerTarget): TAtlasTrackerTarget;
  end;

  /// <summary>Kennung einer Zeile im ganzen Text.</summary>
  TAtlasIssueKeyLineMatch = record
    /// <summary>Zeile ab 0.</summary>
    Line: Integer;
    Match: TAtlasIssueKeyMatch;
  end;

  /// <summary>Erkennung der Kennungen für den Editor: Muster, Zustände und Kennungen einer Zeile, welcher Stand
  /// neu gerechnet wird, welche gezeichnete Zeile zum Stand gehört und welche Klicks Atlas abfängt.</summary>
  IAtlasCodeLinkRules = interface
    ['{5C70899C-1957-4686-8DF8-D8A59DEBD350}']
    /// <summary>Muster für ATarget; Empty, wenn ATarget nicht eingerichtet ist (ohne Anbieter, GitHub ohne
    /// owner/repo, YouTrack ohne Kürzel).</summary>
    function PatternFor(const ATarget: TAtlasTrackerTarget): TAtlasIssueKeyPattern;
    /// <summary>Zustand am Anfang jeder Zeile (gleich lang wie ALines).</summary>
    function States(const ALines: TArray<string>): TArray<TAtlasCodeLinkState>;
    /// <summary>Kennungen von ALine mit dem Zustand AState am Zeilenanfang (aus States).</summary>
    function LineMatches(const APattern: TAtlasIssueKeyPattern; const ALine: string; AState: TAtlasCodeLinkState;
      const ACommitPattern: string): TArray<TAtlasIssueKeyMatch>;
    /// <summary>Schlüssel des Musters: Tracker ATarget und Commit-Präfix ACommit.</summary>
    function PatternKey(const ATarget: TAtlasTrackerTarget; const ACommit: string): string;
    /// <summary>Zeigt AFileName Kennungen (Pascal-Quelltext)?</summary>
    function IsPascal(const AFileName: string): Boolean;
    /// <summary>Gilt der gemerkte Stand (AFileName, AVersion, APatternKey) noch für den Puffer ASnapshotFile mit
    /// ASnapshotVersion und das Muster AKey?</summary>
    function Unchanged(ASnapshotVersion: Cardinal; const ASnapshotFile, AKey: string; AVersion: Cardinal;
      const AFileName, APatternKey: string): Boolean;
    /// <summary>Zeile (0-basiert) von ALines, die der Editor als logische Zeile ALineNum (1-basiert) mit dem Text
    /// AText zeichnet; -1, wenn sie außerhalb liegt oder der Text abweicht.</summary>
    function PaintedLine(ALineNum: Integer; const AText: string; const ALines: TArray<string>): Integer;
    /// <summary>Fängt Atlas den Klick ab? Strg+Linksklick oder Rechtsklick ohne Umschalt.</summary>
    function Catches(ALeft, ARight, ACtrl, AShift: Boolean): Boolean;
    /// <summary>Befehl zum Strg+Klick (cAtlasCodeLinkShow, mit Umschalt cAtlasCodeLinkBrowse).</summary>
    function ClickCommand(AShift: Boolean): Integer;
  end;

  /// <summary>Ende einer Kurzabfrage (#1265); im Hauptthread.</summary>
  TAtlasIssueLookupDone = reference to procedure(ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails;
    AError: TAtlasCiFetchError);

  /// <summary>Kurzabfrage für den Hover über Kennungen (#1265): Zwischenspeicher der Issue-Vorschau und Abfrage
  /// ohne Kommentare im Hintergrund.</summary>
  IAtlasIssueLookups = interface
    ['{1C18E70A-CB5C-4B49-BF54-4E2DF7EDB5CF}']
    /// <summary>Letzter Stand von AKey aus dem Zwischenspeicher; ohne Netz.</summary>
    function Peek(const ATarget: TAtlasTrackerTarget; const AKey: string; out ADetails: TAtlasTrackerDetails): Boolean;
    /// <summary>Ist der Stand so frisch, dass der Hover nicht neu fragt?</summary>
    function Fresh(const ADetails: TAtlasTrackerDetails): Boolean;
    /// <summary>AKey im Hintergrund abfragen; ADone im Hauptthread, auch sofort.</summary>
    procedure Lookup(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasIssueLookupDone);
  end;

implementation

{ TAtlasIssueKeyPattern }

class function TAtlasIssueKeyPattern.Empty: TAtlasIssueKeyPattern;
begin
  Result.Provider := '';
  Result.Projects := nil;
  Result.Repository := '';
end;

function TAtlasIssueKeyPattern.Active: Boolean;
begin
  Result := Provider <> '';
end;

function TAtlasIssueKeyPattern.Key: string;
begin
  Result := Provider + '|' + string.Join(',', Projects) + '|' + Repository;
end;

{ TAtlasIssueKeyMatch }

function TAtlasIssueKeyMatch.IssueKey: string;
begin
  if Repository <> '' then
  begin
    Result := '#' + IntToStr(Number);
  end
  else
  begin
    Result := Key;
  end;
end;

function TAtlasIssueKeyMatch.IssueTarget(const ATarget: TAtlasTrackerTarget): TAtlasTrackerTarget;
begin
  Result := ATarget;
  if Repository <> '' then
  begin
    Result.Project := Repository;
  end;
end;

end.
