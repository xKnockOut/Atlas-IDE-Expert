unit Atlas.Common.Configuration.Files.Tests;

// Tests von Name und Ort der Konfigurationsdatei (#403).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConfigurationFilesTests = class
  public
    /// <summary>atlas.json und der frühere Name zählen ohne Groß-/Kleinschreibung.</summary>
    [Test]
    procedure BothNamesCount;
    /// <summary>Der frühere Name gilt nur, wenn es die heutige Datei nicht gibt.</summary>
    [Test]
    procedure LegacyOnlyWithoutCurrent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Files;

{ TConfigurationFilesTests }

procedure TConfigurationFilesTests.BothNamesCount;
begin
  Assert.IsTrue(IsConfigurationFileName('Atlas.JSON'));
  Assert.IsTrue(IsConfigurationFileName(cLegacyConfigurationFileName));
  Assert.IsFalse(IsConfigurationFileName('atlas.json.bak'));
end;

procedure TConfigurationFilesTests.LegacyOnlyWithoutCurrent;
var
  mFolder, mCurrent, mLegacy: string;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-files-' + TPath.GetGUIDFileName(False));
  mCurrent := TPath.Combine(mFolder, cConfigurationFileName);
  mLegacy := TPath.Combine(mFolder, cLegacyConfigurationFileName);
  ForceDirectories(mFolder);
  try
    Assert.AreEqual(mCurrent, ExistingOrLegacyFile(mFolder, cConfigurationFileName, cLegacyConfigurationFileName));
    TFile.WriteAllText(mLegacy, '{}');
    Assert.AreEqual(mLegacy, ExistingOrLegacyFile(mFolder, cConfigurationFileName, cLegacyConfigurationFileName));
    TFile.WriteAllText(mCurrent, '{}');
    Assert.AreEqual(mCurrent, ExistingOrLegacyFile(mFolder, cConfigurationFileName, cLegacyConfigurationFileName));
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TConfigurationFilesTests);

end.
