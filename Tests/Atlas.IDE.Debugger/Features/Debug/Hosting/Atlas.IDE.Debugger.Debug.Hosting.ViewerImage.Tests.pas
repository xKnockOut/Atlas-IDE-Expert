unit Atlas.IDE.Debugger.Debug.Hosting.ViewerImage.Tests;

// Bild im Viewer des Debuggers: Transparenz aus dem Alphakanal (#4603).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugViewerImageTests = class
  public
    [Test]
    procedure AlphaChannelDecidesTransparency;
    [Test]
    procedure WrongPixelCountLeavesImageEmpty;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.IDE.Debugger.Debug.Hosting.ViewerImage;

{ TAtlasDebugViewerImageTests }

procedure TAtlasDebugViewerImageTests.AlphaChannelDecidesTransparency;
var
  mHost: TForm;
  mImage: TAtlasDebugViewerImage;
begin
  mHost := TForm.CreateNew(nil);
  try
    mImage := TAtlasDebugViewerImage.Create(mHost);
    mImage.Parent := mHost;
    mImage.ShowPixels(2, 1, TArray<Cardinal>.Create($00FF0000, $8000FF00));
    Assert.IsTrue(mImage.Bitmap.AlphaFormat = afDefined, 'halb durchsichtig');
    // Ohne Alphakanal steht überall 0: Das Bild bliebe sonst unsichtbar.
    mImage.ShowPixels(2, 1, TArray<Cardinal>.Create($00FF0000, $0000FF00));
    Assert.IsTrue(mImage.Bitmap.AlphaFormat = afIgnored, 'kein Alphakanal');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasDebugViewerImageTests.WrongPixelCountLeavesImageEmpty;
var
  mHost: TForm;
  mImage: TAtlasDebugViewerImage;
begin
  mHost := TForm.CreateNew(nil);
  try
    mImage := TAtlasDebugViewerImage.Create(mHost);
    mImage.Parent := mHost;
    mImage.ShowPixels(2, 2, TArray<Cardinal>.Create($FF000000));
    Assert.IsNull(mImage.Bitmap);
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugViewerImageTests);

end.
