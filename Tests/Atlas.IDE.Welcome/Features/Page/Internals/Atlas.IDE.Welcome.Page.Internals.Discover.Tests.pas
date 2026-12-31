unit Atlas.IDE.Welcome.Page.Internals.Discover.Tests;

// Karte „Entdecken“ (#757): „Zuletzt vor …“ nach Kalendertagen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasDiscoverAgesTests = class
  public
    [Test]
    procedure AgeTextsFollowCalendarDays;
    [Test]
    procedure UsageWithoutDateHasNoAge;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Internals.Discover;

{ TAtlasDiscoverAgesTests }

procedure TAtlasDiscoverAgesTests.AgeTextsFollowCalendarDays;

  procedure Check(ALastUsed, ANow: TDateTime; AKind: TAtlasDiscoverAgeKind; ACount: Integer; const AMessage: string);
  var
    mAge: TAtlasDiscoverAge;
  begin
    mAge := TAtlasDiscoverAges.AgeOf(ALastUsed, ANow);
    Assert.AreEqual<TAtlasDiscoverAgeKind>(AKind, mAge.Kind, AMessage);
    Assert.AreEqual(ACount, Integer(mAge.Count), AMessage);
  end;

var
  mNow_: TDateTime;
begin
  mNow_ := EncodeDate(2026, 10, 15) + EncodeTime(9, 0, 0, 0);
  Check(0, mNow_, TAtlasDiscoverAgeKind.Never, 0, 'nie');
  Check(mNow_ - 1 / 24, mNow_, TAtlasDiscoverAgeKind.Today, 0, 'heute');
  Check(EncodeDate(2026, 10, 14) + EncodeTime(23, 0, 0, 0), mNow_, TAtlasDiscoverAgeKind.Yesterday, 1, 'gestern');
  Check(mNow_ - 5, mNow_, TAtlasDiscoverAgeKind.Days, 5, 'Tage');
  Check(mNow_ - 13, mNow_, TAtlasDiscoverAgeKind.Days, 13, 'Tage');
  Check(mNow_ - 21, mNow_, TAtlasDiscoverAgeKind.Weeks, 3, 'vor 3 Wochen');
  Check(mNow_ - 59, mNow_, TAtlasDiscoverAgeKind.Weeks, 8, 'Wochen');
  Check(mNow_ - 95, mNow_, TAtlasDiscoverAgeKind.Months, 3, 'Monate');
  Check(mNow_ - 400, mNow_, TAtlasDiscoverAgeKind.Years, 1, 'Jahr');
  Check(mNow_ + 1, mNow_, TAtlasDiscoverAgeKind.Today, 0, 'Uhr zurückgestellt');
end;

procedure TAtlasDiscoverAgesTests.UsageWithoutDateHasNoAge;
begin
  Assert.AreEqual<TAtlasDiscoverAgeKind>(TAtlasDiscoverAgeKind.None,
    TAtlasDiscoverAges.UsageAge(False, 0, 0, 46000).Kind, 'ohne Zählung');
  Assert.AreEqual<TAtlasDiscoverAgeKind>(TAtlasDiscoverAgeKind.Never,
    TAtlasDiscoverAges.UsageAge(True, 0, 0, 46000).Kind, 'nie benutzt');
  Assert.AreEqual<TAtlasDiscoverAgeKind>(TAtlasDiscoverAgeKind.None,
    TAtlasDiscoverAges.UsageAge(True, 3, 0, 46000).Kind, 'gezählt ohne Datum');
  Assert.AreEqual<TAtlasDiscoverAgeKind>(TAtlasDiscoverAgeKind.Yesterday,
    TAtlasDiscoverAges.UsageAge(True, 3, 45999, 46000).Kind, 'gestern');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDiscoverAgesTests);

end.
