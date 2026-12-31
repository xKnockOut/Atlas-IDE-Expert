unit Rules.Internals.Builtin.ProjectDefineScope.Tests;

// Regel project-define-scope (#3482): {$DEFINE} und Compilerschalter in der .dpr gelten nicht für die Units.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectDefineScopeTests = class
  public
    [Test]
    procedure DefineTestedInUnits;
    [Test]
    procedure FixMovesToProjectOptions;
    [Test]
    procedure DefinedInIfExpression;
    [Test]
    procedure DefineInProjectOptionsSilent;
    [Test]
    procedure DefineOnlyUsedInDprSilent;
    [Test]
    procedure SwitchesAsHint;
    [Test]
    procedure CasesOptionLimits;
    [Test]
    procedure UnitsAndInactiveSilent;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.InactiveRegions,
  Rules.Contract,
  Rules.Internals.Builtin.ProjectDefineScope,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cHaupt = 'unit Haupt;'#13#10'interface'#13#10'implementation'#13#10'{$IFDEF KASSE_DEMO}'#13#10 +
    'const cDemo = True;'#13#10'{$ENDIF}'#13#10'end.';
  cKunden = 'unit Kunden;'#13#10'interface'#13#10'implementation'#13#10'{$IF Defined(KASSE_DEMO) and ' +
    'not Defined(X)}'#13#10'{$IFEND}'#13#10'end.';
  cProject =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <MainSource>Kasse.dpr</MainSource>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '        <Base>true</Base>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '        <DCC_Define>ANDERS;$(DCC_Define)</DCC_Define>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '        <DCCReference Include="Haupt.pas"/>'#13#10 +
    '        <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10 +
    '    </ItemGroup>'#13#10 +
    '</Project>';

function Dpr(const ADirectives: string): string;
begin
  Result := 'program Kasse;'#13#10'uses'#13#10'  Haupt in ''Haupt.pas'','#13#10'  Kunden in ''Kunden.pas'';' +
    #13#10 + ADirectives + '{$R *.res}'#13#10'begin'#13#10'end.';
end;

function Run(const AText, AConfig, AProject: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := 'C:\P\Kasse.dpr';
  mContext.RelativePath := 'Kasse.dpr';
  mContext.Text := AText;
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  mContext.ReadFile :=
    function(const AName: string; out AData: TBytes): Boolean
    var
      mText: string;
    begin
      mText := '';
      if SameText(AName, 'Haupt.pas') then
        mText := cHaupt
      else if SameText(AName, 'Kunden.pas') then
        mText := cKunden
      else if SameText(AName, 'Kasse.dproj') then
        mText := AProject;
      Result := mText <> '';
      AData := TEncoding.UTF8.GetBytes(mText);
    end;
  Result := TRuleAssert.ContextFindings(TProjectDefineScopeRule.Create, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

{ TProjectDefineScopeTests }

procedure TProjectDefineScopeTests.DefineTestedInUnits;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Dpr('{$DEFINE KASSE_DEMO}'#13#10), '', '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cProjectDefineScopeRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('KASSE_DEMO ist nur für Kasse.dpr definiert, aber Haupt.pas, Kunden.pas prüfen es mit {$IFDEF}. ' +
    'In den Projektoptionen definieren.', mFindings[0].Message);
  Assert.AreEqual(4, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)), 'ohne .dproj keine Korrektur');
  mFindings := nil;
end;

procedure TProjectDefineScopeTests.FixMovesToProjectOptions;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Run(Dpr('{$DEFINE KASSE_DEMO}'#13#10), '', cProject);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('KASSE_DEMO in die Projektoptionen (DCC_Define in Kasse.dproj) verschieben', mFix.Title);
  Assert.AreEqual('', mFix.Edits[0].NewText);
  Assert.AreEqual(4, mFix.Edits[0].Range.StartPos.Line, 'ganze Zeile');
  Assert.AreEqual(5, mFix.Edits[0].Range.EndPos.Line);
  Assert.AreEqual(1, Integer(Length(mFix.OtherFiles)));
  Assert.IsTrue(mFix.OtherFiles[0].Edits[0].NewText.Contains('KASSE_DEMO'), mFix.OtherFiles[0].Edits[0].NewText);
  Assert.AreEqual(cProject, mFix.OtherFiles[0].BaseText);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectDefineScopeTests.DefinedInIfExpression;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(StringReplace(Dpr('{$DEFINE X}'#13#10), '  Haupt in ''Haupt.pas'','#13#10, '', []), '', '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(mFindings[0].Message.Contains('aber Kunden.pas prüfen'), mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectDefineScopeTests.DefineInProjectOptionsSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Dpr('{$DEFINE KASSE_DEMO}'#13#10), '', StringReplace(cProject, 'ANDERS', 'KASSE_DEMO', []));
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectDefineScopeTests.DefineOnlyUsedInDprSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(Dpr('{$DEFINE NUR_HIER}'#13#10'{$IFDEF NUR_HIER}{$ENDIF}'#13#10), '', ''))));
end;

procedure TProjectDefineScopeTests.SwitchesAsHint;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Dpr('{$R+}'#13#10'{$OPTIMIZATION OFF}'#13#10), '', '');
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('{$R+} gilt nur für Kasse.dpr, nicht für die Units des Projekts; in den Projektoptionen einstellen.',
    mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(0, Integer(Length(Run(Dpr('{$R Extra.res}'#13#10), '', ''))), 'Ressource ist kein Schalter');
  mFindings := nil;
end;

procedure TProjectDefineScopeTests.CasesOptionLimits;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Dpr('{$DEFINE KASSE_DEMO}'#13#10'{$R+}'#13#10),
    '{"rules":{"project-define-scope":{"cases":["switches"]}}}', '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(mFindings[0].Message.StartsWith('{$R+}'), mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectDefineScopeTests.UnitsAndInactiveSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(Dpr('{$IFDEF NIE}{$DEFINE KASSE_DEMO}{$ENDIF}'#13#10), '', ''))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TProjectDefineScopeRule.Create,
    'unit U;'#13#10'interface'#13#10'{$DEFINE KASSE_DEMO}'#13#10'implementation'#13#10'end.'))));
end;

procedure TProjectDefineScopeTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cProjectDefineScopeRuleId));
end;

end.
