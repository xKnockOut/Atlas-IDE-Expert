unit Rules.Builtin.Migration.CodePageChar.Tests;

// Tests der Regel codepage-char-constant (#4192): Beispiel aus dem Issue mit Korrektur, dezimale Konstanten und
// Konstanten in Strings, Werte aus dem Bereich $80..$9F (Codepage 1252), vierstellige und kleine Konstanten still,
// AnsiChar-Zusammenhänge still, {$HIGHCHARUNICODE ON}, alte Delphi-Versionen, inaktive Zweige, Abschalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCodePageCharConstantTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure DecimalAndInsideStrings;
    [Test]
    procedure Cp1252RangeKeepsMeaning;
    [Test]
    procedure SafeFormsAreSilent;
    [Test]
    procedure AnsiContextsAreSilent;
    [Test]
    procedure RangesAndOrdinalsAreSilent;
    [Test]
    procedure AnsiRoutinesAndArrayLiteralsReport;
    [Test]
    procedure UnknownTargetFixIsNotSafe;
    [Test]
    procedure HighCharUnicodeSwitch;
    [Test]
    procedure OldDelphiInactiveBranchAndOff;
    [Test]
    procedure CodePageValues;
    [Test]
    procedure Replacements;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Rules.Contract,
  Atlas.Common.Documents.TextChanges,
  Rules.Builtin.Migration.CodePageChar,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

/// <summary>Routine Pruefen mit den Deklarationen ADecls (var-Abschnitt) und den Anweisungen ABody.</summary>
function Routine(const ADecls, ABody: string): string;
begin
  Result := 'unit Texte;'#10'interface'#10'implementation'#10'procedure Pruefen;'#10'var'#10 + ADecls + 'begin'#10 +
    ABody + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TCodePageCharConstantRule.Create, ASource);
end;

function ContextFindings(const ASource, AVersion: string; const AInactive: TArray<TTextRange>):
  TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.Text := ASource;
  mContext.RelativePath := 'Texte.pas';
  mContext.DelphiVersion := AVersion;
  mContext.InactiveRanges := AInactive;
  Result := TRuleAssert.ContextFindings(TCodePageCharConstantRule.Create, mContext, '');
end;

/// <summary>Text nach allen Korrekturen der Befunde.</summary>
function AllFixed(const ASource: string; const AFound: TArray<TRuleFinding>): string;
var
  mEdits: TArray<TTextEdit>;
  mFinding: TRuleFinding;
begin
  mEdits := nil;
  for mFinding in AFound do
  begin
    mEdits := mEdits + mFinding.Fixes[0].Edits;
  end;
  Result := TTextChanges.Apply(ASource, mEdits);
end;

{ TCodePageCharConstantTests }

procedure TCodePageCharConstantTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Routine('  C: Char;'#10'  S: string;'#10,
    '  case C of'#10'    #$E4: S := ''ae'';'#10'    #$F6: S := ''oe'';'#10'    #$DF: S := ''ss'';'#10 +
    '  end;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(3, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.AreEqual(cCodePageCharConstantRuleId, mFound[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFound[0].Severity));
  Assert.AreEqual('Die Zeichenkonstante #$E4 hängt von der Codepage des Rechners ab, auf dem übersetzt wird: dcc ' +
    'liest sie als AnsiChar (unter Codepage 1252 #$00E4, unter anderen ein anderes Zeichen; W1063, doppelte ' +
    'case-Marken E2030).', mFound[0].Message);
  Assert.AreEqual(9, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(4, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(8, mFound[0].Range.EndPos.Character);
  Assert.AreEqual('#$00E4 schreiben', mFound[0].Fixes[0].Title);
  Assert.IsTrue(mFound[0].Fixes[0].Safe);
  mFixed := AllFixed(mSource, mFound);
  Assert.IsTrue(Pos('    #$00E4: S', mFixed) > 0, mFixed);
  Assert.IsTrue(Pos('    #$00DF: S', mFixed) > 0, mFixed);
  Assert.AreEqual(0, Integer(Length(Findings(mFixed))));
end;

procedure TCodePageCharConstantTests.DecimalAndInsideStrings;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Routine('  S: string;'#10, '  S := ''zur''#$FC''ck'' + #228 + #0246;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(3, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.IsTrue(mFound[1].Fixes[0].Safe);
  Assert.AreEqual('  S := ''zur''#$00FC''ck'' + #$00E4 + #$00F6;', AllFixed(mSource, mFound).Split([#10])[7]);
end;

procedure TCodePageCharConstantTests.Cp1252RangeKeepsMeaning;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Routine('  S: string;'#10, '  S := #$80 + #150;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(2, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.AreEqual('  S := #$20AC + #$2013;', AllFixed(mSource, mFound).Split([#10])[7]);
end;

procedure TCodePageCharConstantTests.SafeFormsAreSilent;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Routine('  S: string;'#10,
    '  S := #$00E4 + #$7F + #65 + #127 + #$0E4 + #300 + #$20AC + ''#$E4'';'#10 +
    '  // #$E4'#10'  { #228 }'#10));
  Assert.AreEqual(0, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TCodePageCharConstantTests.AnsiContextsAreSilent;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings('unit Texte;'#10'interface'#10'implementation'#10 +
    'const'#10'  cA: AnsiChar = #$80;'#10'  cTabelle: array[0..1] of AnsiChar = (#$E4, #$F6);'#10 +
    'procedure Pruefen;'#10'var'#10'  C: Char;'#10'  A: AnsiChar;'#10'  R: RawByteString;'#10'  B: Boolean;'#10 +
    'begin'#10'  B := C in [#$E4, #$F6];'#10'  A := AnsiChar(#$E4);'#10'  A := #$E4;'#10 +
    '  R := ''a''#$E4;'#10'  R := AnsiString(#$C4);'#10'end;'#10'end.');
  Assert.AreEqual(0, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TCodePageCharConstantTests.RangesAndOrdinalsAreSilent;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Routine('  C: Char;'#10'  A: AnsiChar;'#10'  P: PAnsiChar;'#10'  N: Integer;'#10'  S: string;'#10,
    '  case C of'#10'    #$80..#$FF: S := '''';'#10'  end;'#10'  case A of'#10'    #$E4: S := '''';'#10'  end;'#10 +
    '  case P^ of'#10'    #$F6: S := '''';'#10'  end;'#10'  N := Ord(#$80) + Byte(#228);'#10 +
    '  if A = #$E4 then'#10'    S := '''';'#10));
  Assert.AreEqual(0, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TCodePageCharConstantTests.AnsiRoutinesAndArrayLiteralsReport;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Routine('  S: string;'#10'  U: UTF8String;'#10'  T: TArray<string>;'#10,
    '  S := AnsiReplaceStr(S, #$E4, ''ae'');'#10'  T := S.Split([#$F6]);'#10'  U := #$FC;'#10));
  Assert.AreEqual(3, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TCodePageCharConstantTests.UnknownTargetFixIsNotSafe;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Routine('', '  Schreibe(#$E4);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.IsFalse(mFound[0].Fixes[0].Safe);
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFound[0].Confidence));
end;

procedure TCodePageCharConstantTests.HighCharUnicodeSwitch;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Routine('  S: string;'#10,
    '{$HIGHCHARUNICODE ON}'#10'  S := #$E4;'#10'{$HIGHCHARUNICODE OFF}'#10'  S := #$F6;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.AreEqual(10, mFound[0].Range.StartPos.Line);
end;

procedure TCodePageCharConstantTests.OldDelphiInactiveBranchAndOff;
var
  mSource: string;
begin
  mSource := Routine('  S: string;'#10, '  S := #$E4;'#10);
  Assert.AreEqual(0, Integer(Length(ContextFindings(mSource, '5.0', nil))));
  Assert.AreEqual(1, Integer(Length(ContextFindings(mSource, '6.0', nil))));
  Assert.AreEqual(0, Integer(Length(ContextFindings(mSource, '', [TTextRange.Create(7, 0, 8, 0)]))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCodePageCharConstantRule.Create, mSource,
    '{"rules": {"codepage-char-constant": "off"}}', 'Source/Texte.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCodePageCharConstantRule.Create, mSource,
    '{"rules": {"group:migration": "off"}}', 'Source/Texte.pas'))));
end;

procedure TCodePageCharConstantTests.CodePageValues;
var
  mValue: Integer;
begin
  Assert.IsTrue(TCodePageCharConstantRule.CodePageValue('#$E4', mValue));
  Assert.AreEqual($E4, mValue);
  Assert.IsTrue(TCodePageCharConstantRule.CodePageValue('#$80', mValue));
  Assert.AreEqual($80, mValue);
  Assert.IsTrue(TCodePageCharConstantRule.CodePageValue('#228', mValue));
  Assert.AreEqual(228, mValue);
  Assert.IsTrue(TCodePageCharConstantRule.CodePageValue('#0255', mValue));
  Assert.AreEqual(255, mValue);
  Assert.IsFalse(TCodePageCharConstantRule.CodePageValue('#$7F', mValue));
  Assert.IsFalse(TCodePageCharConstantRule.CodePageValue('#127', mValue));
  Assert.IsFalse(TCodePageCharConstantRule.CodePageValue('#256', mValue));
  Assert.IsFalse(TCodePageCharConstantRule.CodePageValue('#$0E4', mValue));
  Assert.IsFalse(TCodePageCharConstantRule.CodePageValue('#$00E4', mValue));
  Assert.IsFalse(TCodePageCharConstantRule.CodePageValue('#$E_4', mValue));
  Assert.IsFalse(TCodePageCharConstantRule.CodePageValue('#', mValue));
end;

procedure TCodePageCharConstantTests.Replacements;
begin
  Assert.AreEqual('#$00E4', TCodePageCharConstantRule.Replacement($E4));
  Assert.AreEqual('#$00A0', TCodePageCharConstantRule.Replacement($A0));
  Assert.AreEqual('#$20AC', TCodePageCharConstantRule.Replacement($80));
  Assert.AreEqual('#$0081', TCodePageCharConstantRule.Replacement($81));
  Assert.AreEqual('#$0178', TCodePageCharConstantRule.Replacement($9F));
end;

initialization
  TDUnitX.RegisterTestFixture(TCodePageCharConstantTests);

end.
