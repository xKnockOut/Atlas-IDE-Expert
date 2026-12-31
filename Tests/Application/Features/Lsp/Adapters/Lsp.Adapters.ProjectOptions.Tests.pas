unit Lsp.Adapters.ProjectOptions.Tests;

// Befehl atlas.server.projectOptions (#525): JSON der Optionstabelle, Vergleich zweier Projekte, Fehler bei fehlender
// Datei und ohne Projekt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspProjectOptionsTests = class
  public
    [Test]
    procedure AnswersColumnsAndRows;
    [Test]
    procedure WithBaseAddsTheBaseColumn;
    [Test]
    procedure TwoProjectsGiveEightColumns;
    [Test]
    procedure MissingFileIsInvalidParams;
    [Test]
    procedure NoProjectIsInvalidParams;
    [Test]
    procedure InvalidXmlIsInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Adapters.ProjectOptions;

const
  cProject =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup>'#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#10 +
    '  </PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''"><Base>true</Base></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#10 +
    '    <Cfg_1>true</Cfg_1><Base>true</Base></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#10 +
    '    <Cfg_2>true</Cfg_2><Base>true</Base></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Base)''!=''''"><DCC_Define>APP;$(DCC_Define)</DCC_Define></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Cfg_2)''!=''''"><DCC_Define>RELEASE;$(DCC_Define)</DCC_Define></PropertyGroup>'#10 +
    '  <ItemGroup>'#10 +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_1</Key></BuildConfiguration>'#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_2</Key></BuildConfiguration>'#10 +
    '  </ItemGroup>'#10 +
    '  <ProjectExtensions><BorlandProject><Platforms>'#10 +
    '    <Platform value="Win32">True</Platform><Platform value="Win64">True</Platform>'#10 +
    '  </Platforms></BorlandProject></ProjectExtensions>'#10 +
    '</Project>';

function Reader(const AFileName: string; out AText: string): Boolean;
begin
  AText := cProject;
  if SameText(AFileName, 'C:\P\Broken.dproj') then
  begin
    AText := '<Project><PropertyGroup></Project>';
  end;
  Result := not SameText(AFileName, 'C:\P\Missing.dproj');
end;

function Run(const AArguments: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := TLspProjectOptions.Run(mArguments, Reader);
  finally
    mArguments.Free;
  end;
end;

function RowNamed(const AAnswer: TJSONObject; const AName: string): TJSONObject;
var
  mRow: TJSONValue;
begin
  for mRow in (AAnswer.GetValue('rows') as TJSONArray) do
  begin
    if SameText(((mRow as TJSONObject).GetValue('name') as TJSONString).Value, AName) then
    begin
      Exit(mRow as TJSONObject);
    end;
  end;
  Result := nil;
  Assert.Fail('Zeile fehlt: ' + AName);
end;

{ TLspProjectOptionsTests }

procedure TLspProjectOptionsTests.AnswersColumnsAndRows;
var
  mAnswer: TJSONObject;
  mRow, mCell: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"]}]');
  try
    Assert.AreEqual(4, (mAnswer.GetValue('columns') as TJSONArray).Count);
    mRow := RowNamed(mAnswer, 'DCC_Define');
    Assert.AreEqual('defines', (mRow.GetValue('group') as TJSONString).Value);
    Assert.IsTrue((mRow.GetValue('list') as TJSONBool).AsBoolean);
    Assert.IsTrue((mRow.GetValue('differs') as TJSONBool).AsBoolean);
    // Spalte 2: Release, Win32.
    mCell := (mRow.GetValue('cells') as TJSONArray).Items[2] as TJSONObject;
    Assert.AreEqual('RELEASE;APP', (mCell.GetValue('value') as TJSONString).Value);
    Assert.AreEqual('Konfiguration Release', (mCell.GetValue('origin') as TJSONString).Value);
    Assert.AreEqual('RELEASE', ((mCell.GetValue('onlyHere') as TJSONArray).Items[0] as TJSONString).Value);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionsTests.WithBaseAddsTheBaseColumn;
var
  mAnswer: TJSONObject;
  mColumn: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"], "withBase": true}]');
  try
    Assert.AreEqual(5, (mAnswer.GetValue('columns') as TJSONArray).Count);
    mColumn := (mAnswer.GetValue('columns') as TJSONArray).Items[0] as TJSONObject;
    Assert.IsTrue((mColumn.GetValue('base') as TJSONBool).AsBoolean);
    Assert.AreEqual('Basis', (mColumn.GetValue('caption') as TJSONString).Value);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionsTests.TwoProjectsGiveEightColumns;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj", "C:\\P\\Other.dproj"]}]');
  try
    Assert.AreEqual(8, (mAnswer.GetValue('columns') as TJSONArray).Count);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionsTests.MissingFileIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('[{"projects": ["C:\\P\\Missing.dproj"]}]').Free;
    end, EJsonRpcError);
end;

procedure TLspProjectOptionsTests.NoProjectIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('[{}]').Free;
    end, EJsonRpcError);
end;

procedure TLspProjectOptionsTests.InvalidXmlIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('[{"projects": ["C:\\P\\Broken.dproj"]}]').Free;
    end, EJsonRpcError);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspProjectOptionsTests);

end.
