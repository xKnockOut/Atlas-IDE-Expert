unit Atlas.IDE.Base.Core.Generate.Gallery.Tests;

// Kategorie Atlas der Objektgalerie ohne Install: nichts angemeldet, Refresh und Uninstall tun nichts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeGalleryTests = class
  public
    [Test]
    procedure NotInstalledAtStart;
    [Test]
    procedure RefreshWithoutInstallDoesNothing;
    [Test]
    procedure UninstallWithoutInstallDoesNothing;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Generate.Gallery;

{ TAtlasIdeGalleryTests }

procedure TAtlasIdeGalleryTests.NotInstalledAtStart;
begin
  Assert.IsFalse(TAtlasIdeGallery.Installed);
end;

procedure TAtlasIdeGalleryTests.RefreshWithoutInstallDoesNothing;
begin
  TAtlasIdeGallery.Refresh;
  Assert.IsFalse(TAtlasIdeGallery.Installed);
end;

procedure TAtlasIdeGalleryTests.UninstallWithoutInstallDoesNothing;
begin
  TAtlasIdeGallery.Uninstall;
  Assert.IsFalse(TAtlasIdeGallery.Installed);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeGalleryTests);

end.
