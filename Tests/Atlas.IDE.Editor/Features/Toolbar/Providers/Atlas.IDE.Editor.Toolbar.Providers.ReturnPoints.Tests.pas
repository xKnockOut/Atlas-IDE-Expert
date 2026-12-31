unit Atlas.IDE.Editor.Toolbar.Providers.ReturnPoints.Tests;

// Rücksprungpunkte der Editorleiste als Vertrag: jede Instanz beginnt
// leer und führt ihre eigenen Punkte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasToolbarReturnPointsProviderTests = class
  public
    [Test]
    procedure EachInstanceIsItsOwn;
  end;

implementation

uses
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Providers.ReturnPoints;

{ TAtlasToolbarReturnPointsProviderTests }

procedure TAtlasToolbarReturnPointsProviderTests.EachInstanceIsItsOwn;
var
  mOne, mTwo: IAtlasReturnPoints;
begin
  mOne := TAtlasReturnPointsProvider.New;
  mTwo := TAtlasReturnPointsProvider.New;
  mOne.Jumped('C:\Projekt\Unit1.pas', 20, 2, '');
  Assert.AreEqual(1, mOne.Count);
  Assert.AreEqual(0, mTwo.Count, 'eigene Punkte je Instanz');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasToolbarReturnPointsProviderTests);

end.
