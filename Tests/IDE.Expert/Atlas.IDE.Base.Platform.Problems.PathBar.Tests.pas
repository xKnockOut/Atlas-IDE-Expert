unit Atlas.IDE.Base.Platform.Problems.PathBar.Tests;

// Leiste des Wegs zu einem Datenflussbefund (#2574): Knöpfe ◀ ▶ ✕ rechts in fester Reihenfolge, ◀ nicht beim ersten,
// ▶ nicht beim letzten Schritt, Klicks nur auf freigegebene Knöpfe, Text „Schritt n von m“.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Base.Platform.Problems.PathBar;

type
  [TestFixture]
  TAtlasPathBarTests = class
  private
    FForm: TForm;
    FBar: TAtlasPathBar;
    FClicked: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ButtonsStandRightInOrder;
    [Test]
    procedure FirstAndLastStepLockTheArrows;
    [Test]
    procedure ClicksReachEnabledButtons;
    [Test]
    procedure HeadingNamesStepAndCount;
    [Test]
    procedure ButtonsCarryThreeGlyphs;
    [Test]
    procedure TooltipNamesStepAndText;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls;

function Sample(AStep, ACount: Integer): TAtlasPathBarView;
begin
  Result := Default(TAtlasPathBarView);
  Result.Step := AStep;
  Result.Count := ACount;
  Result.Text := 'L freigegeben';
  Result.CanPrevious := AStep > 1;
  Result.CanNext := AStep < ACount;
end;

function Middle(const ARect: TRect): TPoint;
begin
  Result := TPoint.Create((ARect.Left + ARect.Right) div 2, (ARect.Top + ARect.Bottom) div 2);
end;

{ TAtlasPathBarTests }

procedure TAtlasPathBarTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 1000;
  FForm.Height := 200;
  FBar := TAtlasPathBar.Create(FForm);
  FBar.Parent := FForm;
  FBar.Align := alTop;
  FBar.HandleNeeded;
  FClicked := '';
end;

procedure TAtlasPathBarTests.TearDown;
begin
  FClicked := '';
  // Die Leiste gehört dem Formular.
  FBar := nil;
  FreeAndNil(FForm);
end;

procedure TAtlasPathBarTests.ButtonsStandRightInOrder;
var
  mButton: TAtlasPathBarButton;
begin
  FBar.SetView(Sample(2, 4));
  for mButton := Low(TAtlasPathBarButton) to Pred(High(TAtlasPathBarButton)) do
  begin
    Assert.IsFalse(FBar.ButtonRect(mButton).IsEmpty);
    Assert.IsTrue(FBar.ButtonRect(mButton).Right <= FBar.ButtonRect(Succ(mButton)).Left, IntToStr(Ord(mButton)));
  end;
  Assert.IsTrue(FBar.ButtonRect(TAtlasPathBarButton.Close).Right <= FBar.ClientWidth, 'in der Leiste');
end;

procedure TAtlasPathBarTests.FirstAndLastStepLockTheArrows;
begin
  Assert.IsFalse(TAtlasPathBar.CanPress(Sample(1, 4), TAtlasPathBarButton.Previous), 'am Anfang kein ◀');
  Assert.IsTrue(TAtlasPathBar.CanPress(Sample(1, 4), TAtlasPathBarButton.Next));
  Assert.IsTrue(TAtlasPathBar.CanPress(Sample(2, 4), TAtlasPathBarButton.Previous));
  Assert.IsFalse(TAtlasPathBar.CanPress(Sample(4, 4), TAtlasPathBarButton.Next), 'am Ende kein ▶');
  Assert.IsTrue(TAtlasPathBar.CanPress(Sample(1, 4), TAtlasPathBarButton.Close));
end;

procedure TAtlasPathBarTests.ClicksReachEnabledButtons;
var
  mPoint: TPoint;
begin
  FBar.SetView(Sample(1, 4));
  FBar.OnButton :=
    procedure(AButton: TAtlasPathBarButton)
    begin
      FClicked := FClicked + IntToStr(Ord(AButton));
    end;
  mPoint := Middle(FBar.ButtonRect(TAtlasPathBarButton.Previous));
  FBar.ClickAt(mPoint.X, mPoint.Y);
  mPoint := Middle(FBar.ButtonRect(TAtlasPathBarButton.Next));
  FBar.ClickAt(mPoint.X, mPoint.Y);
  mPoint := Middle(FBar.ButtonRect(TAtlasPathBarButton.Close));
  FBar.ClickAt(mPoint.X, mPoint.Y);
  FBar.ClickAt(2, 2);
  Assert.AreEqual('12', FClicked, '◀ gesperrt, Text links ist kein Knopf');
  FBar.OnButton := nil;
end;

procedure TAtlasPathBarTests.HeadingNamesStepAndCount;
begin
  Assert.IsTrue(TAtlasPathBar.Heading(Sample(2, 4)).Contains('2'));
  Assert.IsTrue(TAtlasPathBar.Heading(Sample(2, 4)).Contains('4'));
end;

procedure TAtlasPathBarTests.ButtonsCarryThreeGlyphs;
begin
  Assert.AreEqual(#$25C0, TAtlasPathBar.Caption(TAtlasPathBarButton.Previous));
  Assert.AreEqual(#$25B6, TAtlasPathBar.Caption(TAtlasPathBarButton.Next));
  Assert.AreEqual(#$2715, TAtlasPathBar.Caption(TAtlasPathBarButton.Close));
end;

procedure TAtlasPathBarTests.TooltipNamesStepAndText;
begin
  FBar.SetView(Sample(2, 4));
  Assert.IsTrue(FBar.Hint.Contains('2'), 'Schritt');
  Assert.IsTrue(FBar.Hint.Contains('L freigegeben'), 'Beschriftung');
  Assert.AreEqual(TAtlasPathBar.TextTip(Sample(2, 4)), FBar.Hint);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPathBarTests);

end.
