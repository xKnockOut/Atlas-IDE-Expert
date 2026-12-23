unit Atlas.Plugin.Notifications.Texts.Tests;

// Texte und Farben der Benachrichtigungen: Name je Quelle, Uhrzeit, Signalfarbe nach Schwere.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasNotificationTextsTests = class
  public
    [Test]
    procedure CaptionsAndTimes;
    [Test]
    procedure SeveritySignalIsStatusBarSignal;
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
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Notifications.Strings,
  Atlas.Plugin.Notifications.Texts;

procedure TAtlasNotificationTextsTests.CaptionsAndTimes;
var
  mDay: TDateTime;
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
  mDay := EncodeDateTime(2026, 10, 16, 14, 3, 0, 0);
  Assert.AreEqual('14:03', TAtlasNotificationTexts.TimeText(mDay, IncHour(mDay, 2)));
  Assert.AreEqual('16.10. 14:03', TAtlasNotificationTexts.TimeText(mDay, IncDay(mDay)));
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotificationTextsTests);

end.
