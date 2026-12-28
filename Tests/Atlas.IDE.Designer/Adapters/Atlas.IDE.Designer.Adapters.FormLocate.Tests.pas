unit Atlas.IDE.Designer.Adapters.FormLocate.Tests;

// Tests für den Adapter IAtlasFormLocate des Designers (#2291): reicht Datei, Komponente und Eigenschaft an die
// Anzeige weiter; ohne Anzeige zeigt er nichts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerFormLocateTests = class
  public
    [Test]
    procedure ForwardsToShow;
    [Test]
    procedure WithoutShowNothing;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.FormLocate,
  Atlas.IDE.Designer.Adapters.FormLocate;

{ TAtlasDesignerFormLocateTests }

procedure TAtlasDesignerFormLocateTests.ForwardsToShow;
var
  mSeen: string;
  mLocate: IAtlasFormLocate;
begin
  mSeen := '';
  mLocate := TAtlasDesignerFormLocate.Create(
    function(const AFormFile, AComponentPath, APropertyPath: string): Boolean
    begin
      mSeen := AFormFile + '|' + AComponentPath + '|' + APropertyPath;
      Result := AComponentPath <> '';
    end);
  Assert.IsTrue(mLocate.ShowFormHit('Kunden.dfm', 'pnlKopf.btnSpeichern', 'Font.Name'));
  Assert.AreEqual('Kunden.dfm|pnlKopf.btnSpeichern|Font.Name', mSeen);
  Assert.IsFalse(mLocate.ShowFormHit('Kunden.dfm', '', ''), 'Ergebnis der Anzeige');
  mLocate := nil;
  mSeen := '';
end;

procedure TAtlasDesignerFormLocateTests.WithoutShowNothing;
var
  mLocate: IAtlasFormLocate;
begin
  mLocate := TAtlasDesignerFormLocate.Create(nil);
  Assert.IsFalse(mLocate.ShowFormHit('Kunden.dfm', 'btnOk', ''));
end;

end.
