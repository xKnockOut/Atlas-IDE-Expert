unit Atlas.IDE.Editor.Toolbar.Providers.Sections.Tests;

// Abschnitte der Editorleiste als Vertrag: jede Instanz beginnt ohne
// Datei und liest für sich.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasToolbarSectionsProviderTests = class
  public
    [Test]
    procedure EachInstanceIsItsOwn;
  end;

implementation

uses
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Providers.Sections;

{ TAtlasToolbarSectionsProviderTests }

procedure TAtlasToolbarSectionsProviderTests.EachInstanceIsItsOwn;
var
  mOne, mTwo: IAtlasToolbarSections;
begin
  mOne := TAtlasToolbarSectionsProvider.New;
  mTwo := TAtlasToolbarSectionsProvider.New;
  mOne.Read('C:\Projekt\Unit1.pas', 'unit Unit1;', 1);
  Assert.AreEqual('C:\Projekt\Unit1.pas', mOne.FileName);
  Assert.AreEqual('', mTwo.FileName, 'eigener Stand je Instanz');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasToolbarSectionsProviderTests);

end.
