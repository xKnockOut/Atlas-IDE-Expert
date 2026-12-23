unit Core.Linter.RuleGaps.Tests;

// Tests von --rule-gaps (#3933): Compilerausgabe gegen ein Ziel, Text, JSON und Issue-Entwurf, Speicher, Exit-Codes.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterRuleGapsTests = class
  private
    FFolder: string;
    FOutput: string;
    /// <summary>APPDATA vor dem Test: Setup lenkt es um, damit die globale settings.json des Benutzers nicht gilt.
    /// </summary>
    FAppData: string;
    FCompilerOutput: string;
    FStore: string;
    function Run(const AArgs: TArray<string>): Integer;
    /// <summary>Wie Run mit dem Ziel ATarget statt dem Ordner Src.</summary>
    function RunTarget(const ATarget: string; const AArgs: TArray<string>): Integer;
    function OutputText: string;
    /// <summary>Exit-Code 3, wenn der Speicher AText enthält, und AText steht danach noch da.</summary>
    procedure CheckStoreIsKept(const AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Meldung ohne Befund im Text; gedeckte und ausgenommene Meldungen nicht.</summary>
    [Test]
    procedure TextNamesGapOnly;
    /// <summary>JSON im Format des Speichers mit der einen Lücke.</summary>
    [Test]
    procedure JsonListsGaps;
    /// <summary>--format markdown: Issue-Entwurf je Code.</summary>
    [Test]
    procedure MarkdownIsIssueDraft;
    /// <summary>--rule-gaps-store: Lücken landen im Speicher, ein zweiter Lauf ersetzt dieselbe Stelle.</summary>
    [Test]
    procedure StoreKeepsOneEntryPerSite;
    /// <summary>Der Speicher nennt volle Pfade: Dasselbe Ziel, relativ aus verschiedenen Ordnern genannt, ergibt
    /// einen Eintrag.</summary>
    [Test]
    procedure RelativeTargetKeepsOneEntryPerSite;
    /// <summary>Abgeschnittener, neuerer oder fremder Speicher: Exit-Code 3, die Datei bleibt; eine leere gilt als
    /// neuer Speicher.</summary>
    [Test]
    procedure UnusableStoreIsNotOverwritten;
    /// <summary>Baseline und Mindestschweregrad nehmen Befunde aus dem Bericht, nicht aus dem Abgleich: Die Regel
    /// meldet dort ja.</summary>
    [Test]
    procedure BaselineAndSeverityMakeNoGaps;
    /// <summary>Fallen des Projekts (compiler.trapCatalog) ordnen einer Meldung ihre Regel zu.</summary>
    [Test]
    procedure ProjectTrapCoversMessage;
    /// <summary>--fail-on-match: Exit-Code 1 bei Lücken, sonst 0.</summary>
    [Test]
    procedure FailOnMatchFollowsGaps;
    /// <summary>Unbekanntes Format, unlesbare Compilerausgabe: Exit-Code 3.</summary>
    [Test]
    procedure BadInputGivesFailure;
    /// <summary>Befehl rule-gaps und --rule-gaps-store ohne Warnung auf der Befehlszeile.</summary>
    [Test]
    procedure CommandLineKnowsRuleGaps;
  end;

implementation

uses
  Atlas.Tests.Files,
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.Json,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapReport,
  Atlas.Common.Findings.Output,
  Core.CommandLine,
  Core.VersionControl.TestSupport,
  Shell.Linter,
  Core.Workspace.Listings;

const
  cUnit =
    'unit Gappy;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10'Rest hinter dem Ende'#13#10;
  // W1011 deckt text-after-final-end, H2077 kennt keine Regel, F2613 ist ausgenommen.
  cCompilerOutput =
    'Gappy.pas(5) Warning: W1011 Text after final ''END.'' - ignored by compiler'#13#10 +
    'Gappy.pas(3) Hint: H2077 Value assigned to ''X'' never used'#13#10 +
    'Gappy.pas(1) Fatal: F2613 Unit ''Foo'' not found.'#13#10;

procedure TLinterRuleGapsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasRuleGaps' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src'));
  FOutput := TPath.Combine(FFolder, 'bericht.txt');
  FCompilerOutput := TPath.Combine(FFolder, 'dcc.txt');
  FStore := TPath.Combine(FFolder, 'regelluecken.json');
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'Gappy.pas'), cUnit);
  TFile.WriteAllText(FCompilerOutput, cCompilerOutput);
  FAppData := RedirectAppData(TPath.Combine(FFolder, 'appdata'));
end;

procedure TLinterRuleGapsTests.TearDown;
begin
  RedirectAppData(FAppData);
  FAppData := '';
  TSharedUnitListings.Clear;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FOutput := '';
  FCompilerOutput := '';
  FStore := '';
end;

function TLinterRuleGapsTests.Run(const AArgs: TArray<string>): Integer;
begin
  Result := RunTarget(TPath.Combine(FFolder, 'Src'), AArgs);
end;

function TLinterRuleGapsTests.RunTarget(const ATarget: string; const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.RuleGaps(TCommandLineOptions.Parse(['--rule-gaps', FCompilerOutput, '--check',
    ATarget] + AArgs + ['--output', FOutput, '--index-cache',
    TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]));
end;

function TLinterRuleGapsTests.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

procedure TLinterRuleGapsTests.TextNamesGapOnly;
begin
  Assert.AreEqual(0, Run([]));
  Assert.IsTrue(OutputText.Contains('H2077'), OutputText);
  Assert.IsTrue(OutputText.Contains('Gappy.pas:3'), OutputText);
  Assert.IsFalse(OutputText.Contains('W1011'), 'gedeckt durch text-after-final-end');
  Assert.IsFalse(OutputText.Contains('F2613'), 'ausgenommen');
end;

procedure TLinterRuleGapsTests.JsonListsGaps;
var
  mGaps: TArray<TRuleGap>;
begin
  Assert.AreEqual(0, Run(['--format', 'json']));
  mGaps := TRuleGapReport.Parse(OutputText);
  Assert.AreEqual(NativeInt(1), NativeInt(Length(mGaps)), OutputText);
  Assert.AreEqual('H2077', mGaps[0].Code);
  Assert.AreEqual(3, mGaps[0].Line);
  Assert.AreEqual('implementation', mGaps[0].Snippet, 'Ausschnitt aus der Datei');
end;

procedure TLinterRuleGapsTests.MarkdownIsIssueDraft;
begin
  Assert.AreEqual(0, Run(['--format', 'markdown']));
  Assert.IsTrue(OutputText.StartsWith('## H2077'), OutputText);
end;

procedure TLinterRuleGapsTests.StoreKeepsOneEntryPerSite;
begin
  Assert.AreEqual(0, Run(['--rule-gaps-store', FStore]));
  Assert.AreEqual(0, Run(['--rule-gaps-store', FStore]));
  Assert.AreEqual(NativeInt(1), NativeInt(Length(TRuleGapReport.Parse(TTestData.TextOrEmpty(FStore)))));
  Assert.AreEqual(TRuleGapReport.cFormat, TJsonRead.FormatOf(TTestData.TextOrEmpty(FStore)));
end;

procedure TLinterRuleGapsTests.RelativeTargetKeepsOneEntryPerSite;
var
  mBefore: string;
  mGaps: TArray<TRuleGap>;
begin
  mBefore := GetCurrentDir;
  try
    SetCurrentDir(FFolder);
    Assert.AreEqual(0, RunTarget('Src', ['--rule-gaps-store', FStore]), 'aus dem Ordner darüber');
    SetCurrentDir(TPath.Combine(FFolder, 'Src'));
    Assert.AreEqual(0, RunTarget('.', ['--rule-gaps-store', FStore]), 'aus dem Ordner selbst');
    Assert.AreEqual(0, RunTarget('Gappy.pas', ['--rule-gaps-store', FStore]), 'nur die Datei');
  finally
    SetCurrentDir(mBefore);
  end;
  Assert.AreEqual(0, Run(['--rule-gaps-store', FStore]), 'voller Pfad');
  mGaps := TRuleGapReport.Parse(TTestData.TextOrEmpty(FStore));
  Assert.AreEqual(1, Integer(Length(mGaps)), TTestData.TextOrEmpty(FStore));
  Assert.IsTrue(TPath.IsPathRooted(mGaps[0].FileName), mGaps[0].FileName);
end;

procedure TLinterRuleGapsTests.CheckStoreIsKept(const AText: string);
begin
  TFile.WriteAllText(FStore, AText);
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--rule-gaps-store', FStore]), AText);
  Assert.AreEqual(AText, TTestData.TextOrEmpty(FStore));
end;

procedure TLinterRuleGapsTests.UnusableStoreIsNotOverwritten;
begin
  CheckStoreIsKept('{"format": 1, "gaps": [{"code": "E2010", "file": "C:\\Andere.pas"');
  CheckStoreIsKept('{"format": 2, "gaps": [{"code": "E2010", "file": "C:\\Andere.pas"}]}');
  CheckStoreIsKept('Notizen');
  TFile.WriteAllText(FStore, '');
  Assert.AreEqual(0, Run(['--rule-gaps-store', FStore]), 'leere Datei');
  Assert.AreEqual(1, Integer(Length(TRuleGapReport.Parse(TTestData.TextOrEmpty(FStore)))));
end;

procedure TLinterRuleGapsTests.BaselineAndSeverityMakeNoGaps;
begin
  Assert.AreEqual(0, Run(['--min-severity', 'error']));
  Assert.IsFalse(OutputText.Contains('W1011'), 'Mindestschweregrad: ' + OutputText);
  Assert.IsTrue(OutputText.Contains('H2077'), OutputText);
  Assert.AreEqual(0, TLinterShell.Run(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--update-baseline', '--no-index'])));
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, 'Src' + PathDelim + 'atlas-baseline.json')), 'Baseline');
  Assert.AreEqual(0, Run([]));
  Assert.IsFalse(OutputText.Contains('W1011'), 'Baseline: ' + OutputText);
  Assert.IsTrue(OutputText.Contains('H2077'), OutputText);
end;

procedure TLinterRuleGapsTests.ProjectTrapCoversMessage;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'atlas.json'),
    '{"compiler": {"trapCatalog": "fallen.json"}}');
  // Nur eine Falle mit Merkmal (names) nennt ihre Regel.
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'fallen.json'), '{"traps": [{"id": "eigene", ' +
    '"codes": ["H2077"], "names": ["X"], "rule": "text-after-final-end", "title": "T", "reason": "R", "fix": "F"}]}');
  Assert.AreEqual(0, Run([]));
  Assert.IsFalse(OutputText.Contains('H2077'), OutputText);
end;

procedure TLinterRuleGapsTests.FailOnMatchFollowsGaps;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitFindings), Run(['--fail-on-match']));
  TFile.WriteAllText(FCompilerOutput, 'Gappy.pas(5) Warning: W1011 Text after final ''END.'' - ignored by compiler');
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--fail-on-match']));
end;

procedure TLinterRuleGapsTests.BadInputGivesFailure;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--format', 'csv']));
  TFile.Delete(FCompilerOutput);
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run([]));
end;

procedure TLinterRuleGapsTests.CommandLineKnowsRuleGaps;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--rule-gaps', 'dcc.txt', '--rule-gaps-store', 'luecken.json', '--check',
    '.']);
  Assert.AreEqual('dcc.txt', mOptions.RuleGapsFile);
  Assert.AreEqual('luecken.json', mOptions.RuleGapsStore);
  Assert.AreEqual('rule-gaps', mOptions.RunCommand);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterRuleGapsTests);

end.
