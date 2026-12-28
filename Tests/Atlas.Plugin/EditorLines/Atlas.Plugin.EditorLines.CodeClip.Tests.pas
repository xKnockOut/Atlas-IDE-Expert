unit Atlas.Plugin.EditorLines.CodeClip.Tests;

// Codefläche einer Editorzeile: Was bei waagrechtem Bildlauf links vom Code
// beginnt, wird am Rand der Codefläche abgeschnitten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCodeClipTests = class
  public
    [Test]
    procedure RowAcrossTheLeftEdgeIsClippedToTheCode;
    [Test]
    procedure RowInsideTheCodeKeepsItsRect;
    [Test]
    procedure WithoutCodeTheRowIsKept;
    [Test]
    procedure RowLeftOfTheCodeIsEmpty;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.EditorLines.CodeClip;

{ TAtlasCodeClipTests }

procedure TAtlasCodeClipTests.RowAcrossTheLeftEdgeIsClippedToTheCode;
var
  mClip: TRect;
begin
  // Waagrechter Bildlauf: Die Zeile beginnt im Rand (x = -40), die Codefläche bei x = 95.
  mClip := TAtlasCodeClip.Visible(TRect.Create(-40, 16, 200, 32), TRect.Create(95, 0, 600, 400));
  Assert.AreEqual(95, mClip.Left);
  Assert.AreEqual(200, mClip.Right);
  Assert.AreEqual(16, mClip.Top);
  Assert.AreEqual(32, mClip.Bottom);
end;

procedure TAtlasCodeClipTests.RowInsideTheCodeKeepsItsRect;
var
  mClip: TRect;
begin
  mClip := TAtlasCodeClip.Visible(TRect.Create(120, 16, 200, 32), TRect.Create(95, 0, 600, 400));
  Assert.AreEqual(120, mClip.Left);
  Assert.AreEqual(200, mClip.Right);
end;

procedure TAtlasCodeClipTests.WithoutCodeTheRowIsKept;
var
  mClip: TRect;
begin
  mClip := TAtlasCodeClip.Visible(TRect.Create(-40, 16, 200, 32), TRect.Create(95, 0, 95, 400));
  Assert.AreEqual(-40, mClip.Left, 'ohne Code keine Grenze');
end;

procedure TAtlasCodeClipTests.RowLeftOfTheCodeIsEmpty;
var
  mClip: TRect;
begin
  mClip := TAtlasCodeClip.Visible(TRect.Create(-40, 16, 60, 32), TRect.Create(95, 0, 600, 400));
  Assert.IsTrue(mClip.IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeClipTests);

end.
