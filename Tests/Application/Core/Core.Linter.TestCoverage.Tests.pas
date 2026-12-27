unit Core.Linter.TestCoverage.Tests;

// Tests von --coverage (#4054): Bereiche, Units eines Bereichs, fehlende Zeilen je Routine aus der Datei, JSON,
// Hinweis ohne Bericht und Exit-Codes. Dazu --measure-coverage (#4052) mit einem nachgestellten Skript.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterTestCoverageTests = class
  private
    FRoot: string;
    FOutput: string;
    function Run(const AArgs: TArray<string>): Integer;
    function OutputText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne --area und --unit: Bereiche mit Untergrenze; --area: Units; Exit-Code 0.</summary>
    [Test]
    procedure ListsAreasAndUnits;
    /// <summary>--unit: fehlende Zeilen je Routine aus der Quelldatei unter --root, auch als JSON.</summary>
    [Test]
    procedure ListsMissingLinesOfUnit;
    /// <summary>Ohne Bericht Hinweis und Exit-Code 3; unbekannte Unit und unbekanntes Format ebenso 3.</summary>
    [Test]
    procedure FailsWithoutReportOrName;
    /// <summary>Befehl coverage mit --area und --unit ohne Warnung auf der Befehlszeile.</summary>
    [Test]
    procedure CommandLineKnowsCoverage;
    /// <summary>--measure-coverage --area: Skript im Vordergrund mit Bereich und Ausgabeordner Coverage-Teil, danach
    /// die Units des Bereichs; Exit-Code 4 des Skripts (unter der Untergrenze) wird 1, andere 3; ohne --area 3 ohne
    /// Aufruf.</summary>
    [Test]
    procedure MeasuresAreaInForeground;
    /// <summary>Befehl measure-coverage auf der Befehlszeile.</summary>
    [Test]
    procedure CommandLineKnowsMeasureCoverage;
  end;

implementation

uses
  Atlas.Tests.Files,
  Atlas.Tests.TempFolder,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Findings.Output,
  Atlas.Common.Compiler.Contract,
  Core.CommandLine,
  Core.CoverageMeasure,
  Core.Linter.TestCoverage,
  Shell.Linter;

const
  cLines =
    '{"format":1,"units":[{"unit":"Kunden","area":"Application (Server)","file":"Src/Kunden.pas",' +
    '"lines":[5,6,9],"executed":[5]}]}';
  cBaseline = '{"tolerance": 0.3, "total": 30.0, "areas": {"Application (Server)": 40.0}}';
  cSource =
    'unit Kunden;'#10 +           // 1
    'interface'#10 +              // 2
    'implementation'#10 +         // 3
    'procedure Laden;'#10 +       // 4
    'begin'#10 +                  // 5
    '  A;'#10 +                   // 6
    'end;'#10 +                   // 7
    'initialization'#10 +         // 8
    '  Laden;'#10 +               // 9
    'end.'#10;                    // 10

procedure TLinterTestCoverageTests.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasCoverageCli' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Bericht'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Src'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux'));
  TFile.WriteAllText(TPath.Combine(FRoot, 'Bericht' + PathDelim + 'coverage-lines.json'), cLines);
  TFile.WriteAllText(TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux' + PathDelim + 'CoverageBaseline.json'),
    cBaseline);
  TFile.WriteAllText(TPath.Combine(FRoot, 'Src' + PathDelim + 'Kunden.pas'), cSource);
  FOutput := TPath.Combine(FRoot, 'ausgabe.txt');
end;

procedure TLinterTestCoverageTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
  FOutput := '';
end;

function TLinterTestCoverageTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.TestCoverage(TCommandLineOptions.Parse(['--root', FRoot] + AArgs + ['--output', FOutput]));
end;

function TLinterTestCoverageTests.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

procedure TLinterTestCoverageTests.ListsAreasAndUnits;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--coverage', TPath.Combine(FRoot, 'Bericht')]));
  Assert.Contains(OutputText, '| Application (Server) | 33.3 % | 40.0 % | -6.7 | 1 |');
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--coverage', TPath.Combine(FRoot, 'Bericht'), '--area',
    'Application (Server)']));
  Assert.Contains(OutputText, '| Kunden | 33.3 % | 1 | 3 | 2 |');
end;

procedure TLinterTestCoverageTests.ListsMissingLinesOfUnit;
var
  mJson: TJSONObject;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--coverage', TPath.Combine(FRoot, 'Bericht'), '--unit',
    'Kunden']));
  Assert.Contains(OutputText, '| `Laden` (4-7) | 50.0 % | 2 | 6 |');
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--coverage', TPath.Combine(FRoot, 'Bericht'), '--unit',
    'Src/Kunden.pas', '--format', 'json']));
  mJson := TJSONObject.ParseJSONValue(OutputText) as TJSONObject;
  try
    Assert.IsNotNull(mJson, OutputText);
    Assert.AreEqual('6, 9', mJson.GetValue<string>('spans'));
    Assert.AreEqual('Laden', mJson.GetValue<TJSONArray>('routines').Items[0].GetValue<string>('name'));
  finally
    mJson.Free;
  end;
end;

procedure TLinterTestCoverageTests.FailsWithoutReportOrName;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--coverage', TPath.Combine(FRoot, 'Leer')]));
  Assert.Contains(OutputText, 'Measure-Coverage.sh');
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--coverage', TPath.Combine(FRoot, 'Bericht'),
    '--unit', 'Gibtesnicht']));
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--coverage', TPath.Combine(FRoot, 'Bericht'),
    '--format', 'sarif']));
end;

procedure TLinterTestCoverageTests.CommandLineKnowsCoverage;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--coverage', 'Output/Linux64/Coverage', '--area', 'Atlas.Text', '--unit',
    'Atlas.Text.Json']);
  Assert.AreEqual('Output/Linux64/Coverage', mOptions.CoverageFolder);
  Assert.AreEqual('Atlas.Text', mOptions.CoverageArea);
  Assert.AreEqual('Atlas.Text.Json', mOptions.CoverageUnit);
  Assert.AreEqual('coverage', mOptions.RunCommand);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
end;

procedure TLinterTestCoverageTests.MeasuresAreaInForeground;
var
  mHost: TCoverageMeasureHost;
  mCalls: TArray<string>;
  mExitCode: Integer;
  mOptions: TCommandLineOptions;
begin
  mHost := Default(TCoverageMeasureHost);
  mHost.Run :=
    function(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer
    begin
      mCalls := mCalls + [string.Join(' ', ARequest.Arguments)];
      TDirectory.CreateDirectory(TCoverageMeasure.FolderOf(FRoot));
      TFile.WriteAllText(TPath.Combine(TCoverageMeasure.FolderOf(FRoot), 'coverage-lines.json'), cLines);
      Result := mExitCode;
    end;
  mOptions := TCommandLineOptions.Parse(['--root', FRoot, '--measure-coverage', '--area', 'Application (Server)',
    '--output', FOutput]);
  mExitCode := 0;
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), TLinterTestCoverage.Measure(mOptions, mHost));
  Assert.AreEqual(TPath.Combine(FRoot, TCoverageMeasure.cScript) + ' --area Application (Server) ' +
    TCoverageMeasure.FolderOf(FRoot), mCalls[0]);
  Assert.Contains(OutputText, '| Kunden | 33.3 % | 1 | 3 | 2 |');
  mExitCode := 4;
  Assert.AreEqual(Integer(TFindingsOutput.cExitFindings), TLinterTestCoverage.Measure(mOptions, mHost));
  mExitCode := 6;
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), TLinterTestCoverage.Measure(mOptions, mHost));
  mOptions := TCommandLineOptions.Parse(['--root', FRoot, '--measure-coverage']);
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), TLinterTestCoverage.Measure(mOptions, mHost));
  Assert.AreEqual(3, Integer(Length(mCalls)));
end;

procedure TLinterTestCoverageTests.CommandLineKnowsMeasureCoverage;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--measure-coverage', '--area', 'Atlas.Text']);
  Assert.IsTrue(mOptions.MeasureCoverage);
  Assert.AreEqual('Atlas.Text', mOptions.CoverageArea);
  Assert.AreEqual('measure-coverage', mOptions.RunCommand);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterTestCoverageTests);

end.
