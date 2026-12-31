/// <summary>Tests zu Atlas.IDE.Tracker.Issues.Hosting.AttachSize: Zielgröße angehängter Bilder.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.AttachSize.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Verkleinern auf issues.attach.maxImageWidth (#1276).</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAttachSizeTests = class
  public
    /// <summary>Abnahme: Verkleinern auf maxImageWidth.</summary>
    [Test]
    procedure ScaledSizeKeepsAspect;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.AttachSize;

procedure TAtlasAttachSizeTests.ScaledSizeKeepsAspect;
var
  mWidth, mHeight: Integer;
begin
  Assert.IsTrue(TAtlasAttachImage.ScaledSize(3840, 2160, 1920, mWidth, mHeight));
  Assert.AreEqual(1920, mWidth);
  Assert.AreEqual(1080, mHeight);
  Assert.IsFalse(TAtlasAttachImage.ScaledSize(1280, 720, 1920, mWidth, mHeight));
  Assert.AreEqual(1280, mWidth);
  Assert.AreEqual(720, mHeight);
  // Grenzen: unter MinWidth gilt MinWidth.
  Assert.IsTrue(TAtlasAttachImage.ScaledSize(1000, 500, 10, mWidth, mHeight));
  Assert.AreEqual(TAtlasAttachImage.cMinWidth, mWidth);
  Assert.AreEqual(160, mHeight);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAttachSizeTests);

end.
