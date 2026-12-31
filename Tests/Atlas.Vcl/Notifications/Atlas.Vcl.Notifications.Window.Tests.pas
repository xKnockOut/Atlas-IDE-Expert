unit Atlas.Vcl.Notifications.Window.Tests;

// Liste der Benachrichtigungszentrale (#601): neueste zuerst, Filter nach
// Quelle, Klick markiert als gelesen, Aktion erst nach dem Schließen,
// Kontextmenü mit dem Verhalten der Quelle, „Alle als gelesen markieren“ und „Liste leeren“. Dazu der Verlauf (#3743):
// Filter nach gelesen und ungelesen, Aufbewahrung der Quelle, „Als gelesen“ am Eintrag, Bild links vom Text.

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
    /// <summary>Der Lesefilter gilt zusätzlich zur Quelle; ohne Treffer nennt die Liste den Grund.</summary>
    [Test]
    procedure ReadFilterCombinesWithSource;
    /// <summary>Umschalten und Lesen lassen das Fenster stehen: Die Höhe zählt alle Einträge der Quelle.</summary>
    [Test]
    procedure ReadFilterKeepsHeight;
    /// <summary>Pfeil rechts und links schalten den Filter um, auch wenn die Liste leer ist.</summary>
    [Test]
    procedure ArrowKeysSwitchReadFilter;
    /// <summary>„Alle als gelesen markieren“ gilt nur der gewählten Quelle, auch wenn andere noch ungelesene
    /// haben.</summary>
    [Test]
    procedure AllReadMarksChosenSourceOnly;
    /// <summary>„Liste leeren“ leert nur die gewählte Quelle; ein gespeicherter Verlauf, der nicht zu sehen ist,
    /// bleibt.</summary>
    [Test]
    procedure ClearTakesChosenSourceOnly;
    /// <summary>Die Frist steht nur bei einer Quelle mit Verlauf und folgt ihrer Änderung.</summary>
    [Test]
    procedure KeepTextOnlyForSourceWithHistory;
    /// <summary>„Als gelesen“ hinter den Aktionen markiert nur; das Fenster bleibt offen, die Quelle erfährt es.
    /// </summary>
    [Test]
    procedure MarkReadLinkKeepsWindowOpen;
    /// <summary>Unter der Maus: ungelesen „Öffnen“ und „Als gelesen“, gelesen nur „Öffnen“; der Klick trifft den
    /// zweiten Link.</summary>
    [Test]
    procedure LinksUnderMouse;
    /// <summary>Viele Aktionen stehen in einer eigenen Zeile, damit der Text lesbar bleibt.</summary>
    [Test]
    procedure ManyActionsGetTheirOwnLine;
    /// <summary>Auch der Eintrag, dessen Aktionen erst mit „Als gelesen“ eine eigene Zeile brauchen, bleibt beim Lesen
    /// gleich hoch.</summary>
    [Test]
    procedure ReadingKeepsHeightAtTheLimit;
    /// <summary>Im Filter „Ungelesen“ verschwindet der gelesene Eintrag; Entf geht so die Liste durch.</summary>
    [Test]
    procedure DeleteWalksThroughUnread;
    /// <summary>Das Bild steht zwischen Symbol und Text; nur der Text seines Eintrags rückt, die Links rücken mit.
    /// </summary>
    [Test]
    procedure PictureIndentsItsEntryOnly;
    /// <summary>Der eingerückte Eintrag hat weniger Platz für seine Aktionen; sie bekommen früher eine eigene Zeile.
    /// </summary>
    [Test]
    procedure PictureNarrowsTheTextColumn;
    /// <summary>Verlässt der Eintrag die Liste, zeichnet das offene Fenster sein Bild nicht mehr, auch vor dem
    /// Neuaufbau.</summary>
    [Test]
    procedure ReleasedPictureIsNotDrawn;
    /// <summary>Touchpads melden Bruchteile einer Raste; zusammen blättern sie so weit wie die ganze (#4581).</summary>
    [Test]
    procedure WheelFractionsAddUp;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Strings,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Notifications.Strings,
  Atlas.Vcl.Notifications.Internals.ReadFilter,
  Atlas.Vcl.Notifications.Window;

type
  /// <summary>Zugang zu Tastatur, Maus und Zeichnen.</summary>
  TWindowAccess = class(TAtlasNotificationsWindow);

function SampleCenter: IAtlasNotificationCenter;
begin
  Result := TAtlasNotificationCenter.Create;
  Result.Notify(TAtlasNotificationSources.cServer, TAtlasNotificationSeverity.Info, 'Server neu gestartet', '');
  Result.Notify(TAtlasNotificationSources.cBuild, TAtlasNotificationSeverity.Error, 'Build fertig: 2 Fehler',
    'Projekt1: 2 Fehler', [TAtlasNotificationCenter.Action('Zum Fehler', nil)]);
  Result.Notify(TAtlasNotificationSources.cServer, TAtlasNotificationSeverity.Warning, 'Meldung des Servers', 'x');
end;

/// <summary>Liste zu ACenter wie in der IDE; der Aufrufer gibt sie frei.</summary>
function NewWindow(const ACenter: IAtlasNotificationCenter): TWindowAccess;
begin
  Result := TWindowAccess(TAtlasNotificationsWindow.CreateList(nil, TAtlasColors.Light, ACenter));
end;

/// <summary>Taste AKey bei Fokus in der Liste; True, wenn das Fenster sie verbraucht.</summary>
function Press(AWindow: TWindowAccess; AKey: Word): Boolean;
var
  mKey: Word;
begin
  mKey := AKey;
  AWindow.KeyDown(mKey, []);
  Result := mKey = 0;
end;

/// <summary>Stellen der Liste mit der Hand als Mauszeiger, je Link eine (linker Rand); von oben links nach unten rechts,
/// ohne Kopf und Fuß.</summary>
function LinkPoints(AWindow: TWindowAccess): TArray<TPoint>;
const
  cStep = 3;
var
  mLeft, mTop: Integer;
  mInside, mWasInside, mLineHasLinks, mLastHadLinks: Boolean;
  mLine: TArray<TPoint>;
begin
  Result := nil;
  mLastHadLinks := False;
  mTop := 0;
  while mTop < AWindow.ClientHeight do
  begin
    mLine := nil;
    mWasInside := False;
    mLeft := 0;
    while mLeft < AWindow.ClientWidth do
    begin
      AWindow.MouseMove([], mLeft, mTop);
      mInside := AWindow.Cursor = crHandPoint;
      if mInside and not mWasInside then
      begin
        mLine := mLine + TArray<TPoint>.Create(TPoint.Create(mLeft, mTop));
      end;
      mWasInside := mInside;
      Inc(mLeft, cStep);
    end;
    // Jede Zeile von Links ist mehrere Schritte hoch; ihre oberste zählt.
    mLineHasLinks := mLine <> nil;
    if mLineHasLinks and not mLastHadLinks then
    begin
      Result := Result + mLine;
    end;
    mLastHadLinks := mLineHasLinks;
    Inc(mTop, cStep);
  end;
end;

/// <summary>Zentrale mit einem Verlauf der Quelle issues: je Schlüssel aus AKeys ein ungelesener Eintrag mit der Aktion
/// „Öffnen“, der erste oben. ARead bekommt die Schlüssel, die die Zentrale als gelesen meldet.</summary>
function HistoryCenter(const AKeys: TArray<string>; const ARead: TProc<TArray<string>>): IAtlasNotificationCenter;
var
  mHistory: IAtlasNotificationHistory;
  mOwner: TAtlasKeptNotificationOwner;
  mEntries: TArray<TAtlasKeptNotification>;
  mIndex: Integer;
begin
  Result := TAtlasNotificationCenter.Create;
  mOwner := Default(TAtlasKeptNotificationOwner);
  mOwner.Days := 30;
  mOwner.MarkedRead := ARead;
  mHistory := Result as IAtlasNotificationHistory;
  mHistory.Keep(TAtlasNotificationSources.cIssues, mOwner);
  mEntries := nil;
  SetLength(mEntries, Length(AKeys));
  for mIndex := 0 to High(AKeys) do
  begin
    mEntries[mIndex] := Default(TAtlasKeptNotification);
    mEntries[mIndex].Key := AKeys[mIndex];
    mEntries[mIndex].Title := AKeys[mIndex] + ': neuer Kommentar von Anna';
    mEntries[mIndex].Text := '„Bitte prüfen“';
    mEntries[mIndex].Time := Now - (mIndex + 1) / HoursPerDay;
    mEntries[mIndex].Actions := TArray<TAtlasNotificationAction>.Create(TAtlasNotificationCenter.Action('Öffnen', nil));
  end;
  mHistory.Put(TAtlasNotificationSources.cIssues, mEntries);
end;

/// <summary>Reicht den Eintrag AKey aus HistoryCenter noch einmal hinein, jetzt mit dem Bild APicture und der Aktion
/// ACaption.</summary>
procedure PutPicture(const ACenter: IAtlasNotificationCenter; const AKey, ACaption: string;
  const APicture: TAtlasNotificationPicture);
var
  mEntry: TAtlasKeptNotification;
begin
  mEntry := Default(TAtlasKeptNotification);
  mEntry.Key := AKey;
  mEntry.Title := AKey + ': neuer Kommentar von Anna';
  mEntry.Text := '„Bitte prüfen“';
  mEntry.Time := Now;
  mEntry.Actions := TArray<TAtlasNotificationAction>.Create(TAtlasNotificationCenter.Action(ACaption, nil));
  mEntry.Picture := APicture;
  (ACenter as IAtlasNotificationHistory).Put(TAtlasNotificationSources.cIssues,
    TArray<TAtlasKeptNotification>.Create(mEntry));
end;

/// <summary>Bild, das bei jedem Zeichnen ADrawn mit seinem Bereich ruft.</summary>
function CountingPicture(const ADrawn: TProc<TRect>): TAtlasNotificationPicture;
begin
  Result :=
    procedure(ADC: THandle; const AArea: TRect)
    begin
      ADrawn(AArea);
    end;
end;

/// <summary>Höhe der Liste mit einem Eintrag des Verlaufs, dessen Aktion ALetters schmale Zeichen lang ist, mit oder
/// ohne Bild.</summary>
function HeightWithPicture(ALetters: Integer; APicture: Boolean): Integer;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
  mPicture: TAtlasNotificationPicture;
begin
  mPicture := nil;
  if APicture then
  begin
    mPicture := CountingPicture(nil);
  end;
  mCenter := HistoryCenter(TArray<string>.Create('ATL-1'), nil);
  PutPicture(mCenter, 'ATL-1', StringOfChar(Char('i'), ALetters), mPicture);
  mWindow := NewWindow(mCenter);
  try
    Result := mWindow.Height;
  finally
    mWindow.Free;
  end;
end;

/// <summary>Höhe der Liste mit einem Eintrag, dessen Aktion ALetters Zeichen lang ist, ungelesen oder gelesen.</summary>
function HeightWithAction(ALetters: Integer; ARead: Boolean): Integer;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := TAtlasNotificationCenter.Create;
  mCenter.Notify(TAtlasNotificationSources.cBuild, TAtlasNotificationSeverity.Info, 'Build', 'Text',
    TArray<TAtlasNotificationAction>.Create(TAtlasNotificationCenter.Action(StringOfChar(Char('m'), ALetters), nil)));
  if ARead then
  begin
    mCenter.MarkAllRead;
  end;
  mWindow := NewWindow(mCenter);
  try
    Result := mWindow.Height;
  finally
    mWindow.Free;
  end;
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

procedure TAtlasNotificationsWindowTests.ReadFilterCombinesWithSource;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := SampleCenter;
  mWindow := NewWindow(mCenter);
  try
    mWindow.ClickRow(0);
    mWindow.ReadFilter.State := TAtlasNotificationReadState.Unread;
    Assert.AreEqual(2, Integer(Length(mWindow.Rows)));
    Assert.AreEqual('Build fertig: 2 Fehler', mWindow.Rows[0].Title);
    mWindow.SetFilter(TAtlasNotificationSources.cServer);
    Assert.AreEqual(1, Integer(Length(mWindow.Rows)));
    Assert.AreEqual('Server neu gestartet', mWindow.Rows[0].Title);
    mWindow.ReadFilter.State := TAtlasNotificationReadState.Read;
    Assert.AreEqual(1, Integer(Length(mWindow.Rows)));
    Assert.AreEqual('Meldung des Servers', mWindow.Rows[0].Title);
    Assert.AreEqual(TAtlasNotificationSources.cServer, mWindow.Filter, 'die Quelle bleibt gewählt');
    mWindow.SetFilter(TAtlasNotificationSources.cBuild);
    Assert.AreEqual(0, Integer(Length(mWindow.Rows)));
    mWindow.Paint;
    mWindow.ReadFilter.State := TAtlasNotificationReadState.All;
    Assert.AreEqual(1, Integer(Length(mWindow.Rows)));
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.ReadFilterKeepsHeight;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
  mHeight, mWidth: Integer;
begin
  mCenter := SampleCenter;
  mWindow := NewWindow(mCenter);
  try
    mHeight := mWindow.Height;
    mWidth := mWindow.Width;
    mWindow.ReadFilter.State := TAtlasNotificationReadState.Read;
    Assert.AreEqual(mHeight, mWindow.Height, 'leer');
    mWindow.ReadFilter.State := TAtlasNotificationReadState.Unread;
    mWindow.ClickRow(0);
    Assert.AreEqual(mHeight, mWindow.Height, 'nach dem Lesen');
    Assert.AreEqual(mWidth, mWindow.Width);
    mWindow.SetFilter(TAtlasNotificationSources.cBuild);
    Assert.IsTrue(mWindow.Height < mHeight, 'eine Quelle mit weniger Einträgen ist niedriger');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.ArrowKeysSwitchReadFilter;
var
  mWindow: TWindowAccess;
begin
  mWindow := NewWindow(SampleCenter);
  try
    Assert.IsTrue(Press(mWindow, VK_RIGHT));
    Assert.AreEqual<TAtlasNotificationReadState>(TAtlasNotificationReadState.Unread, mWindow.ReadFilter.State);
    Assert.IsTrue(Press(mWindow, VK_RIGHT));
    Assert.AreEqual<TAtlasNotificationReadState>(TAtlasNotificationReadState.Read, mWindow.ReadFilter.State);
    Assert.AreEqual(0, Integer(Length(mWindow.Rows)), 'nichts gelesen');
    Assert.IsTrue(Press(mWindow, VK_LEFT));
    Assert.AreEqual<TAtlasNotificationReadState>(TAtlasNotificationReadState.Unread, mWindow.ReadFilter.State);
    Assert.AreEqual(3, Integer(Length(mWindow.Rows)));
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.AllReadMarksChosenSourceOnly;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := SampleCenter;
  mWindow := NewWindow(mCenter);
  try
    mWindow.SetFilter(TAtlasNotificationSources.cServer);
    mWindow.AllReadButton.Click;
    Assert.AreEqual(1, mCenter.UnreadCount, 'der Build bleibt ungelesen');
    Assert.IsFalse(mWindow.AllReadButton.Enabled, 'in der Quelle ist nichts mehr zu lesen');
    mWindow.SetFilter('');
    Assert.IsTrue(mWindow.AllReadButton.Enabled);
    mWindow.AllReadButton.Click;
    Assert.AreEqual(0, mCenter.UnreadCount);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.ClearTakesChosenSourceOnly;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := HistoryCenter(TArray<string>.Create('ATL-1', 'ATL-2'), nil);
  mCenter.Notify(TAtlasNotificationSources.cBuild, TAtlasNotificationSeverity.Info, 'Build fertig', '');
  mWindow := NewWindow(mCenter);
  try
    mWindow.SetFilter(TAtlasNotificationSources.cBuild);
    mWindow.ClearButton.Click;
    Assert.AreEqual(0, Integer(Length(mWindow.Rows)));
    Assert.AreEqual(2, Integer(Length(mCenter.Items(TAtlasNotificationSources.cIssues))), 'der Verlauf bleibt');
    Assert.IsFalse(mWindow.ClearButton.Enabled, 'in der Quelle ist nichts mehr zu leeren');
    mWindow.SetFilter('');
    Assert.IsTrue(mWindow.ClearButton.Enabled);
    mWindow.ClearButton.Click;
    Assert.AreEqual(0, Integer(Length(mCenter.Items())), '„Alle Quellen“ leert alles');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.KeepTextOnlyForSourceWithHistory;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
  mOwner: TAtlasKeptNotificationOwner;
begin
  mCenter := HistoryCenter(TArray<string>.Create('ATL-1'), nil);
  mCenter.Notify(TAtlasNotificationSources.cBuild, TAtlasNotificationSeverity.Info, 'Build fertig', '');
  mWindow := NewWindow(mCenter);
  try
    Assert.AreEqual('', mWindow.KeepText, 'alle Quellen');
    mWindow.SetFilter(TAtlasNotificationSources.cBuild);
    Assert.AreEqual('', mWindow.KeepText, 'Quelle ohne Verlauf');
    mWindow.SetFilter(TAtlasNotificationSources.cIssues);
    Assert.AreEqual(TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsKeepDays, [30]),
      mWindow.KeepText);
    mWindow.Paint;
    mOwner := Default(TAtlasKeptNotificationOwner);
    mOwner.Days := 1;
    (mCenter as IAtlasNotificationHistory).Keep(TAtlasNotificationSources.cIssues, mOwner);
    mWindow.Reload;
    Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsKeepDay), mWindow.KeepText);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.MarkReadLinkKeepsWindowOpen;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
  mRead: string;
begin
  mRead := '';
  mCenter := HistoryCenter(TArray<string>.Create('ATL-1', 'ATL-2'),
    procedure(AKeys: TArray<string>)
    begin
      mRead := mRead + string.Join(',', AKeys);
    end);
  mWindow := NewWindow(mCenter);
  try
    mWindow.ClickAction(1, 1);
    Assert.IsFalse(mWindow.Closing, 'bleibt offen');
    Assert.AreEqual('ATL-2', mRead);
    Assert.IsTrue(mWindow.Rows[1].Read);
    Assert.IsFalse(mWindow.Rows[0].Read);
    Assert.AreEqual(1, mWindow.Selected);
    // Gelesen gibt es den Link nicht mehr.
    mWindow.ClickAction(1, 1);
    Assert.IsFalse(mWindow.Closing);
    Assert.AreEqual('ATL-2', mRead);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.LinksUnderMouse;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
  mLinks: TArray<TPoint>;
begin
  mCenter := HistoryCenter(TArray<string>.Create('ATL-1', 'ATL-2'), nil);
  mWindow := NewWindow(mCenter);
  try
    mWindow.Paint;
    mLinks := LinkPoints(mWindow);
    Assert.AreEqual(4, Integer(Length(mLinks)), 'je Eintrag zwei');
    mWindow.MouseUp(mbLeft, [], mLinks[1].X, mLinks[1].Y);
    Assert.IsFalse(mWindow.Closing, '„Als gelesen“, nicht „Öffnen“');
    Assert.IsTrue(mWindow.Rows[0].Read);
    Assert.IsFalse(mWindow.Rows[1].Read);
    mWindow.Paint;
    mLinks := LinkPoints(mWindow);
    Assert.AreEqual(3, Integer(Length(mLinks)), 'gelesen nur noch „Öffnen“');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.ManyActionsGetTheirOwnLine;
const
  cLongCaption = 'Eine Aktion mit einer langen Beschriftung';
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
  mSingle: Integer;
begin
  mCenter := TAtlasNotificationCenter.Create;
  mCenter.Notify(TAtlasNotificationSources.cNotes, TAtlasNotificationSeverity.Info, 'Eins', 'Text');
  mCenter.Notify(TAtlasNotificationSources.cNotes, TAtlasNotificationSeverity.Info, 'Zwei', 'Text');
  mCenter.Notify(TAtlasNotificationSources.cBuild, TAtlasNotificationSeverity.Info, 'Drei', 'Text');
  mCenter.Notify(TAtlasNotificationSources.cBuild, TAtlasNotificationSeverity.Info, 'Vier', 'Text',
    TArray<TAtlasNotificationAction>.Create(TAtlasNotificationCenter.Action(cLongCaption, nil),
    TAtlasNotificationCenter.Action(cLongCaption, nil)));
  mWindow := NewWindow(mCenter);
  try
    mWindow.SetFilter(TAtlasNotificationSources.cNotes);
    mSingle := mWindow.Height;
    mWindow.SetFilter(TAtlasNotificationSources.cBuild);
    Assert.IsTrue(mWindow.Height > mSingle, 'eine Zeile mehr');
    Assert.AreEqual(4, Integer(Length(LinkPoints(mWindow))), 'drei im ersten, einer im zweiten Eintrag');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.ReadingKeepsHeightAtTheLimit;
const
  cMostLetters = 200;
var
  mLetters, mShort: Integer;
begin
  mShort := HeightWithAction(1, False);
  mLetters := 1;
  while (mLetters < cMostLetters) and (HeightWithAction(mLetters, False) = mShort) do
  begin
    Inc(mLetters);
  end;
  Assert.IsTrue(HeightWithAction(mLetters, False) > mShort, 'eigene Zeile');
  Assert.AreEqual(HeightWithAction(mLetters, False), HeightWithAction(mLetters, True), 'gelesen');
end;

procedure TAtlasNotificationsWindowTests.DeleteWalksThroughUnread;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := SampleCenter;
  mWindow := NewWindow(mCenter);
  try
    mWindow.ReadFilter.State := TAtlasNotificationReadState.Unread;
    Assert.IsTrue(Press(mWindow, VK_DOWN));
    Assert.IsTrue(Press(mWindow, VK_DOWN));
    Assert.IsTrue(Press(mWindow, VK_DELETE));
    Assert.AreEqual(1, mWindow.Selected, 'der nächste rückt nach');
    Assert.AreEqual('Server neu gestartet', mWindow.Rows[mWindow.Selected].Title);
    Assert.IsTrue(Press(mWindow, VK_DELETE));
    Assert.AreEqual(0, mWindow.Selected, 'am Ende der letzte');
    Assert.IsTrue(Press(mWindow, VK_DELETE));
    Assert.AreEqual(-1, mWindow.Selected);
    Assert.AreEqual(0, mCenter.UnreadCount);
    Assert.IsFalse(Press(mWindow, VK_DELETE), 'leere Liste');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.PictureIndentsItsEntryOnly;
const
  // Maße bei 96 dpi: Rahmen, Beginn und Größe des Bildes, Bild samt Abstand zum Text.
  cFrame = 1;
  cPictureLeft = 34;
  cPictureSize = 20;
  cIndent = 28;
  // LinkPoints tastet in Schritten ab.
  cStep = 3;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
  mPlain, mLinks: TArray<TPoint>;
  mAreas: TArray<TRect>;
  mHeight: Integer;
begin
  mAreas := nil;
  mCenter := HistoryCenter(TArray<string>.Create('ATL-1', 'ATL-2'), nil);
  mWindow := NewWindow(mCenter);
  try
    mPlain := LinkPoints(mWindow);
    mHeight := mWindow.Height;
    PutPicture(mCenter, 'ATL-1', 'Öffnen', CountingPicture(
      procedure(AArea: TRect)
      begin
        mAreas := mAreas + TArray<TRect>.Create(AArea);
      end));
    mWindow.Reload;
    mLinks := LinkPoints(mWindow);
    Assert.AreEqual(4, Integer(Length(mLinks)));
    Assert.IsTrue(Abs(mLinks[0].X - mPlain[0].X - mWindow.ScaleValue(cIndent)) <= cStep, 'Links rücken mit');
    Assert.AreEqual(mPlain[2].X, mLinks[2].X, 'der Eintrag ohne Bild bleibt');
    Assert.AreEqual(mPlain[2].Y, mLinks[2].Y);
    Assert.AreEqual(mHeight, mWindow.Height);
    mWindow.Paint;
    Assert.AreEqual(1, Integer(Length(mAreas)), 'nur der eine Eintrag');
    Assert.AreEqual(mWindow.ScaleValue(cPictureLeft) + cFrame, mAreas[0].Left);
    Assert.AreEqual(mWindow.ScaleValue(cPictureSize), mAreas[0].Width);
    Assert.AreEqual(mAreas[0].Width, mAreas[0].Height);
    Assert.IsTrue((mAreas[0].Top < mLinks[0].Y) and (mAreas[0].Bottom > mLinks[0].Y), 'neben beiden Zeilen');
    mWindow.ClickRow(0);
    mWindow.Paint;
    Assert.AreEqual(2, Integer(Length(mAreas)), 'auch gelesen');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNotificationsWindowTests.PictureNarrowsTheTextColumn;
const
  cMostLetters = 200;
var
  mLetters, mShort: Integer;
begin
  mShort := HeightWithPicture(1, False);
  Assert.AreEqual(mShort, HeightWithPicture(1, True), 'das Bild passt neben zwei Zeilen');
  mLetters := 1;
  while (mLetters < cMostLetters) and (HeightWithPicture(mLetters, True) = mShort) do
  begin
    Inc(mLetters);
  end;
  Assert.IsTrue(HeightWithPicture(mLetters, True) > mShort, 'eigene Zeile');
  Assert.AreEqual(mShort, HeightWithPicture(mLetters, False), 'ohne Bild reicht der Platz noch');
end;

procedure TAtlasNotificationsWindowTests.ReleasedPictureIsNotDrawn;
var
  mWindow: TWindowAccess;
  mCenter: IAtlasNotificationCenter;
  mDrawn: Integer;
begin
  mDrawn := 0;
  mCenter := HistoryCenter(TArray<string>.Create('ATL-1'), nil);
  PutPicture(mCenter, 'ATL-1', 'Öffnen', CountingPicture(
    procedure(AArea: TRect)
    begin
      Inc(mDrawn);
    end));
  mWindow := NewWindow(mCenter);
  try
    mWindow.Paint;
    Assert.AreEqual(1, mDrawn);
    (mCenter as IAtlasNotificationHistory).Release(TAtlasNotificationSources.cIssues);
    mWindow.Paint;
    LinkPoints(mWindow);
    Assert.AreEqual(1, mDrawn);
    Assert.AreEqual(1, Integer(Length(mWindow.Rows)), 'noch die alte Liste');
    mWindow.Reload;
    mWindow.Paint;
    Assert.AreEqual(0, Integer(Length(mWindow.Rows)));
  finally
    mWindow.Free;
  end;
end;

/// <summary>Zeile oben in der Liste, nachdem das Mausrad ACount-mal um ADelta gedreht wurde.</summary>
function TopRowAfterWheel(ADelta, ACount: Integer): Integer;
const
  cEntries = 60;
var
  mKeys: TArray<string>;
  mWindow: TWindowAccess;
  mIndex, mRow: Integer;
begin
  mKeys := nil;
  SetLength(mKeys, cEntries);
  for mIndex := 0 to High(mKeys) do
  begin
    mKeys[mIndex] := 'A-' + mIndex.ToString;
  end;
  mWindow := NewWindow(HistoryCenter(mKeys, nil));
  try
    for mIndex := 1 to ACount do
    begin
      mWindow.DoMouseWheel([], ADelta, TPoint.Create(0, 0));
    end;
    mWindow.MouseUp(mbLeft, [], 1, mWindow.ClientHeight div 2);
    mRow := mWindow.Selected;
  finally
    mWindow.Free;
  end;
  Result := mRow;
end;

procedure TAtlasNotificationsWindowTests.WheelFractionsAddUp;
const
  cNotches = 10;
  cParts = 4;
var
  mStart, mWhole: Integer;
begin
  mStart := TopRowAfterWheel(0, 1);
  mWhole := TopRowAfterWheel(-WHEEL_DELTA, cNotches);
  Assert.IsTrue(mWhole > mStart, 'ganze Rasten blättern');
  Assert.AreEqual(mWhole, TopRowAfterWheel(-WHEEL_DELTA div cParts, cNotches * cParts));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotificationsWindowTests);

end.
