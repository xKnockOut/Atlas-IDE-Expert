/// <summary>Tests des Namensindex der Bibliothek (#4020) je Arbeitsbereich: Stand aus den Einstellungen und Zahlen aus
/// der Kopfzeile der Cache-Datei.</summary>
unit Core.LibraryNames.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Stand des Namensindex aus Einstellungen und Cache-Datei.</summary>
  [TestFixture]
  TCoreLibraryNamesTests = class
  private
    /// <summary>Testordner für die Cache-Datei.</summary>
    FFolder: string;
    /// <summary>Einstellungen mit index.libraryNames und index.libraryPaths.</summary>
    function SettingsOf(ANames, APaths: Boolean): TServerSettings;
  public
    /// <summary>Legt den Testordner an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht den Testordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Aus, vom vollen Index abgedeckt oder gewünscht.</summary>
    [Test]
    procedure StateFollowsTheSettings;
    /// <summary>Units und Namen stehen in der Kopfzeile; der Rest der Datei bleibt ungelesen.</summary>
    [Test]
    procedure CountsComeFromTheHeader;
    /// <summary>Ohne Cache-Datei und bei altem Format ist der Namensindex noch nicht aufgebaut.</summary>
    [Test]
    procedure WithoutUsableCacheItIsPending;
    /// <summary>Ist der Namensindex aus, zählt eine alte Cache-Datei nicht.</summary>
    [Test]
    procedure SwitchedOffIgnoresTheCache;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.Contract,
  Core.LibraryNames;

const
  /// <summary>Kopfzeile des aktuellen Formats mit 12 Units und 345 Namen, danach nur noch Unlesbares.</summary>
  cCacheText = 'atlas-library-names'#9'2'#9'12'#9'345'#10'kein Eintrag';

procedure TCoreLibraryNamesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasLibraryNames' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TCoreLibraryNamesTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TCoreLibraryNamesTests.SettingsOf(ANames, APaths: Boolean): TServerSettings;
begin
  Result := TServerSettings.Default;
  Result.IndexLibraryNames := ANames;
  Result.IndexLibraryPaths := APaths;
end;

procedure TCoreLibraryNamesTests.StateFollowsTheSettings;
begin
  Assert.AreEqual(Ord(TLibraryNameState.Pending), Ord(TCoreLibraryNames.StateOf(SettingsOf(True, False))));
  Assert.AreEqual(Ord(TLibraryNameState.Off), Ord(TCoreLibraryNames.StateOf(SettingsOf(False, False))));
  Assert.AreEqual(Ord(TLibraryNameState.Covered), Ord(TCoreLibraryNames.StateOf(SettingsOf(True, True))));
  Assert.AreEqual(Ord(TLibraryNameState.Covered), Ord(TCoreLibraryNames.StateOf(SettingsOf(False, True))));
end;

procedure TCoreLibraryNamesTests.CountsComeFromTheHeader;
var
  mFileName: string;
  mStage: TLibraryNameStage;
  mEncoding: TEncoding;
begin
  mFileName := TPath.Combine(FFolder, 'namen.atlasnames');
  // Mit und ohne Byte-Order-Markierung.
  TFile.WriteAllText(mFileName, cCacheText, TEncoding.UTF8);
  mStage := TCoreLibraryNames.StageFrom(SettingsOf(True, False), mFileName);
  Assert.AreEqual(Ord(TLibraryNameState.Ready), Ord(mStage.State), 'mit Markierung');
  Assert.AreEqual(12, mStage.Units);
  Assert.AreEqual(345, mStage.Names);
  mEncoding := TUTF8Encoding.Create(False);
  try
    TFile.WriteAllText(mFileName, cCacheText, mEncoding);
  finally
    mEncoding.Free;
  end;
  mStage := TCoreLibraryNames.StageFrom(SettingsOf(True, False), mFileName);
  Assert.AreEqual(Ord(TLibraryNameState.Ready), Ord(mStage.State), 'ohne Markierung');
  Assert.AreEqual(12, mStage.Units);
end;

procedure TCoreLibraryNamesTests.WithoutUsableCacheItIsPending;
var
  mFileName: string;
  mStage: TLibraryNameStage;
begin
  mFileName := TPath.Combine(FFolder, 'namen.atlasnames');
  Assert.AreEqual(Ord(TLibraryNameState.Pending),
    Ord(TCoreLibraryNames.StageFrom(SettingsOf(True, False), mFileName).State), 'ohne Datei');
  TFile.WriteAllText(mFileName, 'atlas-library-names'#9'1'#10, TEncoding.UTF8);
  mStage := TCoreLibraryNames.StageFrom(SettingsOf(True, False), mFileName);
  Assert.AreEqual(Ord(TLibraryNameState.Pending), Ord(mStage.State), 'altes Format');
  Assert.AreEqual(0, mStage.Units);
  TFile.WriteAllBytes(mFileName, TBytes.Create($C3, $28, $FF, $0A));
  mStage := TCoreLibraryNames.StageFrom(SettingsOf(True, False), mFileName);
  Assert.AreEqual(Ord(TLibraryNameState.Pending), Ord(mStage.State), 'beschädigte Kopfzeile');
end;

procedure TCoreLibraryNamesTests.SwitchedOffIgnoresTheCache;
var
  mFileName: string;
begin
  mFileName := TPath.Combine(FFolder, 'namen.atlasnames');
  TFile.WriteAllText(mFileName, cCacheText, TEncoding.UTF8);
  Assert.AreEqual(Ord(TLibraryNameState.Off),
    Ord(TCoreLibraryNames.StageFrom(SettingsOf(False, False), mFileName).State));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreLibraryNamesTests);

end.
