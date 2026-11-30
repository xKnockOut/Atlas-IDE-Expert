unit Core.Linter.DocCoverage.Tests;

// Tests von --doc-coverage (#2428): Bericht als Markdown und JSON, Untergrenze über --fail-on mit Exit-Code 1,
// ungültige Werte mit Exit-Code 3.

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
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Core.CommandLine,
  Core.Linter.DocCoverage,
  Shell.Linter,
  Core.Workspace.Listings;

const
  cUnit = 'unit Farben;'#13#10'interface'#13#10'/// <summary>Rot.</summary>'#13#10'function Rot: Integer;'#13#10 +
    'function Gruen: Integer;'#13#10'implementation'#13#10'function Rot: Integer;'#13#10'begin'#13#10 +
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
  Result := '';
  if TFile.Exists(FOutput) then
  begin
    Result := TFile.ReadAllText(FOutput, TEncoding.UTF8);
  end;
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
  Assert.Contains(OutputText, '50 %');
  Assert.Contains(OutputText, 'Gruen');
  Assert.AreEqual(0, Run(['--format', 'json']));
  Assert.Contains(OutputText, '"gapCount":1');
  Assert.Contains(OutputText, '"file":"Farben.pas"');
  Assert.AreEqual(0, Run(['--fail-on', '50']));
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
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterDocCoverageTests);

end.
