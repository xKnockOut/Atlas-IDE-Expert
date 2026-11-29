unit Atlas.Vcl.Controls.ListBox.Tests;

// Liste ohne Flackern: WM_ERASEBKGND füllt nur die Fläche unter der letzten
// Zeile (ohne Zeilen die ganze Liste), am Bildschirm wie beim Löschen in
// einen Puffer (wParam = lParam); die Zeilen bleiben unberührt. Gefüllt wird
// mit dem Pinsel, mit dem die Liste ihre Zeilen malt: unter dem Thema der IDE
// mit dem des Stils (CN_CTLCOLORLISTBOX), nicht weiß aus clWindow.

interface

uses
  Winapi.Messages,
  System.Classes,
  DUnitX.TestFramework,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Vcl.Controls.ListBox;

type
  /// <summary>Liste, die wie unter dem Stil der IDE den Pinsel für ihre Zeilen selbst bestimmt (Aqua).</summary>
  TStyledListBox = class(TAtlasListBox)
  private
    FRowBrush: TBrush;
    procedure CNCtlColorListBox(var Message: TMessage); message CN_CTLCOLORLISTBOX;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

  [TestFixture]
  TAtlasListBoxTests = class
  private
    FForm: TForm;
    FList: TAtlasListBox;
    FRowPixel: Integer;
    FFreePixel: Integer;
    FResult: NativeInt;
    /// <summary>Bild in Rot in der Größe der Liste, WM_ERASEBKGND mit dessen DC; merkt die Farbe mitten in der
    /// ersten Zeile und unter der letzten. AIntoBuffer wie beim Löschen in einen Puffer (wParam = lParam).</summary>
    procedure Erase(AIntoBuffer: Boolean);
    procedure AddRows(ACount: Integer);
    /// <summary>AList statt der bisherigen Liste, eingerichtet wie in SetUp (selbst gezeichnet, Lime).</summary>
    procedure UseList(AList: TAtlasListBox);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KeepsRowsOnScreen;
    [Test]
    procedure KeepsRowsIntoBuffer;
    [Test]
    procedure WithoutRowsFillsAll;
    [Test]
    procedure FullListLeavesNothingFree;
    [Test]
    procedure StandardListFillsWithStyleBrush;
    [Test]
    procedure OwnerDrawFillsWithStyleBrush;
    [Test]
    procedure WithoutStyledClientKeepsOwnColor;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  Vcl.StdCtrls;

const
  cRowHeight = 16;

{ TStyledListBox }

constructor TStyledListBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FRowBrush := TBrush.Create;
  FRowBrush.Color := clAqua;
end;

destructor TStyledListBox.Destroy;
begin
  FRowBrush.Free;
  inherited Destroy;
end;

procedure TStyledListBox.CNCtlColorListBox(var Message: TMessage);
begin
  Message.Result := LRESULT(FRowBrush.Handle);
end;

{ TAtlasListBoxTests }

procedure TAtlasListBoxTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  UseList(TAtlasListBox.Create(FForm));
end;

procedure TAtlasListBoxTests.UseList(AList: TAtlasListBox);
begin
  FList.Free;
  FList := AList;
  FList.Parent := FForm;
  FList.Style := lbOwnerDrawFixed;
  FList.ItemHeight := cRowHeight;
  FList.BorderStyle := bsNone;
  FList.SetBounds(0, 0, FList.ScaleValue(120), FList.ScaleValue(10 * cRowHeight));
  FList.Color := clLime;
  FList.HandleNeeded;
end;

procedure TAtlasListBoxTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FList := nil;
end;

procedure TAtlasListBoxTests.AddRows(ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 1 to ACount do
  begin
    FList.Items.Add('Zeile');
  end;
end;

procedure TAtlasListBoxTests.Erase(AIntoBuffer: Boolean);
var
  mBitmap: Vcl.Graphics.TBitmap;
  mDC: HDC;
  mLParam: LPARAM;
begin
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.SetSize(FList.ClientWidth, FList.ClientHeight);
    mBitmap.Canvas.Brush.Color := clRed;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, mBitmap.Width, mBitmap.Height));
    mDC := mBitmap.Canvas.Handle;
    mLParam := 0;
    if AIntoBuffer then
    begin
      mLParam := LPARAM(mDC);
    end;
    // Count und ItemRect schicken der Liste Nachrichten; nach jeder gibt TWinControl.MainWndProc alle
    // ungesperrten Bitmap-DCs frei (FreeMemoryContexts). Gesperrt bleibt mDC gültig.
    mBitmap.Canvas.Lock;
    try
      FResult := FList.Perform(WM_ERASEBKGND, WPARAM(mDC), mLParam);
    finally
      mBitmap.Canvas.Unlock;
    end;
    FRowPixel := ColorToRGB(mBitmap.Canvas.Pixels[4, cRowHeight div 2]);
    FFreePixel := ColorToRGB(mBitmap.Canvas.Pixels[4, mBitmap.Height - 2]);
  finally
    mBitmap.Free;
  end;
end;

procedure TAtlasListBoxTests.KeepsRowsOnScreen;
begin
  AddRows(2);
  Erase(False);
  // Die Zeile malt sich selbst; vorher leer gefüllt blitzte sie auf.
  Assert.AreEqual(Integer(ColorToRGB(clRed)), FRowPixel);
  Assert.AreEqual(Integer(ColorToRGB(clLime)), FFreePixel);
  Assert.AreEqual(Integer(1), Integer(FResult));
end;

procedure TAtlasListBoxTests.KeepsRowsIntoBuffer;
begin
  AddRows(2);
  Erase(True);
  Assert.AreEqual(Integer(ColorToRGB(clRed)), FRowPixel);
  Assert.AreEqual(Integer(ColorToRGB(clLime)), FFreePixel);
end;

procedure TAtlasListBoxTests.WithoutRowsFillsAll;
begin
  Erase(False);
  Assert.AreEqual(Integer(ColorToRGB(clLime)), FRowPixel);
  Assert.AreEqual(Integer(ColorToRGB(clLime)), FFreePixel);
end;

procedure TAtlasListBoxTests.FullListLeavesNothingFree;
begin
  AddRows(20);
  Assert.IsTrue(FList.FreeArea.IsEmpty);
  Erase(False);
  Assert.AreEqual(Integer(ColorToRGB(clRed)), FFreePixel);
end;

procedure TAtlasListBoxTests.StandardListFillsWithStyleBrush;
begin
  UseList(TStyledListBox.Create(FForm));
  FList.Style := lbStandard;
  AddRows(2);
  Erase(False);
  // Vorher clWindow: unter dem dunklen Thema weiß unter der letzten Zeile.
  Assert.AreEqual(Integer(ColorToRGB(clAqua)), FFreePixel);
  Assert.AreEqual(Integer(ColorToRGB(clRed)), FRowPixel);
end;

procedure TAtlasListBoxTests.OwnerDrawFillsWithStyleBrush;
begin
  UseList(TStyledListBox.Create(FForm));
  Erase(False);
  Assert.AreEqual(Integer(ColorToRGB(clAqua)), FFreePixel);
end;

procedure TAtlasListBoxTests.WithoutStyledClientKeepsOwnColor;
begin
  UseList(TStyledListBox.Create(FForm));
  FList.StyleElements := FList.StyleElements - [seClient];
  AddRows(2);
  Erase(False);
  // Der Besitzer malt seine Zeilen in der eigenen Farbe; die Fläche darunter passt dazu.
  Assert.AreEqual(Integer(ColorToRGB(clLime)), FFreePixel);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasListBoxTests);

end.
