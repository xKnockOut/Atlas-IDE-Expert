unit Atlas.IDE.Tracker.Issues.Internals.FieldPrompts.Tests;

// Auswahl der Feldleiste (#2434): Wertelisten einmal je Projekt und Feld laden, Personen beim Tracker suchen, wenn es
// keine Liste gibt. Antworten kommen in beliebiger Reihenfolge und auch noch, wenn längst ein anderes Feld oder Issue
// gemeint ist. Geprüft an der ganzen Steuerung (IssueFields), damit auch deren Anteil stimmt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.IssueFields.TestSupport;

type
  /// <summary>Öffnen eines Felds und Laden seiner Werte.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldChoiceTests = class
  private
    /// <summary>Prüfstand mit dem Issue ATL-1.</summary>
    FBench: TAtlasIssueFieldsBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Einfache Felder und Übergänge brauchen keine Werteliste.</summary>
    [Test]
    procedure InputAndTransitionsOpenAtOnce;
    /// <summary>Ein gesperrtes Feld öffnet sich nicht und nennt den Grund.</summary>
    [Test]
    procedure LockedFieldStaysClosed;
    /// <summary>Felder aus dem Zwischenspeicher öffnen sich erst, wenn sie frisch gelesen sind.</summary>
    [Test]
    procedure CachedFieldStaysClosed;
    /// <summary>Beim ersten Öffnen wird geladen, danach steht die Liste gleich da, auch bei anderen Issues des
    /// Projekts.</summary>
    [Test]
    procedure ListIsLoadedOnce;
    /// <summary>Mehrmals klicken, bevor die Liste da ist: eine Abfrage.</summary>
    [Test]
    procedure RepeatedClickAsksOnce;
    /// <summary>Felder ohne ID im Projekt (GitHub) haben trotzdem jedes seine Liste.</summary>
    [Test]
    procedure FieldsWithoutProjectIdHaveTheirOwnList;
    /// <summary>Die Liste kommt nach dem Wechsel des Issues: Sie öffnet nichts, ist aber gemerkt.</summary>
    [Test]
    procedure LateListOpensNothing;
    /// <summary>Die Liste eines Felds füllt nicht die Auswahl eines anderen.</summary>
    [Test]
    procedure ListFillsOnlyItsField;
    /// <summary>Scheitert das Laden, steht der Grund da, und der nächste Klick versucht es wieder.</summary>
    [Test]
    procedure FailedListNamesTheReason;
    /// <summary>Die Meldung des Trackers geht vor.</summary>
    [Test]
    procedure FailedListShowsTheTrackersWords;
    /// <summary>Eine Ausnahme im Hintergrund und ein Hintergrund, der nichts annimmt, gelten wie ohne Netz.</summary>
    [TestCase('Ausnahme', 'True')]
    [TestCase('nichts gestartet', 'False')]
    procedure BrokenBackgroundIsLikeNoNetwork(ARaises: Boolean);
    /// <summary>Ohne Token wird nichts gefragt, der Grund steht unter der Liste.</summary>
    [Test]
    procedure WithoutTokenNothingIsAsked;
    /// <summary>„Ich“ steht in einer Liste von Personen oben.</summary>
    [Test]
    procedure OwnPersonComesFirst;
    /// <summary>Ist der eigene Anmeldename noch unbekannt, fragt das erste Personenfeld danach und merkt ihn; andere
    /// Felder fragen nicht. Ohne Antwort fehlt nur „Ich“.</summary>
    [Test]
    procedure OwnLoginIsAskedOnce;
    /// <summary>Der Anmeldename kommt mit einem anderen Zugang als dem der Frage: Er wird nicht gemerkt.</summary>
    [Test]
    procedure LoginOfOldAccessIsNotKept;
    /// <summary>Fehlen Werte in der Liste, steht das unter ihr, und das nächste Öffnen liest sie neu.</summary>
    [Test]
    procedure IncompleteListIsNamedAndNotKept;
  end;

  /// <summary>Personensuche beim Tracker.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldPeopleTests = class
  private
    /// <summary>Prüfstand mit dem Issue ATL-1.</summary>
    FBench: TAtlasIssueFieldsBench;
    /// <summary>Personenfeld AFieldId öffnen, bis die Suche dasteht.</summary>
    procedure OpenSearch(const AFieldId: string);
    /// <summary>ALogin ist die Person, die der Tracker als nächste findet.</summary>
    procedure Find(const ALogin: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Werteliste bzw. nach einem Fehler sucht das Personenfeld beim Tracker.</summary>
    [TestCase('leere Liste', 'True')]
    [TestCase('Fehler', 'False')]
    procedure PeopleWithoutListAreSearched(ASucceeds: Boolean);
    /// <summary>Kann der Anbieter keine Personen suchen, bleibt es bei der leeren Liste.</summary>
    [Test]
    procedure WithoutPeopleTheListStaysEmpty;
    /// <summary>Während der Suche lädt die Auswahl, danach stehen die Treffer da.</summary>
    [Test]
    procedure HitsAreShown;
    /// <summary>Treffer bringen die Adresse ihres Bildes mit (#2455).</summary>
    [Test]
    procedure HitsKeepTheirPicture;
    /// <summary>Die Antwort auf eine ältere Suche verfällt; sie wird abgebrochen.</summary>
    [Test]
    procedure OlderAnswerExpires;
    /// <summary>Wer in einer früheren Suche gefunden und angekreuzt wurde, wird mitgeschrieben.</summary>
    [Test]
    procedure EarlierHitsCanBeChosen;
    /// <summary>Niemand gefunden bzw. Suche gescheitert: Grund unter der Liste.</summary>
    [Test]
    procedure NobodyAndFailureAreNamed;
    /// <summary>Leeres Suchfeld: keine Frage, keine Treffer, die laufende Suche verfällt.</summary>
    [Test]
    procedure EmptyTextAsksNothing;
    /// <summary>Nach dem Wechsel des Issues öffnet eine Antwort nichts mehr.</summary>
    [Test]
    procedure AnswerAfterTheIssueChangedIsDropped;
    /// <summary>Ohne offene Personensuche fragt ein Suchtext nichts.</summary>
    [Test]
    procedure SearchNeedsAnOpenPeopleField;
    /// <summary>Nach der Auswahl ist die Suche vorbei: Ihre Antwort öffnet nichts mehr.</summary>
    [Test]
    procedure AnswerEndsTheSearch;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  cIssue = 'ATL-1';
  cOtherIssue = 'ATL-2';

/// <summary>„Werte nicht geladen“ mit dem Text zum Fehler AError.</summary>
function ListProblem(AError: TAtlasCiFetchError): string;
begin
  Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.ChoicesFailed,
    [TAtlasIssueMessages.FetchError(AError, cIssue)]);
end;

{ TAtlasIssueFieldChoiceTests }

procedure TAtlasIssueFieldChoiceTests.Setup;
begin
  FBench := TAtlasIssueFieldsBench.Create;
  FBench.Tracker.Choices := Letters('HNL');
  FBench.Show(cIssue);
end;

procedure TAtlasIssueFieldChoiceTests.TearDown;
begin
  FBench.Free;
  FBench := nil;
end;

procedure TAtlasIssueFieldChoiceTests.InputAndTransitionsOpenAtOnce;
begin
  FBench.Click(cPoints);

  Assert.AreEqual(cPoints, FBench.View.Prompt.FieldId);
  Assert.AreEqual('12', FBench.View.Prompt.Text);
  Assert.AreEqual(Ord(TAtlasIssueFieldEditor.Line), Ord(FBench.View.Prompt.Editor));

  FBench.Click(cState);

  Assert.AreEqual('fertig', FBench.Items);
  Assert.AreEqual(0, FBench.Pending, 'nichts nachgeladen');
end;

procedure TAtlasIssueFieldChoiceTests.LockedFieldStaysClosed;
begin
  FBench.LockedId := cPrio;
  FBench.Show(cIssue);
  FBench.Click(cPrio);

  Assert.AreEqual(0, FBench.View.Prompts);
  Assert.AreEqual(0, FBench.Pending);
  Assert.IsTrue(FBench.Row(cPrio).Locked);
  Assert.AreEqual('Kein Recht an ATL-1', FBench.Row(cPrio).Hint);
end;

procedure TAtlasIssueFieldChoiceTests.CachedFieldStaysClosed;
begin
  FBench.NewWindow;
  FBench.Restart;
  FBench.Select(cIssue);
  FBench.Click(cPoints);

  Assert.AreEqual(0, FBench.View.Prompts);
end;

procedure TAtlasIssueFieldChoiceTests.ListIsLoadedOnce;
begin
  FBench.Tracker.Calls := '';
  FBench.Click(cPrio);

  Assert.IsTrue(FBench.View.Prompt.Loading, 'lädt');

  FBench.RunAll;

  Assert.IsFalse(FBench.View.Prompt.Loading, 'geladen');
  Assert.AreEqual('-,H*,N,L', FBench.Items);
  Assert.AreEqual(2, FBench.View.Prompts, 'aufgefrischt');

  FBench.Show(cOtherIssue);
  FBench.Click(cPrio);

  Assert.IsFalse(FBench.View.Prompt.Loading, 'gemerkt');
  Assert.AreEqual('-,H*,N,L', FBench.Items);
  Assert.AreEqual('Werte prio|lesen ATL-2|', FBench.Tracker.Calls);
end;

procedure TAtlasIssueFieldChoiceTests.RepeatedClickAsksOnce;
begin
  FBench.Click(cPrio);
  FBench.Click(cPrio);

  Assert.AreEqual(1, FBench.Pending);

  FBench.Select(cIssue);
  FBench.Click(cPrio);

  Assert.AreEqual(1, FBench.Pending, 'auch nach „Aktualisieren“');

  FBench.RunAll;

  Assert.AreEqual('-,H*,N,L', FBench.Items);
end;

procedure TAtlasIssueFieldChoiceTests.FieldsWithoutProjectIdHaveTheirOwnList;
begin
  FBench.Click(cLabels);
  FBench.RunAll;
  FBench.Tracker.Choices := Letters('XY');
  FBench.Click(cVersions);

  Assert.IsTrue(FBench.View.Prompt.Loading);

  FBench.RunAll;

  Assert.AreEqual('-*,X,Y', FBench.Items);
end;

procedure TAtlasIssueFieldChoiceTests.LateListOpensNothing;
begin
  FBench.Click(cPrio);
  FBench.Select(cOtherIssue);
  FBench.RunAll;

  Assert.AreEqual(1, FBench.View.Prompts, 'nichts aufgefrischt');

  FBench.Show(cOtherIssue);
  FBench.Click(cPrio);

  Assert.IsFalse(FBench.View.Prompt.Loading, 'gemerkt');
end;

procedure TAtlasIssueFieldChoiceTests.ListFillsOnlyItsField;
begin
  FBench.Click(cPrio);
  FBench.Click(cLabels);
  FBench.RunAt(0);

  Assert.AreEqual(cLabels, FBench.View.Prompt.FieldId);
  Assert.IsTrue(FBench.View.Prompt.Loading);
  Assert.AreEqual(2, FBench.View.Prompts);

  FBench.RunAll;

  Assert.IsFalse(FBench.View.Prompt.Loading);
end;

procedure TAtlasIssueFieldChoiceTests.FailedListNamesTheReason;
begin
  FBench.Tracker.ChoicesResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, 404, '');
  FBench.Click(cPrio);
  FBench.RunAll;

  // „ATL-1 nicht gefunden“ wäre falsch: Es fehlt die Liste, nicht das Issue.
  Assert.AreEqual(ListProblem(TAtlasCiFetchError.Invalid), FBench.View.Prompt.Note);
  Assert.IsFalse(FBench.View.Prompt.Loading);

  FBench.Tracker.ChoicesResult := TAtlasTrackerWriteResult.Ok;
  FBench.Click(cPrio);
  FBench.RunAll;

  Assert.AreEqual('', FBench.View.Prompt.Note);
  Assert.AreEqual('-,H*,N,L', FBench.Items);
end;

procedure TAtlasIssueFieldChoiceTests.FailedListShowsTheTrackersWords;
begin
  FBench.Tracker.ChoicesResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, 'Kein Zutritt');
  FBench.Click(cPrio);
  FBench.RunAll;

  Assert.AreEqual('Werte nicht geladen: Kein Zutritt', FBench.View.Prompt.Note);
end;

procedure TAtlasIssueFieldChoiceTests.BrokenBackgroundIsLikeNoNetwork(ARaises: Boolean);
begin
  if ARaises then
  begin
    FBench.Tracker.RaisesOn := 'Werte';
  end;
  FBench.Refuses := not ARaises;
  FBench.Click(cPrio);
  FBench.RunAll;

  Assert.AreEqual(ListProblem(TAtlasCiFetchError.Network), FBench.View.Prompt.Note);
  Assert.IsFalse(FBench.View.Prompt.Loading);
end;

procedure TAtlasIssueFieldChoiceTests.WithoutTokenNothingIsAsked;
begin
  FBench.WithToken := False;
  FBench.Click(cPrio);

  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual('Werte nicht geladen: Für diesen Tracker ist kein Token hinterlegt.', FBench.View.Prompt.Note);
  Assert.IsFalse(FBench.View.Prompt.Loading);
end;

procedure TAtlasIssueFieldChoiceTests.OwnPersonComesFirst;
begin
  FBench.Me := 'eva';
  FBench.Tracker.Choices := [FBench.Person('ada'), FBench.Person('eva')];
  FBench.Click(cOwner);
  FBench.RunAll;

  Assert.AreEqual('eva,-*,ada', FBench.Items);
  Assert.IsFalse(FBench.View.Prompt.Remote);
end;

procedure TAtlasIssueFieldChoiceTests.OwnLoginIsAskedOnce;
begin
  FBench.Tracker.Choices := [FBench.Person('ada'), FBench.Person('eva')];
  FBench.Click(cWatchers);
  FBench.RunAll;

  Assert.AreEqual('-*,ada,eva', FBench.Items, 'ohne Antwort');

  FBench.LoginAnswer := '{"login":"eva"}';
  FBench.Click(cPrio);
  FBench.RunAll;

  Assert.AreEqual('', FBench.Me, 'kein Personenfeld');

  FBench.Click(cOwner);
  FBench.RunAll;

  Assert.AreEqual('eva', FBench.Me, 'gemerkt');
  Assert.AreEqual('eva,-*,ada', FBench.Items);

  FBench.LoginAnswer := '{"login":"ada"}';
  FBench.Now := FBench.Now + 1;
  FBench.Click(cOwner);
  FBench.RunAll;

  Assert.AreEqual('eva,-*,ada', FBench.Items, 'bekannt: nicht noch einmal');
end;

procedure TAtlasIssueFieldChoiceTests.LoginOfOldAccessIsNotKept;
begin
  FBench.LoginAnswer := '{"login":"eva"}';
  FBench.Tracker.Choices := [FBench.Person('ada'), FBench.Person('eva')];
  FBench.Click(cOwner);
  Inc(FBench.Access);
  FBench.RunAll;

  Assert.AreEqual('', FBench.Me);
end;

procedure TAtlasIssueFieldChoiceTests.IncompleteListIsNamedAndNotKept;
begin
  FBench.Tracker.ChoicesResult.Message := 'Nicht alle';
  FBench.Click(cPrio);
  FBench.RunAll;

  Assert.AreEqual('-,H*,N,L', FBench.Items);
  Assert.AreEqual('Nicht alle', FBench.View.Prompt.Note);

  FBench.Tracker.ChoicesResult.Message := '';
  FBench.Click(cPrio);

  Assert.IsTrue(FBench.View.Prompt.Loading, 'liest neu');

  FBench.RunAll;

  Assert.AreEqual('', FBench.View.Prompt.Note);
end;

{ TAtlasIssueFieldPeopleTests }

procedure TAtlasIssueFieldPeopleTests.Setup;
begin
  FBench := TAtlasIssueFieldsBench.Create;
  FBench.Show(cIssue);
end;

procedure TAtlasIssueFieldPeopleTests.TearDown;
begin
  FBench.Free;
  FBench := nil;
end;

procedure TAtlasIssueFieldPeopleTests.OpenSearch(const AFieldId: string);
begin
  FBench.Click(AFieldId);
  FBench.RunAll;
end;

procedure TAtlasIssueFieldPeopleTests.Find(const ALogin: string);
begin
  FBench.Tracker.People := [TAtlasTrackerUser.Create(ALogin, ALogin)];
end;

procedure TAtlasIssueFieldPeopleTests.PeopleWithoutListAreSearched(ASucceeds: Boolean);
begin
  if not ASucceeds then
  begin
    FBench.Tracker.ChoicesResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, 'Nein');
  end;
  FBench.Me := 'eva';
  OpenSearch(cOwner);

  Assert.IsTrue(FBench.View.Prompt.Remote);
  Assert.IsFalse(FBench.View.Prompt.Loading);
  Assert.AreEqual('eva,-*', FBench.Items);
  Assert.AreNotEqual('', FBench.View.Prompt.SearchHint);
end;

procedure TAtlasIssueFieldPeopleTests.WithoutPeopleTheListStaysEmpty;
begin
  FBench.WithPeople := False;
  OpenSearch(cOwner);

  Assert.IsFalse(FBench.View.Prompt.Remote);
  Assert.IsFalse(FBench.View.Prompt.Loading);
end;

procedure TAtlasIssueFieldPeopleTests.HitsAreShown;
begin
  OpenSearch(cOwner);
  Find('ada');
  FBench.Search('ad');

  Assert.IsTrue(FBench.View.Prompt.Loading);

  FBench.RunAll;

  Assert.IsFalse(FBench.View.Prompt.Loading);
  Assert.AreEqual('-*,ada', FBench.Items);
  Assert.Contains(FBench.Tracker.Calls, '|suchen ad|');
end;

procedure TAtlasIssueFieldPeopleTests.HitsKeepTheirPicture;
const
  cPicture = 'https://beispiel.youtrack.cloud/hub/api/rest/avatar/1';
begin
  OpenSearch(cOwner);
  Find('ada');
  FBench.Tracker.People[0].Avatar := cPicture;
  FBench.Search('ad');
  FBench.RunAll;

  Assert.AreEqual('ada', FBench.View.Prompt.Items[1].Person.Login);
  Assert.AreEqual(cPicture, FBench.View.Prompt.Items[1].Person.Avatar);
end;

procedure TAtlasIssueFieldPeopleTests.OlderAnswerExpires;
begin
  OpenSearch(cOwner);
  FBench.Cancels := 0;
  FBench.Search('a');
  FBench.Search('b');

  Assert.AreEqual(1, FBench.Cancels, 'abgebrochen');

  Find('bob');
  FBench.RunAt(1);
  Find('ada');
  FBench.RunAt(0);

  Assert.AreEqual('-*,bob', FBench.Items);
  Assert.IsFalse(FBench.View.Prompt.Loading);

  FBench.Search('a');
  FBench.Search('b');
  FBench.RunAt(0);

  Assert.IsTrue(FBench.View.Prompt.Loading, 'die neuere läuft noch');
end;

procedure TAtlasIssueFieldPeopleTests.EarlierHitsCanBeChosen;
begin
  OpenSearch(cWatchers);
  Find('ada');
  FBench.Search('a');
  FBench.RunAll;
  Find('bob');
  FBench.Search('b');
  FBench.RunAll;

  Assert.AreEqual('-*,bob', FBench.Items);

  FBench.Choose(cWatchers, 'ada,bob');
  FBench.RunAll;

  Assert.Contains(FBench.Tracker.Calls, '|schreiben ATL-1 watchers=@ada@bob|');
end;

procedure TAtlasIssueFieldPeopleTests.NobodyAndFailureAreNamed;
begin
  OpenSearch(cOwner);
  FBench.Search('x');
  FBench.RunAll;

  Assert.AreEqual(TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoPerson), FBench.View.Prompt.Note);

  FBench.Tracker.PeopleError := TAtlasCiFetchError.Timeout;
  FBench.Search('xy');
  FBench.RunAll;

  Assert.AreEqual(TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Timeout, cIssue), FBench.View.Prompt.Note);
  Assert.IsFalse(FBench.View.Prompt.Loading);
end;

procedure TAtlasIssueFieldPeopleTests.EmptyTextAsksNothing;
begin
  OpenSearch(cOwner);
  Find('ada');
  FBench.Search('a');
  FBench.Search(' ');

  Assert.AreEqual(1, FBench.Pending, 'nur die erste');
  Assert.IsFalse(FBench.View.Prompt.Loading);

  FBench.RunAll;

  Assert.AreEqual('-*', FBench.Items);
end;

procedure TAtlasIssueFieldPeopleTests.AnswerAfterTheIssueChangedIsDropped;
var
  mPrompts: Integer;
begin
  OpenSearch(cOwner);
  Find('ada');
  FBench.Search('a');
  FBench.Select(cOtherIssue);
  mPrompts := FBench.View.Prompts;
  FBench.RunAll;

  Assert.AreEqual(mPrompts, FBench.View.Prompts);
end;

procedure TAtlasIssueFieldPeopleTests.SearchNeedsAnOpenPeopleField;
begin
  FBench.Search('a');
  FBench.Click(cPoints);
  FBench.Search('a');

  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueFieldPeopleTests.AnswerEndsTheSearch;
var
  mPrompts: Integer;
begin
  OpenSearch(cWatchers);
  Find('ada');
  FBench.Search('a');
  FBench.RunAll;
  FBench.Search('ad');
  FBench.Choose(cWatchers, 'ada');
  mPrompts := FBench.View.Prompts;
  FBench.RunAll;

  Assert.AreEqual(mPrompts, FBench.View.Prompts);
  Assert.Contains(FBench.Tracker.Calls, '|schreiben ATL-1 watchers=@ada|');

  OpenSearch(cWatchers);
  FBench.Search('b');
  FBench.Cancels := 0;
  FBench.Choose(cWatchers, 'ada');

  Assert.AreEqual(1, FBench.Cancels, 'auch ohne Änderung abgebrochen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldChoiceTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldPeopleTests);

end.
