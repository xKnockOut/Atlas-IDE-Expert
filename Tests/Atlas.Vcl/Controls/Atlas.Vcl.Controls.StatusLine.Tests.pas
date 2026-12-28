unit Atlas.Vcl.Controls.StatusLine.Tests;

// Statuszeile: Vorgaben (alBottom, Rand, Kürzung am Ende, leer) und Tooltipp mit dem ganzen Text.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasStatusLabelTests = class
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

{ TAtlasStatusLabelTests }

procedure TAtlasStatusLabelTests.DefaultsBottomEllipsisEmpty;
var
  mForm: TForm;
  mLine: TAtlasStatusLabel;
begin
  mForm := TForm.CreateNew(nil);
  try
    mLine := TAtlasStatusLabel.Create(mForm);
    mLine.Parent := mForm;
    Assert.AreEqual<TAlign>(alBottom, mLine.Align, 'alBottom');
    Assert.IsTrue(mLine.AlignWithMargins, 'mit Rand');
    Assert.AreEqual<TEllipsisPosition>(epEndEllipsis, mLine.EllipsisPosition, 'Kürzung am Ende');
    Assert.IsFalse(mLine.ShowAccelChar, 'ohne Kürzel');
    Assert.AreEqual('', string(mLine.Caption));
  finally
    mForm.Free;
  end;
end;

procedure TAtlasStatusLabelTests.ShowFullFollowsCaption;
var
  mForm: TForm;
  mLine: TAtlasStatusLabel;
begin
  mForm := TForm.CreateNew(nil);
  try
    mLine := TAtlasStatusLabel.Create(mForm);
    mLine.Parent := mForm;
    mLine.ShowFull := True;
    mLine.Caption := '3 von 7';
    Assert.IsTrue(mLine.ShowHint);
    Assert.AreEqual('3 von 7', mLine.Hint);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasStatusLabelTests.WithoutShowFullHintStays;
var
  mForm: TForm;
  mLine: TAtlasStatusLabel;
begin
  mForm := TForm.CreateNew(nil);
  try
    mLine := TAtlasStatusLabel.Create(mForm);
    mLine.Parent := mForm;
    mLine.Hint := 'fest';
    mLine.Caption := 'anders';
    Assert.AreEqual('fest', mLine.Hint);
  finally
    mForm.Free;
  end;
end;

end.
