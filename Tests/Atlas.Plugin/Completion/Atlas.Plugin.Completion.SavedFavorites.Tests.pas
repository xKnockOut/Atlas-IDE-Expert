unit Atlas.Plugin.Completion.SavedFavorites.Tests;

// Tests für die gemerkten Favoriten des Plugins (#458): Ort der Datei. Lesen und Schreiben prüfen die Tests von
// TAtlasFavorites (Atlas.Plugin.Completion.Favorites.Tests); hier wird die Datei des Benutzers nie angefasst.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSavedFavoritesTests = class
  public
    /// <summary>favorites.json liegt im Ordner Atlas unter dem Benutzerverzeichnis.</summary>
    [Test]
    procedure FileNameLiesInAtlasFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Completion.SavedFavorites;

procedure TAtlasSavedFavoritesTests.FileNameLiesInAtlasFolder;
var
  mFileName: string;
begin
  mFileName := TAtlasIdeFavorites.FileName;
  Assert.AreEqual('favorites.json', ExtractFileName(mFileName));
  Assert.AreEqual('Atlas', ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(mFileName))));
  Assert.AreEqual(TPath.GetHomePath, ExcludeTrailingPathDelimiter(ExtractFilePath(
    ExcludeTrailingPathDelimiter(ExtractFilePath(mFileName)))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSavedFavoritesTests);

end.
