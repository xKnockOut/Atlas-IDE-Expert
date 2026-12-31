unit Atlas.IDE.Build.DcuCheck.Providers.RecycleBin.Tests;

// Prüfung auf veraltete und fremde .dcu (#552), Papierkorb: Andere Dateien und Dateien unter dem Installationsordner
// bleiben liegen. Das Verschieben selbst gehört in den Handtest (es füllt den Papierkorb des Rechners).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasDcuRecycleBinTests = class
  private
    FFolder: string;
    /// <summary>Legt AName im Testordner an.</summary>
    function AddFile(const AName: string): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OtherFilesStay;
    [Test]
    procedure FilesOfTheInstallationStay;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Build.DcuCheck.Contract,
  Atlas.IDE.Build.DcuCheck.Providers.RecycleBin;

{ TAtlasDcuRecycleBinTests }

procedure TAtlasDcuRecycleBinTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasDcuRecycleBin' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasDcuRecycleBinTests.TearDown;
begin
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function TAtlasDcuRecycleBinTests.AddFile(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
  TFile.WriteAllText(Result, 'x');
end;

procedure TAtlasDcuRecycleBinTests.OtherFilesStay;
var
  mBin: IAtlasDcuRecycleBin;
  mFile: string;
begin
  mBin := TAtlasDcuRecycleBin.Create;
  mFile := AddFile('Main.pas');
  Assert.IsFalse(mBin.Recycle(mFile, ''));
  Assert.IsTrue(TFile.Exists(mFile));
end;

procedure TAtlasDcuRecycleBinTests.FilesOfTheInstallationStay;
var
  mBin: IAtlasDcuRecycleBin;
  mFile: string;
begin
  mBin := TAtlasDcuRecycleBin.Create;
  mFile := AddFile('System.dcu');
  Assert.IsFalse(mBin.Recycle(mFile, FFolder));
  Assert.IsTrue(TFile.Exists(mFile));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDcuRecycleBinTests);

end.
