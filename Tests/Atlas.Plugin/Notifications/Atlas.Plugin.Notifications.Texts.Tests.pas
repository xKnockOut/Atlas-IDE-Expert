unit Atlas.Plugin.Notifications.Texts.Tests;

// Texte und Farben der Benachrichtigungen: Name je Quelle, Zeitangabe, Aufbewahrung, Signalfarbe nach Schwere.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasNotificationTextsTests = class
  public
    [Test]
    procedure SourceCaptions;
    /// <summary>„vor 5 Min.“ bis zu einer Stunde, auch über Mitternacht; eine Zeit in der Zukunft (Uhr des Servers geht
    /// vor) ist „gerade eben“.</summary>
    [Test]
    procedure RecentTimesAreRelative;
    /// <summary>Ab einer Stunde zählt der Kalendertag: heute Stunden, gestern mit Uhrzeit, davor Datum mit Uhrzeit.
    /// </summary>
    [Test]
    procedure OlderTimesNameTheDay;
    /// <summary>Rechts im Eintrag (#3743): Quelle nur, wenn nicht nach ihr gefiltert ist; gelesene mit Zusatz.</summary>
    [Test]
    procedure StampNamesSourceTimeAndRead;
    [Test]
    procedure KeepTextNamesDays;
    [Test]
    procedure SeveritySignalIsStatusBarSignal;
    /// <summary>#4608: Keine Quelle erscheint mit ihrer internen Kennung.</summary>
    [Test]
    procedure EverySourceHasCaption;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Style.Signal,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Signal,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Notifications.Strings,
  Atlas.Plugin.Notifications.Texts;

/// <summary>AText auf Deutsch und auf Englisch, getrennt durch „ / “.</summary>
function InBothLanguages(const AText: TFunc<string>): string;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Result := AText() + ' / ';
    TAtlasStrings.Language := TAtlasLanguage.English;
    Result := Result + AText();
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

/// <summary>Zeitangabe von ATime um ANow in beiden Sprachen.</summary>
function TimeTexts(ATime, ANow: TDateTime): string;
begin
  Result := InBothLanguages(
    function: string
    begin
      Result := TAtlasNotificationTexts.TimeText(ATime, ANow);
    end);
end;

/// <summary>Angabe rechts am Eintrag AItem in beiden Sprachen.</summary>
function StampTexts(const AItem: IAtlasNotification; ANow: TDateTime; AWithSource: Boolean): string;
begin
  Result := InBothLanguages(
    function: string
    begin
      Result := TAtlasNotificationTexts.StampText(AItem, ANow, AWithSource);
    end);
end;

/// <summary>Aufbewahrung von ADays Tagen in beiden Sprachen.</summary>
function KeepTexts(ADays: Integer): string;
begin
  Result := InBothLanguages(
    function: string
    begin
      Result := TAtlasNotificationTexts.KeepText(ADays);
    end);
end;

/// <summary>Zentrale, deren Uhr auf ATime steht. Eigene Routine: Im Test hielte die Uhr sonst die Zentrale fest.
/// </summary>
function CenterAt(ATime: TDateTime): IAtlasNotificationCenter;
begin
  Result := TAtlasNotificationCenter.Create(
    function: TDateTime
    begin
      Result := ATime;
    end);
end;

{ TAtlasNotificationTextsTests }

procedure TAtlasNotificationTextsTests.SourceCaptions;
begin
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsSourceShortcutTips),
    TAtlasNotificationTexts.SourceCaption('ShortcutTips'));
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsSourceBuildServer),
    TAtlasNotificationTexts.SourceCaption('buildServer'));
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsSourceOpenBuild),
    TAtlasNotificationTexts.SourceCaption('openBuild'));
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsSourceHidden),
    TAtlasNotificationTexts.SourceCaption('hidden'));
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.UnitRenameTitle),
    TAtlasNotificationTexts.SourceCaption('unitRename'));
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsSourceRuleChecks),
    TAtlasNotificationTexts.SourceCaption('ruleChecks'), 'Modulschalter (#1454)');
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsSourceBranchSession),
    TAtlasNotificationTexts.SourceCaption('branchSession'), 'Sitzung je Branch (#513)');
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsSourceChangesCheck),
    TAtlasNotificationTexts.SourceCaption('changesCheck'), 'Änderungen vor dem Commit (#2585)');
  Assert.AreEqual('tracker', TAtlasNotificationTexts.SourceCaption('tracker'), 'unbekannt: Kennung');
end;

procedure TAtlasNotificationTextsTests.RecentTimesAreRelative;
var
  mNow: TDateTime;
begin
  mNow := EncodeDateTime(2026, 12, 8, 17, 5, 0, 0);
  Assert.AreEqual('gerade eben / just now', TimeTexts(mNow, mNow));
  Assert.AreEqual('gerade eben / just now', TimeTexts(IncSecond(mNow, -59), mNow));
  Assert.AreEqual('gerade eben / just now', TimeTexts(IncMinute(mNow, 3), mNow));
  Assert.AreEqual('vor 1 Min. / 1 min ago', TimeTexts(IncMinute(mNow, -1), mNow));
  Assert.AreEqual('vor 5 Min. / 5 min ago', TimeTexts(IncMinute(mNow, -5), mNow));
  Assert.AreEqual('vor 59 Min. / 59 min ago', TimeTexts(IncMinute(mNow, -59), mNow));
  mNow := EncodeDateTime(2026, 12, 8, 0, 10, 0, 0);
  Assert.AreEqual('vor 20 Min. / 20 min ago', TimeTexts(IncMinute(mNow, -20), mNow));
end;

procedure TAtlasNotificationTextsTests.OlderTimesNameTheDay;
var
  mNow: TDateTime;
begin
  mNow := EncodeDateTime(2026, 12, 8, 17, 5, 0, 0);
  Assert.AreEqual('vor 1 Std. / 1 h ago', TimeTexts(IncMinute(mNow, -60), mNow));
  Assert.AreEqual('vor 17 Std. / 17 h ago', TimeTexts(EncodeDateTime(2026, 12, 8, 0, 0, 0, 0), mNow));
  Assert.AreEqual('gestern, 16:40 / yesterday, 16:40', TimeTexts(EncodeDateTime(2026, 12, 7, 16, 40, 0, 0), mNow));
  Assert.AreEqual('06.12., 23:59 / 06.12., 23:59', TimeTexts(EncodeDateTime(2026, 12, 6, 23, 59, 0, 0), mNow));
  mNow := EncodeDateTime(2027, 1, 1, 1, 0, 0, 0);
  Assert.AreEqual('gestern, 23:00 / yesterday, 23:00', TimeTexts(IncHour(mNow, -2), mNow));
  Assert.AreEqual('07.12., 09:02 / 07.12., 09:02', TimeTexts(EncodeDateTime(2026, 12, 7, 9, 2, 0, 0), mNow));
end;

procedure TAtlasNotificationTextsTests.StampNamesSourceTimeAndRead;
var
  mCenter: IAtlasNotificationCenter;
  mNow: TDateTime;
begin
  mNow := EncodeDateTime(2026, 12, 8, 17, 5, 0, 0);
  mCenter := CenterAt(IncMinute(mNow, -5));
  mCenter.Notify(TAtlasNotificationSources.cIssues, TAtlasNotificationSeverity.Info, 'ATL-1', '');
  Assert.AreEqual('Issues · vor 5 Min. / Issues · 5 min ago', StampTexts(mCenter.Items()[0], mNow, True));
  mCenter.MarkAllRead;
  Assert.AreEqual('vor 5 Min. · gelesen / 5 min ago · read', StampTexts(mCenter.Items()[0], mNow, False));
end;

procedure TAtlasNotificationTextsTests.KeepTextNamesDays;
begin
  Assert.AreEqual('', TAtlasNotificationTexts.KeepText(0), 'nur diese Sitzung');
  Assert.AreEqual('Aufbewahren: 1 Tag / Keep: 1 day', KeepTexts(1));
  Assert.AreEqual('Aufbewahren: 30 Tage / Keep: 30 days', KeepTexts(30));
end;

procedure TAtlasNotificationTextsTests.SeveritySignalIsStatusBarSignal;
var
  mDark: TAtlasColors;
  mLight: TAtlasColors;
begin
  // Dieselben kräftigen Signalfarben wie die Plakette der Statusleiste, nicht die blassen Textfarben.
  mDark := TAtlasColors.Dark;
  mLight := TAtlasColors.Light;
  Assert.AreEqual<TAtlasColor>(TAtlasStatusSignal.ForState(mDark.Signals, TAtlasStatusState.Yellow).Solid,
    TAtlasNotificationTexts.SeveritySignal(mDark, TAtlasNotificationSeverity.Warning).Fill, 'Warnung dunkel');
  Assert.AreEqual<TAtlasColor>(TAtlasStatusSignal.ForState(mDark.Signals, TAtlasStatusState.Red).Solid,
    TAtlasNotificationTexts.SeveritySignal(mDark, TAtlasNotificationSeverity.Error).Fill, 'Fehler dunkel');
  Assert.AreNotEqual<TAtlasColor>(mDark.Warn,
    TAtlasNotificationTexts.SeveritySignal(mDark, TAtlasNotificationSeverity.Warning).Fill, 'nicht die Textfarbe');
  Assert.AreEqual<TAtlasColor>(TAtlasStatusSignal.ForState(mLight.Signals, TAtlasStatusState.Red).Solid,
    TAtlasNotificationTexts.SeveritySignal(mLight, TAtlasNotificationSeverity.Error).Solid, 'Fehler hell');
  Assert.AreEqual<TAtlasColor>(mLight.Signals.Get(TAtlasSignalKind.Info).Fill,
    TAtlasNotificationTexts.SeveritySignal(mLight, TAtlasNotificationSeverity.Info).Fill, 'Info');
end;

procedure TAtlasNotificationTextsTests.EverySourceHasCaption;
var
  mSource: string;
begin
  for mSource in TArray<string>.Create(TAtlasNotificationSources.cBuild, TAtlasNotificationSources.cReload,
    TAtlasNotificationSources.cServer, TAtlasNotificationSources.cShortcutTips, TAtlasNotificationSources.cCheck,
    TAtlasNotificationSources.cBuildServer, TAtlasNotificationSources.cOpenBuild, TAtlasNotificationSources.cHidden,
    TAtlasNotificationSources.cUnitRename, TAtlasNotificationSources.cRename, TAtlasNotificationSources.cMinimap,
    TAtlasNotificationSources.cNewIssue, TAtlasNotificationSources.cIssues, TAtlasNotificationSources.cNotes,
    TAtlasNotificationSources.cRuleChecks, TAtlasNotificationSources.cFuse, TAtlasNotificationSources.cMemory,
    TAtlasNotificationSources.cPackages, TAtlasNotificationSources.cEdition, TAtlasNotificationSources.cDebugFiles,
    TAtlasNotificationSources.cBranchSession, TAtlasNotificationSources.cChangesCheck) do
  begin
    Assert.AreNotEqual(mSource, TAtlasNotificationTexts.SourceCaption(mSource), False, mSource);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotificationTextsTests);

end.
