unit Rules.Providers.FolderFiles.Tests;

// Tests für die Dateien neben einer Unit, wie die Prüfregeln sie sehen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleFolderFilesProviderTests = class
  public
    /// <summary>Andere Schreibweise auf der Platte wird gefunden, Fehlendes bleibt unverändert.</summary>
    [Test]
    procedure OnDiskFindsOtherCase;
    /// <summary>Zugriffe gelten für den Ordner der Datei im Umfeld.</summary>
    [Test]
    procedure AttachReadsBesideTheUnit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Rules.Contract.CheckContext,
  Rules.Contract.Checks,
  Rules.Providers.FolderFiles;

/// <summary>Neuer Ordner mit den Dateien Haupt.pas und HAUPT.DFM.</summary>
function NewFolder: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'AtlasFolderFiles' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(Result);
  TFile.WriteAllText(TPath.Combine(Result, 'Haupt.pas'), 'unit Haupt;');
  TFile.WriteAllText(TPath.Combine(Result, 'HAUPT.DFM'), 'object');
end;

{ TRuleFolderFilesProviderTests }

procedure TRuleFolderFilesProviderTests.OnDiskFindsOtherCase;
var
  mFiles: IRuleFolderFiles;
  mFolder: string;
begin
  mFiles := TRuleFolderFilesProvider.Create;
  mFolder := NewFolder;
  try
    Assert.IsTrue(TFile.Exists(mFiles.OnDisk(TPath.Combine(mFolder, 'Haupt.dfm'))));
    Assert.AreEqual(TPath.Combine(mFolder, 'Fehlt.dfm'), mFiles.OnDisk(TPath.Combine(mFolder, 'Fehlt.dfm')));
  finally
    TTestData.DeleteFolder(mFolder);
  end;
end;

procedure TRuleFolderFilesProviderTests.AttachReadsBesideTheUnit;
var
  mFiles: IRuleFolderFiles;
  mContext: TRuleCheckContext;
  mFolder: string;
  mData: TBytes;
begin
  mFiles := TRuleFolderFilesProvider.Create;
  mFolder := NewFolder;
  try
    mContext := Default(TRuleCheckContext);
    mContext.FileName := TPath.Combine(mFolder, 'Haupt.pas');
    mFiles.Attach(mContext);
    Assert.IsTrue(mContext.ReadFile('Haupt.pas', mData));
    Assert.AreEqual('unit Haupt;', TEncoding.UTF8.GetString(mData).Trim([#$FEFF]));
    Assert.IsTrue(mContext.FileExists('Haupt.pas'));
    Assert.IsFalse(mContext.FileExists('Fehlt.pas'));
    Assert.IsTrue(Assigned(mContext.FolderExists));
    Assert.IsTrue(Assigned(mContext.ListUnits));
  finally
    TTestData.DeleteFolder(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleFolderFilesProviderTests);

end.
