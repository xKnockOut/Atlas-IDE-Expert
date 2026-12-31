unit Shell.Composition.RuleGaps.Tests;

// Befehl atlas.server.ruleGaps der Komposition (#3933): Befunde der Editor-Prüfung mit Zeile ab 1, Prüfung aus,
// Speicher auf der Platte, nur Zahlen im Log, Anmelden des Befehls.

interface

uses
  DUnitX.TestFramework,
  Rules.Contract.CheckContext,
  Atlas.Common.Index.Contract,
  Shell.Composition.RuleGaps;

type
  [TestFixture]
  TShellRuleGapsTests = class
  private
    FFolder: string;
    FRulesOn: Boolean;
    FRuleOff: Boolean;
    FIndex: ISymbolIndex;
    /// <summary>Umfeld mit der Regel empty-except und dem Index FIndex; bei FRulesOn = False ohne Regeln, bei FRuleOff
    /// mit ausgeschalteter Regel.</summary>
    function RuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    function Services: TShellRuleGapServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Befund mit Regel, Datei und Zeile ab 1.</summary>
    [Test]
    procedure FindingsStartAtLineOne;
    /// <summary>Prüfung aus oder andere Dateiart: keine Befunde und False.</summary>
    [Test]
    procedure NoFindingsWithoutRules;
    /// <summary>Projekte oder Index laden noch: False, denn Regeln über mehrere Units schweigen so lange.</summary>
    [Test]
    procedure NoFindingsBeforeIndexIsComplete;
    /// <summary>Syntaxfehler des Parsers zählen als Befund der Regel syntax; dcc meldet sie als E2029 und Ähnliches.
    /// </summary>
    [Test]
    procedure SyntaxErrorIsFinding;
    /// <summary>Im Projekt ausgeschaltete Regeln stehen in OffRules.</summary>
    [Test]
    procedure SwitchedOffRuleIsNamed;
    /// <summary>Lässt sich der Speicher nicht schreiben, nennt die Antwort die Datei.</summary>
    [Test]
    procedure WriteFailureNamesStore;
    /// <summary>Der Befehl läuft nebenläufig: Ein Abgleich hält keine Eingabe auf.</summary>
    [Test]
    procedure CommandRunsConcurrently;
    /// <summary>collect legt den Speicher an, list liest ihn wieder.</summary>
    [Test]
    procedure StoreSurvivesRuns;
    /// <summary>Der Befehl steht in den Fähigkeiten des Servers.</summary>
    [Test]
    procedure FeatureRegistersCommand;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Compiler.RuleGapScan,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Index.SymbolIndex,
  Rules.Internals.Builtin,
  Lsp.Adapters.Commands,
  Lsp.Adapters.RuleGaps,
  Shell.Composition.DfmPropertyRules,
  Atlas.Tests.TempFolder,
  Atlas.Common.JsonRpc.Contract.Commands,
  Rules.Internals.CheckContext;

const
  cRule = 'empty-except';
  cSource = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'  try'#13#10 +
    '    Beep;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.';

function OwnText(const AFileName: string; out AText: string): Boolean;
begin
  AText := cSource;
  Result := True;
end;

/// <summary>Antwort des angemeldeten Befehls; der Aufrufer übernimmt sie.</summary>
function Answer(const AServices: TShellRuleGapServices; const AArguments: TJSONArray): TJSONValue;
var
  mCommands: TLspCommands;
  mFeature: IServerCommandFeature;
begin
  mCommands := TLspCommands.Create;
  try
    mFeature := TShellRuleGaps.NewFeature(AServices);
    mFeature.RegisterCommands(mCommands);
    Result := mCommands.Execute(TLspRuleGaps.cCommand, AArguments);
  finally
    mCommands.Free;
  end;
end;

{ TShellRuleGapsTests }

procedure TShellRuleGapsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-rulegaps-' + IntToStr(Random(MaxInt)));
  ForceDirectories(FFolder);
  FRulesOn := True;
  FRuleOff := False;
  FIndex := TSymbolIndex.Create;
end;

procedure TShellRuleGapsTests.TearDown;
begin
  FIndex := nil;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function TShellRuleGapsTests.RuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
begin
  AContext := Default(TRuleCheckContext);
  AContext.RelativePath := 'U.pas';
  AContext.Services.Index := FIndex;
  if FRuleOff then
  begin
    SetLength(AContext.Settings.Rules, 1);
    AContext.Settings.Rules[0].Id := cRule;
    AContext.Settings.Rules[0].Severity := TRuleSeverity.Off;
  end;
  if FRulesOn then
  begin
    AContext.Rules := TShellDfmPropertyRules.RulesWithId(BuiltinRules, cRule);
  end;
  Result := True;
end;

function TShellRuleGapsTests.Services: TShellRuleGapServices;
begin
  Result := Default(TShellRuleGapServices);
  Result.Logger := TLogger.Create;
  Result.ReadText := OwnText;
  Result.RuleContextFor := RuleContextFor;
  Result.StoreFile := TPath.Combine(FFolder, 'regelluecken.json');
end;

procedure TShellRuleGapsTests.FindingsStartAtLineOne;
var
  mCheck: TRuleGapCheck;
begin
  Assert.IsTrue(TShellRuleGaps.Findings(Services, 'C:\Src\U.pas', cSource, mCheck));
  Assert.AreEqual(1, Integer(Length(mCheck.Findings)));
  Assert.AreEqual(cRule, mCheck.Findings[0].RuleId);
  Assert.AreEqual('C:\Src\U.pas', mCheck.Findings[0].FileName);
  Assert.AreEqual(8, mCheck.Findings[0].Line);
end;

procedure TShellRuleGapsTests.NoFindingsWithoutRules;
var
  mCheck: TRuleGapCheck;
begin
  Assert.IsFalse(TShellRuleGaps.Findings(Services, 'C:\Src\U.rc', cSource, mCheck), 'Ressource');
  FRulesOn := False;
  Assert.IsFalse(TShellRuleGaps.Findings(Services, 'C:\Src\U.pas', cSource, mCheck), 'Prüfung aus');
end;

procedure TShellRuleGapsTests.NoFindingsBeforeIndexIsComplete;
var
  mCheck: TRuleGapCheck;
begin
  FIndex := nil;
  Assert.IsFalse(TShellRuleGaps.Findings(Services, 'C:\Src\U.pas', cSource, mCheck));
end;

procedure TShellRuleGapsTests.SyntaxErrorIsFinding;
var
  mCheck: TRuleGapCheck;
begin
  Assert.IsTrue(TShellRuleGaps.Findings(Services, 'C:\Src\U.pas',
    'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'  if then'#13#10 +
    'end;'#13#10'end.', mCheck));
  Assert.IsTrue(Length(mCheck.Findings) > 0);
  Assert.AreEqual('syntax', mCheck.Findings[0].RuleId);
  Assert.AreEqual(6, mCheck.Findings[0].Line);
end;

procedure TShellRuleGapsTests.SwitchedOffRuleIsNamed;
var
  mCheck: TRuleGapCheck;
begin
  Assert.IsTrue(TShellRuleGaps.Findings(Services, 'C:\Src\U.pas', cSource, mCheck));
  Assert.AreEqual(0, Integer(Length(mCheck.OffRules)), 'an');
  FRuleOff := True;
  Assert.IsTrue(TShellRuleGaps.Findings(Services, 'C:\Src\U.pas', cSource, mCheck));
  Assert.AreEqual(1, Integer(Length(mCheck.OffRules)), 'aus');
  Assert.AreEqual(cRule, mCheck.OffRules[0]);
end;

procedure TShellRuleGapsTests.WriteFailureNamesStore;
var
  mServices: TShellRuleGapServices;
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mServices := Services;
  // Ein Ordner lässt sich nicht als Datei schreiben.
  mServices.StoreFile := TPath.Combine(FFolder, 'ordner');
  ForceDirectories(mServices.StoreFile);
  mArguments := TJsonRead.ParseArray('[{"action": "clear"}]');
  try
    mAnswer := Answer(mServices, mArguments) as TJSONObject;
    try
      Assert.Contains(TJsonRead.Text(mAnswer, 'error'), mServices.StoreFile);
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TShellRuleGapsTests.CommandRunsConcurrently;
var
  mFeature: IServerCommandFeature;
  mCommands: TLspCommands;
begin
  mCommands := TLspCommands.Create;
  try
    mFeature := TShellRuleGaps.NewFeature(Services);
    mFeature.RegisterCommands(mCommands);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspRuleGaps.cCommand));
  finally
    mCommands.Free;
  end;
end;

procedure TShellRuleGapsTests.StoreSurvivesRuns;
var
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArguments := TJsonRead.ParseArray('[{"action": "collect", "messages": [' +
    '{"code": "E9999", "message": "neu", "file": "C:\\Src\\U.pas", "line": 7}]}]');
  try
    Answer(Services, mArguments).Free;
  finally
    mArguments.Free;
  end;
  mArguments := TJsonRead.ParseArray('[{"action": "list"}]');
  mAnswer := nil;
  try
    mAnswer := Answer(Services, mArguments) as TJSONObject;
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'count'));
    Assert.AreEqual('Beep;', TJsonRead.Text(TJsonRead.Objects(TJsonRead.Objects(mAnswer, 'groups')[0], 'sites')[0],
      'snippet'));
  finally
    mAnswer.Free;
    mArguments.Free;
  end;
end;

procedure TShellRuleGapsTests.FeatureRegistersCommand;
var
  mFeature: IServerCommandFeature;
  mCommands: TLspCommands;
  mCapability: TJSONObject;
begin
  mCapability := nil;
  mCommands := TLspCommands.Create;
  try
    mFeature := TShellRuleGaps.NewFeature(Services);
    mFeature.RegisterCommands(mCommands);
    mCapability := mCommands.Capability;
    Assert.Contains(mCapability.ToJSON, '"' + TLspRuleGaps.cCommand + '"');
  finally
    mCapability.Free;
    mCommands.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellRuleGapsTests);

end.
