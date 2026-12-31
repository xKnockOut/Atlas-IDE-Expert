unit Atlas.IDE.Bookmarks.Marks.Hosting.TourBarView.Tests;

// Leiste eines Code-Rundgangs (#2551): Knöpfe rechts in fester Reihenfolge, Zurück und Früher nicht beim ersten,
// Weiter nicht beim letzten Schritt, Klicks nur auf freigegebene Knöpfe.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Bookmarks.Marks.Hosting.TourBarView;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasTourBarTests = class
  private
    FForm: TForm;
    FBar: TAtlasTourBar;
    FClicked: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ButtonsStandRightInOrder;
    [Test]
    procedure FirstAndLastStepLockButtons;
    [Test]
    procedure ClicksReachEnabledButtons;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Atlas.IDE.Bookmarks.Marks.Contract;

function Sample(ACanPrevious, ACanNext: Boolean): TAtlasTourBarView;
begin
  Result := Default(TAtlasTourBarView);
  Result.Title := 'Rundgang „Einstieg“ · Schritt 1 von 3';
  Result.Text := 'Hier wird geprüft';
  Result.CanPrevious := ACanPrevious;
  Result.CanNext := ACanNext;
end;

function Middle(const ARect: TRect): TPoint;
begin
  Result := TPoint.Create((ARect.Left + ARect.Right) div 2, (ARect.Top + ARect.Bottom) div 2);
end;

{ TAtlasTourBarTests }

procedure TAtlasTourBarTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 1000;
  FForm.Height := 200;
  FBar := TAtlasTourBar.Create(FForm);
  FBar.Parent := FForm;
  FBar.Align := alTop;
  FBar.HandleNeeded;
  FClicked := '';
end;

procedure TAtlasTourBarTests.TearDown;
begin
  // Die Leiste gehört dem Formular.
  FBar := nil;
  FreeAndNil(FForm);
  FClicked := '';
end;

procedure TAtlasTourBarTests.ButtonsStandRightInOrder;
var
  mButton: TAtlasTourButton;
begin
  FBar.SetView(Sample(True, True));
  for mButton := Low(TAtlasTourButton) to Pred(High(TAtlasTourButton)) do
  begin
    Assert.IsFalse(FBar.ButtonRect(mButton).IsEmpty);
    Assert.IsTrue(FBar.ButtonRect(mButton).Right <= FBar.ButtonRect(Succ(mButton)).Left, IntToStr(Ord(mButton)));
  end;
  Assert.IsTrue(FBar.ButtonRect(TAtlasTourButton.Close).Right <= FBar.ClientWidth, 'in der Leiste');
end;

procedure TAtlasTourBarTests.FirstAndLastStepLockButtons;
begin
  Assert.IsFalse(TAtlasTourBar.CanPress(Sample(False, True), TAtlasTourButton.Previous));
  Assert.IsFalse(TAtlasTourBar.CanPress(Sample(False, True), TAtlasTourButton.Earlier));
  Assert.IsTrue(TAtlasTourBar.CanPress(Sample(False, True), TAtlasTourButton.Next));
  Assert.IsFalse(TAtlasTourBar.CanPress(Sample(True, False), TAtlasTourButton.Next));
  Assert.IsTrue(TAtlasTourBar.CanPress(Sample(False, False), TAtlasTourButton.Close));
  Assert.IsTrue(TAtlasTourBar.CanPress(Sample(False, False), TAtlasTourButton.Remove));
end;

procedure TAtlasTourBarTests.ClicksReachEnabledButtons;
var
  mPoint: TPoint;
begin
  FBar.SetView(Sample(False, True));
  FBar.OnButton :=
    procedure(AButton: TAtlasTourButton)
    begin
      FClicked := FClicked + IntToStr(Ord(AButton));
    end;
  mPoint := Middle(FBar.ButtonRect(TAtlasTourButton.Previous));
  FBar.ClickAt(mPoint.X, mPoint.Y);
  mPoint := Middle(FBar.ButtonRect(TAtlasTourButton.Next));
  FBar.ClickAt(mPoint.X, mPoint.Y);
  mPoint := Middle(FBar.ButtonRect(TAtlasTourButton.Close));
  FBar.ClickAt(mPoint.X, mPoint.Y);
  FBar.ClickAt(2, 2);
  Assert.AreEqual('15', FClicked, 'Zurück gesperrt, Text links ist kein Knopf');
  FBar.OnButton := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTourBarTests);

end.
