unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Tests;

// Bereich „Meine Issues“ der Willkommensseite (#765): Titel,
// Chip des Pull Requests mit CI-Ampel, Zeile zum Stand („Stand vom …“ ohne
// Netz), Fußzeile vor und nach „Beginnen“, Kurztext „ATL-123 · 3 offen“;
// Klicks auf Kennung, Pull Request und „Beginnen“ erreichen die Quelle über
// die Nachrichtenschleife; Kontextmenü mit „Nur merken“, „Zugang …“ nur mit
// Schalter TrackerLogin und „Beenden“ nur mit aktuellem Issue. Ohne Tracker
// (weder .atlas noch Zuordnung, #1261) ist die Fußzeile der Link „zuordnen …“.
// Abfragen (#1262): Klappliste mit Trefferzahl, Wahl und „Abfragen
// bearbeiten …“ über die Quelle, Zeile mit Verbindung, Projekt und Abfrage.
// Tracker-Projekt (#1927): Klappliste „Projekt: … ▾“ mit „Automatisch“, den
// Tracker-Projekten, „Alle“ (#1928) und „bearbeiten …“; Köpfe der Gruppen.
// Wieder geöffnet (#2127): Marke, Grund und Knöpfe in einer höheren Zeile;
// „Weiterarbeiten“, „Gelesen“ und Grund erreichen die Quelle.
// Alle zusammen (#2645): Zeile mit Filter und Sortierung, Wahl über die
// Quelle, Angaben je Quelle, Hinweise unter der Liste, leere Liste.
// Person und Stimmen (#2455, #2457): Kreis am Anfang der Chip-Zeile, Chip
// „▲ 7“, beides im Hinweis der Zeile; ohne Bilder sieht sie aus wie zuvor.
// Tags (#3803): farbige Chips vor dem Pull Request, Hinweis je Chip, der Klick
// filtert im Tracker der Zeile.
// Rechte (#2437): gesperrte Zeilen mit Schloss und Grund, ihre Klicks und
// Menüeinträge erreichen die Quelle nicht; nach dem Freigeben wieder.
// Auswählen (#3804): Klicks haken an statt zu öffnen, die Liste rückt für die
// Kästchen ein, „Befehl …“ erreicht die Quelle, Esc beendet.

interface

uses
  Vcl.Forms,
  Vcl.Menus,
  Vcl.Graphics,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerIssuesViewTests = class
  public
    [Test]
    procedure TextsFollowMockup;
    [Test]
    procedure StatusAndFooter;
    [Test]
    procedure EnglishTexts;
    [Test]
    procedure ClicksReachSource;
    /// <summary>issues.preview (#1264): Klick auf Zeile oder Kennung zeigt die Vorschau, Strg+Klick und „Im
    /// Browser öffnen“ den Browser.</summary>
    [Test]
    procedure ClicksOpenPreview;
    /// <summary>Abnahme #1261: ohne Zuordnung zeigt der Bereich „zuordnen …“; der Klick erreicht die Quelle.
    /// </summary>
    [Test]
    procedure AssignLinkWithoutTracker;
    /// <summary>Abnahme #1262: Klappliste zeigt die Abfragen mit Trefferzahl, die Wahl erreicht die Quelle; mit
    /// issues.queryPicker aus fehlt sie.</summary>
    [Test]
    procedure QueryPickerAndSourceLine;
    /// <summary>„Zusätzlich filtern …“ öffnet eine Zeile; Enter schickt den Filter an die Quelle.</summary>
    [Test]
    procedure NarrowRowTakesItsHeight;
    /// <summary>#2439: gespeicherte Suchen des Trackers wählen und übernehmen; beides erreicht die Quelle.</summary>
    [Test]
    procedure SavedQueriesReachSource;
    /// <summary>#1277: Filter der Sprint-Kachel als Zeile „Gefiltert: … · alle zeigen“; der Klick hebt ihn auf.
    /// </summary>
    [Test]
    procedure SprintFilterLine;
    /// <summary>#1927/#1928: Klappliste „Tracker-Projekt“, Wahl über die Quelle; Köpfe der Gruppen bei „Alle“.
    /// </summary>
    [Test]
    procedure ProjectPickerAndGroups;
    /// <summary>#2645: Beschriftungen und Menüs „Filter“ und „Sortierung“; die Wahl erreicht die Quelle.</summary>
    [Test]
    procedure TogetherBar;
    /// <summary>„Nach Stimmen sortieren“ im Kontextmenü der Liste eines Projekts (#2457): Haken und Wahl; ohne gezeigte
    /// Stimmen und bei „Alle zusammen“ nicht angeboten.</summary>
    [Test]
    procedure VotesOrderInMenu;
    /// <summary>#2645: Kommt eine Antwort, während das Menü „Filter“ offen ist, gilt das angeklickte Label; ein
    /// gewähltes Label ohne Treffer bleibt abwählbar.</summary>
    [Test]
    procedure TogetherLabelsChange;
    /// <summary>#2645: Texte der gemeinsamen Liste, Hinweise der Quellen und Angaben je Quelle.</summary>
    [Test]
    procedure TogetherTexts;
    /// <summary>#2127: Zeile mit Marke „wieder offen“, Grund und Knöpfen; Klicks erreichen die Quelle.</summary>
    [Test]
    procedure ReopenedRow;
    /// <summary>#2126: Zeile im Prüfzustand bietet „Prüfen …“ statt „Beginnen“; Kontextmenü „Prüfen …“.</summary>
    [Test]
    procedure ReviewRowAndMenu;
    /// <summary>#3803: Tags stehen vor dem Pull Request und verdrängen ihn nicht; ohne issues.tags bleibt alles wie
    /// zuvor.</summary>
    [Test]
    procedure TagChipsInSecondLine;
    /// <summary>#3803: Handzeiger und ein eigener Hinweis für jedes Tag einer Zeile.</summary>
    [Test]
    procedure TagHintPerChip;
    /// <summary>#3803: Der Klick auf ein Tag filtert im Tracker der Zeile, auch bei „Alle“ und „Alle zusammen“, und
    /// öffnet das Issue nicht.</summary>
    [Test]
    procedure TagClickFiltersRowsTracker;
    /// <summary>#3803: Ist die Zeile auch für den Pull Request allein zu schmal, bekommen die Tags ihren Platz.
    /// </summary>
    [Test]
    procedure NarrowRowKeepsTags;
    /// <summary>Kommt bei offenem Kontextmenü eine neu sortierte Liste, gilt der Befehl weiter dem Issue, auf dem es
    /// geöffnet wurde.</summary>
    [Test]
    procedure MenuKeepsItsIssue;
    /// <summary>Die Höhen der Zeilen rechnet Atlas einmal je Stand, nicht bei jeder Mausbewegung; Oberkanten und
    /// Treffer stimmen auch unter Gruppenköpfen.</summary>
    [Test]
    procedure RowHeightsOncePerState;
    /// <summary>#2437: Ohne Recht ist „Beginnen“ nur in der betroffenen Zeile gesperrt; Vorschau, Browser und
    /// „Beenden“ bleiben frei.</summary>
    [Test]
    procedure LockedRowDoesNotStart;
    /// <summary>#2437: Knopf mit Schloss, der Hinweis nennt den Grund, der Zeiger zeigt keinen Klick an.</summary>
    [Test]
    procedure LockedButtonNamesReason;
    /// <summary>#2437: Einträge im Kontextmenü grau mit Grund; mit dem Recht wieder wie vorher.</summary>
    [Test]
    procedure LockedMenuItemsNameReason;
    /// <summary>Menüpunkt zum Beobachten (#2435): nur mit Stern, Text nach dem Stand, gesperrt mit Grund.</summary>
    [Test]
    procedure StarItemFollowsState;
    /// <summary>#2437: „Weiterarbeiten“ folgt der Sperre von „Beginnen“, „Gelesen“ und Grund bleiben frei.
    /// </summary>
    [Test]
    procedure LockedRowDoesNotContinue;
    /// <summary>#2437: „Prüfen …“ hat eine eigene Sperre.</summary>
    [Test]
    procedure LockedRowDoesNotReview;
    /// <summary>#2437: Kommt bei offenem Menü eine neue Liste, gilt die Sperre des Issues, nicht die der Zeile.
    /// </summary>
    [Test]
    procedure MenuLockFollowsItsIssue;
    /// <summary>#3804: Mit „Auswählen“ hakt ein Klick an, statt die Vorschau zu öffnen; „Beginnen“ bleibt.</summary>
    [Test]
    procedure ChoosingTakesTheClicks;
    /// <summary>#3804: issues.bulkCommands aus: kein „Auswählen“, die Kachel ist so hoch wie vorher.</summary>
    [Test]
    procedure ChoosingSwitchedOff;
    /// <summary>#3804: Die gesperrte Zeile nennt beim Auswählen ihren Grund, der Zeiger zeigt keinen Klick an.
    /// </summary>
    [Test]
    procedure ChoosingNamesTheLock;
    /// <summary>#4629: „&“ im Namen eines Projekts steht im Menü und in der Beschriftung.</summary>
    [Test]
    procedure AmpersandInProjectNames;
  end;

  /// <summary>Zuständiger mit Bild (#2455) und Stimmen (#2457) in der Chip-Zeile.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerIssuesPeopleTests = class
  private
    /// <summary>Fenster, auf dem der Bereich liegt.</summary>
    FHost: TForm;
    /// <summary>Quelle des Bereichs (TFakeIssues).</summary>
    FSource: IAtlasIssuesSource;
    /// <summary>Der Bereich; gehört FHost.</summary>
    FFrame: TAtlasTrackerIssuesView;
    /// <summary>Fläche zum Zeichnen.</summary>
    FTarget: TBitmap;
    /// <summary>Bilder aus dem Test.</summary>
    FAvatars: TAtlasFakeAvatars;
    /// <summary>Hält FAvatars.</summary>
    FAvatarsRef: IAtlasAvatars;
    /// <summary>Gemeldete Änderungen der Höhe.</summary>
    FHeights: Integer;
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Liste der Quelle übernehmen und auf FTarget zeichnen.</summary>
    procedure Paint;
    /// <summary>Oberkante der Chips der Zeile AIndex.</summary>
    function ChipTop(AIndex: Integer): Integer;
    /// <summary>Linke Kante des Chips zum Pull Request der ersten Zeile; -1 ohne.</summary>
    function PullLeft: Integer;
    /// <summary>Farbe über den Initialen, wenn in der Zeile AIndex an ALeft ein Kreis beginnt.</summary>
    function CircleColor(AIndex, ALeft: Integer): TColor;
    /// <summary>Texte der Chips der Zeile AIndex von AView, mit | getrennt.</summary>
    function ChipTexts(const AView: TAtlasIssuesView; AIndex: Integer): string;
    /// <summary>Breite, die der Kreis samt Abstand einnimmt.</summary>
    function PersonWidth: Integer;
  public
    /// <summary>Bereich mit zwei Zeilen: die erste mit Pull Request, die zweite ohne Chips; Bilder eingeschaltet.
    /// </summary>
    [Setup]
    procedure Setup;
    /// <summary>Zeichner zurücksetzen, Fenster freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Marken, dann Stimmen und Felder; ohne Stimmen kein Chip.</summary>
    [Test]
    procedure ChipsInOrder;
    /// <summary>„Alle zusammen“: Die Quelle bleibt der erste Chip.</summary>
    [Test]
    procedure SourceStaysFirstChip;
    /// <summary>Der Kreis steht am Anfang der Chip-Zeile, die Chips rücken um ihn und die Stimmen nach rechts.
    /// </summary>
    [Test]
    procedure PersonLeadsChipLine;
    /// <summary>Ohne bekannte Person kein Kreis und keine Chip-Zeile nur dafür.</summary>
    [Test]
    procedure WithoutPersonNoCircle;
    /// <summary>Einstellung aus: Chips und Höhe wie vor #2455, kein Bild gefragt.</summary>
    [Test]
    procedure SwitchedOffLikeBefore;
    /// <summary>Ein- und Ausschalten meldet die neue Höhe, ein eingetroffenes Bild nicht.</summary>
    [Test]
    procedure SwitchingReportsHeight;
    /// <summary>Der Hinweis der Zeile nennt Zuständige und Stimmen, wenn es sie gibt.</summary>
    [Test]
    procedure HintNamesPersonAndVotes;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook,
  Atlas.IDE.Tracker.Issues.Hosting.ProjectPicker,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Clicks,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Text,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionBar,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Together,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesRules;

type
  /// <summary>Quelle des Bereichs für die Tests; merkt sich die Aufrufe.</summary>
  TFakeIssues = class(TInterfacedObject, IAtlasIssuesSource, IAtlasIssuesTools)
  public
    FView: TAtlasIssuesView;
    Calls: TArray<string>;
    Login: Boolean;
    /// <summary>Stern jeder Zeile (#2435).</summary>
    Star: TAtlasTrackerStarState;
    /// <summary>Hilfe beim Tippen; nil ohne.</summary>
    FAssist: IAtlasQueryAssist;
    /// <summary>Statt der eigenen Regeln; nil ohne.</summary>
    FRules: IAtlasMyIssuesRules;
    /// <summary>Auswahl für einen Befehl (#3804); nil ohne.</summary>
    FBulk: IAtlasIssuesBulk;
    function View: TAtlasIssuesView;
    function Rules: IAtlasMyIssuesRules;
    procedure Shown;
    procedure Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    procedure Browse(const AIssue: TAtlasTrackerIssue);
    procedure Preview(const AIssue: TAtlasTrackerIssue);
    procedure BrowsePullRequest(const AIssue: TAtlasTrackerIssue);
    procedure QueryNow;
    procedure Credentials;
    function CanEnterCredentials: Boolean;
    procedure EndActive;
    procedure AssignProject;
    procedure SelectQuery(const AKey: string);
    procedure EditQueries;
    procedure ClearFilter;
    procedure SelectProject(const AKey: string);
    procedure SelectTogether(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
    procedure EditProjects;
    function StarOf(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
    procedure IssueAction(const AIssue: TAtlasTrackerIssue; AAction: TAtlasIssueAction);
    function Tools: IAtlasIssuesTools;
    procedure TakeOver(const AKey: string);
    procedure Narrow(const AText: string);
    function NarrowExample: string;
    function Assist: IAtlasQueryAssist;
    function AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
    function Bulk: IAtlasIssuesBulk;
  end;

  /// <summary>Regeln, die zählen, wie oft die Ansicht nach den Feldern einer Zeile fragt.</summary>
  TCountingRules = class(TInterfacedObject, IAtlasMyIssuesRules)
  public
    Asked: Integer;
    /// <inheritdoc/>
    function Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean;
    /// <inheritdoc/>
    function Fields(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TArray<string>;
    /// <inheritdoc/>
    function StartBranch(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string;
  end;

{ TCountingRules }

function TCountingRules.Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean;
begin
  Result := False;
end;

function TCountingRules.Fields(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TArray<string>;
begin
  Inc(Asked);
  Result := AIssue.Labels;
end;

function TCountingRules.StartBranch(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string;
begin
  Result := AIssue.Key;
end;

function NowUtc0: TDateTime;
begin
  Result := EncodeDate(2026, 10, 16) + EncodeTime(9, 0, 0, 0);
end;

/// <summary>Zwei GitHub-Issues, eines mit Pull Request; Git.</summary>
function SampleView: TAtlasIssuesView;
var
  mTarget: TAtlasTrackerTarget;
  mState: TAtlasIssuesState;
  mFirst, mSecond: TAtlasTrackerIssue;
  mItems: TArray<TAtlasTrackerIssue>;
begin
  mTarget := TAtlasMyIssues.TargetFor('github', 'https://github.com/beispiel/atlas', '', '', '');
  mFirst := Issue('#753', 753, 'Atlas-Bereiche und Layout der Willkommensseite');
  mFirst.Labels := ['plugin', 'welcome'];
  mFirst.PullRequest.Number := 760;
  mFirst.PullRequest.Checks := TAtlasTrackerChecks.Success;
  mSecond := Issue('#612', 612, 'Parser für Generics');
  mItems := [mFirst, mSecond];
  mState := TAtlasIssuesState.Empty;
  TAtlasMyIssues.Recorded(mState, mTarget, NowUtc0, True, mItems, TAtlasCiFetchError.None);
  Result := TAtlasMyIssues.View(mState, mTarget, 'main');
  Result.Project := 'C:\Projekte\Atlas\Atlas.groupproj';
  Result.ProjectName := 'Atlas-IDE-Expert';
  Result.Tracker := 'GitHub';
  Result.Options := TAtlasIssuesOptions.Create(TAtlasIssueStart.Branch, '', '', '{kennung} ');
  Result.VcsKind := TAtlasVcsKind.Git;
end;

{ TFakeIssues }

function TFakeIssues.View: TAtlasIssuesView;
begin
  Result := FView;
end;

function TFakeIssues.Rules: IAtlasMyIssuesRules;
begin
  Result := FRules;
  if Result = nil then
  begin
    Result := TAtlasMyIssuesRules.Create;
  end;
end;

procedure TFakeIssues.Shown;
begin
  Calls := Calls + ['shown'];
end;

procedure TFakeIssues.Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
begin
  Calls := Calls + ['start ' + AIssue.Key + ' ' + TAtlasMyIssues.StartName(AMode)];
end;

procedure TFakeIssues.Browse(const AIssue: TAtlasTrackerIssue);
begin
  Calls := Calls + ['browse ' + AIssue.Key];
end;

procedure TFakeIssues.Preview(const AIssue: TAtlasTrackerIssue);
begin
  Calls := Calls + ['preview ' + AIssue.Key];
end;

procedure TFakeIssues.BrowsePullRequest(const AIssue: TAtlasTrackerIssue);
begin
  Calls := Calls + ['pr ' + IntToStr(AIssue.PullRequest.Number)];
end;

procedure TFakeIssues.QueryNow;
begin
  Calls := Calls + ['query'];
end;

procedure TFakeIssues.Credentials;
begin
  Calls := Calls + ['login'];
end;

function TFakeIssues.CanEnterCredentials: Boolean;
begin
  Result := Login;
end;

procedure TFakeIssues.EndActive;
begin
  Calls := Calls + ['end'];
end;

procedure TFakeIssues.AssignProject;
begin
  Calls := Calls + ['assign'];
end;

procedure TFakeIssues.SelectQuery(const AKey: string);
begin
  Calls := Calls + ['select ' + AKey];
end;

function TFakeIssues.Tools: IAtlasIssuesTools;
begin
  Result := Self;
end;

procedure TFakeIssues.TakeOver(const AKey: string);
begin
  Calls := Calls + ['take ' + AKey];
end;

procedure TFakeIssues.Narrow(const AText: string);
begin
  Calls := Calls + ['narrow ' + AText];
end;

function TFakeIssues.NarrowExample: string;
begin
  Result := 'label:bug';
end;

function TFakeIssues.Assist: IAtlasQueryAssist;
begin
  Result := FAssist;
end;

function TFakeIssues.AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := TAtlasTrackerTarget.Create('github', 'https://github.com', 'beispiel/atlas', '');
  Result := True;
end;

function TFakeIssues.FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
begin
  Calls := Calls + ['tag ' + ATarget.Project + ' ' + ATag.Name];
  Result := True;
end;

function TFakeIssues.Bulk: IAtlasIssuesBulk;
begin
  Result := FBulk;
end;

procedure TFakeIssues.EditQueries;
begin
  Calls := Calls + ['edit queries'];
end;

procedure TFakeIssues.ClearFilter;
begin
  Calls := Calls + ['clearFilter'];
end;

procedure TFakeIssues.SelectProject(const AKey: string);
begin
  Calls := Calls + ['project:' + AKey];
end;

procedure TFakeIssues.SelectTogether(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
begin
  Calls := Calls + [Format('together:%d %s %s %s', [Ord(AOrder), BoolToStr(AFilter.OpenOnly, True),
    BoolToStr(AFilter.MineOnly, True), AFilter.LabelName])];
end;

procedure TFakeIssues.EditProjects;
begin
  Calls := Calls + ['editProjects'];
end;

function TFakeIssues.StarOf(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
begin
  Result := Star;
end;

procedure TFakeIssues.IssueAction(const AIssue: TAtlasTrackerIssue; AAction: TAtlasIssueAction);
const
  cNames: array[TAtlasIssueAction] of string = ('continue ', 'read ', 'reason ', 'review ', 'star ');
begin
  Calls := Calls + [cNames[AAction] + AIssue.Key];
end;

{ TAtlasTrackerIssuesViewTests }

procedure TAtlasTrackerIssuesViewTests.TextsFollowMockup;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasIssuesView;
  mPull: TAtlasTrackerPullRequest;
  mRules: IAtlasMyIssuesRules;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := SampleView;
    Assert.AreEqual('Meine Issues · Atlas-IDE-Expert', TAtlasTrackerIssuesText.TitleText(mView.ProjectName));
    Assert.AreEqual('Meine Issues', TAtlasTrackerIssuesText.TitleText(''));
    // #1271: Punkt im Titel, solange ein Issue neue Änderungen hat; die Zeile trägt ihn auch.
    Assert.AreEqual('● Meine Issues · Atlas-IDE-Expert', TAtlasTrackerIssuesText.TitleText(mView.ProjectName, True));
    Assert.AreEqual('Meine Issues', TAtlasTrackerIssuesText.TitleText('', False));
    Assert.IsFalse(mView.IsUnseen(mView.Items[0].Key));
    mView.Unseen := [UpperCase(mView.Items[0].Key)];
    Assert.IsTrue(mView.IsUnseen(mView.Items[0].Key));
    Assert.IsFalse(mView.IsUnseen(mView.Items[1].Key));
    Assert.IsFalse(mView.IsUnseen(''));
    mView.Unseen := nil;
    // Chip „PR #… · CI grün“.
    Assert.AreEqual('PR #760 · CI grün', TAtlasTrackerIssuesText.PullRequestText(mView.Items[0].PullRequest));
    mPull := mView.Items[0].PullRequest;
    mPull.Checks := TAtlasTrackerChecks.Failure;
    Assert.AreEqual('PR #760 · CI rot', TAtlasTrackerIssuesText.PullRequestText(mPull));
    mPull.Checks := TAtlasTrackerChecks.Unknown;
    mPull.Draft := True;
    Assert.AreEqual('PR #760 (Entwurf)', TAtlasTrackerIssuesText.PullRequestText(mPull));
    Assert.AreEqual('', TAtlasTrackerIssuesText.PullRequestText(mView.Items[1].PullRequest));
    Assert.AreNotEqual<TColor>(TAtlasTrackerIssuesText.ChecksColor(TAtlasTrackerChecks.Failure),
      TAtlasTrackerIssuesText.ChecksColor(TAtlasTrackerChecks.Success), 'rot ist nicht grün');
    // Hinweis auf „Beginnen“ mit dem Branch nach Muster (Abnahme: feature/753-atlas-bereiche-und).
    mRules := TAtlasMyIssuesRules.Create;
    Assert.AreEqual('Branch: feature/753-atlas-bereiche-und', TAtlasTrackerIssuesText.StartHint(mRules, mView,
      mView.Items[0]));
    mView.Options.Start := TAtlasIssueStart.Remember;
    Assert.AreEqual('Merkt #753 als aktuelles Issue', TAtlasTrackerIssuesText.StartHint(mRules, mView,
      mView.Items[0]));
    // Kurztext wie die Kachel: „ATL-123 · 3 offen“.
    Assert.AreEqual('GitHub · 2 offen', TAtlasTrackerIssuesText.TileText(mView));
    mView.Active.Key := 'ATL-123';
    mView.Items := mView.Items + [Issue('ATL-124', 124, 'x')];
    Assert.AreEqual('ATL-123 · 3 offen', TAtlasTrackerIssuesText.TileText(mView));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.StatusAndFooter;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := SampleView;
    // Frischer Stand: keine Zeile über der Liste; Fußzeile mit Hinweis.
    Assert.AreEqual('', TAtlasTrackerIssuesText.StatusText(mView));
    Assert.AreEqual('„Beginnen“ legt den Branch an und öffnet das Projekt.',
      TAtlasTrackerIssuesText.FooterText(mView));
    // Nach dem Klick: der Hinweis der Quelle.
    mView.Notice := 'Branch feature/753-atlas-bereiche-und von main angelegt, Projekt wird geöffnet.';
    Assert.AreEqual(mView.Notice, TAtlasTrackerIssuesText.FooterText(mView));
    mView.Notice := '';
    // Ohne Netz: der letzte Stand mit „Stand vom …“, kein Dialog.
    mView.Status := TAtlasIssuesStatus.Stale;
    mView.Error := TAtlasCiFetchError.Network;
    mView.At := NowUtc0;
    Assert.StartsWith('GitHub · nicht erreichbar · Stand vom ', TAtlasTrackerIssuesText.StatusText(mView));
    mView.Status := TAtlasIssuesStatus.Failed;
    mView.Error := TAtlasCiFetchError.Unauthorized;
    Assert.AreEqual('GitHub · Anmeldung vom Tracker abgelehnt: Token ungültig, abgelaufen oder ohne Rechte ' +
      '(Zugang zum Issue-Tracker neu hinterlegen)', TAtlasTrackerIssuesText.StatusText(mView));
    // Ohne Token gibt es keine Anfrage: eigener Hinweis statt „abgelehnt“.
    mView.Error := TAtlasCiFetchError.NoCredentials;
    Assert.AreEqual('GitHub · Noch kein Token: Rechtsklick › Zugang zum Issue-Tracker hinterlegen …',
      TAtlasTrackerIssuesText.StatusText(mView));
    mView.Status := TAtlasIssuesStatus.Waiting;
    mView.Querying := True;
    Assert.AreEqual('Issues werden abgefragt …', TAtlasTrackerIssuesText.StatusText(mView));
    mView.Status := TAtlasIssuesStatus.Ready;
    mView.Querying := False;
    mView.Items := nil;
    Assert.AreEqual('Keine offenen Issues für diese Abfrage.', TAtlasTrackerIssuesText.StatusText(mView));
    // Aktuelles Issue, das die Liste nicht (mehr) zeigt.
    mView.Active.Key := 'ATL-123';
    mView.Active.Title := 'Tracker';
    Assert.AreEqual('Aktuelles Issue: ATL-123 Tracker', TAtlasTrackerIssuesText.FooterText(mView));
    // Ohne Tracker in .atlas bzw. ohne Projekt.
    mView.Status := TAtlasIssuesStatus.NotConfigured;
    Assert.AreEqual('', TAtlasTrackerIssuesText.StatusText(mView));
    Assert.Contains(TAtlasTrackerIssuesText.FooterText(mView), 'tracker');
    mView.Project := '';
    Assert.Contains(TAtlasTrackerIssuesText.FooterText(mView), 'Noch kein Projekt');
    // Ohne Git und SVN wird nur gemerkt.
    mView := SampleView;
    mView.VcsKind := TAtlasVcsKind.None;
    Assert.Contains(TAtlasTrackerIssuesText.FooterText(mView), 'merkt');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.EnglishTexts;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mView := SampleView;
    Assert.AreEqual('My issues · Atlas-IDE-Expert', TAtlasTrackerIssuesText.TitleText(mView.ProjectName));
    Assert.AreEqual('PR #760 · CI green', TAtlasTrackerIssuesText.PullRequestText(mView.Items[0].PullRequest));
    Assert.AreEqual('“Start” creates the branch and opens the project.', TAtlasTrackerIssuesText.FooterText(mView));
    Assert.AreEqual('GitHub · 2 open', TAtlasTrackerIssuesText.TileText(mView));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.ClicksReachSource;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    Assert.AreEqual(1, Integer(Length(mFake.Calls)), 'Shown beim Setzen der Quelle');
    Assert.AreEqual('shown', mFake.Calls[0]);
    mFake.Calls := nil;
    Assert.IsTrue(mFrame.CanStart);
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, 0));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.PullRequest, 0));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 0));
    // Zeile selbst und Zeilen außerhalb tun nichts.
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 1));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 9));
    mFrame.Menus.MenuRow := 1;
    mFrame.Menus.StartRememberItem.Click;
    mFrame.Menus.QueryItem.Click;
    mFrame.Menus.CredentialsItem.Click;
    mFrame.Menus.EndItem.Click;
    Assert.AreEqual(0, Integer(Length(mFake.Calls)), 'alles über die Nachrichtenschleife');
    CheckSynchronize;
    Assert.AreEqual(7, Integer(Length(mFake.Calls)));
    Assert.AreEqual('browse #753', mFake.Calls[0]);
    Assert.AreEqual('pr 760', mFake.Calls[1]);
    Assert.AreEqual('start #753 branch', mFake.Calls[2]);
    Assert.AreEqual('start #612 remember', mFake.Calls[3]);
    Assert.AreEqual('query', mFake.Calls[4]);
    Assert.AreEqual('login', mFake.Calls[5]);
    Assert.AreEqual('end', mFake.Calls[6]);
    // Während „Beginnen“ läuft, kein zweites.
    mFake.Calls := nil;
    mFake.FView.Starting := True;
    mFrame.UpdateContent;
    Assert.IsFalse(mFrame.CanStart);
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 0));
    CheckSynchronize;
    Assert.AreEqual(0, Integer(Length(mFake.Calls)));
    Assert.AreEqual<TAtlasIssuesHitKind>(TAtlasIssuesHitKind.None,
      mFrame.HitTest(20, -5).Kind, 'über der ersten Zeile');
  finally
    mHost.Free;
    mFake.Calls := nil;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.ClicksOpenPreview;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mFake.FView.Options.Preview := True;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    CheckSynchronize;
    mFake.Calls := nil;
    Assert.AreEqual('Vorschau', mFrame.Menus.PreviewItem.Caption);
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 1));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, 0));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, 0), True);
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 1), True);
    // Pull Request und „Beginnen“ bleiben, wie sie sind.
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.PullRequest, 0));
    mFrame.Menus.MenuRow := 1;
    mFrame.Menus.PreviewItem.Click;
    mFrame.Menus.BrowseItem.Click;
    CheckSynchronize;
    Assert.AreEqual(7, Integer(Length(mFake.Calls)));
    Assert.AreEqual('preview #612', mFake.Calls[0]);
    Assert.AreEqual('preview #753', mFake.Calls[1]);
    Assert.AreEqual('browse #753', mFake.Calls[2], 'Strg+Klick');
    Assert.AreEqual('browse #612', mFake.Calls[3], 'Strg+Klick auf die Zeile');
    Assert.AreEqual('pr 760', mFake.Calls[4]);
    Assert.AreEqual('preview #612', mFake.Calls[5]);
    Assert.AreEqual('browse #612', mFake.Calls[6]);
    // Ohne Vorschau: Zeile tut nichts, Kennung öffnet den Browser.
    mFake.Calls := nil;
    mFake.FView.Options.Preview := False;
    mFrame.UpdateContent;
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 0));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 0), True);
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, 0));
    CheckSynchronize;
    Assert.AreEqual(1, Integer(Length(mFake.Calls)));
    Assert.AreEqual('browse #753', mFake.Calls[0]);
  finally
    mHost.Free;
    mFake.Calls := nil;
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.AssignLinkWithoutTracker;
var
  mSaved: TAtlasLanguage;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mView: TAtlasIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := Default(TAtlasIssuesView);
    mView.Status := TAtlasIssuesStatus.NotConfigured;
    mView.Project := 'C:\Projekte\Kasse\Kasse.dproj';
    // Ohne Haken (Zuordnen nicht möglich) bleibt der bisherige Hinweis.
    Assert.IsFalse(TAtlasTrackerIssuesText.FooterIsAssign(mView));
    Assert.Contains(TAtlasTrackerIssuesText.FooterText(mView), 'tracker');
    mView.CanAssign := True;
    Assert.IsTrue(TAtlasTrackerIssuesText.FooterIsAssign(mView));
    Assert.AreEqual('Kein Tracker für dieses Projekt – zuordnen …', TAtlasTrackerIssuesText.FooterText(mView));
    // Ein Hinweis der Quelle geht vor; ohne Projekt gibt es nichts zuzuordnen.
    mView.Notice := 'x';
    Assert.IsFalse(TAtlasTrackerIssuesText.FooterIsAssign(mView));
    mView.Notice := '';
    mView.Project := '';
    Assert.IsFalse(TAtlasTrackerIssuesText.FooterIsAssign(mView));
    mView.Project := 'C:\Projekte\Kasse\Kasse.dproj';
    // Klick auf den Link über die Nachrichtenschleife.
    mFake.FView := mView;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mFake.Calls := nil;
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Assign, -1));
    Assert.AreEqual(0, Integer(Length(mFake.Calls)));
    CheckSynchronize;
    Assert.AreEqual(1, Integer(Length(mFake.Calls)));
    Assert.AreEqual('assign', mFake.Calls[0]);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('No tracker for this project – assign …', TAtlasTrackerIssuesText.FooterText(mView));
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
  end;
end;

/// <summary>GitHub-Ansicht mit drei Abfragen, die erste gewählt, Klappliste an.</summary>
function QueryPickerView: TAtlasIssuesView;
begin
  Result := SampleView;
  Result.Connection := 'GitHub';
  Result.TrackerProject := 'beispiel/atlas';
  Result.Queries := TAtlasTrackerQueries.Read('[{"name": "Standard", "query": "assignee:@me state:open"}, ' +
    '{"name": "Bugs", "query": "label:bug"}, {"name": "Alle", "query": "is:open"}]');
  Result.QueryCounts := TArray<Integer>.Create(2, -1, 10);
  Result.QueryIndex := 0;
  Result.QueryText := 'assignee:@me state:open';
  Result.Picker := True;
end;

/// <summary>Klappliste: drei Abfragen, die gewählte mit Haken, dann „Abfragen bearbeiten …“.</summary>
procedure AssertQueryMenu(const AFrame: TAtlasTrackerIssuesView);
begin
  AFrame.Queries.Fill;
  Assert.AreEqual(5, Integer(AFrame.Queries.QueryMenu.Items.Count));
  Assert.AreEqual('Standard (2)', AFrame.Queries.QueryMenu.Items[0].Caption);
  Assert.IsTrue(AFrame.Queries.QueryMenu.Items[0].Checked);
  Assert.IsFalse(AFrame.Queries.QueryMenu.Items[1].Checked);
  Assert.AreEqual('Alle (10+)', AFrame.Queries.QueryMenu.Items[2].Caption);
  Assert.AreEqual('Abfragen bearbeiten …', AFrame.Queries.QueryMenu.Items[4].Caption);
end;

procedure TAtlasTrackerIssuesViewTests.QueryPickerAndSourceLine;
var
  mSaved: TAtlasLanguage;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mView: TAtlasIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := QueryPickerView;
    Assert.AreEqual('GitHub · beispiel/atlas · Abfrage: assignee:@me state:open',
      TAtlasTrackerIssuesText.SourceText(mView));
    Assert.AreEqual('Standard (2)', TAtlasTrackerIssuesText.QueryCaption('Standard', 2, False));
    Assert.AreEqual('Bugs', TAtlasTrackerIssuesText.QueryCaption('Bugs', -1, False), 'noch nicht abgefragt');
    Assert.AreEqual('Alle (10+)', TAtlasTrackerIssuesText.QueryCaption('Alle', 10, False), 'höchstens MaxItems geholt');
    Assert.IsTrue(TAtlasTrackerIssuesText.ShowsQueryPicker(mView));
    mFake.FView := mView;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    Assert.IsTrue(mFrame.Queries.QueryLabel.Visible);
    Assert.AreEqual('Standard (2) ' + #$25BE, mFrame.Queries.QueryLabel.Caption);
    // Klappliste: drei Abfragen, die gewählte mit Haken, dann „Abfragen bearbeiten …“.
    AssertQueryMenu(mFrame);
    // Wahl und Bearbeiten über die Nachrichtenschleife.
    mFake.Calls := nil;
    mFrame.Queries.QueryMenu.Items[1].Click;
    mFrame.Queries.QueryMenu.Items[4].Click;
    Assert.AreEqual(0, Integer(Length(mFake.Calls)));
    CheckSynchronize;
    Assert.AreEqual(2, Integer(Length(mFake.Calls)));
    Assert.AreEqual('select Bugs', mFake.Calls[0]);
    Assert.AreEqual('edit queries', mFake.Calls[1]);
    // issues.queryPicker aus: keine Klappliste; ohne Tracker auch nicht und keine Quellzeile.
    mView.Picker := False;
    mFake.FView := mView;
    mFrame.UpdateContent;
    Assert.IsFalse(mFrame.Queries.QueryLabel.Visible);
    mView.Picker := True;
    mView.Status := TAtlasIssuesStatus.NotConfigured;
    Assert.IsFalse(TAtlasTrackerIssuesText.ShowsQueryPicker(mView));
    Assert.AreEqual('', TAtlasTrackerIssuesText.SourceText(mView));
    TAtlasStrings.Language := TAtlasLanguage.English;
    mFrame.Queries.Fill;
    Assert.AreEqual('Edit queries …', mFrame.Queries.QueryMenu.Items[4].Caption);
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.NarrowRowTakesItsHeight;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mHeight: Integer;
  mKey: Char;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    mFake.FView := QueryPickerView;
    mFake.FView.CanNarrow := True;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mHeight := mFrame.BodyHeight;
    mFrame.Queries.Fill;
    mFrame.Queries.QueryMenu.Items[4].Click;
    Assert.IsTrue(mFrame.Queries.Narrow.Bar.Visible);
    Assert.AreEqual(mHeight + mFrame.Queries.Narrow.Bar.Height, mFrame.BodyHeight);
    mFake.Calls := nil;
    mFrame.Queries.Narrow.Edit.Text := 'label:bug';
    mKey := #13;
    mFrame.Queries.Narrow.Edit.OnKeyPress(mFrame, mKey);
    CheckSynchronize;
    Assert.AreEqual('narrow label:bug', string.Join(';', mFake.Calls));
  finally
    mHost.Free;
    mFake.Calls := nil;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.SavedQueriesReachSource;
var
  mKey: string;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    mFake.FView := QueryPickerView;
    mFake.FView.Queries := TAtlasTrackerQueries.WithSaved(Copy(mFake.FView.Queries, 0, 1),
      TArray<TAtlasSavedQuery>.Create(TAtlasSavedQuery.Create('7-1', 'R&D', '#Unresolved', 'marie', True)),
      YouTrackTarget);
    mFake.FView.QueryCounts := TArray<Integer>.Create(2, 29);
    mFake.FView.QueryCountsExact := True;
    mFake.FView.QueryIndex := 1;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    Assert.AreEqual('R&D (29) ' + #$25BE, mFrame.Queries.QueryLabel.Caption, 'gezählt: keine 10+');
    mFrame.Queries.Fill;
    mFake.Calls := nil;
    // Atlas, Standard, Linie, Überschrift, R&D, Linie, Übernehmen, Bearbeiten.
    mFrame.Queries.QueryMenu.Items[4].Click;
    mFrame.Queries.QueryMenu.Items[6].Items[0].Click;
    CheckSynchronize;
    mKey := mFake.FView.Queries[1].Key;
    Assert.AreEqual('select ' + mKey + '|take ' + mKey, string.Join('|', mFake.Calls));
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.SprintFilterLine;
var
  mSaved: TAtlasLanguage;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mView: TAtlasIssuesView;
  mTop: Integer;
begin
  mSaved := TAtlasStrings.Language;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := SampleView;
    Assert.AreEqual('', TAtlasTrackerIssuesText.FilterText(mView), 'ohne Filter keine Zeile');
    mFake.FView := mView;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mTop := mFrame.Painter.ListTop;
    // Mit Filter: Zeile über der Liste, die Liste rückt nach unten.
    mView.Filter := '„Sprint 12“, meine offen';
    Assert.AreEqual('Gefiltert: „Sprint 12“, meine offen · alle zeigen', TAtlasTrackerIssuesText.FilterText(mView));
    mFake.FView := mView;
    mFrame.UpdateContent;
    Assert.IsTrue(mFrame.Painter.ListTop > mTop, 'Liste unter der Filterzeile');
    mFake.Calls := nil;
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Filter, -1));
    Assert.AreEqual(0, Integer(Length(mFake.Calls)), 'nicht im Mausereignis');
    CheckSynchronize;
    Assert.AreEqual(1, Integer(Length(mFake.Calls)));
    Assert.AreEqual('clearFilter', mFake.Calls[0]);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Filtered: „Sprint 12“, meine offen · show all', TAtlasTrackerIssuesText.FilterText(mView));
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
  end;
end;

/// <summary>Zwei Tracker-Projekte für die Klappliste.</summary>
function ChoicesView: TAtlasIssuesView;
begin
  Result := SampleView;
  Result.ProjectPicker := True;
  Result.AllProjects := True;
  Result.AutomaticName := 'Kasse';
  Result.ProjectChoices := TAtlasTrackerProjects.Choices(TAtlasTrackerProjects.Read(
    '[{"match": "C:\\Kasse", "connection": "Firma", "project": "KASSE"}, ' +
    '{"match": "C:\\Atlas", "connection": "GitHub", "project": "owner/repo"}]'),
    TAtlasTrackerConnections.Read('[{"name": "Firma", "provider": "youtrack", "url": "https://yt.local"}, ' +
    '{"name": "GitHub", "provider": "github", "url": "https://github.com"}]'));
end;

/// <summary>Klappliste der Projekte: Einträge, Auswahl und die erst nach dem Menüereignis ausgeführten
/// Aufrufe.</summary>
procedure CheckProjectMenu(AFake: TFakeIssues; AFrame: TAtlasTrackerIssuesView);
begin
  // Automatisch (mit Projekt), zwei Tracker-Projekte, Alle, Linie, bearbeiten.
  AFrame.Queries.Projects.Fill;
  Assert.AreEqual(6, Integer(AFrame.Queries.Projects.Menu.Items.Count));
  Assert.AreEqual('Automatisch – nach dem Delphi-Projekt (Kasse)', AFrame.Queries.Projects.Menu.Items[0].Caption);
  Assert.IsTrue(AFrame.Queries.Projects.Menu.Items[0].Checked);
  Assert.AreEqual('Firma · KASSE', AFrame.Queries.Projects.Menu.Items[1].Caption);
  Assert.AreEqual('Alle Tracker-Projekte', AFrame.Queries.Projects.Menu.Items[3].Caption);
  AFake.Calls := nil;
  AFrame.Queries.Projects.Menu.Items[1].Click;
  AFrame.Queries.Projects.Menu.Items[3].Click;
  AFrame.Queries.Projects.Menu.Items[5].Click;
  Assert.AreEqual(0, Integer(Length(AFake.Calls)), 'nicht im Menüereignis');
  CheckSynchronize;
  Assert.AreEqual(3, Integer(Length(AFake.Calls)));
  Assert.AreEqual('project:KASSE@Firma', AFake.Calls[0]);
  Assert.AreEqual('project:*', AFake.Calls[1]);
  Assert.AreEqual('editProjects', AFake.Calls[2]);
end;

/// <summary>„Alle“ (#1928): Kopf je Gruppe, die Zeilen rücken darunter.</summary>
procedure CheckGroupHeads(AFake: TFakeIssues; AFrame: TAtlasTrackerIssuesView);
var
  mView, mGroup: TAtlasIssuesView;
  mTop: Integer;
begin
  mView := ChoicesView;
  mView.Items := nil;
  mGroup := SampleView;
  TAtlasMyIssues.AddGroup(mView, 'Firma · KASSE', 'C:\Kasse', mGroup, 1);
  mGroup.Status := TAtlasIssuesStatus.Failed;
  mGroup.Error := TAtlasCiFetchError.NoCredentials;
  mGroup.Items := nil;
  TAtlasMyIssues.AddGroup(mView, 'GitHub · owner/repo', 'C:\Atlas', mGroup, 1);
  Assert.AreEqual(Format('Firma · KASSE (%d)', [Length(SampleView.Items)]),
    TAtlasTrackerIssuesText.GroupCaption(mView.Groups[0]));
  Assert.AreEqual(Format('+ %d weitere', [Length(SampleView.Items) - 1]),
    TAtlasTrackerIssuesText.GroupNote(mView.Groups[0]));
  Assert.AreEqual('Kein Zugang hinterlegt', TAtlasTrackerIssuesText.GroupNote(mView.Groups[1]));
  AFake.FView := mView;
  AFrame.UpdateContent;
  mTop := AFrame.Painter.ListTop;
  Assert.AreEqual(mTop + AFrame.ScaleValue(TAtlasTrackerIssuesView.cStatusHeight), AFrame.Painter.RowTop(0));
  Assert.AreEqual(mTop + 2 * AFrame.ScaleValue(TAtlasTrackerIssuesView.cStatusHeight) +
    AFrame.Painter.RowHeight(0), AFrame.Painter.FooterTop, 'Kopf der leeren Gruppe vor der Fußzeile');
end;

procedure TAtlasTrackerIssuesViewTests.ProjectPickerAndGroups;
var
  mSaved: TAtlasLanguage;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mView: TAtlasIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := ChoicesView;
    Assert.AreEqual(2, Integer(Length(mView.ProjectChoices)));
    Assert.IsTrue(TAtlasTrackerProjectPicker.Shows(mView));
    Assert.AreEqual('Projekt: Automatisch', TAtlasTrackerProjectPicker.CaptionOf(mView));
    mFake.FView := mView;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    Assert.IsTrue(mFrame.Queries.Projects.Visible);
    Assert.IsTrue(mFrame.Queries.Bar.Visible);
    CheckProjectMenu(mFake, mFrame);
    // Gewählt: Beschriftung mit dem Tracker-Projekt; ohne issues.allProjects kein „Alle“.
    mView.ProjectKey := 'owner/repo@GitHub';
    mView.AllProjects := False;
    Assert.AreEqual('Projekt: GitHub · owner/repo', TAtlasTrackerProjectPicker.CaptionOf(mView));
    mFake.FView := mView;
    mFrame.UpdateContent;
    mFrame.Queries.Projects.Fill;
    Assert.AreEqual(5, Integer(mFrame.Queries.Projects.Menu.Items.Count));
    Assert.IsTrue(mFrame.Queries.Projects.Menu.Items[2].Checked);
    // issues.projectPicker aus: keine Klappliste.
    mView.ProjectPicker := False;
    mFake.FView := mView;
    mFrame.UpdateContent;
    Assert.IsFalse(mFrame.Queries.Projects.Visible);
    CheckGroupHeads(mFake, mFrame);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Project: Automatic', TAtlasTrackerProjectPicker.CaptionOf(ChoicesView));
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

/// <summary>„Alle zusammen“: #753 aus „Firma“, #612 aus „GitHub“, dort auch als aktuelles Issue und mit Punkt; die
/// Quelle „Alt“ nur mit Hinweis.</summary>
function TogetherSample: TAtlasIssuesView;
var
  mFirst, mSecond, mThird: TAtlasIssuesOrigin;
  mNotice: TAtlasIssuesGroup;
begin
  Result := SampleView;
  mFirst := Default(TAtlasIssuesOrigin);
  mFirst.Mark := 'Firma';
  mFirst.Caption := 'Firma · KASSE';
  mFirst.Options := Result.Options;
  mFirst.VcsKind := Result.VcsKind;
  mSecond := mFirst;
  mSecond.Mark := 'GitHub';
  mSecond.Caption := 'GitHub · owner/repo';
  mSecond.ActiveKey := '#612';
  mSecond.Unseen := ['#612'];
  mSecond.Options.Start := TAtlasIssueStart.Remember;
  mThird := mFirst;
  mThird.Mark := 'Alt';
  mThird.Caption := 'Alt · WEG';
  Result.OffersVotes := True;
  Result.Together.Active := True;
  Result.Together.Origins := [mFirst, mSecond, mThird];
  Result.Together.Rows := [0, 1];
  Result.Together.Filter.OpenOnly := True;
  Result.Together.Labels := ['plugin', 'welcome'];
  mNotice := Default(TAtlasIssuesGroup);
  mNotice.Caption := mThird.Caption;
  mNotice.First := Length(Result.Items);
  mNotice.Total := -1;
  mNotice.Status := TAtlasIssuesStatus.Failed;
  mNotice.Error := TAtlasCiFetchError.NoCredentials;
  Result.Groups := [mNotice];
end;

procedure TAtlasTrackerIssuesViewTests.TogetherTexts;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasIssuesView;
  mRules: IAtlasMyIssuesRules;
begin
  mSaved := TAtlasStrings.Language;
  mRules := TAtlasMyIssuesRules.Create;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := TogetherSample;
    Assert.AreEqual('Alt · WEG', TAtlasTrackerIssuesText.GroupCaption(mView.Groups[0]), 'ohne Anzahl');
    Assert.AreEqual('Kein Zugang hinterlegt', TAtlasTrackerIssuesText.GroupNote(mView.Groups[0]));
    // Hinweis der Zeile: Quelle und Punkt nur aus ihrem Projekt.
    Assert.AreEqual('#753 Atlas-Bereiche und Layout der Willkommensseite' + sLineBreak + 'Quelle: Firma · KASSE',
      TAtlasTrackerIssuesText.HintAt(mRules, mView, TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 0)));
    Assert.IsFalse(mView.ForRow(0).IsUnseen('#612'));
    Assert.IsTrue(mView.ForRow(1).IsUnseen('#612'));
    Assert.StartsWith('Branch: ', TAtlasTrackerIssuesText.HintAt(mRules, mView,
      TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 0)));
    Assert.AreEqual('Merkt #612 als aktuelles Issue', TAtlasTrackerIssuesText.HintAt(mRules, mView,
      TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 1)));
    // Aktuelles Issue des gezeigten Projekts: „#753“ aus einem anderen Repository zählt nicht.
    mView.Active.Key := '#753';
    Assert.StartsWith('Aktuelles Issue: #753', TAtlasTrackerIssuesText.FooterText(mView));
    // Leere Liste: am Filter gelegen, ohne Filter wie sonst; nur Hinweise sprechen für sich.
    mView.Items := nil;
    mView.Together.Rows := nil;
    Assert.AreEqual('Kein Issue passt zum Filter.', TAtlasTrackerIssuesText.StatusText(mView));
    mView.Together.Filter := TAtlasMergeFilter.None;
    Assert.AreEqual('Keine offenen Issues für diese Abfrage.', TAtlasTrackerIssuesText.StatusText(mView));
    mView.Together.Origins := Copy(mView.Together.Origins, 2, 1);
    Assert.AreEqual('', TAtlasTrackerIssuesText.StatusText(mView));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

/// <summary>Menüs „Filter“ und „Sortierung“ in AFrame: Einträge, Haken und die Wahl an AFake.</summary>
procedure CheckTogetherMenus(AFake: TFakeIssues; AFrame: TAtlasTrackerIssuesView);
var
  mBar: TAtlasIssuesTogetherBar;
begin
  mBar := AFrame.Queries.Together;
  mBar.FillFilter;
  // Nur offene, Mir zugewiesen, Linie, Alle Labels, zwei Labels.
  Assert.AreEqual(6, Integer(mBar.FilterMenu.Items.Count));
  Assert.IsTrue(mBar.FilterMenu.Items[0].Checked);
  Assert.IsFalse(mBar.FilterMenu.Items[1].Enabled, 'eigener Login unbekannt');
  Assert.IsTrue(mBar.FilterMenu.Items[3].Checked);
  mBar.FillOrder;
  Assert.AreEqual(4, Integer(mBar.OrderMenu.Items.Count));
  Assert.IsTrue(mBar.OrderMenu.Items[0].Checked);
  AFake.Calls := nil;
  mBar.FilterMenu.Items[0].Click;
  mBar.FilterMenu.Items[5].Click;
  mBar.OrderMenu.Items[2].Click;
  Assert.AreEqual('Stimmen', mBar.OrderMenu.Items[3].Caption);
  mBar.OrderMenu.Items[3].Click;
  Assert.AreEqual(0, Integer(Length(AFake.Calls)), 'nicht im Menüereignis');
  CheckSynchronize;
  Assert.AreEqual(4, Integer(Length(AFake.Calls)));
  Assert.AreEqual('together:0 False False ', AFake.Calls[0]);
  Assert.AreEqual('together:0 True False welcome', AFake.Calls[1]);
  Assert.AreEqual('together:2 True False ', AFake.Calls[2]);
  Assert.AreEqual('together:3 True False ', AFake.Calls[3]);
  // issues.reactions aus: nicht nach etwas ordnen, das die Zeilen nicht zeigen.
  AFake.FView.OffersVotes := False;
  AFrame.UpdateContent;
  mBar.FillOrder;
  Assert.AreEqual(3, Integer(mBar.OrderMenu.Items.Count), 'ohne „Stimmen“');
end;

procedure TAtlasTrackerIssuesViewTests.VotesOrderInMenu;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mMenu: TPopupMenu;
  mSaved: TAtlasLanguage;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mFake.FView.OffersVotes := True;
  mFake.FView.Together.Filter.OpenOnly := True;
  mSaved := TAtlasStrings.Language;
  mHost := TForm.CreateNew(nil);
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Source := mSource;
    mMenu := mFrame.Menus.Menu;
    mMenu.OnPopup(mMenu);
    Assert.IsTrue(mFrame.Menus.VotesItem.Visible);
    Assert.IsFalse(mFrame.Menus.VotesItem.Checked);
    mFake.Calls := nil;
    mFrame.Menus.VotesItem.Click;
    CheckSynchronize;
    Assert.AreEqual('together:3 True False ', string.Join(',', mFake.Calls), 'der Filter von „Alle zusammen“ bleibt');
    mFake.Calls := nil;
    mFake.FView.Together.Order := TAtlasMergeOrder.Votes;
    mFake.FView.Together.OrderBefore := TAtlasMergeOrder.State;
    mFrame.UpdateContent;
    mMenu.OnPopup(mMenu);
    Assert.IsTrue(mFrame.Menus.VotesItem.Checked);
    mFrame.Menus.VotesItem.Click;
    CheckSynchronize;
    Assert.AreEqual(Format('together:%d True False ', [Ord(TAtlasMergeOrder.State)]), string.Join(',', mFake.Calls),
      'zurück zur Sortierung davor (#4334)');
    // Der gemerkte Filter gilt nicht für ein Projekt.
    mFake.FView.Items := nil;
    Assert.AreEqual('Keine offenen Issues für diese Abfrage.', TAtlasTrackerIssuesText.StatusText(mFake.FView));
    // issues.reactions aus bzw. nichts zu ordnen.
    mFake.FView.OffersVotes := False;
    mFrame.UpdateContent;
    mMenu.OnPopup(mMenu);
    Assert.IsFalse(mFrame.Menus.VotesItem.Visible);
    // „Alle zusammen“ hat die eigene Zeile „Sortierung“.
    mFake.FView := TogetherSample;
    mFrame.UpdateContent;
    mMenu.OnPopup(mMenu);
    Assert.IsFalse(mFrame.Menus.VotesItem.Visible);
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.TogetherLabelsChange;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mBar: TAtlasIssuesTogetherBar;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    mFake.FView := TogetherSample;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Source := mSource;
    mBar := mFrame.Queries.Together;
    mBar.FillFilter;
    // Während das Menü offen ist, kommt „bug“ dazu.
    mFake.FView.Together.Labels := ['bug', 'plugin', 'welcome'];
    mFrame.UpdateContent;
    mFake.Calls := nil;
    mBar.FilterMenu.Items[5].Click;
    CheckSynchronize;
    Assert.AreEqual('together:0 True False welcome', mFake.Calls[0]);
    // Kein Issue trägt das gewählte Label mehr.
    mFake.FView.Together.Labels := nil;
    mFake.FView.Together.Filter.LabelName := 'welcome';
    mFrame.UpdateContent;
    mBar.FillFilter;
    Assert.AreEqual(5, Integer(mBar.FilterMenu.Items.Count), 'Linie, „Alle Labels“ und das gewählte');
    Assert.IsTrue(mBar.FilterMenu.Items[4].Checked);
    mFake.Calls := nil;
    mBar.FilterMenu.Items[3].Click;
    CheckSynchronize;
    Assert.AreEqual('together:0 True False ', mFake.Calls[0]);
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.TogetherBar;
var
  mSaved: TAtlasLanguage;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mFilter: TAtlasMergeFilter;
  mPlain: Integer;
begin
  mSaved := TAtlasStrings.Language;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mFilter := TAtlasMergeFilter.None;
    Assert.AreEqual('Filter: alle', TAtlasIssuesTogetherBar.FilterCaption(mFilter));
    mFilter.OpenOnly := True;
    mFilter.MineOnly := True;
    mFilter.LabelName := 'bug';
    Assert.AreEqual('Filter: offen · mir zugewiesen · bug', TAtlasIssuesTogetherBar.FilterCaption(mFilter));
    Assert.AreEqual('Sortierung: zuletzt geändert', TAtlasIssuesTogetherBar.OrderCaption(TAtlasMergeOrder.Updated));
    Assert.AreEqual('Sortierung: Stimmen', TAtlasIssuesTogetherBar.OrderCaption(TAtlasMergeOrder.Votes), '#2457');
    mFake.FView := SampleView;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    Assert.IsFalse(mFrame.Queries.Together.Bar.Visible, 'nur bei „Alle zusammen“');
    mPlain := mFrame.Painter.RowHeight(1);
    mFake.FView := TogetherSample;
    mFrame.UpdateContent;
    Assert.IsTrue(mFrame.Queries.Together.Bar.Visible);
    Assert.AreEqual(mPlain + mFrame.ScaleValue(TAtlasTrackerIssuesView.cChipLineHeight), mFrame.Painter.RowHeight(1),
      'jede Zeile nennt ihre Quelle');
    Assert.AreEqual(mFrame.Painter.Height + mFrame.Queries.Together.Bar.Height, mFrame.BodyHeight);
    CheckTogetherMenus(mFake, mFrame);
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

/// <summary>Wieder geöffnetes Issue #612 mit Zweig und Kommentar von vor 20 Minuten.</summary>
function SampleReopen: TAtlasTrackerReopen;
begin
  Result := Default(TAtlasTrackerReopen);
  Result.Key := '#612';
  Result.Branch := 'issue/612';
  Result.State := 'open';
  Result.Previous := 'closed';
  Result.CommentBy := 'jana';
  Result.CommentAt := NowUtc0 - 20 / MinsPerDay;
  Result.Comment := 'Lesezeichen fehlen.';
end;

/// <summary>Grund- und Knopftexte zu AReopen, deutsch und englisch; danach wieder deutsch.</summary>
procedure CheckReopenTexts(AReopen: TAtlasTrackerReopen);
begin
  Assert.AreEqual('jana, vor 20 Min.: „Lesezeichen fehlen.“',
    TAtlasTrackerIssuesText.ReasonText(AReopen, NowUtc0));
  Assert.AreEqual('Weiterarbeiten auf issue/612', TAtlasTrackerIssuesText.ContinueText(AReopen, ''));
  Assert.AreEqual('🔒 Weiterarbeiten auf issue/612', TAtlasTrackerIssuesText.ContinueText(AReopen, 'kein Recht'));
  AReopen.Comment := '';
  Assert.AreEqual('closed → open, kein neuer Kommentar', TAtlasTrackerIssuesText.ReasonText(AReopen, NowUtc0));
  AReopen.Branch := '';
  Assert.AreEqual('Weiterarbeiten', TAtlasTrackerIssuesText.ContinueText(AReopen, ''));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Continue', TAtlasTrackerIssuesText.ContinueText(AReopen, ''));
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTrackerIssuesViewTests.ReopenedRow;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mSaved: TAtlasLanguage;
  mReopen: TAtlasTrackerReopen;
  mPlain: Integer;
begin
  mSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mPlain := mFrame.Painter.RowHeight(1);
    mReopen := SampleReopen;
    mFake.FView.Reopened := [mReopen];
    mFrame.UpdateContent;
    // Zeile ohne Chips: Chip-Zeile, Grund und Knöpfe kommen dazu.
    Assert.AreEqual(mPlain + mFrame.ScaleValue(TAtlasTrackerIssuesView.cChipLineHeight) +
      mFrame.ScaleValue(TAtlasTrackerIssuesView.cLineHeight) +
      mFrame.ScaleValue(TAtlasTrackerIssuesView.cActionLineHeight), mFrame.Painter.RowHeight(1));
    CheckReopenTexts(mReopen);
    mFake.Calls := nil;
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Continue, 1));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Reason, 1));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Dismiss, 1));
    CheckSynchronize;
    Assert.AreEqual(3, Integer(Length(mFake.Calls)));
    Assert.AreEqual('continue #612', mFake.Calls[0]);
    Assert.AreEqual('reason #612', mFake.Calls[1]);
    Assert.AreEqual('read #612', mFake.Calls[2]);
    // Während „Beginnen“ läuft, kein „Weiterarbeiten“; „Gelesen“ geht weiter.
    mFake.Calls := nil;
    mFake.FView.Starting := True;
    mFrame.UpdateContent;
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Continue, 1));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Dismiss, 1));
    CheckSynchronize;
    Assert.AreEqual(1, Integer(Length(mFake.Calls)));
    Assert.AreEqual('read #612', mFake.Calls[0]);
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.ReviewRowAndMenu;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mFake.FView.Items[1].State := 'In Review';
  mFake.FView.ReviewStates := TArray<string>.Create('in review');
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mFrame.UpdateContent;
    Assert.AreEqual(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewHint),
      TAtlasTrackerIssuesText.HintAt(mFrame.Rules, mFake.FView, TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 1)));
    mFake.Calls := nil;
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 0));
    mFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 1));
    CheckSynchronize;
    Assert.AreEqual(2, Integer(Length(mFake.Calls)), string.Join('|', mFake.Calls));
    Assert.AreEqual('start #753 branch', mFake.Calls[0]);
    Assert.AreEqual('review #612', mFake.Calls[1]);
    // Kontextmenü: „Prüfen …“ auch außerhalb der Prüfzustände.
    Assert.AreEqual('Prüfen …', mFrame.Menus.ReviewItem.Caption);
    mFake.Calls := nil;
    mFrame.Menus.MenuRow := 0;
    mFrame.Menus.ReviewItem.Click;
    CheckSynchronize;
    Assert.AreEqual('review #753', string.Join('|', mFake.Calls));
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

/// <summary>Zwei GitHub-Issues wie SampleView mit Tags, issues.tags an.</summary>
function TaggedView: TAtlasIssuesView;
begin
  Result := SampleView;
  Result.Options.Tags := True;
  Result.Items[0].Tags := [TAtlasIssueTag.Create('plugin', 'plugin', 'e30000', ''),
    TAtlasIssueTag.Create('welcome', 'welcome', '', '')];
  Result.Items[1].Tags := [TAtlasIssueTag.Create('parser', 'parser', '#fff', '')];
end;

/// <summary>AView in AFrame zeigen und einmal zeichnen, die Fläche so breit wie AFrame.</summary>
procedure ShowPainted(AFrame: TAtlasTrackerIssuesView; AFake: TFakeIssues; const AView: TAtlasIssuesView);
var
  mBitmap: TBitmap;
begin
  AFake.FView := AView;
  AFrame.UpdateContent;
  AFrame.PaintBox.Width := AFrame.Width;
  mBitmap := TBitmap.Create;
  try
    AFrame.Painter.Paint(mBitmap.Canvas);
  finally
    mBitmap.Free;
  end;
end;

/// <summary>Mitte der Zeile mit den Chips im Issue ARow.</summary>
function ChipMiddle(AFrame: TAtlasTrackerIssuesView; ARow: Integer): Integer;
begin
  Result := AFrame.Painter.RowTop(ARow) + AFrame.ScaleValue(TAtlasTrackerIssuesView.cRowPadding) +
    AFrame.ScaleValue(TAtlasTrackerIssuesView.cLineHeight) +
    AFrame.ScaleValue(TAtlasTrackerIssuesView.cChipLineHeight) div 2;
end;

/// <summary>Linke Kante des Chips AHit in seiner Zeile; -1 ohne.</summary>
function ChipLeft(AFrame: TAtlasTrackerIssuesView; const AHit: TAtlasIssuesHit): Integer;
var
  mX, mY: Integer;
  mHit: TAtlasIssuesHit;
begin
  mY := ChipMiddle(AFrame, AHit.Index);
  for mX := 0 to AFrame.PaintBox.Width do
  begin
    mHit := AFrame.HitTest(mX, mY);
    if (mHit.Kind = AHit.Kind) and (mHit.Index = AHit.Index) and (mHit.Tag = AHit.Tag) then
    begin
      Exit(mX);
    end;
  end;
  Result := -1;
end;

procedure TAtlasTrackerIssuesViewTests.TagChipsInSecondLine;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mView: TAtlasIssuesView;
  mPull: TAtlasIssuesHit;
  mPlain, mPullLeft, mIndex: Integer;
begin
  mPull := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.PullRequest, 0);
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mView := TaggedView;
    mView.Options.Tags := False;
    ShowPainted(mFrame, mFake, SampleView);
    mPlain := mFrame.Painter.RowHeight(1);
    mPullLeft := ChipLeft(mFrame, mPull);
    Assert.IsTrue(mPullLeft >= 0, 'Pull Request');
    // issues.tags aus: wie ohne Tags.
    ShowPainted(mFrame, mFake, mView);
    Assert.AreEqual(mPlain, mFrame.Painter.RowHeight(1));
    Assert.AreEqual(mPullLeft, ChipLeft(mFrame, mPull));
    Assert.AreEqual(-1, ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 0)));
    ShowPainted(mFrame, mFake, TaggedView);
    Assert.AreEqual(mPlain + mFrame.ScaleValue(TAtlasTrackerIssuesView.cChipLineHeight), mFrame.Painter.RowHeight(1),
      'Tags brauchen die zweite Zeile');
    Assert.IsTrue(ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 0)) >= 0, 'erstes Tag');
    Assert.IsTrue(ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 1)) > ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 0)));
    Assert.IsTrue(ChipLeft(mFrame, mPull) > ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 1)), 'Pull Request danach');
    Assert.IsTrue(ChipLeft(mFrame, TAtlasIssuesHit.OfTag(1, 0)) >= 0, 'zweites Issue');
    // Viele Tags: was nicht passt, entfällt; der Pull Request bleibt.
    mView := TaggedView;
    for mIndex := 2 to TAtlasIssueTag.cMaxTags do
    begin
      mView.Items[0].Tags := mView.Items[0].Tags + [mView.Items[0].Tags[1]];
    end;
    ShowPainted(mFrame, mFake, mView);
    Assert.AreEqual(-1, ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, TAtlasIssueTag.cMaxTags)));
    Assert.IsTrue(ChipLeft(mFrame, mPull) > ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 1)), 'nicht verdrängt');
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.TagHintPerChip;
var
  mSaved: TAtlasLanguage;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mMove: TMouseMoveEvent;
begin
  mSaved := TAtlasStrings.Language;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    ShowPainted(mFrame, mFake, TaggedView);
    mMove := mFrame.PaintBox.OnMouseMove;
    mMove(mFrame.PaintBox, [], ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 0)), ChipMiddle(mFrame, 0));
    Assert.AreEqual('plugin'#13#10'Klick: nur Issues mit diesem Tag', mFrame.PaintBox.Hint);
    Assert.AreEqual(Integer(crHandPoint), Integer(mFrame.PaintBox.Cursor));
    // Nächster Chip derselben Zeile: eigener Hinweis.
    TAtlasStrings.Language := TAtlasLanguage.English;
    mMove(mFrame.PaintBox, [], ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 1)), ChipMiddle(mFrame, 0));
    Assert.AreEqual('welcome'#13#10'Click: only issues with this tag', mFrame.PaintBox.Hint);
    mMove(mFrame.PaintBox, [], ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 0)) - 1, ChipMiddle(mFrame, 0));
    Assert.AreEqual(Integer(crDefault), Integer(mFrame.PaintBox.Cursor), 'neben dem Chip');
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

/// <summary>Klick auf ATag der Zeile ARow von AView: Aufrufe der Quelle, erst nach dem Mausereignis.</summary>
function CallsOfTag(AFrame: TAtlasTrackerIssuesView; AFake: TFakeIssues; const AView: TAtlasIssuesView;
  ARow, ATag: Integer): string;
begin
  AFake.FView := AView;
  AFrame.UpdateContent;
  AFake.Calls := nil;
  AFrame.ClickAt(TAtlasIssuesHit.OfTag(ARow, ATag));
  Assert.AreEqual(0, Integer(Length(AFake.Calls)), 'nicht im Mausereignis');
  CheckSynchronize;
  Result := string.Join('|', AFake.Calls);
end;

procedure TAtlasTrackerIssuesViewTests.TagClickFiltersRowsTracker;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mView, mGroup: TAtlasIssuesView;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mView := TaggedView;
    mView.Options.Preview := True;
    Assert.AreEqual('tag beispiel/atlas welcome', CallsOfTag(mFrame, mFake, mView, 0, 1));
    Assert.AreEqual('', CallsOfTag(mFrame, mFake, mView, 1, 5), 'gibt es nicht mehr');
    // „Alle“ (#1928): Tracker der Gruppe.
    mGroup := TaggedView;
    mGroup.Target := YouTrackTarget;
    TAtlasMyIssues.AddGroup(mView, 'Firma · ATL', 'C:\Kasse', mGroup, 5);
    Assert.AreEqual('tag ATL parser', CallsOfTag(mFrame, mFake, mView, 3, 0));
    // „Alle zusammen“ (#2645): Tracker der Quelle.
    mView := TogetherSample;
    mView.Items := TaggedView.Items;
    mView.Together.Origins[1].Target := YouTrackTarget;
    Assert.AreEqual('tag ATL parser', CallsOfTag(mFrame, mFake, mView, 1, 0));
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.NarrowRowKeepsTags;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mView: TAtlasIssuesView;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mView := TaggedView;
    mView.Items[0].Labels := nil;
    mView.Items[0].Tags := [TAtlasIssueTag.Create('p', 'p', 'e30000', '')];
    ShowPainted(mFrame, mFake, mView);
    // Bis kurz hinter das Tag verengen: Der Pull Request passt dann auch allein nicht.
    mFrame.Width := mFrame.Width - ChipLeft(mFrame, TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 0)) +
      ChipLeft(mFrame, TAtlasIssuesHit.Create(TAtlasIssuesHitKind.PullRequest, 0)) +
      mFrame.ScaleValue(TAtlasTrackerIssuesView.cKeyGap);
    ShowPainted(mFrame, mFake, mView);
    Assert.AreEqual(-1, ChipLeft(mFrame, TAtlasIssuesHit.Create(TAtlasIssuesHitKind.PullRequest, 0)), 'zu breit');
    Assert.IsTrue(ChipLeft(mFrame, TAtlasIssuesHit.OfTag(0, 0)) >= 0, 'Tag bleibt');
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.MenuKeepsItsIssue;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mFirst: TAtlasTrackerIssue;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mFake.FView.Options.Preview := True;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mFrame.UpdateContent;
    mFrame.Menus.MenuRow := 0;
    // Antwort bei offenem Menü: andere Reihenfolge.
    mFirst := mFake.FView.Items[0];
    mFake.FView.Items := [mFake.FView.Items[1], mFirst];
    mFrame.UpdateContent;
    mFake.Calls := nil;
    mFrame.Menus.StartRememberItem.Click;
    mFrame.Menus.PreviewItem.Click;
    mFrame.Menus.BrowseItem.Click;
    // Darunter der Eintrag für den Pull Request.
    mFrame.Menus.Menu.Items[2].Click;
    mFrame.Menus.ReviewItem.Click;
    CheckSynchronize;
    Assert.AreEqual('start #753 remember|preview #753|browse #753|pr 760|review #753',
      string.Join('|', mFake.Calls));
    // Neben den Zeilen geöffnet: kein Issue.
    mFake.Calls := nil;
    mFrame.Menus.MenuRow := -1;
    mFrame.Menus.BrowseItem.Click;
    CheckSynchronize;
    Assert.AreEqual('', string.Join('|', mFake.Calls));
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

/// <summary>Oberkanten und Treffer jeder Zeile von AFrame stimmen mit den Höhen davor und AHeads (Köpfe über der
/// Zeile) überein.</summary>
procedure CheckRowTops(AFrame: TAtlasTrackerIssuesView; const AHeads: TArray<Integer>);
var
  mIndex, mTop: Integer;
begin
  mTop := AFrame.Painter.ListTop;
  for mIndex := 0 to High(AHeads) do
  begin
    Assert.AreEqual(mTop + AHeads[mIndex] * AFrame.ScaleValue(TAtlasTrackerIssuesView.cStatusHeight),
      AFrame.Painter.RowTop(mIndex));
    Assert.AreEqual(mIndex, AFrame.HitTest(1, AFrame.Painter.RowTop(mIndex)).Index);
    Assert.AreEqual(mIndex, AFrame.HitTest(1, AFrame.Painter.RowTop(mIndex) + AFrame.Painter.RowHeight(mIndex) -
      1).Index);
    Inc(mTop, AFrame.Painter.RowHeight(mIndex));
  end;
end;

procedure TAtlasTrackerIssuesViewTests.RowHeightsOncePerState;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mRules: TCountingRules;
  mFrame: TAtlasTrackerIssuesView;
  mView: TAtlasIssuesView;
begin
  mRules := TCountingRules.Create;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FRules := mRules;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mFake.FView := SampleView;
    mFrame.UpdateContent;
    CheckRowTops(mFrame, [0, 0]);
    // Zwei Gruppen mit je zwei Zeilen.
    mView := SampleView;
    mView.Items := nil;
    TAtlasMyIssues.AddGroup(mView, 'Firma · KASSE', 'C:\Kasse', SampleView, 5);
    TAtlasMyIssues.AddGroup(mView, 'GitHub · owner/repo', 'C:\Atlas', SampleView, 5);
    mFake.FView := mView;
    mFrame.UpdateContent;
    CheckRowTops(mFrame, [1, 1, 2, 2]);
    mRules.Asked := 0;
    mFrame.HitTest(1, mFrame.Painter.FooterTop - 1);
    Assert.IsTrue(mRules.Asked <= 1, Format('%d Abfragen für eine Mausbewegung', [mRules.Asked]));
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FRules := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

const
  /// <summary>Grund für „Beginnen“ in den Tests der Sperren.</summary>
  cNoStart = 'Kein Recht: beginnen';
  /// <summary>Grund für „Prüfen …“.</summary>
  cNoReview = 'Kein Recht: prüfen';

/// <summary>Sperren einer Zeile mit den Gründen AStart und AReview.</summary>
function Locks(const AStart, AReview: string): TAtlasIssueRowLocks;
begin
  Result.Start := AStart;
  Result.Resume := '';
  Result.Review := AReview;
end;

/// <summary>Quelle AFake in einem neuen Bereich auf AHost; die Aufrufe beim Setzen zählen nicht.</summary>
function ShownView(AHost: TForm; AFake: TFakeIssues; const ASource: IAtlasIssuesSource): TAtlasTrackerIssuesView;
begin
  Result := TAtlasTrackerIssuesView.Create(AHost);
  Result.Parent := AHost;
  Result.Width := 600;
  Result.Source := ASource;
  CheckSynchronize;
  AFake.Calls := nil;
end;

/// <summary>Klick auf AKind in der Zeile AIndex; Ergebnis: was die Quelle davon erfuhr.</summary>
function Clicked(AFrame: TAtlasTrackerIssuesView; AFake: TFakeIssues; AKind: TAtlasIssuesHitKind;
  AIndex: Integer): string;
begin
  AFake.Calls := nil;
  AFrame.ClickAt(TAtlasIssuesHit.Create(AKind, AIndex));
  CheckSynchronize;
  Result := string.Join('|', AFake.Calls);
  AFake.Calls := nil;
end;

procedure TAtlasTrackerIssuesViewTests.LockedRowDoesNotStart;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mFake.FView.Options.Preview := True;
  mFake.FView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks(cNoStart, ''), Locks('', ''));
  mHost := TForm.CreateNew(nil);
  try
    mFrame := ShownView(mHost, mFake, mSource);
    Assert.AreEqual('', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Start, 0));
    Assert.AreEqual('start #612 branch', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Start, 1), 'andere Zeile');
    Assert.AreEqual('preview #753', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Row, 0));
    Assert.AreEqual('pr 760', Clicked(mFrame, mFake, TAtlasIssuesHitKind.PullRequest, 0));
    mFrame.Menus.MenuRow := 0;
    mFrame.Menus.StartBranchItem.Click;
    mFrame.Menus.StartRememberItem.Click;
    mFrame.Menus.EndItem.Click;
    CheckSynchronize;
    Assert.AreEqual('end', string.Join('|', mFake.Calls), '„Beenden“ bleibt');
    // Das Recht ist da: Beim nächsten Füllen geht wieder alles.
    mFake.FView.Locks := nil;
    mFrame.UpdateContent;
    Assert.AreEqual('start #753 branch', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Start, 0));
    mFrame.Menus.StartBranchItem.Click;
    mFrame.Menus.StartRememberItem.Click;
    CheckSynchronize;
    Assert.AreEqual('start #753 branch|start #753 remember', string.Join('|', mFake.Calls));
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.LockedButtonNamesReason;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasIssuesView;
  mRules: IAtlasMyIssuesRules;
  mFirst, mSecond: TAtlasIssuesHit;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mRules := TAtlasMyIssuesRules.Create;
    mView := SampleView;
    mFirst := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 0);
    mSecond := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 1);
    Assert.AreEqual('Beginnen', TAtlasTrackerIssuesText.StartText(mRules, mView, 0));
    Assert.IsTrue(TAtlasIssuesClick.Reacts(mRules, mView, mFirst));
    mView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks(cNoStart, ''), Locks('', ''));
    Assert.AreEqual('🔒 Beginnen', TAtlasTrackerIssuesText.StartText(mRules, mView, 0));
    Assert.AreEqual(cNoStart, TAtlasTrackerIssuesText.HintAt(mRules, mView, mFirst));
    Assert.IsFalse(TAtlasIssuesClick.Reacts(mRules, mView, mFirst));
    Assert.AreEqual('Beginnen', TAtlasTrackerIssuesText.StartText(mRules, mView, 1), 'andere Zeile');
    Assert.StartsWith('Branch: feature/612', TAtlasTrackerIssuesText.HintAt(mRules, mView, mSecond));
    Assert.IsTrue(TAtlasIssuesClick.Reacts(mRules, mView, mSecond));
    // Die Zeile selbst ist nur mit Vorschau ein Klick, die Kennung immer.
    Assert.IsFalse(TAtlasIssuesClick.Reacts(mRules, mView,
      TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 0)));
    mView.Options.Preview := True;
    Assert.IsTrue(TAtlasIssuesClick.Reacts(mRules, mView,
      TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 0)));
    Assert.IsTrue(TAtlasIssuesClick.Reacts(mRules, mView,
      TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, 0)));
    Assert.IsFalse(TAtlasIssuesClick.Reacts(mRules, mView,
      TAtlasIssuesHit.Create(TAtlasIssuesHitKind.None, -1)));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.StarItemFollowsState;
var
  mSaved: TAtlasLanguage;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := ShownView(mHost, mFake, mSource);
    mFrame.Menus.MenuRow := 1;
    mFrame.Menus.UpdateItems;
    Assert.IsFalse(mFrame.Menus.StarItem.Visible, 'Tracker ohne Stern');
    mFake.Star.Available := True;
    mFrame.Menus.UpdateItems;
    Assert.IsTrue(mFrame.Menus.StarItem.Visible and mFrame.Menus.StarItem.Enabled);
    Assert.AreEqual('Beobachten', mFrame.Menus.StarItem.Caption);
    mFake.Calls := nil;
    mFrame.Menus.StarItem.Click;
    CheckSynchronize;
    Assert.AreEqual('star #612', string.Join('|', mFake.Calls));
    mFake.Star.Starred := True;
    mFrame.Menus.UpdateItems;
    Assert.AreEqual('Nicht mehr beobachten', mFrame.Menus.StarItem.Caption);
    mFake.Star.Busy := True;
    mFrame.Menus.UpdateItems;
    Assert.IsFalse(mFrame.Menus.StarItem.Enabled, 'wird gerade geschrieben');
    mFake.Star.Busy := False;
    mFake.Star.Lock := cNoStart;
    mFrame.Menus.UpdateItems;
    Assert.IsFalse(mFrame.Menus.StarItem.Enabled);
    Assert.AreEqual('🔒 Nicht mehr beobachten – ' + cNoStart, mFrame.Menus.StarItem.Caption);
    mFrame.Menus.MenuRow := -1;
    mFrame.Menus.UpdateItems;
    Assert.IsFalse(mFrame.Menus.StarItem.Visible, 'neben den Zeilen');
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
    mFake.Star := Default(TAtlasTrackerStarState);
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.LockedMenuItemsNameReason;
var
  mSaved: TAtlasLanguage;
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mBranch, mRemember, mReview: string;
begin
  mSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := ShownView(mHost, mFake, mSource);
    mBranch := mFrame.Menus.StartBranchItem.Caption;
    mRemember := mFrame.Menus.StartRememberItem.Caption;
    mReview := mFrame.Menus.ReviewItem.Caption;
    mFake.FView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks(cNoStart, cNoReview), Locks('', ''));
    mFrame.UpdateContent;
    mFrame.Menus.MenuRow := 0;
    mFrame.Menus.UpdateItems;
    Assert.AreEqual('🔒 ' + mBranch + ' – ' + cNoStart, mFrame.Menus.StartBranchItem.Caption);
    Assert.AreEqual('🔒 ' + mRemember + ' – ' + cNoStart, mFrame.Menus.StartRememberItem.Caption);
    Assert.AreEqual('🔒 ' + mReview + ' – ' + cNoReview, mFrame.Menus.ReviewItem.Caption);
    Assert.IsFalse(mFrame.Menus.StartBranchItem.Enabled or mFrame.Menus.StartRememberItem.Enabled or
      mFrame.Menus.ReviewItem.Enabled);
    Assert.IsTrue(mFrame.Menus.StartBranchItem.Visible and mFrame.Menus.ReviewItem.Visible, 'sichtbar mit Grund');
    // Zeile mit Recht: dieselben Einträge ohne Schloss.
    mFrame.Menus.MenuRow := 1;
    mFrame.Menus.UpdateItems;
    Assert.AreEqual(mBranch, mFrame.Menus.StartBranchItem.Caption);
    Assert.AreEqual(mRemember, mFrame.Menus.StartRememberItem.Caption);
    Assert.AreEqual(mReview, mFrame.Menus.ReviewItem.Caption);
    Assert.IsTrue(mFrame.Menus.StartBranchItem.Enabled and mFrame.Menus.StartRememberItem.Enabled and
      mFrame.Menus.ReviewItem.Enabled);
    // Während „Beginnen“ läuft, grau ohne Grund.
    mFake.FView.Starting := True;
    mFrame.UpdateContent;
    mFrame.Menus.UpdateItems;
    Assert.IsFalse(mFrame.Menus.StartRememberItem.Enabled or mFrame.Menus.ReviewItem.Enabled);
    Assert.AreEqual(mRemember, mFrame.Menus.StartRememberItem.Caption);
  finally
    TAtlasStrings.Language := mSaved;
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.LockedRowDoesNotContinue;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mHit: TAtlasIssuesHit;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mFake.FView.Reopened := [SampleReopen];
  mFake.FView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks('', ''), Locks('', ''));
  mFake.FView.Locks[1].Resume := cNoStart;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := ShownView(mHost, mFake, mSource);
    mHit := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Continue, 1);
    Assert.AreEqual('', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Continue, 1));
    Assert.AreEqual('read #612', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Dismiss, 1));
    Assert.AreEqual('reason #612', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Reason, 1));
    Assert.AreEqual(cNoStart, TAtlasTrackerIssuesText.HintAt(mFrame.Rules, mFrame.View, mHit));
    Assert.IsFalse(TAtlasIssuesClick.Reacts(mFrame.Rules, mFrame.View, mHit));
    // Auf dem gemerkten Branch schreibt „Weiterarbeiten“ nichts: Die Sperre von „Beginnen“ gilt hier nicht.
    mFake.FView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks('', ''), Locks(cNoStart, ''));
    mFrame.UpdateContent;
    Assert.AreEqual('continue #612', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Continue, 1));
    Assert.AreNotEqual(cNoStart, TAtlasTrackerIssuesText.HintAt(mFrame.Rules, mFrame.View, mHit));
    Assert.IsTrue(TAtlasIssuesClick.Reacts(mFrame.Rules, mFrame.View, mHit));
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.LockedRowDoesNotReview;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mHit: TAtlasIssuesHit;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mFake.FView.Items[1].State := 'In Review';
  mFake.FView.ReviewStates := TArray<string>.Create('in review');
  mFake.FView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks('', cNoReview), Locks('', cNoReview));
  mHost := TForm.CreateNew(nil);
  try
    mFrame := ShownView(mHost, mFake, mSource);
    mHit := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 1);
    Assert.AreEqual('', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Start, 1), 'Knopf „Prüfen …“');
    Assert.AreEqual(cNoReview, TAtlasTrackerIssuesText.HintAt(mFrame.Rules, mFrame.View, mHit));
    Assert.AreEqual('start #753 branch', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Start, 0),
      '„Beginnen“ hat eine eigene Sperre');
    mFrame.Menus.MenuRow := 0;
    mFrame.Menus.ReviewItem.Click;
    CheckSynchronize;
    Assert.AreEqual('', string.Join('|', mFake.Calls), 'Kontextmenü');
    mFake.FView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks('', ''), Locks(cNoStart, ''));
    mFrame.UpdateContent;
    Assert.AreEqual('review #612', Clicked(mFrame, mFake, TAtlasIssuesHitKind.Start, 1),
      'die Sperre von „Beginnen“ gilt hier nicht');
    Assert.AreNotEqual(cNoStart, TAtlasTrackerIssuesText.HintAt(mFrame.Rules, mFrame.View, mHit));
    mFrame.Menus.ReviewItem.Click;
    CheckSynchronize;
    Assert.AreEqual('review #753', string.Join('|', mFake.Calls));
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerIssuesViewTests.MenuLockFollowsItsIssue;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mFake.FView := SampleView;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := ShownView(mHost, mFake, mSource);
    mFrame.Menus.MenuRow := 0;
    // Antwort bei offenem Menü: andere Reihenfolge, gesperrt ist die Zeile, auf der das Menü aufging.
    mFake.FView.Items := [mFake.FView.Items[1], mFake.FView.Items[0]];
    mFake.FView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks(cNoStart, cNoReview), Locks('', ''));
    mFrame.UpdateContent;
    mFrame.Menus.StartRememberItem.Click;
    mFrame.Menus.ReviewItem.Click;
    CheckSynchronize;
    Assert.AreEqual('start #753 remember|review #753', string.Join('|', mFake.Calls));
    mFake.Calls := nil;
    mFake.FView.Locks := TArray<TAtlasIssueRowLocks>.Create(Locks('', ''), Locks(cNoStart, cNoReview));
    mFrame.UpdateContent;
    mFrame.Menus.StartRememberItem.Click;
    mFrame.Menus.ReviewItem.Click;
    CheckSynchronize;
    Assert.AreEqual('', string.Join('|', mFake.Calls), 'gesperrt ist jetzt sein Issue');
  finally
    mHost.Free;
    mFake.Calls := nil;
    mFake.FView := Default(TAtlasIssuesView);
  end;
end;

type
  /// <summary>Kachel mit der Beispielansicht und einer Auswahl; gibt sich mit Free samt Fenster frei.</summary>
  TPickBench = class
  private
    /// <summary>Fenster der Kachel.</summary>
    FHost: TForm;
    /// <summary>Kachel.</summary>
    FFrame: TAtlasTrackerIssuesView;
    /// <summary>Quelle der Kachel.</summary>
    FFake: TFakeIssues;
    /// <summary>Hält FFake.</summary>
    FSource: IAtlasIssuesSource;
    /// <summary>Quelle der Auswahl.</summary>
    FBulk: TFakeIssuesBulk;
  public
    /// <summary>Kachel mit AOffered als issues.bulkCommands, einmal gezeichnet.</summary>
    constructor Create(AOffered: Boolean);
    /// <summary>Gibt Fenster und Quellen frei.</summary>
    destructor Destroy; override;
    /// <summary>Zeichnet die Liste: Erst danach gibt es Trefferflächen.</summary>
    procedure Draw;
    /// <summary>Linksklick mit AShift in den Titel der Zeile AIndex.</summary>
    procedure ClickRow(AIndex: Integer; AShift: TShiftState);
    /// <summary>Bewegt die Maus über den Titel der Zeile AIndex.</summary>
    procedure MoveTo(AIndex: Integer);
    /// <summary>Aufrufe der Quelle seit dem letzten Mal.</summary>
    function TakeCalls: string;
  end;

const
  /// <summary>Stelle im Titel einer Zeile, von deren linker oberer Ecke.</summary>
  cInTitle = 150;
  /// <summary>Abstand dieser Stelle von der Oberkante der Zeile.</summary>
  cInRow = 8;

{ TPickBench }

constructor TPickBench.Create(AOffered: Boolean);
begin
  inherited Create;
  FBulk := TFakeIssuesBulk.Create;
  FBulk.IsOffered := AOffered;
  FFake := TFakeIssues.Create;
  FSource := FFake;
  FFake.FBulk := FBulk;
  FFake.FView := SampleView;
  FFake.FView.Options.Preview := True;
  FHost := TForm.CreateNew(nil);
  FFrame := TAtlasTrackerIssuesView.Create(FHost);
  FFrame.Parent := FHost;
  FFrame.SetBounds(0, 0, 600, 400);
  FFrame.Source := FSource;
  Draw;
  TakeCalls;
end;

destructor TPickBench.Destroy;
begin
  FHost.Free;
  FFake.FBulk := nil;
  FFake.Calls := nil;
  inherited Destroy;
end;

procedure TPickBench.Draw;
begin
  FFrame.Painter.Paint(FFrame.PaintBox.Canvas);
end;

procedure TPickBench.ClickRow(AIndex: Integer; AShift: TShiftState);
begin
  FFrame.PaintBox.OnMouseUp(FFrame.PaintBox, mbLeft, AShift, cInTitle, FFrame.Painter.RowTop(AIndex) + cInRow);
  CheckSynchronize;
  Draw;
end;

procedure TPickBench.MoveTo(AIndex: Integer);
begin
  FFrame.PaintBox.OnMouseMove(FFrame.PaintBox, [], cInTitle, FFrame.Painter.RowTop(AIndex) + cInRow);
end;

function TPickBench.TakeCalls: string;
begin
  Result := string.Join(';', FFake.Calls);
  FFake.Calls := nil;
end;

{ TAtlasTrackerIssuesViewTests }

procedure TAtlasTrackerIssuesViewTests.ChoosingTakesTheClicks;
var
  mBench: TPickBench;
  mPick: TAtlasIssuesPickBar;
  mHeight: Integer;
begin
  mBench := TPickBench.Create(True);
  try
    mPick := mBench.FFrame.Queries.Pick;
    mBench.ClickRow(0, []);
    Assert.AreEqual('preview #753', mBench.TakeCalls, 'vorher wie immer');
    Assert.IsTrue(mPick.Parts.Choose.Visible);
    Assert.IsTrue(mBench.FFrame.Queries.Bar.Visible, '„Auswählen“ braucht die Zeile');
    mHeight := mBench.FFrame.BodyHeight;
    mPick.Parts.Choose.OnClick(nil);
    mBench.Draw;
    Assert.AreEqual(mPick.Parts.Bar.Height, mBench.FFrame.BodyHeight - mHeight + mBench.FFrame.Queries.Bar.Height,
      'die Leiste kommt dazu, die leere Zeile geht');
    mBench.ClickRow(0, []);
    mBench.ClickRow(1, [ssCtrl]);
    Assert.AreEqual('', mBench.TakeCalls, 'weder Vorschau noch Browser');
    Assert.AreEqual('#753,#612', TFakeIssuesBulk.KeysOf(mPick.Selection.Issues));
    mPick.Parts.Command.OnClick(nil);
    CheckSynchronize;
    Assert.AreEqual('dialog ' + mBench.FFake.FView.Project + ' „“ #753,#612;', mBench.FBulk.TakeLog);
    mBench.FFrame.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, 1));
    CheckSynchronize;
    Assert.AreEqual('start #612 branch', mBench.TakeCalls, '„Beginnen“ bleibt');
    mBench.FFrame.PaintBox.OnEscape(nil);
    mBench.Draw;
    mBench.ClickRow(0, [ssCtrl]);
    Assert.AreEqual('browse #753', mBench.TakeCalls, 'nach Esc wieder der Browser');
    Assert.AreEqual(mHeight, mBench.FFrame.BodyHeight);
  finally
    mBench.Free;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.ChoosingSwitchedOff;
var
  mBench: TPickBench;
begin
  mBench := TPickBench.Create(False);
  try
    Assert.IsFalse(mBench.FFrame.Queries.Pick.Parts.Choose.Visible);
    Assert.IsFalse(mBench.FFrame.Queries.Bar.Visible);
    Assert.AreEqual(mBench.FFrame.Painter.Height, mBench.FFrame.BodyHeight);
    mBench.ClickRow(1, []);
    Assert.AreEqual('preview #612', mBench.TakeCalls);
  finally
    mBench.Free;
  end;
end;

procedure TAtlasTrackerIssuesViewTests.ChoosingNamesTheLock;
var
  mBench: TPickBench;
begin
  mBench := TPickBench.Create(True);
  try
    mBench.FBulk.Places := TArray<string>.Create('youtrack', '');
    mBench.FFrame.UpdateContent;
    mBench.Draw;
    mBench.MoveTo(0);
    Assert.AreNotEqual('', mBench.FFrame.PaintBox.Hint, 'Hinweis der Vorschau');
    mBench.FFrame.Queries.Pick.Parts.Choose.OnClick(nil);
    mBench.Draw;
    mBench.MoveTo(0);
    Assert.AreEqual('', mBench.FFrame.PaintBox.Hint);
    Assert.AreEqual(Integer(crHandPoint), Integer(mBench.FFrame.PaintBox.Cursor));
    mBench.MoveTo(1);
    Assert.AreEqual(mBench.FFrame.Queries.Pick.LockText(1), mBench.FFrame.PaintBox.Hint);
    Assert.AreNotEqual('', mBench.FFrame.PaintBox.Hint);
    Assert.AreEqual(Integer(crDefault), Integer(mBench.FFrame.PaintBox.Cursor));
  finally
    mBench.Free;
  end;
end;

{ TAtlasTrackerIssuesPeopleTests }

const
  /// <summary>Fläche des Bereichs in den Tests.</summary>
  cWidth = 600;
  cHeight = 300;

/// <summary>Ansicht, die die Quelle ASource liefert, zum Ändern.</summary>
function FakeOf(const ASource: IAtlasIssuesSource): TFakeIssues;
begin
  Result := ASource as TFakeIssues;
end;

/// <summary>Anna mit einem Bild, das noch keiner geladen hat.</summary>
function Anna: TAtlasTrackerUser;
begin
  Result := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  Result.Avatar := 'https://firma.youtrack.cloud/hub/anna.png';
end;

/// <summary>#753 nur mit Pull Request, #612 ohne Chips.</summary>
function PlainView: TAtlasIssuesView;
begin
  Result := SampleView;
  Result.Items[0].Labels := nil;
end;

procedure TAtlasTrackerIssuesPeopleTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FHeights := 0;
  FTarget := TBitmap.Create;
  FTarget.PixelFormat := pf32bit;
  FTarget.SetSize(cWidth, cHeight);
  FAvatars := TAtlasFakeAvatars.Create;
  FAvatarsRef := FAvatars;
  TAtlasAvatarPainter.Source := FAvatarsRef;
  FSource := TFakeIssues.Create;
  FakeOf(FSource).FView := PlainView;
  FHost := TForm.CreateNew(nil);
  FFrame := TAtlasTrackerIssuesView.Create(FHost);
  FFrame.Parent := FHost;
  FFrame.SetBounds(0, 0, cWidth, cHeight);
  FFrame.PaintBox.SetBounds(0, 0, cWidth, cHeight);
  FFrame.Source := FSource;
  FFrame.OnHeightChanged :=
    procedure
    begin
      Inc(FHeights);
    end;
end;

procedure TAtlasTrackerIssuesPeopleTests.TearDown;
begin
  FreeAndNil(FHost);
  FFrame := nil;
  TAtlasAvatarPainter.Source := nil;
  FAvatars := nil;
  FAvatarsRef := nil;
  FakeOf(FSource).Calls := nil;
  FakeOf(FSource).FView := Default(TAtlasIssuesView);
  FSource := nil;
  FreeAndNil(FTarget);
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasTrackerIssuesPeopleTests.Paint;
begin
  FFrame.UpdateContent;
  FTarget.Canvas.Brush.Style := bsSolid;
  FTarget.Canvas.Brush.Color := clYellow;
  FTarget.Canvas.FillRect(TRect.Create(0, 0, cWidth, cHeight));
  FFrame.Painter.Paint(FTarget.Canvas);
  // Der Bereich teilt sich die Zeilen mit der Quelle: Was der Test danach ändert, ist erst der nächste Stand.
  FakeOf(FSource).FView.Items := Copy(FakeOf(FSource).FView.Items);
end;

function TAtlasTrackerIssuesPeopleTests.ChipTop(AIndex: Integer): Integer;
begin
  Result := FFrame.Painter.RowTop(AIndex) + FFrame.ScaleValue(TAtlasTrackerIssuesView.cRowPadding) +
    FFrame.ScaleValue(TAtlasTrackerIssuesView.cLineHeight) +
    (FFrame.ScaleValue(TAtlasTrackerIssuesView.cChipLineHeight) -
    FFrame.ScaleValue(TAtlasTrackerIssuesView.cChipHeight)) div 2;
end;

function TAtlasTrackerIssuesPeopleTests.PullLeft: Integer;
var
  mLeft: Integer;
begin
  Result := -1;
  for mLeft := cWidth - 1 downto 0 do
  begin
    if FFrame.HitTest(mLeft, ChipTop(0) + 1).Kind = TAtlasIssuesHitKind.PullRequest then
    begin
      Result := mLeft;
    end;
  end;
end;

function TAtlasTrackerIssuesPeopleTests.CircleColor(AIndex, ALeft: Integer): TColor;
begin
  Result := TColor(ColorToRGB(FTarget.Canvas.Pixels[ALeft +
    FFrame.ScaleValue(TAtlasTrackerIssuesView.cChipHeight) div 2, ChipTop(AIndex) + 2]));
end;

function TAtlasTrackerIssuesPeopleTests.ChipTexts(const AView: TAtlasIssuesView; AIndex: Integer): string;
var
  mChip: TAtlasIssuesChip;
begin
  Result := '';
  for mChip in TAtlasTrackerIssuesText.Chips(AView.ForRow(AIndex), AIndex, FFrame.Fields(AView.Items[AIndex])) do
  begin
    Result := Result + mChip.Text + '|';
  end;
end;

function TAtlasTrackerIssuesPeopleTests.PersonWidth: Integer;
begin
  Result := FFrame.ScaleValue(TAtlasTrackerIssuesView.cChipHeight) +
    FFrame.ScaleValue(TAtlasTrackerIssuesView.cChipGap);
end;

procedure TAtlasTrackerIssuesPeopleTests.ChipsInOrder;
var
  mView: TAtlasIssuesView;
  mReopen: TAtlasTrackerReopen;
begin
  mView := SampleView;
  Assert.AreEqual('plugin|welcome|', ChipTexts(mView, 0), 'ohne Stimmen wie vor #2457');
  Assert.AreEqual('', ChipTexts(mView, 1));
  mReopen := Default(TAtlasTrackerReopen);
  mReopen.Key := '#753';
  mView.Reopened := [mReopen];
  mView.Active.Key := '#753';
  mView.Items[0].Votes := 7;
  Assert.AreEqual('wieder offen|aktuell|▲ 7|plugin|welcome|', ChipTexts(mView, 0));
end;

procedure TAtlasTrackerIssuesPeopleTests.SourceStaysFirstChip;
var
  mView: TAtlasIssuesView;
begin
  mView := TogetherSample;
  mView.Items[1].Votes := 12;
  Assert.AreEqual('Firma|plugin|welcome|', ChipTexts(mView, 0));
  Assert.AreEqual('GitHub|aktuell|▲ 12|', ChipTexts(mView, 1));
end;

procedure TAtlasTrackerIssuesPeopleTests.PersonLeadsChipLine;
var
  mPlain, mWithPerson: Integer;
  mCircle: TColor;
begin
  Paint;
  mPlain := PullLeft;
  Assert.IsTrue(mPlain > 0, 'Chip des Pull Requests');
  FakeOf(FSource).FView.Items[0].AssigneeUser := Anna;
  Paint;
  mWithPerson := PullLeft;
  Assert.AreEqual(mPlain + PersonWidth, mWithPerson);
  mCircle := TColor(ColorToRGB(TColor(TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(Anna,
    TAtlasAvatarLook.cColorCount), TAtlasUiTheme.WindowColors(FFrame)).Background)));
  Assert.AreEqual(Integer(mCircle), Integer(CircleColor(0, mPlain)), 'Kreis an der alten Stelle des Chips');
  Assert.IsTrue(FAvatars.Asked > 0, 'Bild gefragt');
  FakeOf(FSource).FView.Items[0].Votes := 7;
  Paint;
  Assert.IsTrue(PullLeft > mWithPerson, 'Stimmen vor dem Pull Request');
end;

procedure TAtlasTrackerIssuesPeopleTests.WithoutPersonNoCircle;
var
  mPlain: Integer;
begin
  Paint;
  mPlain := FFrame.Painter.RowHeight(1);
  Assert.AreEqual(0, FAvatars.Asked);
  Assert.AreEqual(Integer(clYellow), Integer(CircleColor(0, PullLeft - PersonWidth)));
  // Nur ein Text ohne Person (z. B. „Team A“): kein Kreis.
  FakeOf(FSource).FView.Items[1].Assignee := 'Team A';
  Paint;
  Assert.AreEqual(mPlain, FFrame.Painter.RowHeight(1));
  Assert.AreEqual(0, FAvatars.Asked);
end;

procedure TAtlasTrackerIssuesPeopleTests.SwitchedOffLikeBefore;
var
  mPlainLeft, mPlainHeight: Integer;
begin
  Paint;
  mPlainLeft := PullLeft;
  mPlainHeight := FFrame.Painter.Height;
  TAtlasAvatarPainter.Source := nil;
  FakeOf(FSource).FView.Items[0].AssigneeUser := Anna;
  FakeOf(FSource).FView.Items[1].AssigneeUser := Anna;
  Paint;
  Assert.AreEqual(mPlainLeft, PullLeft);
  Assert.AreEqual(mPlainHeight, FFrame.Painter.Height);
  Assert.AreEqual(0, FAvatars.Asked);
end;

procedure TAtlasTrackerIssuesPeopleTests.SwitchingReportsHeight;
var
  mPlain: Integer;
begin
  Paint;
  mPlain := FFrame.Painter.RowHeight(1);
  FakeOf(FSource).FView.Items[1].AssigneeUser := Anna;
  Paint;
  Assert.AreEqual(1, FHeights, 'Chip-Zeile dazu');
  Assert.AreEqual(mPlain + FFrame.ScaleValue(TAtlasTrackerIssuesView.cChipLineHeight), FFrame.Painter.RowHeight(1));
  FAvatars.Arrive(Anna.Avatar, nil);
  Assert.AreEqual(1, FHeights, 'Bild: nur neu zeichnen');
  TAtlasAvatarPainter.Source := nil;
  Assert.AreEqual(2, FHeights, 'ausgeschaltet');
  Assert.AreEqual(mPlain, FFrame.Painter.RowHeight(1));
  FFrame.UpdateContent;
  Assert.AreEqual(2, FHeights, 'schon gemeldet');
  TAtlasAvatarPainter.Source := FAvatarsRef;
  Assert.AreEqual(3, FHeights, 'wieder eingeschaltet');
end;

procedure TAtlasTrackerIssuesPeopleTests.HintNamesPersonAndVotes;
var
  mView: TAtlasIssuesView;
  mHit: TAtlasIssuesHit;
begin
  mView := PlainView;
  mHit := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 1);
  Assert.AreEqual('#612 Parser für Generics', TAtlasTrackerIssuesText.HintAt(nil, mView, mHit));
  mView.Items[1].Assignee := 'Anna Berger, Marco';
  mView.Items[1].Votes := 7;
  Assert.AreEqual('#612 Parser für Generics' + sLineBreak + 'Zuständig: Anna Berger, Marco' + sLineBreak +
    'Stimmen: 7', TAtlasTrackerIssuesText.HintAt(nil, mView, mHit));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('#612 Parser für Generics' + sLineBreak + 'Assignee: Anna Berger, Marco' + sLineBreak +
    'Votes: 7', TAtlasTrackerIssuesText.HintAt(nil, mView, mHit));
end;

procedure TAtlasTrackerIssuesViewTests.AmpersandInProjectNames;
var
  mHost: TForm;
  mFake: TFakeIssues;
  mSource: IAtlasIssuesSource;
  mFrame: TAtlasTrackerIssuesView;
  mView: TAtlasIssuesView;
begin
  mFake := TFakeIssues.Create;
  mSource := mFake;
  mHost := TForm.CreateNew(nil);
  try
    mView := ChoicesView;
    mView.ProjectChoices[0].Project := 'Soll & Haben';
    mView.ProjectKey := mView.ProjectChoices[0].Key;
    mFake.FView := mView;
    mFrame := TAtlasTrackerIssuesView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mFrame.Queries.Projects.Fill;
    Assert.AreEqual('Firma · Soll && Haben', mFrame.Queries.Projects.Menu.Items[1].Caption);
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerIssuesViewTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerIssuesPeopleTests);

end.
