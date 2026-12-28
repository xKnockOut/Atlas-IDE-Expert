unit Atlas.Vcl.Controls.ToolRow.Tests;

// Umbrechende Kopfleiste: Rechnung mit einem linken Element (aus dem Speicherfenster #858 übernommen), mit mehreren
// linken Elementen, und die Leiste selbst (Höhe folgt der Zeilenzahl).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasToolRowTests = class
  public
    [Test]
    procedure BarFitsOneRowWhenWide;
    [Test]
    procedure BarWrapsButtonsWhenNarrow;
    [Test]
    procedure BarStaysInsideAt200Px;
    [Test]
    procedure BarSkipsHiddenControls;
    [Test]
    procedure SeveralLeftInOneRow;
    [Test]
    procedure SeveralLeftWrap;
    [Test]
    procedure RowGrowsWhenNarrow;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.Vcl.Controls.ToolRow;

function BarWidths(ASeries: Integer): TArray<Integer>;
begin
  Result := TArray<Integer>.Create(ASeries, 96, 96, 96);
end;

/// <summary>Keine zwei sichtbaren Rechtecke überlappen, alle liegen in AWidth x AHeight.</summary>
procedure AssertNoOverlap(const ALayout: TAtlasToolRowLayout; AWidth: Integer);
var
  mOuter, mInner: Integer;
  mCut: TRect;
begin
  for mOuter := 0 to High(ALayout.Rects) do
  begin
    if ALayout.Rects[mOuter].IsEmpty then
    begin
      Continue;
    end;
    Assert.IsTrue(ALayout.Rects[mOuter].Left >= 0, 'links ' + IntToStr(mOuter));
    Assert.IsTrue(ALayout.Rects[mOuter].Right <= AWidth, 'rechts ' + IntToStr(mOuter));
    Assert.IsTrue(ALayout.Rects[mOuter].Bottom <= ALayout.Height, 'unten ' + IntToStr(mOuter));
    for mInner := mOuter + 1 to High(ALayout.Rects) do
    begin
      Assert.IsFalse(IntersectRect(mCut, ALayout.Rects[mOuter], ALayout.Rects[mInner]),
        Format('%d und %d überlappen', [mOuter, mInner]));
    end;
  end;
end;

{ TAtlasToolRowTests }

procedure TAtlasToolRowTests.BarFitsOneRowWhenWide;
var
  mLayout: TAtlasToolRowLayout;
begin
  mLayout := TAtlasToolRowLayout.Arrange(600, BarWidths(170), 1, 100, 32, 3);
  Assert.AreEqual(32, mLayout.Height);
  Assert.AreEqual(170, mLayout.Rects[0].Width);
  Assert.AreEqual(597, mLayout.Rects[3].Right, 'Knöpfe rechtsbündig');
  AssertNoOverlap(mLayout, 600);
end;

procedure TAtlasToolRowTests.BarWrapsButtonsWhenNarrow;
var
  mLayout: TAtlasToolRowLayout;
begin
  // Gemeldet: ~310 px, die Wahl der Reihe überdeckte die Knöpfe.
  mLayout := TAtlasToolRowLayout.Arrange(310, BarWidths(170), 1, 100, 32, 3);
  Assert.IsTrue(mLayout.Height > 32, 'zweite Zeile');
  Assert.AreEqual(3, mLayout.Rects[1].Top - 32, 'Knöpfe ab Zeile 2');
  AssertNoOverlap(mLayout, 310);
  // Etwas breiter: Wahl schrumpft auf ihre Mindestbreite, alles in einer Zeile.
  mLayout := TAtlasToolRowLayout.Arrange(420, BarWidths(170), 1, 100, 32, 3);
  Assert.AreEqual(32, mLayout.Height);
  Assert.IsTrue(mLayout.Rects[0].Width >= 100);
  AssertNoOverlap(mLayout, 420);
end;

procedure TAtlasToolRowTests.BarStaysInsideAt200Px;
var
  mWidth: Integer;
  mLayout: TAtlasToolRowLayout;
begin
  for mWidth := 120 to 700 do
  begin
    mLayout := TAtlasToolRowLayout.Arrange(mWidth, BarWidths(170), 1, 100, 32, 3);
    AssertNoOverlap(mLayout, mWidth);
  end;
  mLayout := TAtlasToolRowLayout.Arrange(200, BarWidths(170), 1, 100, 32, 3);
  Assert.AreEqual(170, mLayout.Rects[0].Width);
  Assert.AreEqual(26, mLayout.Rects[3].Height, 'Knopfhöhe: Zeile minus Rand');
end;

procedure TAtlasToolRowTests.BarSkipsHiddenControls;
var
  mLayout: TAtlasToolRowLayout;
begin
  mLayout := TAtlasToolRowLayout.Arrange(310, TArray<Integer>.Create(170, 0, 96, 0), 1, 100, 32, 3);
  Assert.IsTrue(mLayout.Rects[1].IsEmpty);
  Assert.IsTrue(mLayout.Rects[3].IsEmpty);
  Assert.AreEqual(32, mLayout.Height);
  AssertNoOverlap(mLayout, 310);
  mLayout := TAtlasToolRowLayout.Arrange(200, TArray<Integer>.Create(0, 96, 96, 96), 1, 100, 32, 3);
  Assert.IsTrue(mLayout.Rects[0].IsEmpty);
  AssertNoOverlap(mLayout, 200);
end;


procedure TAtlasToolRowTests.SeveralLeftInOneRow;
var
  mLayout: TAtlasToolRowLayout;
begin
  // Lauf-Beschriftung, Auswahl, zwei Kästchen links; zwei Knöpfe rechts.
  mLayout := TAtlasToolRowLayout.Arrange(800, TArray<Integer>.Create(40, 180, 120, 120, 96, 96), 4, 100, 32, 3);
  Assert.AreEqual(32, mLayout.Height);
  Assert.AreEqual(3, mLayout.Rects[0].Left);
  Assert.AreEqual(mLayout.Rects[0].Right + 3, mLayout.Rects[1].Left, 'links nacheinander');
  Assert.AreEqual(797, mLayout.Rects[5].Right, 'Knöpfe rechtsbündig');
  AssertNoOverlap(mLayout, 800);
end;

procedure TAtlasToolRowTests.SeveralLeftWrap;
var
  mWidth: Integer;
  mLayout: TAtlasToolRowLayout;
begin
  mLayout := TAtlasToolRowLayout.Arrange(300, TArray<Integer>.Create(180, 120, 96), 2, 100, 32, 3);
  Assert.IsTrue(mLayout.Height >= 64, 'umgebrochen');
  Assert.IsTrue(mLayout.Rects[2].Top > mLayout.Rects[0].Top, 'Knopf in eigener Zeile');
  AssertNoOverlap(mLayout, 300);
  for mWidth := 120 to 900 do
  begin
    mLayout := TAtlasToolRowLayout.Arrange(mWidth, TArray<Integer>.Create(40, 180, 120, 120, 96, 96), 4, 100, 32,
      3);
    AssertNoOverlap(mLayout, mWidth);
  end;
end;

procedure TAtlasToolRowTests.RowGrowsWhenNarrow;
var
  mForm: TForm;
  mRow: TAtlasToolRow;
  mBox: TComboBox;
  mButton: TButton;
begin
  mForm := TForm.CreateNew(nil);
  try
    // Ausgerichtet wird nur mit Fenster.
    mForm.HandleNeeded;
    mRow := TAtlasToolRow.Create(mForm);
    mRow.Parent := mForm;
    mRow.HandleNeeded;
    mBox := TComboBox.Create(mForm);
    mBox.Parent := mRow;
    mButton := TButton.Create(mForm);
    mButton.Parent := mRow;
    mRow.SetItems(TArray<TControl>.Create(mBox), TArray<TControl>.Create(mButton), TArray<Integer>.Create(170, 96));
    mRow.Width := mRow.ScaleValue(600);
    Assert.AreEqual(mRow.ScaleValue(TAtlasToolRow.cRowHeight), mRow.Height, 'breit: eine Zeile');
    mRow.Width := mRow.ScaleValue(200);
    Assert.IsTrue(mRow.Height > mRow.ScaleValue(TAtlasToolRow.cRowHeight), 'schmal: zwei Zeilen');
    Assert.IsTrue(mButton.Top >= mBox.Top + mBox.Height, 'Knopf unter der Auswahl');
  finally
    mForm.Free;
  end;
end;

end.
