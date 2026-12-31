unit Rules.Internals.Builtin.PackageKind.Tests;

// Regel package-kind-mismatch (#3486): Laufzeit- und Entwurfszeit-Package vertauscht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPackageKindTests = class
  public
    [Test]
    procedure RuntimeRequiresDesignIde;
    [Test]
    procedure RemoveFirstRequiresEntry;
    [Test]
    procedure UnitUsesDesignIntf;
    [Test]
    procedure RegisterInRuntimePackage;
    [Test]
    procedure RequiresDesignOnlyPackage;
    [Test]
    procedure UnmarkedAndDesignTimeSilent;
    [Test]
    procedure SwitchedOffAndInactiveSilent;
    [Test]
    procedure CasesOptionLimits;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.InactiveRegions,
  Rules.Contract,
  Rules.Internals.Builtin.PackageKind,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Common.Severity.Contract;

const
  cNames: array[0..4] of string = ('Ctl.pas', 'CtlReg.pas', 'CtlEd.pas', 'CtlDesign.dpk', '..\Basis\Basis.dpk');
  cContents: array[0..4] of string = (
    'unit Ctl;'#13#10'interface'#13#10'uses System.Classes;'#13#10'implementation'#13#10'end.',
    'unit CtlReg;'#13#10'interface'#13#10'procedure Register;'#13#10'implementation'#13#10 +
      'procedure Register;'#13#10'begin'#13#10'end;'#13#10'end.',
    'unit CtlEd;'#13#10'interface'#13#10'implementation'#13#10'uses DesignIntf;'#13#10'end.',
    'package CtlDesign;'#13#10'{$DESIGNONLY}'#13#10'requires rtl;'#13#10'end.',
    'package Basis;'#13#10'{$RUNONLY}'#13#10'requires rtl;'#13#10'end.');

/// <summary>.dpk mit den Direktiven ADirectives, requires ARequires und contains AContains.</summary>
function Dpk(const ADirectives, ARequires, AContains: string): string;
begin
  Result := 'package Controls;'#13#10 + ADirectives + 'requires'#13#10'  ' + ARequires + ';'#13#10 +
    'contains'#13#10'  ' + AContains + ';'#13#10'end.';
end;

function Run(const AText, AConfig: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := 'C:\P\Controls.dpk';
  mContext.RelativePath := 'Controls.dpk';
  mContext.Text := AText;
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  mContext.ReadFile :=
    function(const AName: string; out AData: TBytes): Boolean
    var
      mIndex: Integer;
    begin
      for mIndex := Low(cNames) to High(cNames) do
      begin
        if SameText(AName, cNames[mIndex]) then
        begin
          AData := TEncoding.UTF8.GetBytes(cContents[mIndex]);
          Exit(True);
        end;
      end;
      AData := nil;
      Result := False;
    end;
  Result := TRuleAssert.ContextFindings(TPackageKindMismatchRule.Create, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

{ TPackageKindTests }

procedure TPackageKindTests.RuntimeRequiresDesignIde;
var
  mText: string;
  mFindings: TArray<TRuleFinding>;
begin
  mText := Dpk('{$RUNONLY}'#13#10, 'rtl, vcl, designide', 'Ctl in ''Ctl.pas''');
  mFindings := Run(mText, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cPackageKindMismatchRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('Controls ist ein Laufzeit-Package ({$RUNONLY}), requiret aber designide aus der IDE; außerhalb ' +
    'der IDE lädt es nicht.', mFindings[0].Message);
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('designide aus requires entfernen', mFindings[0].Fixes[0].Title);
  Assert.IsTrue(mFindings[0].Fixes[0].Safe);
  Assert.AreEqual(StringReplace(mText, ', designide;', ';', []), TTestEdits.ApplyFix(mText, mFindings[0].Fixes[0]));
  mFindings := nil;
end;

procedure TPackageKindTests.RemoveFirstRequiresEntry;
var
  mText: string;
  mFindings: TArray<TRuleFinding>;
begin
  mText := Dpk('{$RUNONLY ON}'#13#10, 'designide, rtl', 'Ctl in ''Ctl.pas''');
  mFindings := Run(mText, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(StringReplace(mText, 'designide, rtl', 'rtl', []), TTestEdits.ApplyFix(mText,
    mFindings[0].Fixes[0]));
  // Einziger Eintrag oder Kommentar dazwischen: keine Korrektur.
  mFindings := Run(Dpk('{$RUNONLY}'#13#10, 'designide', 'Ctl in ''Ctl.pas'''), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  mFindings := Run(Dpk('{$RUNONLY}'#13#10, 'designide, { IDE } rtl', 'Ctl in ''Ctl.pas'''), '');
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  mFindings := nil;
end;

procedure TPackageKindTests.UnitUsesDesignIntf;
var
  mFindings: TArray<TRuleFinding>;
  mMessages: string;
begin
  mFindings := Run(Dpk('{$RUNONLY}'#13#10, 'rtl, designide', 'Ctl in ''Ctl.pas'', CtlEd in ''CtlEd.pas'''), '');
  mMessages := TRuleAssert.LineMessages(mFindings);
  Assert.AreEqual(2, Integer(Length(mFindings)), mMessages);
  Assert.IsTrue(mMessages.Contains('1: Controls ist ein Laufzeit-Package ({$RUNONLY}), aber CtlEd bindet DesignIntf ' +
    'aus der IDE ein.'), mMessages);
  // designide wird gebraucht: keine Korrektur.
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)) + Integer(Length(mFindings[1].Fixes)));
  mFindings := nil;
end;

procedure TPackageKindTests.RegisterInRuntimePackage;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Dpk('{$RUNONLY}'#13#10, 'rtl', 'CtlReg in ''CtlReg.pas'''), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Controls ist ein Laufzeit-Package ({$RUNONLY}), aber CtlReg hat eine Register-Prozedur; die IDE ' +
    'installiert es nie.', mFindings[0].Message);
  Assert.AreEqual(1, mFindings[0].Range.StartPos.Line);
  mFindings := nil;
end;

procedure TPackageKindTests.RequiresDesignOnlyPackage;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Dpk('', 'rtl, CtlDesign, Basis', 'Ctl in ''Ctl.pas'''), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Controls ist kein Entwurfszeit-Package, requiret aber das Entwurfszeit-Package CtlDesign ' +
    '({$DESIGNONLY}); Anwendungen mit Laufzeit-Packages starten damit nicht.', mFindings[0].Message);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Line);
  // Ein Entwurfszeit-Package darf andere Entwurfszeit-Packages requiren.
  Assert.AreEqual(0, Integer(Length(Run(Dpk('{$DESIGNONLY}'#13#10, 'rtl, CtlDesign', 'Ctl in ''Ctl.pas'''), ''))));
  mFindings := nil;
end;

procedure TPackageKindTests.UnmarkedAndDesignTimeSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(Dpk('', 'rtl, designide', 'CtlEd in ''CtlEd.pas'', CtlReg in ''CtlReg.pas'''),
    ''))));
  Assert.AreEqual(0, Integer(Length(Run(Dpk('{$DESIGNONLY}'#13#10, 'rtl, designide',
    'CtlEd in ''CtlEd.pas'', CtlReg in ''CtlReg.pas'''), ''))));
end;

procedure TPackageKindTests.SwitchedOffAndInactiveSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(Dpk('{$RUNONLY OFF}'#13#10, 'rtl, designide', 'Ctl in ''Ctl.pas'''), ''))));
  Assert.AreEqual(0, Integer(Length(Run(Dpk('{$IFDEF NIE}{$RUNONLY}{$ENDIF}'#13#10, 'rtl, designide',
    'Ctl in ''Ctl.pas'''), ''))));
end;

procedure TPackageKindTests.CasesOptionLimits;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Dpk('{$RUNONLY}'#13#10, 'rtl, designide, CtlDesign', 'CtlReg in ''CtlReg.pas'''),
    '{"rules":{"package-kind-mismatch":{"cases":["register"]}}}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(mFindings[0].Message.Contains('Register-Prozedur'), mFindings[0].Message);
  mFindings := nil;
end;

procedure TPackageKindTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cPackageKindMismatchRuleId));
end;

end.
