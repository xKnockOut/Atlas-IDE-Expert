unit Atlas.IDE.Tests.Testing.Internals.SettingsFile.Tests;

// Tests der atlas.json-Suche des Plugins (#2622, #2625): die nächste Datei über einer Datei oder einem Ordner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsSettingsFileTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NoSettingsFileGivesEmptyResults;
    [Test]
    procedure NearestFileWinsOverFartherOnes;
    [Test]
    procedure FolderAndFileStartTheSameSearch;
    [Test]
    procedure TextIsReadAsUtf8;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Tests.Testing.Internals.SettingsFile;

procedure TAtlasTestsSettingsFileTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-settingsfile-' + IntToStr(Random(MaxInt)));
  ForceDirectories(TPath.Combine(FFolder, 'Sub' + PathDelim + 'Tief'));
end;

procedure TAtlasTestsSettingsFileTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TAtlasTestsSettingsFileTests.NoSettingsFileGivesEmptyResults;
var
  mUnit: string;
begin
  mUnit := TPath.Combine(FFolder, 'Sub' + PathDelim + 'Tief' + PathDelim + 'Demo.Tests.pas');
  Assert.AreEqual('', TAtlasTestsSettingsFile.TextOf(mUnit), 'Text');
  // Über dem Temp-Ordner kann eine fremde atlas.json liegen; hier zählt nur, dass im Testordner keine gefunden wird.
  Assert.IsFalse(Pos(FFolder, TAtlasTestsSettingsFile.NearestOf(mUnit)) = 1, 'Pfad');
end;

procedure TAtlasTestsSettingsFileTests.NearestFileWinsOverFartherOnes;
var
  mUnit: string;
begin
  mUnit := TPath.Combine(FFolder, 'Sub' + PathDelim + 'Tief' + PathDelim + 'Demo.Tests.pas');
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{"a": 1}', TEncoding.UTF8);
  Assert.AreEqual(TPath.Combine(FFolder, 'atlas.json'), TAtlasTestsSettingsFile.NearestOf(mUnit), 'aufwärts');
  TFile.WriteAllText(TPath.Combine(FFolder, 'Sub' + PathDelim + 'atlas.json'), '{"a": 2}', TEncoding.UTF8);
  Assert.AreEqual(TPath.Combine(FFolder, 'Sub' + PathDelim + 'atlas.json'), TAtlasTestsSettingsFile.NearestOf(mUnit),
    'die nächste');
end;

procedure TAtlasTestsSettingsFileTests.FolderAndFileStartTheSameSearch;
var
  mFolder, mUnit: string;
begin
  mFolder := TPath.Combine(FFolder, 'Sub' + PathDelim + 'Tief');
  mUnit := TPath.Combine(mFolder, 'Demo.Tests.pas');
  TFile.WriteAllText(TPath.Combine(mFolder, 'atlas.json'), '{}', TEncoding.UTF8);
  Assert.AreEqual(TAtlasTestsSettingsFile.NearestOf(mUnit), TAtlasTestsSettingsFile.NearestOf(mFolder),
    'Ordner und Datei darin');
  Assert.AreEqual(TPath.Combine(mFolder, 'atlas.json'), TAtlasTestsSettingsFile.NearestOf(mFolder), 'im Ordner selbst');
end;

procedure TAtlasTestsSettingsFileTests.TextIsReadAsUtf8;
var
  mUnit: string;
begin
  mUnit := TPath.Combine(FFolder, 'Demo.Tests.pas');
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{"name": "Grüße"}', TEncoding.UTF8);
  Assert.AreEqual('{"name": "Grüße"}', TAtlasTestsSettingsFile.TextOf(mUnit));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestsSettingsFileTests);

end.
