unit Core.Linter.BaselineRun.Tests;

// Tests von --baseline-report und --prune-baseline (#2606): Prüfung der Optionen, Lauf ohne Baseline, nur Dateien mit
// Einträgen, Bericht (Zählung, behebbar, ohne Treffer, fehlende Dateien, Compilermeldungen) und Kürzen der Datei.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TLinterBaselineRunTests = class
  strict private
    FLanguage: TTextLanguage;
    FFolder: string;
    FBaselineFile: string;
    FOutput: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ValidOptionsHaveNoError;
    [Test]
    procedure ExclusiveWithOtherReportsAndEachOther;
    [Test]
    procedure SarifIsNotAFormatOfTheReport;
    [Test]
    procedure StartFailsWithoutABaseline;
    [Test]
    procedure WantsOnlyFilesWithEntries;
    [Test]
    procedure ReportCountsEntriesFixableAndAbsent;
    [Test]
    procedure ReportListsEntriesOfMissingFiles;
    [Test]
    procedure ReportKeepsCompilerEntriesApart;
    [Test]
    procedure PruneWritesTheSmallerBaseline;
    [Test]
    procedure PruneWithoutAbsentEntriesLeavesTheFile;
    [Test]
    procedure PruneRemovesEntriesOfMissingFiles;
    /// <summary>Eine geprüfte Datei gilt auch in anderer Schreibweise des Umlauts als geprüft: Ihre Einträge
    /// bleiben (#4378).</summary>
    [Test]
    procedure PruneKeepsEntriesOfCheckedUmlautPaths;
    [Test]
    procedure PruneAnswersWithCountersAsJson;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.Scopes,
  Core.CommandLine,
  Core.Linter.BaselineRun,
  Atlas.Common.Severity.Contract;

const
  cText =
    'unit U;' + #10 +
    'interface' + #10 +
    'implementation' + #10 +
    'procedure TFoo.A;' + #10 +
    'begin' + #10 +
    '  X.Free;' + #10 +
    'end;' + #10 +
    'procedure TFoo.B;' + #10 +
    'begin' + #10 +
    '  Y := 1;' + #10 +
    'end;' + #10 +
    'end.';
  cSafeRule = 'empty-except';

function Finding(const ARuleId: string; ALine: Integer; ASafe: Boolean = False): TRuleFinding;
var
  mFix: TRuleFix;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Range := TTextRange.Create(ALine, 0, ALine, 1);
  Result.Confidence := TRuleConfidence.High;
  if ASafe then
  begin
    mFix := TRuleFix.Create('Fix', TArray<TTextEdit>.Create(TTextEdit.Create(TTextRange.Create(ALine, 0, ALine, 1),
      '')));
    mFix.Safe := True;
    Result.Fixes := TArray<TRuleFix>.Create(mFix);
  end;
end;

function Source(const APath: string; const AFindings: TArray<TRuleFinding>): TBaselineSource;
begin
  Result := Default(TBaselineSource);
  Result.Path := APath;
  Result.Text := cText;
  Result.Findings := AFindings;
end;

function FixOptions: TBulkFixOptions;
begin
  Result := TBulkFixOptions.Create([TBulkFixOptions.cAll], TRuleConfidence.High, [cSafeRule]);
end;

/// <summary>Zeilen 5 (TFoo.A) und 9 (TFoo.B) wie in Atlas.Common.Findings.Baseline.Tests, ab 0 gezählt.</summary>
function FindingsOf(const ARules: array of string; const ALines: array of Integer): TArray<TRuleFinding>;
var
  I: Integer;
begin
  SetLength(Result, Length(ARules));
  for I := 0 to High(ARules) do
  begin
    Result[I] := Finding(ARules[I], ALines[I], ARules[I] = cSafeRule);
  end;
end;

{ TLinterBaselineRunTests }

procedure TLinterBaselineRunTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBaselineRun' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src'));
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'U.pas'), cText);
  FBaselineFile := TPath.Combine(FFolder, 'atlas-baseline.json');
  FOutput := TPath.Combine(FFolder, 'bericht.json');
end;

procedure TLinterBaselineRunTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FBaselineFile := '';
  FOutput := '';
  TAtlasLocale.Use(FLanguage);
end;

function ReportOptions(const AOutput: string; APrune: Boolean): TCommandLineOptions;
begin
  Result := Default(TCommandLineOptions);
  Result.BaselineReport := not APrune;
  Result.PruneBaseline := APrune;
  Result.CheckFormat := TFindingsFormat.Json;
  Result.OutputFile := AOutput;
end;

procedure TLinterBaselineRunTests.ValidOptionsHaveNoError;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := Default(TCommandLineOptions);
  Assert.AreEqual('', TLinterBaselineRun.OptionError(mOptions));
  Assert.AreEqual('', TLinterBaselineRun.OptionError(ReportOptions('', False)));
  Assert.AreEqual('', TLinterBaselineRun.OptionError(ReportOptions('', True)));
end;

procedure TLinterBaselineRunTests.ExclusiveWithOtherReportsAndEachOther;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := ReportOptions('', False);
  mOptions.PruneBaseline := True;
  Assert.IsTrue(TLinterBaselineRun.OptionError(mOptions) <> '');
  mOptions := ReportOptions('', False);
  mOptions.Metrics := True;
  Assert.IsTrue(TLinterBaselineRun.OptionError(mOptions) <> '');
  mOptions := ReportOptions('', True);
  mOptions.UpdateBaseline := True;
  Assert.IsTrue(TLinterBaselineRun.OptionError(mOptions) <> '');
  mOptions := ReportOptions('', True);
  mOptions.SuppressionPatterns := True;
  Assert.IsTrue(TLinterBaselineRun.OptionError(mOptions) <> '');
end;

procedure TLinterBaselineRunTests.SarifIsNotAFormatOfTheReport;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := ReportOptions('', False);
  mOptions.CheckFormat := TFindingsFormat.Sarif;
  Assert.IsTrue(TLinterBaselineRun.OptionError(mOptions) <> '');
  mOptions.CheckFormat := TFindingsFormat.Text;
  Assert.AreEqual('', TLinterBaselineRun.OptionError(mOptions));
end;

procedure TLinterBaselineRunTests.StartFailsWithoutABaseline;
var
  mRun: TLinterBaselineRun;
begin
  Assert.IsFalse(TLinterBaselineRun.Start(ReportOptions('', False), nil, FBaselineFile, Default(TFindingFilter),
    FixOptions, mRun));
  Assert.IsTrue(mRun = nil);
end;

procedure TLinterBaselineRunTests.WantsOnlyFilesWithEntries;
var
  mRun: TLinterBaselineRun;
begin
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, False),
    TRuleBaseline.FromJson(TRuleBaseline.Build([Source('Src/U.pas', FindingsOf(['magic-number'], [5]))])),
    FBaselineFile, Default(TFindingFilter), FixOptions, mRun));
  try
    Assert.IsTrue(mRun.Wants('Src/U.pas'));
    Assert.IsTrue(mRun.Wants('src\u.pas'));
    Assert.IsFalse(mRun.Wants('Src/V.pas'));
  finally
    mRun.Free;
  end;
end;

procedure TLinterBaselineRunTests.ReportCountsEntriesFixableAndAbsent;
var
  mBaseline: IRuleBaseline;
  mRun: TLinterBaselineRun;
  mJson: string;
begin
  mBaseline := TRuleBaseline.FromJson(TRuleBaseline.Build([Source('Src/U.pas',
    FindingsOf([cSafeRule, 'magic-number', 'magic-number'], [5, 5, 9]))]));
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, False), mBaseline, FBaselineFile,
    Default(TFindingFilter), FixOptions, mRun));
  try
    // Eine der beiden Zahlen ist verschwunden, die sichere Korrektur steht noch.
    mRun.Add('Src/U.pas', cText, TFindingScopeReader.FromText(cText), FindingsOf([cSafeRule, 'magic-number'], [5, 5]));
    Assert.AreEqual(TFindingsOutput.cExitClean, mRun.Finish(FFolder));
  finally
    mRun.Free;
  end;
  mJson := TFile.ReadAllText(FOutput);
  Assert.Contains(mJson, '"entries":3,"fixable":1,"absent":1,"compiler":0,"files":1');
  Assert.Contains(mJson, '{"rule":"empty-except","entries":1,"fixable":1,"withFix":1,"absent":0,"files":1,');
  Assert.Contains(mJson, '{"rule":"magic-number","entries":2,"fixable":0,"withFix":0,"absent":1,"files":1,');
end;

procedure TLinterBaselineRunTests.ReportListsEntriesOfMissingFiles;
var
  mRun: TLinterBaselineRun;
  mJson: string;
begin
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, False),
    TRuleBaseline.FromJson(TRuleBaseline.Build([Source('Src/Gone.pas', FindingsOf(['magic-number'], [5])),
      Source('Src/U.pas', FindingsOf(['magic-number'], [5]))])), FBaselineFile, Default(TFindingFilter), FixOptions,
    mRun));
  try
    mRun.Add('Src/U.pas', cText, TFindingScopeReader.FromText(cText), FindingsOf(['magic-number'], [5]));
    mRun.Finish(FFolder);
  finally
    mRun.Free;
  end;
  mJson := TFile.ReadAllText(FOutput);
  Assert.Contains(mJson, '"entries":2,"fixable":0,"absent":1');
  Assert.Contains(mJson, '"path":"Src/Gone.pas"');
end;

procedure TLinterBaselineRunTests.ReportKeepsCompilerEntriesApart;
var
  mRun: TLinterBaselineRun;
  mJson: string;
begin
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, False),
    TRuleBaseline.FromJson(TRuleBaseline.ReplaceCompiler(nil, [Source('Src/U.pas',
      FindingsOf(['w1035', 'h2164'], [5, 9]))]).Json), FBaselineFile, Default(TFindingFilter), FixOptions, mRun));
  try
    mRun.Add('Src/U.pas', cText, TFindingScopeReader.FromText(cText), nil);
    mRun.Finish(FFolder);
  finally
    mRun.Free;
  end;
  mJson := TFile.ReadAllText(FOutput);
  Assert.Contains(mJson, '"entries":0,"fixable":0,"absent":0,"compiler":2,"files":0');
end;

procedure TLinterBaselineRunTests.PruneWritesTheSmallerBaseline;
var
  mBaseline: IRuleBaseline;
  mRun: TLinterBaselineRun;
  mNew: IRuleBaseline;
begin
  mBaseline := TRuleBaseline.FromJson(TRuleBaseline.Build([Source('Src/U.pas',
    FindingsOf(['magic-number', 'magic-number', cSafeRule], [5, 9, 5]))]));
  TFile.WriteAllText(FBaselineFile, TRuleBaseline.Build([Source('Src/U.pas',
    FindingsOf(['magic-number', 'magic-number', cSafeRule], [5, 9, 5]))]));
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, True), mBaseline, FBaselineFile,
    Default(TFindingFilter), FixOptions, mRun));
  try
    // Die Zahl in TFoo.B und die sichere Korrektur sind behoben.
    mRun.Add('Src/U.pas', cText, TFindingScopeReader.FromText(cText), FindingsOf(['magic-number'], [5]));
    Assert.AreEqual(TFindingsOutput.cExitClean, mRun.Finish(FFolder));
  finally
    mRun.Free;
  end;
  mNew := TRuleBaseline.FromJson(TFile.ReadAllText(FBaselineFile));
  Assert.AreEqual(1, Integer(mNew.Count));
  Assert.AreEqual<TBaselineState>(TBaselineState.Unchanged,
    mNew.Classify('Src/U.pas', cText, TFindingScopeReader.FromText(cText), FindingsOf(['magic-number'], [5]))[0].State);
end;

procedure TLinterBaselineRunTests.PruneWithoutAbsentEntriesLeavesTheFile;
var
  mBaseline: IRuleBaseline;
  mRun: TLinterBaselineRun;
begin
  mBaseline := TRuleBaseline.FromJson(TRuleBaseline.Build([Source('Src/U.pas',
    FindingsOf(['magic-number'], [5]))]));
  TFile.WriteAllText(FBaselineFile, 'unverändert');
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, True), mBaseline, FBaselineFile,
    Default(TFindingFilter), FixOptions, mRun));
  try
    mRun.Add('Src/U.pas', cText, TFindingScopeReader.FromText(cText), FindingsOf(['magic-number'], [5]));
    mRun.Finish(FFolder);
  finally
    mRun.Free;
  end;
  Assert.AreEqual('unverändert', TFile.ReadAllText(FBaselineFile));
end;

procedure TLinterBaselineRunTests.PruneRemovesEntriesOfMissingFiles;
var
  mRun: TLinterBaselineRun;
  mNew: IRuleBaseline;
begin
  TFile.WriteAllText(FBaselineFile, 'alt');
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, True),
    TRuleBaseline.FromJson(TRuleBaseline.Build([Source('Src/Gone.pas', FindingsOf(['magic-number'], [5])),
      Source('Src/U.pas', FindingsOf(['magic-number'], [5]))])), FBaselineFile, Default(TFindingFilter), FixOptions,
    mRun));
  try
    mRun.Add('Src/U.pas', cText, TFindingScopeReader.FromText(cText), FindingsOf(['magic-number'], [5]));
    mRun.Finish(FFolder);
  finally
    mRun.Free;
  end;
  mNew := TRuleBaseline.FromJson(TFile.ReadAllText(FBaselineFile));
  Assert.AreEqual(1, Integer(mNew.Count));
  Assert.AreEqual(0, Integer(mNew.CountOf('Src/Gone.pas')));
end;

procedure TLinterBaselineRunTests.PruneKeepsEntriesOfCheckedUmlautPaths;
var
  mRun: TLinterBaselineRun;
begin
  // Keine der beiden Dateien liegt auf der Platte: Nur der Vergleich mit den geprüften Pfaden schützt die Einträge.
  TFile.WriteAllText(FBaselineFile, 'unverändert');
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, True),
    TRuleBaseline.FromJson(TRuleBaseline.Build([Source('Src/GRÖSSE.pas', FindingsOf(['magic-number'], [5]))])),
    FBaselineFile, Default(TFindingFilter), FixOptions, mRun));
  try
    mRun.Add('Src/Grösse.pas', cText, TFindingScopeReader.FromText(cText), FindingsOf(['magic-number'], [5]));
    mRun.Finish(FFolder);
  finally
    mRun.Free;
  end;
  Assert.AreEqual('unverändert', TFile.ReadAllText(FBaselineFile));
end;

procedure TLinterBaselineRunTests.PruneAnswersWithCountersAsJson;
var
  mRun: TLinterBaselineRun;
begin
  TFile.WriteAllText(FBaselineFile, 'alt');
  Assert.IsTrue(TLinterBaselineRun.Start(ReportOptions(FOutput, True),
    TRuleBaseline.FromJson(TRuleBaseline.Build([Source('Src/U.pas', FindingsOf(['magic-number', 'magic-number'],
      [5, 9]))])), FBaselineFile, Default(TFindingFilter), FixOptions, mRun));
  try
    mRun.Add('Src/U.pas', cText, TFindingScopeReader.FromText(cText), FindingsOf(['magic-number'], [5]));
    mRun.Finish(FFolder);
  finally
    mRun.Free;
  end;
  Assert.Contains(TFile.ReadAllText(FOutput), '"total": 1, "files": 1, "added": 0, "removed": 1, "unchanged": 1');
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterBaselineRunTests);

end.
