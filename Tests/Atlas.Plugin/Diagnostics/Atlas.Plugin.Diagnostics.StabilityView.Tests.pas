/// <summary>Tests für Atlas.Plugin.Diagnostics.StabilityView (#4016): Texte je Ereignisart, Statuszeile, Meldungen,
/// Auswahl der Versionen und das Wiederfinden eines Hängers im Reiter „Hänger“.</summary>
unit Atlas.Plugin.Diagnostics.StabilityView.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Text.Stability.Contract;

type
  [TestFixture]
  [Category('Atlas.Plugin')]
  TAtlasStabilityViewTests = class
  private
    FSaved: TAtlasLanguage;
    /// <summary>Ereignis der Art AKind am 15.12.2026 15:42:10 UTC mit Version AVersion.</summary>
    function Event(AKind: TStabilityKind; const AVersion: string): TStabilityEvent;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EveryKindHasItsOwnName;
    [Test]
    procedure CrashNamesTheLastFailedFunctionIfKnown;
    [Test]
    procedure HangNamesFunctionFrameOrNoAtlas;
    [Test]
    procedure TripNamesFunctionAndReason;
    [Test]
    procedure ServerCrashWithoutCauseSaysSo;
    [Test]
    procedure ValueShowsDurationAddressSpaceOrRestarts;
    [Test]
    procedure EnglishUsesADecimalPoint;
    [Test]
    procedure TimeIsLocal;
    [Test]
    procedure DetailsListOnlyKnownValues;
    [Test]
    procedure CrashDetailsShowTheSessionStartInLocalTime;
    [Test]
    procedure SelectionNamesPeriodVersionAndKind;
    [Test]
    procedure VersionNamesAreNewestFirstAndUnique;
    [Test]
    procedure ManyHangsDependsOnTheDays;
    [Test]
    procedure StatusCountsEventsDaysAndVersions;
    [Test]
    procedure StatusUsesSingularForOne;
    [Test]
    procedure ProblemNamesReadErrorOrDamagedLines;
    [Test]
    procedure HangIndexFindsTheSameHang;
    [Test]
    procedure HangIndexIgnoresOtherHangsAndKinds;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.StabilityView;

const
  // Ortszeit des Tests: UTC + 1 Stunde.
  cOffset = 1 / 24;

/// <summary>15.12.2026 15:42:10 UTC.</summary>
function EventTime: TDateTime;
begin
  Result := EncodeDateTime(2026, 12, 15, 15, 42, 10, 0);
end;

/// <summary>Hänger des Diagnosefensters am AAt (Ortszeit) mit ADurationMs.</summary>
function HangEntry(AAt: TDateTime; ADurationMs: Int64): TAtlasHangEntry;
begin
  Result := Default(TAtlasHangEntry);
  Result.At := AAt;
  Result.DurationMs := ADurationMs;
end;

{ TAtlasStabilityViewTests }

procedure TAtlasStabilityViewTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasStabilityViewTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

function TAtlasStabilityViewTests.Event(AKind: TStabilityKind; const AVersion: string): TStabilityEvent;
begin
  Result := Default(TStabilityEvent);
  Result.Kind := AKind;
  Result.TimeUtc := EventTime;
  Result.AtlasVersion := AVersion;
  Result.DelphiVersion := 'Delphi 12';
end;

procedure TAtlasStabilityViewTests.EveryKindHasItsOwnName;
begin
  Assert.AreEqual('Absturz', TAtlasStabilityView.KindText(TStabilityKind.Crash));
  Assert.AreEqual('Hänger', TAtlasStabilityView.KindText(TStabilityKind.Hang));
  Assert.AreEqual('Abschaltung', TAtlasStabilityView.KindText(TStabilityKind.Trip));
  Assert.AreEqual('Bremsung', TAtlasStabilityView.KindText(TStabilityKind.Brake));
  Assert.AreEqual('Server neu', TAtlasStabilityView.KindText(TStabilityKind.ServerCrash));
  Assert.AreEqual('Compilerfehler', TAtlasStabilityView.KindText(TStabilityKind.CompilerInternal));
end;

procedure TAtlasStabilityViewTests.CrashNamesTheLastFailedFunctionIfKnown;
var
  mEvent: TStabilityEvent;
begin
  mEvent := Event(TStabilityKind.Crash, '2.5.0');
  Assert.AreEqual('Sitzung endete ohne Abbau', TAtlasStabilityView.Cause(mEvent));
  mEvent.Feature := 'Designer-Leiste';
  Assert.AreEqual('Sitzung endete ohne Abbau; zuletzt fehlerhafte Funktion Designer-Leiste',
    TAtlasStabilityView.Cause(mEvent));
end;

procedure TAtlasStabilityViewTests.HangNamesFunctionFrameOrNoAtlas;
var
  mEvent: TStabilityEvent;
begin
  mEvent := Event(TStabilityKind.Hang, '2.5.0');
  Assert.AreEqual('ohne Atlas', TAtlasStabilityView.Cause(mEvent));
  mEvent.Detail := 'Atlas.IDE.Base290.bpl+1234';
  Assert.AreEqual('Atlas.IDE.Base290.bpl+1234', TAtlasStabilityView.Cause(mEvent));
  mEvent.Feature := 'Struktur';
  Assert.AreEqual('Struktur', TAtlasStabilityView.Cause(mEvent));
end;

procedure TAtlasStabilityViewTests.TripNamesFunctionAndReason;
var
  mEvent: TStabilityEvent;
begin
  mEvent := Event(TStabilityKind.Trip, '2.5.0');
  mEvent.Feature := 'Struktur';
  Assert.AreEqual('Struktur', TAtlasStabilityView.Cause(mEvent));
  mEvent.Detail := 'EAccessViolation';
  Assert.AreEqual('Struktur: EAccessViolation', TAtlasStabilityView.Cause(mEvent));
end;

procedure TAtlasStabilityViewTests.ServerCrashWithoutCauseSaysSo;
var
  mEvent: TStabilityEvent;
begin
  mEvent := Event(TStabilityKind.ServerCrash, '2.5.0');
  Assert.AreEqual('Ursache unbekannt', TAtlasStabilityView.Cause(mEvent));
  mEvent.Detail := 'Heap beschädigt';
  Assert.AreEqual('Heap beschädigt', TAtlasStabilityView.Cause(mEvent));
end;

procedure TAtlasStabilityViewTests.ValueShowsDurationAddressSpaceOrRestarts;
var
  mEvent: TStabilityEvent;
begin
  mEvent := Event(TStabilityKind.Hang, '2.5.0');
  mEvent.DurationMs := 2140;
  Assert.AreEqual('2,1 s', TAtlasStabilityView.Value(mEvent));
  mEvent.DurationMs := 650;
  Assert.AreEqual('650 ms', TAtlasStabilityView.Value(mEvent));
  mEvent := Event(TStabilityKind.CompilerInternal, '2.5.0');
  Assert.AreEqual('–', TAtlasStabilityView.Value(mEvent));
  mEvent.AddressSpaceMb := 3686;
  Assert.AreEqual('Adressraum 3,6 GB', TAtlasStabilityView.Value(mEvent));
  mEvent := Event(TStabilityKind.ServerCrash, '2.5.0');
  mEvent.Count := 1;
  Assert.AreEqual('–', TAtlasStabilityView.Value(mEvent));
  mEvent.Count := 3;
  Assert.AreEqual('3 Neustarts', TAtlasStabilityView.Value(mEvent));
  Assert.AreEqual('–', TAtlasStabilityView.Value(Event(TStabilityKind.Crash, '2.5.0')));
end;

procedure TAtlasStabilityViewTests.EnglishUsesADecimalPoint;
var
  mEvent: TStabilityEvent;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  mEvent := Event(TStabilityKind.Hang, '2.5.0');
  mEvent.DurationMs := 2140;
  Assert.AreEqual('2.1 s', TAtlasStabilityView.Value(mEvent));
end;

procedure TAtlasStabilityViewTests.TimeIsLocal;
begin
  Assert.AreEqual('15.12. 16:42', TAtlasStabilityView.TimeText(EventTime, cOffset));
  Assert.AreEqual('15.12.', TAtlasStabilityView.DayText(EventTime));
end;

procedure TAtlasStabilityViewTests.DetailsListOnlyKnownValues;
var
  mEvent: TStabilityEvent;
begin
  mEvent := Event(TStabilityKind.Hang, '2.5.0-rc.3');
  mEvent.Feature := 'Struktur';
  mEvent.DurationMs := 2140;
  mEvent.ThresholdMs := 500;
  Assert.AreEqual(string.Join(sLineBreak, TArray<string>.Create('Hänger: Struktur', 'Zeit: 15.12.2026 16:42:10',
    'Version: 2.5.0-rc.3 · Delphi 12', 'Dauer, Stand: 2,1 s (Schwelle 500 ms)')),
    TAtlasStabilityView.Details(mEvent, cOffset));
  mEvent.Detail := 'Atlas.IDE.Base290.bpl+1234';
  Assert.AreEqual(string.Join(sLineBreak, TArray<string>.Create('Hänger: Struktur', 'Zeit: 15.12.2026 16:42:10',
    'Version: 2.5.0-rc.3 · Delphi 12', 'Einzelheit: Atlas.IDE.Base290.bpl+1234',
    'Dauer, Stand: 2,1 s (Schwelle 500 ms)')), TAtlasStabilityView.Details(mEvent, cOffset));
  Assert.AreEqual(string.Join(sLineBreak, TArray<string>.Create('Absturz: Sitzung endete ohne Abbau',
    'Zeit: 15.12.2026 16:42:10', 'Version: 2.5.0 · Delphi 12')),
    TAtlasStabilityView.Details(Event(TStabilityKind.Crash, '2.5.0'), cOffset));
end;

procedure TAtlasStabilityViewTests.CrashDetailsShowTheSessionStartInLocalTime;
var
  mEvent: TStabilityEvent;
  mText: string;
begin
  mEvent := Event(TStabilityKind.Crash, '2.5.0');
  mEvent.Detail := '2026-12-14T23:15:00.000Z';
  mText := TAtlasStabilityView.Details(mEvent, cOffset);
  Assert.IsTrue(mText.Contains('Sitzung begann: 15.12.2026 00:15:00'), mText);
  Assert.IsFalse(mText.Contains('2026-12-14T'), mText);
  mEvent.Detail := 'unbekannt';
  mText := TAtlasStabilityView.Details(mEvent, cOffset);
  Assert.IsTrue(mText.Contains('Einzelheit: unbekannt'), mText);
end;

procedure TAtlasStabilityViewTests.SelectionNamesPeriodVersionAndKind;
var
  mFilter: TStabilityFilter;
begin
  mFilter := Default(TStabilityFilter);
  mFilter.Days := 30;
  Assert.AreEqual('Auswahl: 30 Tage · Alle Versionen · Alle Ereignisse', TAtlasStabilityView.Selection(mFilter));
  mFilter.Days := 7;
  mFilter.Version := '2.6.0';
  mFilter.Kinds := [TStabilityKind.Hang, TStabilityKind.Trip];
  Assert.AreEqual('Auswahl: 7 Tage · 2.6.0 · Hänger, Abschaltung', TAtlasStabilityView.Selection(mFilter));
end;

procedure TAtlasStabilityViewTests.VersionNamesAreNewestFirstAndUnique;
var
  mNames: TArray<string>;
begin
  mNames := TAtlasStabilityView.VersionNames(TArray<TStabilityEvent>.Create(Event(TStabilityKind.Hang, '2.5.0-rc.2'),
    Event(TStabilityKind.Hang, '2.5.0-rc.3'), Event(TStabilityKind.Crash, '2.5.0-rc.2'),
    Event(TStabilityKind.Hang, '')));
  Assert.AreEqual('2.5.0-rc.3|2.5.0-rc.2', string.Join('|', mNames));
  Assert.AreEqual(0, Integer(Length(TAtlasStabilityView.VersionNames(nil))));
end;

procedure TAtlasStabilityViewTests.ManyHangsDependsOnTheDays;
var
  mVersion: TStabilityVersion;
begin
  mVersion := Default(TStabilityVersion);
  mVersion.Days := 4;
  mVersion.LongHangs := 31;
  Assert.IsTrue(TAtlasStabilityView.ManyHangs(mVersion), '31 Hänger in 4 Tagen');
  mVersion.Days := 3;
  mVersion.LongHangs := 9;
  Assert.IsFalse(TAtlasStabilityView.ManyHangs(mVersion), '9 Hänger in 3 Tagen');
  mVersion.Days := 0;
  mVersion.LongHangs := 0;
  Assert.IsFalse(TAtlasStabilityView.ManyHangs(mVersion), 'ohne Ereignis');
end;

procedure TAtlasStabilityViewTests.StatusCountsEventsDaysAndVersions;
var
  mContent: TAtlasStabilityContent;
begin
  mContent := Default(TAtlasStabilityContent);
  mContent.SizeBytes := 41 * 1024;
  mContent.ReadAt := EncodeDateTime(2026, 12, 16, 10, 40, 0, 0);
  Assert.AreEqual('3 Ereignisse · 7 Tage · 2 Versionen · 41 KB · Stand 16.12. 10:40',
    TAtlasStabilityView.Status(mContent, TArray<TStabilityEvent>.Create(Event(TStabilityKind.Hang, '2.5.0-rc.2'),
    Event(TStabilityKind.Hang, '2.5.0-rc.3'), Event(TStabilityKind.Crash, '2.5.0-rc.3')), 7));
end;

procedure TAtlasStabilityViewTests.StatusUsesSingularForOne;
var
  mContent: TAtlasStabilityContent;
begin
  mContent := Default(TAtlasStabilityContent);
  mContent.SizeBytes := 200;
  mContent.ReadAt := EncodeDateTime(2026, 12, 16, 10, 40, 0, 0);
  Assert.AreEqual('1 Ereignis · 30 Tage · 1 Version · 1 KB · Stand 16.12. 10:40',
    TAtlasStabilityView.Status(mContent, TArray<TStabilityEvent>.Create(Event(TStabilityKind.Hang, '2.5.0')), 30));
end;

procedure TAtlasStabilityViewTests.ProblemNamesReadErrorOrDamagedLines;
var
  mContent: TAtlasStabilityContent;
begin
  mContent := Default(TAtlasStabilityContent);
  Assert.AreEqual('', TAtlasStabilityView.Problem(mContent));
  mContent.Read.Skipped := 1;
  Assert.AreEqual('1 beschädigte Zeile im Stabilitätsbuch übersprungen.', TAtlasStabilityView.Problem(mContent));
  mContent.Read.Skipped := 4;
  Assert.AreEqual('4 beschädigte Zeilen im Stabilitätsbuch übersprungen.', TAtlasStabilityView.Problem(mContent));
  mContent.Error := 'Zugriff verweigert';
  Assert.AreEqual('Stabilitätsbuch nicht lesbar: Zugriff verweigert', TAtlasStabilityView.Problem(mContent));
  mContent.ClearFailed := True;
  Assert.AreEqual('Stabilitätsbuch nicht geleert: Zugriff verweigert', TAtlasStabilityView.Problem(mContent));
end;

procedure TAtlasStabilityViewTests.HangIndexFindsTheSameHang;
var
  mEvent: TStabilityEvent;
  mAt: TDateTime;
begin
  mEvent := Event(TStabilityKind.Hang, '2.5.0');
  mEvent.DurationMs := 30500;
  mEvent.ThresholdMs := 500;
  mAt := EventTime + cOffset;
  // Das Fenster nennt den Augenblick, in dem der Hänger die Schwelle erreichte, das Buch das Schreiben nach dem Ende.
  Assert.AreEqual(1, TAtlasStabilityView.HangIndex(TArray<TAtlasHangEntry>.Create(HangEntry(IncHour(mAt, 1), 30500),
    HangEntry(IncSecond(mAt, -32), 30500), HangEntry(IncSecond(mAt, -31), 900)), mEvent, cOffset));
end;

procedure TAtlasStabilityViewTests.HangIndexIgnoresOtherHangsAndKinds;
var
  mEvent: TStabilityEvent;
begin
  mEvent := Event(TStabilityKind.Hang, '2.5.0');
  mEvent.DurationMs := 2140;
  Assert.AreEqual(-1, TAtlasStabilityView.HangIndex(TArray<TAtlasHangEntry>.Create(HangEntry(EventTime, 2140)),
    mEvent, cOffset), 'andere Zeit');
  Assert.AreEqual(-1, TAtlasStabilityView.HangIndex(nil, mEvent, cOffset), 'ohne Hänger');
  mEvent.Kind := TStabilityKind.Crash;
  Assert.AreEqual(-1, TAtlasStabilityView.HangIndex(TArray<TAtlasHangEntry>.Create(HangEntry(EventTime + cOffset,
    2140)), mEvent, cOffset), 'kein Hänger');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityViewTests);

end.
