/// <summary>Treffer in „Meine Issues“ und was sie auslösen, ohne Fenster: Klick, Mauszeiger, Kontextmenü.</summary>
/// <remarks>Die Ansicht (Hosting.MyIssues) liefert den Treffer aus ihren Flächen, fragt hier und führt die Antwort bei
/// der Quelle aus (#4382).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Clicks;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
{$SCOPEDENUMS ON}
  /// <summary>Was an einer Stelle des Bereichs liegt (Treffer der Maus).</summary>
  TAtlasIssuesHitKind = (None, Row, Key, PullRequest, Start, Assign, Filter, Continue, Dismiss, Reason,
    Tag);
  /// <summary>Was ein Klick auslöst.</summary>
  TAtlasIssuesClickKind = (
    /// <summary>Nichts.</summary>
    None,
    /// <summary>Issue in der Vorschau zeigen.</summary>
    Preview,
    /// <summary>Issue im Browser öffnen.</summary>
    Browse,
    /// <summary>Pull Request im Browser öffnen.</summary>
    BrowsePullRequest,
    /// <summary>Mit Mode beginnen.</summary>
    Start,
    /// <summary>Aktion Action am Issue.</summary>
    IssueAction,
    /// <summary>Dem Projekt einen Tracker zuordnen.</summary>
    AssignProject,
    /// <summary>Filter der Sprint-Kachel aufheben.</summary>
    ClearFilter,
    /// <summary>Nur noch Issues mit dem getroffenen Tag.</summary>
    FilterTag);
{$SCOPEDENUMS OFF}

  /// <summary>Treffer: Art, Zeile und Tag.</summary>
  TAtlasIssuesHit = record
    /// <summary>Was dort liegt.</summary>
    Kind: TAtlasIssuesHitKind;
    /// <summary>Zeile; -1 sonst.</summary>
    Index: Integer;
    /// <summary>Stelle des Tags in den Tags der Zeile (#3803); -1 sonst.</summary>
    Tag: Integer;
    /// <summary>Treffer der Art AKind mit Index AIndex.</summary>
    class function Create(AKind: TAtlasIssuesHitKind; AIndex: Integer): TAtlasIssuesHit; static;
    /// <summary>Treffer auf den Chip ATag der Zeile ARow.</summary>
    class function OfTag(ARow, ATag: Integer): TAtlasIssuesHit; static;
    /// <summary>Getroffenes Tag in AView; False, wenn der Treffer keines ist oder es dort nicht gibt.</summary>
    function TagIn(const AView: TAtlasIssuesView; out ATag: TAtlasIssueTag): Boolean;
  end;

  /// <summary>Wem das Kontextmenü gilt: Zeile und Issue beim Öffnen. Kommt bei offenem Menü eine neue Liste, gilt der
  /// Klick weiter diesem Issue.</summary>
  TAtlasIssuesMenuTarget = record
    /// <summary>Zeile beim Öffnen; -1 = keine.</summary>
    Row: Integer;
    /// <summary>Issue dieser Zeile; leer ohne HasItem.</summary>
    Item: TAtlasTrackerIssue;
    /// <summary>Zur Zeile gehört ein Issue.</summary>
    HasItem: Boolean;
    /// <summary>Zeile ARow der Ansicht AView.</summary>
    class function Create(const AView: TAtlasIssuesView; ARow: Integer): TAtlasIssuesMenuTarget; static;
    /// <summary>Steht das Issue in der Zeile AIndex von AView?</summary>
    function IsAt(const AView: TAtlasIssuesView; AIndex: Integer): Boolean;
    /// <summary>Sperren des Issues in AView; alles frei, wenn es dort fehlt.</summary>
    function LocksIn(const AView: TAtlasIssuesView): TAtlasIssueRowLocks;
  end;

  /// <summary>Knopf der Zeile: „Beginnen“ oder im Prüfzustand „Prüfen …“ (#2126).</summary>
  TAtlasIssuesRowButton = record
    /// <summary>Der Knopf der Zeile AIndex heißt „Prüfen …“; False ohne Regeln und außerhalb der Liste.</summary>
    class function Reviews(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView; AIndex: Integer):
      Boolean; static;
    /// <summary>Grund, warum er gesperrt ist (#2437); '' = frei.</summary>
    class function Lock(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView; AIndex: Integer):
      string; static;
    /// <summary>Kann „Beginnen“ in AView einen Branch anlegen (Git oder SVN)?</summary>
    class function CanBranch(const AView: TAtlasIssuesView): Boolean; static;
  end;

  /// <summary>Antwort auf einen Klick.</summary>
  TAtlasIssuesClick = record
  strict private
    /// <summary>Antwort der Art AKind.</summary>
    class function OfKind(AKind: TAtlasIssuesClickKind): TAtlasIssuesClick; static;
    /// <summary>Aktion AAction am Issue, wenn AAllowed.</summary>
    class function Act(AAction: TAtlasIssueAction; AAllowed: Boolean): TAtlasIssuesClick; static;
    /// <summary>Klick auf Kennung oder Zeile. Zeilentext und Leerraum lösen ohne Vorschau nichts aus.</summary>
    class function OpenIssue(APreview, AIsKey, ABrowse: Boolean): TAtlasIssuesClick; static;
    /// <summary>Klick auf den Knopf der Zeile AIndex.</summary>
    class function PressButton(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView; AIndex: Integer):
      TAtlasIssuesClick; static;
    /// <summary>Klick in eine Zeile der Liste.</summary>
    class function InRow(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
      const AHit: TAtlasIssuesHit; ABrowse: Boolean): TAtlasIssuesClick; static;
  public
    /// <summary>Was geschieht.</summary>
    Kind: TAtlasIssuesClickKind;
    /// <summary>Art des Beginnens bei Start.</summary>
    Mode: TAtlasIssueStart;
    /// <summary>Aktion bei IssueAction.</summary>
    Action: TAtlasIssueAction;
    /// <summary>Klick auf AHit in AView; ABrowse: mit Strg, öffnet den Browser auch mit issues.preview. Gesperrtes
    /// (#2437) und Beginnen, solange eine Aktion läuft, lösen nichts aus.</summary>
    class function Decide(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
      const AHit: TAtlasIssuesHit; ABrowse: Boolean): TAtlasIssuesClick; static;
    /// <summary>Löst ein Klick auf AHit etwas aus? Für den Mauszeiger; eine laufende Aktion ändert ihn nicht.
    /// </summary>
    class function Reacts(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
      const AHit: TAtlasIssuesHit): Boolean; static;
  end;

  /// <summary>Sichtbare Einträge des Kontextmenüs.</summary>
  TAtlasIssuesMenuState = record
    /// <summary>Vorschau; mit issues.preview zugleich der Standardeintrag.</summary>
    Preview: Boolean;
    /// <summary>Im Browser öffnen.</summary>
    Browse: Boolean;
    /// <summary>Pull Request im Browser öffnen.</summary>
    BrowsePullRequest: Boolean;
    /// <summary>Beginnen mit Branch.</summary>
    StartBranch: Boolean;
    /// <summary>Nur merken.</summary>
    StartRemember: Boolean;
    /// <summary>„Prüfen …“: jede Zeile mit Git oder SVN außer dem aktuellen Issue.</summary>
    Review: Boolean;
    /// <summary>Tracker jetzt abfragen.</summary>
    Query: Boolean;
    /// <summary>Nach Stimmen sortieren (#2457).</summary>
    Votes: Boolean;
    /// <summary>Zugang eintragen.</summary>
    Credentials: Boolean;
    /// <summary>„Beenden“: gilt dem Issue des gezeigten Projekts, auch bei „Alle zusammen“.</summary>
    EndActive: Boolean;
    /// <summary>Sperren des Issues (#2437).</summary>
    Locks: TAtlasIssueRowLocks;
    /// <summary>Einträge für ATarget in AView; ALogin: Die Quelle nimmt Zugangsdaten an.</summary>
    class function Create(const AView: TAtlasIssuesView; const ATarget: TAtlasIssuesMenuTarget; ALogin: Boolean):
      TAtlasIssuesMenuState; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

{ TAtlasIssuesHit }

class function TAtlasIssuesHit.Create(AKind: TAtlasIssuesHitKind; AIndex: Integer): TAtlasIssuesHit;
begin
  Result.Kind := AKind;
  Result.Index := AIndex;
  Result.Tag := -1;
end;

class function TAtlasIssuesHit.OfTag(ARow, ATag: Integer): TAtlasIssuesHit;
begin
  Result := Create(TAtlasIssuesHitKind.Tag, ARow);
  Result.Tag := ATag;
end;

function TAtlasIssuesHit.TagIn(const AView: TAtlasIssuesView; out ATag: TAtlasIssueTag): Boolean;
begin
  ATag := Default(TAtlasIssueTag);
  Result := (Kind = TAtlasIssuesHitKind.Tag) and (Index >= 0) and (Index <= High(AView.Items)) and (Tag >= 0) and
    (Tag <= High(AView.Items[Index].Tags));
  if Result then
  begin
    ATag := AView.Items[Index].Tags[Tag];
  end;
end;

{ TAtlasIssuesMenuTarget }

class function TAtlasIssuesMenuTarget.Create(const AView: TAtlasIssuesView; ARow: Integer): TAtlasIssuesMenuTarget;
begin
  Result.Row := ARow;
  Result.Item := TAtlasTrackerIssue.Empty;
  Result.HasItem := (ARow >= 0) and (ARow <= High(AView.Items));
  if Result.HasItem then
  begin
    Result.Item := AView.Items[ARow];
  end;
end;

function TAtlasIssuesMenuTarget.IsAt(const AView: TAtlasIssuesView; AIndex: Integer): Boolean;
begin
  Result := HasItem and (AIndex >= 0) and (AIndex <= High(AView.Items)) and
    SameText(AView.Items[AIndex].Key, Item.Key) and (AView.Items[AIndex].Title = Item.Title);
end;

function TAtlasIssuesMenuTarget.LocksIn(const AView: TAtlasIssuesView): TAtlasIssueRowLocks;
var
  mIndex: Integer;
begin
  mIndex := Row;
  if not IsAt(AView, mIndex) then
  begin
    // Neue Liste bei offenem Menü: Die Sperren gelten dem Issue, nicht der Zeile.
    mIndex := High(AView.Items);
    while (mIndex >= 0) and not IsAt(AView, mIndex) do
    begin
      Dec(mIndex);
    end;
  end;
  Result := AView.LocksOf(mIndex);
end;

{ TAtlasIssuesRowButton }

class function TAtlasIssuesRowButton.Reviews(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  AIndex: Integer): Boolean;
begin
  Result := (ARules <> nil) and (AIndex >= 0) and (AIndex <= High(AView.Items)) and
    ARules.Reviews(AView.ForRow(AIndex), AView.Items[AIndex]);
end;

class function TAtlasIssuesRowButton.Lock(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  AIndex: Integer): string;
begin
  Result := AView.LocksOf(AIndex).Start;
  if Reviews(ARules, AView, AIndex) then
  begin
    Result := AView.LocksOf(AIndex).Review;
  end;
end;

class function TAtlasIssuesRowButton.CanBranch(const AView: TAtlasIssuesView): Boolean;
begin
  Result := (AView.VcsKind = TAtlasVcsKind.Git) or (AView.VcsKind = TAtlasVcsKind.Svn);
end;

{ TAtlasIssuesClick }

class function TAtlasIssuesClick.OfKind(AKind: TAtlasIssuesClickKind): TAtlasIssuesClick;
begin
  Result.Kind := AKind;
  Result.Mode := TAtlasIssueStart.Branch;
  Result.Action := TAtlasIssueAction.Continue;
end;

class function TAtlasIssuesClick.Act(AAction: TAtlasIssueAction; AAllowed: Boolean): TAtlasIssuesClick;
begin
  Result := OfKind(TAtlasIssuesClickKind.None);
  if AAllowed then
  begin
    Result.Kind := TAtlasIssuesClickKind.IssueAction;
    Result.Action := AAction;
  end;
end;

class function TAtlasIssuesClick.OpenIssue(APreview, AIsKey, ABrowse: Boolean): TAtlasIssuesClick;
begin
  Result := OfKind(TAtlasIssuesClickKind.None);
  if APreview and not ABrowse then
  begin
    Result.Kind := TAtlasIssuesClickKind.Preview;
  end
  else if APreview or AIsKey then
  begin
    Result.Kind := TAtlasIssuesClickKind.Browse;
  end;
end;

class function TAtlasIssuesClick.PressButton(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  AIndex: Integer): TAtlasIssuesClick;
var
  mFree: Boolean;
begin
  mFree := not AView.Starting and (TAtlasIssuesRowButton.Lock(ARules, AView, AIndex) = '');
  if TAtlasIssuesRowButton.Reviews(ARules, AView, AIndex) then
  begin
    Result := Act(TAtlasIssueAction.Review, mFree);
  end
  else
  begin
    Result := OfKind(TAtlasIssuesClickKind.None);
    if mFree then
    begin
      Result.Kind := TAtlasIssuesClickKind.Start;
      Result.Mode := AView.ForRow(AIndex).Options.Start;
    end;
  end;
end;

class function TAtlasIssuesClick.InRow(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  const AHit: TAtlasIssuesHit; ABrowse: Boolean): TAtlasIssuesClick;
begin
  case AHit.Kind of
    TAtlasIssuesHitKind.Row, TAtlasIssuesHitKind.Key:
      Result := OpenIssue(AView.Options.Preview, AHit.Kind = TAtlasIssuesHitKind.Key, ABrowse);
    TAtlasIssuesHitKind.PullRequest:
      Result := OfKind(TAtlasIssuesClickKind.BrowsePullRequest);
    TAtlasIssuesHitKind.Start:
      Result := PressButton(ARules, AView, AHit.Index);
    // Wieder geöffnet (#2127): Weiterarbeiten, Gelesen, Grund in der Vorschau.
    TAtlasIssuesHitKind.Continue:
      Result := Act(TAtlasIssueAction.Continue, not AView.Starting and (AView.LocksOf(AHit.Index).Resume = ''));
    TAtlasIssuesHitKind.Dismiss:
      Result := Act(TAtlasIssueAction.Dismiss, True);
    TAtlasIssuesHitKind.Reason:
      Result := Act(TAtlasIssueAction.Reason, True);
  else
    Result := OfKind(TAtlasIssuesClickKind.None);
  end;
end;

class function TAtlasIssuesClick.Decide(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  const AHit: TAtlasIssuesHit; ABrowse: Boolean): TAtlasIssuesClick;
begin
  Result := OfKind(TAtlasIssuesClickKind.None);
  case AHit.Kind of
    TAtlasIssuesHitKind.Assign:
      Result.Kind := TAtlasIssuesClickKind.AssignProject;
    TAtlasIssuesHitKind.Filter:
      Result.Kind := TAtlasIssuesClickKind.ClearFilter;
    TAtlasIssuesHitKind.Tag:
      Result.Kind := TAtlasIssuesClickKind.FilterTag;
  else
    if (AHit.Index >= 0) and (AHit.Index <= High(AView.Items)) then
    begin
      Result := InRow(ARules, AView, AHit, ABrowse);
    end;
  end;
end;

class function TAtlasIssuesClick.Reacts(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  const AHit: TAtlasIssuesHit): Boolean;
begin
  case AHit.Kind of
    TAtlasIssuesHitKind.None:
      Result := False;
    TAtlasIssuesHitKind.Row:
      Result := AView.Options.Preview;
    TAtlasIssuesHitKind.Start:
      Result := TAtlasIssuesRowButton.Lock(ARules, AView, AHit.Index) = '';
    TAtlasIssuesHitKind.Continue:
      Result := AView.LocksOf(AHit.Index).Resume = '';
  else
    Result := True;
  end;
end;

{ TAtlasIssuesMenuState }

class function TAtlasIssuesMenuState.Create(const AView: TAtlasIssuesView; const ATarget: TAtlasIssuesMenuTarget;
  ALogin: Boolean): TAtlasIssuesMenuState;
var
  mRow: TAtlasIssuesView;
  mBranching, mConfigured: Boolean;
begin
  mRow := AView.ForRow(ATarget.Row);
  mBranching := ATarget.HasItem and TAtlasIssuesRowButton.CanBranch(mRow);
  mConfigured := AView.Status <> TAtlasIssuesStatus.NotConfigured;
  Result.Preview := ATarget.HasItem and mRow.Options.Preview;
  Result.Browse := ATarget.HasItem;
  Result.BrowsePullRequest := ATarget.HasItem and (ATarget.Item.PullRequest.Number > 0);
  Result.StartBranch := mBranching;
  Result.StartRemember := ATarget.HasItem;
  Result.Review := mBranching and not SameText(ATarget.Item.Key, mRow.Active.Key);
  Result.Query := mConfigured;
  // Bei „Alle zusammen“ sortiert die eigene Zeile „Sortierung“.
  Result.Votes := mConfigured and AView.OffersVotes and not AView.Together.Active;
  Result.Credentials := mConfigured and ALogin;
  Result.EndActive := AView.Active.Active;
  Result.Locks := ATarget.LocksIn(AView);
end;

end.
