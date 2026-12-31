unit Atlas.Plugin.Completion.SavedFavorites.Tests;

// Tests für die gemerkten Favoriten des Plugins (#458): Ort der Datei, Speichern nach Anheften und Lösen. Das Format
// prüfen die Tests von TAtlasFavorites (Atlas.Plugin.Completion.Favorites.Tests); hier wird die Datei des Benutzers
// nie angefasst.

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
    /// <summary>Gespeichert steht ein Favorit auch für die nächste Instanz da; Remove schreibt sofort.</summary>
    [Test]
    procedure SavesAndRemovesInItsFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Completion.Contract,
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

procedure TAtlasSavedFavoritesTests.SavesAndRemovesInItsFile;
var
  mFileName: string;
  mFavorites: IAtlasIdeFavorites;
  mItem: TAtlasCompletionItem;
begin
  mFileName := TPath.Combine(TPath.GetTempPath, 'AtlasFavoriten_' + TGUID.NewGuid.ToString + '.json');
  mItem := Default(TAtlasCompletionItem);
  mItem.Name := 'Open';
  mItem.DeclaringClass := 'TDataSet';
  try
    mFavorites := TAtlasIdeFavorites.Create(mFileName);
    mFavorites.Save;
    Assert.IsFalse(FileExists(mFileName), 'nichts geändert');
    mFavorites.Favorites.Toggle(mItem);
    mFavorites.Save;
    mFavorites := TAtlasIdeFavorites.Create(mFileName);
    Assert.AreEqual(1, Integer(Length(mFavorites.Items)), 'neu gelesen');
    mFavorites.Remove(TArray<string>.Create(mFavorites.Items[0].Key));
    mFavorites := TAtlasIdeFavorites.Create(mFileName);
    Assert.AreEqual(0, Integer(Length(mFavorites.Items)), 'gelöst und gespeichert');
  finally
    TFile.Delete(mFileName);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSavedFavoritesTests);

end.
