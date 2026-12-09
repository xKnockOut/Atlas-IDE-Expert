unit Atlas.IDE.Base.Platform.Diagnostics.PackageInput.Tests;

// Eingabe des Diagnosepakets aus dem Stand der IDE-Sitzung (#766, #3636): Versionen, Protokoll des Plugins, letzte
// Diagnosedaten; dieselbe Sammlung speist den Dialog „Problem melden“ und den Knopf „Auswerten“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdePackageInputTests = class
  public
    [Test]
    procedure TakesVersionsFromThisSession;
    [Test]
    procedure PointsToTheLogAndTheLastData;
    [Test]
    procedure BuildsTheInfoFile;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.Plugin.Diagnostics.Export,
  Atlas.IDE.Base.Platform.Diagnostics.PackageInput;

procedure TAtlasIdePackageInputTests.TakesVersionsFromThisSession;
var
  mInput: TAtlasPackageInput;
begin
  mInput := TAtlasIdePackageInput.Current;
  Assert.AreEqual(TAtlasPluginVersion.cVersion, mInput.AtlasVersion);
  Assert.IsTrue(mInput.WindowsVersion <> '');
  Assert.IsTrue((mInput.Platform = 'Win32') or (mInput.Platform = 'Win64'));
  Assert.IsTrue(MinutesBetween(Now, mInput.Created) < 1, 'Stand von jetzt');
end;

procedure TAtlasIdePackageInputTests.PointsToTheLogAndTheLastData;
var
  mInput: TAtlasPackageInput;
begin
  mInput := TAtlasIdePackageInput.Current;
  Assert.AreEqual('atlas.log', ExtractFileName(mInput.PluginLog));
  Assert.AreEqual(TAtlasDiagnosticExport.LastDataFile, mInput.LastDataFile);
end;

procedure TAtlasIdePackageInputTests.BuildsTheInfoFile;
var
  mFiles: TAtlasPackageFiles;
begin
  mFiles := TAtlasDiagnosticPackage.Build(TAtlasIdePackageInput.Current, [TAtlasPackagePart.Versions]);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual(TAtlasDiagnosticPackage.cInfoFileName, mFiles[0].Name);
  Assert.IsTrue(ContainsText(mFiles[0].Text, TAtlasPluginVersion.cVersion));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdePackageInputTests);

end.
