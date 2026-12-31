unit Rules.Internals.FolderFiles.Tests;

// Tests für Dateien neben einer geprüften Unit: Groß-/Kleinschreibung und Pfade mit "\" auf jedem System.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleFolderFilesTests = class
  public
    [Test]
    procedure FolderFilesIgnoreCase;
    [Test]
    procedure FolderFilesWindowsSeparators;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Rules.Internals.FolderFiles;

{ TRuleFolderFilesTests }

procedure TRuleFolderFilesTests.FolderFilesIgnoreCase;
var
  mFolder, mFound: string;
  mData: TBytes;
begin
  // {$R *.DFM} neben Kunde.dfm: dcc findet die Datei unter Windows, auch auf Dateisystemen mit Groß-/Kleinschreibung
  // soll die Prüfung sie finden.
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasFolderFiles' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(mFolder);
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'Kunde.DFM'), 'object frmKunde: TfrmKunde'#13#10'end');
    mFound := TRuleFolderFiles.OnDisk(TPath.Combine(mFolder, 'Kunde.dfm'));
    Assert.IsTrue(SameText(TPath.Combine(mFolder, 'Kunde.dfm'), mFound), mFound);
    Assert.IsTrue(TFile.Exists(mFound), mFound);
    Assert.IsTrue(TRuleFolderFiles.Reader(mFolder)('kunde.dfm', mData));
    Assert.IsTrue(Length(mData) > 0);
    Assert.IsTrue(TRuleFolderFiles.Exists(mFolder)('KUNDE.dfm'));
    // Fehlende Dateien bleiben fehlend.
    Assert.AreEqual(TPath.Combine(mFolder, 'Fehlt.dfm'), TRuleFolderFiles.OnDisk(TPath.Combine(mFolder, 'Fehlt.dfm')));
    Assert.IsFalse(TRuleFolderFiles.Reader(mFolder)('Fehlt.dfm', mData));
    Assert.IsFalse(TRuleFolderFiles.Exists(mFolder)('Fehlt.dfm'));
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TRuleFolderFilesTests.FolderFilesWindowsSeparators;
var
  mFolder: string;
  mData: TBytes;
begin
  // "in '..\Src\Kunde.pas'" aus einer .dpr ohne Projekt: Unter Linux galt "\" als Teil des Dateinamens, jede
  // Unit mit in-Pfad hieß "nicht gefunden".
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasFolderSep' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(TPath.Combine(TPath.Combine(mFolder, 'Src'), 'Teil'));
  TDirectory.CreateDirectory(TPath.Combine(mFolder, 'Tests'));
  try
    TFile.WriteAllText(TPath.Combine(TPath.Combine(TPath.Combine(mFolder, 'Src'), 'Teil'), 'Kunde.pas'), 'unit Kunde;');
    Assert.IsTrue(TRuleFolderFiles.Exists(TPath.Combine(mFolder, 'Tests'))('..\Src\Teil\Kunde.pas'));
    Assert.IsTrue(TRuleFolderFiles.Exists(TPath.Combine(mFolder, 'Tests'))('../Src/Teil/Kunde.pas'));
    Assert.IsTrue(TRuleFolderFiles.Reader(TPath.Combine(mFolder, 'Tests'))('..\Src\Teil\Kunde.pas', mData));
    Assert.IsFalse(TRuleFolderFiles.Exists(TPath.Combine(mFolder, 'Tests'))('..\Src\Fehlt.pas'));
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleFolderFilesTests);

end.
