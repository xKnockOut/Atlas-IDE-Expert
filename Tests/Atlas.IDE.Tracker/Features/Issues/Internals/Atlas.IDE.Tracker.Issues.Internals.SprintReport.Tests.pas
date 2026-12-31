/// <summary>Tests zum Burndown der Sprint-Kachel aus dem Bericht des Trackers (#2441), ohne Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.SprintReport.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Sprint,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport;

type
  /// <summary>Tests von TAtlasSprintReportCurve und TAtlasSprintReport.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasSprintReportTests = class
  private
    /// <summary>Eigene Rechnung am Freitag, 31.10.2025: Rest 10, 10, 9, 9, 8, 8.</summary>
    FView: TAtlasSprintView;
    /// <summary>Die Ist-Linie von FView ist AExpected.</summary>
    procedure ExpectActual(const AExpected: array of Double);
    /// <summary>AReport passt nicht: FView bleibt die eigene Rechnung. AWhy: Meldung des Tests.</summary>
    procedure ExpectOwn(const AReport: TAtlasSprintReport; const AWhy: string);
  public
    /// <summary>Zehn Karten im Sprint 27.10. bis 9.11.2025, zwei erledigt.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Ansicht leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ist-Linie aus dem Bericht, Ideallinie ab seinem ersten Wert; fehlende Tage gelten als unverändert.
    /// </summary>
    [Test]
    procedure FreshReportReplacesCurve;
    /// <summary>Ein aus dem Sprint genommenes Issue senkt den Rest, obwohl keine Karte erledigt ist.</summary>
    [Test]
    procedure RemovedIssueLowersCurve;
    /// <summary>Der Wert vom Samstag steht am Montag.</summary>
    [Test]
    procedure WeekendBelongsToNextWorkDay;
    /// <summary>Überholter Bericht: ohne seinen letzten Tag, danach die eigene Rechnung.</summary>
    [Test]
    procedure OutdatedDropsLastDayAndContinues;
    /// <summary>Überholter Bericht, dessen vorletzter Tag schon heute ist: keine Nahtstelle, also keine Prüfung.
    /// </summary>
    [Test]
    procedure OutdatedUpToTodayNeedsNoJoin;
    /// <summary>Überholter Bericht mit einem einzigen Tag: nichts bleibt übrig.</summary>
    [Test]
    procedure OutdatedSingleDayKeepsOwn;
    /// <summary>Stunden gegen Anzahl oder mehr als das Doppelte an der Nahtstelle: eigene Rechnung.</summary>
    [Test]
    procedure UnitMismatchKeepsOwn;
    /// <summary>Auf beiden Seiten nichts mehr übrig passt zusammen, auf nur einer nicht.</summary>
    [Test]
    procedure ZeroJoinsOnlyZero;
    /// <summary>Erster Wert mehr als drei Tage neben dem Sprintbeginn: ein anderer Zeitraum.</summary>
    [Test]
    procedure OtherSprintStartKeepsOwn;
    /// <summary>Ohne Sprintzeitraum oder ohne Werte bleibt alles.</summary>
    [Test]
    procedure WithoutRangeOrPointsKeepsOwn;
    /// <summary>Die Linie des Vorsprints beginnt am selben Wert wie die Ist-Linie.</summary>
    [Test]
    procedure PreviousIsRescaled;
    /// <summary>Der Sprint wurde erst nach dem ersten Tag gefüllt: Ideallinie und Vorsprint beginnen beim ersten Wert
    /// über 0, die Ist-Linie bleibt die des Berichts.</summary>
    [Test]
    procedure EmptyStartTakesFirstWork;
    /// <summary>Im Bericht ist nie etwas zu tun, etwa ohne Schätzungen: eigene Rechnung.</summary>
    [Test]
    procedure NothingToDoKeepsOwn;
    /// <summary>Alle Zahlen außer den Linien bleiben die der Karten.</summary>
    [Test]
    procedure NumbersStayFromCards;
    /// <summary>Eine Kopie der Ansicht behält ihre Linien (dynamische Arrays sind geteilt).</summary>
    [Test]
    procedure CopiesKeepTheirCurve;
    /// <summary>Zwischenspeicher hin und zurück; Unsinn und andere Fassung ergeben keinen Bericht.</summary>
    [Test]
    procedure JsonRoundTripAndGarbage;
    /// <summary>Ein Bericht passt nur zu seinem Board und Sprint und nur mit Werten.</summary>
    [Test]
    procedure FitsBoardAndSprint;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Internals.Sprint,
  Atlas.IDE.Tracker.Issues.Internals.SprintReport;

const
  /// <summary>Genauigkeit der Vergleiche.</summary>
  cDelta = 0.001;

/// <summary>ADay.AMonth.2025.</summary>
function DayOf(ADay, AMonth: Word): TDateTime;
begin
  Result := EncodeDate(2025, AMonth, ADay);
end;

/// <summary>Zehn Karten, je eine erledigt am Dienstag und Donnerstag, im Sprint Montag 27.10. bis Sonntag 9.11.
/// </summary>
function Snapshot: TAtlasBoardSnapshot;
var
  mIndex: Integer;
begin
  Result := TAtlasBoardSnapshot.Empty;
  Result.Columns := TArray<TAtlasBoardColumn>.Create(
    TAtlasBoardColumn.Create('Offen', TArray<string>.Create('Offen'), '', False),
    TAtlasBoardColumn.Create('Erledigt', TArray<string>.Create('Erledigt'), '', True));
  Result.Sprint.Id := 's1';
  Result.Sprint.Start := DayOf(27, 10);
  Result.Sprint.Finish := DayOf(10, 11);
  SetLength(Result.Cards, 10);
  for mIndex := 0 to High(Result.Cards) do
  begin
    Result.Cards[mIndex].Key := 'ATL-' + IntToStr(mIndex + 1);
    Result.Cards[mIndex].State := 'Offen';
  end;
  Result.Cards[0].State := 'Erledigt';
  Result.Cards[0].ResolvedAt := DayOf(28, 10) + 0.5;
  Result.Cards[1].State := 'Erledigt';
  Result.Cards[1].ResolvedAt := DayOf(30, 10) + 0.5;
end;

/// <summary>Kachel zum Zeitpunkt ANow aus den Karten.</summary>
function ViewAt(ANow: TDateTime): TAtlasSprintView;
begin
  Result := TAtlasTrackerSprint.View(Snapshot, TAtlasSprintCalendar.WorkWeek, ANow, nil);
end;

/// <summary>Kachel am Freitag, 31.10., mit einem Vorsprint von zwei Tagen, in dem je Tag die Hälfte fertig wurde.
/// </summary>
function ViewWithPrevious: TAtlasSprintView;
var
  mPrevious: TAtlasSprintSummary;
begin
  mPrevious := Default(TAtlasSprintSummary);
  mPrevious.Id := 's0';
  mPrevious.Name := 'Sprint 0';
  mPrevious.Days := 2;
  mPrevious.Total := 4;
  mPrevious.Done := TArray<Double>.Create(0, 2, 4);
  Result := TAtlasTrackerSprint.View(Snapshot, TAtlasSprintCalendar.WorkWeek, DayOf(31, 10) + 0.5,
    TArray<TAtlasSprintSummary>.Create(mPrevious));
end;

/// <summary>Bericht zu Board b1 und Sprint s1: AValues je Kalendertag ab AFirst.</summary>
function ReportOf(AFirst: TDateTime; const AValues: array of Double; AOutdated: Boolean): TAtlasSprintReport;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasSprintReport);
  Result.BoardId := 'b1';
  Result.SprintId := 's1';
  Result.Outdated := AOutdated;
  SetLength(Result.Points, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result.Points[mIndex].Day := Trunc(AFirst) + mIndex;
    Result.Points[mIndex].Value := AValues[mIndex];
  end;
end;

{ TAtlasSprintReportTests }

procedure TAtlasSprintReportTests.SetUp;
begin
  FView := ViewAt(DayOf(31, 10) + 0.5);
end;

procedure TAtlasSprintReportTests.TearDown;
begin
  FView := Default(TAtlasSprintView);
end;

procedure TAtlasSprintReportTests.ExpectActual(const AExpected: array of Double);
var
  mIndex: Integer;
begin
  Assert.AreEqual(Integer(Length(AExpected)), Integer(Length(FView.Actual)), 'Tage');
  for mIndex := 0 to High(AExpected) do
  begin
    Assert.AreEqual(AExpected[mIndex], FView.Actual[mIndex], cDelta, 'Tag ' + IntToStr(mIndex));
  end;
end;

procedure TAtlasSprintReportTests.ExpectOwn(const AReport: TAtlasSprintReport; const AWhy: string);
begin
  Assert.IsFalse(TAtlasSprintReportCurve.Apply(FView, AReport), AWhy);
  Assert.IsFalse(FView.FromReport, AWhy);
  ExpectActual([10, 10, 9, 9, 8, 8]);
  Assert.AreEqual(Double(10), FView.Ideal[0], cDelta, AWhy);
end;

procedure TAtlasSprintReportTests.FreshReportReplacesCurve;
begin
  ExpectActual([10, 10, 9, 9, 8, 8]);
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [12, 11, 7], False)));
  Assert.IsTrue(FView.FromReport);
  // Beginn und Montag 12, Dienstag 11, ab Mittwoch 7: Nach dem letzten Wert hat sich nichts geändert.
  ExpectActual([12, 12, 11, 7, 7, 7]);
  Assert.AreEqual(11, Integer(Length(FView.Ideal)));
  Assert.AreEqual(Double(12), FView.Ideal[0], cDelta);
  Assert.AreEqual(Double(6), FView.Ideal[5], cDelta);
  Assert.AreEqual(Double(0), FView.Ideal[10], cDelta);
end;

procedure TAtlasSprintReportTests.RemovedIssueLowersCurve;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := Snapshot;
  mSnapshot.Cards := Copy(mSnapshot.Cards, 2, 7);
  FView := TAtlasTrackerSprint.View(mSnapshot, TAtlasSprintCalendar.WorkWeek, DayOf(29, 10) + 0.5, nil);
  ExpectActual([7, 7, 7, 7]);
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [8, 8, 7], False)));
  ExpectActual([8, 8, 8, 7]);
  Assert.AreEqual(Double(0), FView.TeamDone, cDelta, 'keine Karte erledigt');
end;

procedure TAtlasSprintReportTests.WeekendBelongsToNextWorkDay;
begin
  FView := ViewAt(DayOf(3, 11) + 0.5);
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [10, 10, 10, 10, 8, 6], False)));
  Assert.AreEqual(Double(8), FView.Actual[5], cDelta, 'Freitag');
  Assert.AreEqual(Double(6), FView.Actual[6], cDelta, 'Montag mit dem Wert vom Samstag');
end;

procedure TAtlasSprintReportTests.OutdatedDropsLastDayAndContinues;
begin
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [12, 11, 3], True)));
  // Bis Dienstag aus dem Bericht; der Mittwoch (3) zählt nicht, ab da die eigene Rechnung.
  ExpectActual([12, 12, 11, 9, 8, 8]);
  Assert.IsTrue(FView.FromReport);
  Assert.AreEqual(Double(12), FView.Ideal[0], cDelta);
end;

procedure TAtlasSprintReportTests.OutdatedUpToTodayNeedsNoJoin;
begin
  // Sonnabend: der letzte Arbeitstag ist Freitag, und den deckt der vorletzte Wert.
  FView := ViewAt(DayOf(1, 11) + 0.5);
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [40, 39, 38, 37, 36, 20], True)));
  ExpectActual([40, 40, 39, 38, 37, 36]);
end;

procedure TAtlasSprintReportTests.OutdatedSingleDayKeepsOwn;
begin
  ExpectOwn(ReportOf(DayOf(27, 10), [10], True), 'nur der letzte Tag');
end;

procedure TAtlasSprintReportTests.UnitMismatchKeepsOwn;
var
  mReport: TAtlasSprintReport;
begin
  mReport := ReportOf(DayOf(27, 10), [12, 11, 9], True);
  mReport.Hours := True;
  ExpectOwn(mReport, 'Stunden gegen Anzahl');
  ExpectOwn(ReportOf(DayOf(27, 10), [30, 19, 9], True), '19 gegen 9 ist mehr als das Doppelte');
  ExpectOwn(ReportOf(DayOf(27, 10), [5, 4, 4], True), '4 gegen 9 ist weniger als die Hälfte');
  // Genau das Doppelte geht noch, und mit Punkten passen auch Stunden.
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [18, 18, 9], True)));
  SetUp;
  FView.UsesPoints := True;
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, mReport), 'Stunden gegen Schätzung');
end;

procedure TAtlasSprintReportTests.ZeroJoinsOnlyZero;
begin
  ExpectOwn(ReportOf(DayOf(27, 10), [12, 0, 0], True), '0 gegen 9');
  FView.Actual := TArray<Double>.Create(10, 10, 0, 0, 0, 0);
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [12, 0, 0], True)));
  ExpectActual([12, 12, 0, 0, 0, 0]);
end;

procedure TAtlasSprintReportTests.OtherSprintStartKeepsOwn;
begin
  ExpectOwn(ReportOf(DayOf(23, 10), [12, 11, 10, 9, 8, 7], False), 'vier Tage davor');
  ExpectOwn(ReportOf(DayOf(31, 10), [12, 11], False), 'vier Tage danach');
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(24, 10), [12, 11, 10, 9, 8], False)),
    'drei Tage davor');
  ExpectActual([12, 9, 8, 8, 8, 8]);
  SetUp;
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(30, 10), [12, 11], False)), 'drei Tage danach');
  ExpectActual([12, 12, 12, 12, 12, 11]);
end;

procedure TAtlasSprintReportTests.WithoutRangeOrPointsKeepsOwn;
var
  mReport: TAtlasSprintReport;
begin
  ExpectOwn(Default(TAtlasSprintReport), 'ohne Werte');
  mReport := ReportOf(DayOf(27, 10), [12, 11], False);
  FView.Known := False;
  ExpectOwn(mReport, 'ohne Zeitraum');
  FView.Known := True;
  FView.DayCount := 0;
  ExpectOwn(mReport, 'ohne Tage');
end;

procedure TAtlasSprintReportTests.PreviousIsRescaled;
begin
  FView := ViewWithPrevious;
  Assert.AreEqual(Double(10), FView.Previous[0], cDelta);
  Assert.AreEqual(Double(5), FView.Previous[5], cDelta);
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [12, 11, 9], False)));
  Assert.AreEqual(Double(12), FView.Previous[0], cDelta);
  Assert.AreEqual(Double(6), FView.Previous[5], cDelta);
  Assert.AreEqual(Double(0), FView.Previous[10], cDelta);
  Assert.AreEqual(Double(2), FView.PreviousDone, cDelta, 'Zahl des Vorsprints bleibt');
end;

procedure TAtlasSprintReportTests.EmptyStartTakesFirstWork;
begin
  FView := ViewWithPrevious;
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [0, 12, 12, 11, 9], False)));
  ExpectActual([0, 0, 12, 12, 11, 9]);
  Assert.AreEqual(Double(12), FView.Ideal[0], cDelta);
  Assert.AreEqual(Double(6), FView.Ideal[5], cDelta);
  Assert.AreEqual(Double(12), FView.Previous[0], cDelta);
  Assert.AreEqual(Double(6), FView.Previous[5], cDelta);
end;

procedure TAtlasSprintReportTests.NothingToDoKeepsOwn;
begin
  ExpectOwn(ReportOf(DayOf(27, 10), [0, 0, 0, 0, 0], False), 'nur Nullen');
end;

procedure TAtlasSprintReportTests.NumbersStayFromCards;
begin
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [30, 20, 15], False)));
  Assert.AreEqual(Double(10), FView.Total, cDelta);
  Assert.AreEqual(Double(2), FView.TeamDone, cDelta);
  Assert.AreEqual(Double(8), FView.TeamLeft, cDelta);
  Assert.AreEqual(Double(2), FView.DoneToday, cDelta);
  Assert.AreEqual(5, FView.Today);
end;

procedure TAtlasSprintReportTests.CopiesKeepTheirCurve;
var
  mCopy: TAtlasSprintView;
begin
  mCopy := FView;
  Assert.IsTrue(TAtlasSprintReportCurve.Apply(FView, ReportOf(DayOf(27, 10), [12, 11, 9], False)));
  Assert.AreEqual(Double(10), mCopy.Actual[0], cDelta);
  Assert.AreEqual(Double(10), mCopy.Ideal[0], cDelta);
end;

procedure TAtlasSprintReportTests.JsonRoundTripAndGarbage;
var
  mReport, mRead: TAtlasSprintReport;
  mJson: string;
begin
  mReport := ReportOf(DayOf(27, 10), [12, 10.5], True);
  mReport.Hours := True;
  mJson := TAtlasSprintReportCurve.ToJson(mReport);
  Assert.IsTrue(TAtlasSprintReportCurve.FromJson(mJson, mRead));
  Assert.IsTrue(mRead.Fits('b1', 's1'));
  Assert.IsTrue(mRead.Hours);
  Assert.IsTrue(mRead.Outdated);
  Assert.AreEqual(2, Integer(Length(mRead.Points)));
  Assert.AreEqual(mReport.Points[1].Day, mRead.Points[1].Day);
  Assert.AreEqual(Double(10.5), mRead.Points[1].Value, cDelta);
  Assert.IsFalse(TAtlasSprintReportCurve.FromJson(mJson.Replace('"version":1', '"version":2'), mRead), 'Fassung');
  Assert.AreEqual(0, Integer(Length(mRead.Points)));
  Assert.IsFalse(TAtlasSprintReportCurve.FromJson(mJson.Replace('10.5', '"x"'), mRead), 'Wert ist Text');
  Assert.IsFalse(TAtlasSprintReportCurve.FromJson(mJson.Replace(',10.5', ''), mRead), 'Tag ohne Wert');
  Assert.IsFalse(TAtlasSprintReportCurve.FromJson(mJson.Replace(IntToStr(mReport.Points[0].Day), '99999999999'), mRead),
    'Tag außerhalb von Integer');
  Assert.AreEqual('', mRead.BoardId);
  Assert.IsFalse(TAtlasSprintReportCurve.FromJson('kaputt', mRead));
  Assert.IsFalse(TAtlasSprintReportCurve.FromJson('[]', mRead));
  Assert.IsFalse(TAtlasSprintReportCurve.FromJson('{"version":1,"board":"b1","sprint":"s1"}', mRead), 'ohne Tage');
end;

procedure TAtlasSprintReportTests.FitsBoardAndSprint;
var
  mReport: TAtlasSprintReport;
begin
  mReport := ReportOf(DayOf(27, 10), [12], False);
  Assert.IsTrue(mReport.Fits('B1', 'S1'));
  Assert.IsFalse(mReport.Fits('b2', 's1'), 'anderes Board');
  Assert.IsFalse(mReport.Fits('b1', 's2'), 'anderer Sprint');
  mReport.Points := nil;
  Assert.IsFalse(mReport.Fits('b1', 's1'), 'ohne Werte');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSprintReportTests);

end.
