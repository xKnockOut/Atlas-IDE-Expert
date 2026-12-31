unit Atlas.IDE.Search.Find.Providers.FormPlaces.Tests;

// Tests des Vertrags IAtlasFormPlaces (#2291): Der Provider antwortet wie der Kern in Internals.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasFormPlacesServiceTests = class
  public
    [Test]
    procedure KnowsFormFiles;
    [Test]
    procedure NamesComponentAndProperty;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Contract.FormPlaces,
  Atlas.IDE.Search.Find.Providers.FormPlaces;

function Service: IAtlasFormPlaces;
begin
  Result := TAtlasFormPlacesService.Create;
end;

{ TAtlasFormPlacesServiceTests }

procedure TAtlasFormPlacesServiceTests.KnowsFormFiles;
begin
  Assert.IsTrue(Service.IsFormFile('Kunden.dfm'));
  Assert.IsFalse(Service.IsFormFile('Kunden.pas'));
end;

procedure TAtlasFormPlacesServiceTests.NamesComponentAndProperty;
var
  mLines: TArray<string>;
  mPlace: TAtlasFormPlace;
begin
  mLines := TArray<string>.Create('object frmKunden: TfrmKunden', '  object edtOrt: TEdit',
    '    Text = ''Bonn''', '  end', 'end');
  mPlace := Service.PlaceAt(mLines, 3);
  Assert.AreEqual('frmKunden', mPlace.FormName);
  Assert.AreEqual('edtOrt', mPlace.ComponentPath);
  Assert.AreEqual('Text', mPlace.PropertyPath);
  Assert.AreEqual('edtOrt · Text = ''Bonn''', Service.HitText(mPlace, mLines[2]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFormPlacesServiceTests);

end.
