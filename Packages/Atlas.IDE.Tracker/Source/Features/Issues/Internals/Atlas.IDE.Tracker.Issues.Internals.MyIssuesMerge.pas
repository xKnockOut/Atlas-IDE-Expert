/// <summary>„Alle zusammen“ (#2645): die Issues mehrerer Tracker-Verbindungen in einer Liste, ohne IDE prüfbar.
/// </summary>
/// <remarks>
/// Zusammenführen der Ansichten je Verbindung und Tracker-Projekt (wie bei „Alle Tracker-Projekte“, #1928, aber
/// ohne Gruppen): jede Zeile trägt ihre Quelle (Name bzw. Kürzel der Verbindung und das Projekt für „Beginnen“ und
/// Vorschau); Dubletten (dasselbe Tracker-Projekt über zwei Verbindungen) fallen weg, die erste Quelle gewinnt.
/// Gemeinsame Sortierung nur nach dem, was alle Anbieter liefern: zuletzt geändert, Zustand (offen vor erledigt),
/// Quelle oder Stimmen (#2457); Priorität ist je Anbieter verschieden (Label bzw. Feld) und bleibt außen vor.
/// Filter: offen, mir zugewiesen, Label. Eine Verbindung ohne Ergebnis (fehlgeschlagen, ohne Tracker, wartet) wird ein
/// Hinweis, die übrigen bleiben; bei einem älteren Stand bleiben die Zeilen und der Hinweis kommt dazu. Abfragen
/// stellt die IDE je Verbindung; hier wird nur gerechnet.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MyIssuesMerge;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  /// <summary>Eine Quelle von „Alle zusammen“: Ansicht einer Verbindung und eines Tracker-Projekts.</summary>
  TAtlasMergeSource = record
    /// <summary>Name der Verbindung (Spalte „Quelle“).</summary>
    Name: string;
    /// <summary>Kurzes Kürzel für die Marke; '' = Name.</summary>
    Short: string;
    /// <summary>Anbieter ("github", "youtrack") für die Frage „erledigt?“.</summary>
    Provider: string;
    /// <summary>Tracker-Projekt (GitHub owner/repo, YouTrack-Projekt) zum Erkennen von Dubletten; '' = nie
    /// doppelt.</summary>
    Tracker: string;
    /// <summary>Projekt (Pfad aus „Gilt für“) für „Beginnen“, Vorschau und Statusfeld der Zeilen.</summary>
    Project: string;
    /// <summary>Eigener Anmeldename bei diesem Tracker für „mir zugewiesen“; '' = unbekannt.</summary>
    Me: string;
    /// <summary>Erledigte Zustände der Verbindung (issues.endStates); leer = übliche Namen.</summary>
    EndStates: TArray<string>;
    /// <summary>Ansicht der Verbindung wie bei einem Projekt allein.</summary>
    View: TAtlasIssuesView;
    /// <summary>Marke der Quelle: Kürzel, sonst Name.</summary>
    function Mark: string;
  end;

  /// <summary>Eine Zeile von „Alle zusammen“.</summary>
  TAtlasMergedRow = record
    /// <summary>Issue wie vom Anbieter der Quelle geliefert.</summary>
    Issue: TAtlasTrackerIssue;
    /// <summary>Index der Quelle in TAtlasMergedList.Sources.</summary>
    Source: Integer;
  end;

  /// <summary>Hinweiszeile für eine Verbindung ohne frisches Ergebnis.</summary>
  TAtlasMergeNotice = record
    /// <summary>Index der Quelle in TAtlasMergedList.Sources.</summary>
    Source: Integer;
    /// <summary>Zustand der Verbindung (nie Ready).</summary>
    Status: TAtlasIssuesStatus;
    /// <summary>Fehler der letzten Abfrage (bei Failed und Stale).</summary>
    Error: TAtlasCiFetchError;
  end;

  /// <summary>Ergebnis von „Alle zusammen“.</summary>
  TAtlasMergedList = record
    /// <summary>Quellen in der Folge des Aufrufs.</summary>
    Sources: TArray<TAtlasMergeSource>;
    /// <summary>Zeilen aller Quellen, gefiltert und sortiert.</summary>
    Rows: TArray<TAtlasMergedRow>;
    /// <summary>Hinweiszeilen in der Folge der Quellen.</summary>
    Notices: TArray<TAtlasMergeNotice>;
    /// <summary>Mindestens eine Verbindung fragt noch.</summary>
    Querying: Boolean;
    /// <summary>Marke der Quelle von ARow.</summary>
    function Mark(const ARow: TAtlasMergedRow): string;
    /// <summary>Projekt der Quelle von ARow (für „Beginnen“, Vorschau und Statusfeld).</summary>
    function ProjectOf(const ARow: TAtlasMergedRow): string;
  end;

  /// <summary>Führt die Ansichten mehrerer Verbindungen zu „Alle zusammen“ zusammen.</summary>
  TAtlasMyIssuesMerge = class
  public
    /// <summary>Zeilen aller Quellen ASources ohne Dubletten, gefiltert mit AFilter und sortiert nach AOrder;
    /// Verbindungen ohne frisches Ergebnis als Hinweis.</summary>
    class function Merge(const ASources: TArray<TAtlasMergeSource>; AOrder: TAtlasMergeOrder;
      const AFilter: TAtlasMergeFilter): TAtlasMergedList; static;
    /// <summary>AIssues eines Projekts nach Stimmen wie in „Alle zusammen“ (#2457), als eigene Liste; Gleiches bleibt
    /// in der Folge der Abfrage.</summary>
    class function ByVotes(const AIssues: TArray<TAtlasTrackerIssue>): TArray<TAtlasTrackerIssue>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.IssueWork;

{ TAtlasMergeSource }

function TAtlasMergeSource.Mark: string;
begin
  Result := Trim(Short);
  if Result = '' then
  begin
    Result := Name;
  end;
end;

{ TAtlasMergedList }

function TAtlasMergedList.Mark(const ARow: TAtlasMergedRow): string;
begin
  Result := '';
  if (ARow.Source >= 0) and (ARow.Source <= High(Sources)) then
  begin
    Result := Sources[ARow.Source].Mark;
  end;
end;

function TAtlasMergedList.ProjectOf(const ARow: TAtlasMergedRow): string;
begin
  Result := '';
  if (ARow.Source >= 0) and (ARow.Source <= High(Sources)) then
  begin
    Result := Sources[ARow.Source].Project;
  end;
end;

/// <summary>Gilt AIssue bei der Quelle ASource als erledigt (GitHub „closed“, sonst issues.endStates bzw. übliche
/// Namen)?</summary>
function IsResolved(const ASource: TAtlasMergeSource; const AIssue: TAtlasTrackerIssue): Boolean;
begin
  Result := TAtlasTrackerIssueStates.IsResolvedState(ASource.Provider, AIssue.State, ASource.EndStates);
end;

/// <summary>Ist der Benutzer der Quelle unter „Zuständig“ (mehrere mit „,“)? Verglichen wird der Anmeldename, denn
/// YouTrack zeigt den vollen Namen. Ist einer der beiden unbekannt, bleibt die Zeile stehen.</summary>
function IsMine(const ASource: TAtlasMergeSource; const AIssue: TAtlasTrackerIssue): Boolean;
var
  mName: string;
begin
  if (Trim(ASource.Me) = '') or ((AIssue.AssigneeLogin = '') and (AIssue.Assignee <> '')) then
  begin
    Exit(True);
  end;
  for mName in AIssue.AssigneeLogin.Split([',']) do
  begin
    if SameText(Trim(mName), Trim(ASource.Me)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Trägt AIssue das Label bzw. Tag ALabel (#3803)? Ohne Label immer.</summary>
function HasLabel(const AIssue: TAtlasTrackerIssue; const ALabel: string): Boolean;
var
  mLabel: string;
begin
  if Trim(ALabel) = '' then
  begin
    Exit(True);
  end;
  // Labels ist gekürzt und bei YouTrack leer, Tags fehlen in einem Zwischenspeicher von vor #3803.
  for mLabel in AIssue.Labels + TAtlasIssueTag.Names(AIssue.Tags) do
  begin
    if SameText(Trim(mLabel), Trim(ALabel)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Lässt AFilter AIssue der Quelle ASource stehen?</summary>
function Passes(const ASource: TAtlasMergeSource; const AIssue: TAtlasTrackerIssue;
  const AFilter: TAtlasMergeFilter): Boolean;
begin
  Result := not (AFilter.OpenOnly and IsResolved(ASource, AIssue)) and
    (not AFilter.MineOnly or IsMine(ASource, AIssue)) and HasLabel(AIssue, AFilter.LabelName);
end;

/// <summary>Steht AKey aus demselben Tracker-Projekt wie die Quelle ASource schon in AList?</summary>
function IsDuplicate(const AList: TAtlasMergedList; ASource: Integer; const AKey: string): Boolean;
var
  mTracker: string;
  mRow: TAtlasMergedRow;
begin
  mTracker := Trim(AList.Sources[ASource].Tracker);
  if mTracker = '' then
  begin
    Exit(False);
  end;
  for mRow in AList.Rows do
  begin
    if SameText(mRow.Issue.Key, AKey) and SameText(Trim(AList.Sources[mRow.Source].Tracker), mTracker) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Zeilen der Quelle ASource an AList hängen: gefiltert, ohne Dubletten.</summary>
procedure AddRows(var AList: TAtlasMergedList; ASource: Integer; const AFilter: TAtlasMergeFilter);
var
  mIssue: TAtlasTrackerIssue;
  mRow: TAtlasMergedRow;
begin
  for mIssue in AList.Sources[ASource].View.Items do
  begin
    if Passes(AList.Sources[ASource], mIssue, AFilter) and not IsDuplicate(AList, ASource, mIssue.Key) then
    begin
      mRow.Issue := mIssue;
      mRow.Source := ASource;
      AList.Rows := AList.Rows + [mRow];
    end;
  end;
end;

/// <summary>Hinweis für die Quelle ASource, wenn sie kein frisches Ergebnis hat.</summary>
procedure AddNotice(var AList: TAtlasMergedList; ASource: Integer);
var
  mNotice: TAtlasMergeNotice;
begin
  if AList.Sources[ASource].View.Status = TAtlasIssuesStatus.Ready then
  begin
    Exit;
  end;
  mNotice.Source := ASource;
  mNotice.Status := AList.Sources[ASource].View.Status;
  mNotice.Error := AList.Sources[ASource].View.Error;
  AList.Notices := AList.Notices + [mNotice];
end;

/// <summary>Zuletzt geändert: neuere zuerst, unbekannt (0) am Ende.</summary>
function CompareUpdated(const A, B: TAtlasTrackerIssue): Integer;
begin
  if A.Updated = B.Updated then
  begin
    Result := 0;
  end
  else if (A.Updated = 0) or ((B.Updated <> 0) and (A.Updated < B.Updated)) then
  begin
    Result := 1;
  end
  else
  begin
    Result := -1;
  end;
end;

/// <summary>Offen vor erledigt, dann nach Zustand, dann zuletzt geändert.</summary>
function CompareState(const AList: TAtlasMergedList; const A, B: TAtlasMergedRow): Integer;
begin
  Result := Ord(IsResolved(AList.Sources[A.Source], A.Issue)) - Ord(IsResolved(AList.Sources[B.Source], B.Issue));
  if Result = 0 then
  begin
    Result := CompareText(Trim(A.Issue.State), Trim(B.Issue.State));
  end;
  if Result = 0 then
  begin
    Result := CompareUpdated(A.Issue, B.Issue);
  end;
end;

/// <summary>Meiste Stimmen zuerst, bei gleich vielen zuletzt geändert.</summary>
function CompareVotes(const A, B: TAtlasTrackerIssue): Integer;
begin
  Result := B.Votes - A.Votes;
  if Result = 0 then
  begin
    Result := CompareUpdated(A, B);
  end;
end;

/// <summary>Folge zweier Zeilen nach AOrder; 0 lässt die Folge des Einsammelns (Quelle, Abfrage).</summary>
function CompareRows(const AList: TAtlasMergedList; const A, B: TAtlasMergedRow; AOrder: TAtlasMergeOrder): Integer;
begin
  case AOrder of
    TAtlasMergeOrder.Updated:
      Result := CompareUpdated(A.Issue, B.Issue);
    TAtlasMergeOrder.State:
      Result := CompareState(AList, A, B);
    TAtlasMergeOrder.Votes:
      Result := CompareVotes(A.Issue, B.Issue);
  else
    Result := 0;
  end;
end;

/// <summary>Stabil sortieren (Einfügen; die Liste ist kurz): Gleiches bleibt in Quelle- und Abfragefolge.</summary>
procedure SortRows(var AList: TAtlasMergedList; AOrder: TAtlasMergeOrder);
var
  mIndex, mTarget: Integer;
  mRow: TAtlasMergedRow;
begin
  for mIndex := 1 to High(AList.Rows) do
  begin
    mRow := AList.Rows[mIndex];
    mTarget := mIndex - 1;
    while (mTarget >= 0) and (CompareRows(AList, AList.Rows[mTarget], mRow, AOrder) > 0) do
    begin
      AList.Rows[mTarget + 1] := AList.Rows[mTarget];
      Dec(mTarget);
    end;
    AList.Rows[mTarget + 1] := mRow;
  end;
end;

{ TAtlasMyIssuesMerge }

class function TAtlasMyIssuesMerge.Merge(const ASources: TArray<TAtlasMergeSource>; AOrder: TAtlasMergeOrder;
  const AFilter: TAtlasMergeFilter): TAtlasMergedList;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasMergedList);
  Result.Sources := ASources;
  for mIndex := 0 to High(ASources) do
  begin
    Result.Querying := Result.Querying or ASources[mIndex].View.Querying;
    AddNotice(Result, mIndex);
    // Ein älterer Stand bleibt sichtbar; ohne Tracker, wartend oder fehlgeschlagen nur der Hinweis.
    if ASources[mIndex].View.Status in [TAtlasIssuesStatus.Ready, TAtlasIssuesStatus.Stale] then
    begin
      AddRows(Result, mIndex, AFilter);
    end;
  end;
  SortRows(Result, AOrder);
end;

class function TAtlasMyIssuesMerge.ByVotes(const AIssues: TArray<TAtlasTrackerIssue>): TArray<TAtlasTrackerIssue>;
var
  mList: TAtlasMergedList;
  mIndex: Integer;
begin
  mList := Default(TAtlasMergedList);
  SetLength(mList.Rows, Length(AIssues));
  for mIndex := 0 to High(AIssues) do
  begin
    mList.Rows[mIndex].Issue := AIssues[mIndex];
  end;
  SortRows(mList, TAtlasMergeOrder.Votes);
  Result := nil;
  SetLength(Result, Length(mList.Rows));
  for mIndex := 0 to High(mList.Rows) do
  begin
    Result[mIndex] := mList.Rows[mIndex].Issue;
  end;
end;

end.
