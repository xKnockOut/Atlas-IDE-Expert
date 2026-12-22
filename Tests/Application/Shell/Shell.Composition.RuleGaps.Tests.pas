unit Shell.Composition.RuleGaps.Tests;

// Befehl atlas.server.ruleGaps der Komposition (#3933): Befunde der Editor-Prüfung mit Zeile ab 1, Prüfung aus,
// Speicher auf der Platte, nur Zahlen im Log, Anmelden des Befehls.

interface

uses
  DUnitX.TestFramework,
  Rules.CheckContext,
  Atlas.Common.Compiler.RuleGaps,
  Shell.Composition.RuleGaps;

type
  [TestFixture]
  TShellRuleGapsTests = class
  private
    FFolder: string;
    FRulesOn: Boolean;
    /// <summary>Umfeld mit der Regel empty-except, bei FRulesOn = False ohne Regeln.</summary>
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
    /// <summary>collect legt den Speicher an, list liest ihn wieder.</summary>
    [Test]
    procedure StoreSurvivesRuns;
    /// <summary>Der Befehl steht in den Fähigkeiten des Servers.</summary>
    [Test]
    procedure AttachRegistersCommand;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Logging.Providers.Logger,
  Rules.Builtin,
  Lsp.Commands,
  Lsp.RuleGaps,
  Shell.Composition.DfmPropertyRules,
  Atlas.Tests.TempFolder;

const
  cSource = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'  try'#13#10 +
    '    Beep;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.';

function OwnText(const AFileName: string; out AText: string): Boolean;
begin
  AText := cSource;
  Result := True;
end;

{ TShellRuleGapsTests }

procedure TShellRuleGapsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-rulegaps-' + IntToStr(Random(MaxInt)));
  ForceDirectories(FFolder);
  FRulesOn := True;
end;

procedure TShellRuleGapsTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function TShellRuleGapsTests.RuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
begin
  AContext := Default(TRuleCheckContext);
  AContext.RelativePath := 'U.pas';
  if FRulesOn then
  begin
    AContext.Rules := TShellDfmPropertyRules.RulesWithId(BuiltinRules, 'empty-except');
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
  mFindings: TArray<TRuleGapFinding>;
begin
  Assert.IsTrue(TShellRuleGaps.Findings(Services, 'C:\Src\U.pas', cSource, mFindings));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('empty-except', mFindings[0].RuleId);
  Assert.AreEqual('C:\Src\U.pas', mFindings[0].FileName);
  Assert.AreEqual(8, mFindings[0].Line);
end;

procedure TShellRuleGapsTests.NoFindingsWithoutRules;
var
  mFindings: TArray<TRuleGapFinding>;
begin
  Assert.IsFalse(TShellRuleGaps.Findings(Services, 'C:\Src\U.rc', cSource, mFindings), 'Ressource');
  FRulesOn := False;
  Assert.IsFalse(TShellRuleGaps.Findings(Services, 'C:\Src\U.pas', cSource, mFindings), 'Prüfung aus');
end;

procedure TShellRuleGapsTests.StoreSurvivesRuns;
var
  mArguments: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArguments := TJsonRead.ParseArray('[{"action": "collect", "messages": [' +
    '{"code": "E9999", "message": "neu", "file": "C:\\Src\\U.pas", "line": 7}]}]');
  try
    TShellRuleGaps.Run(Services, mArguments).Free;
  finally
    mArguments.Free;
  end;
  mArguments := TJsonRead.ParseArray('[{"action": "list"}]');
  mAnswer := nil;
  try
    mAnswer := TShellRuleGaps.Run(Services, mArguments) as TJSONObject;
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'count'));
    Assert.AreEqual('Beep;', TJsonRead.Text(TJsonRead.Objects(TJsonRead.Objects(mAnswer, 'groups')[0], 'sites')[0],
      'snippet'));
  finally
    mAnswer.Free;
    mArguments.Free;
  end;
end;

procedure TShellRuleGapsTests.AttachRegistersCommand;
var
  mCommands: TLspCommands;
  mCapability: TJSONObject;
begin
  mCapability := nil;
  mCommands := TLspCommands.Create;
  try
    TShellRuleGaps.Attach(mCommands, Services);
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
