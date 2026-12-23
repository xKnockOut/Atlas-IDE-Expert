unit Core.Linter.LeakGaps.Tests;

// Tests von --leak-gaps (#3840): Bericht gegen ein Ziel, Text und JSON, Exit-Codes, Befunde als Zeilenliste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterLeakGapsTests = class
  private
    FFolder: string;
    FOutput: string;
    FReport: string;
    function Run(const AArgs: TArray<string>): Integer;
    function OutputText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Zeile ab 1, volle Pfad vor relativem; Befunde mehrerer Dateien nacheinander.</summary>
    [Test]
    procedure FindingsAreLinesFromOne;
    /// <summary>Stelle im Ziel erscheint im Text mit Datei und Zeile.</summary>
    [Test]
    procedure TextNamesSiteOfReport;
    /// <summary>JSON hat Format 1 und die Stelle.</summary>
    [Test]
    procedure JsonNamesSiteOfReport;
    /// <summary>--fail-on-match: Exit-Code 1 bei Stellen ohne Befund, sonst 0.</summary>
    [Test]
    procedure FailOnMatchFollowsGaps;
    /// <summary>Baseline und Mindestschweregrad nehmen Befunde aus dem Bericht, nicht aus dem Abgleich.</summary>
    [Test]
    procedure BaselineAndSeverityMakeNoGaps;
    /// <summary>Unlesbarer Bericht, unlesbare Map, unbekanntes Format: Exit-Code 3.</summary>
    [Test]
    procedure BadInputGivesFailure;
    /// <summary>Befehl leak-gaps und --map ohne Warnung auf der Befehlszeile.</summary>
    [Test]
    procedure CommandLineKnowsLeakGaps;
  end;

implementation

uses
  Atlas.Tests.Files,
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Leaks.Contract,
  Core.CommandLine,
  Core.Linter.LeakGaps,
  Shell.Linter,
  Core.Workspace.Listings;

const
  cUnit =
    'unit Leaky;'#13#10'interface'#13#10'function Count: Integer;'#13#10'implementation'#13#10 +
    'function Count: Integer;'#13#10'var'#13#10'  mIndex: Integer;'#13#10'begin'#13#10'  Result := 0;'#13#10 +
    '  for mIndex := 1 to 10 do'#13#10'  begin'#13#10'    Inc(Result, mIndex);'#13#10'  end;'#13#10 +
    '  for mIndex := 1 to 10 do'#13#10'  begin'#13#10'    Inc(Result, mIndex);'#13#10'  end;'#13#10 +
    'end;'#13#10'end.'#13#10;
  cSiteLine = 12;
  cReport =
    '48 Bytes in 1 Blöcken angelegt bei:'#13#10 +
    'Atlas.Tests.exe+$1000 System.@GetMem'#13#10 +
    'Atlas.Tests.exe+$2000 Leaky.Count (Leaky.pas:12)'#13#10 +
    '24 Bytes in 1 Blöcken angelegt bei:'#13#10 +
    'Atlas.Tests.exe+$3000 System.Foo'#13#10;

procedure TLinterLeakGapsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasLeakGaps' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src'));
  FOutput := TPath.Combine(FFolder, 'bericht.txt');
  FReport := TPath.Combine(FFolder, 'leck.txt');
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'Leaky.pas'), cUnit);
  TFile.WriteAllText(FReport, cReport);
end;

procedure TLinterLeakGapsTests.TearDown;
begin
  TSharedUnitListings.Clear;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FOutput := '';
  FReport := '';
end;

function TLinterLeakGapsTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.LeakGaps(TCommandLineOptions.Parse(['--leak-gaps', FReport, '--check',
    TPath.Combine(FFolder, 'Src')] + AArgs + ['--output', FOutput, '--index-cache',
    TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]));
end;

function TLinterLeakGapsTests.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

procedure TLinterLeakGapsTests.FindingsAreLinesFromOne;
var
  mChecked: TArray<TCheckedFile>;
  mFindings: TArray<TLeakGapFinding>;
  mFinding: TRuleFinding;
begin
  mFinding := Default(TRuleFinding);
  mFinding.RuleId := 'field-not-freed';
  mFinding.Range.StartPos.Line := 4;
  SetLength(mChecked, 2);
  mChecked[0].Path := 'Src\A.pas';
  mChecked[0].FullPath := 'C:\P\Src\A.pas';
  mChecked[0].Findings := TArray<TRuleFinding>.Create(mFinding);
  mChecked[1].Path := 'Src\B.pas';
  mChecked[1].Findings := TArray<TRuleFinding>.Create(mFinding, mFinding);
  mFindings := TLinterLeakGaps.FindingsOf(mChecked);
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('C:\P\Src\A.pas', mFindings[0].FileName);
  Assert.AreEqual(5, mFindings[0].Line);
  Assert.AreEqual('Src\B.pas', mFindings[1].FileName);
  Assert.AreEqual('field-not-freed', mFindings[2].RuleId);
end;

procedure TLinterLeakGapsTests.TextNamesSiteOfReport;
begin
  Assert.AreEqual(0, Run([]));
  Assert.IsTrue(OutputText.Contains('Leaky.pas:' + IntToStr(cSiteLine)), OutputText);
  Assert.IsTrue(OutputText.Contains('24'), 'Stapel ohne Stelle gezählt');
end;

procedure TLinterLeakGapsTests.JsonNamesSiteOfReport;
var
  mRoot: TJSONObject;
begin
  Assert.AreEqual(0, Run(['--format', 'json']));
  mRoot := TJSONObject.ParseJSONValue(OutputText) as TJSONObject;
  try
    Assert.AreEqual(1, mRoot.GetValue<Integer>('format'));
    Assert.AreEqual(2, mRoot.GetValue<Integer>('stacks'));
    Assert.AreEqual(1, mRoot.GetValue<Integer>('unmatchedStacks'));
    Assert.AreEqual(cSiteLine, mRoot.GetValue<TJSONArray>('sites').Items[0].GetValue<Integer>('line'));
  finally
    mRoot.Free;
  end;
end;

procedure TLinterLeakGapsTests.FailOnMatchFollowsGaps;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitFindings), Run(['--fail-on-match']));
  TFile.WriteAllText(FReport, '24 Bytes in 1 Blöcken angelegt bei:'#13#10'Atlas.Tests.exe+$3000 System.Foo'#13#10);
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--fail-on-match']));
end;

procedure TLinterLeakGapsTests.BaselineAndSeverityMakeNoGaps;
const
  // Zeile 20 der Unit: Text hinter dem letzten end (text-after-final-end).
  cCovered = '48 Bytes in 1 Blöcken angelegt bei:'#13#10'Atlas.Tests.exe+$2000 Leaky.Count (Leaky.pas:20)'#13#10;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'Leaky.pas'), cUnit + 'Rest hinter dem Ende'#13#10);
  TFile.WriteAllText(FReport, cCovered);
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--fail-on-match']), 'gedeckt');
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--fail-on-match', '--min-severity', 'error']),
    'Mindestschweregrad');
  Assert.AreEqual(0, TLinterShell.Run(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--update-baseline', '--no-index'])));
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--fail-on-match']), 'Baseline');
end;

procedure TLinterLeakGapsTests.BadInputGivesFailure;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--format', 'csv']));
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--map', TPath.Combine(FFolder, 'fehlt.map')]));
  TFile.Delete(FReport);
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run([]));
end;

procedure TLinterLeakGapsTests.CommandLineKnowsLeakGaps;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--leak-gaps', 'leck.txt', '--map', 'Atlas.map', '--check', '.']);
  Assert.AreEqual('leck.txt', mOptions.LeakGapsFile);
  Assert.AreEqual('Atlas.map', mOptions.SbomMap);
  Assert.AreEqual('leak-gaps', mOptions.RunCommand);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterLeakGapsTests);

end.
