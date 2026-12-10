unit Atlas.Common.Projects.ConditionalSymbols.Tests;

// Bedingte Symbole eines Projekts (#572): Symbole der Projektoptionen in allen Konfigurationen und Plattformen, was
// in einer Datei bekannt ist, Vorschlag bei einem Tippfehler und die Übersicht über das Projekt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectConditionalsTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SymbolsOfAllConfigurationsAndPlatforms;
    [Test]
    procedure SymbolOnlyInReleaseIsKnown;
    [Test]
    procedure ChangedTextReadsAgain;
    [Test]
    procedure KnownCoversAllSources;
    [Test]
    procedure SuggestionFindsTypos;
    [Test]
    procedure OverviewCountsQueriesAndDefinitions;
    [Test]
    procedure OverviewMarksUnusedSymbols;
    [Test]
    procedure MissingIncludeMakesTheOverviewUncertain;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.ConditionalScanner,
  Atlas.Common.Projects.ConditionalSymbols,
  Atlas.Tests.ConditionalProject;

const
  cFile = 'C:\Work\App\App.dproj';

  // Aufbau wie von RAD Studio geschrieben, mit Debug und Release für Win32.
  cProject =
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
    '  <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '    <DCC_Define>APP;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '    <DCC_Define>DEBUG;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#13#10 +
    '    <DCC_Define>RELEASE;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_2_Win32)''!=''''">'#13#10 +
    '    <DCC_Define>ONLY_R32;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_1</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_2</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '  <ProjectExtensions><BorlandProject><Platforms>'#13#10 +
    '    <Platform value="Win32">True</Platform>'#13#10 +
    '  </Platforms></BorlandProject></ProjectExtensions>'#13#10 +
    '</Project>';

function Symbol(const ASymbols: TProjectSymbols; const AName: string): TProjectSymbol;
var
  mSymbol: TProjectSymbol;
begin
  for mSymbol in ASymbols.Symbols do
  begin
    if mSymbol.Name = AName then
    begin
      Exit(mSymbol);
    end;
  end;
  Result := Default(TProjectSymbol);
  Assert.Fail('Symbol fehlt: ' + AName);
end;

function FileOf(const AName, AText: string; const AInclude: string = ''): TConditionalFile;
begin
  Result.FileName := AName;
  Result.Scan := TConditionalScanner.Scan(AText, AName, nil);
  if AInclude <> '' then
  begin
    Result.Scan.Missing := [AInclude];
  end;
end;

{ TProjectConditionalsTests }

procedure TProjectConditionalsTests.TearDown;
begin
  TProjectConditionals.Forget;
end;

procedure TProjectConditionalsTests.SymbolsOfAllConfigurationsAndPlatforms;
var
  mSymbols: TProjectSymbols;
begin
  mSymbols := TProjectConditionals.Read(cFile, cProject);
  Assert.AreEqual(3, Integer(Length(mSymbols.Columns)), 'Basis, Debug, Release');
  Assert.AreEqual(4, Integer(Length(mSymbols.Symbols)));
  Assert.AreEqual(3, Integer(Length(Symbol(mSymbols, 'APP').Columns)), 'in der Basis und damit überall');
  Assert.AreEqual(1, Integer(Length(Symbol(mSymbols, 'DEBUG').Columns)));
  Assert.AreEqual('Debug, Win32', Symbol(mSymbols, 'DEBUG').Columns[0]);
  Assert.AreEqual('Release, Win32', Symbol(mSymbols, 'RELEASE').Columns[0]);
  mSymbols := Default(TProjectSymbols);
end;

procedure TProjectConditionalsTests.SymbolOnlyInReleaseIsKnown;
var
  mKnown: TConditionalKnown;
begin
  mKnown := TConditionalKnown.Create(TProjectConditionals.Read(cFile, cProject), Default(TConditionalScan), nil);
  try
    Assert.IsTrue(mKnown.IsKnown('release'), 'gesetzt nur in Release, gilt auch beim Prüfen von Debug');
    Assert.IsTrue(mKnown.IsKnown('ONLY_R32'));
  finally
    mKnown.Free;
  end;
end;

procedure TProjectConditionalsTests.ChangedTextReadsAgain;
var
  mSymbols: TProjectSymbols;
begin
  Assert.AreEqual(4, Integer(Length(TProjectConditionals.Read(cFile, cProject).Symbols)));
  Assert.AreEqual(4, Integer(Length(TProjectConditionals.Read(cFile, cProject).Symbols)), 'aus dem Speicher');
  mSymbols := TProjectConditionals.Read(cFile, StringReplace(cProject, 'RELEASE;', 'PRODUKTION;', []));
  Assert.AreEqual(4, Integer(Length(mSymbols.Symbols)));
  Assert.AreEqual(1, Integer(Length(Symbol(mSymbols, 'PRODUKTION').Columns)));
  mSymbols := Default(TProjectSymbols);
end;

procedure TProjectConditionalsTests.KnownCoversAllSources;
var
  mKnown: TConditionalKnown;
begin
  mKnown := TConditionalKnown.Create(TProjectConditionals.Read(cFile, cProject),
    TConditionalScanner.Scan('{$DEFINE LOKAL}', '', nil), ['CI_BUILD']);
  try
    Assert.IsTrue(mKnown.IsKnown('Debug'), 'Projektoptionen');
    Assert.IsTrue(mKnown.IsKnown('LOKAL'), '{$DEFINE} der Datei');
    Assert.IsTrue(mKnown.IsKnown('ci_build'), 'conditionals.external');
    Assert.IsTrue(mKnown.IsKnown('MSWINDOWS'), 'Compiler');
    Assert.IsTrue(mKnown.IsKnown('VER370'), 'Version');
    Assert.IsTrue(mKnown.IsKnown('LINUX64'), 'andere Plattform');
    Assert.IsFalse(mKnown.IsKnown('DEBGU'));
  finally
    mKnown.Free;
  end;
end;

procedure TProjectConditionalsTests.SuggestionFindsTypos;
var
  mKnown: TConditionalKnown;
begin
  mKnown := TConditionalKnown.Create(TProjectConditionals.Read(cFile, cProject), Default(TConditionalScan), nil);
  try
    Assert.AreEqual('DEBUG', mKnown.Suggestion('DEBGU'));
    Assert.AreEqual('MSWINDOWS', mKnown.Suggestion('mswindws'));
    Assert.AreEqual('', mKnown.Suggestion('XYZZY'));
  finally
    mKnown.Free;
  end;
end;

procedure TProjectConditionalsTests.OverviewCountsQueriesAndDefinitions;
var
  mOverview: TConditionalOverview;
begin
  mOverview := TConditionalOverviews.Build(TProjectConditionals.Read(cFile, cProject),
    [FileOf('A.pas', '{$IFDEF DEBUG}{$IFDEF DEBGU}{$DEFINE LOKAL}{$IFDEF LOKAL}'),
     FileOf('B.pas', '{$IFDEF LOKAL}{$IFDEF MSWINDOWS}')], nil);
  Assert.AreEqual(2, mOverview.Files);
  Assert.IsFalse(mOverview.Uncertain);
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'DEBUG').Queries)));
  Assert.AreEqual(0, Integer(Length(TConditionalProject.Entry(mOverview, 'DEBUG').Unknown)));
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'DEBUG').Columns)));
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'DEBGU').Unknown)));
  Assert.AreEqual(2, Integer(Length(TConditionalProject.Entry(mOverview, 'LOKAL').Queries)));
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'LOKAL').Definitions)));
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'LOKAL').Unknown)), 'in B.pas nicht definiert');
  Assert.AreEqual('B.pas', TConditionalProject.Entry(mOverview, 'LOKAL').Unknown[0].FileName);
  Assert.IsTrue(TConditionalProject.Entry(mOverview, 'MSWINDOWS').Compiler);
  Assert.AreEqual('A.pas', TConditionalProject.Entry(mOverview, 'DEBUG').Queries[0].FileName);
  Assert.AreEqual('APP', mOverview.Entries[0].Name, 'nach Namen sortiert');
end;

procedure TProjectConditionalsTests.OverviewMarksUnusedSymbols;
var
  mOverview: TConditionalOverview;
begin
  mOverview := TConditionalOverviews.Build(TProjectConditionals.Read(cFile, cProject),
    [FileOf('A.pas', '{$DEFINE NIE}{$IFDEF DEBUG}')], ['CI_BUILD']);
  Assert.IsTrue(TConditionalProject.Entry(mOverview, 'APP').Unused, 'in den Projektoptionen, nie abgefragt');
  Assert.IsTrue(TConditionalProject.Entry(mOverview, 'NIE').Unused, '{$DEFINE}, nie abgefragt');
  Assert.IsFalse(TConditionalProject.Entry(mOverview, 'DEBUG').Unused);
  Assert.IsFalse(TConditionalProject.Entry(mOverview, 'CI_BUILD').Unused, 'von außen gesetzt: nie ungenutzt');
  Assert.IsTrue(TConditionalProject.Entry(mOverview, 'CI_BUILD').External);
end;

procedure TProjectConditionalsTests.MissingIncludeMakesTheOverviewUncertain;
var
  mOverview: TConditionalOverview;
begin
  mOverview := TConditionalOverviews.Build(TProjectConditionals.Read(cFile, cProject),
    [FileOf('A.pas', '{$IFDEF FREMD}', 'jedi.inc')], nil);
  Assert.IsTrue(mOverview.Uncertain);
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'FREMD').Queries)));
  Assert.AreEqual(0, Integer(Length(TConditionalProject.Entry(mOverview, 'FREMD').Unknown)), 'was jedi.inc setzt, ist unbekannt');
end;

end.
