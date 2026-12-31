unit Rules.Internals.Builtin.ProjectStartup.Tests;

// Regeln memory-manager-not-first (#3481) und application-startup-order (#3483): Programmstart in der .dpr.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectStartupTests = class
  public
    [Test]
    procedure ManagerNotFirst;
    [Test]
    procedure ManagerNotFirstOneLine;
    [Test]
    procedure ManagerFirstSilent;
    [Test]
    procedure ManagerInInactiveBranchSilent;
    [Test]
    procedure ManagerOwnUnitsOption;
    [Test]
    procedure CreateFormAfterRun;
    [Test]
    procedure TaskbarAfterCreateForm;
    [Test]
    procedure StyleAfterCreateForm;
    [Test]
    procedure GoodOrderSilent;
    [Test]
    procedure DataModulesFirstOnlyWithOption;
    [Test]
    procedure ConsoleAndUnitSilent;
    [Test]
    procedure RulesAreRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.InactiveRegions,
  Rules.Contract,
  Rules.Internals.Builtin.ProjectStartup,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cGood =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  FastMM5,'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Vcl.Themes,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt},'#13#10 +
    '  Daten in ''Daten.pas'' {dmDaten: TDataModule};'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Application.Initialize;'#13#10 +
    '  Application.MainFormOnTaskbar := True;'#13#10 +
    '  TStyleManager.TrySetStyle(''Windows10'');'#13#10 +
    '  Application.CreateForm(TdmDaten, dmDaten);'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';

function RunRule(const ARule: IRule; const AFileName, AText, AConfig: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := AFileName;
  mContext.RelativePath := ExtractFileName(AFileName);
  mContext.Text := AText;
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  Result := TRuleAssert.ContextFindings(ARule, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

function Manager(const AText: string): TArray<TRuleFinding>;
begin
  Result := RunRule(TMemoryManagerNotFirstRule.Create, 'C:\P\Kasse.dpr', AText, '');
end;

function Order(const AText: string): TArray<TRuleFinding>;
begin
  Result := RunRule(TApplicationStartupOrderRule.Create, 'C:\P\Kasse.dpr', AText, '');
end;

{ TProjectStartupTests }

procedure TProjectStartupTests.ManagerNotFirst;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Manager(StringReplace(cGood, '  FastMM5,'#13#10'  Vcl.Forms,'#13#10, '  Vcl.Forms,'#13#10 +
    '  FastMM5,'#13#10, []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cMemoryManagerNotFirstRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('FastMM5 muss die erste Unit im uses sein; Vcl.Forms legt vorher schon mit dem ' +
    'Standard-Speichermanager an.', mFindings[0].Message);
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line);
  mFix := mFindings[0].Fixes[0];
  Assert.IsTrue(mFix.Safe);
  Assert.AreEqual('FastMM5 an den Anfang verschieben', mFix.Title);
  Assert.AreEqual(2, Integer(Length(mFix.Edits)));
  Assert.AreEqual('FastMM5,'#13#10'  ', mFix.Edits[0].NewText);
  Assert.AreEqual(2, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFix.Edits[0].Range.StartPos.Character);
  Assert.AreEqual('', mFix.Edits[1].NewText);
  Assert.AreEqual(2, mFix.Edits[1].Range.StartPos.Line, 'ab dem Ende von Vcl.Forms');
  Assert.AreEqual(11, mFix.Edits[1].Range.StartPos.Character);
  Assert.AreEqual(3, mFix.Edits[1].Range.EndPos.Line);
  Assert.AreEqual(9, mFix.Edits[1].Range.EndPos.Character);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectStartupTests.ManagerNotFirstOneLine;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Manager('library Hilfe;'#13#10'uses System.SysUtils, ShareMem;'#13#10'begin'#13#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('ShareMem, ', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := nil;
end;

procedure TProjectStartupTests.ManagerFirstSilent;
begin
  Assert.AreEqual(0, Integer(Length(Manager(cGood))));
  Assert.AreEqual(0, Integer(Length(Manager(StringReplace(cGood, '  FastMM5,'#13#10, '', [])))), 'ohne');
end;

procedure TProjectStartupTests.ManagerInInactiveBranchSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Manager(StringReplace(cGood, '  FastMM5,'#13#10, '  {$IFDEF NIE}'#13#10'  FastMM5,'#13#10 +
    '  {$ENDIF}'#13#10, []));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := Manager(StringReplace(cGood, '  Vcl.Themes,'#13#10, '  {$IFDEF NIE}'#13#10'  FastMM4,'#13#10 +
    '  {$ENDIF}'#13#10, []));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectStartupTests.ManagerOwnUnitsOption;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunRule(TMemoryManagerNotFirstRule.Create, 'C:\P\Kasse.dpr', 'program Kasse;'#13#10 +
    'uses Vcl.Forms, NexMM;'#13#10'begin'#13#10'end.', '{"rules":{"memory-manager-not-first":{"units":["NexMM"]}}}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectStartupTests.CreateFormAfterRun;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Order(StringReplace(cGood, '  Application.Run;'#13#10, '  Application.Run;'#13#10 +
    '  Application.CreateForm(TfrmInfo, frmInfo);'#13#10, []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cApplicationStartupOrderRuleId, mFindings[0].RuleId);
  Assert.AreEqual('frmInfo steht nach Application.Run und wird erst beim Beenden erzeugt.', mFindings[0].Message);
  Assert.AreEqual(15, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(43, mFindings[0].Range.EndPos.Character, 'ohne Semikolon');
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('Vor Application.Run verschieben', mFix.Title);
  Assert.AreEqual('  Application.CreateForm(TfrmInfo, frmInfo);'#13#10, mFix.Edits[0].NewText);
  Assert.AreEqual(14, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual(15, mFix.Edits[1].Range.StartPos.Line);
  Assert.AreEqual(16, mFix.Edits[1].Range.EndPos.Line);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectStartupTests.TaskbarAfterCreateForm;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Order(StringReplace(StringReplace(cGood, '  Application.MainFormOnTaskbar := True;'#13#10, '', []),
    '  Application.Run;', '  Application.MainFormOnTaskbar := True;'#13#10'  Application.Run;', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('MainFormOnTaskbar wird erst nach dem Erzeugen des Hauptformulars gesetzt und wirkt darauf nicht ' +
    'mehr.', mFindings[0].Message);
  Assert.AreEqual('Vor das erste Application.CreateForm verschieben', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(11, mFindings[0].Fixes[0].Edits[0].Range.StartPos.Line, 'vor dem ersten CreateForm');
  mFindings := nil;
end;

procedure TProjectStartupTests.StyleAfterCreateForm;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Order(StringReplace(StringReplace(cGood, '  TStyleManager.TrySetStyle(''Windows10'');'#13#10, '', []),
    '  Application.Run;', '  TStyleManager.TrySetStyle(''Windows10'');'#13#10'  Application.Run;', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Der Stil wird erst nach dem ersten CreateForm gesetzt; schon erzeugte Formulare flackern.',
    mFindings[0].Message);
  mFindings := Order(StringReplace(cGood, '  Application.Run;', '  if True then TStyleManager.SetStyle(''X'');' +
    #13#10'  Application.Run;', []));
  Assert.AreEqual(0, Integer(Length(mFindings)), 'nur am Anweisungsanfang: ' + TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectStartupTests.GoodOrderSilent;
begin
  Assert.AreEqual(0, Integer(Length(Order(cGood))));
end;

procedure TProjectStartupTests.DataModulesFirstOnlyWithOption;
var
  mText: string;
  mFindings: TArray<TRuleFinding>;
begin
  mText := StringReplace(cGood, '  Application.CreateForm(TdmDaten, dmDaten);'#13#10, '', []);
  mText := StringReplace(mText, '  Application.Run;', '  Application.CreateForm(TdmDaten, dmDaten);'#13#10 +
    '  Application.Run;', []);
  Assert.AreEqual(0, Integer(Length(Order(mText))), 'Vorgabe aus');
  mFindings := RunRule(TApplicationStartupOrderRule.Create, 'C:\P\Kasse.dpr', mText,
    '{"rules":{"application-startup-order":{"cases":["datamodules-first"]}}}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Datenmodul dmDaten wird nach dem Formular frmHaupt erzeugt.', mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectStartupTests.ConsoleAndUnitSilent;
begin
  Assert.AreEqual(0, Integer(Length(Order('program Werkzeug;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses System.SysUtils;' +
    #13#10'begin'#13#10'  Writeln(''x'');'#13#10'end.'))));
  Assert.AreEqual(0, Integer(Length(RunRule(TMemoryManagerNotFirstRule.Create, 'C:\P\Haupt.pas',
    'unit Haupt;'#13#10'interface'#13#10'uses Vcl.Forms, FastMM4;'#13#10'implementation'#13#10'end.', ''))));
end;

procedure TProjectStartupTests.RulesAreRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cMemoryManagerNotFirstRuleId));
  Assert.IsTrue(TRuleAssert.IsBuiltin(cApplicationStartupOrderRuleId));
end;

end.
