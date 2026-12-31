/// <summary>Tests der Entwicklung eines YouTrack-Issues (#2456) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackDevelopment.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Verknüpfte Änderungen und Pull Requests: Abfragen, Lesen, Zusammenführen und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackDevelopmentTests = class
  private
    FTransport: TFakeTransport;
    FTransportRef: IAtlasCiTransport;
    FDevelopment: TAtlasTrackerDevelopment;
    FError: TAtlasCiFetchError;
    /// <summary>Antwort auf …/vcsChanges mit allen Feldern.</summary>
    procedure AnswerChanges(AStatus: Integer; const AText: string);
    /// <summary>Antwort auf die Zustandswechsel der Pull Requests.</summary>
    procedure AnswerPullChanges(AStatus: Integer; const AText: string);
    /// <summary>Ab der Abfrage ACount + 1 bricht das Netz ab.</summary>
    procedure BreakAfter(ACount: Integer);
    /// <summary>Liest eine Änderung, während die Zustandswechsel mit AStatus und AText antworten; AFailed: Die Pull
    /// Requests gelten als unvollständig.</summary>
    procedure KeepsChanges(AStatus: Integer; const AText: string; AFailed: Boolean);
    /// <summary>Liest die Entwicklung von ATL-123 nach FDevelopment und FError.</summary>
    function Load(ATimeoutMs: Integer = 5000): Boolean;
    /// <summary>Anzahl der Abfragen, deren Adresse APart enthält.</summary>
    function CallsOf(const APart: string): Integer;
    /// <summary>Zustand des einzigen Pull Requests, wenn die Antwort AState (JSON) als „state“ liefert.</summary>
    function StateFrom(const AState: string): TAtlasTrackerPullState;
    /// <summary>Antwortet …/vcsChanges mit AStatus, scheitert das Lesen nach einer Abfrage mit AError.</summary>
    procedure FailsOnce(AStatus: Integer; AError: TAtlasCiFetchError);
  public
    /// <summary>Neuer Transport ohne Antworten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Transport und Ergebnis leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Adresse mit Feldern und Obergrenze; keine bei ungültiger Kennung oder ohne Server.</summary>
    [Test]
    procedure UrlNamesFields;
    /// <summary>Pull Requests und Änderungen landen getrennt; ohne Art ist es eine Änderung.</summary>
    [Test]
    procedure SplitsByType;
    /// <summary>Titel, Kennung, Autor, Nummer aus der Adresse, Branch und Zeit eines Pull Requests.</summary>
    [Test]
    procedure ReadsPull;
    /// <summary>Ohne Titel die erste Zeile der Beschreibung.</summary>
    [Test]
    procedure TitleFallsBackToText;
    /// <summary>Ein Pull Request ohne Titel, Kennung und Adresse entfällt.</summary>
    [Test]
    procedure EmptyPullIsSkipped;
    /// <summary>OPEN, MERGED und DECLINED; alles andere ist unbekannt.</summary>
    [Test]
    procedure StateIsMapped;
    /// <summary>Status 400: genau ein zweiter Versuch ohne die Felder, die nur ein Pull Request hat.</summary>
    [Test]
    procedure RetriesOnceWithSafeFields;
    /// <summary>Zweimal 400: ungültige Antwort.</summary>
    [Test]
    procedure BadRequestTwiceFails;
    /// <summary>Scheitert eine Abfrage im Netz, zählt deren Fehler, auch beim zweiten Versuch.</summary>
    [Test]
    procedure ReportsNetworkError;
    /// <summary>Ist die Zeit um, bleibt es beim Status 400.</summary>
    [Test]
    procedure NoRetryWithoutTime;
    /// <summary>Andere Status lösen keinen zweiten Versuch aus.</summary>
    [Test]
    procedure NoRetryOnOtherStatus;
    /// <summary>404 (keine VCS-Anbindung): leer, kein Fehler, keine weitere Abfrage.</summary>
    [Test]
    procedure NotFoundIsEmpty;
    /// <summary>Kein JSON-Array: ungültige Antwort.</summary>
    [Test]
    procedure InvalidAnswerFails;
    /// <summary>Ohne Transport oder mit ungültiger Kennung geht keine Abfrage hinaus.</summary>
    [Test]
    procedure WithoutTransportIsNotConfigured;
    /// <summary>Gleiche Adresse bis auf Groß-/Kleinschreibung und „/“: ein Pull Request, leere Felder gefüllt.
    /// </summary>
    [Test]
    procedure MergesByUrl;
    /// <summary>Zwei Repositorys können beide „PR-12“ haben: Die Kennung allein führt nicht zusammen.</summary>
    [Test]
    procedure SameKeyOtherUrlStaysApart;
    /// <summary>Ohne Adresse entscheidet die interne Kennung von YouTrack.</summary>
    [Test]
    procedure WithoutUrlMergesById;
    /// <summary>Höchstens 20 Pull Requests, neueste zuerst; bei gleicher Zeit nach Adresse.</summary>
    [Test]
    procedure NewestFirstAndLimited;
    /// <summary>Bei gleicher Zeit hängt die Reihenfolge nicht davon ab, wie der Server sie liefert.</summary>
    [Test]
    procedure EqualTimesHaveFixedOrder;
    /// <summary>Adresse der Zustandswechsel: Kategorie, neueste zuerst, Obergrenze.</summary>
    [Test]
    procedure PullChangesUrlNamesCategory;
    /// <summary>Liefert vcsChanges keine Pull Requests, kommen sie aus den Zustandswechseln; der neueste zählt.
    /// </summary>
    [Test]
    procedure PullsFromActivities;
    /// <summary>Nennt der neueste Wechsel keinen Zustand, füllt kein älterer ihn auf.</summary>
    [Test]
    procedure NewestWithoutStateStaysUnknown;
    /// <summary>Bei mehreren Angaben in einem Wechsel zählt die letzte.</summary>
    [Test]
    procedure LastAddedStateCounts;
    /// <summary>Kennen beide Abfragen den Zustand, gilt der aus vcsChanges.</summary>
    [Test]
    procedure ChangesStateWins;
    /// <summary>Fehlt der Zustand in vcsChanges, kommt er aus dem Wechsel.</summary>
    [Test]
    procedure ActivityFillsMissingState;
    /// <summary>Scheitert die zweite Abfrage, bleiben die Änderungen, und die Pull Requests gelten als unvollständig.
    /// </summary>
    [Test]
    procedure ActivityErrorKeepsChanges;
    /// <summary>Kennt der Server die Kategorie nicht (400, 404), ist das kein Fehler.</summary>
    [Test]
    procedure UnknownCategoryIsNoError;
    /// <summary>Ist die Zeit nach der ersten Abfrage um, folgt keine zweite.</summary>
    [Test]
    procedure NoActivitiesWithoutTime;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackDevelopment;

type
  /// <summary>Transport, bei dem das Netz nach einer Anzahl von Abfragen abbricht (Zeitüberschreitung).</summary>
  TBreakingTransport = class(TInterfacedObject, IAtlasCiTransport)
  private
    FInner: IAtlasCiTransport;
    FLeft: Integer;
  public
    /// <summary>ACount Abfragen beantwortet AInner.</summary>
    constructor Create(const AInner: IAtlasCiTransport; ACount: Integer);
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

const
  /// <summary>Kennung des Issues in den Tests.</summary>
  cKey = 'ATL-123';
  /// <summary>Ein Pull Request; Kennung in YouTrack, Adresse, Titel und Zeit in Millisekunden.</summary>
  cPull = '{"$type":"PullRequest","id":"%s","idReadable":"PR-12","url":"%s","title":"%s","date":%d}';
  /// <summary>Zeit der Einträge in Millisekunden seit 1970.</summary>
  cTime = 1761680000000;
  /// <summary>Eine verknüpfte Änderung.</summary>
  cChange = '[{"$type":"VcsChange","version":"1a2b"}]';
  /// <summary>Ein Zustandswechsel: Kennung und Adresse des Pull Requests, Liste „added“, Zeit.</summary>
  cSwitch = '{"timestamp":%3:d,"pullRequest":{"id":"%0:s","title":"Belege","url":"%1:s"},"added":%2:s}';
  /// <summary>Adresse des Pull Requests in den Tests.</summary>
  cPage = 'https://github.com/a/b/pull/12';

/// <summary>Adresse von …/vcsChanges mit AFields.</summary>
function ChangesUrl(const AFields: string): string;
begin
  Result := TAtlasYouTrackDevelopment.ChangesUrl(YouTrackTarget, cKey, AFields);
end;

/// <summary>AMs (Millisekunden seit 1970) als UTC-Zeit.</summary>
function TimeOf(AMs: Int64): TDateTime;
begin
  Result := UnixToDateTime(AMs div MSecsPerSec, True);
end;

{ TBreakingTransport }

constructor TBreakingTransport.Create(const AInner: IAtlasCiTransport; ACount: Integer);
begin
  inherited Create;
  FInner := AInner;
  FLeft := ACount;
end;

function TBreakingTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Dec(FLeft);
  if FLeft >= 0 then
  begin
    Exit(FInner.Get(AUrl, ATimeoutMs, AStatus, AText, AError));
  end;
  AStatus := 0;
  AText := '';
  AError := TAtlasCiFetchError.Timeout;
  Result := False;
end;

{ TAtlasYouTrackDevelopmentTests }

procedure TAtlasYouTrackDevelopmentTests.Setup;
begin
  FTransport := TFakeTransport.Create;
  FTransportRef := FTransport;
  FDevelopment := TAtlasTrackerDevelopment.Empty;
  FError := TAtlasCiFetchError.None;
end;

procedure TAtlasYouTrackDevelopmentTests.TearDown;
begin
  FTransport := nil;
  FTransportRef := nil;
  FDevelopment := TAtlasTrackerDevelopment.Empty;
end;

procedure TAtlasYouTrackDevelopmentTests.AnswerChanges(AStatus: Integer; const AText: string);
begin
  FTransport.Answer(ChangesUrl(TAtlasYouTrackDevelopment.cFields), AStatus, AText);
end;

procedure TAtlasYouTrackDevelopmentTests.AnswerPullChanges(AStatus: Integer; const AText: string);
begin
  FTransport.Answer(TAtlasYouTrackDevelopment.PullChangesUrl(YouTrackTarget, cKey), AStatus, AText);
end;

procedure TAtlasYouTrackDevelopmentTests.BreakAfter(ACount: Integer);
begin
  FTransportRef := TBreakingTransport.Create(FTransportRef, ACount);
end;

procedure TAtlasYouTrackDevelopmentTests.KeepsChanges(AStatus: Integer; const AText: string; AFailed: Boolean);
begin
  Setup;
  AnswerChanges(200, cChange);
  AnswerPullChanges(AStatus, AText);
  Assert.IsTrue(Load, IntToStr(AStatus));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, FError, IntToStr(AStatus));
  Assert.AreEqual(1, Integer(Length(FDevelopment.Changes)), IntToStr(AStatus));
  Assert.AreEqual(0, Integer(Length(FDevelopment.Pulls)), IntToStr(AStatus));
  Assert.AreEqual(AFailed, FDevelopment.PullsFailed, IntToStr(AStatus));
end;

function TAtlasYouTrackDevelopmentTests.Load(ATimeoutMs: Integer): Boolean;
begin
  Result := TAtlasYouTrackDevelopment.Load(TAtlasTrackerCall.Create(YouTrackTarget, FTransportRef, ATimeoutMs), cKey,
    FDevelopment, FError);
end;

function TAtlasYouTrackDevelopmentTests.CallsOf(const APart: string): Integer;
var
  mCall: string;
begin
  Result := 0;
  for mCall in FTransport.Calls do
  begin
    if mCall.Contains(APart) then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasYouTrackDevelopmentTests.StateFrom(const AState: string): TAtlasTrackerPullState;
begin
  Setup;
  AnswerChanges(200, '[{"$type":"PullRequest","id":"1","title":"A","state":' + AState + '}]');
  Assert.IsTrue(Load, AState);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)), AState);
  Result := FDevelopment.Pulls[0].State;
end;

procedure TAtlasYouTrackDevelopmentTests.FailsOnce(AStatus: Integer; AError: TAtlasCiFetchError);
begin
  Setup;
  AnswerChanges(AStatus, '{}');
  Assert.IsFalse(Load, IntToStr(AStatus));
  Assert.AreEqual<TAtlasCiFetchError>(AError, FError, IntToStr(AStatus));
  Assert.AreEqual(1, Integer(Length(FTransport.Calls)), IntToStr(AStatus));
end;

procedure TAtlasYouTrackDevelopmentTests.UrlNamesFields;
var
  mUrl: string;
begin
  mUrl := ChangesUrl(TAtlasYouTrackDevelopment.cFields);
  Assert.IsTrue(mUrl.StartsWith('https://beispiel.youtrack.cloud/api/issues/ATL-123/vcsChanges?fields=%24type'),
    mUrl);
  Assert.IsTrue(mUrl.EndsWith('&$top=100'), mUrl);
  Assert.IsTrue(mUrl.Contains('author%28login%2CfullName%29'), mUrl);
  Assert.IsFalse(mUrl.Contains('user'), 'REST nennt das Feld „author“');
  Assert.AreEqual('', TAtlasYouTrackDevelopment.ChangesUrl(YouTrackTarget, 'ATL 1/../x', 'id'));
  Assert.AreEqual('', TAtlasYouTrackDevelopment.ChangesUrl(TAtlasTrackerTarget.Create('youtrack', '', 'ATL', ''), cKey,
    'id'));
end;

procedure TAtlasYouTrackDevelopmentTests.SplitsByType;
begin
  AnswerChanges(200, Fixture('YouTrack', 'vcs-changes-pulls.json'));
  Assert.IsTrue(Load);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, FError);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual(3, Integer(Length(FDevelopment.Changes)));
  Assert.AreEqual('1a2b3c4d', FDevelopment.Changes[0].Version, 'neueste zuerst');
  Assert.AreEqual('', FDevelopment.Changes[0].Author, 'unbekannter Benutzer');
  Assert.AreEqual('Marco B.', FDevelopment.Changes[1].Author);
  Assert.AreEqual('ATL-123 Tracker angebunden', FDevelopment.Changes[1].Text, 'erste Zeile');
  Assert.AreEqual('77aa88bb', FDevelopment.Changes[2].Version, 'ohne $type');
end;

procedure TAtlasYouTrackDevelopmentTests.ReadsPull;
var
  mPull: TAtlasTrackerPull;
begin
  AnswerChanges(200, Fixture('YouTrack', 'vcs-changes-pulls.json'));
  Assert.IsTrue(Load);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  mPull := FDevelopment.Pulls[0];
  Assert.AreEqual('ATL-123: Belege erneut drucken', mPull.Title);
  Assert.AreEqual('PR-12', mPull.Key);
  Assert.AreEqual('Anna K.', mPull.Author);
  Assert.AreEqual(12, mPull.Number);
  Assert.AreEqual('feature/ATL-123-belege', mPull.Branch);
  Assert.AreEqual('https://github.com/beispiel/atlas/pull/12', mPull.Page);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Open, mPull.State);
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Unknown, mPull.Checks);
  Assert.IsTrue(SameDateTime(TimeOf(cTime), mPull.Updated));
end;

procedure TAtlasYouTrackDevelopmentTests.TitleFallsBackToText;
begin
  AnswerChanges(200, '[{"$type":"PullRequest","id":"1","title":null,"text":"Belege drucken\n\nmehr",' +
    '"author":{"login":"anna","fullName":""}}]');
  Assert.IsTrue(Load);
  Assert.AreEqual('Belege drucken', FDevelopment.Pulls[0].Title);
  Assert.AreEqual('anna', FDevelopment.Pulls[0].Author, 'ohne vollen Namen die Anmeldung');
  Assert.AreEqual(0, FDevelopment.Pulls[0].Number);
end;

procedure TAtlasYouTrackDevelopmentTests.EmptyPullIsSkipped;
begin
  AnswerChanges(200, '[{"$type":"PullRequest","id":"1","title":"","url":null,"branch":"x"},7,null]');
  Assert.IsTrue(Load);
  Assert.AreEqual(0, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual(0, Integer(Length(FDevelopment.Changes)));
end;

procedure TAtlasYouTrackDevelopmentTests.StateIsMapped;
begin
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Open, StateFrom('{"id":"OPEN"}'));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Merged, StateFrom('{"id":"merged"}'));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Closed, StateFrom('{"id":"DECLINED"}'));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Unknown, StateFrom('{"id":"ABANDONED"}'));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Unknown, StateFrom('{}'));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Unknown, StateFrom('null'));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Unknown, StateFrom('1'));
end;

procedure TAtlasYouTrackDevelopmentTests.RetriesOnceWithSafeFields;
begin
  AnswerChanges(400, '{"error":"bad_request"}');
  FTransport.Answer(ChangesUrl(TAtlasYouTrackDevelopment.cSafeFields), 200,
    '[{"$type":"PullRequest","id":"1","text":"Belege drucken"},{"$type":"VcsChange","version":"1a2b"}]');
  Assert.IsTrue(Load);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, FError);
  Assert.AreEqual(2, CallsOf('/vcsChanges?'));
  Assert.AreEqual(ChangesUrl(TAtlasYouTrackDevelopment.cSafeFields), FTransport.Calls[1]);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Changes)));
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Unknown, FDevelopment.Pulls[0].State);
end;

procedure TAtlasYouTrackDevelopmentTests.BadRequestTwiceFails;
begin
  AnswerChanges(400, '{}');
  FTransport.Answer(ChangesUrl(TAtlasYouTrackDevelopment.cSafeFields), 400, '{}');
  Assert.IsFalse(Load);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, FError);
  Assert.AreEqual(2, Integer(Length(FTransport.Calls)));
end;

procedure TAtlasYouTrackDevelopmentTests.ReportsNetworkError;
begin
  BreakAfter(0);
  Assert.IsFalse(Load);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, FError);
  Setup;
  AnswerChanges(400, '{}');
  BreakAfter(1);
  Assert.IsFalse(Load);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, FError, 'zweiter Versuch');
end;

procedure TAtlasYouTrackDevelopmentTests.NoRetryWithoutTime;
begin
  AnswerChanges(400, '{}');
  Assert.IsFalse(Load(0));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, FError);
  Assert.AreEqual(1, Integer(Length(FTransport.Calls)));
end;

procedure TAtlasYouTrackDevelopmentTests.NoRetryOnOtherStatus;
begin
  FailsOnce(401, TAtlasCiFetchError.Unauthorized);
  FailsOnce(403, TAtlasCiFetchError.Unauthorized);
  FailsOnce(500, TAtlasCiFetchError.Server);
end;

procedure TAtlasYouTrackDevelopmentTests.NotFoundIsEmpty;
begin
  AnswerChanges(404, '{}');
  Assert.IsTrue(Load);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, FError);
  Assert.AreEqual(0, Integer(Length(FDevelopment.Changes)));
  Assert.AreEqual(0, Integer(Length(FDevelopment.Pulls)));
  Assert.IsFalse(FDevelopment.PullsFailed);
  Assert.AreEqual(1, Integer(Length(FTransport.Calls)));
end;

procedure TAtlasYouTrackDevelopmentTests.InvalidAnswerFails;
begin
  AnswerChanges(200, '{"kein":"Array"}');
  Assert.IsFalse(Load);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, FError);
end;

procedure TAtlasYouTrackDevelopmentTests.WithoutTransportIsNotConfigured;
begin
  Assert.IsFalse(TAtlasYouTrackDevelopment.Load(TAtlasTrackerCall.Create(YouTrackTarget, nil, 5000), cKey,
    FDevelopment, FError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, FError);
  Assert.IsFalse(TAtlasYouTrackDevelopment.Load(TAtlasTrackerCall.Create(YouTrackTarget, FTransportRef, 5000),
    'ATL 1/../x', FDevelopment, FError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, FError);
  Assert.AreEqual(0, Integer(Length(FTransport.Calls)));
end;

procedure TAtlasYouTrackDevelopmentTests.MergesByUrl;
begin
  AnswerChanges(200, '[' +
    '{"$type":"PullRequest","id":"1","url":"https://github.com/a/b/pull/12","title":"","date":1761600000000},' +
    '{"$type":"PullRequest","id":"2","url":"https://GitHub.com/A/b/pull/12/","title":"Belege","branch":"x",' +
    '"idReadable":"PR-12","author":{"login":"anna"},"state":{"id":"MERGED"},"date":1761680000000}]');
  Assert.IsTrue(Load);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual('https://github.com/a/b/pull/12', FDevelopment.Pulls[0].Page, 'der erste bleibt');
  Assert.AreEqual('Belege', FDevelopment.Pulls[0].Title);
  Assert.AreEqual('PR-12', FDevelopment.Pulls[0].Key);
  Assert.AreEqual('anna', FDevelopment.Pulls[0].Author);
  Assert.AreEqual('x', FDevelopment.Pulls[0].Branch);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Merged, FDevelopment.Pulls[0].State);
  Assert.IsTrue(SameDateTime(TimeOf(cTime), FDevelopment.Pulls[0].Updated), 'die spätere Zeit');
end;

procedure TAtlasYouTrackDevelopmentTests.SameKeyOtherUrlStaysApart;
begin
  AnswerChanges(200, '[' + Format(cPull, ['1', 'https://github.com/a/b/pull/12', 'Eins', cTime]) + ',' +
    Format(cPull, ['2', 'https://github.com/a/c/pull/12', 'Zwei', cTime]) + ',' +
    Format(cPull, ['', '', 'Drei', cTime]) + ',' + Format(cPull, ['', '', 'Vier', cTime]) + ']');
  Assert.IsTrue(Load);
  Assert.AreEqual(4, Integer(Length(FDevelopment.Pulls)));
end;

procedure TAtlasYouTrackDevelopmentTests.WithoutUrlMergesById;
begin
  AnswerChanges(200, '[' + Format(cPull, ['7', '', 'Belege', cTime]) + ',' +
    Format(cPull, ['7', 'https://github.com/a/b/pull/12', 'anders', cTime]) + ']');
  Assert.IsTrue(Load);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual('Belege', FDevelopment.Pulls[0].Title, 'Vorhandenes bleibt');
  Assert.AreEqual('https://github.com/a/b/pull/12', FDevelopment.Pulls[0].Page);
  Assert.AreEqual(12, FDevelopment.Pulls[0].Number);
end;

procedure TAtlasYouTrackDevelopmentTests.NewestFirstAndLimited;
var
  mText: string;
  mIndex: Integer;
begin
  mText := '';
  for mIndex := 10 to 34 do
  begin
    // Je zwei mit derselben Zeit: 10 und 11, 12 und 13 …
    mText := mText + ',' + Format(cPull, [IntToStr(mIndex), Format('https://github.com/a/b/pull/%d', [mIndex]), 'T',
      cTime + (mIndex div 2) * 1000]);
  end;
  AnswerChanges(200, '[' + mText.Substring(1) + ']');
  Assert.IsTrue(Load);
  Assert.AreEqual(TAtlasTrackerDevelopment.cMaxPulls, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual(34, FDevelopment.Pulls[0].Number, 'neuester zuerst');
  Assert.AreEqual(32, FDevelopment.Pulls[1].Number, 'gleiche Zeit nach Adresse');
  Assert.AreEqual(33, FDevelopment.Pulls[2].Number);
end;

procedure TAtlasYouTrackDevelopmentTests.EqualTimesHaveFixedOrder;
var
  mFirst, mSecond: string;
begin
  mFirst := Format(cPull, ['1', 'https://github.com/a/b/pull/12', 'T', cTime]);
  mSecond := Format(cPull, ['2', 'https://github.com/a/b/pull/13', 'T', cTime]);
  AnswerChanges(200, '[' + mFirst + ',' + mSecond + ']');
  Assert.IsTrue(Load);
  Assert.AreEqual(12, FDevelopment.Pulls[0].Number);
  Setup;
  AnswerChanges(200, '[' + mSecond + ',' + mFirst + ']');
  Assert.IsTrue(Load);
  Assert.AreEqual(12, FDevelopment.Pulls[0].Number, 'umgekehrt geliefert');
end;

procedure TAtlasYouTrackDevelopmentTests.PullChangesUrlNamesCategory;
var
  mUrl: string;
begin
  mUrl := TAtlasYouTrackDevelopment.PullChangesUrl(YouTrackTarget, cKey);
  Assert.IsTrue(mUrl.StartsWith('https://beispiel.youtrack.cloud/api/issues/ATL-123/activities?' +
    'categories=PullRequestChangeCategory&reverse=true&fields=timestamp%2CpullRequest%28id'), mUrl);
  Assert.IsTrue(mUrl.EndsWith('added%28state%28id%29%29&$top=100'), mUrl);
  Assert.AreEqual('', TAtlasYouTrackDevelopment.PullChangesUrl(YouTrackTarget, 'ATL 1/../x'));
end;

procedure TAtlasYouTrackDevelopmentTests.PullsFromActivities;
begin
  AnswerChanges(200, '[]');
  AnswerPullChanges(200, Fixture('YouTrack', 'pull-changes.json'));
  Assert.IsTrue(Load);
  Assert.IsFalse(FDevelopment.PullsFailed);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual('ATL-123: Belege erneut drucken', FDevelopment.Pulls[0].Title);
  Assert.AreEqual('Anna K.', FDevelopment.Pulls[0].Author);
  Assert.AreEqual(12, FDevelopment.Pulls[0].Number);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Merged, FDevelopment.Pulls[0].State);
  Assert.IsTrue(SameDateTime(TimeOf(1761690000000), FDevelopment.Pulls[0].Updated), 'Zeit des Wechsels');
end;

procedure TAtlasYouTrackDevelopmentTests.NewestWithoutStateStaysUnknown;
begin
  AnswerChanges(200, '[]');
  AnswerPullChanges(200, '[' + Format(cSwitch, ['1', cPage, '[{"state":null}]', cTime + 2000]) + ',' +
    Format(cSwitch, ['1', cPage, '[{"state":{"id":"OPEN"}}]', cTime]) + ',' +
    Format(cSwitch, ['2', '', '[]', cTime]) + ']');
  Assert.IsTrue(Load);
  Assert.AreEqual(2, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Unknown, FDevelopment.Pulls[0].State);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Unknown, FDevelopment.Pulls[1].State);
end;

procedure TAtlasYouTrackDevelopmentTests.LastAddedStateCounts;
begin
  AnswerChanges(200, '[]');
  AnswerPullChanges(200, '[' + Format(cSwitch, ['1', cPage, '[{"state":{"id":"OPEN"}},{"state":{"id":"DECLINED"}}]',
    cTime]) + ']');
  Assert.IsTrue(Load);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Closed, FDevelopment.Pulls[0].State);
end;

procedure TAtlasYouTrackDevelopmentTests.ChangesStateWins;
begin
  AnswerChanges(200, Fixture('YouTrack', 'vcs-changes-pulls.json'));
  AnswerPullChanges(200, Fixture('YouTrack', 'pull-changes.json'));
  Assert.IsTrue(Load);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Open, FDevelopment.Pulls[0].State);
end;

procedure TAtlasYouTrackDevelopmentTests.ActivityFillsMissingState;
begin
  AnswerChanges(200, '[' + Format(cPull, ['127-28', '', 'Belege', cTime]) + ']');
  AnswerPullChanges(200, Fixture('YouTrack', 'pull-changes.json'));
  Assert.IsTrue(Load);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Pulls)));
  Assert.AreEqual('Belege', FDevelopment.Pulls[0].Title);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Merged, FDevelopment.Pulls[0].State);
end;

procedure TAtlasYouTrackDevelopmentTests.ActivityErrorKeepsChanges;
begin
  KeepsChanges(500, '{}', True);
  KeepsChanges(401, '{}', True);
  KeepsChanges(403, '{}', True);
  KeepsChanges(200, '[{"timestamp":', True);
  KeepsChanges(200, '{"error":"x"}', True);
  Setup;
  AnswerChanges(200, cChange);
  BreakAfter(1);
  Assert.IsTrue(Load);
  Assert.AreEqual(1, Integer(Length(FDevelopment.Changes)));
  Assert.IsTrue(FDevelopment.PullsFailed, 'Netz bricht ab');
end;

procedure TAtlasYouTrackDevelopmentTests.UnknownCategoryIsNoError;
begin
  KeepsChanges(400, '{"error":"bad_request"}', False);
  KeepsChanges(404, '{}', False);
end;

procedure TAtlasYouTrackDevelopmentTests.NoActivitiesWithoutTime;
begin
  AnswerChanges(200, cChange);
  Assert.IsTrue(Load(0));
  Assert.AreEqual(1, Integer(Length(FDevelopment.Changes)));
  Assert.IsTrue(FDevelopment.PullsFailed);
  Assert.AreEqual(1, Integer(Length(FTransport.Calls)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackDevelopmentTests);

end.
