unit Atlas.Vcl.Options.CaptionRow.Tests;

// Zeile der Optionsseite mit Beschriftung und Feldspalte (#3554): Eine lange Beschriftung bricht vor der Spalte um,
// statt unter dem Feld zu liegen; kurze bleiben einzeilig. Neue Schrift und Skalieren rechnen neu.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsCaptionRowTests = class
  public
    [Test]
    procedure ShortCaptionStaysOneLine;
    [Test]
    procedure LongCaptionWrapsBeforeColumn;
    [Test]
    procedure FieldAtColumnLeavesCaptionVisible;
    [Test]
    procedure LargerFontWraps;
    [Test]
    procedure ScalingMovesColumn;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.Vcl.Options.CaptionRow;

const
  cColumn = 280;
  cShortText = 'Ab Zeilen:';
  cLongText = 'Ab wie vielen Zeilen ein Block (if/else, Schleife, try, case, with) im Kopf erscheint (5 bis 1000):';

function NewRow(AForm: TForm; const ACaption: string): TAtlasSettingsCaptionRow;
begin
  Result := TAtlasSettingsCaptionRow.Create(AForm);
  Result.Parent := AForm;
  Result.Align := alTop;
  Result.SetCaption(ACaption, cColumn);
end;

{ TAtlasSettingsCaptionRowTests }

procedure TAtlasSettingsCaptionRowTests.ShortCaptionStaysOneLine;
var
  mForm: TForm;
  mRow: TAtlasSettingsCaptionRow;
begin
  mForm := TForm.CreateNew(nil);
  try
    mRow := NewRow(mForm, cShortText);
    Assert.IsFalse(mRow.Wrapped);
    Assert.AreEqual(mRow.ScaleValue(TAtlasSettingsCaptionRow.cRowHeight), mRow.Height);
    Assert.IsTrue(mRow.CaptionLabel.BoundsRect.Right < mRow.Column);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasSettingsCaptionRowTests.LongCaptionWrapsBeforeColumn;
var
  mForm: TForm;
  mRow: TAtlasSettingsCaptionRow;
begin
  mForm := TForm.CreateNew(nil);
  try
    mRow := NewRow(mForm, cLongText);
    Assert.IsTrue(mRow.Wrapped);
    Assert.IsTrue(mRow.CaptionLabel.BoundsRect.Right < mRow.Column, 'Beschriftung endet vor der Spalte');
    Assert.IsTrue(mRow.Height > mRow.ScaleValue(TAtlasSettingsCaptionRow.cRowHeight), 'Zeile wächst');
    Assert.IsTrue(mRow.CaptionLabel.BoundsRect.Bottom <= mRow.Height, 'Beschriftung ganz in der Zeile');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasSettingsCaptionRowTests.FieldAtColumnLeavesCaptionVisible;
var
  mForm: TForm;
  mRow: TAtlasSettingsCaptionRow;
  mEdit: TEdit;
  mOverlap: TRect;
begin
  mForm := TForm.CreateNew(nil);
  try
    mForm.Width := mForm.ScaleValue(800);
    mRow := NewRow(mForm, cLongText);
    mEdit := TEdit.Create(mForm);
    mEdit.Parent := mRow;
    mEdit.Left := mRow.Column;
    mEdit.Top := 1;
    Assert.IsFalse(IntersectRect(mOverlap, mEdit.BoundsRect, mRow.CaptionLabel.BoundsRect),
      'Feld verdeckt die Beschriftung nicht');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasSettingsCaptionRowTests.LargerFontWraps;
var
  mForm: TForm;
  mRow: TAtlasSettingsCaptionRow;
begin
  mForm := TForm.CreateNew(nil);
  try
    mRow := NewRow(mForm, 'Mitglieder im Hover: höchstens Zeilen');
    Assert.IsFalse(mRow.Wrapped, 'passt bei normaler Schrift');
    mForm.Font.Size := 3 * mForm.Font.Size;
    Assert.IsTrue(mRow.Wrapped, 'größere Schrift bricht um');
    Assert.IsTrue(mRow.CaptionLabel.BoundsRect.Right < mRow.Column);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasSettingsCaptionRowTests.ScalingMovesColumn;
var
  mForm: TForm;
  mRow: TAtlasSettingsCaptionRow;
  mColumn: Integer;
begin
  mForm := TForm.CreateNew(nil);
  try
    mRow := NewRow(mForm, cLongText);
    mColumn := mRow.Column;
    mRow.ScaleBy(3, 2);
    Assert.AreEqual(MulDiv(mColumn, 3, 2), mRow.Column);
    Assert.IsTrue(mRow.CaptionLabel.BoundsRect.Right < mRow.Column);
    Assert.IsTrue(mRow.CaptionLabel.BoundsRect.Bottom <= mRow.Height);
  finally
    mForm.Free;
  end;
end;

end.
