unit Core.DiskSpelling.Tests;

// Tests von TDiskSpelling (#4336): jeder Pfadteil wie auf der Platte, fehlende Teile unverändert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDiskSpellingTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ordner und Datei in anderer Groß-/Kleinschreibung, auch mit Umlaut; genaue Schreibweise bleibt.
    /// </summary>
    [Test]
    procedure PartsAreSpelledLikeOnDisk;
    /// <summary>Was es nicht gibt, bleibt; der vorhandene Ordner davor wird trotzdem angeglichen.</summary>
    [Test]
    procedure MissingPartsStay;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Core.DiskSpelling;

procedure TDiskSpellingTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSpelling' + IntToStr(Random(1000000)));
  ForceDirectories(TPath.Combine(FFolder, 'Source' + PathDelim + 'Öffner'));
  TFile.WriteAllText(TPath.Combine(FFolder, 'Source' + PathDelim + 'Main.pas'), '');
  TFile.WriteAllText(TPath.Combine(FFolder, 'Source' + PathDelim + 'Öffner' + PathDelim + 'Tür.inc'), '');
end;

procedure TDiskSpellingTests.TearDown;
begin
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
end;

procedure TDiskSpellingTests.PartsAreSpelledLikeOnDisk;
var
  mSpelling: TDiskSpelling;
begin
  mSpelling := TDiskSpelling.Create(FFolder);
  try
    Assert.AreEqual('Source/Main.pas', mSpelling.Spelled('SOURCE/main.PAS'), False);
    Assert.AreEqual('Source/Main.pas', mSpelling.Spelled('Source/Main.pas'), False);
    Assert.AreEqual('Source/Öffner/Tür.inc', mSpelling.Spelled('source/öffner/TÜR.INC'), False);
  finally
    mSpelling.Free;
  end;
end;

procedure TDiskSpellingTests.MissingPartsStay;
var
  mSpelling: TDiskSpelling;
begin
  mSpelling := TDiskSpelling.Create(FFolder);
  try
    Assert.AreEqual('Source/FEHLT.pas', mSpelling.Spelled('SOURCE/FEHLT.pas'), False);
    Assert.AreEqual('Fehlt/main.PAS', mSpelling.Spelled('Fehlt/main.PAS'), False);
    Assert.AreEqual('', mSpelling.Spelled(''), False);
  finally
    mSpelling.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDiskSpellingTests);

end.
