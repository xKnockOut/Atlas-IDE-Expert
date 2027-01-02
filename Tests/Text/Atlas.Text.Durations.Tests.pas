/// <summary>Tests zu Atlas.Text.Durations: Dauer in Stunden und Minuten.</summary>
unit Atlas.Text.Durations.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Runden, Anzeigen und Lesen einer Dauer.</summary>
  [TestFixture]
  TTextDurationsTests = class
  public
    /// <summary>Kaufmännisch auf den Schritt, mindestens einer.</summary>
    [Test]
    procedure MinutesRoundToStep;
    /// <summary>Uhr und Kurzform.</summary>
    [Test]
    procedure ClockAndPresentation;
    /// <summary>Ausgeschriebene Form.</summary>
    [Test]
    procedure DurationText;
    /// <summary>Eingaben mit und ohne Einheit, deutsch und englisch; Unlesbares gilt nicht.</summary>
    [Test]
    procedure ParseDuration;
    /// <summary>#4629: Stunden, deren Minuten nicht in die Zahl passen, sind keine Dauer.</summary>
    [Test]
    procedure HugeHoursAreRejected;
  end;

implementation

uses
  Atlas.Text.Durations;

{ TTextDurationsTests }

procedure TTextDurationsTests.MinutesRoundToStep;
begin
  Assert.AreEqual(0, TTextDurations.Minutes(0, 5));
  Assert.AreEqual(5, TTextDurations.Minutes(1, 5), 'mindestens ein Schritt');
  Assert.AreEqual(5, TTextDurations.Minutes(7 * 60, 5));
  Assert.AreEqual(10, TTextDurations.Minutes(7 * 60 + 30, 5), 'halb wird aufgerundet');
  Assert.AreEqual(85, TTextDurations.Minutes(87 * 60, 5));
  Assert.AreEqual(90, TTextDurations.Minutes(88 * 60, 5));
  Assert.AreEqual(87, TTextDurations.Minutes(87 * 60 + 10, 1));
  Assert.AreEqual(45, TTextDurations.Minutes(50 * 60, 15), '50 min auf 15 Minuten');
end;

procedure TTextDurationsTests.ClockAndPresentation;
begin
  Assert.AreEqual('1:25', TTextDurations.ClockText(85 * 60 + 59));
  Assert.AreEqual('0:00', TTextDurations.ClockText(59));
  Assert.AreEqual('12:05', TTextDurations.ClockText(12 * 3600 + 5 * 60));
  Assert.AreEqual('1h 25m', TTextDurations.Presentation(85));
  Assert.AreEqual('45m', TTextDurations.Presentation(45));
  Assert.AreEqual('2h', TTextDurations.Presentation(120));
  Assert.AreEqual('', TTextDurations.Presentation(0));
end;

procedure TTextDurationsTests.DurationText;
begin
  Assert.AreEqual('', TTextDurations.DurationText(0));
  Assert.AreEqual('25 min', TTextDurations.DurationText(25));
  Assert.AreEqual('2 h', TTextDurations.DurationText(120));
  Assert.AreEqual('1 h 25 min', TTextDurations.DurationText(85));
end;

procedure TTextDurationsTests.ParseDuration;
var
  mMinutes: Integer;
begin
  Assert.IsTrue(TTextDurations.ParseDuration('1:25', mMinutes));
  Assert.AreEqual(85, mMinutes);
  Assert.IsTrue(TTextDurations.ParseDuration('85', mMinutes));
  Assert.AreEqual(85, mMinutes);
  Assert.IsTrue(TTextDurations.ParseDuration('85 min', mMinutes));
  Assert.AreEqual(85, mMinutes);
  Assert.IsTrue(TTextDurations.ParseDuration('1 h 25 min', mMinutes));
  Assert.AreEqual(85, mMinutes);
  Assert.IsTrue(TTextDurations.ParseDuration('1h 25m', mMinutes));
  Assert.AreEqual(85, mMinutes);
  Assert.IsTrue(TTextDurations.ParseDuration('1,5 h', mMinutes));
  Assert.AreEqual(90, mMinutes);
  Assert.IsTrue(TTextDurations.ParseDuration('2 Std', mMinutes));
  Assert.AreEqual(120, mMinutes);
  Assert.IsTrue(TTextDurations.ParseDuration('2 hours 30 minutes', mMinutes), 'englische Einheiten');
  Assert.AreEqual(150, mMinutes);
  Assert.IsTrue(TTextDurations.ParseDuration('1 hour', mMinutes));
  Assert.AreEqual(60, mMinutes);
  Assert.IsFalse(TTextDurations.ParseDuration('', mMinutes));
  Assert.IsFalse(TTextDurations.ParseDuration('0', mMinutes));
  Assert.IsFalse(TTextDurations.ParseDuration('1:75', mMinutes));
  Assert.IsFalse(TTextDurations.ParseDuration('viel', mMinutes));
  Assert.IsFalse(TTextDurations.ParseDuration('3 Tage', mMinutes));
  Assert.IsFalse(TTextDurations.ParseDuration('999 h', mMinutes), 'über eine Woche');
  Assert.AreEqual(0, mMinutes);
end;

procedure TTextDurationsTests.HugeHoursAreRejected;
var
  mMinutes: Integer;
begin
  Assert.IsFalse(TTextDurations.ParseDuration('71582789:00', mMinutes));
  Assert.IsFalse(TTextDurations.ParseDuration('35791394:08', mMinutes), 'eine Minute zu viel');
  Assert.IsFalse(TTextDurations.ParseDuration('35791394:07', mMinutes), 'passt in die Zahl, ist aber zu lang');
  Assert.IsFalse(TTextDurations.ParseDuration('71582789 h', mMinutes), 'auch mit Einheit');
  Assert.AreEqual(0, mMinutes);
end;

initialization
  TDUnitX.RegisterTestFixture(TTextDurationsTests);

end.
