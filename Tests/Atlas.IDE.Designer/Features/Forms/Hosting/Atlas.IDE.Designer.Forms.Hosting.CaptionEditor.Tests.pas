unit Atlas.IDE.Designer.Forms.Hosting.CaptionEditor.Tests;

// Eingabefeld der Beschriftung im Designer: Schrift der Komponente, aber
// Textfarbe des Themas, damit der Text auf der Fläche des Themas lesbar ist.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasCaptionEditorTests = class
  public
    [Test]
    procedure DarkThemeWritesLightTextOverBlackComponentFont;
    [Test]
    procedure KeepsNameAndSizeOfComponentFont;
    [Test]
    procedure ThemeChangeRecolorsText;
    /// <summary>Ein Umbruch am Ende öffnet eine zweite Zeile: Das Feld ist so hoch wie mit zwei Zeilen
    /// (#4605).</summary>
    [Test]
    procedure TrailingBreakNeedsSecondLine;
  end;

implementation

uses
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Designer.Forms.Hosting.CaptionEditor,
  Atlas.IDE.Designer.Forms.Hosting.TestLogic;

type
  TEditorAccess = class(TAtlasCaptionEditor);

function NewEditor(const AColors: TAtlasColors): TAtlasCaptionEditor;
begin
  Result := TAtlasCaptionEditor.CreateEditor(nil, 0, AColors, TestDesignerLogic);
end;

{ TAtlasCaptionEditorTests }

procedure TAtlasCaptionEditorTests.DarkThemeWritesLightTextOverBlackComponentFont;
var
  mEditor: TAtlasCaptionEditor;
  mFont: TFont;
begin
  // Schwarz auf der dunklen Fläche des Themas war kaum lesbar.
  mEditor := NewEditor(TAtlasColors.Dark);
  mFont := TFont.Create;
  try
    mFont.Color := clBlack;
    TEditorAccess(mEditor).UseFont(mFont);
    Assert.AreEqual(Int64(TColor(TAtlasColors.Dark.Text)), Int64(mEditor.Memo.Font.Color), 'Textfarbe des Themas');
    Assert.AreEqual(Int64(TColor(TAtlasColors.Dark.Surface)), Int64(mEditor.Memo.Color), 'Fläche des Themas');
  finally
    mFont.Free;
    mEditor.Free;
  end;
end;

procedure TAtlasCaptionEditorTests.KeepsNameAndSizeOfComponentFont;
var
  mEditor: TAtlasCaptionEditor;
  mFont: TFont;
begin
  mEditor := NewEditor(TAtlasColors.Light);
  mFont := TFont.Create;
  try
    mFont.Name := 'Courier New';
    mFont.Size := 14;
    mFont.Style := [fsBold];
    mFont.Color := clRed;
    TEditorAccess(mEditor).UseFont(mFont);
    Assert.AreEqual('Courier New', mEditor.Memo.Font.Name);
    Assert.AreEqual(14, mEditor.Memo.Font.Size);
    Assert.IsTrue(fsBold in mEditor.Memo.Font.Style, 'Stil der Komponente');
    Assert.AreEqual(Int64(TColor(TAtlasColors.Light.Text)), Int64(mEditor.Memo.Font.Color), 'Farbe vom Thema');
    TEditorAccess(mEditor).UseFont(nil);
    Assert.AreEqual('Courier New', mEditor.Memo.Font.Name, 'ohne Schrift bleibt die bisherige');
  finally
    mFont.Free;
    mEditor.Free;
  end;
end;

procedure TAtlasCaptionEditorTests.ThemeChangeRecolorsText;
var
  mLight, mDark: TAtlasCaptionEditor;
begin
  mLight := NewEditor(TAtlasColors.Light);
  mDark := NewEditor(TAtlasColors.Dark);
  try
    Assert.AreEqual(Int64(TColor(TAtlasColors.Light.Text)), Int64(mLight.Memo.Font.Color), 'hell');
    Assert.AreEqual(Int64(TColor(TAtlasColors.Dark.Text)), Int64(mDark.Memo.Font.Color), 'dunkel');
  finally
    mDark.Free;
    mLight.Free;
  end;
end;

procedure TAtlasCaptionEditorTests.TrailingBreakNeedsSecondLine;
var
  mEditor: TAtlasCaptionEditor;
  mOne, mTwo: Integer;
begin
  mEditor := NewEditor(TAtlasColors.Light);
  try
    mEditor.Memo.Text := 'eins';
    TEditorAccess(mEditor).Grow;
    mOne := mEditor.ClientHeight;
    mEditor.Memo.Text := 'eins' + sLineBreak + 'zwei';
    TEditorAccess(mEditor).Grow;
    mTwo := mEditor.ClientHeight;
    mEditor.Memo.Text := 'eins' + sLineBreak;
    TEditorAccess(mEditor).Grow;
    Assert.IsTrue(mTwo > mOne, 'zwei Zeilen sind höher');
    Assert.AreEqual(mTwo, mEditor.ClientHeight);
  finally
    mEditor.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCaptionEditorTests);

end.
