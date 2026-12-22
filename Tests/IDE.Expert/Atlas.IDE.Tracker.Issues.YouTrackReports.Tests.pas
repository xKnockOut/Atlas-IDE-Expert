/// <summary>Tests zum Sprint-Bericht von YouTrack (#2441): Antworten lesen und Abruf gegen einen Fake-Transport.
/// </summary>
unit Atlas.IDE.Tracker.Issues.YouTrackReports.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport;

type
  /// <summary>Tests von TAtlasYouTrackReports.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackReportsTests = class
  private
    FReport: TAtlasSprintReport;
    /// <summary>Kein Bericht: ParseBurndown lehnt AJson ab und lässt nichts stehen. AWhy: Meldung des Tests.</summary>
    procedure Refused(const AJson, AWhy: string);
  public
    /// <summary>Bericht leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Tage und Werte aus der Antwort; ohne Zeitschätzung keine Stunden, frisch laut Server.</summary>
    [Test]
    procedure ReadsPointsAndUnit;
    /// <summary>yaxisType „period“: Minuten werden Stunden.</summary>
    [Test]
    procedure PeriodIsHours;
    /// <summary>isOutdated wird gelesen; fehlt es oder der ganze Zustand, gilt der Bericht als überholt.</summary>
    [Test]
    procedure MissingStatusIsOutdated;
    /// <summary>Wird gerade berechnet, nie berechnet (data null) oder gescheitert: kein Bericht.</summary>
    [Test]
    procedure CalculatingIsNoReport;
    /// <summary>Cumulative Flow statt Burndown: abgelehnt in beiden Antworten.</summary>
    [Test]
    procedure CumulativeFlowIsNoReport;
    /// <summary>Ältere Server stellen der Art einen Paketnamen voran; ohne Art zählt der Inhalt.</summary>
    [Test]
    procedure LongTypeNameCounts;
    /// <summary>Ein unlesbarer Punkt verwirft den ganzen Bericht.</summary>
    [Test]
    procedure BrokenPointRejectsAll;
    /// <summary>Kein Tag oder mehr als die Höchstzahl.</summary>
    [Test]
    procedure PointCountIsLimited;
    /// <summary>Zwei Werte am selben Tag: der spätere gilt.</summary>
    [Test]
    procedure SameDayTakesLater;
    /// <summary>Nur Kennungen ohne Sonderzeichen kommen in eine Adresse.</summary>
    [Test]
    procedure ForeignIdsMakeNoUrl;
    /// <summary>Zwei Anfragen, danach tragen die Werte Board und Sprint der Anfrage.</summary>
    [Test]
    procedure LoadAsksSprintThenReport;
    /// <summary>Beide Anfragen teilen sich die Zeitgrenze.</summary>
    [Test]
    procedure LoadSharesTheTimeout;
    /// <summary>report ist null oder fehlt, oder das Board zeigt das Cumulative Flow Diagram: nur eine Anfrage.
    /// </summary>
    [Test]
    procedure NoReportOnSprint;
    /// <summary>Ohne Sprint, Server oder Transport geht nichts hinaus.</summary>
    [Test]
    procedure WithoutSprintNothingIsAsked;
    /// <summary>403 und 404 auf jeder der beiden Anfragen: kein Bericht, keine Ausnahme.</summary>
    [Test]
    procedure ForbiddenAndMissingAreSilent;
    /// <summary>Auch wenn YouTrack neu rechnen müsste, wird nichts gesendet, nur gelesen.</summary>
    [Test]
    procedure OnlyReads;
    /// <summary>Der Anbieter YouTrack bietet den Bericht an und reicht die Anfrage weiter; GitHub kennt keinen.
    /// </summary>
    [Test]
    procedure ProviderOffersSprintReports;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.YouTrackBoards,
  Atlas.IDE.Tracker.Issues.YouTrackReports,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.Tests.Files,
  Atlas.Tests.TrackerPages;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://tracker.example';
  /// <summary>Board, Sprint und Bericht der Fixtures.</summary>
  cBoard = '108-2';
  cSprint = '109-42';
  cReport = '135-7';
  /// <summary>Antwort mit einem Tag; „%s“ ist die Liste der Punkte.</summary>
  cOneDay = '{"$type":"SprintBasedBurndownReport","data":{"remainingEstimation":[%s]},"status":{"isOutdated":false}}';
  /// <summary>Genauigkeit der Vergleiche.</summary>
  cDelta = 0.001;

type
  /// <summary>Feste Antworten je Adresse, die auch senden könnten: Jedes Senden wird gezählt.</summary>
  TReportPages = class(TTrackerPages, IAtlasCiTransport, IAtlasCiSend)
  private
    FSends: Integer;
    FLast: Integer;
  public
    /// <summary>Antwort wie TTrackerPages; merkt sich die Zeitgrenze.</summary>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Zählt die Anfrage und antwortet nie.</summary>
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse): Boolean;
    /// <summary>So oft wurde gesendet.</summary>
    property Sends: Integer read FSends;
    /// <summary>Zeitgrenze der letzten Anfrage.</summary>
    property Last: Integer read FLast;
  end;

function TReportPages.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  FLast := ATimeoutMs;
  Result := inherited Get(AUrl, ATimeoutMs, AStatus, AText, AError);
end;

function TReportPages.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  Inc(FSends);
  AResponse := Default(TAtlasCiResponse);
  Result := False;
end;

/// <summary>Beispielantwort AName.</summary>
function Fixture(const AName: string): string;
begin
  Result := TTestData.Fixture('YouTrack', AName);
end;

/// <summary>Verbindung der Tests.</summary>
function Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, cServer, 'ATL', '');
end;

/// <summary>Anfrage nach dem Sprint der Fixtures über APages.</summary>
function RequestOf(const APages: IAtlasCiTransport): TAtlasBoardRequest;
begin
  Result := TAtlasBoardRequest.Create(Target, APages, cBoard, cSprint, 4000);
end;

/// <summary>Adresse der ersten Anfrage.</summary>
function ReferenceUrl: string;
begin
  Result := TAtlasYouTrackBoards.SprintUrl(Target, cBoard, cSprint, TAtlasYouTrackReports.cReferenceFields);
end;

/// <summary>Adresse der zweiten Anfrage.</summary>
function ReportUrl: string;
begin
  Result := TAtlasYouTrackReports.ReportUrl(Target, cReport);
end;

/// <summary>Tag ADay im Oktober 2025 als ganze Zahl.</summary>
function October(ADay: Word): Integer;
begin
  Result := Trunc(EncodeDate(2025, 10, ADay));
end;

{ TAtlasYouTrackReportsTests }

procedure TAtlasYouTrackReportsTests.TearDown;
begin
  FReport := Default(TAtlasSprintReport);
end;

procedure TAtlasYouTrackReportsTests.Refused(const AJson, AWhy: string);
begin
  Assert.IsFalse(TAtlasYouTrackReports.ParseBurndown(AJson, FReport), AWhy);
  Assert.AreEqual(0, Integer(Length(FReport.Points)), AWhy + ': nichts übernommen');
end;

procedure TAtlasYouTrackReportsTests.ReadsPointsAndUnit;
begin
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown(Fixture('report-burndown.json'), FReport));
  Assert.AreEqual(4, Integer(Length(FReport.Points)));
  Assert.AreEqual(October(27), FReport.Points[0].Day);
  Assert.AreEqual(Double(12), FReport.Points[0].Value, cDelta);
  Assert.AreEqual(October(30), FReport.Points[3].Day);
  Assert.AreEqual(Double(10.5), FReport.Points[1].Value, cDelta);
  Assert.AreEqual(Double(7), FReport.Points[3].Value, cDelta);
  Assert.IsFalse(FReport.Hours);
  Assert.IsFalse(FReport.Outdated);
end;

procedure TAtlasYouTrackReportsTests.PeriodIsHours;
begin
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown(Fixture('report-burndown-period.json'), FReport));
  Assert.IsTrue(FReport.Hours);
  Assert.AreEqual(Double(16), FReport.Points[0].Value, cDelta);
  Assert.AreEqual(Double(1.5), FReport.Points[1].Value, cDelta);
end;

procedure TAtlasYouTrackReportsTests.MissingStatusIsOutdated;
const
  cData = '"data":{"remainingEstimation":[{"time":"2025-10-27","value":3}]}';
begin
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown(Fixture('report-burndown-outdated.json'), FReport));
  Assert.IsTrue(FReport.Outdated, 'laut Server');
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown('{' + cData + ',"status":{}}', FReport));
  Assert.IsTrue(FReport.Outdated, 'ohne isOutdated');
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown('{' + cData + '}', FReport));
  Assert.IsTrue(FReport.Outdated, 'ohne status');
end;

procedure TAtlasYouTrackReportsTests.CalculatingIsNoReport;
const
  cData = '{"data":{"remainingEstimation":[{"time":"2025-10-27","value":3}]},"status":{%s}}';
begin
  Refused(Fixture('report-calculating.json'), 'wird berechnet, ohne Daten');
  Refused(cData.Replace('%s', '"calculationInProgress":true'), 'wird berechnet, mit alten Daten');
  Refused(cData.Replace('%s', '"error":true'), 'gescheitert');
  Refused(cData.Replace('%s', '"errorMessage":"Zu viele Issues"'), 'gescheitert mit Text');
  Refused('{"data":null,"status":{"isOutdated":false}}', 'nie berechnet');
  Refused('{"id":"135-7"}', 'data fehlt');
  Refused('<html>Anmeldung</html>', 'kein JSON');
  Refused('[]', 'kein Objekt');
end;

procedure TAtlasYouTrackReportsTests.CumulativeFlowIsNoReport;
var
  mId: string;
begin
  Refused(Fixture('report-cumulative-flow.json'), 'Cumulative Flow');
  Refused('{"$type":"SprintBasedCumulativeFlowReport","data":{"remainingEstimation":[' +
    '{"time":"2025-10-27","value":3}]}}', 'die Art entscheidet, nicht der Inhalt');
  Assert.IsFalse(TAtlasYouTrackReports.ParseReference(
    '{"id":"109-42","report":{"id":"135-8","$type":"SprintBasedCumulativeFlowReport"}}', mId));
  Assert.AreEqual('', mId);
end;

procedure TAtlasYouTrackReportsTests.LongTypeNameCounts;
const
  cLong = 'jetbrains.youtrack.reports.impl.agile.burndown.gap.SprintBasedBurndownReport';
var
  mId: string;
begin
  Assert.IsTrue(TAtlasYouTrackReports.ParseReference('{"report":{"id":"135-7","$type":"' + cLong + '"}}', mId));
  Assert.AreEqual(cReport, mId);
  Assert.IsTrue(TAtlasYouTrackReports.ParseReference('{"report":{"id":"135-7"}}', mId), 'ohne Art');
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown('{"$type":"' + cLong +
    '","data":{"remainingEstimation":[{"time":"2025-10-27","value":3}]}}', FReport));
end;

procedure TAtlasYouTrackReportsTests.BrokenPointRejectsAll;
const
  cGood = '{"time":"2025-10-28","value":3}';
begin
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown(cOneDay.Replace('%s', cGood), FReport), 'Gegenprobe');
  Refused(cOneDay.Replace('%s', cGood + ',{"time":"morgen","value":3}'), 'Datum');
  Refused(cOneDay.Replace('%s', cGood + ',{"value":3}'), 'ohne Datum');
  Refused(cOneDay.Replace('%s', cGood + ',{"time":1761696000000,"value":3}'), 'Millisekunden statt Datum');
  Refused(cOneDay.Replace('%s', cGood + ',{"time":"2025-10-29","value":"3"}'), 'Text statt Zahl');
  Refused(cOneDay.Replace('%s', cGood + ',{"time":"2025-10-29","value":null}'), 'ohne Wert');
  Refused(cOneDay.Replace('%s', cGood + ',{"time":"2025-10-29","value":-1}'), 'negativ');
  Refused(cOneDay.Replace('%s', cGood + ',{"time":"2025-10-27","value":3}'), 'absteigend');
  Refused(cOneDay.Replace('%s', cGood + ',null'), 'kein Objekt');
end;

procedure TAtlasYouTrackReportsTests.PointCountIsLimited;
const
  cPoint = '{"time":"2025-10-27","value":1}';
var
  mPoints: TArray<string>;
  mIndex: Integer;
begin
  Refused(cOneDay.Replace('%s', ''), 'leer');
  SetLength(mPoints, TAtlasYouTrackReports.cMaxPoints);
  for mIndex := 0 to High(mPoints) do
  begin
    mPoints[mIndex] := cPoint;
  end;
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown(cOneDay.Replace('%s', string.Join(',', mPoints)), FReport));
  Refused(cOneDay.Replace('%s', string.Join(',', mPoints) + ',' + cPoint), 'zu viele');
end;

procedure TAtlasYouTrackReportsTests.SameDayTakesLater;
begin
  Assert.IsTrue(TAtlasYouTrackReports.ParseBurndown(cOneDay.Replace('%s',
    '{"time":"2025-10-27","value":5},{"time":"2025-10-27","value":4},{"time":"2025-10-28","value":2}'), FReport));
  Assert.AreEqual(2, Integer(Length(FReport.Points)));
  Assert.AreEqual(Double(4), FReport.Points[0].Value, cDelta);
  Assert.AreEqual(October(28), FReport.Points[1].Day);
end;

procedure TAtlasYouTrackReportsTests.ForeignIdsMakeNoUrl;
var
  mId: string;
begin
  Assert.StartsWith(cServer + '/api/reports/' + cReport + '?fields=', ReportUrl);
  Assert.AreEqual('', TAtlasYouTrackReports.ReportUrl(Target, '../users/me'));
  Assert.AreEqual('', TAtlasYouTrackReports.ReportUrl(Target, ''));
  Assert.IsFalse(TAtlasYouTrackReports.ParseReference('{"report":{"id":"../users/me"}}', mId));
  Assert.AreEqual('', mId);
end;

procedure TAtlasYouTrackReportsTests.LoadAsksSprintThenReport;
var
  mPages: TReportPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TReportPages.Create;
  mTransport := mPages;
  mPages.Answer(ReferenceUrl, Fixture('sprint-report-ref.json'));
  mPages.Answer(ReportUrl, Fixture('report-burndown.json'));
  Assert.IsTrue(TAtlasYouTrackReports.Load(RequestOf(mTransport), FReport));
  Assert.AreEqual(ReferenceUrl + ' | ' + ReportUrl, mPages.Calls);
  Assert.AreEqual(cBoard, FReport.BoardId);
  Assert.AreEqual(cSprint, FReport.SprintId);
  Assert.AreEqual(4, Integer(Length(FReport.Points)));
end;

procedure TAtlasYouTrackReportsTests.LoadSharesTheTimeout;
const
  cWait = 30;
var
  mPages: TReportPages;
  mTransport: IAtlasCiTransport;
  mRequest: TAtlasBoardRequest;
begin
  mPages := TReportPages.Create;
  mTransport := mPages;
  mPages.Answer(ReferenceUrl, Fixture('sprint-report-ref.json'));
  mPages.Answer(ReportUrl, Fixture('report-burndown.json'));
  mPages.OnGet := procedure
    begin
      Sleep(cWait);
    end;
  mRequest := RequestOf(mTransport);
  Assert.IsTrue(TAtlasYouTrackReports.Load(mRequest, FReport));
  Assert.IsTrue(mPages.Last <= mRequest.TimeoutMs - cWait, 'Rest der Zeit für die zweite Anfrage');
end;

procedure TAtlasYouTrackReportsTests.NoReportOnSprint;
var
  mPages: TReportPages;
  mTransport: IAtlasCiTransport;
  mAnswer: string;
begin
  for mAnswer in TArray<string>.Create(Fixture('sprint-report-ref-none.json'), '{"id":"109-42","$type":"Sprint"}',
    '{"report":{"id":"135-7","$type":"SprintBasedCumulativeFlowReport"}}') do
  begin
    mPages := TReportPages.Create;
    mTransport := mPages;
    mPages.Answer(ReferenceUrl, mAnswer);
    mPages.Answer(ReportUrl, Fixture('report-burndown.json'));
    Assert.IsFalse(TAtlasYouTrackReports.Load(RequestOf(mTransport), FReport), mAnswer);
    Assert.AreEqual(ReferenceUrl, mPages.Calls, 'nur eine Anfrage');
  end;
end;

procedure TAtlasYouTrackReportsTests.WithoutSprintNothingIsAsked;
var
  mPages: TReportPages;
  mTransport: IAtlasCiTransport;
  mRequest: TAtlasBoardRequest;
begin
  mPages := TReportPages.Create;
  mTransport := mPages;
  mRequest := RequestOf(mTransport);
  mRequest.SprintId := '';
  Assert.IsFalse(TAtlasYouTrackReports.Load(mRequest, FReport), 'ohne Sprint, nicht „current“');
  mRequest := RequestOf(mTransport);
  mRequest.Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, '', 'ATL', '');
  Assert.IsFalse(TAtlasYouTrackReports.Load(mRequest, FReport), 'ohne Server');
  Assert.AreEqual('', mPages.Calls);
  Assert.IsFalse(TAtlasYouTrackReports.Load(RequestOf(nil), FReport), 'ohne Transport');
end;

procedure TAtlasYouTrackReportsTests.ForbiddenAndMissingAreSilent;
var
  mPages: TReportPages;
  mTransport: IAtlasCiTransport;
  mStatus: Integer;
begin
  for mStatus in TArray<Integer>.Create(403, 404) do
  begin
    mPages := TReportPages.Create;
    mTransport := mPages;
    mPages.Reject(ReferenceUrl, mStatus);
    Assert.IsFalse(TAtlasYouTrackReports.Load(RequestOf(mTransport), FReport), 'Sprint ' + IntToStr(mStatus));
    mPages := TReportPages.Create;
    mTransport := mPages;
    mPages.Answer(ReferenceUrl, Fixture('sprint-report-ref.json'));
    mPages.Answer(ReportUrl, Fixture('report-403.json'));
    mPages.Reject(ReportUrl, mStatus);
    Assert.IsFalse(TAtlasYouTrackReports.Load(RequestOf(mTransport), FReport), 'Bericht ' + IntToStr(mStatus));
    Assert.AreEqual(0, Integer(Length(FReport.Points)));
    Assert.AreEqual('', FReport.SprintId, 'ohne Bericht kein Sprint');
  end;
end;

procedure TAtlasYouTrackReportsTests.OnlyReads;
var
  mPages: TReportPages;
  mTransport: IAtlasCiTransport;
  mAnswer: string;
begin
  for mAnswer in TArray<string>.Create('report-burndown-outdated.json', 'report-calculating.json') do
  begin
    mPages := TReportPages.Create;
    mTransport := mPages;
    mPages.Answer(ReferenceUrl, Fixture('sprint-report-ref.json'));
    mPages.Answer(ReportUrl, Fixture(mAnswer));
    TAtlasYouTrackReports.Load(RequestOf(mTransport), FReport);
    Assert.AreEqual(0, mPages.Sends, mAnswer);
    Assert.AreEqual(ReferenceUrl + ' | ' + ReportUrl, mPages.Calls, mAnswer);
  end;
end;

procedure TAtlasYouTrackReportsTests.ProviderOffersSprintReports;
var
  mPages: TReportPages;
  mTransport: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mReports: IAtlasTrackerSprintReports;
begin
  mPages := TReportPages.Create;
  mTransport := mPages;
  mPages.Answer(ReferenceUrl, Fixture('sprint-report-ref.json'));
  mPages.Answer(ReportUrl, Fixture('report-burndown.json'));
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerSprintReports, mReports));
  Assert.IsTrue(mReports.SprintReport(RequestOf(mTransport), FReport));
  Assert.IsTrue(FReport.Fits(cBoard, cSprint));
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsFalse(Supports(mProvider, IAtlasTrackerSprintReports), 'GitHub');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackReportsTests);

end.
