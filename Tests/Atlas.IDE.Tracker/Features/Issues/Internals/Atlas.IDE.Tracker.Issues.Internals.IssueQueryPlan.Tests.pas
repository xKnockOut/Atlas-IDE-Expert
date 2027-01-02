unit Atlas.IDE.Tracker.Issues.Internals.IssueQueryPlan.Tests;

// Abfragen für eigene Kacheln (#3807) ohne IDE und Netz: Auswahl der Verbindungen und Abfragen, Ziel einer Anfrage,
// Ergebnis und Fehlertext zur Antwort des Trackers.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueryPlan;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueQueryPlanTests = class
  private
    FSaved: TAtlasLanguage;
    /// <summary>Verbindungen „Firma“ (YouTrack), „Zweitname“ (derselbe Server) und „Privat“ (GitHub); Abfragen mit und
    /// ohne Verbindung; Tracker des Projekts: Projekt ATL der Firma.</summary>
    FBook: TAtlasIssueQueryBook;
    /// <summary>Namen der Abfragen für die Verbindung AConnection.</summary>
    function NamesFor(const AConnection: string): string;
    /// <summary>Ziel der Abfrage AName über AConnection als "Anbieter Server Projekt|Abfrage"; bei einer Lücke deren
    /// Fehlertext.</summary>
    function TargetFor(const AConnection, AName: string): string;
    /// <summary>Kennzeichen des Ziels der Abfrage AName über AConnection.</summary>
    function MarkOf(const AConnection, AName: string): string;
    /// <summary>Antwort AStatus mit AText auf eine Anfrage an YouTrack, als "Ausgang: Fehlertext".</summary>
    function AnswerOf(AStatus: Integer; const AText: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ConnectionsWithProviderCaption;
    [Test]
    procedure QueriesOfAConnection;
    /// <summary>Jede Abfrage der Auswahl lässt sich so, wie sie ist, wieder anfragen.</summary>
    [Test]
    procedure QueriesNameTheirConnection;
    /// <summary>Ohne Verbindung gilt der Tracker des Delphi-Projekts wie in „Meine Issues“.</summary>
    [Test]
    procedure ProjectTrackerWithoutConnection;
    /// <summary>Mit Verbindung zählt das Delphi-Projekt nicht, nur das Tracker-Projekt der Abfrage.</summary>
    [Test]
    procedure ConnectionIgnoresDelphiProject;
    /// <summary>Kachel ohne Verbindung (z. B. aus der .atlas), Abfrage gehört zu einem anderen Tracker.</summary>
    [Test]
    procedure QueryOfAnotherTrackerBringsItsConnection;
    [Test]
    procedure GapsNameTheReason;
    [Test]
    procedure GapsGiveAnOutcome;
    /// <summary>Gelöschte Abfrage: Das Ziel ist trotzdem bekannt, alte Treffer lassen sich noch öffnen.</summary>
    [Test]
    procedure MissingQueryKeepsTheTarget;
    /// <summary>Kennzeichen des Ziels: anders bei anderem Text, Projekt, Server oder anderer Zuordnung des
    /// Delphi-Projekts, sonst gleich.</summary>
    [Test]
    procedure FingerprintFollowsTheTarget;
    /// <summary>Anzeigename und Status-Einstellungen der Verbindung ändern keine Treffer.</summary>
    [Test]
    procedure FingerprintIgnoresTheRest;
    /// <summary>Eine Lücke hat ihr eigenes Kennzeichen: Ist sie behoben, wird gleich gefragt.</summary>
    [Test]
    procedure FingerprintOfAGap;
    /// <summary>Das Kennzeichen landet in einer Datei: weder Adresse noch Abfrage noch ein Zugang im Klartext.
    /// </summary>
    [Test]
    procedure FingerprintTellsNothing;
    /// <summary>Kennung und Ziel stehen fest, die Abfrage weiß nur der Tracker.</summary>
    [Test]
    procedure SavedSearchKnowsItsTarget;
    [Test]
    procedure SavedSearchWithoutIdIsNotFound;
    [Test]
    procedure FingerprintFollowsTheSavedSearch;
    [Test]
    procedure SavedSearchesNameTheirOwner;
    /// <summary>Warum der Tracker seine gespeicherten Suchen nicht nennt.</summary>
    [Test]
    procedure FailureWhileReadingSavedSearches;
    [Test]
    procedure HitsUpToMaxItems;
    [Test]
    procedure MoreHitsThanCounted;
    [Test]
    procedure EmptyAnswerIsLoaded;
    [Test]
    procedure ErrorsWithReasonAndStatus;
    [Test]
    procedure ErrorsInGerman;
    [Test]
    procedure NoAnswerAndNoToken;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.QueryTest,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Tracker.Issues.Contract;

/// <summary>Benannte Abfrage AName über AConnection.</summary>
function Ref(const AConnection, AName: string): TAtlasIssueQueryRef;
begin
  Result := Default(TAtlasIssueQueryRef);
  Result.Name := AName;
  Result.Connection := AConnection;
end;

/// <summary>Gespeicherte Suche AId über die Verbindung „Firma“; sie heißt wie eine benannte Abfrage.</summary>
function SavedRef(const AId: string): TAtlasIssueQueryRef;
begin
  Result := Ref('Firma', 'Bugs 2.6');
  Result.Kind := TAtlasIssueQueryKind.Saved;
  Result.Id := AId;
end;

/// <summary>Name von AOutcome.</summary>
function OutcomeName(AOutcome: TAtlasIssueQueryOutcome): string;
begin
  Result := GetEnumName(TypeInfo(TAtlasIssueQueryOutcome), Ord(AOutcome));
end;

/// <summary>Antwort von YouTrack mit ACount Issues.</summary>
function IssuesJson(ACount: Integer): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mParts := nil;
  for mIndex := 1 to ACount do
  begin
    mParts := mParts + ['{"idReadable": "ATL-' + IntToStr(mIndex) + '", "summary": "Titel ' + IntToStr(mIndex) + '"}'];
  end;
  Result := '[' + string.Join(', ', mParts) + ']';
end;

/// <summary>Auswertung der Antwort AStatus mit AText von YouTrack.</summary>
function Evaluated(AAnswered: Boolean; AStatus: Integer; const AText: string): TAtlasTrackerQueryTestResult;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  Result := TAtlasTrackerQueryTest.Evaluate(mProvider, YouTrackTarget, AAnswered, AStatus, AText);
end;

{ TAtlasIssueQueryPlanTests }

procedure TAtlasIssueQueryPlanTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
  FBook := Default(TAtlasIssueQueryBook);
  FBook.Connections := TArray<TAtlasTrackerConnection>.Create(
    TAtlasTrackerConnection.Create('Firma', 'youtrack', 'https://yt.local'),
    TAtlasTrackerConnection.Create('Zweitname', 'youtrack', 'https://yt.local/'),
    TAtlasTrackerConnection.Create('Privat', 'github', 'https://github.com'));
  FBook.Queries := TArray<TAtlasTrackerQuery>.Create(
    TAtlasTrackerQuery.Create('Offen', '#Unresolved', '', ''),
    TAtlasTrackerQuery.Create('Bugs 2.6', 'Type: Bug', 'Firma', ''),
    TAtlasTrackerQuery.Create('Lager', 'Type: Task', 'Firma', 'LAG'),
    TAtlasTrackerQuery.Create('Pakete', 'label:bug', 'Privat', 'beispiel/atlas'));
  FBook.ProjectTarget := TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', 'assignee: me');
  FBook.ProjectConnection := 'Firma';
end;

procedure TAtlasIssueQueryPlanTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
  FBook := Default(TAtlasIssueQueryBook);
end;

function TAtlasIssueQueryPlanTests.NamesFor(const AConnection: string): string;
var
  mRef: TAtlasIssueQueryRef;
begin
  Result := '';
  for mRef in TAtlasIssueQueryPlan.Queries(FBook, AConnection) do
  begin
    Result := Result + mRef.Name + ';';
  end;
end;

function TAtlasIssueQueryPlanTests.TargetFor(const AConnection, AName: string): string;
var
  mRoute: TAtlasIssueQueryRoute;
begin
  mRoute := TAtlasIssueQueryPlan.RouteOf(FBook, Ref(AConnection, AName));
  Result := TAtlasIssueQueryPlan.GapResult(mRoute).ErrorText;
  if mRoute.Gap = TAtlasIssueQueryGap.None then
  begin
    Result := mRoute.Target.Provider + ' ' + mRoute.Target.Server + ' ' + mRoute.Target.Project + '|' +
      mRoute.Target.Query;
  end;
end;

function TAtlasIssueQueryPlanTests.MarkOf(const AConnection, AName: string): string;
begin
  Result := TAtlasIssueQueryPlan.FingerprintOf(TAtlasIssueQueryPlan.RouteOf(FBook, Ref(AConnection, AName)));
end;

function TAtlasIssueQueryPlanTests.AnswerOf(AStatus: Integer; const AText: string): string;
var
  mResult: TAtlasIssueQueryResult;
begin
  mResult := TAtlasIssueQueryPlan.ResultOf(Evaluated(True, AStatus, AText), 5);
  Assert.AreEqual(0, Integer(Length(mResult.Items)));
  Result := OutcomeName(mResult.Outcome) + ': ' + mResult.ErrorText;
end;

procedure TAtlasIssueQueryPlanTests.ConnectionsWithProviderCaption;
var
  mConnections: TArray<TAtlasIssueQueryConnection>;
begin
  mConnections := TAtlasIssueQueryPlan.Connections(FBook,
    function(AProvider: string): string
    begin
      Result := '';
      if AProvider = 'youtrack' then
      begin
        Result := 'YouTrack';
      end;
    end);
  Assert.AreEqual(3, Integer(Length(mConnections)));
  Assert.AreEqual('Firma', mConnections[0].Name);
  Assert.AreEqual('YouTrack', mConnections[0].Provider);
  Assert.AreEqual('Privat', mConnections[2].Name);
  Assert.AreEqual('github', mConnections[2].Provider, 'unbekannter Anbieter mit seinem Namen aus den Einstellungen');
end;

procedure TAtlasIssueQueryPlanTests.QueriesOfAConnection;
begin
  Assert.AreEqual('Offen;Bugs 2.6;Lager;Pakete;', NamesFor(''));
  Assert.AreEqual('Offen;Bugs 2.6;Lager;', NamesFor('firma'));
  Assert.AreEqual('Offen;Bugs 2.6;Lager;', NamesFor('Zweitname'), 'derselbe Server');
  Assert.AreEqual('Offen;Pakete;', NamesFor('Privat'));
  Assert.AreEqual('Offen;', NamesFor('Gelöscht'));
end;

procedure TAtlasIssueQueryPlanTests.QueriesNameTheirConnection;
var
  mRefs: TArray<TAtlasIssueQueryRef>;
begin
  mRefs := TAtlasIssueQueryPlan.Queries(FBook, '');
  Assert.AreEqual('', mRefs[0].Connection);
  Assert.AreEqual('Firma', mRefs[1].Connection);
  Assert.AreEqual(Ord(TAtlasIssueQueryKind.Named), Ord(mRefs[1].Kind));
  Assert.AreEqual('', mRefs[1].Id);
  mRefs := TAtlasIssueQueryPlan.Queries(FBook, 'Zweitname');
  Assert.AreEqual('Zweitname', mRefs[0].Connection);
  Assert.AreEqual('Zweitname', mRefs[1].Connection);
end;

procedure TAtlasIssueQueryPlanTests.ProjectTrackerWithoutConnection;
begin
  Assert.AreEqual('youtrack https://yt.local ATL|#Unresolved', TargetFor('', 'Offen'));
  Assert.AreEqual('youtrack https://yt.local ATL|Type: Bug', TargetFor('', 'bugs 2.6'));
  // Der Tracker der .atlas hat keinen Namen; der Server entscheidet.
  FBook.ProjectConnection := '';
  Assert.AreEqual('youtrack https://yt.local ATL|Type: Bug', TargetFor('', 'Bugs 2.6'));
end;

procedure TAtlasIssueQueryPlanTests.ConnectionIgnoresDelphiProject;
begin
  Assert.AreEqual('youtrack https://yt.local |#Unresolved', TargetFor('Firma', 'Offen'));
  Assert.AreEqual('youtrack https://yt.local LAG|Type: Task', TargetFor('FIRMA', 'Lager'));
  Assert.AreEqual('github https://github.com beispiel/atlas|label:bug', TargetFor('Privat', 'Pakete'));
  FBook.ProjectTarget := Default(TAtlasTrackerTarget);
  Assert.AreEqual('youtrack https://yt.local |#Unresolved', TargetFor('Firma', 'Offen'));
end;

procedure TAtlasIssueQueryPlanTests.QueryOfAnotherTrackerBringsItsConnection;
begin
  Assert.AreEqual('github https://github.com beispiel/atlas|label:bug', TargetFor('', 'Pakete'));
  // Anderes Tracker-Projekt auf demselben Server.
  Assert.AreEqual('youtrack https://yt.local LAG|Type: Task', TargetFor('', 'Lager'));
  FBook.Queries[0].Project := 'LAG';
  Assert.AreEqual('youtrack https://yt.local LAG|#Unresolved', TargetFor('', 'Offen'));
end;

procedure TAtlasIssueQueryPlanTests.GapsNameTheReason;
begin
  Assert.AreEqual('the query “Weg” does not exist any more.', TargetFor('Firma', 'Weg'));
  Assert.AreEqual('the connection “Gelöscht” is not set up.', TargetFor('Gelöscht', 'Offen'));
  // Bei GitHub sucht eine Abfrage nur in einem Repository.
  Assert.AreEqual('the query “Offen” needs a tracker project; GitHub searches in one repository.',
    TargetFor('Privat', 'Offen'));
  FBook.ProjectTarget := Default(TAtlasTrackerTarget);
  Assert.AreEqual('no issue tracker is set up for the current project.', TargetFor('', 'Offen'));
  FBook.Connections := nil;
  Assert.AreEqual('the connection “Firma” is not set up.', TargetFor('', 'Bugs 2.6'));
end;

procedure TAtlasIssueQueryPlanTests.GapsGiveAnOutcome;
const
  cOutcomes: array[TAtlasIssueQueryGap] of string = ('Loaded', 'NotConfigured', 'NotConfigured', 'NotConfigured',
    'NotFound', 'NotFound');
var
  mRoute: TAtlasIssueQueryRoute;
  mGap: TAtlasIssueQueryGap;
  mResult: TAtlasIssueQueryResult;
begin
  mRoute := Default(TAtlasIssueQueryRoute);
  for mGap := Low(TAtlasIssueQueryGap) to High(TAtlasIssueQueryGap) do
  begin
    mRoute.Gap := mGap;
    mResult := TAtlasIssueQueryPlan.GapResult(mRoute);
    Assert.AreEqual(cOutcomes[mGap], OutcomeName(mResult.Outcome));
    Assert.AreEqual(mGap = TAtlasIssueQueryGap.None, mResult.ErrorText = '');
  end;
end;

procedure TAtlasIssueQueryPlanTests.MissingQueryKeepsTheTarget;
var
  mRoute: TAtlasIssueQueryRoute;
begin
  mRoute := TAtlasIssueQueryPlan.RouteOf(FBook, Ref('', 'Weg'));
  Assert.AreEqual('ATL', mRoute.Target.Project);
  Assert.AreEqual('', mRoute.Target.Query, 'nicht die in „Meine Issues“ gewählte Abfrage');
  mRoute := TAtlasIssueQueryPlan.RouteOf(FBook, Ref('Zweitname', 'Weg'));
  Assert.AreEqual('https://yt.local', mRoute.Target.Url);
end;

procedure TAtlasIssueQueryPlanTests.FingerprintFollowsTheTarget;
var
  mBugs, mOpen: string;
begin
  mBugs := MarkOf('Firma', 'Bugs 2.6');
  mOpen := MarkOf('', 'Offen');
  Assert.AreNotEqual('', mBugs);
  Assert.AreEqual(mBugs, MarkOf('Firma', 'Bugs 2.6'), 'unverändert');
  FBook.Queries[1].Query := 'Type: Bug #Unresolved';
  Assert.AreNotEqual(mBugs, MarkOf('Firma', 'Bugs 2.6'), 'Text');
  FBook.Queries[1].Query := 'Type: Bug';
  Assert.AreEqual(mBugs, MarkOf('Firma', 'Bugs 2.6'), 'zurückgenommen');
  FBook.Queries[1].Project := 'LAG';
  Assert.AreNotEqual(mBugs, MarkOf('Firma', 'Bugs 2.6'), 'Tracker-Projekt');
  FBook.Queries[1].Project := '';
  FBook.Connections[0].Url := 'https://andere.local';
  Assert.AreNotEqual(mBugs, MarkOf('Firma', 'Bugs 2.6'), 'Server');
  Assert.AreEqual(mOpen, MarkOf('', 'Offen'), 'Tracker des Projekts bleibt');
  FBook.ProjectTarget.Project := 'WEB';
  Assert.AreNotEqual(mOpen, MarkOf('', 'Offen'), 'Zuordnung des Delphi-Projekts');
end;

procedure TAtlasIssueQueryPlanTests.FingerprintIgnoresTheRest;
var
  mBugs: string;
begin
  mBugs := MarkOf('Firma', 'Bugs 2.6');
  FBook.Connections[0].Language := 'de';
  FBook.Connections[0].StartState := 'In Arbeit';
  FBook.ProjectTarget.Project := 'WEB';
  Assert.AreEqual(mBugs, MarkOf('Firma', 'Bugs 2.6'));
end;

procedure TAtlasIssueQueryPlanTests.FingerprintOfAGap;
var
  mGone: string;
begin
  mGone := MarkOf('Firma', 'Weg');
  Assert.AreNotEqual('', mGone);
  Assert.AreEqual(mGone, MarkOf('Firma', 'Weg'));
  Assert.AreNotEqual(mGone, MarkOf('Fort', 'Offen'), 'andere Lücke');
  FBook.Queries[0].Name := 'Weg';
  Assert.AreNotEqual(mGone, MarkOf('Firma', 'Weg'), 'wieder da');
end;

procedure TAtlasIssueQueryPlanTests.FingerprintTellsNothing;
var
  mMark: string;
begin
  FBook.Connections[0].Url := 'https://yt.local/youtrack?token=geheim';
  mMark := MarkOf('Firma', 'Bugs 2.6');
  Assert.DoesNotContain(mMark, 'yt.local');
  Assert.DoesNotContain(mMark, 'Bug');
  FBook.Connections[0].Url := 'https://yt.local/youtrack?token=anders';
  Assert.AreEqual(mMark, MarkOf('Firma', 'Bugs 2.6'), 'Parameter der Adresse gehen nicht ein');
  FBook.Connections[0].Url := 'https://max:geheim@yt.local';
  mMark := MarkOf('Firma', 'Bugs 2.6');
  FBook.Connections[0].Url := 'https://max:anders@yt.local';
  Assert.AreEqual(mMark, MarkOf('Firma', 'Bugs 2.6'), 'ein Zugang in der Adresse geht nicht ein');
end;

procedure TAtlasIssueQueryPlanTests.SavedSearchKnowsItsTarget;
var
  mRoute: TAtlasIssueQueryRoute;
begin
  mRoute := TAtlasIssueQueryPlan.RouteOf(FBook, SavedRef('9-1'));
  Assert.IsTrue(mRoute.Gap = TAtlasIssueQueryGap.None);
  Assert.AreEqual('9-1', mRoute.SavedId);
  Assert.AreEqual('https://yt.local', mRoute.Target.Url);
  Assert.AreEqual('', mRoute.Target.Query, 'nicht die der benannten Abfrage gleichen Namens');
  mRoute := TAtlasIssueQueryPlan.RouteOf(FBook, Ref('Firma', 'Bugs 2.6'));
  Assert.AreEqual('', mRoute.SavedId, 'benannte Abfrage');
end;

procedure TAtlasIssueQueryPlanTests.FingerprintFollowsTheSavedSearch;
var
  mMark: string;
  mRenamed: TAtlasIssueQueryRef;
begin
  mMark := TAtlasIssueQueryPlan.FingerprintOf(TAtlasIssueQueryPlan.RouteOf(FBook, SavedRef('9-1')));
  Assert.AreNotEqual(mMark, TAtlasIssueQueryPlan.FingerprintOf(TAtlasIssueQueryPlan.RouteOf(FBook, SavedRef('9-2'))));
  mRenamed := SavedRef('9-1');
  mRenamed.Name := 'Fehler 2.6';
  Assert.AreEqual(mMark, TAtlasIssueQueryPlan.FingerprintOf(TAtlasIssueQueryPlan.RouteOf(FBook, mRenamed)),
    'ein neuer Name ist dieselbe Suche');
end;

procedure TAtlasIssueQueryPlanTests.SavedSearchesNameTheirOwner;
var
  mRefs: TArray<TAtlasIssueQueryRef>;
begin
  mRefs := TAtlasIssueQueryPlan.SavedRefs(TArray<TAtlasSavedQuery>.Create(
    TAtlasSavedQuery.Create('9-1', 'Bugs 2.6', 'Type: Bug', 'max', True),
    TAtlasSavedQuery.Create('9-2', 'Team', 'Type: Task', 'anna', False)), 'Firma');
  Assert.AreEqual(2, Integer(Length(mRefs)));
  Assert.IsTrue(mRefs[0].Kind = TAtlasIssueQueryKind.Saved);
  Assert.AreEqual('9-1', mRefs[0].Id);
  Assert.AreEqual('Bugs 2.6', mRefs[0].Name);
  Assert.AreEqual('Firma', mRefs[0].Connection);
  Assert.AreEqual('mine', mRefs[0].Owner);
  Assert.AreEqual('anna', mRefs[1].Owner);
  Assert.AreEqual(0, Integer(Length(TAtlasIssueQueryPlan.SavedRefs(nil, 'Firma'))));
end;

procedure TAtlasIssueQueryPlanTests.FailureWhileReadingSavedSearches;
var
  mResult: TAtlasIssueQueryResult;
begin
  mResult := TAtlasIssueQueryPlan.SavedFailure(TAtlasCiFetchError.Unauthorized);
  Assert.AreEqual('Unauthorized the tracker rejects the token.', OutcomeName(mResult.Outcome) + ' ' + mResult.ErrorText);
  mResult := TAtlasIssueQueryPlan.SavedFailure(TAtlasCiFetchError.Timeout);
  Assert.AreEqual('Failed', OutcomeName(mResult.Outcome));
  Assert.IsTrue(mResult.ErrorText.StartsWith('the tracker cannot be reached'), mResult.ErrorText);
  mResult := TAtlasIssueQueryPlan.SavedFailure(TAtlasCiFetchError.Server);
  Assert.AreEqual('Failed the tracker does not list its saved searches.',
    OutcomeName(mResult.Outcome) + ' ' + mResult.ErrorText);
end;

procedure TAtlasIssueQueryPlanTests.SavedSearchWithoutIdIsNotFound;
var
  mRoute: TAtlasIssueQueryRoute;
  mResult: TAtlasIssueQueryResult;
begin
  mRoute := TAtlasIssueQueryPlan.RouteOf(FBook, SavedRef(''));
  mResult := TAtlasIssueQueryPlan.GapResult(mRoute);
  Assert.AreEqual('NotFound', OutcomeName(mResult.Outcome));
  Assert.AreEqual('the saved search “Bugs 2.6” does not exist any more.', mResult.ErrorText);
  Assert.AreEqual('https://yt.local', mRoute.Target.Url);
end;

procedure TAtlasIssueQueryPlanTests.HitsUpToMaxItems;
var
  mAnswer: TAtlasTrackerQueryTestResult;
  mResult: TAtlasIssueQueryResult;
begin
  mAnswer := Evaluated(True, 200, Fixture('YouTrack', 'issues.json'));
  mResult := TAtlasIssueQueryPlan.ResultOf(mAnswer, 1);
  Assert.AreEqual('Loaded', OutcomeName(mResult.Outcome));
  Assert.AreEqual(2, mResult.Total);
  Assert.IsFalse(mResult.More);
  Assert.AreEqual(1, Integer(Length(mResult.Items)));
  Assert.AreEqual('ATL-123', mResult.Items[0].Key);
  Assert.AreEqual(mAnswer.Issues[0].Title, mResult.Items[0].Title);
  Assert.AreEqual(mAnswer.Issues[0].State, mResult.Items[0].State);
  Assert.IsTrue(mResult.Items[0].State <> '');
  Assert.AreEqual('', mResult.ErrorText);
  Assert.AreEqual(2, Integer(Length(TAtlasIssueQueryPlan.ResultOf(mAnswer, 5).Items)));
  Assert.AreEqual(0, Integer(Length(TAtlasIssueQueryPlan.ResultOf(mAnswer, -1).Items)));
end;

procedure TAtlasIssueQueryPlanTests.MoreHitsThanCounted;
var
  mResult: TAtlasIssueQueryResult;
begin
  mResult := TAtlasIssueQueryPlan.ResultOf(Evaluated(True, 200, IssuesJson(51)), 20);
  Assert.AreEqual(50, mResult.Total);
  Assert.IsTrue(mResult.More);
  Assert.AreEqual(20, Integer(Length(mResult.Items)));
  mResult := TAtlasIssueQueryPlan.ResultOf(Evaluated(True, 200, IssuesJson(50)), 20);
  Assert.AreEqual(50, mResult.Total);
  Assert.IsFalse(mResult.More);
end;

procedure TAtlasIssueQueryPlanTests.EmptyAnswerIsLoaded;
begin
  Assert.AreEqual('Loaded: ', AnswerOf(200, '[]'));
end;

procedure TAtlasIssueQueryPlanTests.ErrorsWithReasonAndStatus;
begin
  Assert.AreEqual('Unauthorized: the tracker rejects the token (HTTP 401).', AnswerOf(401, ''));
  Assert.AreEqual('Unauthorized: the tracker rejects the token (HTTP 403).', AnswerOf(403, ''));
  Assert.AreEqual('Failed: the rate limit of the tracker is reached; try again in a few minutes (HTTP 403).',
    AnswerOf(403, '{"message":"API rate limit exceeded"}'));
  Assert.AreEqual('Failed: the rate limit of the tracker is reached; try again in a few minutes (HTTP 429).',
    AnswerOf(429, ''));
  Assert.AreEqual('NotFound: the tracker does not know the project (HTTP 404).', AnswerOf(404, ''));
  Assert.AreEqual('Failed: the tracker rejects the query (HTTP 400): Die Abfrage enthält einen Fehler: Unbekannter ' +
    'Wert „mee“ für das Feld assignee.', AnswerOf(400, Fixture('YouTrack', 'query-400.json')));
  Assert.AreEqual('Failed: the tracker rejects the query (HTTP 400).', AnswerOf(400, ''));
  Assert.AreEqual('Failed: the tracker reports an error (HTTP 500).', AnswerOf(500, '{}'));
  Assert.AreEqual('Failed: the tracker''s answer is not a list of issues (HTTP 200).',
    AnswerOf(200, Fixture('YouTrack', 'login-page.html')));
end;

procedure TAtlasIssueQueryPlanTests.ErrorsInGerman;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('die Abfrage „Weg“ gibt es nicht mehr.', TargetFor('Firma', 'Weg'));
  Assert.AreEqual('Unauthorized: der Tracker lehnt das Token ab (HTTP 401).', AnswerOf(401, ''));
end;

procedure TAtlasIssueQueryPlanTests.NoAnswerAndNoToken;
var
  mResult: TAtlasIssueQueryResult;
begin
  mResult := TAtlasIssueQueryPlan.ResultOf(Evaluated(False, 0, ''), 5);
  Assert.AreEqual('Failed', OutcomeName(mResult.Outcome));
  Assert.AreEqual('the tracker cannot be reached (no network or no answer within 5 s).', mResult.ErrorText);
  mResult := TAtlasIssueQueryPlan.ResultOf(
    TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.NoToken, ''), 5);
  Assert.AreEqual('Unauthorized', OutcomeName(mResult.Outcome));
  Assert.AreEqual('no token is stored for the tracker.', mResult.ErrorText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueQueryPlanTests);

end.
