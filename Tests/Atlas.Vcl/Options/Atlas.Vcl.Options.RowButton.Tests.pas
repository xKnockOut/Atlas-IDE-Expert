unit Atlas.Vcl.Options.RowButton.Tests;

// Knopf in einer Zeile der Optionsseite: Ort, Größe, Beschriftung und Klick.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsRowButtonTests = class
  public
    [Test]
    procedure NewButtonIsPlacedInRow;
  end;

implementation

uses
  System.Classes,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Options.RowButton;

{ TAtlasSettingsRowButtonTests }

procedure TAtlasSettingsRowButtonTests.NewButtonIsPlacedInRow;
var
  mForm: TForm;
  mButton: TButton;
begin
  mForm := TForm.CreateNew(nil);
  try
    mButton := TAtlasSettingsRowButton.New(mForm, mForm, TAtlasSettingsRowButton.cStep, TAtlasSettingsRowButton.cWidth,
      'Text', nil);
    Assert.AreEqual('Text', string(mButton.Caption));
    Assert.IsTrue(mButton.Parent = mForm);
    Assert.AreEqual(mButton.ScaleValue(TAtlasSettingsRowButton.cStep), mButton.Left);
    Assert.AreEqual(mButton.ScaleValue(TAtlasSettingsRowButton.cTop), mButton.Top);
    Assert.AreEqual(mButton.ScaleValue(TAtlasSettingsRowButton.cWidth), mButton.Width);
  finally
    mForm.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsRowButtonTests);

end.
