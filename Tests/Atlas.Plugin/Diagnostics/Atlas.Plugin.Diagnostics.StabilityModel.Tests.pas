/// <summary>Tests für Atlas.Plugin.Diagnostics.StabilityModel (#4016): Zustand, Filter, gewählter Tag und Bericht des
/// Reiters „Stabilität“.</summary>
unit Atlas.Plugin.Diagnostics.StabilityModel.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.StabilityModel;

type
  [TestFixture]
  [Category('Atlas.Plugin')]
  TAtlasStabilityModelTests = class
  private
    FModel: TAtlasStabilityModel;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IsLoadingUntilTheFirstContent;
    [Test]
    procedure IsEmptyWithoutAnyEvent;
    [Test]
    procedure ShowsThirtyDaysUpToToday;
    [Test]
    procedure PeriodDropsOlderEvents;
    [Test]
    procedure FirstDayCountsFromMidnight;
    [Test]
    procedure VersionAndKindFilterTogether;
    [Test]
    procedure VersionNamesIgnoreTheFilter;
    [Test]
    procedure FilterWithoutHitIsNotEmpty;
    [Test]
    procedure SelectsTheLastDayWithEvents;
    [Test]
    procedure SelectedDayFillsItsEvents;
    [Test]
    procedure SelectedDaySurvivesReloadAndFilter;
    [Test]
    procedure SelectDayIgnoresAnInvalidIndex;
    [Test]
    procedure VanishedVersionFilterIsDropped;
    [Test]
    procedure ReportCoversTheSelection;
    [Test]
    procedure ReportCountsDaysLikeTheTab;
    [Test]
    procedure ReadErrorKeepsWhatIsShown;
    [Test]
    procedure EmptyTextFollowsTheState;
    [Test]
    procedure ReadErrorIsNotCalledEmpty;
    [Test]
    procedure FailedClearIsAnError;
    [Test]
    procedure NoticeComesBeforeProblemBeforeRecording;
    [Test]
    procedure WithoutMessageTheNoteIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Plugin.Style.Signal,
  Atlas.Text.Stability.Contract,
  Atlas.Tests.StabilitySample;

{ TAtlasStabilityModelTests }

procedure TAtlasStabilityModelTests.Setup;
begin
  FModel := TAtlasStabilityModel.Create;
end;

procedure TAtlasStabilityModelTests.TearDown;
begin
  FreeAndNil(FModel);
end;

procedure TAtlasStabilityModelTests.IsLoadingUntilTheFirstContent;
begin
  Assert.AreEqual<TAtlasStabilityState>(TAtlasStabilityState.Loading, FModel.State);
  FModel.Load(TStabilitySample.Filled);
  Assert.AreEqual<TAtlasStabilityState>(TAtlasStabilityState.Filled, FModel.State);
end;

procedure TAtlasStabilityModelTests.IsEmptyWithoutAnyEvent;
begin
  FModel.Load(TStabilitySample.Content(nil));
  Assert.AreEqual<TAtlasStabilityState>(TAtlasStabilityState.Empty, FModel.State);
  Assert.AreEqual(0, Integer(Length(FModel.DayEvents)));
end;

procedure TAtlasStabilityModelTests.ShowsThirtyDaysUpToToday;
begin
  FModel.Load(TStabilitySample.Filled);
  Assert.AreEqual(30, FModel.Filter.Days);
  Assert.AreEqual(30, Integer(Length(FModel.Days)));
  Assert.AreEqual(Double(EncodeDate(2026, 12, 16)), Double(FModel.Days[29].Day), 0.0001);
  Assert.AreEqual(4, Integer(Length(FModel.Shown)));
  Assert.AreEqual(2, Integer(Length(FModel.Versions)));
end;

procedure TAtlasStabilityModelTests.PeriodDropsOlderEvents;
begin
  FModel.Load(TStabilitySample.Filled);
  FModel.SetPeriod(7);
  Assert.AreEqual(7, Integer(Length(FModel.Days)));
  Assert.AreEqual(3, Integer(Length(FModel.Shown)));
  FModel.SetPeriod(90);
  Assert.AreEqual(90, Integer(Length(FModel.Days)));
  Assert.AreEqual(5, Integer(Length(FModel.Shown)));
end;

procedure TAtlasStabilityModelTests.FirstDayCountsFromMidnight;
begin
  // Vor 7 Tagen, 10:39: Der Tag liegt vor dem ersten Balken und zählt auch in der Tabelle nicht mit.
  FModel.Load(TStabilitySample.Content(TArray<TStabilityEvent>.Create(
    TStabilitySample.Event(6.4, TStabilityKind.Hang, '2.5.0'),
    TStabilitySample.Event(6.5, TStabilityKind.Hang, '2.5.0'))));
  FModel.SetPeriod(7);
  Assert.AreEqual(1, Integer(Length(FModel.Shown)));
  Assert.AreEqual(1, FModel.Days[0].Total);
end;

procedure TAtlasStabilityModelTests.VersionAndKindFilterTogether;
begin
  FModel.Load(TStabilitySample.Filled);
  FModel.SetVersion('2.6.0');
  Assert.AreEqual(2, Integer(Length(FModel.Shown)));
  FModel.SetKinds([TStabilityKind.Trip]);
  Assert.AreEqual(1, Integer(Length(FModel.Shown)));
  FModel.SetVersion('');
  FModel.SetKinds([TStabilityKind.Hang]);
  Assert.AreEqual(2, Integer(Length(FModel.Shown)));
end;

procedure TAtlasStabilityModelTests.VersionNamesIgnoreTheFilter;
begin
  FModel.Load(TStabilitySample.Filled);
  FModel.SetVersion('2.5.0');
  FModel.SetPeriod(7);
  Assert.AreEqual('2.6.0|2.5.0|2.4.0', string.Join('|', FModel.VersionNames));
end;

procedure TAtlasStabilityModelTests.FilterWithoutHitIsNotEmpty;
begin
  FModel.Load(TStabilitySample.Filled);
  FModel.SetKinds([TStabilityKind.CompilerInternal]);
  Assert.AreEqual<TAtlasStabilityState>(TAtlasStabilityState.Filled, FModel.State);
  Assert.AreEqual(0, Integer(Length(FModel.Shown)));
  Assert.AreEqual(0, Integer(Length(FModel.DayEvents)));
end;

procedure TAtlasStabilityModelTests.SelectsTheLastDayWithEvents;
begin
  FModel.Load(TStabilitySample.Filled);
  Assert.AreEqual(28, FModel.DayIndex);
  Assert.AreEqual(Double(EncodeDate(2026, 12, 15)), Double(FModel.SelectedDay), 0.0001);
end;

procedure TAtlasStabilityModelTests.SelectedDayFillsItsEvents;
begin
  FModel.Load(TStabilitySample.Filled);
  Assert.AreEqual(2, Integer(Length(FModel.DayEvents)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.Trip, FModel.DayEvents[0].Kind, 'neuestes zuerst');
  FModel.SelectDay(26);
  Assert.AreEqual(26, FModel.DayIndex);
  Assert.AreEqual(1, Integer(Length(FModel.DayEvents)));
end;

procedure TAtlasStabilityModelTests.SelectedDaySurvivesReloadAndFilter;
begin
  FModel.Load(TStabilitySample.Filled);
  FModel.SelectDay(26);
  FModel.SetPeriod(7);
  Assert.AreEqual(3, FModel.DayIndex, 'derselbe Tag im kürzeren Zeitraum');
  FModel.Load(TStabilitySample.Filled);
  Assert.AreEqual(3, FModel.DayIndex, 'nach dem Neuladen');
  FModel.SetPeriod(30);
  FModel.SelectDay(9);
  FModel.SetPeriod(7);
  Assert.AreEqual(5, FModel.DayIndex, 'Tag liegt nicht mehr im Zeitraum: letzter mit Ereignissen');
end;

procedure TAtlasStabilityModelTests.SelectDayIgnoresAnInvalidIndex;
begin
  FModel.SelectDay(0);
  FModel.Load(TStabilitySample.Filled);
  FModel.SelectDay(-1);
  FModel.SelectDay(30);
  Assert.AreEqual(28, FModel.DayIndex);
end;

procedure TAtlasStabilityModelTests.VanishedVersionFilterIsDropped;
begin
  FModel.Load(TStabilitySample.Filled);
  FModel.SetVersion('2.5.0');
  FModel.Load(TStabilitySample.Content(TArray<TStabilityEvent>.Create(
    TStabilitySample.Event(1, TStabilityKind.Hang, '2.6.0'))));
  Assert.AreEqual('', FModel.Filter.Version);
  Assert.AreEqual(1, Integer(Length(FModel.Shown)));
end;

procedure TAtlasStabilityModelTests.ReportCoversTheSelection;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    FModel.Load(TStabilitySample.Filled);
    FModel.SetVersion('2.6.0');
    Assert.Contains(FModel.Report, '| 2.6.0 · Delphi 13 | 1 | 0 | 0 | 1 | 0 | 0 |');
    Assert.DoesNotContain(FModel.Report, '2.5.0');
    Assert.IsTrue(FModel.Report.EndsWith('Auswahl: 30 Tage · 2.6.0 · Alle Ereignisse'), FModel.Report);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.Contains(FModel.Report, 'Stability per version');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStabilityModelTests.ReportCountsDaysLikeTheTab;
begin
  // 15.12., 00:30 und 10:40 Ortszeit; in UTC liegt der erste Hänger noch am 14.12.
  FModel.Load(TStabilitySample.Content(TArray<TStabilityEvent>.Create(
    TStabilitySample.Event(1 + 610 / MinsPerDay, TStabilityKind.Hang, '2.6.0'),
    TStabilitySample.Event(1, TStabilityKind.Hang, '2.6.0'))));
  Assert.AreEqual(1, FModel.Versions[0].Days);
  Assert.IsTrue(FModel.Report.Contains('| 2.6.0 · Delphi 13 | 1 | 0 |'), FModel.Report);
end;

procedure TAtlasStabilityModelTests.ReadErrorKeepsWhatIsShown;
var
  mContent: TAtlasStabilityContent;
begin
  FModel.Load(TStabilitySample.Filled);
  mContent := TStabilitySample.Content(nil);
  mContent.Error := 'EFOpenError';
  FModel.Load(mContent);
  Assert.AreEqual<TAtlasStabilityState>(TAtlasStabilityState.Filled, FModel.State);
  Assert.AreEqual(4, Integer(Length(FModel.Shown)));
  Assert.IsTrue(FModel.Note('', True).Text.Contains('EFOpenError'));
  FModel.Load(TStabilitySample.Content(nil));
  Assert.AreEqual<TAtlasStabilityState>(TAtlasStabilityState.Empty, FModel.State, 'wieder lesbar und geleert');
  Assert.AreEqual('', FModel.Note('', True).Text);
end;

procedure TAtlasStabilityModelTests.EmptyTextFollowsTheState;
begin
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityLoading), FModel.EmptyText);
  FModel.Load(TStabilitySample.Content(nil));
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityEmpty), FModel.EmptyText);
  FModel.Load(TStabilitySample.Filled);
  Assert.AreEqual('', FModel.EmptyText, 'mit Ereignissen');
end;

procedure TAtlasStabilityModelTests.ReadErrorIsNotCalledEmpty;
var
  mContent: TAtlasStabilityContent;
begin
  mContent := TStabilitySample.Content(nil);
  mContent.Error := 'EFOpenError';
  FModel.Load(mContent);
  Assert.AreEqual('', FModel.EmptyText, '„Noch keine Ereignisse“ wäre falsch');
  Assert.IsTrue(FModel.Note('', True).Text.Contains('EFOpenError'));
  Assert.AreEqual(Ord(TAtlasSignalKind.Error), Ord(FModel.Note('', True).Kind));
end;

procedure TAtlasStabilityModelTests.FailedClearIsAnError;
var
  mContent: TAtlasStabilityContent;
begin
  FModel.Load(TStabilitySample.Filled);
  mContent := TStabilitySample.Content(nil);
  mContent.Error := 'EFOpenError';
  mContent.ClearFailed := True;
  FModel.Load(mContent);
  Assert.AreEqual(4, Integer(Length(FModel.Shown)), 'nicht geleert');
  Assert.AreEqual(TAtlasStabilityView.Problem(mContent), FModel.Note('', True).Text);
  Assert.AreEqual(Ord(TAtlasSignalKind.Error), Ord(FModel.Note('', True).Kind));
end;

procedure TAtlasStabilityModelTests.NoticeComesBeforeProblemBeforeRecording;
var
  mContent: TAtlasStabilityContent;
begin
  mContent := TStabilitySample.Filled;
  mContent.Read.Skipped := 2;
  FModel.Load(mContent);
  Assert.AreEqual('kopiert', FModel.Note('kopiert', False).Text);
  Assert.AreEqual(Ord(TAtlasSignalKind.Info), Ord(FModel.Note('kopiert', False).Kind));
  Assert.AreEqual(TAtlasStabilityView.Problem(mContent), FModel.Note('', False).Text);
  Assert.AreEqual(Ord(TAtlasSignalKind.Warn), Ord(FModel.Note('', False).Kind), 'beschädigte Zeilen');
  FModel.Load(TStabilitySample.Filled);
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityOff), FModel.Note('', False).Text);
  Assert.AreEqual(Ord(TAtlasSignalKind.Info), Ord(FModel.Note('', False).Kind));
end;

procedure TAtlasStabilityModelTests.WithoutMessageTheNoteIsEmpty;
begin
  Assert.AreEqual('', FModel.Note('', True).Text, 'beim Laden');
  FModel.Load(TStabilitySample.Filled);
  Assert.AreEqual('', FModel.Note('', True).Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityModelTests);

end.
