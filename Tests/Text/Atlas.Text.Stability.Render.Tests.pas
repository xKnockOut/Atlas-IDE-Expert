unit Atlas.Text.Stability.Render.Tests;

// Tests für Atlas.Text.Stability.Render (#4016): Abschnitt „Stabilität je Version“ der Auswertung des
// Diagnosepakets, deutsch und englisch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  TStabilityRenderTests = class
  public
    [Test]
    procedure SectionListsVersionsWithColumns;
    [Test]
    procedure SectionCountsDaysInTheGivenTime;
    [Test]
    procedure SectionInEnglish;
    [Test]
    procedure EmptyBookSaysSo;
    [Test]
    procedure BrokenBookNamesSkippedLines;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Stability.Contract,
  Atlas.Text.Stability.Render;

function Event(AKind: TStabilityKind; ADay: Integer; const AVersion: string): TStabilityEvent;
begin
  Result := Default(TStabilityEvent);
  Result.Kind := AKind;
  Result.TimeUtc := EncodeDate(2026, 12, ADay) + 0.5;
  Result.AtlasVersion := AVersion;
  Result.DelphiVersion := 'Delphi 12';
  Result.DurationMs := 2500;
end;

function SampleRead: TStabilityRead;
begin
  Result := Default(TStabilityRead);
  Result.Events := [Event(TStabilityKind.Crash, 10, '2.5.0-rc.2'), Event(TStabilityKind.Crash, 11, '2.5.0-rc.2'),
    Event(TStabilityKind.Hang, 11, '2.5.0-rc.2'), Event(TStabilityKind.Hang, 13, '2.5.0-rc.3')];
  Result.Skipped := 1;
end;

procedure TStabilityRenderTests.SectionListsVersionsWithColumns;
var
  mText: string;
begin
  mText := TStabilityRender.Section(SampleRead, False);
  Assert.IsTrue(mText.Contains('### Stabilität je Version'), mText);
  Assert.IsTrue(mText.Contains('| Version | Tage | Abstürze | Hänger > 1 s | Abschaltungen | Server neu | ' +
    'Compilerfehler |'), mText);
  Assert.IsTrue(mText.Contains('| 2.5.0-rc.2 · Delphi 12 | 2 | 2 | 1 | 0 | 0 | 0 |'), mText);
  Assert.IsTrue(mText.Contains('| 2.5.0-rc.3 · Delphi 12 | 1 | 0 | 1 | 0 | 0 | 0 |'), mText);
  Assert.IsTrue(mText.IndexOf('rc.2 ·') < mText.IndexOf('rc.3 ·'), mText);
  Assert.IsTrue(mText.Contains('4 Ereignisse'), mText);
  Assert.IsTrue(mText.Contains('1 beschädigte Zeile'), mText);
end;

procedure TStabilityRenderTests.SectionCountsDaysInTheGivenTime;
var
  mRead: TStabilityRead;
  mText: string;
begin
  // 23:30 UTC am 10.12. ist mit einer Stunde Abstand schon der 11.12.
  mRead := Default(TStabilityRead);
  mRead.Events := [Event(TStabilityKind.Hang, 10, '2.6.0'), Event(TStabilityKind.Hang, 11, '2.6.0')];
  mRead.Events[0].TimeUtc := EncodeDate(2026, 12, 10) + 23.5 / 24;
  mText := TStabilityRender.Section(mRead, False);
  Assert.IsTrue(mText.Contains('| 2.6.0 · Delphi 12 | 2 | 0 | 2 |'), mText);
  mText := TStabilityRender.Section(mRead, False, 1 / 24);
  Assert.IsTrue(mText.Contains('| 2.6.0 · Delphi 12 | 1 | 0 | 2 |'), mText);
end;

procedure TStabilityRenderTests.SectionInEnglish;
var
  mText: string;
begin
  mText := TStabilityRender.Section(SampleRead, True);
  Assert.IsTrue(mText.Contains('### Stability per version'), mText);
  Assert.IsTrue(mText.Contains('| Version | Days | Crashes | Hangs > 1 s | Trips | Server restarts | ' +
    'Compiler errors |'), mText);
  Assert.IsTrue(mText.Contains('4 events'), mText);
end;

procedure TStabilityRenderTests.EmptyBookSaysSo;
var
  mText: string;
begin
  mText := TStabilityRender.Section(Default(TStabilityRead), False);
  Assert.IsTrue(mText.Contains('### Stabilität je Version'), mText);
  Assert.IsTrue(mText.Contains('Keine Ereignisse'), mText);
  Assert.IsFalse(mText.Contains('| Version |'), mText);
  Assert.IsFalse(mText.Contains('beschädigt'), mText);
end;

procedure TStabilityRenderTests.BrokenBookNamesSkippedLines;
var
  mRead: TStabilityRead;
  mText: string;
begin
  mRead := Default(TStabilityRead);
  mRead.Skipped := 3;
  mText := TStabilityRender.Section(mRead, False);
  Assert.IsTrue(mText.Contains('Keine Ereignisse'), mText);
  Assert.IsTrue(mText.Contains('3 beschädigte Zeilen'), mText);
  Assert.IsFalse(mText.Contains('| Version |'), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TStabilityRenderTests);

end.
