/// <summary>Entscheidungen von „Meine Issues“, ohne IDE prüfbar.</summary>
/// <remarks>
/// Die Teile der Sitzung (IdeMyIssues, IssuesContext, IssuesQuery, IssuesStatus …) rufen hier an und kümmern sich nur
/// noch um Kontext, Dienste und Fenster (#765, #1967):
/// - „Alle Tracker-Projekte“ (#1928): Gruppen aus den Ansichten je Tracker-Projekt, nur gemeinsame Abfragen, die
///   gewählte Abfrage nach Namen;
/// - „Alle zusammen“ (#2645): eine Liste aus denselben Ansichten (TAtlasMyIssuesMerge) mit Quelle je Zeile,
///   Sortierung, Filter und den Labels zur Auswahl; Quellen ohne frisches Ergebnis als Hinweis darunter;
/// - das Projekt einer Zeile, für „Beginnen“, Vorschau und Statusfeld;
/// - was nur für ein Projekt gilt (laufende Abfrage, Filter der Sprint-Kachel);
/// - welche Zeilen ohne Recht im Tracker gesperrt sind (#2437), nach dem Recht im Projekt der Zeile;
/// - Name und Punkt im Titel (#1271) nach der Wahl der Klappliste, für Kachel und Ansicht gleich;
/// - was eine Aktion an einer Zeile auslöst („Prüfen“, „Weiterarbeiten“, wieder geöffnete Issues);
/// - Zeilen ohne Stimmen, wenn issues.reactions aus ist (#2457).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
{$SCOPEDENUMS ON}
  /// <summary>Aktion an einer Zeile (wie TAtlasIssueAction der Oberfläche).</summary>
  TAtlasIssueRowAction = (Continue, Dismiss, Reason, Review, Star);
  /// <summary>Was die Aktion auslöst: prüfen, weiterarbeiten, Marke ausblenden, Grund zeigen, Stern umschalten,
  /// nichts (ohne Dienst der wieder geöffneten Issues).</summary>
  TAtlasIssueRowStep = (Review, Resume, Dismiss, Reason, Star, Skip);
{$SCOPEDENUMS OFF}

  /// <summary>Ansicht eines Tracker-Projekts für „Alle“: Kopf (Caption, Project) und Ansicht.</summary>
  TAtlasIssuesGroupView = record
    Caption: string;
    Project: string;
    View: TAtlasIssuesView;
  end;

  /// <summary>Quelle für „Alle zusammen“ (#2645): Tracker-Projekt der Klappliste mit Ziel und Ansicht.</summary>
  TAtlasIssuesTogetherSource = record
    /// <summary>Eintrag der Klappliste (Verbindung, Tracker-Projekt, „Gilt für“).</summary>
    Choice: TAtlasTrackerChoice;
    /// <summary>Aufgelöstes Ziel (Anbieter, Server, Tracker-Projekt).</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Eigener Login bei diesem Tracker; '' = unbekannt.</summary>
    Me: string;
    /// <summary>Erledigte Zustände der Verbindung; leer = übliche Namen.</summary>
    EndStates: TArray<string>;
    /// <summary>Ansicht wie bei diesem Projekt allein.</summary>
    View: TAtlasIssuesView;
  end;

  /// <summary>Filter der Sprint- oder Versionen-Kachel (#1277): nur für Project.</summary>
  TAtlasIssuesFilter = record
    /// <summary>Text der Filterzeile; '' ohne Filter.</summary>
    Caption: string;
    /// <summary>Projekt, in dem er gesetzt ist.</summary>
    Project: string;
    /// <summary>Issues, die statt der Liste gezeigt werden.</summary>
    Issues: TArray<TAtlasTrackerIssue>;
  end;

  /// <summary>Tracker eines Projekts, für die Sperren seiner Zeilen (#2437).</summary>
  TAtlasIssuesRowTracker = record
    /// <summary>Aufgelöstes Ziel.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>„Beginnen“ ändert dort das Issue im Tracker, braucht also ein Recht.</summary>
    StartNeedsRight: Boolean;
    /// <summary>„Prüfen …“ ändert das Issue selbst, braucht also ein Recht.</summary>
    ReviewNeedsRight: Boolean;
  end;

  /// <summary>Tracker des Projekts AProject.</summary>
  TAtlasIssuesRowTrackerOf = reference to function(const AProject: string): TAtlasIssuesRowTracker;

  /// <summary>Kennungen mit neuen Änderungen im Projekt AProject.</summary>
  TAtlasIssuesUnseenOf = reference to function(const AProject: string): TArray<string>;

  TAtlasMyIssuesPlan = class
  public
    /// <summary>Abfragen aus AQueries, die es (nach Name) auch in AOther gibt.</summary>
    class function CommonQueries(const AQueries, AOther: TArray<TAtlasTrackerQuery>): TArray<TAtlasTrackerQuery>;
      static;
    /// <summary>„Alle Tracker-Projekte“: Gruppen AGroups (je höchstens APerGroup Zeilen) auf der Ansicht ABase des
    /// gezeigten Projekts; ohne Filter der Sprint-Kachel; die gewählte Abfrage bleibt nach Namen, wenn alle sie
    /// kennen.</summary>
    class function AllView(const ABase: TAtlasIssuesView; const AGroups: TArray<TAtlasIssuesGroupView>;
      APerGroup: Integer): TAtlasIssuesView; static;
    /// <summary>„Alle zusammen“ (#2645): die Zeilen aller Quellen ASources in einer Liste auf der Ansicht ABase des
    /// gezeigten Projekts, gefiltert mit AFilter und sortiert nach AOrder.</summary>
    class function TogetherView(const ABase: TAtlasIssuesView; const ASources: TArray<TAtlasIssuesTogetherSource>;
      AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter): TAtlasIssuesView; static;
    /// <summary>Projekt der Zeile mit AIssue in AView bei „Alle Tracker-Projekte“ bzw. „Alle zusammen“; '' ohne.
    /// Kennung und Titel müssen gleich sein und bei mehreren auch die letzte Änderung: „#12“ kann es in zwei
    /// Repositorys geben. Kam nach dem Klick eine neuere Liste, zählt die einzige passende Zeile.</summary>
    class function ProjectOfRow(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string; static;
    /// <summary>Vorderstes Projekt aus AWaiting, das ACanFetch gelten lässt; es und die davor fallen aus AWaiting.
    /// False, wenn keines übrig ist.</summary>
    class function TakeWaiting(var AWaiting: TArray<string>; const ACanFetch: TFunc<string, Boolean>;
      out AProject: string): Boolean; static;
    /// <summary>Erstes Projekt aus AProjects, dessen Tracker (gleicher Index in ATargets) ATarget ist: gleiche
    /// Verbindung und gleiches Tracker-Projekt, die Abfrage zählt nicht. Sonst das erste mit dieser Verbindung ohne
    /// eigenes Tracker-Projekt (ganzes YouTrack; nicht bei GitHub: „#12“ gilt je Repository); '' ohne.</summary>
    class function ProjectOfTracker(const AProjects: TArray<string>; const ATargets: TArray<TAtlasTrackerTarget>;
      const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Projekt aus AProjects, in dem ein Issue des Trackers ATarget beginnt: ADialogProject, wenn „Issue
    /// anlegen“ dort offen war und es diesen Tracker hat; sonst das zum Tracker (wie ProjectOfTracker); sonst
    /// ADialogProject auch, wenn der Dialog nur in ein anderes Tracker-Projekt desselben Servers angelegt hat (nicht
    /// bei GitHub); '' = keines, dann nicht beginnen.</summary>
    class function StartProject(const AProjects: TArray<string>; const ATargets: TArray<TAtlasTrackerTarget>;
      const ATarget: TAtlasTrackerTarget; const ADialogProject: string): string; static;
    /// <summary>Gilt ein Stand für AOwner (gesetzt) im Projekt AProject (ohne Groß-/Kleinschreibung)?</summary>
    class function SameProject(const AOwner, AProject: string): Boolean; static;
    /// <summary>Filter der Sprint-Kachel (ACaption, gesetzt in AFilterProject) für AProject?</summary>
    class function FilterApplies(const ACaption, AFilterProject, AProject: string): Boolean; static;
    /// <summary>Was AAction auslöst; AHasReopened: Dienst der wieder geöffneten Issues läuft.</summary>
    class function StepOf(AAction: TAtlasIssueRowAction; AHasReopened: Boolean): TAtlasIssueRowStep; static;
    /// <summary>Geltende Sortierung zur gewählten AOrder: Ohne gezeigte Stimmen (AReactions: issues.reactions) gilt
    /// statt „Stimmen“ „zuletzt geändert“ (#2457).</summary>
    class function OrderOf(AOrder: TAtlasMergeOrder; AReactions: Boolean): TAtlasMergeOrder; static;
    /// <summary>Ansicht AView eines Projekts in der Sortierung AOrder: Votes ordnet eine eigene Kopie der Zeilen nach
    /// Stimmen (#2457), sonst bleibt die Folge der Abfrage. AOrder und AFilter stehen danach in Together.</summary>
    class function InOrder(const AView: TAtlasIssuesView; AOrder: TAtlasMergeOrder;
      const AFilter: TAtlasMergeFilter): TAtlasIssuesView; static;
    /// <summary>Ansicht AView, wenn nur ein Projekt gezeigt wird: Gilt ATile für das Projekt, stehen dessen Issues
    /// statt der Liste da; AOrder und AFilter wie bei InOrder, auch für sie.</summary>
    class function SingleView(const AView: TAtlasIssuesView; const ATile: TAtlasIssuesFilter; AOrder: TAtlasMergeOrder;
      const AFilter: TAtlasMergeFilter): TAtlasIssuesView; static;
    /// <summary>AView ohne Stimmen an den Zeilen (issues.reactions aus, #2457); die Zeilen sind eine eigene Kopie,
    /// der gemerkte Stand behält seine Stimmen.</summary>
    class function WithoutVotes(const AView: TAtlasIssuesView): TAtlasIssuesView; static;
    /// <summary>Sperren der Zeilen von AView (#2437): Recht „Issue bearbeiten“ im Projekt der Zeile. ATrackerOf wird
    /// einmal je Projekt gefragt; ohne ARights (nil) leer.</summary>
    class function RowLocks(const AView: TAtlasIssuesView; const ARights: IAtlasTrackerRights;
      const ATrackerOf: TAtlasIssuesRowTrackerOf): TArray<TAtlasIssueRowLocks>; static;
    /// <summary>Issue AKey (ohne Groß-/Kleinschreibung) aus AItems, die Kennung wie gefragt; steht es nicht darin,
    /// nur mit Kennung.</summary>
    class function ItemOf(const AItems: TArray<TAtlasTrackerIssue>; const AKey: string): TAtlasTrackerIssue; static;
    /// <summary>Projekt im Titel zur Wahl AKey der Klappliste AChoices: „Verbindung · Projekt“ der gewählten Zeile,
    /// „Alle Tracker-Projekte“ bzw. „Alle zusammen“; automatisch (und ohne passende Zeile) AProjectName.</summary>
    class function ChosenName(const AChoices: TArray<TAtlasTrackerChoice>; const AKey, AProjectName: string): string;
      static;
    /// <summary>Punkt im Titel: Hat eines der gezeigten Projekte AProjects neue Änderungen?</summary>
    class function AnyUnseen(const AProjects: TArray<string>; const AUnseenOf: TAtlasIssuesUnseenOf): Boolean; static;
    /// <summary>Titel der Kachel aus der Wahl AChoices, AKey, AProjectName (ChosenName) und den gezeigten Projekten
    /// AProjects (AnyUnseen).</summary>
    class function Title(const AChoices: TArray<TAtlasTrackerChoice>; const AKey, AProjectName: string;
      const AProjects: TArray<string>; const AUnseenOf: TAtlasIssuesUnseenOf): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesMerge,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.Rights,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryText;

const
  /// <summary>Damit nennt eine Abfrage bei GitHub selbst ein Repository.</summary>
  cGitHubPlace = 'repo:';

/// <summary>Ansicht für mehrere Tracker-Projekte auf ABase: ohne Zeilen, Gruppen, Punkte und den Filter der
/// Sprint-Kachel (er gilt nur für ein Board).</summary>
function EmptyOverview(const ABase: TAtlasIssuesView): TAtlasIssuesView;
begin
  Result := ABase;
  Result.Items := nil;
  Result.Unseen := nil;
  Result.Groups := nil;
  Result.Filter := '';
  Result.Querying := False;
  Result.Status := TAtlasIssuesStatus.NotConfigured;
end;

/// <summary>Trefferzahl der Abfrage AKey in AView; -1 ohne.</summary>
function CountIn(const AView: TAtlasIssuesView; const AKey: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  mIndex := TAtlasTrackerQueries.IndexOfKey(AView.Queries, AKey);
  if (mIndex >= 0) and (mIndex <= High(AView.QueryCounts)) then
  begin
    Result := AView.QueryCounts[mIndex];
  end;
end;

/// <summary>Nennt AQuery selbst, wo gesucht wird? Dann zählt jedes Tracker-Projekt desselben Servers auch dieselben
/// Issues.</summary>
function NamesPlace(const AQuery: string): Boolean;
begin
  Result := TAtlasYouTrackQueryText.NamesProject(AQuery) or ContainsText(AQuery, cGitHubPlace);
end;

/// <summary>Trefferzahlen der Abfragen von AView (#2440): die Summe über AViews, -1, wenn einem Projekt die Zahl
/// fehlt oder mehrere dieselben Issues zählen. Leer, wenn nicht jedes Projekt gezählt hat: Längen gekürzter Listen
/// lassen sich nicht addieren.</summary>
procedure AddCountsUp(const AViews: TArray<TAtlasIssuesView>; var AView: TAtlasIssuesView);
var
  mView: TAtlasIssuesView;
  mIndex, mCount: Integer;
begin
  AView.QueryCounts := nil;
  AView.QueryCountsExact := Length(AViews) > 0;
  for mView in AViews do
  begin
    AView.QueryCountsExact := AView.QueryCountsExact and mView.QueryCountsExact;
  end;
  if not AView.QueryCountsExact then
  begin
    Exit;
  end;
  SetLength(AView.QueryCounts, Length(AView.Queries));
  for mIndex := 0 to High(AView.Queries) do
  begin
    if (Length(AViews) > 1) and NamesPlace(AView.Queries[mIndex].Query) then
    begin
      AView.QueryCounts[mIndex] := -1;
    end;
    for mView in AViews do
    begin
      mCount := CountIn(mView, AView.Queries[mIndex].Key);
      if (mCount < 0) or (AView.QueryCounts[mIndex] < 0) then
      begin
        AView.QueryCounts[mIndex] := -1;
      end
      else
      begin
        Inc(AView.QueryCounts[mIndex], mCount);
      end;
    end;
  end;
end;

/// <summary>Die in ABase gewählte Abfrage in AView wählen; -1, wenn sie nicht jedes Projekt kennt.</summary>
procedure KeepQuery(const ABase: TAtlasIssuesView; var AView: TAtlasIssuesView);
var
  mIndex: Integer;
  mSelected: string;
begin
  mSelected := '';
  if (ABase.QueryIndex >= 0) and (ABase.QueryIndex <= High(ABase.Queries)) then
  begin
    mSelected := ABase.Queries[ABase.QueryIndex].Key;
  end;
  AView.QueryIndex := -1;
  for mIndex := 0 to High(AView.Queries) do
  begin
    if SameText(AView.Queries[mIndex].Key, mSelected) then
    begin
      AView.QueryIndex := mIndex;
    end;
  end;
end;

/// <summary>Letzter Teil eines Tracker-Projekts: bei GitHub das Repository ohne Besitzer.</summary>
function ShortProject(const AProject: string): string;
begin
  Result := Trim(AProject);
  Result := Copy(Result, LastDelimiter('/', Result) + 1, MaxInt);
end;

/// <summary>Marke der Quelle AIndex: Name der Verbindung; teilt sie ihn mit einer anderen Quelle, das
/// Tracker-Projekt.</summary>
function MarkOf(const ASources: TArray<TAtlasIssuesTogetherSource>; AIndex: Integer): string;
var
  mIndex: Integer;
  mShared: Boolean;
begin
  mShared := False;
  for mIndex := 0 to High(ASources) do
  begin
    mShared := mShared or ((mIndex <> AIndex) and
      SameText(ASources[mIndex].Choice.Connection, ASources[AIndex].Choice.Connection));
  end;
  Result := '';
  if mShared then
  begin
    Result := ShortProject(ASources[AIndex].Choice.Project);
  end;
  if Result = '' then
  begin
    Result := ASources[AIndex].Choice.Connection;
  end;
end;

/// <summary>Quelle ASource für die Zeilen der Ansicht; AMark: ihre Marke.</summary>
function OriginFrom(const ASource: TAtlasIssuesTogetherSource; const AMark: string): TAtlasIssuesOrigin;
begin
  Result := Default(TAtlasIssuesOrigin);
  Result.Mark := AMark;
  Result.Caption := ASource.Choice.Caption;
  Result.Project := ASource.Choice.Match;
  Result.ActiveKey := ASource.View.Active.Key;
  Result.Unseen := ASource.View.Unseen;
  Result.Reopened := ASource.View.Reopened;
  Result.ReviewStates := ASource.View.ReviewStates;
  Result.Options := ASource.View.Options;
  Result.VcsKind := ASource.View.VcsKind;
  Result.Target := ASource.Target;
end;

/// <summary>Quelle ASource zum Zusammenführen; dasselbe Tracker-Projekt am selben Server zählt nur einmal.</summary>
function MergeSourceOf(const ASource: TAtlasIssuesTogetherSource; const AMark: string): TAtlasMergeSource;
begin
  Result := Default(TAtlasMergeSource);
  Result.Name := ASource.Choice.Caption;
  Result.Short := AMark;
  Result.Provider := ASource.Target.Provider;
  if ASource.Target.Project <> '' then
  begin
    Result.Tracker := ASource.Target.Server + ' ' + ASource.Target.Project;
  end;
  Result.Project := ASource.Choice.Match;
  Result.Me := ASource.Me;
  Result.EndStates := ASource.EndStates;
  Result.View := ASource.View;
end;

/// <summary>Label ALabel sortiert in ALabels einfügen, wenn es dort (ohne Groß-/Kleinschreibung) fehlt.</summary>
procedure AddLabelSorted(var ALabels: TArray<string>; const ALabel: string);
var
  mIndex: Integer;
begin
  mIndex := 0;
  while (mIndex <= High(ALabels)) and (CompareText(ALabels[mIndex], ALabel) < 0) do
  begin
    Inc(mIndex);
  end;
  if (Trim(ALabel) <> '') and ((mIndex > High(ALabels)) or not SameText(ALabels[mIndex], ALabel)) then
  begin
    Insert(ALabel, ALabels, mIndex);
  end;
end;

/// <summary>Labels der Zeilen von AView in ALabels, mit issues.tags (#3803) auch die Tags, die dann an den Zeilen
/// stehen.</summary>
procedure AddLabelsOf(const AView: TAtlasIssuesView; var ALabels: TArray<string>);
var
  mIssue: TAtlasTrackerIssue;
  mLabel: string;
  mNames: TArray<string>;
begin
  for mIssue in AView.Items do
  begin
    mNames := mIssue.Labels;
    if AView.Options.Tags then
    begin
      mNames := mNames + TAtlasIssueTag.Names(mIssue.Tags);
    end;
    for mLabel in mNames do
    begin
      AddLabelSorted(ALabels, mLabel);
    end;
  end;
end;

/// <summary>Zeilen und Hinweise aus AList in AView; ein Hinweis ist ein Kopf ohne Zeilen unter der Liste.</summary>
procedure TakeMerged(const AList: TAtlasMergedList; var AView: TAtlasIssuesView);
var
  mRow: TAtlasMergedRow;
  mNotice: TAtlasMergeNotice;
  mGroup: TAtlasIssuesGroup;
begin
  for mRow in AList.Rows do
  begin
    AView.Items := AView.Items + [mRow.Issue];
    AView.Together.Rows := AView.Together.Rows + [mRow.Source];
  end;
  for mNotice in AList.Notices do
  begin
    mGroup := Default(TAtlasIssuesGroup);
    mGroup.Caption := AList.Sources[mNotice.Source].Name;
    mGroup.Project := AList.Sources[mNotice.Source].Project;
    mGroup.First := Length(AView.Items);
    mGroup.Total := -1;
    mGroup.Status := mNotice.Status;
    mGroup.Error := mNotice.Error;
    mGroup.Querying := AList.Sources[mNotice.Source].View.Querying;
    AView.Groups := AView.Groups + [mGroup];
  end;
end;

/// <summary>Projekt der Zeile AIndex: bei „Alle zusammen“ das ihrer Quelle, bei „Alle Tracker-Projekte“ das ihrer
/// Gruppe; '' ohne beides.</summary>
function ProjectAt(const AView: TAtlasIssuesView; AIndex: Integer): string;
var
  mGroup: Integer;
  mOrigin: TAtlasIssuesOrigin;
begin
  Result := '';
  if AView.Together.OriginOf(AIndex, mOrigin) then
  begin
    Exit(mOrigin.Project);
  end;
  mGroup := TAtlasMyIssues.GroupOf(AView, AIndex);
  if mGroup >= 0 then
  begin
    Result := AView.Groups[mGroup].Project;
  end;
end;

/// <summary>Projekt, dessen Tracker für die Zeile AIndex gilt; ohne Quelle und Gruppe das der Ansicht, '' unbekannt.
/// </summary>
function TrackerProjectAt(const AView: TAtlasIssuesView; AIndex: Integer): string;
begin
  Result := ProjectAt(AView, AIndex);
  if (Result = '') and not AView.Together.Active then
  begin
    Result := AView.Project;
  end;
end;

/// <summary>Grund, warum „Weiterarbeiten“ an der Zeile AIndex gesperrt ist; AStart sperrt dort „Beginnen“. Auf dem
/// gemerkten Branch weiterzuarbeiten schreibt nichts in den Tracker (#2127) und ist frei.</summary>
function ResumeLock(const AView: TAtlasIssuesView; AIndex: Integer; const AStart: string): string;
var
  mReopen: TAtlasTrackerReopen;
begin
  Result := AStart;
  if (AStart <> '') and AView.ForRow(AIndex).ReopenOf(AView.Items[AIndex].Key, mReopen) and
    (mReopen.Branch <> '') then
  begin
    Result := '';
  end;
end;

/// <summary>Sperren der Zeile AIndex beim Tracker ATracker nach ARights.</summary>
function LocksAt(const AView: TAtlasIssuesView; AIndex: Integer; const ATracker: TAtlasIssuesRowTracker;
  const ARights: IAtlasTrackerRights): TAtlasIssueRowLocks;
var
  mReason: string;
begin
  Result := Default(TAtlasIssueRowLocks);
  mReason := TAtlasTrackerRightsPlan.Lock(ARights, TAtlasTrackerRightAsk.ForIssue(ATracker.Target,
    AView.Items[AIndex].Key, AView.Items[AIndex].Author),
    TAtlasTrackerRightsPlan.AssignRight(ATracker.Target));
  if ATracker.StartNeedsRight then
  begin
    Result.Start := mReason;
  end;
  Result.Resume := ResumeLock(AView, AIndex, Result.Start);
  if ATracker.ReviewNeedsRight then
  begin
    Result.Review := mReason;
  end;
end;

class function TAtlasMyIssuesPlan.CommonQueries(const AQueries,
  AOther: TArray<TAtlasTrackerQuery>): TArray<TAtlasTrackerQuery>;
var
  mQuery, mOther: TAtlasTrackerQuery;
begin
  Result := nil;
  for mQuery in AQueries do
  begin
    for mOther in AOther do
    begin
      if SameText(mQuery.Key, mOther.Key) then
      begin
        Result := Result + [mQuery];
        Break;
      end;
    end;
  end;
end;

class function TAtlasMyIssuesPlan.AllView(const ABase: TAtlasIssuesView; const AGroups: TArray<TAtlasIssuesGroupView>;
  APerGroup: Integer): TAtlasIssuesView;
var
  mGroup: TAtlasIssuesGroupView;
  mViews: TArray<TAtlasIssuesView>;
begin
  Result := EmptyOverview(ABase);
  mViews := nil;
  for mGroup in AGroups do
  begin
    TAtlasMyIssues.AddGroup(Result, mGroup.Caption, mGroup.Project, mGroup.View, APerGroup);
    Result.Querying := Result.Querying or mGroup.View.Querying;
    Result.Status := TAtlasIssuesStatus.Ready;
    // Eine Abfrage für alle: nur Abfragen, die jedes Tracker-Projekt kennt.
    Result.Queries := CommonQueries(Result.Queries, mGroup.View.Queries);
    mViews := mViews + [mGroup.View];
  end;
  KeepQuery(ABase, Result);
  AddCountsUp(mViews, Result);
end;

class function TAtlasMyIssuesPlan.TogetherView(const ABase: TAtlasIssuesView;
  const ASources: TArray<TAtlasIssuesTogetherSource>; AOrder: TAtlasMergeOrder;
  const AFilter: TAtlasMergeFilter): TAtlasIssuesView;
var
  mIndex: Integer;
  mMerge: TArray<TAtlasMergeSource>;
  mList: TAtlasMergedList;
  mMark: string;
  mViews: TArray<TAtlasIssuesView>;
begin
  Result := EmptyOverview(ABase);
  mViews := nil;
  // Verbindung, Tracker-Projekt und Abfrage eines Projekts gelten nicht für die gemeinsame Liste.
  Result.QueryText := '';
  Result.Together := Default(TAtlasIssuesTogether);
  Result.Together.Active := True;
  Result.Together.Order := AOrder;
  Result.Together.Filter := AFilter;
  SetLength(mMerge, Length(ASources));
  for mIndex := 0 to High(ASources) do
  begin
    mMark := MarkOf(ASources, mIndex);
    mMerge[mIndex] := MergeSourceOf(ASources[mIndex], mMark);
    Result.Together.Origins := Result.Together.Origins + [OriginFrom(ASources[mIndex], mMark)];
    Result.Together.KnowsMe := Result.Together.KnowsMe or (ASources[mIndex].Me <> '');
    Result.Unseen := Result.Unseen + ASources[mIndex].View.Unseen;
    Result.Status := TAtlasIssuesStatus.Ready;
    Result.Queries := CommonQueries(Result.Queries, ASources[mIndex].View.Queries);
    mViews := mViews + [ASources[mIndex].View];
    AddLabelsOf(ASources[mIndex].View, Result.Together.Labels);
  end;
  KeepQuery(ABase, Result);
  AddCountsUp(mViews, Result);
  mList := TAtlasMyIssuesMerge.Merge(mMerge, AOrder, AFilter);
  Result.Querying := mList.Querying;
  TakeMerged(mList, Result);
end;

/// <summary>Zeile von AIssue in AView: gleiche Kennung, gleicher Titel und gleiche letzte Änderung, sonst die
/// einzige mit gleicher Kennung und gleichem Titel; -1 ohne oder bei mehreren.</summary>
function RowOf(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Integer;
var
  mIndex, mCount: Integer;
begin
  Result := -1;
  mCount := 0;
  for mIndex := 0 to High(AView.Items) do
  begin
    if SameText(AView.Items[mIndex].Key, AIssue.Key) and (AView.Items[mIndex].Title = AIssue.Title) then
    begin
      Inc(mCount);
      Result := mIndex;
      if AView.Items[mIndex].Updated = AIssue.Updated then
      begin
        Exit;
      end;
    end;
  end;
  if mCount > 1 then
  begin
    Result := -1;
  end;
end;

class function TAtlasMyIssuesPlan.ProjectOfRow(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := RowOf(AView, AIssue);
  if mIndex >= 0 then
  begin
    Result := ProjectAt(AView, mIndex);
  end;
end;

class function TAtlasMyIssuesPlan.TakeWaiting(var AWaiting: TArray<string>;
  const ACanFetch: TFunc<string, Boolean>; out AProject: string): Boolean;
begin
  Result := False;
  AProject := '';
  while not Result and (Length(AWaiting) > 0) do
  begin
    Result := ACanFetch(AWaiting[0]);
    if Result then
    begin
      AProject := AWaiting[0];
    end;
    Delete(AWaiting, 0, 1);
  end;
end;

/// <summary>Index des ersten Trackers aus ATargets mit der Verbindung AConnection (ConnectionId) und dem
/// Tracker-Projekt AProject; -1 ohne.</summary>
function IndexOfTracker(const ATargets: TArray<TAtlasTrackerTarget>; const AConnection, AProject: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ATargets) do
  begin
    if SameText(TAtlasTrackerNotify.ConnectionId(ATargets[mIndex]), AConnection) and
      SameText(ATargets[mIndex].Project, AProject) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasMyIssuesPlan.StartProject(const AProjects: TArray<string>;
  const ATargets: TArray<TAtlasTrackerTarget>; const ATarget: TAtlasTrackerTarget;
  const ADialogProject: string): string;
var
  mConnection, mDialog: string;
  mExact: Boolean;
  mIndex: Integer;
begin
  mConnection := TAtlasTrackerNotify.ConnectionId(ATarget);
  mDialog := '';
  mExact := False;
  for mIndex := 0 to High(AProjects) do
  begin
    if (mConnection <> '') and (ADialogProject <> '') and SameText(AProjects[mIndex], ADialogProject) and
      SameText(TAtlasTrackerNotify.ConnectionId(ATargets[mIndex]), mConnection) then
    begin
      mDialog := AProjects[mIndex];
      mExact := SameText(ATargets[mIndex].Project, ATarget.Project);
    end;
  end;
  Result := mDialog;
  if not mExact then
  begin
    Result := ProjectOfTracker(AProjects, ATargets, ATarget);
    if (Result = '') and not SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) then
    begin
      Result := mDialog;
    end;
  end;
end;

class function TAtlasMyIssuesPlan.ProjectOfTracker(const AProjects: TArray<string>;
  const ATargets: TArray<TAtlasTrackerTarget>; const ATarget: TAtlasTrackerTarget): string;
var
  mConnection: string;
  mIndex: Integer;
begin
  Result := '';
  mConnection := TAtlasTrackerNotify.ConnectionId(ATarget);
  if mConnection = '' then
  begin
    Exit;
  end;
  mIndex := IndexOfTracker(ATargets, mConnection, ATarget.Project);
  if (mIndex < 0) and not SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    mIndex := IndexOfTracker(ATargets, mConnection, '');
  end;
  if mIndex >= 0 then
  begin
    Result := AProjects[mIndex];
  end;
end;

class function TAtlasMyIssuesPlan.SameProject(const AOwner, AProject: string): Boolean;
begin
  Result := (AOwner <> '') and SameText(AOwner, AProject);
end;

class function TAtlasMyIssuesPlan.FilterApplies(const ACaption, AFilterProject, AProject: string): Boolean;
begin
  Result := (ACaption <> '') and SameText(AFilterProject, AProject);
end;

class function TAtlasMyIssuesPlan.StepOf(AAction: TAtlasIssueRowAction; AHasReopened: Boolean): TAtlasIssueRowStep;
begin
  case AAction of
    TAtlasIssueRowAction.Review:
      Result := TAtlasIssueRowStep.Review;
    TAtlasIssueRowAction.Continue:
      Result := TAtlasIssueRowStep.Resume;
    TAtlasIssueRowAction.Star:
      Result := TAtlasIssueRowStep.Star;
    TAtlasIssueRowAction.Dismiss:
      if AHasReopened then
      begin
        Result := TAtlasIssueRowStep.Dismiss;
      end
      else
      begin
        Result := TAtlasIssueRowStep.Skip;
      end;
  else
    if AHasReopened then
    begin
      Result := TAtlasIssueRowStep.Reason;
    end
    else
    begin
      Result := TAtlasIssueRowStep.Skip;
    end;
  end;
end;

class function TAtlasMyIssuesPlan.OrderOf(AOrder: TAtlasMergeOrder; AReactions: Boolean): TAtlasMergeOrder;
begin
  Result := AOrder;
  if (AOrder = TAtlasMergeOrder.Votes) and not AReactions then
  begin
    Result := TAtlasMergeOrder.Updated;
  end;
end;

class function TAtlasMyIssuesPlan.InOrder(const AView: TAtlasIssuesView; AOrder: TAtlasMergeOrder;
  const AFilter: TAtlasMergeFilter): TAtlasIssuesView;
begin
  Result := AView;
  Result.Together.Order := AOrder;
  Result.Together.Filter := AFilter;
  if AOrder = TAtlasMergeOrder.Votes then
  begin
    Result.Items := TAtlasMyIssuesMerge.ByVotes(AView.Items);
  end;
end;

class function TAtlasMyIssuesPlan.SingleView(const AView: TAtlasIssuesView; const ATile: TAtlasIssuesFilter;
  AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter): TAtlasIssuesView;
begin
  Result := AView;
  if FilterApplies(ATile.Caption, ATile.Project, AView.Project) then
  begin
    Result.Filter := ATile.Caption;
    Result.Items := ATile.Issues;
  end;
  // Erst danach ordnen: Sonst bliebe „Nach Stimmen sortieren“ bei gefilterter Liste ohne Wirkung.
  Result := InOrder(Result, AOrder, AFilter);
end;

class function TAtlasMyIssuesPlan.WithoutVotes(const AView: TAtlasIssuesView): TAtlasIssuesView;
var
  mIndex: Integer;
begin
  Result := AView;
  Result.Items := Copy(AView.Items);
  for mIndex := 0 to High(Result.Items) do
  begin
    Result.Items[mIndex].Votes := 0;
  end;
end;

class function TAtlasMyIssuesPlan.RowLocks(const AView: TAtlasIssuesView; const ARights: IAtlasTrackerRights;
  const ATrackerOf: TAtlasIssuesRowTrackerOf): TArray<TAtlasIssueRowLocks>;
var
  mIndex: Integer;
  mProject: string;
  mTrackers: TDictionary<string, TAtlasIssuesRowTracker>;
  mTracker: TAtlasIssuesRowTracker;
begin
  Result := nil;
  if ARights = nil then
  begin
    Exit;
  end;
  SetLength(Result, Length(AView.Items));
  mTrackers := TDictionary<string, TAtlasIssuesRowTracker>.Create;
  try
    for mIndex := 0 to High(AView.Items) do
    begin
      mProject := TrackerProjectAt(AView, mIndex);
      if mProject = '' then
      begin
        // Keine Aussage möglich: Die Zeile bleibt frei.
        Continue;
      end;
      if not mTrackers.TryGetValue(mProject, mTracker) then
      begin
        mTracker := ATrackerOf(mProject);
        mTrackers.Add(mProject, mTracker);
      end;
      Result[mIndex] := LocksAt(AView, mIndex, mTracker, ARights);
    end;
  finally
    mTrackers.Free;
  end;
end;

class function TAtlasMyIssuesPlan.ItemOf(const AItems: TArray<TAtlasTrackerIssue>;
  const AKey: string): TAtlasTrackerIssue;
var
  mIssue: TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  for mIssue in AItems do
  begin
    if SameText(mIssue.Key, AKey) then
    begin
      Result := mIssue;
      Break;
    end;
  end;
  Result.Key := AKey;
end;

class function TAtlasMyIssuesPlan.ChosenName(const AChoices: TArray<TAtlasTrackerChoice>; const AKey,
  AProjectName: string): string;
var
  mIndex: Integer;
begin
  Result := AProjectName;
  mIndex := TAtlasTrackerProjects.IndexOfChoice(AChoices, AKey);
  if mIndex >= 0 then
  begin
    Result := AChoices[mIndex].Caption;
  end
  else if AKey = TAtlasTrackerProjects.cAllKey then
  begin
    Result := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssuesProjectAll);
  end
  else if AKey = TAtlasTrackerProjects.cTogetherKey then
  begin
    Result := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssuesProjectTogether);
  end;
end;

class function TAtlasMyIssuesPlan.AnyUnseen(const AProjects: TArray<string>;
  const AUnseenOf: TAtlasIssuesUnseenOf): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  mIndex := 0;
  while not Result and (mIndex <= High(AProjects)) do
  begin
    Result := Length(AUnseenOf(AProjects[mIndex])) > 0;
    Inc(mIndex);
  end;
end;

class function TAtlasMyIssuesPlan.Title(const AChoices: TArray<TAtlasTrackerChoice>; const AKey, AProjectName: string;
  const AProjects: TArray<string>; const AUnseenOf: TAtlasIssuesUnseenOf): string;
begin
  Result := TAtlasMyIssuesMessages.TitleText(ChosenName(AChoices, AKey, AProjectName),
    AnyUnseen(AProjects, AUnseenOf));
end;

end.
