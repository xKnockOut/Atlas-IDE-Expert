unit Atlas.Common.Index.UnitFrameworks.Tests;

// Tests für das Framework eines Projekts und die dazu passenden Units (#3503): VCL, FMX, beide, keins, Units
// anderer Plattformen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TIndexUnitFrameworksTests = class
  private
    FIndex: ISymbolIndex;
    procedure AddUnit(const AName, AUses: string; ALibrary: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure VclFromUses;
    [Test]
    procedure FmxFromUses;
    [Test]
    procedure BothOrNoneIsUnknown;
    [Test]
    procedure ProjectUnitsDecide;
    [Test]
    procedure LibraryUnitsDoNotDecide;
    [Test]
    procedure MixedProjectIsUnknown;
    [Test]
    procedure VclHidesFmxAndOtherPlatforms;
    [Test]
    procedure FmxHidesVcl;
  end;

implementation

uses
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.UnitFrameworks;

const
  cNames: array[TUnitFramework] of string = ('Unknown', 'Vcl', 'Fmx');

function NameOf(AFramework: TUnitFramework): string;
begin
  Result := cNames[AFramework];
end;

{ TIndexUnitFrameworksTests }

procedure TIndexUnitFrameworksTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
end;

procedure TIndexUnitFrameworksTests.TearDown;
begin
  FIndex := nil;
end;

procedure TIndexUnitFrameworksTests.AddUnit(const AName, AUses: string; ALibrary: Boolean);
var
  mUnit: TUnitIndex;
begin
  mUnit := TIndexExtractor.ExtractText('unit ' + AName + ';'#13#10'interface'#13#10'uses ' + AUses + ';'#13#10 +
    'implementation'#13#10'end.', 'C:\P\' + AName + '.pas', nil);
  mUnit.Library_ := ALibrary;
  FIndex.AddUnit(mUnit);
end;

procedure TIndexUnitFrameworksTests.VclFromUses;
begin
  Assert.AreEqual(NameOf(TUnitFramework.Vcl),
    NameOf(TUnitFrameworks.OfUses(TArray<string>.Create('System.Classes', 'Vcl.StdCtrls'))), 'Vcl.StdCtrls');
  Assert.AreEqual(NameOf(TUnitFramework.Vcl),
    NameOf(TUnitFrameworks.OfUses(TArray<string>.Create('Forms'))), 'Forms');
end;

procedure TIndexUnitFrameworksTests.FmxFromUses;
begin
  Assert.AreEqual(NameOf(TUnitFramework.Fmx),
    NameOf(TUnitFrameworks.OfUses(TArray<string>.Create('FMX.Forms'))));
end;

procedure TIndexUnitFrameworksTests.BothOrNoneIsUnknown;
begin
  Assert.AreEqual(NameOf(TUnitFramework.Unknown),
    NameOf(TUnitFrameworks.OfUses(TArray<string>.Create('FMX.Forms', 'Vcl.Graphics'))), 'beide');
  Assert.AreEqual(NameOf(TUnitFramework.Unknown),
    NameOf(TUnitFrameworks.OfUses(TArray<string>.Create('System.Classes'))), 'keins');
end;

procedure TIndexUnitFrameworksTests.ProjectUnitsDecide;
begin
  AddUnit('Formular', 'Vcl.Forms', False);
  Assert.AreEqual(NameOf(TUnitFramework.Vcl),
    NameOf(TUnitFrameworks.OfProject(TArray<string>.Create('System.Classes'), FIndex)));
end;

procedure TIndexUnitFrameworksTests.LibraryUnitsDoNotDecide;
begin
  AddUnit('FMX.Platform', 'FMX.Types', True);
  Assert.AreEqual(NameOf(TUnitFramework.Unknown),
    NameOf(TUnitFrameworks.OfProject(TArray<string>.Create('System.Classes'), FIndex)));
end;

procedure TIndexUnitFrameworksTests.MixedProjectIsUnknown;
begin
  AddUnit('Formular', 'Vcl.Forms', False);
  AddUnit('Mobil', 'FMX.Forms', False);
  Assert.AreEqual(NameOf(TUnitFramework.Unknown),
    NameOf(TUnitFrameworks.OfProject(nil, FIndex)), 'Projekt');
  Assert.AreEqual(NameOf(TUnitFramework.Fmx),
    NameOf(TUnitFrameworks.OfProject(TArray<string>.Create('FMX.Forms'), FIndex)),
    'eigene Unit zuerst');
end;

procedure TIndexUnitFrameworksTests.VclHidesFmxAndOtherPlatforms;
begin
  Assert.IsTrue(TUnitFrameworks.Fits('System.Classes', TUnitFramework.Vcl), 'RTL');
  Assert.IsTrue(TUnitFrameworks.Fits('System.Win.ComObj', TUnitFramework.Vcl), 'Windows');
  Assert.IsTrue(TUnitFrameworks.Fits('Vcl.Grids', TUnitFramework.Vcl), 'VCL');
  Assert.IsFalse(TUnitFrameworks.Fits('FMX.StdCtrls', TUnitFramework.Vcl), 'FMX');
  Assert.IsFalse(TUnitFrameworks.Fits('fmx.grid.ios', TUnitFramework.Vcl), 'FMX iOS');
  Assert.IsFalse(TUnitFrameworks.Fits('System.Android.Service', TUnitFramework.Vcl), 'Android');
  Assert.IsFalse(TUnitFrameworks.Fits('Macapi.AppKit', TUnitFramework.Vcl), 'macOS');
  Assert.IsFalse(TUnitFrameworks.Fits('Posix.Unistd', TUnitFramework.Vcl), 'Posix');
  Assert.IsTrue(TUnitFrameworks.Fits('FMX.StdCtrls', TUnitFramework.Unknown), 'unbekannt');
end;

procedure TIndexUnitFrameworksTests.FmxHidesVcl;
begin
  Assert.IsFalse(TUnitFrameworks.Fits('Vcl.Grids', TUnitFramework.Fmx), 'VCL');
  Assert.IsTrue(TUnitFrameworks.Fits('FMX.Grid.iOS', TUnitFramework.Fmx), 'FMX iOS');
  Assert.IsTrue(TUnitFrameworks.Fits('System.Classes', TUnitFramework.Fmx), 'RTL');
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexUnitFrameworksTests);

end.
