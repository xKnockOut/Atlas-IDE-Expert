unit Core.Linter.AffectedTests.Tests;

// Tests für --affected-tests über die Kommandozeile (#1353, #3990): Fehlerpfade (Format, ohne Repository, Ziel) und
// mit echtem git die betroffenen Tests einer geänderten Unit; eine Änderung am Testprogramm verlangt alle Tests.
// Fehlt git, enden die Tests mit git ohne Prüfung. Die Testprogramme je Ziel prüft Core.Linter.Parts.Tests, die
// Analyse Atlas.Common.Testing.AffectedTests.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterAffectedTestsTests = class
  private
    FFolder: string;
    FOutput: string;
    /// <summary>APPDATA vor dem Test: Setup lenkt es um, damit die globale settings.json des Benutzers nicht gilt.
    /// </summary>
    FAppData: string;
    function Path(const AName: string): string;
    function Run(const AArgs: TArray<string>): Integer;
    procedure WriteFile(const AName, AText: string);
    /// <summary>Schreibt das Projekt mit Testprogramm.</summary>
    procedure WriteProject;
    /// <summary>Legt das Projekt mit Testprogramm an und übernimmt es in ein neues git-Repository; False ohne git.
    /// </summary>
    function CommitProject(out AGit: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>--format kennt nur text, json und dunitx.</summary>
    [Test]
    procedure UnknownFormatFails;
    /// <summary>Außerhalb von Git und SVN gibt es keinen Unterschied: Exit-Code 3. tests.affected gilt nur global
    /// und wird in atlas.json ignoriert.</summary>
    [Test]
    procedure NotInRepositoryFails;
    [Test]
    procedure MissingTargetFails;
    /// <summary>Eine geänderte Unit nennt die Testunit, die sie einbindet, als DUnitX-Argument und als Text.</summary>
    [Test]
    procedure ChangedUnitNamesItsTests;
    /// <summary>Ein geändertes Testprogramm verlangt alle Tests: Exit-Code 2.</summary>
    [Test]
    procedure ChangedTestProgramNeedsAllTests;
    /// <summary>--units nennt die Testunits ohne Basis; mit einer Basis dazu Exit-Code 3 wie beim MCP-Werkzeug, statt
    /// die Basis zu übergehen.</summary>
    [Test]
    procedure UnitsAndBaseExcludeEachOther;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.Tests.Files,
  Atlas.VersionControl.Repository.Contract,
  Core.CommandLine,
  Core.Linter.AffectedTests,
  Core.VersionControl.TestSupport,
  Shell.Composition.Platform,
  Shell.Linter;

const
  cKasse = 'unit Kasse;'#10'interface'#10'type'#10'  TKasse = class'#10'  public'#10 +
    '    function Summe(A, B: Integer): Integer;'#10'  end;'#10'implementation'#10 +
    'function TKasse.Summe(A, B: Integer): Integer;'#10'begin'#10'  Result := A + B;'#10'end;'#10'end.'#10;
  cKasseTests = 'unit Kasse.Tests;'#10'interface'#10'uses'#10'  DUnitX.TestFramework;'#10'type'#10 +
    '  [TestFixture]'#10'  TKasseTests = class'#10'  public'#10'    [Test]'#10'    procedure Addiert;'#10'  end;'#10 +
    'implementation'#10'uses'#10'  Kasse;'#10'procedure TKasseTests.Addiert;'#10'var'#10'  mKasse: TKasse;'#10 +
    'begin'#10'  mKasse := TKasse.Create;'#10'  try'#10'    Assert.AreEqual(3, mKasse.Summe(1, 2));'#10 +
    '  finally'#10'    mKasse.Free;'#10'  end;'#10'end;'#10'end.'#10;
  cTestProgram = 'program Tests;'#10'uses'#10'  DUnitX.TestFramework,'#10 +
    '  Kasse in ''Kasse.pas'','#10'  Kasse.Tests in ''Kasse.Tests.pas'';'#10'begin'#10'end.'#10;
  /// <summary>Testprojekt: Ohne Projekt gibt es keinen Symbolindex und damit keine Verfolgung über die uses.
  /// </summary>
  cTestProject = '<?xml version="1.0" encoding="utf-8"?>'#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup>'#10'    <MainSource>Tests.dpr</MainSource>'#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#10'  </PropertyGroup>'#10 +
    '  <ItemGroup>'#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    '    <DCCReference Include="Kasse.pas"/>'#10'    <DCCReference Include="Kasse.Tests.pas"/>'#10 +
    '  </ItemGroup>'#10'</Project>'#10;

{ TLinterAffectedTestsTests }

function TLinterAffectedTestsTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

procedure TLinterAffectedTestsTests.WriteFile(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText);
end;

function TLinterAffectedTestsTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  // Wie RunReportMode in TApplicationShell: --affected-tests ist ein Berichtsmodus, keine Prüfung.
  Result := TLinterShell.AffectedTests(TCommandLineOptions.Parse(AArgs + ['--output', FOutput, '--index-cache',
    TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]));
end;

procedure TLinterAffectedTestsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Affected-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  // Außerhalb des Repositorys: Die Ausgabedatei soll nicht als Änderung zählen.
  FOutput := FFolder + '-ergebnis.txt';
  FAppData := RedirectAppData(FFolder + '-appdata');
end;

procedure TLinterAffectedTestsTests.TearDown;
begin
  EndLinterRun(FFolder, FOutput, FAppData);
end;

procedure TLinterAffectedTestsTests.WriteProject;
begin
  WriteFile('Kasse.pas', cKasse);
  WriteFile('Kasse.Tests.pas', cKasseTests);
  WriteFile('Tests.dpr', cTestProgram);
  WriteFile('Tests.dproj', cTestProject);
end;

function TLinterAffectedTestsTests.CommitProject(out AGit: string): Boolean;
var
  mRunner: IAtlasVcsRunner;
begin
  AGit := TNeededVcsTools.Git('Core.Linter.AffectedTests.Tests');
  Result := AGit <> '';
  if not Result then
  begin
    Exit;
  end;
  WriteProject;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  InitGit(mRunner, AGit, FFolder, 'Atlas Test');
  Exec(mRunner, AGit, ['add', '-A'], FFolder);
  Exec(mRunner, AGit, ['commit', '-q', '-m', 'Start'], FFolder);
end;

procedure TLinterAffectedTestsTests.UnknownFormatFails;
begin
  WriteFile('Src/Kasse.pas', cKasse);
  Assert.AreEqual(3, Run(['--check', FFolder, '--affected-tests', '--format', 'sarif']));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TLinterAffectedTestsTests.NotInRepositoryFails;
begin
  WriteFile('Src/Kasse.pas', cKasse);
  Assert.AreEqual(3, Run(['--check', FFolder, '--affected-tests']));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TLinterAffectedTestsTests.MissingTargetFails;
begin
  Assert.AreEqual(3, Run(['--check', Path('Fehlt'), '--affected-tests']));
end;

procedure TLinterAffectedTestsTests.ChangedUnitNamesItsTests;
var
  mGit, mText: string;
begin
  // Ohne git keine Prüfung. Exit statt Assert.Pass: Der Leckmonitor zählte die Meldung als Leck.
  if not CommitProject(mGit) then
  begin
    Exit;
  end;
  WriteFile('Kasse.pas', StringReplace(cKasse, 'A + B', 'B + A', []));
  Assert.AreEqual(0, Run(['--check', Path('Tests.dproj'), '--affected-tests', 'HEAD', '--include-uncommitted',
    '--format', 'dunitx']));
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.IsTrue(mText.StartsWith('--run:'), mText);
  Assert.Contains(mText, 'Kasse.Tests');
  Assert.AreEqual(0, Run(['--check', Path('Tests.dproj'), '--affected-tests', 'HEAD', '--include-uncommitted']));
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mText, 'run_tests tests: ');
  Assert.Contains(mText, 'Kasse.Tests');
end;

procedure TLinterAffectedTestsTests.ChangedTestProgramNeedsAllTests;
var
  mGit: string;
begin
  if not CommitProject(mGit) then
  begin
    Exit;
  end;
  WriteFile('Tests.dpr', StringReplace(cTestProgram, 'begin', '// geändert'#10'begin', []));
  Assert.AreEqual(TLinterAffectedTests.cExitAllTests, Run(['--check', Path('Tests.dproj'), '--affected-tests', 'HEAD',
    '--include-uncommitted', '--format', 'json']));
  Assert.Contains(TTestData.TextOrEmpty(FOutput), '"all":true');
end;

procedure TLinterAffectedTestsTests.UnitsAndBaseExcludeEachOther;
begin
  WriteProject;
  Assert.AreEqual(0, Run(['--check', Path('Tests.dproj'), '--affected-tests', '--units', 'Kasse']));
  Assert.Contains(TTestData.TextOrEmpty(FOutput), 'Kasse.Tests');
  Assert.AreEqual(3, Run(['--check', Path('Tests.dproj'), '--affected-tests', 'main', '--units', 'Kasse']));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterAffectedTestsTests);

end.
