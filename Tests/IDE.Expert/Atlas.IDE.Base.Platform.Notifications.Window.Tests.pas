unit Atlas.IDE.Base.Platform.Notifications.Window.Tests;

// Liste der Benachrichtigungszentrale (#601): neueste zuerst, Filter nach
// Quelle, Klick markiert als gelesen, Aktion erst nach dem Schließen,
// Kontextmenü mit dem Verhalten der Quelle, „Alle gelesen“ und „Liste leeren“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasNotificationsWindowTests = class
  public
    [Test]
    procedure ListsNewestFirstAndFilters;
    [Test]
    procedure ClickMarksRead;
    [Test]
    procedure ActionRunsAfterClosing;
    [Test]
    procedure MenuSetsModeOfSource;
    [Test]
    procedure ButtonsMarkAllReadAndClear;
    /// <summary>Dialogschrift und IDE-Thema an den Steuerelementen über TAtlasPopupForm (ThemedControls); ein
    /// Themenwechsel holt die neuen Farben.</summary>
    [Test]
    procedure FollowsIdeTheme;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Strings,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Notifications.Strings,
  Atlas.IDE.Base.Platform.Notifications.Window;

function SampleCenter: IAtlasNotificationCenter;
begin
  Result := TAtlasNotificationCenter.Create;
  Result.Notify(TAtlasNotificationSources.cServer, TAtlasNotificationSeverity.Info, 'Server neu gestartet', '');
  Result.Notify(TAtlasNotificationSources.cBuild, TAtlasNotificationSeverity.Error, 'Build fertig: 2 Fehler',
    'Projekt1: 2 Fehler', [TAtlasNotificationCenter.Action('Zum Fehler', nil)]);
  Result.Notify(TAtlasNotificationSources.cServer, TAtlasNotificationSeverity.Warning, 'Meldung des Servers', 'x');
end;

{ TAtlasNotificationsWindowTests }

procedure TAtlasNotificationsWindowTests.ListsNewestFirstAndFilters;
var
  mWindow: TAtlasNotificationsWindow;
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := SampleCenter;
  mWindow := TAtlasNotificationsWindow.CreateList(nil, TAtlasColors.Light, mCenter);
  try
    Assert.AreEqual(3, Integer(Length(mWindow.Rows)));
    Assert.AreEqual('Meldung des Servers', mWindow.Rows[0].Title);
    Assert.AreEqual('Server neu gestartet', mWindow.Rows[2].Title);
    // „Alle Quellen“ und die beiden Quellen in der Reihenfolge der Liste.
    Assert.AreEqual(3, Integer(mWindow.FilterBox.Items.Count));
    Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsFilterAll),
      mWindow.FilterBox.Items[0]);
    Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsSourceServer),
      mWindow.FilterBox.Items[1]);
    mWindow.SetFilter(TAtlasNotificationSources.cBuild);
    Assert.AreEqual(1, Integer(Length(mWindow.Rows)));
    Assert.AreEqual(2, mWindow.FilterBox.ItemIndex);
    // Gewählte Quelle bleibt im Filter, auch wenn sie keine Einträge mehr hat.
    mCenter.Clear;
    mWindow.Reload;
    Assert.AreEqual(0, Integer(Length(mWindow.Rows)));
    Assert.AreEqual(2, Integer(mWindow.FilterBox.Items.Count));
    Assert.AreEqual(1, mWindow.FilterBox.ItemIndex);
    mWindow.SetFilter('');
    Assert.AreEqual(0, mWindow.FilterBox.ItemIndex);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.ClickMarksRead;
var
  mWindow: TAtlasNotificationsWindow;
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := SampleCenter;
  mWindow := TAtlasNotificationsWindow.CreateList(nil, TAtlasColors.Dark, mCenter);
  try
    Assert.AreEqual(3, mCenter.UnreadCount);
    mWindow.ClickRow(1);
    Assert.AreEqual(2, mCenter.UnreadCount);
    Assert.IsTrue(mWindow.Rows[1].Read);
    Assert.AreEqual(1, mWindow.Selected);
    Assert.IsTrue(mWindow.AllReadButton.Enabled);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.ActionRunsAfterClosing;
var
  mWindow: TAtlasNotificationsWindow;
  mCenter: IAtlasNotificationCenter;
  mCount: Integer;
begin
  mCount := 0;
  mCenter := TAtlasNotificationCenter.Create;
  mCenter.Notify(TAtlasNotificationSources.cBuild, TAtlasNotificationSeverity.Error, 'Build fertig: 2 Fehler', '',
    [TAtlasNotificationCenter.Action('Zum Fehler',
    procedure
    begin
      Inc(mCount);
    end)]);
  mWindow := TAtlasNotificationsWindow.CreateList(nil, TAtlasColors.Light, mCenter);
  try
    mWindow.ClickAction(0, 0);
    Assert.AreEqual(0, mCount, 'erst nach dem Schließen');
    // Schließt schon: weitere Klicks tun nichts.
    mWindow.ClickAction(0, 0);
    CheckSynchronize;
    Application.ProcessMessages;
    Assert.AreEqual(1, mCount);
    Assert.AreEqual(0, mCenter.UnreadCount, 'die Aktion markiert als gelesen');
  finally
    Application.ProcessMessages;
  end;
end;

procedure TAtlasNotificationsWindowTests.MenuSetsModeOfSource;
var
  mWindow: TAtlasNotificationsWindow;
  mCenter: IAtlasNotificationCenter;
  mMenu: TPopupMenu;
  mChanged: string;
  mChangedMode: TAtlasNotificationMode;
begin
  mCenter := SampleCenter;
  mChanged := '';
  mChangedMode := TAtlasNotificationMode.Show;
  mWindow := TAtlasNotificationsWindow.CreateList(nil, TAtlasColors.Light, mCenter);
  try
    mWindow.OnModeChange :=
      procedure(const ASource: string; AMode: TAtlasNotificationMode)
      begin
        mChanged := ASource;
        mChangedMode := AMode;
      end;
    mMenu := mWindow.BuildMenu(0);
    // Gelesen, Trennlinie, Überschrift, drei Verhalten.
    Assert.AreEqual(6, Integer(mMenu.Items.Count));
    Assert.IsTrue(mMenu.Items[0].Enabled);
    Assert.IsFalse(mMenu.Items[2].Enabled, 'Überschrift');
    Assert.IsTrue(mMenu.Items[3].Checked, 'Vorgabe: einblenden');
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.NotificationsModeCollect), mMenu.Items[4].Caption);
    mMenu.Items[4].Click;
    Assert.AreEqual(TAtlasNotificationSources.cServer, mChanged);
    Assert.AreEqual<TAtlasNotificationMode>(TAtlasNotificationMode.Collect, mChangedMode);
    Assert.AreEqual<TAtlasNotificationMode>(TAtlasNotificationMode.Collect,
      mCenter.ModeOf(TAtlasNotificationSources.cServer));
    mMenu := mWindow.BuildMenu(0);
    Assert.IsTrue(mMenu.Items[4].Checked);
    mMenu.Items[0].Click;
    Assert.IsTrue(mWindow.Rows[0].Read);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.ButtonsMarkAllReadAndClear;
var
  mWindow: TAtlasNotificationsWindow;
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := SampleCenter;
  mWindow := TAtlasNotificationsWindow.CreateList(nil, TAtlasColors.Light, mCenter);
  try
    Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsAllRead),
      mWindow.AllReadButton.Caption);
    mWindow.AllReadButton.Click;
    Assert.AreEqual(0, mCenter.UnreadCount);
    Assert.IsFalse(mWindow.AllReadButton.Enabled);
    Assert.AreEqual(3, Integer(Length(mWindow.Rows)), 'gelesen bleiben sie in der Liste');
    mWindow.ClearButton.Click;
    Assert.AreEqual(0, Integer(Length(mWindow.Rows)));
    Assert.AreEqual(0, Integer(Length(mCenter.Items())));
    Assert.IsFalse(mWindow.ClearButton.Enabled);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.FollowsIdeTheme;
var
  mWindow: TAtlasNotificationsWindow;
  mDark: TAtlasColors;
begin
  mDark := TAtlasColors.Dark;
  mWindow := TAtlasNotificationsWindow.CreateList(nil, TAtlasColors.Light, SampleCenter);
  try
    Assert.AreEqual(TAtlasUiTheme.cFontName, string(mWindow.Font.Name));
    Assert.IsTrue(TAtlasUiTheme.Subscribed(mWindow), 'meldet sich beim Themendienst an');
    Assert.IsTrue(mWindow.ThemedControls, 'IDE-Thema an Knöpfen und Listen');
    TAtlasUiTheme.Install(
      function: TAtlasColors
      begin
        Result := TAtlasColors.Dark;
      end, nil, nil);
    try
      TAtlasUiTheme.Changed;
    finally
      TAtlasUiTheme.Uninstall;
    end;
    Assert.AreEqual(Integer(TColor(mDark.Surface)), Integer(mWindow.Color), 'Fläche im neuen Thema');
  finally
    mWindow.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotificationsWindowTests);

end.
