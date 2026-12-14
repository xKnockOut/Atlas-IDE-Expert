unit Atlas.Common.Sbom.Bundled.Tests;

// Tests der mitgelieferten Fremdbibliotheken in der Stückliste (#3894): DUnitX (auch nur als DCU), Indy,
// Skia4Delphi, Box2D und DUnit werden eigene Komponenten mit eigenem Lieferanten und eigener Lizenz, GetIt-Pakete
// unter CatalogRepository werden Bibliotheken, RTL und VCL bleiben Embarcadero.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomBundledTests = class
  public
    [Test]
    procedure TableByUnitNameAndPath;
    [Test]
    procedure RtlAndVclStayEmbarcadero;
    [Test]
    procedure DUnitXOnlyAsDcuBecomesItsOwnComponent;
    [Test]
    procedure IndyUnitsGetSupplierAndLicenseOfIndy;
    [Test]
    procedure SkiaUnitsAreSkia4Delphi;
    [Test]
    procedure SettingOverridesTheTable;
    [Test]
    procedure GetItPackageBecomesALibrary;
    [Test]
    procedure GetItPackageRootFromMarkers;
    [Test]
    procedure CatalogRepositoryIsNoInstallPath;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.UsesGroups,
  Atlas.Common.Sbom.Bundled,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Groups,
  Atlas.Common.Sbom.Root,
  Atlas.Common.Sbom.Roots,
  Atlas.Tests.SbomProject;

const
  cCatalog = 'C:\Users\Public\Documents\Embarcadero\Studio\37.0\CatalogRepository';

function FindComponent(const ADocument: TSbomDocument; AKind: TSbomComponentKind; const AName: string;
  out AComponent: TSbomComponent): Boolean;
var
  mComponent: TSbomComponent;
begin
  Result := False;
  AComponent := Default(TSbomComponent);
  for mComponent in ADocument.Components do
  begin
    if (mComponent.Kind = AKind) and SameText(mComponent.Name, AName) then
    begin
      AComponent := mComponent;
      Exit(True);
    end;
  end;
end;

/// <summary>Ersetzt das Programm der Vorlage durch eines, das nur AUses einbindet, und ergänzt den Bibliothekspfad
/// AFolder.</summary>
procedure UseOnly(AFixture: TSbomFixture; const AUses, AFolder: string);
begin
  AFixture.Files.AddText('C:\Work\Kasse\Kasse.dpr', 'program Kasse; uses ' + AUses + '; begin end.',
    TSbomFixture.cStamp);
  AFixture.Inputs.LibraryPaths := AFixture.Inputs.LibraryPaths + [AFolder];
end;

function BuildWith(const AUses, AFolder, AFileName, AText: string; out AComponent: TSbomComponent;
  AKind: TSbomComponentKind; const AName: string): Boolean;
var
  mFixture: TSbomFixture;
begin
  mFixture := TSbomFixture.Create;
  try
    UseOnly(mFixture, AUses, AFolder);
    mFixture.Files.AddText(AFileName, AText, TSbomFixture.cStamp);
    Result := FindComponent(TSbom.Build(mFixture.Inputs), AKind, AName, AComponent);
  finally
    mFixture.Free;
  end;
end;

{ TSbomBundledTests }

procedure TSbomBundledTests.TableByUnitNameAndPath;
var
  mLibrary: TSbomBundledLibrary;
begin
  Assert.AreEqual('DUnitX', TSbomGroups.OfUnit('DUnitX.TestFramework'));
  Assert.AreEqual('Indy', TSbomGroups.OfUnit('IdHTTP'));
  Assert.AreEqual('Skia4Delphi', TSbomGroups.OfUnit('System.Skia'));
  Assert.AreEqual('Skia4Delphi', TSbomGroups.OfUnit('FMX.Skia.Canvas'));
  Assert.AreEqual('Box2D', TSbomGroups.OfUnit('Box2D.Common'));
  Assert.AreEqual('DUnit', TSbomGroups.OfUnit('TestFramework'));
  Assert.AreEqual('Box2D', TSbomGroups.OfInstallPath('source\FlatBox2D\Box2D.Dynamics.pas'));
  Assert.AreEqual('DUnit', TSbomGroups.OfInstallPath('source\DUnit\src\TestExtensions.pas'));
  Assert.AreEqual('DUnitX', TSbomGroups.OfInstallPath('source\DUnitX\DUnitX.Utils.pas'));
  Assert.AreEqual('Indy', TSbomGroups.OfInstallPath('source\Indy10\Core\IdTCPClient.pas'));
  Assert.IsTrue(TSbomBundled.Find('Box2D', mLibrary));
  Assert.AreEqual('MIT', mLibrary.License);
  Assert.IsTrue(TSbomBundled.Find('DUnit', mLibrary));
  Assert.AreEqual('MPL-1.1', mLibrary.License);
  Assert.IsFalse(TSbomBundled.Find('Delphi VCL', mLibrary));
end;

procedure TSbomBundledTests.RtlAndVclStayEmbarcadero;
var
  mFixture: TSbomFixture;
  mDocument: TSbomDocument;
  mComponent: TSbomComponent;
begin
  Assert.AreEqual('Delphi RTL', TSbomGroups.OfUnit('System.SysUtils'));
  Assert.AreEqual('Delphi VCL', TSbomGroups.OfUnit('Vcl.Forms'));
  Assert.AreEqual('Delphi RTL', TSbomGroups.OfInstallPath('source\rtl\sys\System.pas'));
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi RTL', mComponent));
    Assert.AreEqual('Embarcadero', mComponent.Supplier);
    Assert.AreEqual('Embarcadero EULA', mComponent.LicenseName);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi VCL', mComponent));
    Assert.AreEqual('Embarcadero', mComponent.Supplier);
    Assert.AreEqual('', mComponent.LicenseId);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBundledTests.DUnitXOnlyAsDcuBecomesItsOwnComponent;
var
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    UseOnly(mFixture, 'DUnitX.TestFramework', TSbomFixture.cBds + '\lib\win32\release');
    mFixture.Files.AddBytes(TSbomFixture.cBds + '\lib\win32\release\DUnitX.TestFramework.dcu',
      TBytes.Create(1, 2, 3), TSbomFixture.cStamp);
    Assert.IsTrue(FindComponent(TSbom.Build(mFixture.Inputs), TSbomComponentKind.Installation, 'DUnitX',
      mComponent));
    Assert.AreEqual('VSoft Technologies', mComponent.Supplier);
    Assert.AreEqual('Apache-2.0', mComponent.LicenseId);
    Assert.AreEqual('', mComponent.LicenseName);
    Assert.AreEqual('37.0', mComponent.Version);
    Assert.AreEqual(1, mComponent.UnitCount);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBundledTests.IndyUnitsGetSupplierAndLicenseOfIndy;
var
  mComponent: TSbomComponent;
begin
  Assert.IsTrue(BuildWith('IdHTTP', TSbomFixture.cBds + '\source\Indy10\Protocols',
    TSbomFixture.cBds + '\source\Indy10\Protocols\IdHTTP.pas', 'unit IdHTTP; interface implementation end.',
    mComponent, TSbomComponentKind.Installation, 'Indy'));
  Assert.AreEqual('Indy Pit Crew', mComponent.Supplier);
  Assert.AreEqual('LicenseRef-IndyBSD OR MPL-1.1', mComponent.LicenseId);
  Assert.AreEqual('', mComponent.LicenseName);
end;

procedure TSbomBundledTests.SkiaUnitsAreSkia4Delphi;
var
  mComponent: TSbomComponent;
begin
  Assert.IsTrue(BuildWith('Vcl.Skia', TSbomFixture.cBds + '\source\skia',
    TSbomFixture.cBds + '\source\skia\Vcl.Skia.pas', 'unit Vcl.Skia; interface implementation end.',
    mComponent, TSbomComponentKind.Installation, 'Skia4Delphi'));
  Assert.AreEqual('Skia4Delphi', mComponent.Supplier);
  Assert.AreEqual('MIT AND BSD-3-Clause', mComponent.LicenseId);
end;

procedure TSbomBundledTests.SettingOverridesTheTable;
var
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    UseOnly(mFixture, 'IdHTTP', TSbomFixture.cBds + '\source\Indy10\Protocols');
    mFixture.Files.AddText(TSbomFixture.cBds + '\source\Indy10\Protocols\IdHTTP.pas',
      'unit IdHTTP; interface implementation end.', TSbomFixture.cStamp);
    mFixture.Inputs.Settings := [ComponentEntry('Indy', '', '10.6.3', 'MPL-1.1')];
    Assert.IsTrue(FindComponent(TSbom.Build(mFixture.Inputs), TSbomComponentKind.Installation, 'Indy',
      mComponent));
    Assert.AreEqual('MPL-1.1', mComponent.LicenseId);
    Assert.AreEqual('10.6.3', mComponent.Version);
    Assert.AreEqual('Indy Pit Crew', mComponent.Supplier);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBundledTests.GetItPackageBecomesALibrary;
var
  mComponent: TSbomComponent;
  mFixture: TSbomFixture;
  mDocument: TSbomDocument;
begin
  mFixture := TSbomFixture.Create;
  try
    UseOnly(mFixture, 'Grid.Core', cCatalog + '\FancyGrid-1.0\Source\Core');
    mFixture.Files.AddText(cCatalog + '\FancyGrid-1.0\Source\Core\Grid.Core.pas',
      'unit Grid.Core; interface implementation end.', TSbomFixture.cStamp);
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Library_, 'FancyGrid-1.0', mComponent));
    Assert.AreEqual(cCatalog + '\FancyGrid-1.0', mComponent.Folder);
    Assert.AreEqual(1, mComponent.UnitCount);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBundledTests.GetItPackageRootFromMarkers;
var
  mComponent: TSbomComponent;
  mFixture: TSbomFixture;
begin
  mFixture := TSbomFixture.Create;
  try
    UseOnly(mFixture, 'Grid.Core', cCatalog + '\FancyGrid-1.0\FancyGrid\Source');
    mFixture.Files.AddText(cCatalog + '\FancyGrid-1.0\FancyGrid\LICENSE', 'MIT License', TSbomFixture.cStamp);
    mFixture.Files.AddText(cCatalog + '\FancyGrid-1.0\FancyGrid\Source\Grid.Core.pas',
      'unit Grid.Core; interface implementation end.', TSbomFixture.cStamp);
    Assert.IsTrue(FindComponent(TSbom.Build(mFixture.Inputs), TSbomComponentKind.Library_, 'FancyGrid',
      mComponent));
    Assert.AreEqual(cCatalog + '\FancyGrid-1.0\FancyGrid', mComponent.Folder);
  finally
    mFixture.Free;
  end;
  Assert.AreEqual('', TSbomRoots.CatalogPackageOf('C:\Komponenten\Spring4D'));
  Assert.AreEqual(cCatalog + '\FancyGrid-1.0', TSbomRoots.CatalogPackageOf(cCatalog + '\FancyGrid-1.0\Source'));
  Assert.AreEqual(cCatalog + '\FancyGrid-1.0', TSbomRoots.CatalogPackageOf(cCatalog + '\FancyGrid-1.0'));
end;

procedure TSbomBundledTests.CatalogRepositoryIsNoInstallPath;
var
  mInstallPath: string;
begin
  Assert.IsFalse(TUsesGroups.InstallPathOf(cCatalog + '\FancyGrid-1.0\Source\Grid.Core.pas', '', mInstallPath));
  Assert.IsTrue(TUsesGroups.InstallPathOf(
    'C:\Program Files (x86)\Embarcadero\Studio\37.0\source\rtl\sys\System.pas', '', mInstallPath));
  Assert.AreEqual('source\rtl\sys\System.pas', mInstallPath);
end;

end.
