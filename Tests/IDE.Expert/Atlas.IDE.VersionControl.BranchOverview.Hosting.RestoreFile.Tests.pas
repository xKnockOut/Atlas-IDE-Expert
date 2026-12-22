/// <summary>Datei mit den Ständen gelöschter Branches (#2586): anhängen, ohne Früheres zu verlieren.</summary>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.RestoreFile.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasBranchRestoreFile.</summary>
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
    /// <summary>Lässt sich die Datei nicht schreiben, meldet Append das statt einer Ausnahme.</summary>
    [Test]
    procedure ReportsUnwritableFile;
    /// <summary>Vorgabe unter den Daten von Atlas.</summary>
    [Test]
    procedure DefaultFileIsInDataFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.RestoreFile;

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
end;

procedure TAtlasBranchRestoreFileTests.AppendsBehindEarlierEntries;
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'liste.txt');
  Assert.IsTrue(TAtlasBranchRestoreFile.Append(mFile, 'eins'#13#10));
  Assert.IsTrue(TAtlasBranchRestoreFile.Append(mFile, 'zwei: für später'#13#10));
  Assert.AreEqual('eins'#13#10#13#10'zwei: für später'#13#10, TFile.ReadAllText(mFile, TEncoding.UTF8));
end;

procedure TAtlasBranchRestoreFileTests.ReportsUnwritableFile;
begin
  // Ein Ordner gleichen Namens steht im Weg.
  Assert.IsFalse(TAtlasBranchRestoreFile.Append(FFolder, 'eins'));
end;

procedure TAtlasBranchRestoreFileTests.DefaultFileIsInDataFolder;
begin
  Assert.IsTrue(TAtlasBranchRestoreFile.DefaultFile.EndsWith(TPath.Combine('Atlas', 'deleted-branches.txt')),
    TAtlasBranchRestoreFile.DefaultFile);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchRestoreFileTests);

end.
