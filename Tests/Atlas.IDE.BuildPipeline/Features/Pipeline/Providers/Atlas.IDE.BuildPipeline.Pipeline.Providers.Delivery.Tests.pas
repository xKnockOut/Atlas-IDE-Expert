unit Atlas.IDE.BuildPipeline.Pipeline.Providers.Delivery.Tests;

// Entscheidungen zu SDK und Bereitstellung (#2659) für die Shell, ohne laufenden Build.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryChecksTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OnlyWindowsNeedsNoSdk;
    /// <summary>Dateien neben der EXE sucht die Prüfung auf der Platte.</summary>
    [Test]
    procedure MissingFileNextToTheExeIsReported;
    /// <summary>Die Bereitstellung kommt aus der .dproj auf der Platte; ohne Datei weiß die Prüfung nichts.</summary>
    [Test]
    procedure DeployedFilesComeFromTheProjectFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Delivery;

function Checks: IAtlasDeliveryChecks;
begin
  Result := TAtlasDeliveryChecks.Create;
end;

{ TAtlasDeliveryChecksTests }

procedure TAtlasDeliveryChecksTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasDeliveryChecks' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasDeliveryChecksTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasDeliveryChecksTests.OnlyWindowsNeedsNoSdk;
begin
  Assert.IsTrue(Checks.IsWindows('Win64'));
  Assert.IsFalse(Checks.IsWindows('Linux64'));
  Assert.IsFalse(Checks.NeedsSdk('Win64'));
  Assert.IsTrue(Checks.NeedsSdk('Linux64'));
end;

procedure TAtlasDeliveryChecksTests.MissingFileNextToTheExeIsReported;
var
  mInput: TAtlasDeliveryInput;
  mFiles: TAtlasDeliveryFiles;
  mFindings: TAtlasDeliveryFindings;
begin
  SetLength(mFiles, 1);
  mFiles[0] := Default(TAtlasDeliveryFile);
  mFiles[0].Name := 'gibtesnicht.dll';
  mFiles[0].Origin := TAtlasDeliveryOrigin.Required;
  mInput := Default(TAtlasDeliveryInput);
  mInput.Platform := 'Win64';
  mInput.Files := mFiles;
  mInput.OutputFolder := 'C:\gibt-es-nicht\';
  mFindings := Checks.Evaluate(TAtlasDeliveryPart.Files, mInput);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Issue = TAtlasDeliveryIssue.NotInOutput);
end;

procedure TAtlasDeliveryChecksTests.DeployedFilesComeFromTheProjectFile;
var
  mProject: string;
  mFiles: TArray<string>;
begin
  mProject := TPath.Combine(FFolder, 'Kasse.dproj');
  Assert.IsFalse(Checks.ReadDeployed(mProject, 'Release', 'Linux64', mFiles), 'ohne Datei');
  TFile.WriteAllText(mProject, '<Project><Deployment Version="4"><DeployFile LocalName="libfoo.so" ' +
    'Configuration="Release"><Platform Name="Linux64"/></DeployFile></Deployment></Project>', TEncoding.UTF8);
  Assert.IsTrue(Checks.ReadDeployed(mProject, 'Release', 'Linux64', mFiles));
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('libfoo.so', mFiles[0]);
  Assert.IsTrue(Checks.ReadDeployed(mProject, 'Debug', 'Linux64', mFiles));
  Assert.AreEqual(0, Integer(Length(mFiles)), 'andere Konfiguration');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeliveryChecksTests);

end.
