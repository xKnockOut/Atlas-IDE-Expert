unit Atlas.Text.Stability.Summary.Tests;

// Tests für Atlas.Text.Stability.Summary (#4016): Ereignisse je Tag (Ortszeit, leere Tage, Versionsgrenzen), je
// Version (Spalten der Tabelle), Filter nach Zeitraum, Version und Art, Ereignisse eines Tages.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  TStabilitySummaryTests = class
  public
    [Test]
    procedure DaysCountKindsPerLocalDay;
    [Test]
    procedure DaysIncludeEmptyDaysOfTheRange;
    [Test]
    procedure DaysMarkVersionStart;
    [Test]
    procedure VersionsCountTheColumns;
    [Test]
    procedure VersionsInOrderOfFirstEvent;
    [Test]
    procedure FilterByDaysVersionAndKind;
    [Test]
    procedure OfDayNewestFirst;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Text.Stability.Contract,
  Atlas.Text.Stability.Summary;

const
  cHour = 1 / 24;

function Event(AKind: TStabilityKind; ATimeUtc: TDateTime; const AVersion: string): TStabilityEvent;
begin
  Result := Default(TStabilityEvent);
  Result.Kind := AKind;
  Result.TimeUtc := ATimeUtc;
  Result.AtlasVersion := AVersion;
  Result.DelphiVersion := 'Delphi 12';
end;

function Hang(ATimeUtc: TDateTime; ADurationMs: Integer): TStabilityEvent;
begin
  Result := Event(TStabilityKind.Hang, ATimeUtc, '2.5.0-rc.3');
  Result.DurationMs := ADurationMs;
end;

function Day(ADay: Word): TDateTime;
begin
  Result := EncodeDate(2026, 12, ADay);
end;

procedure TStabilitySummaryTests.DaysCountKindsPerLocalDay;
var
  mDays: TArray<TStabilityDay>;
begin
  mDays := TStabilitySummary.Days([Hang(Day(14) + 23.5 * cHour, 2000), Hang(Day(15) + 10 * cHour, 1500),
    Event(TStabilityKind.Crash, Day(14) + 12 * cHour, '2.5.0-rc.3')], Day(14), Day(15), cHour);
  Assert.AreEqual(2, Integer(Length(mDays)));
  Assert.AreEqual(Day(14), mDays[0].Day);
  Assert.AreEqual(1, mDays[0].Counts[TStabilityKind.Crash]);
  Assert.AreEqual(0, mDays[0].Counts[TStabilityKind.Hang]);
  Assert.AreEqual(2, mDays[1].Counts[TStabilityKind.Hang]);
  Assert.AreEqual(2, mDays[1].Total);
end;

procedure TStabilitySummaryTests.DaysIncludeEmptyDaysOfTheRange;
var
  mDays: TArray<TStabilityDay>;
begin
  mDays := TStabilitySummary.Days([Hang(Day(12) + 0.5, 2000), Hang(Day(16) + 0.5, 2000)], Day(10), Day(16), 0);
  Assert.AreEqual(7, Integer(Length(mDays)));
  Assert.AreEqual(0, mDays[0].Total);
  Assert.AreEqual('', mDays[0].Version);
  Assert.AreEqual(1, mDays[2].Total);
  Assert.AreEqual(0, mDays[3].Total);
  Assert.AreEqual('2.5.0-rc.3', mDays[3].Version);
  Assert.AreEqual(1, mDays[6].Total);
  Assert.AreEqual(0, Integer(Length(TStabilitySummary.Days(nil, Day(16), Day(10), 0))));
end;

procedure TStabilitySummaryTests.DaysMarkVersionStart;
var
  mDays: TArray<TStabilityDay>;
begin
  mDays := TStabilitySummary.Days([Event(TStabilityKind.Hang, Day(10) + 0.5, '2.5.0-rc.2'),
    Event(TStabilityKind.Hang, Day(11) + 0.5, '2.5.0-rc.2'), Event(TStabilityKind.Hang, Day(13) + 0.5, '2.5.0-rc.3'),
    Event(TStabilityKind.Hang, Day(14) + 0.5, '2.5.0-rc.3')], Day(10), Day(14), 0);
  Assert.IsFalse(mDays[0].VersionStart);
  Assert.IsFalse(mDays[1].VersionStart);
  Assert.IsFalse(mDays[2].VersionStart);
  Assert.IsTrue(mDays[3].VersionStart);
  Assert.AreEqual('2.5.0-rc.3', mDays[3].Version);
  Assert.IsFalse(mDays[4].VersionStart);
end;

procedure TStabilitySummaryTests.VersionsCountTheColumns;
var
  mVersions: TArray<TStabilityVersion>;
  mServer: TStabilityEvent;
begin
  mServer := Event(TStabilityKind.ServerCrash, Day(11) + 0.5, '2.5.0-rc.3');
  mServer.Count := 3;
  mVersions := TStabilitySummary.Versions([Event(TStabilityKind.Crash, Day(10) + 0.5, '2.5.0-rc.3'),
    Hang(Day(10) + 0.6, 2100), Hang(Day(10) + 0.7, 1000), Event(TStabilityKind.Trip, Day(11) + 0.5, '2.5.0-rc.3'),
    Event(TStabilityKind.Brake, Day(11) + 0.5, '2.5.0-rc.3'),
    mServer, Event(TStabilityKind.ServerCrash, Day(11) + 0.6, '2.5.0-rc.3'),
    Event(TStabilityKind.CompilerInternal, Day(12) + 0.5, '2.5.0-rc.3')], 0);
  Assert.AreEqual(1, Integer(Length(mVersions)));
  Assert.AreEqual('2.5.0-rc.3', mVersions[0].Version);
  Assert.AreEqual('Delphi 12', mVersions[0].Delphi);
  Assert.AreEqual(3, mVersions[0].Days);
  Assert.AreEqual(1, mVersions[0].Crashes);
  Assert.AreEqual(1, mVersions[0].LongHangs);
  Assert.AreEqual(1, mVersions[0].Trips);
  Assert.AreEqual(4, mVersions[0].ServerRestarts);
  Assert.AreEqual(1, mVersions[0].CompilerErrors);
end;

procedure TStabilitySummaryTests.VersionsInOrderOfFirstEvent;
var
  mVersions: TArray<TStabilityVersion>;
  mDelphi13: TStabilityEvent;
begin
  mDelphi13 := Event(TStabilityKind.Crash, Day(12) + 0.5, '2.5.0-rc.3');
  mDelphi13.DelphiVersion := 'Delphi 13';
  mVersions := TStabilitySummary.Versions([Event(TStabilityKind.Crash, Day(13) + 0.5, '2.5.0-rc.3'), mDelphi13,
    Event(TStabilityKind.Crash, Day(10) + 0.5, '2.5.0-rc.2')], 0);
  Assert.AreEqual(3, Integer(Length(mVersions)));
  Assert.AreEqual('2.5.0-rc.2', mVersions[0].Version);
  Assert.AreEqual('Delphi 13', mVersions[1].Delphi);
  Assert.AreEqual('Delphi 12', mVersions[2].Delphi);
  Assert.AreEqual(0, Integer(Length(TStabilitySummary.Versions(nil, 0))));
end;

procedure TStabilitySummaryTests.FilterByDaysVersionAndKind;
var
  mEvents: TArray<TStabilityEvent>;
  mFilter: TStabilityFilter;
  mNow: TDateTime;
begin
  mNow := Day(20) + 0.5;
  mEvents := [Hang(Day(1), 2000), Hang(Day(15), 2000), Event(TStabilityKind.Crash, Day(16), '2.5.0-rc.3'),
    Event(TStabilityKind.Crash, Day(17), '2.5.0-rc.2')];
  mFilter := Default(TStabilityFilter);
  Assert.AreEqual(4, Integer(Length(TStabilitySummary.Filter(mEvents, mFilter, mNow))));
  mFilter.Days := 7;
  Assert.AreEqual(3, Integer(Length(TStabilitySummary.Filter(mEvents, mFilter, mNow))));
  mFilter.Version := '2.5.0-rc.3';
  Assert.AreEqual(2, Integer(Length(TStabilitySummary.Filter(mEvents, mFilter, mNow))));
  mFilter.Kinds := [TStabilityKind.Crash];
  mEvents := TStabilitySummary.Filter(mEvents, mFilter, mNow);
  Assert.AreEqual(1, Integer(Length(mEvents)));
  Assert.AreEqual(Day(16), mEvents[0].TimeUtc);
end;

procedure TStabilitySummaryTests.OfDayNewestFirst;
var
  mEvents: TArray<TStabilityEvent>;
begin
  mEvents := TStabilitySummary.OfDay([Hang(Day(15) + 11 * cHour, 2000), Hang(Day(15) + 16 * cHour, 2100),
    Hang(Day(14) + 23.5 * cHour, 3000), Hang(Day(16) + 1 * cHour, 4000)], Day(15), cHour);
  Assert.AreEqual(3, Integer(Length(mEvents)));
  Assert.AreEqual(Int64(2100), mEvents[0].DurationMs);
  Assert.AreEqual(Int64(2000), mEvents[1].DurationMs);
  Assert.AreEqual(Int64(3000), mEvents[2].DurationMs);
end;

initialization
  TDUnitX.RegisterTestFixture(TStabilitySummaryTests);

end.
