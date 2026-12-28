unit Atlas.Vcl.Controls.WrapCheckBox.Tests;

// Umbrechendes Kontrollkästchen (#3554): Die Höhe folgt der Breite in beide Richtungen, auch wenn die Breite erst
// über alTop kommt, und neuer Text rechnet neu.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasWrapCheckBoxTests = class
  public
    [Test]
    procedure WideStaysOneLine;
    [Test]
    procedure NarrowerMakesHigher;
    [Test]
    procedure AlignTopFollowsParentWidth;
    [Test]
    procedure NewTextFitsAgain;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Vcl.Controls.WrapCheckBox;

const
  cWide = 1200;
  cNarrow = 160;
  cLongText = 'Atlas-Suche statt IDE-Suche (Strg+F öffnet die Suchleiste unter dem Editor, F3 und Umschalt+F3 springen)';

function OneLine(ABox: TAtlasWrapCheckBox): Integer;
begin
  Result := ABox.ScaleValue(TAtlasWrapCheckBox.cLineHeight);
end;

{ TAtlasWrapCheckBoxTests }

procedure TAtlasWrapCheckBoxTests.WideStaysOneLine;
var
  mForm: TForm;
  mBox: TAtlasWrapCheckBox;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBox := TAtlasWrapCheckBox.Create(mForm);
    mBox.Parent := mForm;
    mBox.Width := mForm.ScaleValue(cWide);
    mBox.Caption := cLongText;
    Assert.AreEqual(OneLine(mBox), mBox.Height);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasWrapCheckBoxTests.NarrowerMakesHigher;
var
  mForm: TForm;
  mBox: TAtlasWrapCheckBox;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBox := TAtlasWrapCheckBox.Create(mForm);
    mBox.Parent := mForm;
    mBox.Width := mForm.ScaleValue(cWide);
    mBox.Caption := cLongText;
    mBox.Width := mForm.ScaleValue(cNarrow);
    Assert.IsTrue(mBox.Height > 2 * OneLine(mBox), 'schmal: mehrzeilig');
    mBox.Width := mForm.ScaleValue(cWide);
    Assert.AreEqual(OneLine(mBox), mBox.Height, 'wieder breit: eine Zeile');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasWrapCheckBoxTests.AlignTopFollowsParentWidth;
var
  mForm: TForm;
  mBox: TAtlasWrapCheckBox;
  mBelow: TAtlasWrapCheckBox;
begin
  mForm := TForm.CreateNew(nil);
  try
    // Ausgerichtet wird nur mit Fenster; wie beim Aufbau der Optionsseite erst alle Zeilen, dann ausrichten.
    mForm.HandleNeeded;
    mForm.ClientWidth := mForm.ScaleValue(cNarrow);
    mForm.DisableAlign;
    try
      mBox := TAtlasWrapCheckBox.Create(mForm);
      mBox.Parent := mForm;
      mBox.Caption := cLongText;
      mBox.Align := alTop;
      mBelow := TAtlasWrapCheckBox.Create(mForm);
      mBelow.Parent := mForm;
      mBelow.Top := mForm.ScaleValue(cWide);
      mBelow.Caption := 'darunter';
      mBelow.Align := alTop;
    finally
      mForm.EnableAlign;
    end;
    Assert.AreEqual(mForm.ClientWidth, mBox.Width);
    Assert.IsTrue(mBox.Height > 2 * OneLine(mBox), 'schmales Formular: mehrzeilig');
    Assert.IsTrue(mBelow.Top >= mBox.Top + mBox.Height, 'nächste Zeile darunter, nicht überlagert');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasWrapCheckBoxTests.NewTextFitsAgain;
var
  mForm: TForm;
  mBox: TAtlasWrapCheckBox;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBox := TAtlasWrapCheckBox.Create(mForm);
    mBox.Parent := mForm;
    mBox.Width := mForm.ScaleValue(cNarrow);
    mBox.Caption := 'kurz';
    Assert.AreEqual(OneLine(mBox), mBox.Height);
    mBox.Caption := cLongText;
    Assert.IsTrue(mBox.Height > 2 * OneLine(mBox));
  finally
    mForm.Free;
  end;
end;

end.
