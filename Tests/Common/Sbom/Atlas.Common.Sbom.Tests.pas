unit Atlas.Common.Sbom.Tests;

// Tests der Stückliste (#3613): Bibliotheksgruppen, Bibliothekswurzeln, Map-Abgleich, uses-Hülle mit bedingten
// Symbolen, Komponenten nach Fundort, Laufzeitdateien und Abhängigkeiten. Atlas.Common.Sbom.Internals.Components und
// Atlas.Common.Sbom.Builder laufen über Atlas.Common.Sbom.Root (TSbomBuilderTests); die Ausgabe prüft
// Atlas.Common.Sbom.Format.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomGroupsTests = class
  public
    [Test]
    procedure UnitsByNamespaceAndLegacyName;
    [Test]
    procedure PackagesByName;
    [Test]
    procedure InstallPathDecidesOtherwise;
    [Test]
    procedure InterBaseRestAndBde;
  end;

  [TestFixture]
  TSbomRootsTests = class
  public
    [Test]
    procedure LicenseFileMarksTheLibraryRoot;
    [Test]
    procedure NeighbouringLibrariesStaySeparate;
    [Test]
    procedure OwnCodeInRepositoryIsNoLibrary;
    [Test]
    procedure VendoredLibraryInRepositoryIsLibrary;
    [Test]
    procedure WithoutMarkersNestedFoldersMerge;
  end;

  [TestFixture]
  TSbomMapUnitsTests = class
  public
    [Test]
    procedure NamesFromSegmentAndLineLines;
    [Test]
    procedure ReadsEveryUnitOnce;
    [Test]
    procedure ReconcileMarksLinkedNotLinkedAndMapOnly;
    [Test]
    procedure FindsMapNextToTheExe;
  end;

  [TestFixture]
  TSbomHullTests = class
  public
    [Test]
    procedure FollowsUsesAndClassifiesOrigins;
    [Test]
    procedure ConditionalSymbolsDecideWhichUnitsCount;
    [Test]
    procedure UnresolvedUnitsAreKept;
    [Test]
    procedure CollectsDeclaredLibraries;
    [Test]
    procedure CompiledOnlyUnitIsFoundByItsFolder;
    [Test]
    procedure EveryUnitIsListedOnce;
    [Test]
    procedure OwnUnitInOtherProgramOfTheGroupStaysOwn;
    [Test]
    procedure OnlyPackagesOfTheGroupAreComponents;
  end;

  [TestFixture]
  TSbomCompiledUnitsTests = class
  public
    [Test]
    procedure FindsByNameAndByNamespace;
    [Test]
    procedure FirstFolderWins;
    [Test]
    procedure RecognizesCompiledFiles;
  end;

  [TestFixture]
  TSbomBuilderTests = class
  public
    [Test]
    procedure ComponentsByOrigin;
    [Test]
    procedure InstallationComponentHasSupplierAndLicenseName;
    [Test]
    procedure CompiledOnlyLibraryBecomesAComponent;
    [Test]
    procedure OwnProjectIsNotAComponent;
    [Test]
    procedure RuntimeLibraryWithVersionAndHash;
    [Test]
    procedure DependenciesFromProgramAndPackage;
    [Test]
    procedure ProgramVersionAndHashFromProjectAndExe;
    [Test]
    procedure FreshMapReconciles;
    [Test]
    procedure StaleMapIsNotUsed;
    [Test]
    procedure MissingMapIsReported;
    [Test]
    procedure SameInputsSameResult;
    [Test]
    procedure WithoutInstallationStillGroupsByName;
    /// <summary>Wohin die Stückliste ohne Angabe kommt: exe-Ordner, bei Packages der .bpl-Ordner, sonst der
    /// Projektordner.</summary>
    [Test]
    procedure DefaultFolderFollowsTheOutputOfTheProjectKind;
    [Test]
    procedure RefsAreUniqueDespiteNumberInTheName;
    [Test]
    procedure RenamedInstallationGroupKeepsItsDependents;
    [Test]
    procedure RuntimePackageOfTheUsedDelphiVersion;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Sbom.Internals.CompiledUnits,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Internals.Groups,
  Atlas.Common.Sbom.Hull,
  Atlas.Common.Sbom.Internals.MapUnits,
  Atlas.Common.Sbom.Root,
  Atlas.Common.Sbom.Roots,
  Atlas.Tests.PeFile,
  Atlas.Tests.SbomFiles,
  Atlas.Tests.SbomProject,
  Atlas.Common.Sbom.Internals.Components;

function MapOnlyNames(const AUnits: TArray<TSbomUnit>): string;
var
  mUnit: TSbomUnit;
begin
  Result := '';
  for mUnit in AUnits do
  begin
    if mUnit.Link = TSbomUnitLink.MapOnly then
    begin
      if Result <> '' then
      begin
        Result := Result + ',';
      end;
      Result := Result + mUnit.Name;
    end;
  end;
end;

function FindUnit(const AUnits: TArray<TSbomUnit>; const AName: string; out AUnit: TSbomUnit): Boolean;
var
  mUnit: TSbomUnit;
begin
  Result := False;
  AUnit := Default(TSbomUnit);
  for mUnit in AUnits do
  begin
    if SameText(mUnit.Name, AName) then
    begin
      AUnit := mUnit;
      Exit(True);
    end;
  end;
end;

function CountKind(const ADocument: TSbomDocument; AKind: TSbomComponentKind): Integer;
var
  mComponent: TSbomComponent;
begin
  Result := 0;
  for mComponent in ADocument.Components do
  begin
    if mComponent.Kind = AKind then
    begin
      Inc(Result);
    end;
  end;
end;

{ TSbomGroupsTests }

procedure TSbomGroupsTests.UnitsByNamespaceAndLegacyName;
begin
  Assert.AreEqual('Delphi RTL', TSbomGroups.OfUnit('System.SysUtils'));
  Assert.AreEqual('Delphi RTL', TSbomGroups.OfUnit('Winapi.Windows'));
  Assert.AreEqual('Delphi RTL', TSbomGroups.OfUnit('SysUtils'));
  Assert.AreEqual('Delphi VCL', TSbomGroups.OfUnit('Vcl.Forms'));
  Assert.AreEqual('Delphi VCL', TSbomGroups.OfUnit('Forms'));
  Assert.AreEqual('Delphi FMX', TSbomGroups.OfUnit('FMX.Forms'));
  Assert.AreEqual('Delphi FireDAC', TSbomGroups.OfUnit('FireDAC.Comp.Client'));
  Assert.AreEqual('Indy', TSbomGroups.OfUnit('IdHTTP'));
  Assert.AreEqual('Delphi Data', TSbomGroups.OfUnit('Data.DB'));
  Assert.AreEqual('', TSbomGroups.OfUnit('Spring.Collections'));
  Assert.AreEqual('', TSbomGroups.OfUnit('Identity'));
  Assert.AreEqual('', TSbomGroups.OfUnit('MainForm'));
end;

procedure TSbomGroupsTests.PackagesByName;
begin
  Assert.AreEqual('Delphi RTL', TSbomGroups.OfPackage('rtl'));
  Assert.AreEqual('Delphi VCL', TSbomGroups.OfPackage('vcl'));
  Assert.AreEqual('Delphi VCL', TSbomGroups.OfPackage('vclx'));
  Assert.AreEqual('Delphi FireDAC', TSbomGroups.OfPackage('FireDACCommon'));
  Assert.AreEqual('Indy', TSbomGroups.OfPackage('IndyCore'));
  Assert.AreEqual('Delphi RTL', TSbomGroups.OfPackage('bindcomp.bpl'));
  Assert.AreEqual('Delphi VCL', TSbomGroups.OfPackage('bindcompvcl'));
  Assert.AreEqual('Delphi FMX', TSbomGroups.OfPackage('fmxase'));
  Assert.AreEqual('Delphi Data', TSbomGroups.OfPackage('DbRtl'));
  Assert.AreEqual('Delphi Data', TSbomGroups.OfPackage('dbxcds'));
  Assert.AreEqual('Delphi Data', TSbomGroups.OfPackage('dbxdrivers'));
  Assert.AreEqual('Delphi DataSnap', TSbomGroups.OfPackage('dsnap'));
  Assert.AreEqual('Delphi XML', TSbomGroups.OfPackage('xmlrtl'));
  Assert.AreEqual('Delphi SOAP', TSbomGroups.OfPackage('soaprtl'));
  Assert.AreEqual('Delphi Web', TSbomGroups.OfPackage('inet'));
  Assert.AreEqual('Delphi Web', TSbomGroups.OfPackage('websnap'));
  Assert.AreEqual('', TSbomGroups.OfPackage('MyPackage'));
end;

procedure TSbomGroupsTests.InstallPathDecidesOtherwise;
begin
  Assert.AreEqual('Delphi RTL', TSbomGroups.OfInstallPath('source\rtl\common\Foo.pas'));
  Assert.AreEqual('Delphi VCL', TSbomGroups.OfInstallPath('source\vcl\Foo.pas'));
  Assert.AreEqual('Delphi FireDAC', TSbomGroups.OfInstallPath('source\data\firedac\Foo.pas'));
  Assert.AreEqual('Indy', TSbomGroups.OfInstallPath('source\Indy10\Core\Foo.pas'));
end;

{ TSbomRootsTests }

procedure TSbomRootsTests.LicenseFileMarksTheLibraryRoot;
var
  mFixture: TSbomFixture;
  mRoots: TSbomRoots;
begin
  mFixture := TSbomFixture.Create;
  try
    mRoots := TSbomRoots.Create(mFixture.Files, 'C:\Work\Kasse');
    try
      Assert.AreEqual('C:\Komponenten\Spring4D', mRoots.LibraryRootOf('C:\Komponenten\Spring4D\Source\Base'));
      Assert.AreEqual('C:\Komponenten\Spring4D', mRoots.LibraryRootOf('C:\Komponenten\Spring4D\Source\Core'));
    finally
      mRoots.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TSbomRootsTests.NeighbouringLibrariesStaySeparate;
var
  mFixture: TSbomFixture;
  mRoots: TSbomRoots;
begin
  mFixture := TSbomFixture.Create;
  try
    mRoots := TSbomRoots.Create(mFixture.Files, 'C:\Work\Kasse');
    try
      // Jedi hat nur eine README: außerhalb des eigenen Projekts genügt sie.
      Assert.AreEqual('C:\Komponenten\Jedi', mRoots.LibraryRootOf('C:\Komponenten\Jedi\Source'));
      Assert.AreNotEqual(mRoots.LibraryRootOf('C:\Komponenten\Jedi\Source'),
        mRoots.LibraryRootOf('C:\Komponenten\Spring4D\Source\Core'));
    finally
      mRoots.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TSbomRootsTests.OwnCodeInRepositoryIsNoLibrary;
var
  mFixture: TSbomFixture;
  mRoots: TSbomRoots;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.Files.AddText('C:\Work\README.md', 'Kasse', 0);
    mRoots := TSbomRoots.Create(mFixture.Files, 'C:\Work\Kasse');
    try
      Assert.AreEqual('C:\Work', mRoots.ProjectRoot);
      Assert.AreEqual('', mRoots.LibraryRootOf('C:\Work\Kasse'));
      Assert.AreEqual('', mRoots.LibraryRootOf('C:\Work\Core'));
    finally
      mRoots.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TSbomRootsTests.VendoredLibraryInRepositoryIsLibrary;
var
  mFixture: TSbomFixture;
  mRoots: TSbomRoots;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.Files.AddText('C:\Work\libs\Tiny\LICENSE', 'MIT', 0);
    mFixture.Files.AddText('C:\Work\libs\Tiny\Source\Tiny.pas', 'unit Tiny;', 0);
    mRoots := TSbomRoots.Create(mFixture.Files, 'C:\Work\Kasse');
    try
      Assert.AreEqual('C:\Work\libs\Tiny', mRoots.LibraryRootOf('C:\Work\libs\Tiny\Source'));
    finally
      mRoots.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TSbomRootsTests.WithoutMarkersNestedFoldersMerge;
var
  mUnits: TArray<TSbomUnit>;
begin
  SetLength(mUnits, 3);
  mUnits[0].Origin := TSbomUnitOrigin.Library_;
  mUnits[0].FileName := 'C:\Libs\Foo\Source\A.pas';
  mUnits[1].Origin := TSbomUnitOrigin.Library_;
  mUnits[1].FileName := 'C:\Libs\Foo\Source\Sub\B.pas';
  mUnits[2].Origin := TSbomUnitOrigin.Library_;
  mUnits[2].FileName := 'C:\Libs\Bar\C.pas';
  TSbomRoots.Merge(mUnits);
  Assert.AreEqual('C:\Libs\Foo\Source', mUnits[0].Root);
  Assert.AreEqual('C:\Libs\Foo\Source', mUnits[1].Root);
  Assert.AreEqual('C:\Libs\Bar', mUnits[2].Root);
end;

{ TSbomMapUnitsTests }

procedure TSbomMapUnitsTests.NamesFromSegmentAndLineLines;
begin
  Assert.AreEqual('System.SysUtils',
    TSbomMapUnits.NameOfLine(' 0001:00001000 00000F28H C=CODE     S=.text    G=(none)   M=System.SysUtils   ACBP=A9'));
  Assert.AreEqual('Spring.Base', TSbomMapUnits.NameOfLine('Line numbers for Spring.Base(Spring.Base.pas) segment .text'));
  Assert.AreEqual('', TSbomMapUnits.NameOfLine(' 0001:00001000 000F6D20H .text                  CODE'));
  Assert.AreEqual('', TSbomMapUnits.NameOfLine(' 0001:00001000 00000F28H C=CODE S=.text G=(none) M=Kasse.res ACBP=A9'));
end;

procedure TSbomMapUnitsTests.ReadsEveryUnitOnce;
var
  mFixture: TSbomFixture;
  mNames: TArray<string>;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.AddMap(['System', 'System.SysUtils', 'system.sysutils'], TSbomFixture.cStamp);
    Assert.IsTrue(TSbomMapUnits.Read(mFixture.Files, TSbomFixture.cExeFolder + '\Kasse.map', mNames));
    Assert.AreEqual('System|System.SysUtils|Kasse', string.Join('|', mNames));
    Assert.IsFalse(TSbomMapUnits.Read(mFixture.Files, 'C:\fehlt.map', mNames));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomMapUnitsTests.ReconcileMarksLinkedNotLinkedAndMapOnly;
var
  mUnits: TArray<TSbomUnit>;
  mUnit: TSbomUnit;
begin
  SetLength(mUnits, 2);
  mUnits[0].Name := 'Spring.Base';
  mUnits[1].Name := 'Spring.Unused';
  TSbomMapUnits.Reconcile(mUnits, TArray<string>.Create('spring.base', 'Vcl.Themes', 'Mystery'));
  Assert.AreEqual(4, Integer(Length(mUnits)));
  Assert.IsTrue(FindUnit(mUnits, 'Spring.Base', mUnit));
  Assert.AreEqual(Ord(TSbomUnitLink.Linked), Ord(mUnit.Link));
  Assert.IsTrue(FindUnit(mUnits, 'Spring.Unused', mUnit));
  Assert.AreEqual(Ord(TSbomUnitLink.NotLinked), Ord(mUnit.Link));
  Assert.IsTrue(FindUnit(mUnits, 'Vcl.Themes', mUnit));
  Assert.AreEqual(Ord(TSbomUnitLink.MapOnly), Ord(mUnit.Link));
  Assert.AreEqual(Ord(TSbomUnitOrigin.Installation), Ord(mUnit.Origin));
  Assert.AreEqual('Delphi VCL', TSbomGroups.OfUnit(mUnit.Name));
  // Die Gruppe benennt die Komponente der Installation; leer gab eine Zeile ohne Namen.
  Assert.AreEqual('Delphi VCL', mUnit.Group);
  Assert.IsTrue(FindUnit(mUnits, 'Mystery', mUnit));
  Assert.AreEqual(Ord(TSbomUnitOrigin.Unknown), Ord(mUnit.Origin));
end;

procedure TSbomMapUnitsTests.FindsMapNextToTheExe;
var
  mFixture: TSbomFixture;
begin
  mFixture := TSbomFixture.Create;
  try
    Assert.AreEqual('', TSbomMapUnits.Find(mFixture.Files, '', TSbomFixture.cExeFolder, 'Kasse'));
    mFixture.AddMap(['System'], TSbomFixture.cStamp);
    Assert.AreEqual(TSbomFixture.cExeFolder + '\Kasse.map',
      TSbomMapUnits.Find(mFixture.Files, '', TSbomFixture.cExeFolder, 'Kasse'));
    Assert.AreEqual('D:\x\y.map', TSbomMapUnits.Find(mFixture.Files, 'D:\x\y.map', TSbomFixture.cExeFolder, 'Kasse'));
  finally
    mFixture.Free;
  end;
end;

{ TSbomHullTests }

function BuildHull(const AInputs: TSbomInputs): TSbomHullResult;
var
  mRoots: TSbomRoots;
begin
  mRoots := TSbomRoots.Create(AInputs.Files, 'C:\Work\Kasse');
  try
    Result := TSbomHull.Build(AInputs, mRoots);
  finally
    mRoots.Free;
  end;
end;

procedure TSbomHullTests.FollowsUsesAndClassifiesOrigins;
var
  mHull: TSbomHullResult;
  mFixture: TSbomFixture;
  mUnit: TSbomUnit;
begin
  mFixture := TSbomFixture.Create;
  try
    mHull := BuildHull(mFixture.Inputs);
    Assert.IsTrue(FindUnit(mHull.Units, 'MainForm', mUnit));
    Assert.AreEqual(Ord(TSbomUnitOrigin.Project), Ord(mUnit.Origin));
    Assert.IsTrue(FindUnit(mHull.Units, 'Common.Util', mUnit));
    Assert.AreEqual(Ord(TSbomUnitOrigin.GroupProject), Ord(mUnit.Origin));
    Assert.AreEqual('Core', mUnit.GroupProject);
    Assert.IsTrue(FindUnit(mHull.Units, 'Spring.Base', mUnit));
    Assert.AreEqual(Ord(TSbomUnitOrigin.Library_), Ord(mUnit.Origin));
    Assert.AreEqual('C:\Komponenten\Spring4D', mUnit.Root);
    Assert.IsTrue(FindUnit(mHull.Units, 'Vcl.Forms', mUnit));
    Assert.AreEqual(Ord(TSbomUnitOrigin.Installation), Ord(mUnit.Origin));
    Assert.AreEqual('Delphi VCL', mUnit.Group);
    // Die Hülle folgt auch den uses der Installation: System.Types kommt nur über System.Classes.
    Assert.IsTrue(FindUnit(mHull.Units, 'System.Types', mUnit));
    Assert.IsTrue(FindUnit(mHull.Units, 'FireDAC.Comp.Client', mUnit));
    Assert.AreEqual('Delphi FireDAC', mUnit.Group);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomHullTests.ConditionalSymbolsDecideWhichUnitsCount;
var
  mHull: TSbomHullResult;
  mFixture: TSbomFixture;
  mUnit: TSbomUnit;
begin
  mFixture := TSbomFixture.Create;
  try
    mHull := BuildHull(mFixture.Inputs);
    Assert.IsTrue(FindUnit(mHull.Units, 'WinOnly', mUnit));
    Assert.IsFalse(FindUnit(mHull.Units, 'PosixOnly', mUnit));
    // Die uses-Listen der Unit bleiben für Lsp.Internals.SbomUsage erhalten, nur die aktiven Zweige (#3618).
    Assert.IsTrue(FindUnit(mHull.Units, 'MainForm', mUnit));
    Assert.IsTrue(mUnit.UsesKnown);
    Assert.AreEqual('System.SysUtils,Vcl.Forms,WinOnly,Jedi.Strings,FireDAC.Comp.Client,Vendor.Grid,Missing.Thing',
      string.Join(',', mUnit.UsedUnits));
    mFixture.Inputs.Defines := TArray<string>.Create('LINUX', 'POSIX');
    mHull := BuildHull(mFixture.Inputs);
    Assert.IsFalse(FindUnit(mHull.Units, 'WinOnly', mUnit));
    Assert.IsTrue(FindUnit(mHull.Units, 'PosixOnly', mUnit));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomHullTests.CompiledOnlyUnitIsFoundByItsFolder;
var
  mHull: TSbomHullResult;
  mFixture: TSbomFixture;
  mUnit: TSbomUnit;
begin
  mFixture := TSbomFixture.Create;
  try
    mHull := BuildHull(mFixture.Inputs);
    Assert.IsTrue(FindUnit(mHull.Units, 'Vendor.Grid', mUnit));
    Assert.AreEqual('C:\Komponenten\Vendor\Lib\Win32\Vendor.Grid.dcu', mUnit.FileName);
    Assert.AreEqual(Ord(TSbomUnitOrigin.Library_), Ord(mUnit.Origin));
    Assert.AreEqual('C:\Komponenten\Vendor', mUnit.Root);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomHullTests.EveryUnitIsListedOnce;
var
  mHull: TSbomHullResult;
  mFixture: TSbomFixture;
  mUnit: TSbomUnit;
  mSeen: TDictionary<string, Boolean>;
begin
  mFixture := TSbomFixture.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    // System.Classes steht in vielen uses-Klauseln, bevor die erste drankommt; Missing.Thing nie gefunden.
    mFixture.Files.AddText('C:\Work\Kasse\Second.pas', 'unit Second; interface uses Missing.Thing, System.Classes; ' +
      'implementation end.', TSbomFixture.cStamp);
    mFixture.Files.AddText('C:\Work\Kasse\Kasse.dpr', 'program Kasse; uses Vcl.Forms, MainForm in ''MainForm.pas'', ' +
      'Second in ''Second.pas'', Common.Util, Spring.Collections, Missing.Thing; begin end.', TSbomFixture.cStamp);
    mHull := BuildHull(mFixture.Inputs);
    for mUnit in mHull.Units do
    begin
      Assert.IsFalse(mSeen.ContainsKey(LowerCase(mUnit.Name)), mUnit.Name);
      mSeen.Add(LowerCase(mUnit.Name), True);
    end;
  finally
    mSeen.Free;
    mFixture.Free;
  end;
end;

procedure TSbomHullTests.UnresolvedUnitsAreKept;
var
  mHull: TSbomHullResult;
  mFixture: TSbomFixture;
  mUnit: TSbomUnit;
begin
  mFixture := TSbomFixture.Create;
  try
    mHull := BuildHull(mFixture.Inputs);
    Assert.IsTrue(FindUnit(mHull.Units, 'Missing.Thing', mUnit));
    Assert.AreEqual(Ord(TSbomUnitOrigin.Unknown), Ord(mUnit.Origin));
    Assert.AreEqual('', mUnit.FileName);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomHullTests.CollectsDeclaredLibraries;
var
  mHull: TSbomHullResult;
  mFixture: TSbomFixture;
begin
  mFixture := TSbomFixture.Create;
  try
    mHull := BuildHull(mFixture.Inputs);
    Assert.AreEqual(1, Integer(Length(mHull.Libraries)));
    Assert.AreEqual('libeay32.dll', mHull.Libraries[0].Name);
    Assert.AreEqual('MainForm', mHull.Libraries[0].UnitName);
  finally
    mFixture.Free;
  end;
end;

{ TSbomCompiledUnitsTests }

function CompiledFiles: TFakeSbomFiles;
begin
  Result := TFakeSbomFiles.Create;
  Result.AddBytes('C:\One\Vcl.Forms.dcu', TBytes.Create(1), 1);
  Result.AddBytes('C:\Two\Vcl.Forms.dcu', TBytes.Create(2), 1);
  Result.AddBytes('C:\Two\Other.dcu', TBytes.Create(3), 1);
  Result.AddBytes('C:\Two\Source.pas', TBytes.Create(4), 1);
end;

procedure TSbomCompiledUnitsTests.FindsByNameAndByNamespace;
var
  mFiles: ISbomFiles;
  mCompiled: TSbomCompiledUnits;
begin
  mFiles := CompiledFiles;
  mCompiled := TSbomCompiledUnits.Create(mFiles, TArray<string>.Create('C:\One', 'C:\Two'),
    TArray<string>.Create('System', 'Vcl'));
  try
    Assert.AreEqual('C:\Two\Other.dcu', mCompiled.Find('Other'));
    Assert.AreEqual('C:\Two\Other.dcu', mCompiled.Find('OTHER'));
    // Forms steht ohne Namensraum im Quelltext, die Datei heißt Vcl.Forms.
    Assert.AreEqual('C:\One\Vcl.Forms.dcu', mCompiled.Find('Forms'));
    Assert.AreEqual('', mCompiled.Find('Source'));
    Assert.AreEqual('', mCompiled.Find('Missing'));
  finally
    mCompiled.Free;
  end;
end;

procedure TSbomCompiledUnitsTests.FirstFolderWins;
var
  mFiles: ISbomFiles;
  mCompiled: TSbomCompiledUnits;
begin
  mFiles := CompiledFiles;
  mCompiled := TSbomCompiledUnits.Create(mFiles, TArray<string>.Create('C:\Two', 'C:\One', 'c:\two\'), nil);
  try
    Assert.AreEqual('C:\Two\Vcl.Forms.dcu', mCompiled.Find('Vcl.Forms'));
  finally
    mCompiled.Free;
  end;
end;

procedure TSbomCompiledUnitsTests.RecognizesCompiledFiles;
begin
  Assert.IsTrue(TSbomCompiledUnits.IsCompiled('C:\One\Vcl.Forms.dcu'));
  Assert.IsTrue(TSbomCompiledUnits.IsCompiled('C:\One\Vcl.Forms.DCU'));
  Assert.IsFalse(TSbomCompiledUnits.IsCompiled('C:\One\Vcl.Forms.pas'));
end;

{ TSbomBuilderTests }

procedure TSbomBuilderTests.ComponentsByOrigin;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi RTL', mComponent));
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi VCL', mComponent));
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi FireDAC', mComponent));
    // Eine Bibliothek je Wurzel, auch wenn ihre Units in zwei Ordnern liegen.
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Library_, 'Spring4D', mComponent));
    Assert.AreEqual(2, mComponent.UnitCount);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Library_, 'Jedi', mComponent));
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Library_, 'Vendor', mComponent));
    Assert.AreEqual(3, CountKind(mDocument, TSbomComponentKind.Library_));
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.GroupPackage, 'Core', mComponent));
    Assert.AreEqual('2.1.0.0', mComponent.Version);
    Assert.AreEqual(1, mComponent.UnitCount);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.InstallationComponentHasSupplierAndLicenseName;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi VCL', mComponent));
    Assert.AreEqual('37.0', mComponent.Version);
    Assert.AreEqual('Embarcadero', mComponent.Supplier);
    Assert.AreEqual('Embarcadero EULA', mComponent.LicenseName);
    Assert.AreEqual('', mComponent.LicenseId);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Library_, 'Spring4D', mComponent));
    Assert.AreEqual('', mComponent.Version);
    // Der Text der Lizenzdatei ('Apache License') ist kein vollständiger Lizenztext: keine Kennung, aber ein Hinweis.
    Assert.AreEqual('version unknown|license unknown|license text not recognised (LICENSE.txt)',
      string.Join('|', mComponent.Notes));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.OwnProjectIsNotAComponent;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsFalse(FindComponent(mDocument, TSbomComponentKind.Library_, 'Kasse', mComponent));
    Assert.IsFalse(FindComponent(mDocument, TSbomComponentKind.GroupPackage, 'Kasse', mComponent));
    Assert.AreEqual('Kasse', mDocument.Root.Name);
    Assert.AreEqual(Ord(TSbomComponentKind.Application), Ord(mDocument.Root.Kind));
    Assert.AreEqual('Missing.Thing', string.Join(',', mDocument.UnresolvedUnits));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.CompiledOnlyLibraryBecomesAComponent;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Library_, 'Vendor', mComponent));
    Assert.AreEqual('C:\Komponenten\Vendor', mComponent.Folder);
    Assert.AreEqual(1, mComponent.UnitCount);
    // Nur Missing.Thing bleibt offen, das Compilat gilt als gefunden.
    Assert.AreEqual('Missing.Thing', string.Join(',', mDocument.UnresolvedUnits));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.RuntimeLibraryWithVersionAndHash;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    // kernel32.dll u. ä. erscheinen nie, auch wenn sie neben der exe liegen.
    mFixture.Files.AddBytes(TSbomFixture.cExeFolder + '\kernel32.dll',
      TTestPeFile.WithVersion(10, 0, 19041, 1, 'Microsoft', 'Windows', ''), TSbomFixture.cStamp);
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.RuntimeLibrary, 'libeay32.dll', mComponent));
    Assert.AreEqual('1.0.2.21', mComponent.Version);
    Assert.AreEqual('OpenSSL Project', mComponent.Supplier);
    Assert.AreEqual(64, Integer(Length(mComponent.Sha256)));
    Assert.AreEqual('MainForm (LoadLibrary)', mComponent.Reason);
    Assert.IsFalse(FindComponent(mDocument, TSbomComponentKind.RuntimeLibrary, 'kernel32.dll', mComponent));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.DependenciesFromProgramAndPackage;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mCore, mVcl: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.GroupPackage, 'Core', mCore));
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi VCL', mVcl));
    Assert.AreEqual(Integer(Length(mDocument.Components)), Integer(Length(mDocument.Root.DependsOn)));
    // Core requires rtl und vcl: beide Installationsgruppen, nicht sich selbst.
    Assert.AreEqual(2, Integer(Length(mCore.DependsOn)));
    Assert.AreEqual(2, Integer(Length(mCore.DependsOn)));
    Assert.IsTrue(string.Join('|', mCore.DependsOn).Contains(mVcl.Ref));
    Assert.IsFalse(string.Join('|', mCore.DependsOn).Contains(mCore.Ref));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.ProgramVersionAndHashFromProjectAndExe;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.AreEqual('3.2.0.0', mDocument.Root.Version);
    Assert.AreEqual(64, Integer(Length(mDocument.Root.Sha256)));
    Assert.AreEqual('app-kasse', mDocument.Root.Ref);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.FreshMapReconciles;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mUnit: TSbomUnit;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    // Die Map kennt Spring.Base, aber nicht Jedi.Strings; dafür Vcl.Themes, das der Index nicht sah.
    mFixture.AddMap(['System', 'System.SysUtils', 'Vcl.Forms', 'Vcl.Themes', 'Spring.Base', 'Spring.Collections',
      'MainForm', 'Common.Util', 'FireDAC.Comp.Client', 'Kasse'], TSbomFixture.cStamp + 2);
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.AreEqual(Ord(TSbomMapState.Reconciled), Ord(mDocument.MapState));
    Assert.IsTrue(FindUnit(mDocument.Units, 'Jedi.Strings', mUnit));
    Assert.AreEqual(Ord(TSbomUnitLink.NotLinked), Ord(mUnit.Link));
    Assert.IsTrue(FindUnit(mDocument.Units, 'Vcl.Themes', mUnit));
    Assert.AreEqual(Ord(TSbomUnitLink.MapOnly), Ord(mUnit.Link));
    Assert.AreEqual('Vcl.Themes', MapOnlyNames(mDocument.Units));
    Assert.AreEqual(1, mDocument.MapOnlyUnits);
    Assert.IsTrue(mDocument.NotLinkedUnits > 0);
    // Nicht gelinkte Units zählen nicht: Jedi hat keine gelinkte Unit und fällt als Komponente weg.
    Assert.IsFalse(FindComponent(mDocument, TSbomComponentKind.Library_, 'Jedi', mComponent));
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Library_, 'Spring4D', mComponent));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.StaleMapIsNotUsed;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.AddMap(['System'], TSbomFixture.cStamp - 1);
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.AreEqual(Ord(TSbomMapState.Stale), Ord(mDocument.MapState));
    Assert.AreEqual(0, mDocument.NotLinkedUnits);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Library_, 'Jedi', mComponent));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.MissingMapIsReported;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
begin
  mFixture := TSbomFixture.Create;
  try
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.AreEqual(Ord(TSbomMapState.NotUsed), Ord(mDocument.MapState));
    mFixture.Inputs.MapFile := 'C:\fehlt\Kasse.map';
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.AreEqual(Ord(TSbomMapState.NotFound), Ord(mDocument.MapState));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.SameInputsSameResult;
var
  mFixture: TSbomFixture;
  mFirst, mSecond: string;
begin
  mFixture := TSbomFixture.Create;
  try
    mFirst := TSbom.Render(TSbom.Build(mFixture.Inputs), TSbomFormat.CycloneDx);
    mSecond := TSbom.Render(TSbom.Build(mFixture.Inputs), TSbomFormat.CycloneDx);
    Assert.AreEqual(mFirst, mSecond);
    mFirst := TSbom.Render(TSbom.Build(mFixture.Inputs), TSbomFormat.Spdx);
    mSecond := TSbom.Render(TSbom.Build(mFixture.Inputs), TSbomFormat.Spdx);
    Assert.AreEqual(mFirst, mSecond);
    // Nur der Zeitstempel unterscheidet zwei Läufe zu verschiedener Zeit.
    mFixture.Inputs.Timestamp := mFixture.Inputs.Timestamp + 1;
    mSecond := TSbom.Render(TSbom.Build(mFixture.Inputs), TSbomFormat.Spdx);
    Assert.AreNotEqual(mFirst, mSecond);
    Assert.AreEqual(mFirst.Replace('2026-12-08T21:40:00.000Z', 'T'), mSecond.Replace('2026-12-09T21:40:00.000Z', 'T'));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.WithoutInstallationStillGroupsByName;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.Inputs.BdsRoot := '';
    mFixture.Inputs.BdsVersion := '';
    mFixture.Inputs.LibraryPaths := TArray<string>.Create('C:\Komponenten\Spring4D\Source\Base',
      'C:\Komponenten\Spring4D\Source\Core', 'C:\Komponenten\Jedi\Source');
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi VCL', mComponent));
    Assert.AreEqual('', mComponent.Version);
    Assert.AreEqual('version unknown', string.Join('|', mComponent.Notes));
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Delphi RTL', mComponent));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.DefaultFolderFollowsTheOutputOfTheProjectKind;
var
  mProject: TProjectInfo;
begin
  mProject := Default(TProjectInfo);
  mProject.FileName := 'C:\Work\Core\Core.dproj';
  mProject.MainSource := 'C:\Work\Core\Core.dpk';
  Assert.AreEqual('C:\Work\Core', TSbom.OutputFolder(mProject), 'ohne Angabe: Projektordner');
  mProject.Properties := [TPair<string, string>.Create('DCC_ExeOutput', '.\Exe'),
    TPair<string, string>.Create('DCC_BplOutput', '.\Bpl')];
  Assert.AreEqual('C:\Work\Core\Bpl', TSbom.OutputFolder(mProject), 'Package: .bpl-Ordner');
  mProject.MainSource := 'C:\Work\Core\Core.dpr';
  Assert.AreEqual('C:\Work\Core\Exe', TSbom.OutputFolder(mProject), 'Programm: exe-Ordner');
  mProject.MainSource := 'C:\Work\Core\Core.dpk';
  mProject.Properties := [TPair<string, string>.Create('DCC_ExeOutput', '.\Exe')];
  Assert.AreEqual('C:\Work\Core\Exe', TSbom.OutputFolder(mProject), 'Package ohne .bpl-Ordner: exe-Ordner');
end;

procedure TSbomHullTests.OwnUnitInOtherProgramOfTheGroupStaysOwn;
var
  mHull: TSbomHullResult;
  mFixture: TSbomFixture;
  mInputs: TSbomInputs;
  mTests, mPackage: TProjectInfo;
  mUnit: TSbomUnit;
begin
  mFixture := TSbomFixture.Create;
  try
    mInputs := mFixture.Inputs;
    // Testprojekt und Package der Gruppe führen dieselbe Unit wie das Programm.
    mTests := Default(TProjectInfo);
    mTests.FileName := 'C:\Work\Tests\Tests.dproj';
    mTests.MainSource := 'C:\Work\Tests\Tests.dpr';
    mTests.Units := mInputs.Project.Units;
    mPackage := mTests;
    mPackage.FileName := 'C:\Work\Paket\Paket.dproj';
    mPackage.MainSource := 'C:\Work\Paket\Paket.dpk';
    mInputs.GroupProjects := mInputs.GroupProjects + [mTests, mPackage];
    mHull := BuildHull(mInputs);
    Assert.IsTrue(FindUnit(mHull.Units, 'MainForm', mUnit));
    Assert.AreEqual(Ord(TSbomUnitOrigin.Project), Ord(mUnit.Origin));
    Assert.AreEqual('', mUnit.GroupProject);
  finally
    mFixture.Free;
  end;
end;

procedure TSbomHullTests.OnlyPackagesOfTheGroupAreComponents;
var
  mHull: TSbomHullResult;
  mFixture: TSbomFixture;
  mInputs: TSbomInputs;
  mIndex: Integer;
  mUnit: TSbomUnit;
begin
  mFixture := TSbomFixture.Create;
  try
    mInputs := mFixture.Inputs;
    mInputs.GroupProjects := Copy(mInputs.GroupProjects);
    for mIndex := 0 to High(mInputs.GroupProjects) do
    begin
      mInputs.GroupProjects[mIndex].MainSource := ChangeFileExt(mInputs.GroupProjects[mIndex].MainSource, '.dpr');
    end;
    mHull := BuildHull(mInputs);
    Assert.IsTrue(FindUnit(mHull.Units, 'Common.Util', mUnit));
    Assert.AreNotEqual(Ord(TSbomUnitOrigin.GroupProject), Ord(mUnit.Origin));
  finally
    mFixture.Free;
  end;
end;

procedure TSbomGroupsTests.InterBaseRestAndBde;
begin
  Assert.AreEqual('Delphi IBX', TSbomGroups.OfPackage('ibxpress'));
  Assert.AreEqual('Delphi IBX', TSbomGroups.OfPackage('ibxbindings'));
  Assert.AreEqual('Delphi REST', TSbomGroups.OfPackage('RESTComponents'));
  Assert.AreEqual('Delphi REST', TSbomGroups.OfPackage('RESTBackendComponents'));
  Assert.AreEqual('Delphi BDE', TSbomGroups.OfPackage('bdertl'));
  Assert.AreEqual('Delphi IBX', TSbomGroups.OfInstallPath('source\data\ibx\Foo.pas'));
  Assert.AreEqual('Delphi REST', TSbomGroups.OfInstallPath('source\data\rest\Foo.pas'));
  Assert.AreEqual('Delphi BDE', TSbomGroups.OfInstallPath('source\data\bde\Foo.pas'));
  Assert.AreEqual('Delphi Data', TSbomGroups.OfInstallPath('source\data\Foo.pas'));
end;

procedure TSbomBuilderTests.RefsAreUniqueDespiteNumberInTheName;
var
  mInputs: TSbomInputs;
  mUnits: TArray<TSbomUnit>;
  mComponent: TSbomComponent;
  mFolder, mRefs: string;
begin
  mInputs := Default(TSbomInputs);
  mInputs.Files := TFakeSbomFiles.Create;
  mUnits := nil;
  for mFolder in TArray<string>.Create('C:\A\Foo', 'C:\B\Foo', 'C:\C\Foo 2', 'C:\D\Foo') do
  begin
    SetLength(mUnits, Length(mUnits) + 1);
    mUnits[High(mUnits)] := Default(TSbomUnit);
    mUnits[High(mUnits)].Name := 'Foo' + IntToStr(Length(mUnits));
    mUnits[High(mUnits)].Origin := TSbomUnitOrigin.Library_;
    mUnits[High(mUnits)].Root := mFolder;
  end;
  mRefs := '';
  for mComponent in TSbomComponents.FromUnits(mUnits, mInputs, nil) do
  begin
    if mComponent.Kind = TSbomComponentKind.Library_ then
    begin
      mRefs := mRefs + mComponent.Folder + '=' + mComponent.Ref + ';';
    end;
  end;
  Assert.AreEqual('C:\A\Foo=lib-foo;C:\B\Foo=lib-foo-2;C:\D\Foo=lib-foo-3;C:\C\Foo 2=lib-foo-2-2;', mRefs);
end;

procedure TSbomBuilderTests.RenamedInstallationGroupKeepsItsDependents;
var
  mDocument: TSbomDocument;
  mFixture: TSbomFixture;
  mCore, mVcl: TSbomComponent;
begin
  mFixture := TSbomFixture.Create;
  try
    mFixture.Inputs.Settings := [ComponentEntry('Delphi VCL', 'Visuelle Komponenten', '', '')];
    mDocument := TSbom.Build(mFixture.Inputs);
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.GroupPackage, 'Core', mCore));
    Assert.IsTrue(FindComponent(mDocument, TSbomComponentKind.Installation, 'Visuelle Komponenten', mVcl));
    Assert.IsTrue(string.Join('|', mCore.DependsOn).Contains(mVcl.Ref), string.Join('|', mCore.DependsOn));
  finally
    mFixture.Free;
  end;
end;

/// <summary>Name und Version des aufgenommenen Packages vcl mit der Delphi-Version ABdsVersion; neben der exe liegen
/// vcl280.bpl, vcl290.bpl und vcl370.bpl.</summary>
function UsedVclPackage(const ABdsVersion: string): string;
var
  mFixture: TSbomFixture;
  mComponent: TSbomComponent;
  mVersion: Word;
begin
  Result := '';
  mFixture := TSbomFixture.Create;
  try
    mFixture.Inputs.BdsVersion := ABdsVersion;
    mFixture.Inputs.Project.Properties := mFixture.Inputs.Project.Properties +
      [TPair<string, string>.Create('UsePackages', 'true'), TPair<string, string>.Create('DCC_UsePackage', 'vcl')];
    for mVersion in TArray<Word>.Create(28, 29, 37) do
    begin
      mFixture.Files.AddBytes(Format('%s\vcl%d0.bpl', [TSbomFixture.cExeFolder, mVersion]),
        TTestPeFile.WithVersion(mVersion, 0, 0, 0, 'Embarcadero', 'VCL', ''), TSbomFixture.cStamp);
    end;
    for mComponent in TSbom.Build(mFixture.Inputs).Components do
    begin
      if mComponent.Kind = TSbomComponentKind.RuntimePackage then
      begin
        Result := Result + mComponent.Name + ' ' + mComponent.Version;
      end;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TSbomBuilderTests.RuntimePackageOfTheUsedDelphiVersion;
begin
  Assert.AreEqual('vcl290.bpl 29.0.0.0', UsedVclPackage('23.0'), 'Delphi 12');
  Assert.AreEqual('vcl370.bpl 37.0.0.0', UsedVclPackage('37.0'), 'Delphi 13');
  Assert.AreEqual('vcl280.bpl 28.0.0.0', UsedVclPackage(''), 'unbekannt: der erste nach Namen');
end;

end.
