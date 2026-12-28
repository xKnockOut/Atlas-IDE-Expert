unit Atlas.Vcl.Controls.ToggleButton.Tests;

// Umschalter mit Kurztext (#3552): verhält sich wie ein TCheckBox (Checked löst OnClick aus), schaltet per Klick
// und Leertaste um, ein gesperrter nicht; die Breite folgt dem Text.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasToggleButtonTests = class
  private
    FClicks: Integer;
    procedure Clicked(Sender: TObject);
  public
    [Setup]
    procedure Setup;
    /// <summary>Checked per Programm meldet OnClick einmal, gleicher Wert nicht.</summary>
    [Test]
    procedure CheckedFiresClickOnce;
    /// <summary>Klick und Leertaste schalten um; gesperrt schaltet der Klick nicht.</summary>
    [Test]
    procedure ClickAndSpaceToggle;
    /// <summary>Breite: kurzer Text mindestens quadratisch, langer Text breiter.</summary>
    [Test]
    procedure FitWidthFollowsText;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Vcl.Controls.ToggleButton;

type
  TToggleAccess = class(TAtlasToggleButton);

{ TAtlasToggleButtonTests }

procedure TAtlasToggleButtonTests.Clicked(Sender: TObject);
begin
  Inc(FClicks);
end;

procedure TAtlasToggleButtonTests.Setup;
begin
  FClicks := 0;
end;

procedure TAtlasToggleButtonTests.CheckedFiresClickOnce;
var
  mForm: TForm;
  mToggle: TAtlasToggleButton;
begin
  mForm := TForm.CreateNew(nil);
  try
    mToggle := TAtlasToggleButton.Create(mForm);
    mToggle.Parent := mForm;
    mToggle.OnClick := Clicked;
    mToggle.Checked := True;
    Assert.AreEqual(1, FClicks);
    mToggle.Checked := True;
    Assert.AreEqual(1, FClicks, 'gleicher Wert meldet nichts');
    mToggle.Checked := False;
    Assert.AreEqual(2, FClicks);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasToggleButtonTests.ClickAndSpaceToggle;
var
  mForm: TForm;
  mToggle: TToggleAccess;
  mKey: Word;
begin
  mForm := TForm.CreateNew(nil);
  try
    mToggle := TToggleAccess(TAtlasToggleButton.Create(mForm));
    mToggle.Parent := mForm;
    mToggle.OnClick := Clicked;
    mToggle.MouseUp(mbLeft, [], 2, 2);
    Assert.IsTrue(mToggle.Checked, 'Klick schaltet ein');
    mKey := VK_SPACE;
    mToggle.KeyDown(mKey, []);
    Assert.IsFalse(mToggle.Checked, 'Leertaste schaltet aus');
    Assert.AreEqual(0, Integer(mKey), 'Leertaste verbraucht');
    mToggle.Enabled := False;
    mToggle.MouseUp(mbLeft, [], 2, 2);
    Assert.IsFalse(mToggle.Checked, 'gesperrt bleibt aus');
    mToggle.MouseUp(mbLeft, [], -5, 2);
    Assert.AreEqual(2, FClicks);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasToggleButtonTests.FitWidthFollowsText;
var
  mForm: TForm;
  mToggle: TAtlasToggleButton;
  mShort: Integer;
begin
  mForm := TForm.CreateNew(nil);
  try
    mToggle := TAtlasToggleButton.Create(mForm);
    mToggle.Parent := mForm;
    mToggle.Caption := '.*';
    mShort := mToggle.FitWidth(8);
    Assert.IsTrue(mShort >= mToggle.Height, 'mindestens quadratisch');
    mToggle.Caption := 'Value search';
    Assert.IsTrue(mToggle.FitWidth(8) > mShort, 'langer Text breiter');
  finally
    mForm.Free;
  end;
end;

end.
