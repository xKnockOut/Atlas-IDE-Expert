unit Atlas.Common.Projects.Options.Tests;

// Tests der Optionstabelle (#525): Optionen einer .dproj nebeneinander für alle Konfigurationen und Plattformen,
// Abweichungen, Herkunft, Listen mit Einträgen nur in einer Spalte und der Vergleich zweier Projekte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectOptionsTests = class
  public
    /// <summary>Debug/Release mit Win32/Win64 ergibt vier Spalten.</summary>
    [Test]
    procedure FourColumnsForTwoConfigurationsAndTwoPlatforms;
    /// <summary>Mit Basis kommt eine fünfte Spalte ohne Konfiguration und Plattform dazu.</summary>
    [Test]
    procedure BaseColumnComesFirst;
    /// <summary>Eine nur in Release gesetzte Definition ist in den Release-Spalten markiert.</summary>
    [Test]
    procedure DefineOnlyInReleaseIsMarked;
    [Test]
    procedure EqualOptionDoesNotDiffer;
    [Test]
    procedure RangeCheckingDiffersBetweenConfigurations;
    /// <summary>Herkunft der Zelle: Projekt, Konfiguration, Plattform.</summary>
    [Test]
    procedure CellsKnowTheirOrigin;
    /// <summary>Makros der Installation ($(BDS)) bleiben im Wert stehen.</summary>
    [Test]
    procedure KeepsMacrosOfTheInstallation;
    [Test]
    procedure DeviationsListsOnlyDifferingRows;
    [Test]
    procedure RowsFollowGroupsThenNames;
    [Test]
    procedure TwoProjectsShareOneTable;
    [Test]
    procedure ProjectWithoutTargetsHasOneColumn;
    [Test]
    procedure GroupOfKnownOptions;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Options;

const
  cFile = 'C:\Work\App\App.dproj';

  // Aufbau wie von RAD Studio geschrieben: Base, Plattformen, Konfigurationen, dann die Optionen je Ebene.
  cHead =
    '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10 +
    '    <MainSource>App.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="(''$(Platform)''==''Win32'' and ''$(Base)''==''true'') or ''$(Base_Win32)''!=''''">'#13#10 +
    '    <Base_Win32>true</Base_Win32>'#13#10 +
    '    <CfgParent>Base</CfgParent>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="(''$(Platform)''==''Win64'' and ''$(Base)''==''true'') or ''$(Base_Win64)''!=''''">'#13#10 +
    '    <Base_Win64>true</Base_Win64>'#13#10 +
    '    <CfgParent>Base</CfgParent>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#13#10 +
    '    <Cfg_1>true</Cfg_1>'#13#10 +
    '    <CfgParent>Base</CfgParent>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="(''$(Platform)''==''Win32'' and ''$(Cfg_1)''==''true'') or ''$(Cfg_1_Win32)''!=''''">'#13#10 +
    '    <Cfg_1_Win32>true</Cfg_1_Win32>'#13#10 +
    '    <CfgParent>Cfg_1</CfgParent>'#13#10 +
    '    <Cfg_1>true</Cfg_1>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="(''$(Platform)''==''Win64'' and ''$(Cfg_1)''==''true'') or ''$(Cfg_1_Win64)''!=''''">'#13#10 +
    '    <Cfg_1_Win64>true</Cfg_1_Win64>'#13#10 +
    '    <CfgParent>Cfg_1</CfgParent>'#13#10 +
    '    <Cfg_1>true</Cfg_1>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#13#10 +
    '    <Cfg_2>true</Cfg_2>'#13#10 +
    '    <CfgParent>Base</CfgParent>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="(''$(Platform)''==''Win32'' and ''$(Cfg_2)''==''true'') or ''$(Cfg_2_Win32)''!=''''">'#13#10 +
    '    <Cfg_2_Win32>true</Cfg_2_Win32>'#13#10 +
    '    <CfgParent>Cfg_2</CfgParent>'#13#10 +
    '    <Cfg_2>true</Cfg_2>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="(''$(Platform)''==''Win64'' and ''$(Cfg_2)''==''true'') or ''$(Cfg_2_Win64)''!=''''">'#13#10 +
    '    <Cfg_2_Win64>true</Cfg_2_Win64>'#13#10 +
    '    <CfgParent>Cfg_2</CfgParent>'#13#10 +
    '    <Cfg_2>true</Cfg_2>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10;

  cOptions =
    '  <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '    <DCC_Define>APP;$(DCC_Define)</DCC_Define>'#13#10 +
    '    <DCC_UnitSearchPath>Source;$(BDS)\source\rtl;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#13#10 +
    '    <DCC_Namespace>System;Winapi;$(DCC_Namespace)</DCC_Namespace>'#13#10 +
    '    <DCC_ExeOutput>.\bin\$(Platform)\$(Config)</DCC_ExeOutput>'#13#10 +
    '    <VerInfo_MajorVer>1</VerInfo_MajorVer>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Base_Win64)''!=''''">'#13#10 +
    '    <DCC_Namespace>Vcl;$(DCC_Namespace)</DCC_Namespace>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '    <DCC_Define>DEBUG;$(DCC_Define)</DCC_Define>'#13#10 +
    '    <DCC_RangeChecking>true</DCC_RangeChecking>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#13#10 +
    '    <DCC_Define>RELEASE;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_2_Win32)''!=''''">'#13#10 +
    '    <VerInfo_MajorVer>2</VerInfo_MajorVer>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_1</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_2</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '  <ProjectExtensions><BorlandProject><Platforms>'#13#10 +
    '    <Platform value="Win32">True</Platform>'#13#10 +
    '    <Platform value="Win64">True</Platform>'#13#10 +
    '  </Platforms></BorlandProject></ProjectExtensions>'#13#10 +
    '</Project>';

function Sample: string;
begin
  Result := cHead + cOptions;
end;

function Table(const AText: string; AWithBase: Boolean): TProjectOptionsTable;
begin
  Result := TProjectOptions.Table(TProjectOptions.ReadAll(cFile, AText, AWithBase));
end;

function RowOf(const ATable: TProjectOptionsTable; const AName: string): TProjectOptionRow;
var
  mRow: TProjectOptionRow;
begin
  for mRow in ATable.Rows do
  begin
    if SameText(mRow.Name, AName) then
    begin
      Exit(mRow);
    end;
  end;
  Result := Default(TProjectOptionRow);
  Assert.Fail('Zeile fehlt: ' + AName);
end;

function ColumnIndex(const ATable: TProjectOptionsTable; const AConfig, APlatform: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATable.Columns) do
  begin
    if SameText(ATable.Columns[mIndex].Config, AConfig) and SameText(ATable.Columns[mIndex].Platform, APlatform) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
  Assert.Fail('Spalte fehlt: ' + AConfig + ', ' + APlatform);
end;

{ TProjectOptionsTests }

procedure TProjectOptionsTests.FourColumnsForTwoConfigurationsAndTwoPlatforms;
var
  mTable: TProjectOptionsTable;
begin
  mTable := Table(Sample, False);
  Assert.AreEqual(4, Integer(Length(mTable.Columns)));
  Assert.AreEqual('Debug, Win32', mTable.Columns[0].Caption);
  Assert.AreEqual('Debug, Win64', mTable.Columns[1].Caption);
  Assert.AreEqual('Release, Win32', mTable.Columns[2].Caption);
  Assert.AreEqual('Release, Win64', mTable.Columns[3].Caption);
  Assert.AreEqual('App.dproj', mTable.Columns[0].Project);
end;

procedure TProjectOptionsTests.BaseColumnComesFirst;
var
  mTable: TProjectOptionsTable;
  mRow: TProjectOptionRow;
begin
  mTable := Table(Sample, True);
  Assert.AreEqual(5, Integer(Length(mTable.Columns)));
  Assert.IsTrue(mTable.Columns[0].IsBase);
  Assert.IsFalse(mTable.Columns[1].IsBase);
  // Basis kennt weder die Definition der Konfiguration noch die der Plattform.
  mRow := RowOf(mTable, 'DCC_Define');
  Assert.AreEqual('APP', mRow.Cells[0].Value);
  mRow := RowOf(mTable, 'DCC_Namespace');
  Assert.AreEqual('System;Winapi', mRow.Cells[0].Value);
end;

procedure TProjectOptionsTests.DefineOnlyInReleaseIsMarked;
var
  mTable: TProjectOptionsTable;
  mRow: TProjectOptionRow;
  mDebug, mRelease: Integer;
begin
  mTable := Table(Sample, False);
  mRow := RowOf(mTable, 'DCC_Define');
  mDebug := ColumnIndex(mTable, 'Debug', 'Win32');
  mRelease := ColumnIndex(mTable, 'Release', 'Win64');
  Assert.IsTrue(mRow.Differs);
  Assert.AreEqual('RELEASE;APP', mRow.Cells[mRelease].Value);
  Assert.AreEqual('RELEASE', string.Join(',', mRow.Cells[mRelease].OnlyHere));
  Assert.AreEqual('DEBUG', string.Join(',', mRow.Cells[mDebug].OnlyHere));
  // APP steht überall und ist nicht markiert.
  Assert.AreEqual(1, Integer(Length(mRow.Cells[mDebug].OnlyHere)));
end;

procedure TProjectOptionsTests.EqualOptionDoesNotDiffer;
var
  mRow: TProjectOptionRow;
begin
  mRow := RowOf(Table(Sample, False), 'DCC_UnitSearchPath');
  Assert.IsFalse(mRow.Differs);
  Assert.IsFalse(mRow.Cells[0].Differs);
end;

procedure TProjectOptionsTests.RangeCheckingDiffersBetweenConfigurations;
var
  mTable: TProjectOptionsTable;
  mRow: TProjectOptionRow;
begin
  mTable := Table(Sample, False);
  mRow := RowOf(mTable, 'DCC_RangeChecking');
  Assert.IsTrue(mRow.Differs);
  Assert.IsTrue(mRow.Cells[ColumnIndex(mTable, 'Debug', 'Win64')].Present);
  Assert.AreEqual('true', mRow.Cells[ColumnIndex(mTable, 'Debug', 'Win64')].Value);
  Assert.IsFalse(mRow.Cells[ColumnIndex(mTable, 'Release', 'Win64')].Present);
  Assert.AreEqual('', mRow.Cells[ColumnIndex(mTable, 'Release', 'Win64')].Value);
end;

procedure TProjectOptionsTests.CellsKnowTheirOrigin;
var
  mTable: TProjectOptionsTable;
  mRow: TProjectOptionRow;
begin
  mTable := Table(Sample, False);
  mRow := RowOf(mTable, 'DCC_RangeChecking');
  Assert.AreEqual('Konfiguration Debug', mRow.Cells[ColumnIndex(mTable, 'Debug', 'Win32')].Origin);
  mRow := RowOf(mTable, 'VerInfo_MajorVer');
  Assert.AreEqual('Projekt', mRow.Cells[ColumnIndex(mTable, 'Debug', 'Win32')].Origin);
  Assert.AreEqual('Konfiguration Release, Plattform Win32', mRow.Cells[ColumnIndex(mTable, 'Release', 'Win32')].Origin);
  Assert.AreEqual('2', mRow.Cells[ColumnIndex(mTable, 'Release', 'Win32')].Value);
  Assert.AreEqual('1', mRow.Cells[ColumnIndex(mTable, 'Release', 'Win64')].Value);
end;

procedure TProjectOptionsTests.KeepsMacrosOfTheInstallation;
var
  mRow: TProjectOptionRow;
begin
  mRow := RowOf(Table(Sample, False), 'DCC_UnitSearchPath');
  Assert.AreEqual('Source;$(BDS)\source\rtl', mRow.Cells[0].Value);
  // $(Platform) und $(Config) setzt die Spalte ein.
  mRow := RowOf(Table(Sample, False), 'DCC_ExeOutput');
  Assert.AreEqual('.\bin\Win32\Debug', mRow.Cells[0].Value);
  Assert.AreEqual('.\bin\Win64\Release', mRow.Cells[3].Value);
end;

procedure TProjectOptionsTests.DeviationsListsOnlyDifferingRows;
var
  mTable: TProjectOptionsTable;
  mRow: TProjectOptionRow;
  mNames: string;
begin
  mTable := Table(Sample, False);
  mNames := '';
  for mRow in mTable.Deviations do
  begin
    mNames := mNames + mRow.Name + ' ';
  end;
  Assert.IsTrue(Pos('DCC_Define ', mNames) > 0);
  Assert.IsTrue(Pos('DCC_RangeChecking ', mNames) > 0);
  Assert.IsTrue(Pos('VerInfo_MajorVer ', mNames) > 0);
  Assert.IsTrue(Pos('DCC_ExeOutput ', mNames) > 0);
  Assert.IsFalse(Pos('DCC_UnitSearchPath ', mNames) > 0);
end;

procedure TProjectOptionsTests.RowsFollowGroupsThenNames;
var
  mTable: TProjectOptionsTable;
  mIndex: Integer;
begin
  mTable := Table(Sample, False);
  Assert.IsTrue(Length(mTable.Rows) > 3);
  for mIndex := 1 to High(mTable.Rows) do
  begin
    Assert.IsTrue((Ord(mTable.Rows[mIndex - 1].Group) < Ord(mTable.Rows[mIndex].Group)) or
      ((mTable.Rows[mIndex - 1].Group = mTable.Rows[mIndex].Group) and
      (CompareText(mTable.Rows[mIndex - 1].Name, mTable.Rows[mIndex].Name) < 0)), mTable.Rows[mIndex].Name);
  end;
  Assert.AreEqual(Ord(TProjectOptionGroup.Compiler), Ord(mTable.Rows[0].Group));
end;

procedure TProjectOptionsTests.TwoProjectsShareOneTable;
var
  mFirst, mSecond: TArray<TProjectInfo>;
  mTable: TProjectOptionsTable;
  mText: string;
  mRow: TProjectOptionRow;
begin
  mText := StringReplace(Sample, '<DCC_RangeChecking>true</DCC_RangeChecking>',
    '<DCC_RangeChecking>true</DCC_RangeChecking><DCC_Optimize>false</DCC_Optimize>', []);
  mFirst := TProjectOptions.ReadAll(cFile, Sample, False);
  mSecond := TProjectOptions.ReadAll('C:\Work\Other\Other.dproj', mText, False);
  mTable := TProjectOptions.Table(mFirst + mSecond);
  Assert.AreEqual(8, Integer(Length(mTable.Columns)));
  Assert.AreEqual('App.dproj', mTable.Columns[0].Project);
  Assert.AreEqual('Other.dproj', mTable.Columns[4].Project);
  // Nur das zweite Projekt kennt DCC_Optimize.
  mRow := RowOf(mTable, 'DCC_Optimize');
  Assert.IsTrue(mRow.Differs);
  Assert.IsFalse(mRow.Cells[0].Present);
  Assert.IsTrue(mRow.Cells[4].Present);
end;

procedure TProjectOptionsTests.ProjectWithoutTargetsHasOneColumn;
var
  mTable: TProjectOptionsTable;
begin
  mTable := Table('<Project><PropertyGroup><DCC_Define>X</DCC_Define></PropertyGroup></Project>', False);
  Assert.AreEqual(1, Integer(Length(mTable.Columns)));
  Assert.AreEqual('X', RowOf(mTable, 'DCC_Define').Cells[0].Value);
end;

procedure TProjectOptionsTests.GroupOfKnownOptions;
begin
  Assert.AreEqual(Ord(TProjectOptionGroup.Defines), Ord(TProjectOptions.GroupOf('DCC_Define')));
  Assert.AreEqual(Ord(TProjectOptionGroup.SearchPaths), Ord(TProjectOptions.GroupOf('DCC_UnitSearchPath')));
  Assert.AreEqual(Ord(TProjectOptionGroup.Output), Ord(TProjectOptions.GroupOf('DCC_ExeOutput')));
  Assert.AreEqual(Ord(TProjectOptionGroup.Linker), Ord(TProjectOptions.GroupOf('ILINK_MapFile')));
  Assert.AreEqual(Ord(TProjectOptionGroup.VersionInfo), Ord(TProjectOptions.GroupOf('VerInfo_Keys')));
  Assert.AreEqual(Ord(TProjectOptionGroup.Compiler), Ord(TProjectOptions.GroupOf('DCC_RangeChecking')));
  Assert.AreEqual(Ord(TProjectOptionGroup.Other), Ord(TProjectOptions.GroupOf('Icon_MainIcon')));
  Assert.IsTrue(TProjectOptions.IsList('dcc_define'));
  Assert.IsFalse(TProjectOptions.IsList('DCC_RangeChecking'));
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectOptionsTests);

end.
