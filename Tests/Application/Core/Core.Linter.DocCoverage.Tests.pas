unit Core.Linter.DocCoverage.Tests;

// Tests von --doc-coverage (#2428): Bericht als Markdown und JSON, Untergrenze über --fail-on mit Exit-Code 1,
// ungültige Werte mit Exit-Code 3, Sichtbarkeit über --doc-visibility und der Unit-Kopf als Mitglied (#4023).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterDocCoverageTests = class
  private
    FFolder: string;
    FOutput: string;
    function Run(const AArgs: TArray<string>): Integer;
    function OutputText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>"80", "80%", "72,5"; leer = keine; über 100 oder Text nicht.</summary>
    [Test]
    procedure ParsesMinimum;
    /// <summary>Ordner als Ziel: Markdown und JSON, Exit-Code nach der Untergrenze.</summary>
    [Test]
    procedure ReportsFolderAndFailsBelowMinimum;
    /// <summary>--fail-on 80 auf der Befehlszeile ohne Warnung; Befehl doc-coverage.</summary>
    [Test]
    procedure CommandLineAcceptsPercent;
    /// <summary>--doc-visibility all zählt auch private Mitglieder; unbekannter Wert Exit-Code 3 (#4023).</summary>
    [Test]
    procedure VisibilityAllCountsPrivateMembers;
    /// <summary>Mit Projekt im Ziel zählen auch Units, die in keinem Projekt stehen (etwa nur für den Linux-Server
    /// übersetzte, #4023).</summary>
    [Test]
    procedure CountsUnitsOutsideTheProjects;
  end;

implementation

uses
  Atlas.Tests.Files,
  System.SysUtils,
  System.IOUtils,
  Core.CommandLine,
  Core.Linter.DocCoverage,
  Shell.Linter,
  Core.Workspace.Listings;

const
  // Gezählt: Unit (dokumentiert), Rot (dokumentiert), Gruen; mit all dazu TMischer.Intern.
  cUnit = '/// <summary>Farben.</summary>'#13#10'unit Farben;'#13#10'interface'#13#10'type'#13#10 +
    '  TMischer = class'#13#10'  private'#13#10'    procedure Intern;'#13#10'  end;'#13#10 +
    '/// <summary>Rot.</summary>'#13#10'function Rot: Integer;'#13#10 +
    'function Gruen: Integer;'#13#10'implementation'#13#10'procedure TMischer.Intern;'#13#10'begin'#13#10 +
    'end;'#13#10'function Rot: Integer;'#13#10'begin'#13#10 +
    '  Result := 1;'#13#10'end;'#13#10'function Gruen: Integer;'#13#10'begin'#13#10'  Result := 2;'#13#10 +
    'end;'#13#10'end.'#13#10;

procedure TLinterDocCoverageTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasDocCoverage' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src'));
  FOutput := TPath.Combine(FFolder, 'bericht.txt');
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'Farben.pas'), cUnit);
end;

procedure TLinterDocCoverageTests.TearDown;
begin
  TSharedUnitListings.Clear;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FOutput := '';
end;

function TLinterDocCoverageTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.DocCoverage(TCommandLineOptions.Parse(['--doc-coverage', TPath.Combine(FFolder, 'Src')] +
    AArgs + ['--output', FOutput, '--index-cache', TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]));
end;

function TLinterDocCoverageTests.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

procedure TLinterDocCoverageTests.ParsesMinimum;
var
  mMinimum: Double;
begin
  Assert.IsTrue(TLinterDocCoverage.TryParseMinimum('80', mMinimum));
  Assert.AreEqual(80.0, mMinimum, 0.001);
  Assert.IsTrue(TLinterDocCoverage.TryParseMinimum(' 80 %', mMinimum));
  Assert.AreEqual(80.0, mMinimum, 0.001);
  Assert.IsTrue(TLinterDocCoverage.TryParseMinimum('72,5', mMinimum));
  Assert.AreEqual(72.5, mMinimum, 0.001);
  Assert.IsTrue(TLinterDocCoverage.TryParseMinimum('', mMinimum));
  Assert.AreEqual(-1.0, mMinimum, 0.001);
  Assert.IsFalse(TLinterDocCoverage.TryParseMinimum('101', mMinimum));
  Assert.IsFalse(TLinterDocCoverage.TryParseMinimum('error', mMinimum));
end;

procedure TLinterDocCoverageTests.ReportsFolderAndFailsBelowMinimum;
begin
  Assert.AreEqual(0, Run([]));
  Assert.Contains(OutputText, '66 %');
  Assert.Contains(OutputText, 'Gruen');
  Assert.AreEqual(0, Run(['--format', 'json']));
  Assert.Contains(OutputText, '"gapCount":1');
  Assert.Contains(OutputText, '"file":"Farben.pas"');
  Assert.AreEqual(0, Run(['--fail-on', '66']));
  Assert.AreEqual(1, Run(['--fail-on', '80%']));
  Assert.AreEqual(3, Run(['--fail-on', 'viel']));
  Assert.AreEqual(3, Run(['--format', 'sarif']));
end;

procedure TLinterDocCoverageTests.CommandLineAcceptsPercent;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--doc-coverage', 'Src', '--fail-on', '80']);
  Assert.AreEqual('Src', mOptions.DocCoverageTarget);
  Assert.AreEqual('80', mOptions.FailOnText);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('doc-coverage', mOptions.RunCommand);
  mOptions := TCommandLineOptions.Parse(['--doc-coverage', 'Src', '--doc-visibility', 'all']);
  Assert.AreEqual('all', mOptions.DocVisibilityText);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
end;

procedure TLinterDocCoverageTests.CountsUnitsOutsideTheProjects;
const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Farben.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Farben in ''Farben.pas'';'#13#10'begin'#13#10'end.'#13#10;
  cExtra = 'unit Extra;'#13#10'interface'#13#10'procedure Nur;'#13#10'implementation'#13#10 +
    'procedure Nur;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
var
  mSrc: string;
begin
  mSrc := TPath.Combine(FFolder, 'Src');
  TFile.WriteAllText(TPath.Combine(mSrc, 'Lauf.dproj'), cDproj);
  TFile.WriteAllText(TPath.Combine(mSrc, 'Lauf.dpr'), cProgramm);
  TFile.WriteAllText(TPath.Combine(mSrc, 'Extra.pas'), cExtra);
  Assert.AreEqual(0, Run(['--format', 'json']));
  Assert.Contains(OutputText, '"name":"Farben"');
  Assert.Contains(OutputText, '"name":"Extra"');
  Assert.Contains(OutputText, '"name":"Nur"');
end;

procedure TLinterDocCoverageTests.VisibilityAllCountsPrivateMembers;
begin
  Assert.AreEqual(0, Run(['--doc-visibility', 'all', '--format', 'json']));
  Assert.Contains(OutputText, '"visibility":"all"');
  Assert.Contains(OutputText, '"total":4,"documented":2');
  Assert.Contains(OutputText, '"name":"TMischer.Intern"');
  Assert.AreEqual(1, Run(['--doc-visibility', 'all', '--fail-on', '60']));
  Assert.AreEqual(3, Run(['--doc-visibility', 'privat']));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterDocCoverageTests);

end.
