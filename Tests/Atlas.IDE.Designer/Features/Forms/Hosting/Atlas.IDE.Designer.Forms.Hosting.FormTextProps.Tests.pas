unit Atlas.IDE.Designer.Forms.Hosting.FormTextProps.Tests;

// Tests für das Lesen und Schreiben der Texte über Pfade (#728, #748):
// leerer Pfad bei Komponenten ohne Beschriftung, String-Eigenschaft,
// Unterobjekt und unbekannte Eigenschaft.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasFormTextPropsTests = class
  public
    [Test]
    procedure EmptyPathIsNoText;
    [Test]
    procedure ReadsAndWritesCaption;
    [Test]
    procedure UnknownPathIsNoText;
  end;

implementation

uses
  System.Classes,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Designer.Forms.Hosting.FormTextProps;

procedure TAtlasFormTextPropsTests.EmptyPathIsNoText;
var
  mPanel: TPanel;
  mText: string;
begin
  // Beschriftung übernommen, Nachbar ohne Beschriftungseigenschaft: Pfad leer (ERangeError).
  mPanel := TPanel.Create(nil);
  try
    Assert.IsFalse(TAtlasFormTextProps.Read(mPanel, '', mText));
    Assert.AreEqual('', mText);
    Assert.IsFalse(TAtlasFormTextProps.Write(mPanel, '', 'x'));
  finally
    mPanel.Free;
  end;
end;

procedure TAtlasFormTextPropsTests.ReadsAndWritesCaption;
var
  mLabel: TLabel;
  mText: string;
begin
  mLabel := TLabel.Create(nil);
  try
    mLabel.Caption := '&Name';
    Assert.IsTrue(TAtlasFormTextProps.Read(mLabel, 'Caption', mText));
    Assert.AreEqual('&Name', mText);
    Assert.IsTrue(TAtlasFormTextProps.Write(mLabel, 'Caption', '&Vorname'));
    Assert.AreEqual('&Vorname', string(mLabel.Caption));
  finally
    mLabel.Free;
  end;
end;

procedure TAtlasFormTextPropsTests.UnknownPathIsNoText;
var
  mLabel: TLabel;
  mText: string;
begin
  mLabel := TLabel.Create(nil);
  try
    Assert.IsFalse(TAtlasFormTextProps.Read(mLabel, 'Missing', mText));
    Assert.IsFalse(TAtlasFormTextProps.Read(mLabel, 'Missing.Caption', mText));
    Assert.IsFalse(TAtlasFormTextProps.Read(mLabel, '.', mText));
    Assert.IsFalse(TAtlasFormTextProps.Read(mLabel, 'Items[2]', mText));
  finally
    mLabel.Free;
  end;
end;

initialization

TDUnitX.RegisterTestFixture(TAtlasFormTextPropsTests);

end.
