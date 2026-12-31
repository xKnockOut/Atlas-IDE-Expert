/// <summary>Datei mit den Ständen gelöschter Branches (#2586): anhängen, ohne Früheres zu verlieren.</summary>
unit Atlas.IDE.VersionControl.BranchOverview.Providers.RestoreFile.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasBranchRestoreFile über IAtlasBranchRestoreStore.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchRestoreFileTests = class
  private
    FFolder: string;
  public
    /// <summary>Eigener leerer Ordner.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Ordner entfernen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der neue Abschnitt kommt ans Ende, mit einer Leerzeile dazwischen.</summary>
    [Test]
    procedure AppendsBehindEarlierEntries;
    /// <summary>Steht ein Ordner gleichen Namens im Weg, meldet Append das statt einer Ausnahme.</summary>
    [Test]
    procedure ReportsFolderInTheWay;
    /// <summary>Eine gesperrte Liste wird nicht durch den neuen Abschnitt ersetzt: Frühere Stände bleiben.</summary>
    [Test]
    procedure LockedListIsKept;
    /// <summary>Scheitert erst das Schreiben, meldet Append auch das: Der Ablauf löscht dann nichts.</summary>
    [Test]
    procedure ReportsFailedWrite;
    /// <summary>Vorgabe unter den Daten von Atlas.</summary>
    [Test]
    procedure DefaultFileIsInDataFolder;
    /// <summary>Die Liste nennt ihren Ort, auch bevor es sie gibt.</summary>
    [Test]
    procedure NamesItsFile;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.VersionControl.BranchOverview.Contract,
  Atlas.IDE.VersionControl.BranchOverview.Providers.RestoreFile;

/// <summary>Wiederherstellungsliste in AFileName.</summary>
function StoreIn(const AFileName: string): IAtlasBranchRestoreStore;
begin
  Result := TAtlasBranchRestoreFile.Create(AFileName);
end;

{ TAtlasBranchRestoreFileTests }

procedure TAtlasBranchRestoreFileTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBranchRestore_' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasBranchRestoreFileTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
  // Das Register der gemeldeten Datendateien bliebe sonst als Leck stehen.
  TAtlasDataFile.ForgetReports;
end;

procedure TAtlasBranchRestoreFileTests.AppendsBehindEarlierEntries;
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'liste.txt');
  Assert.IsTrue(StoreIn(mFile).Append('eins'#13#10));
  Assert.IsTrue(StoreIn(mFile).Append('zwei: für später'#13#10));
  Assert.AreEqual('eins'#13#10#13#10'zwei: für später'#13#10, TFile.ReadAllText(mFile, TEncoding.UTF8));
end;

procedure TAtlasBranchRestoreFileTests.ReportsFolderInTheWay;
begin
  Assert.IsFalse(StoreIn(FFolder).Append('eins'));
end;

procedure TAtlasBranchRestoreFileTests.LockedListIsKept;
var
  mFile: string;
  mLock: TFileStream;
begin
  mFile := TPath.Combine(FFolder, 'liste.txt');
  Assert.IsTrue(StoreIn(mFile).Append('eins'#13#10));
  mLock := TFileStream.Create(mFile, fmOpenRead or fmShareExclusive);
  try
    Assert.IsFalse(StoreIn(mFile).Append('zwei'#13#10));
  finally
    mLock.Free;
  end;
  Assert.AreEqual('eins'#13#10, TFile.ReadAllText(mFile, TEncoding.UTF8));
end;

procedure TAtlasBranchRestoreFileTests.ReportsFailedWrite;
var
  mFile: string;
begin
  // Der Ordner der Liste ist eine Datei: Es gibt nichts zu lesen, und das Anlegen scheitert.
  mFile := TPath.Combine(FFolder, 'datei');
  TFile.WriteAllText(mFile, 'im Weg');
  Assert.IsFalse(StoreIn(TPath.Combine(mFile, 'liste.txt')).Append('eins'));
  Assert.AreEqual('im Weg', TFile.ReadAllText(mFile));
end;

procedure TAtlasBranchRestoreFileTests.DefaultFileIsInDataFolder;
begin
  Assert.IsTrue(TAtlasBranchRestoreFile.DefaultFile.EndsWith(TPath.Combine('Atlas', 'deleted-branches.txt')),
    TAtlasBranchRestoreFile.DefaultFile);
end;

procedure TAtlasBranchRestoreFileTests.NamesItsFile;
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'liste.txt');
  Assert.AreEqual(mFile, StoreIn(mFile).FileName);
  Assert.IsFalse(TFile.Exists(mFile));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchRestoreFileTests);

end.
