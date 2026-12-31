/// <summary>Tests zur Woche aus eigenen Zeitbuchungen (#2441): Montag, Zeilen, Summen und Reihenfolge.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.TimeWeek.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Tests von TAtlasTimeWeekPlan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTimeWeekPlanTests = class
  private
    /// <summary>Buchungen der Tests.</summary>
    FRead: TAtlasTrackerTimeRead;
    /// <summary>Zuletzt gebildete Woche ab Montag, 21.12.2026.</summary>
    FWeek: TAtlasTimeWeek;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Buchung über AMinutes Minuten am ADay. Dezember 2026 zu FRead.</summary>
    procedure Book(ADay: Word; AMinutes: Integer; const AKey, AWorkType: string);
    /// <summary>FWeek aus FRead; AExpected sind Kennung und Arbeitstyp je Zeile („ATL-9/Test“).</summary>
    procedure ExpectRows(const AExpected: array of string);
  public
    /// <summary>Gelesen, noch ohne Buchung; Texte auf Deutsch.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Buchungen und Woche leeren, Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Montag und Sonntag gehören zur selben Woche, auch spät am Abend.</summary>
    [Test]
    procedure MondayOfMondayAndSunday;
    /// <summary>Freitag, 1. Januar 2027, gehört zur Woche ab 28. Dezember 2026.</summary>
    [Test]
    procedure MondayAcrossTheYear;
    /// <summary>Eine Zeile je Issue und Arbeitstyp, Groß- und Kleinschreibung zählt nicht; Titel der ersten Buchung.
    /// </summary>
    [Test]
    procedure OneRowPerIssueAndWorkType;
    /// <summary>Summen je Tag, je Zeile und für die Woche.</summary>
    [Test]
    procedure SumsPerDayRowAndWeek;
    /// <summary>Nach Projekt, dann nach der Nummer, dann nach dem Arbeitstyp.</summary>
    [Test]
    procedure RowsByProjectNumberAndWorkType;
    /// <summary>Vergleich der Kennungen, auch mit Bindestrich im Projekt und ohne Nummer.</summary>
    [Test]
    procedure ComparesKeys;
    /// <summary>Eine Buchung vor oder nach der Woche zählt nicht mit.</summary>
    [Test]
    procedure OtherWeeksDoNotCount;
    /// <summary>Ohne Buchung keine Zeile und Summe 0.</summary>
    [Test]
    procedure EmptyWeek;
    /// <summary>Die Woche weiß, wie viele Buchungen gezählt sind und dass es mehr geben kann.</summary>
    [Test]
    procedure TruncatedIsKept;
    /// <summary>YouTrack liest eigene Zeitbuchungen, GitHub nicht.</summary>
    [Test]
    procedure OnlyYouTrackReads;
    /// <summary>Jeder Grund hat einen Text; keiner nennt ein leeres Issue oder die falsche Wartezeit.</summary>
    [Test]
    procedure ErrorsHaveFittingTexts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.TimeWeek,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

/// <summary>Tag ADay im Dezember 2026; Montag ist der 21.</summary>
function December(ADay: Word): Integer;
begin
  Result := Trunc(EncodeDate(2026, 12, ADay));
end;

{ TAtlasTimeWeekPlanTests }

procedure TAtlasTimeWeekPlanTests.SetUp;
begin
  FRead := Default(TAtlasTrackerTimeRead);
  FRead.Succeeded := True;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTimeWeekPlanTests.TearDown;
begin
  FRead := Default(TAtlasTrackerTimeRead);
  FWeek := Default(TAtlasTimeWeek);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasTimeWeekPlanTests.Book(ADay: Word; AMinutes: Integer; const AKey, AWorkType: string);
var
  mItem: TAtlasTrackerTimeItem;
begin
  mItem := Default(TAtlasTrackerTimeItem);
  mItem.Day := December(ADay);
  mItem.Minutes := AMinutes;
  mItem.Key := AKey;
  mItem.WorkType := AWorkType;
  mItem.Summary := Format('%s am %d.', [AKey, ADay]);
  FRead.Items := FRead.Items + [mItem];
end;

procedure TAtlasTimeWeekPlanTests.ExpectRows(const AExpected: array of string);
var
  mIndex: Integer;
begin
  FWeek := TAtlasTimeWeekPlan.Build(December(21), FRead);
  Assert.AreEqual(December(21), FWeek.Monday);
  Assert.AreEqual(Integer(Length(AExpected)), Integer(Length(FWeek.Rows)), 'Zeilen');
  for mIndex := 0 to High(FWeek.Rows) do
  begin
    Assert.AreEqual(AExpected[mIndex], FWeek.Rows[mIndex].Key + '/' + FWeek.Rows[mIndex].WorkType,
      Format('Zeile %d', [mIndex]));
  end;
end;

procedure TAtlasTimeWeekPlanTests.MondayOfMondayAndSunday;
begin
  Assert.AreEqual(December(21), TAtlasTimeWeekPlan.Monday(EncodeDate(2026, 12, 21)), 'Montag');
  Assert.AreEqual(December(21), TAtlasTimeWeekPlan.Monday(EncodeDate(2026, 12, 23)), 'Mittwoch');
  Assert.AreEqual(December(21), TAtlasTimeWeekPlan.Monday(EncodeDate(2026, 12, 27) + EncodeTime(23, 59, 0, 0)),
    'Sonntag');
  Assert.AreEqual(December(28), TAtlasTimeWeekPlan.Monday(EncodeDate(2026, 12, 28)), 'nächster Montag');
end;

procedure TAtlasTimeWeekPlanTests.MondayAcrossTheYear;
begin
  Assert.AreEqual(December(28), TAtlasTimeWeekPlan.Monday(EncodeDate(2027, 1, 1)));
end;

procedure TAtlasTimeWeekPlanTests.OneRowPerIssueAndWorkType;
begin
  Book(21, 30, 'ATL-9', 'Entwicklung');
  Book(22, 45, 'atl-9', 'entwicklung');
  Book(22, 60, 'ATL-9', 'Test');
  Book(22, 15, 'ATL-9', '');
  ExpectRows(['ATL-9/', 'ATL-9/Entwicklung', 'ATL-9/Test']);
  Assert.AreEqual(75, FWeek.Rows[1].Total);
  Assert.AreEqual('ATL-9 am 21.', FWeek.Rows[1].Summary);
end;

procedure TAtlasTimeWeekPlanTests.SumsPerDayRowAndWeek;
begin
  Book(21, 30, 'ATL-1', '');
  Book(21, 40, 'ATL-2', '');
  Book(21, 5, 'ATL-2', '');
  Book(27, 100, 'ATL-2', '');
  ExpectRows(['ATL-1/', 'ATL-2/']);
  Assert.AreEqual(45, FWeek.Rows[1].Minutes[0], 'Montag, ATL-2');
  Assert.AreEqual(0, FWeek.Rows[1].Minutes[1], 'Dienstag, ATL-2');
  Assert.AreEqual(100, FWeek.Rows[1].Minutes[6], 'Sonntag, ATL-2');
  Assert.AreEqual(145, FWeek.Rows[1].Total, 'ATL-2');
  Assert.AreEqual(75, FWeek.Sums[0], 'Montag');
  Assert.AreEqual(100, FWeek.Sums[6], 'Sonntag');
  Assert.AreEqual(175, FWeek.Total, 'Woche');
end;

procedure TAtlasTimeWeekPlanTests.RowsByProjectNumberAndWorkType;
begin
  Book(21, 10, 'WRK-3', '');
  Book(21, 10, 'ATL-10', 'Test');
  Book(21, 10, 'ATL-10', 'Doku');
  Book(21, 10, 'ATL-9', 'Test');
  ExpectRows(['ATL-9/Test', 'ATL-10/Doku', 'ATL-10/Test', 'WRK-3/']);
end;

procedure TAtlasTimeWeekPlanTests.ComparesKeys;
begin
  Assert.IsTrue(TAtlasTimeWeekPlan.CompareKeys('ATL-9', 'ATL-10') < 0, 'Nummer als Zahl');
  Assert.IsTrue(TAtlasTimeWeekPlan.CompareKeys('ATL-10', 'ATL-9') > 0, 'umgekehrt');
  Assert.IsTrue(TAtlasTimeWeekPlan.CompareKeys('ATL-99', 'WRK-1') < 0, 'erst das Projekt');
  Assert.IsTrue(TAtlasTimeWeekPlan.CompareKeys('A-B-2', 'A-B-10') < 0, 'Bindestrich im Projekt');
  Assert.IsTrue(TAtlasTimeWeekPlan.CompareKeys('ATL-x', 'ATL-y') < 0, 'ohne Nummer nach dem Text');
  Assert.AreEqual(0, TAtlasTimeWeekPlan.CompareKeys('atl-9', 'ATL-9'), 'Schreibweise');
end;

procedure TAtlasTimeWeekPlanTests.OtherWeeksDoNotCount;
begin
  Book(20, 10, 'ATL-1', '');
  Book(28, 10, 'ATL-1', '');
  Book(24, 7, 'ATL-2', '');
  ExpectRows(['ATL-2/']);
  Assert.AreEqual(7, FWeek.Total);
  Assert.AreEqual(1, FWeek.Entries);
end;

procedure TAtlasTimeWeekPlanTests.EmptyWeek;
begin
  ExpectRows([]);
  Assert.AreEqual(0, FWeek.Total);
  Assert.AreEqual(0, FWeek.Entries);
  Assert.IsFalse(FWeek.Truncated);
end;

procedure TAtlasTimeWeekPlanTests.TruncatedIsKept;
begin
  Book(21, 10, 'ATL-1', '');
  Book(22, 10, 'ATL-1', '');
  FRead.Truncated := True;
  ExpectRows(['ATL-1/']);
  Assert.IsTrue(FWeek.Truncated);
  Assert.AreEqual(2, FWeek.Entries);
end;

procedure TAtlasTimeWeekPlanTests.OnlyYouTrackReads;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(TAtlasTimeWeekPlan.ReaderOf(mProvider) <> nil, 'YouTrack');
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(TAtlasTimeWeekPlan.ReaderOf(mProvider) = nil, 'GitHub');
  Assert.IsTrue(TAtlasTimeWeekPlan.ReaderOf(nil) = nil, 'ohne Anbieter');
end;

procedure TAtlasTimeWeekPlanTests.ErrorsHaveFittingTexts;
begin
  Assert.AreEqual('Der Tracker antwortet nicht (Zeitlimit).',
    TAtlasTimeWeekPlan.ErrorText(TAtlasCiFetchError.Timeout), 'die Grenze ist nicht 10 s');
  Assert.AreEqual('Unerwartete Antwort des Trackers.', TAtlasTimeWeekPlan.ErrorText(TAtlasCiFetchError.NotFound),
    'kein Issue nennen');
  Assert.AreEqual('Unerwartete Antwort des Trackers.', TAtlasTimeWeekPlan.ErrorText(TAtlasCiFetchError.Invalid));
  Assert.AreEqual('Kein Tracker oder kein Token für dieses Projekt.',
    TAtlasTimeWeekPlan.ErrorText(TAtlasCiFetchError.NotConfigured));
  Assert.AreEqual('Tracker nicht erreichbar.', TAtlasTimeWeekPlan.ErrorText(TAtlasCiFetchError.Network));
end;

end.
