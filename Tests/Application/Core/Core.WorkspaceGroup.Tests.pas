unit Core.WorkspaceGroup.Tests;

// Projektgruppe ohne LSP-Client für MCP und Linter (#1112): Index, Projektkontext der Prüfregeln.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreWorkspaceGroupTests = class
  private
    FFolder: string;
    function Path(const AName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Load baut den Index des Projekts auf; RuleProject liefert Index, Anwendungsart und Projektname.
    /// Dateien außerhalb der Projekte gehören zum Hauptarbeitsbereich.</summary>
    [Test]
    procedure LoadIndexesProjectAndGivesRuleProject;
    /// <summary>Ohne Projektdatei gibt es nichts zu warten; RuleProject hat dann keine Anwendungsart.</summary>
    [Test]
    procedure WithoutProjectHasNoApplication;
    /// <summary>Liegt die Projektgruppe über dem Ordner des Projekts (--check App/App.dproj), stehen die Units
    /// der übrigen Projekte der Gruppe wie in der IDE im Index (#1895).</summary>
    [Test]
    procedure LoadIndexesEnclosingGroup;
    /// <summary>Geänderte Dateien (vor jedem MCP-Aufruf, bei --doc-serve): Eine Unit nur des anderen Projekts
    /// behält dessen Zweige, eine gemeinsame die des kleinsten Defines-Schlüssels.</summary>
    [Test]
    procedure ChangesKeepDefinesOfOwningProject;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Rules.Internals.Checker,
  Core.Bootstrap,
  Core.Workspace.Listings,
  Core.WorkspaceGroup,
  Atlas.Tests.TempFolder,
  Shell.Composition.Platform,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Projects.Contract.Group;

const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '    <DCC_ConsoleTarget>true</DCC_ConsoleTarget>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Kunde.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Kunde in ''Kunde.pas'';'#13#10 +
    'begin'#13#10'end.'#13#10;
  cKundeUnit = 'unit Kunde;'#13#10'interface'#13#10'type'#13#10'  TKunde = class'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.'#13#10;

  cGruppe = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <ItemGroup>'#13#10 +
    '    <Projects Include="Bib\Bib.dproj"><Dependencies/></Projects>'#13#10 +
    '    <Projects Include="App\Lauf.dproj"><Dependencies/></Projects>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cBibDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Bib.dpk</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Teil.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cBibPackage = 'package Bib;'#13#10'contains'#13#10'  Teil in ''Teil.pas'';'#13#10'end.'#13#10;
  cTeilUnit = 'unit Teil;'#13#10'interface'#13#10'type'#13#10'  TTeil = record'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.'#13#10;

function NewGroup(const ARoot: string): TCoreWorkspaceGroup;
begin
  Result := TCoreWorkspaceGroup.Create(ARoot, TDocumentStore.Create, TLogger.Create, TSymbolIndex.Create,
    'atlas-test-group', TShellPlatformAdapters.WorkspaceFactories(nil),
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TCoreBootstrap.ReadSourceText(AFileName, nil, AText);
    end);
end;

{ TCoreWorkspaceGroupTests }

function TCoreWorkspaceGroupTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

procedure TCoreWorkspaceGroupTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-WorkspaceGroup-' + IntToStr(Random(MaxInt)));
  ForceDirectories(FFolder);
end;

procedure TCoreWorkspaceGroupTests.TearDown;
begin
  // Die Ordnerlisten teilen alle Arbeitsbereiche des Prozesses; je Testordner bliebe sonst ein Eintrag stehen.
  TSharedUnitListings.Clear;
  TTestTempFolder.Remove(FFolder);
end;

procedure TCoreWorkspaceGroupTests.LoadIndexesProjectAndGivesRuleProject;
var
  mGroup: TCoreWorkspaceGroup;
  mProject: TCheckProject;
  mReason: string;
  mFound: TUnitIndex;
begin
  TFile.WriteAllText(Path('Lauf.dproj'), cDproj);
  TFile.WriteAllText(Path('Lauf.dpr'), cProgramm);
  TFile.WriteAllText(Path('Kunde.pas'), cKundeUnit);
  mGroup := NewGroup(FFolder);
  try
    mGroup.Main.Setup.ProjectFile := Path('Lauf.dproj');
    mGroup.CacheRoot := Path('Cache');
    mGroup.Load('');
    Assert.IsTrue(mGroup.WaitForIndex(60000), 'Index fertig');
    Assert.IsTrue(mGroup.Ready(mReason), mReason);
    mProject := mGroup.RuleProject(Path('Kunde.pas'));
    Assert.AreEqual(Path('Kunde.pas'), mProject.FileName);
    Assert.IsNotNull(mProject.Services.Index, 'Regeln bekommen den Index');
    Assert.IsTrue(mProject.Services.Index.FindUnit('Kunde', mFound), 'Unit des Projekts im Index');
    Assert.AreEqual<TApplicationKind>(TApplicationKind.Console,
      mProject.Application, 'Anwendungsart aus der .dproj (DCC_ConsoleTarget)');
    Assert.AreEqual('Lauf', mProject.Name);
    Assert.IsNotNull(mProject.Services.ProjectFiles, 'Projekte der Gruppe für projektweite Regeln');
    Assert.AreSame(mGroup.Main, mGroup.WorkspaceOf(Path('Fremd.pas')), 'Fremde Datei: Hauptarbeitsbereich');
    mGroup.Stop;
  finally
    mGroup.Free;
  end;
end;

procedure TCoreWorkspaceGroupTests.WithoutProjectHasNoApplication;
var
  mGroup: TCoreWorkspaceGroup;
  mProject: TCheckProject;
begin
  TFile.WriteAllText(Path('Kunde.pas'), cKundeUnit);
  mGroup := NewGroup(FFolder);
  try
    mGroup.CacheRoot := Path('Cache');
    mGroup.Load('');
    Assert.IsTrue(mGroup.WaitForIndex(60000), 'Ohne Projekt wartet nichts');
    mProject := mGroup.RuleProject(Path('Kunde.pas'));
    Assert.AreEqual<TApplicationKind>(TApplicationKind.Unknown, mProject.Application);
    Assert.AreEqual('', mProject.Name);
    mGroup.Stop;
  finally
    mGroup.Free;
  end;
end;

procedure TCoreWorkspaceGroupTests.LoadIndexesEnclosingGroup;
var
  mGroup: TCoreWorkspaceGroup;
  mFound: TUnitIndex;
begin
  ForceDirectories(Path('App'));
  ForceDirectories(Path('Bib'));
  TFile.WriteAllText(Path('Gruppe.groupproj'), cGruppe);
  TFile.WriteAllText(Path('App/Lauf.dproj'), cDproj);
  TFile.WriteAllText(Path('App/Lauf.dpr'), cProgramm);
  TFile.WriteAllText(Path('App/Kunde.pas'), cKundeUnit);
  TFile.WriteAllText(Path('Bib/Bib.dproj'), cBibDproj);
  TFile.WriteAllText(Path('Bib/Bib.dpk'), cBibPackage);
  TFile.WriteAllText(Path('Bib/Teil.pas'), cTeilUnit);
  // Wie --check App/Lauf.dproj: Wurzel ist der Ordner des Projekts, die Gruppe liegt darüber.
  mGroup := NewGroup(Path('App'));
  try
    mGroup.Main.Setup.ProjectFile := Path('App/Lauf.dproj');
    mGroup.CacheRoot := Path('Cache');
    mGroup.Load('');
    Assert.IsTrue(mGroup.WaitForIndex(60000), 'Index fertig');
    Assert.IsTrue(mGroup.Index.FindUnit('Kunde', mFound), 'Unit des Projekts im Index');
    Assert.IsTrue(mGroup.Index.FindUnit('Teil', mFound), 'Unit des anderen Projekts der Gruppe im Index');
    // Der Index liefert Pfade mit PathDelim; unter Windows ist das '\', nicht '/'.
    Assert.AreEqual(Path('Bib' + PathDelim + 'Teil.pas'), mFound.FileName);
    mGroup.Stop;
  finally
    mGroup.Free;
  end;
end;

/// <summary>Projektdatei mit dem Hauptquelltext AName.dpr, dem Define ADefine und den Units AUnits.</summary>
function ProjectText(const AName, ADefine: string; const AUnits: TArray<string>): string;
var
  mUnit: string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' + AName +
    '.dpr</MainSource><DCC_Define>' + ADefine + '</DCC_Define></PropertyGroup><ItemGroup>';
  for mUnit in AUnits do
  begin
    Result := Result + '<DCCReference Include="' + mUnit + '"/>';
  end;
  Result := Result + '</ItemGroup></Project>';
end;

/// <summary>Unit AName mit je einer Routine für die Defines ALPHA und BETA.</summary>
function BranchUnit(const AName: string): string;
begin
  Result := 'unit ' + AName + ';'#13#10'interface'#13#10'{$IFDEF ALPHA}procedure NurAlpha;{$ENDIF}'#13#10 +
    '{$IFDEF BETA}procedure NurBeta;{$ENDIF}'#13#10'implementation'#13#10'end.'#13#10;
end;

/// <summary>Hängt an die Unit AUnitName aus AGroup eine Zeile an, mit neuem Zeitstempel, und meldet die Änderung der
/// Gruppe; liefert danach ihre Symbole.</summary>
function SymbolsAfterChange(AGroup: TCoreWorkspaceGroup; const AUnitName: string): string;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  Assert.IsTrue(AGroup.Index.FindUnit(AUnitName, mUnit), AUnitName);
  TFile.AppendAllText(mUnit.FileName, '// geändert'#13#10);
  TFile.SetLastWriteTime(mUnit.FileName, TFile.GetLastWriteTime(mUnit.FileName) + 1);
  AGroup.ApplyChanges(TArray<TFileChange>.Create(TFileChange.Create(mUnit.FileName, TFileChangeKind.Changed)));
  Assert.IsTrue(AGroup.Index.FindUnit(AUnitName, mUnit), AUnitName);
  Result := '';
  for mSymbol in mUnit.Symbols do
  begin
    Result := Trim(Result + ' ' + mSymbol.Name);
  end;
end;

procedure TCoreWorkspaceGroupTests.ChangesKeepDefinesOfOwningProject;
var
  mGroup: TCoreWorkspaceGroup;
begin
  ForceDirectories(Path('App'));
  ForceDirectories(Path('Bib'));
  TFile.WriteAllText(Path('Gruppe.groupproj'), StringReplace(cGruppe, 'Lauf.dproj', 'App.dproj', []));
  // Hauptprojekt mit dem größeren Schlüssel (BETA).
  TFile.WriteAllText(Path('App/App.dproj'), ProjectText('App', 'BETA', ['Gemeinsam.pas']));
  TFile.WriteAllText(Path('App/App.dpr'), 'program App;'#13#10'begin'#13#10'end.'#13#10);
  TFile.WriteAllText(Path('App/Gemeinsam.pas'), BranchUnit('Gemeinsam'));
  TFile.WriteAllText(Path('Bib/Bib.dproj'), ProjectText('Bib', 'ALPHA', ['Teil.pas', '..\App\Gemeinsam.pas']));
  TFile.WriteAllText(Path('Bib/Bib.dpr'), 'program Bib;'#13#10'begin'#13#10'end.'#13#10);
  TFile.WriteAllText(Path('Bib/Teil.pas'), BranchUnit('Teil'));
  mGroup := NewGroup(Path('App'));
  try
    mGroup.Main.Setup.ProjectFile := Path('App/App.dproj');
    mGroup.CacheRoot := Path('Cache');
    mGroup.Load('');
    Assert.IsTrue(mGroup.WaitForIndex(60000), 'Index fertig');
    Assert.AreEqual('NurAlpha', SymbolsAfterChange(mGroup, 'Teil'), 'Unit nur des anderen Projekts');
    Assert.AreEqual('NurAlpha', SymbolsAfterChange(mGroup, 'Gemeinsam'), 'kleinster Schlüssel');
    mGroup.Stop;
  finally
    mGroup.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreWorkspaceGroupTests);

end.
