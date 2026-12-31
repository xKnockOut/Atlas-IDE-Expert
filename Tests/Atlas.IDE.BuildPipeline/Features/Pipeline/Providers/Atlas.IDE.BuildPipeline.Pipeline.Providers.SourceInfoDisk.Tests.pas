unit Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfoDisk.Tests;

// Tests der Include-Datei mit dem Quelltextstand auf der Platte (#2628): schreiben mit BOM, lesen, fehlende Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasSourceInfoDiskTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Ordner wird angelegt, die Datei ist UTF-8 mit BOM und kommt unverändert zurück.</summary>
    [Test]
    procedure WritesUtf8WithBomAndReadsItBack;
    /// <summary>Ohne Datei gibt es leeren Text, keine Ausnahme: Sie wird dann neu geschrieben.</summary>
    [Test]
    procedure MissingFileIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfoDisk;

procedure TAtlasSourceInfoDiskTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSourceInfoDisk' + TGUID.NewGuid.ToString);
end;

procedure TAtlasSourceInfoDiskTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasSourceInfoDiskTests.WritesUtf8WithBomAndReadsItBack;
var
  mDisk: IAtlasSourceInfoDisk;
  mFile: string;
  mBytes: TBytes;
begin
  mDisk := TAtlasSourceInfoDisk.Create;
  mFile := TPath.Combine(TPath.Combine(FFolder, 'Neu'), 'Kasse.BuildInfo.inc');
  mDisk.WriteFile(mFile, 'cBranch = ''größer'';');
  mBytes := TFile.ReadAllBytes(mFile);
  Assert.AreEqual($EF, Integer(mBytes[0]), 'BOM');
  Assert.AreEqual('cBranch = ''größer'';', mDisk.ReadFile(mFile));
end;

procedure TAtlasSourceInfoDiskTests.MissingFileIsEmpty;
var
  mDisk: IAtlasSourceInfoDisk;
begin
  mDisk := TAtlasSourceInfoDisk.Create;
  Assert.AreEqual('', mDisk.ReadFile(TPath.Combine(FFolder, 'fehlt.inc')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSourceInfoDiskTests);

end.
