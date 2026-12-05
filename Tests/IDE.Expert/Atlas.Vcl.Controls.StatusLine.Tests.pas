unit Atlas.Vcl.Controls.StatusLine.Tests;

// Statuszeile: Vorgaben (alBottom, Rand, Kürzung am Ende, leer) und Tooltipp mit dem ganzen Text.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasStatusLineTests = class
  public
    [Test]
    procedure DefaultsBottomEllipsisEmpty;
    [Test]
    procedure ShowFullFollowsCaption;
    [Test]
    procedure WithoutShowFullHintStays;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.Vcl.Controls.StatusLine;

{ TAtlasStatusLineTests }

procedure TAtlasStatusLineTests.DefaultsBottomEllipsisEmpty;
var
  mForm: TForm;
  mLine: TAtlasStatusLine;
begin
  mForm := TForm.CreateNew(nil);
  try
    mLine := TAtlasStatusLine.Create(mForm);
    mLine.Parent := mForm;
    Assert.IsTrue(mLine.Align = alBottom, 'alBottom');
    Assert.IsTrue(mLine.AlignWithMargins, 'mit Rand');
    Assert.IsTrue(mLine.EllipsisPosition = epEndEllipsis, 'Kürzung am Ende');
    Assert.IsFalse(mLine.ShowAccelChar, 'ohne Kürzel');
    Assert.AreEqual('', string(mLine.Caption));
  finally
    mForm.Free;
  end;
end;

procedure TAtlasStatusLineTests.ShowFullFollowsCaption;
var
  mForm: TForm;
  mLine: TAtlasStatusLine;
begin
  mForm := TForm.CreateNew(nil);
  try
    mLine := TAtlasStatusLine.Create(mForm);
    mLine.Parent := mForm;
    mLine.ShowFull := True;
    mLine.Caption := '3 von 7';
    Assert.IsTrue(mLine.ShowHint);
    Assert.AreEqual('3 von 7', mLine.Hint);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasStatusLineTests.WithoutShowFullHintStays;
var
  mForm: TForm;
  mLine: TAtlasStatusLine;
begin
  mForm := TForm.CreateNew(nil);
  try
    mLine := TAtlasStatusLine.Create(mForm);
    mLine.Parent := mForm;
    mLine.Hint := 'fest';
    mLine.Caption := 'anders';
    Assert.AreEqual('fest', mLine.Hint);
  finally
    mForm.Free;
  end;
end;

end.
