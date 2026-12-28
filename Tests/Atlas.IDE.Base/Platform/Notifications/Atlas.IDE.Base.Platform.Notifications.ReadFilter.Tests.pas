unit Atlas.IDE.Base.Platform.Notifications.ReadFilter.Tests;

// Filter „Alle | Ungelesen | Gelesen“ der Benachrichtigungsliste (#3743): Maus, Tastatur, Meldung nur bei einer Änderung,
// Leertext je Wahl.

interface

uses
  DUnitX.TestFramework,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Platform.Notifications.ReadFilter;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasNotificationReadFilterTests = class
  private
    FPopup: TAtlasPopupForm;
    FFilter: TAtlasNotificationReadFilter;
    FChanges: Integer;
    /// <summary>Zählt OnChange.</summary>
    procedure Changed(Sender: TObject);
  public
    /// <summary>Filter in einem Fenster ohne Rahmen.</summary>
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Klick auf eine Wahl schaltet um und meldet einmal; dieselbe Wahl und die Beschriftung davor nichts.
    /// </summary>
    [Test]
    procedure ClickChooses;
    /// <summary>Die Wahlen liegen ohne Lücke nebeneinander, und die gewählte verschiebt die übrigen nicht.</summary>
    [Test]
    procedure ChoiceMovesNothing;
    /// <summary>Links und rechts bis zum Rand; am Rand ist die Taste verbraucht, meldet aber nichts.</summary>
    [Test]
    procedure ArrowsStopAtTheEnds;
    /// <summary>Ungelesen, gelesen und alle: jeder Eintrag gehört zu „Alle“ und genau einer der beiden anderen.</summary>
    [Test]
    procedure ShowsByReadState;
    /// <summary>Jede Wahl hat ihren eigenen Leertext.</summary>
    [Test]
    procedure EmptyTextNamesTheChoice;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Strings;

type
  /// <summary>Zugang zu Tastatur, Maus und Zeichnen.</summary>
  TFilterAccess = class(TAtlasNotificationReadFilter);

{ TAtlasNotificationReadFilterTests }

procedure TAtlasNotificationReadFilterTests.Setup;
begin
  FChanges := 0;
  FPopup := TAtlasPopupForm.CreatePopup(nil, TAtlasColors.Light);
  FFilter := TAtlasNotificationReadFilter.CreateFor(FPopup);
  FFilter.Parent := FPopup;
  FFilter.SetBounds(0, 0, FFilter.FitWidth, 30);
  FFilter.OnChange := Changed;
end;

procedure TAtlasNotificationReadFilterTests.TearDown;
begin
  FFilter := nil;
  FreeAndNil(FPopup);
end;

procedure TAtlasNotificationReadFilterTests.Changed(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure TAtlasNotificationReadFilterTests.ClickChooses;
var
  mPoint: TPoint;
begin
  mPoint := FFilter.OptionRect(TAtlasNotificationReadState.Read).CenterPoint;
  TFilterAccess(FFilter).MouseMove([], mPoint.X, mPoint.Y);
  Assert.AreEqual(Integer(crHandPoint), Integer(FFilter.Cursor));
  TFilterAccess(FFilter).MouseUp(mbRight, [], mPoint.X, mPoint.Y);
  Assert.AreEqual(0, FChanges, 'nur die linke Taste');
  TFilterAccess(FFilter).MouseUp(mbLeft, [], mPoint.X, mPoint.Y);
  Assert.AreEqual<TAtlasNotificationReadState>(TAtlasNotificationReadState.Read, FFilter.State);
  Assert.AreEqual(1, FChanges);
  TFilterAccess(FFilter).MouseUp(mbLeft, [], mPoint.X, mPoint.Y);
  Assert.AreEqual(1, FChanges, 'schon gewählt');
  TFilterAccess(FFilter).MouseMove([], 1, mPoint.Y);
  Assert.AreEqual(Integer(crDefault), Integer(FFilter.Cursor), 'Beschriftung „Filter:“');
  TFilterAccess(FFilter).MouseUp(mbLeft, [], 1, mPoint.Y);
  Assert.AreEqual<TAtlasNotificationReadState>(TAtlasNotificationReadState.Read, FFilter.State);
  TFilterAccess(FFilter).Paint;
end;

procedure TAtlasNotificationReadFilterTests.ChoiceMovesNothing;
var
  mRead, mUnread: TRect;
begin
  mUnread := FFilter.OptionRect(TAtlasNotificationReadState.Unread);
  mRead := FFilter.OptionRect(TAtlasNotificationReadState.Read);
  Assert.AreEqual(FFilter.OptionRect(TAtlasNotificationReadState.All).Right, mUnread.Left);
  Assert.AreEqual(mUnread.Right, mRead.Left);
  Assert.AreEqual(FFilter.FitWidth, mRead.Right);
  FFilter.State := TAtlasNotificationReadState.Unread;
  Assert.AreEqual(mRead.Left, FFilter.OptionRect(TAtlasNotificationReadState.Read).Left);
  Assert.AreEqual(mRead.Right, FFilter.FitWidth);
end;

procedure TAtlasNotificationReadFilterTests.ArrowsStopAtTheEnds;
var
  mKey: Word;
begin
  mKey := VK_RIGHT;
  TFilterAccess(FFilter).KeyDown(mKey, []);
  Assert.AreEqual(0, Integer(mKey), 'verbraucht');
  Assert.AreEqual<TAtlasNotificationReadState>(TAtlasNotificationReadState.Unread, FFilter.State);
  Assert.IsTrue(FFilter.MoveKey(VK_RIGHT));
  Assert.AreEqual(2, FChanges);
  Assert.IsTrue(FFilter.MoveKey(VK_RIGHT), 'am Rand verbraucht');
  Assert.AreEqual<TAtlasNotificationReadState>(TAtlasNotificationReadState.Read, FFilter.State);
  Assert.IsTrue(FFilter.MoveKey(VK_LEFT));
  Assert.IsTrue(FFilter.MoveKey(VK_LEFT));
  Assert.IsTrue(FFilter.MoveKey(VK_LEFT));
  Assert.AreEqual<TAtlasNotificationReadState>(TAtlasNotificationReadState.All, FFilter.State);
  Assert.AreEqual(4, FChanges, 'am Rand keine Meldung');
  Assert.IsFalse(FFilter.MoveKey(VK_DOWN), 'gehört der Liste');
end;

procedure TAtlasNotificationReadFilterTests.ShowsByReadState;
var
  mCenter: IAtlasNotificationCenter;
begin
  mCenter := TAtlasNotificationCenter.Create;
  mCenter.Notify('build', TAtlasNotificationSeverity.Info, 'Build fertig', '');
  Assert.IsTrue(FFilter.Shows(mCenter.Items()[0]), 'alle');
  FFilter.State := TAtlasNotificationReadState.Read;
  Assert.IsFalse(FFilter.Shows(mCenter.Items()[0]));
  mCenter.MarkAllRead;
  Assert.IsTrue(FFilter.Shows(mCenter.Items()[0]));
  FFilter.State := TAtlasNotificationReadState.Unread;
  Assert.IsFalse(FFilter.Shows(mCenter.Items()[0]));
  FFilter.State := TAtlasNotificationReadState.All;
  Assert.IsTrue(FFilter.Shows(mCenter.Items()[0]), 'alle, auch gelesen');
end;

procedure TAtlasNotificationReadFilterTests.EmptyTextNamesTheChoice;
begin
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsEmpty), FFilter.EmptyText);
  FFilter.State := TAtlasNotificationReadState.Unread;
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsEmptyUnread),
    FFilter.EmptyText);
  FFilter.State := TAtlasNotificationReadState.Read;
  Assert.AreEqual(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsEmptyRead), FFilter.EmptyText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotificationReadFilterTests);

end.
