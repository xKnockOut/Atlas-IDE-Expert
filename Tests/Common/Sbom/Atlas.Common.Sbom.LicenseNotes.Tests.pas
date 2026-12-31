unit Atlas.Common.Sbom.LicenseNotes.Tests;

// Tests der Lizenzdatei aus den Hinweisen einer Komponente.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomLicenseNotesTests = class
  public
    /// <summary>Der Hinweis mit Anfang und Ende von cLicenseFromFile nennt die Datei.</summary>
    [Test]
    procedure FindsFileInNotes;
  end;

implementation

uses
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.LicenseNotes;

{ TSbomLicenseNotesTests }

procedure TSbomLicenseNotesTests.FindsFileInNotes;
begin
  Assert.AreEqual('LICENSE.txt', TSbomLicenseNotes.LicenseFileOf(TArray<string>.Create('anderes',
    TSbomNotes.cLicenseFromFilePrefix + 'LICENSE.txt' + TSbomNotes.cLicenseFromFileSuffix)));
  Assert.AreEqual('', TSbomLicenseNotes.LicenseFileOf(TArray<string>.Create('anderes')));
  Assert.AreEqual('', TSbomLicenseNotes.LicenseFileOf(nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomLicenseNotesTests);

end.
