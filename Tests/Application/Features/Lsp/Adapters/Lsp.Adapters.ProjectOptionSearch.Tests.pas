unit Lsp.Adapters.ProjectOptionSearch.Tests;

// Befehl atlas.server.projectOptionSearch (#792): Treffer mit Seite und Werten je Konfiguration und Plattform,
// Compilerschalter, Version der Installation, Begrenzung der Trefferzahl und Fehler ohne Projekt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspProjectOptionSearchTests = class
  private
    FLanguage: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>„range“ findet die Bereichsprüfung mit den Werten für Debug und Release.</summary>
    [Test]
    procedure RangeFindsRangeCheckingWithValuesPerColumn;
    [Test]
    procedure SwitchQFindsOverflowChecking;
    [Test]
    procedure HitNamesThePageInBothLanguages;
    [Test]
    procedure VersionComesFromTheProjectVersion;
    [Test]
    procedure ArgumentOverridesTheVersion;
    [Test]
    procedure LimitCutsTheHitsButKeepsTheTotal;
    [Test]
    procedure UnknownOptionHasNoPage;
    [Test]
    procedure NoProjectIsInvalidParams;
    [Test]
    procedure MissingFileIsInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Lsp.Adapters.ProjectOptionSearch;

const
  cProject =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup>'#10 +
    '    <ProjectVersion>20.1</ProjectVersion>'#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#10 +
    '  </PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''"><Base>true</Base></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#10 +
    '    <Cfg_1>true</Cfg_1><Base>true</Base></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#10 +
    '    <Cfg_2>true</Cfg_2><Base>true</Base></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Base)''!=''''">'#10 +
    '    <DCC_IntegerOverflowCheck>true</DCC_IntegerOverflowCheck><MeineEigeneOption>Wunderbar</MeineEigeneOption>'#10 +
    '  </PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Cfg_1)''!=''''"><DCC_RangeChecking>true</DCC_RangeChecking></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Cfg_2)''!=''''"><DCC_RangeChecking>false</DCC_RangeChecking></PropertyGroup>'#10 +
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
  Result := not SameText(AFileName, 'C:\P\Missing.dproj');
end;

function Run(const AArguments: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := TLspProjectOptionSearch.Run(mArguments, Reader);
  finally
    mArguments.Free;
  end;
end;

function Hits(const AAnswer: TJSONObject): TJSONArray;
begin
  Result := AAnswer.GetValue('hits') as TJSONArray;
end;

function TextOf(const AObject: TJSONObject; const AName: string): string;
begin
  Result := TJsonRead.Text(AObject, AName);
end;

function Item(const AArray: TJSONArray; AIndex: Integer): TJSONObject;
begin
  Result := AArray.Items[AIndex] as TJSONObject;
end;

{ TLspProjectOptionSearchTests }

procedure TLspProjectOptionSearchTests.Setup;
begin
  FLanguage := Ord(TAtlasLocale.Language);
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TLspProjectOptionSearchTests.TearDown;
begin
  TAtlasLocale.Use(TTextLanguage(FLanguage));
end;

procedure TLspProjectOptionSearchTests.RangeFindsRangeCheckingWithValuesPerColumn;
var
  mAnswer: TJSONObject;
  mHit, mCells: TJSONObject;
  mCellList: TJSONArray;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"], "query": "range"}]');
  try
    Assert.AreEqual(4, (mAnswer.GetValue('columns') as TJSONArray).Count);
    mHit := Item(Hits(mAnswer), 0);
    Assert.AreEqual('DCC_RangeChecking', TextOf(mHit, 'name'));
    Assert.AreEqual('Bereichsprüfung', TextOf(mHit, 'display'));
    Assert.AreEqual('Range checking', TextOf(mHit, 'otherDisplay'));
    Assert.AreEqual('flag', TextOf(mHit, 'kind'));
    Assert.AreEqual('$R', TextOf(mHit, 'switch'));
    Assert.AreEqual('$RANGECHECKS', TextOf(mHit, 'longSwitch'));
    Assert.IsTrue((mHit.GetValue('differs') as TJSONBool).AsBoolean);
    mCellList := mHit.GetValue('cells') as TJSONArray;
    Assert.AreEqual(4, Integer(mCellList.Count));
    // Spalten: Debug Win32, Debug Win64, Release Win32, Release Win64.
    mCells := Item(mCellList, 0);
    Assert.AreEqual('true', TextOf(mCells, 'value'));
    Assert.AreEqual('false', TextOf(Item(mCellList, 2), 'value'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionSearchTests.SwitchQFindsOverflowChecking;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"], "query": "$Q"}]');
  try
    Assert.AreEqual(1, Hits(mAnswer).Count);
    Assert.AreEqual('DCC_IntegerOverflowCheck', TextOf(Item(Hits(mAnswer), 0), 'name'));
    Assert.AreEqual('switch', TextOf(Item(Hits(mAnswer), 0), 'match'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionSearchTests.HitNamesThePageInBothLanguages;
var
  mAnswer: TJSONObject;
  mHit: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"], "query": "range"}]');
  try
    mHit := Item(Hits(mAnswer), 0);
    Assert.AreEqual('Erstellen › Delphi-Compiler › Kompilieren', TextOf(mHit, 'page'));
    Assert.AreEqual('Kompilieren', ((mHit.GetValue('pageLeaf') as TJSONArray).Items[0] as TJSONString).Value);
    Assert.AreEqual('Compiling', ((mHit.GetValue('pageLeaf') as TJSONArray).Items[1] as TJSONString).Value);
    Assert.AreEqual('Delphi-Compiler', ((mHit.GetValue('pageGroup') as TJSONArray).Items[0] as TJSONString).Value);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionSearchTests.VersionComesFromTheProjectVersion;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"], "query": "range"}]');
  try
    Assert.AreEqual('23.0', TextOf(mAnswer, 'bds'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionSearchTests.ArgumentOverridesTheVersion;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"], "query": "dpi awareness", "bds": "19.0"}]');
  try
    Assert.AreEqual('19.0', TextOf(mAnswer, 'bds'));
    // Die Option gibt es erst ab Delphi 10.4 und das Projekt setzt sie nicht.
    Assert.AreEqual(0, Hits(mAnswer).Count);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionSearchTests.LimitCutsTheHitsButKeepsTheTotal;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"], "query": "check", "limit": 1}]');
  try
    Assert.AreEqual(1, Hits(mAnswer).Count);
    Assert.IsTrue((mAnswer.GetValue('total') as TJSONNumber).AsInt > 1);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionSearchTests.UnknownOptionHasNoPage;
var
  mAnswer: TJSONObject;
  mHit: TJSONObject;
begin
  mAnswer := Run('[{"projects": ["C:\\P\\App.dproj"], "query": "wunderbar"}]');
  try
    Assert.AreEqual(1, Hits(mAnswer).Count);
    mHit := Item(Hits(mAnswer), 0);
    Assert.AreEqual('MeineEigeneOption', TextOf(mHit, 'name'));
    Assert.IsFalse((mHit.GetValue('known') as TJSONBool).AsBoolean);
    Assert.AreEqual('', TextOf(mHit, 'page'));
    Assert.AreEqual('MeineEigeneOption', TextOf(mHit, 'display'));
    Assert.AreEqual('value', TextOf(mHit, 'match'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectOptionSearchTests.NoProjectIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('[{"query": "range"}]').Free;
    end, EJsonRpcError);
end;

procedure TLspProjectOptionSearchTests.MissingFileIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('[{"projects": ["C:\\P\\Missing.dproj"], "query": "range"}]').Free;
    end, EJsonRpcError);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspProjectOptionSearchTests);

end.
