unit Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView.Tests;

// Leiste der Merge-Risiken (#3637): Knöpfe je Stand rechts in fester Reihenfolge, Klicks nur auf Knöpfe, kurze
// Warnung im schmalen Fenster.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasMergeRisksBarViewTests = class
  private
    FBar: TAtlasMergeRisksBarView;
    FClicked: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ButtonsStandRightInOrder;
    [Test]
    procedure MissingButtonsLeaveNoGap;
    [Test]
    procedure ClicksReachButtons;
    [Test]
    procedure NarrowBarShowsShortText;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Atlas.IDE.VersionControl.MergeRisks.Contract;

function Sample(ACanShow, ACanMerge: Boolean): TAtlasMergeRiskBarView;
begin
  Result := Default(TAtlasMergeRiskBarView);
  Result.Text := 'Nach dem Zusammenführen mit main passen 2 Stellen nicht mehr.';
  Result.ShortText := '2 Stellen passen nicht mehr.';
  Result.CanShow := ACanShow;
  Result.CanMerge := ACanMerge;
end;

{ TAtlasMergeRisksBarViewTests }

procedure TAtlasMergeRisksBarViewTests.Setup;
var
  mForm: TForm;
begin
  mForm := TForm.CreateNew(nil);
  mForm.Width := 1200;
  mForm.Height := 200;
  FBar := TAtlasMergeRisksBarView.Create(mForm);
  FBar.Parent := mForm;
  FBar.Align := alTop;
  FBar.HandleNeeded;
  FClicked := '';
end;

procedure TAtlasMergeRisksBarViewTests.TearDown;
begin
  // Das Formular gibt die Leiste mit frei.
  FBar.Parent.Free;
  FBar := nil;
  FClicked := '';
end;

procedure TAtlasMergeRisksBarViewTests.ButtonsStandRightInOrder;
begin
  FBar.SetView(Sample(True, True));
  Assert.IsFalse(FBar.ButtonRect(TAtlasMergeRiskButton.Show).IsEmpty);
  Assert.IsTrue(FBar.ButtonRect(TAtlasMergeRiskButton.Show).Right <=
    FBar.ButtonRect(TAtlasMergeRiskButton.Merge).Left);
  Assert.IsTrue(FBar.ButtonRect(TAtlasMergeRiskButton.Merge).Right <=
    FBar.ButtonRect(TAtlasMergeRiskButton.Close).Left);
  Assert.IsTrue(FBar.ButtonRect(TAtlasMergeRiskButton.Close).Right <= FBar.ClientWidth);
end;

procedure TAtlasMergeRisksBarViewTests.MissingButtonsLeaveNoGap;
var
  mShow: TRect;
begin
  FBar.SetView(Sample(True, True));
  mShow := FBar.ButtonRect(TAtlasMergeRiskButton.Show);
  FBar.SetView(Sample(True, False));
  Assert.IsTrue(FBar.ButtonRect(TAtlasMergeRiskButton.Merge).IsEmpty);
  Assert.IsTrue(FBar.ButtonRect(TAtlasMergeRiskButton.Show).Left > mShow.Left, 'rückt nach rechts');
  FBar.SetView(Sample(False, False));
  Assert.IsTrue(FBar.ButtonRect(TAtlasMergeRiskButton.Show).IsEmpty);
  Assert.IsFalse(FBar.ButtonRect(TAtlasMergeRiskButton.Close).IsEmpty, 'schließen geht immer');
end;

procedure TAtlasMergeRisksBarViewTests.ClicksReachButtons;
var
  mButton: TAtlasMergeRiskButton;
  mPoint: TPoint;
begin
  FBar.SetView(Sample(True, True));
  FBar.OnButton :=
    procedure(AButton: TAtlasMergeRiskButton)
    begin
      FClicked := FClicked + IntToStr(Ord(AButton));
    end;
  for mButton := Low(TAtlasMergeRiskButton) to High(TAtlasMergeRiskButton) do
  begin
    mPoint := FBar.ButtonRect(mButton).CenterPoint;
    FBar.ClickAt(mPoint.X, mPoint.Y);
  end;
  FBar.ClickAt(2, 2);
  Assert.AreEqual('012', FClicked, 'die Warnung links ist kein Knopf');
  FBar.OnButton := nil;
end;

procedure TAtlasMergeRisksBarViewTests.NarrowBarShowsShortText;
var
  mView: TAtlasMergeRiskBarView;
begin
  mView := Sample(True, True);
  FBar.SetView(mView);
  Assert.AreEqual(mView.Text, FBar.FittingText);
  FBar.Parent.Width := 420;
  Assert.AreEqual(mView.ShortText, FBar.FittingText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMergeRisksBarViewTests);

end.
