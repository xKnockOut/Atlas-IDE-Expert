unit Rules.Internals.Builtin.Migration.CodePageChar.Tests;

// Tests der Regel codepage-char-constant (#4192): Beispiel aus dem Issue mit Korrektur, dezimale Konstanten und
// Konstanten in Strings, Werte aus dem Bereich $80..$9F (Codepage 1252), vierstellige und kleine Konstanten still,
// AnsiChar-Zusammenhänge still (auch Elemente von AnsiString, PAnsiChar und Arrays aus AnsiChar, große Tabellen),
// Argumente nie sicher, {$HIGHCHARUNICODE ON}, alte Delphi-Versionen, inaktive Zweige, Abschalten.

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
    /// <summary>Ein Element von AnsiString, RawByteString, UTF8String, ShortString und string[N] ist ein AnsiChar:
    /// still in Vergleich, case und Zuweisung.</summary>
    [Test]
    procedure AnsiStringElementsAreSilent;
    /// <summary>Ein Element von string, PChar und array of Char bleibt gemeldet, bei string und PChar sicher.
    /// </summary>
    [Test]
    procedure UnicodeElementsReport;
    /// <summary>P[I] und (P + 1)^ mit P: PAnsiChar und Elemente eines Arrays aus AnsiChar (Variable, eigener Typ,
    /// Feld, offener Parameter) sind AnsiChar.</summary>
    [Test]
    procedure AnsiPointersAndArraysAreSilent;
    /// <summary>Der Typ einer Variablen, deren Deklaration am {$IFDEF} hängt, ist nicht sicher.</summary>
    [Test]
    procedure ConditionalDeclarationIsNotSafe;
    /// <summary>Tabellen mit 256 Einträgen: AnsiChar ganz still, Char ganz gemeldet.</summary>
    [Test]
    procedure WholeTablesCount;
    /// <summary>Klammern und Anweisungen vor der Konstante gelten nur, solange sie offen sind.</summary>
    [Test]
    procedure ClosedAnsiContextsReport;
    /// <summary>Ein Argument nimmt den Typ des Parameters an, nicht den des Zuweisungsziels, Vergleichspartners oder
    /// case-Selektors: gemeldet, aber nicht sicher.</summary>
    [Test]
    procedure ArgumentsAreNotSafe;
    /// <summary>Beim case zählt der Selektor nur für die Marken.</summary>
    [Test]
    procedure CaseSelectorCountsForLabels;
    [Test]
    [Category('Benchmark')]
    procedure LargeTableStaysCheap;
    [Test]
    procedure AnsiRoutinesAndArrayLiteralsReport;
    /// <summary>Mengen: untypisierte Konstante, Mengentyp des Ziels (auch über Aliase und ohne Namen), Include und
    /// Exclude, Vergleich und Rechnung mit Mengen.</summary>
    [Test]
    procedure SetsAreSilent;
    /// <summary>Array-Literale, eigene Routinen namens Include und Zeichenfolgen ohne Menge werden weiter gemeldet.
    /// </summary>
    [Test]
    procedure ArrayLiteralsAndLookalikesReport;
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
  Rules.Contract,
  Atlas.Common.Documents.TextChanges,
  Rules.Internals.Builtin.Migration.CodePageChar,
  Atlas.Tests.Benchmark,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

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

/// <summary>Zeilen (ab 1) der Befunde; ein Stern dahinter: sichere Korrektur, Konfidenz hoch.</summary>
function Marks(const AFound: TArray<TRuleFinding>): string;
var
  mFinding: TRuleFinding;
begin
  Result := '';
  for mFinding in AFound do
  begin
    Assert.AreEqual(mFinding.Fixes[0].Safe, mFinding.Confidence = TRuleConfidence.High);
    Result := Trim(Result + ' ' + IntToStr(mFinding.Range.StartPos.Line + 1));
    if mFinding.Fixes[0].Safe then
    begin
      Result := Result + '*';
    end;
  end;
end;

/// <summary>Unit mit der Konstante cTabelle: array of AElement aus ACount Einträgen #$00 bis #$FF.</summary>
function TableUnit(const AElement: string; ACount: Integer): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append('unit Texte;'#10'interface'#10'const'#10'  cTabelle: array[0..' + IntToStr(ACount - 1) + '] of ' +
      AElement + ' = ('#10);
    for mIndex := 0 to ACount - 1 do
    begin
      if mIndex > 0 then
      begin
        mBuilder.Append(','#10);
      end;
      mBuilder.Append('#$' + IntToHex(mIndex mod 256, 2));
    end;
    mBuilder.Append(');'#10'implementation'#10'end.');
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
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

procedure TCodePageCharConstantTests.AnsiStringElementsAreSilent;
const
  cTypes: array[0..5] of string = ('AnsiString', 'RawByteString', 'UTF8String', 'ShortString', 'string[20]', 'TKurz');
var
  mType: string;
begin
  for mType in cTypes do
  begin
    // Als lokale Variable und als Feld.
    Assert.AreEqual('', Marks(Findings('unit Texte;'#10'interface'#10'type'#10'  TKurz = string[8];'#10 +
      '  TSatz = record'#10'    Text: ' + mType + ';'#10'  end;'#10'implementation'#10'procedure Pruefen;'#10'var'#10 +
      '  T: ' + mType + ';'#10'  R: TSatz;'#10'  I: Integer;'#10'  B: Boolean;'#10'begin'#10'  B := T[I] = #$E4;'#10 +
      '  B := #$E4 <> R.Text[I];'#10'  case T[I] of'#10'    #$F6: I := 1;'#10'  end;'#10'  T[I] := #$FC;'#10 +
      '  R.Text[1] := #$FC;'#10'end;'#10'end.')), mType);
  end;
  // Ein Alias von AnsiString; string[N] als Ziel ist ebenso ein Ansi-Typ.
  Assert.AreEqual('', Marks(Findings('unit Texte;'#10'interface'#10'type'#10'  TBytesText = AnsiString;'#10 +
    'implementation'#10'procedure Pruefen;'#10'var'#10'  T: TBytesText;'#10'  K: string[8];'#10'begin'#10 +
    '  T[1] := #$FC;'#10'  K := #$FC;'#10'end;'#10'end.')));
end;

procedure TCodePageCharConstantTests.UnicodeElementsReport;
begin
  Assert.AreEqual('12* 13* 14* 15', Marks(Findings(Routine('  T: string;'#10'  P: PChar;'#10'  I: Integer;'#10 +
    '  F: array[0..3] of Char;'#10, '  I := 1;'#10'  T[I] := #$E4;'#10'  P[I] := #$F6;'#10'  P^ := #$F6;'#10 +
    '  F[I] := #$FC;'#10))));
end;

procedure TCodePageCharConstantTests.AnsiPointersAndArraysAreSilent;
begin
  Assert.AreEqual('', Marks(Findings('unit Texte;'#10'interface'#10'type'#10'  TZeichen = array[0..3] of AnsiChar;'#10 +
    '  TKopf = record'#10'    Magie: array[0..3] of AnsiChar;'#10'    Zeichen: TZeichen;'#10'  end;'#10 +
    'implementation'#10'procedure Pruefen(const AOffen: array of AnsiChar; P: PAnsiChar);'#10'var'#10 +
    '  F: array[0..9] of AnsiChar;'#10'  Z: TZeichen;'#10'  K: TKopf;'#10'  L: array of AnsiString;'#10 +
    '  B: Boolean;'#10'begin'#10'  B := P[1] = #$E4;'#10'  B := (P + 1)^ = #$E4;'#10'  B := P^ = #$E4;'#10 +
    '  F[0] := #$E4;'#10'  Z[0] := #$E4;'#10'  K.Magie[0] := #$E4;'#10'  K.Zeichen[0] := #$E4;'#10 +
    '  B := AOffen[0] = #$E4;'#10'  L[0] := #$E4;'#10'  L[0][1] := #$E4;'#10'end;'#10'end.')));
end;

procedure TCodePageCharConstantTests.ConditionalDeclarationIsNotSafe;
begin
  Assert.AreEqual('14 15', Marks(Findings(Routine('{$IFDEF ALT}'#10'  T: AnsiString;'#10'{$ELSE}'#10'  T: string;'#10 +
    '{$ENDIF}'#10'  I: Integer;'#10, '  I := 1;'#10'  T := #$E4;'#10'  T[I] := #$E4;'#10))));
end;

procedure TCodePageCharConstantTests.WholeTablesCount;
begin
  Assert.AreEqual(0, Integer(Length(Findings(TableUnit('AnsiChar', 256)))));
  Assert.AreEqual(128, Integer(Length(Findings(TableUnit('Char', 256)))));
end;

procedure TCodePageCharConstantTests.ClosedAnsiContextsReport;
begin
  Assert.AreEqual('9* 10* 12', Marks(Findings(Routine('  S: string;'#10'  A: AnsiString;'#10,
    '  S := S[Ord(#$E4)] + #$F6;'#10'  if CharInSet(S[1], [#$E4]) then S := #$FC;'#10 +
    '  A := AnsiChar(#$E4);'#10'  Schreibe(#$FC);'#10))));
end;

procedure TCodePageCharConstantTests.ArgumentsAreNotSafe;
begin
  Assert.AreEqual('12 13 16 18 19 20', Marks(Findings('unit Texte;'#10'interface'#10'implementation'#10 +
    'function Ansi(C: AnsiChar): string;'#10'begin'#10'end;'#10'procedure AddAnsi(C: AnsiChar);'#10'begin'#10'end;'#10 +
    'function P(C: Char): string;'#10'begin'#10'  Result := Ansi(#$E4);'#10'  if C = Ansi(#$E5) then'#10'    Exit;'#10 +
    '  case C of'#10'    ''a'': AddAnsi(#$E6);'#10'  end;'#10'  Result := ''x'' + Ansi(#$E4);'#10 +
    '  Result := inherited Ansi(#$E4);'#10'  Result := Werte(#$E4).Text;'#10'end;'#10'end.')));
end;

procedure TCodePageCharConstantTests.CaseSelectorCountsForLabels;
begin
  Assert.AreEqual('12* 12* 13* 14*', Marks(Findings(Routine('  C: Char;'#10'  S: string;'#10'  A: AnsiChar;'#10,
    '  A := ''a'';'#10'  case C of'#10'    #$E4, #$F6: A := #$E4;'#10'    ''b'': S := #$FC;'#10 +
    '    (#$DF): S := '''';'#10'  end;'#10))));
end;

procedure TCodePageCharConstantTests.LargeTableStaysCheap;
const
  cBudgetMs = 1000;
  cEntries = 10000;
var
  mText: string;
  mBench: TTestBenchmark;
  mCount: Integer;
begin
  mText := TableUnit('Char', cEntries);
  mCount := 0;
  mBench := TTestBenchmark.Measure(cBudgetMs, 3,
    procedure
    begin
      mCount := Length(Findings(mText));
    end);
  Assert.IsTrue(mCount > cEntries div 3, IntToStr(mCount));
  Assert.IsTrue(mBench.Within(cBudgetMs), mBench.Describe(Format('Tabelle mit %d Zeichen', [cEntries]), cBudgetMs));
end;

procedure TCodePageCharConstantTests.AnsiRoutinesAndArrayLiteralsReport;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Routine('  S: string;'#10'  U: UTF8String;'#10'  T: TArray<string>;'#10,
    '  S := AnsiReplaceStr(S, #$E4, ''ae'');'#10'  T := S.Split([#$F6]);'#10'  U := #$FC;'#10));
  Assert.AreEqual(3, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TCodePageCharConstantTests.SetsAreSilent;
begin
  Assert.AreEqual('', Marks(Findings('unit Texte;'#10'interface'#10'type'#10'  TZeichen = set of AnsiChar;'#10 +
    '  TKurz = TZeichen;'#10'  TSatz = record'#10'    Trenner: TKurz;'#10'  end;'#10'const'#10 +
    '  cBuchstaben = [''A''..''Z'', #$C4, #$D6];'#10'  cMehr = cBuchstaben + [#$DC];'#10 +
    '  cTrenner: TZeichen = [#$E4, #$F6];'#10'  cKurz: TKurz = [#$E4];'#10'  cUnit: Texte.TZeichen = [#$E4];'#10 +
    '  cListe: array[0..1] of TZeichen = ([#$E4], [#$F6]);'#10'var'#10'  gStart: TKurz = [#$E4];'#10 +
    'implementation'#10'function Lies: TZeichen;'#10'var'#10'  Z: TZeichen;'#10'  K: TKurz;'#10'  O: set of AnsiChar;'#10 +
    '  S: TSatz;'#10'begin'#10'  Z := [#$E4];'#10'  K := K + [#$E5, #$E6];'#10'  O := [#$E7];'#10 +
    '  S.Trenner := ([#$E8]);'#10'  Include(Z, #$E9);'#10'  Exclude(S.Trenner, #$EA);'#10'  if Z = [#$EB] then'#10 +
    '    Exit;'#10'  Pruefe(Z * [#$EC]);'#10'  Result := [#$ED];'#10'end;'#10'end.')));
end;

procedure TCodePageCharConstantTests.ArrayLiteralsAndLookalikesReport;
begin
  Assert.AreEqual('6 7 7 8 16 17 18 19 20', Marks(Findings('unit Texte;'#10'interface'#10'type'#10 +
    '  TFeld = TArray<Char>;'#10'const'#10'  cFeld: TFeld = [#$E4];'#10 +
    '  cPaare: array[0..1] of TFeld = ([#$E4], [#$F6]);'#10'  cMarke = #$EF;'#10'implementation'#10 +
    'procedure Include(AListe: TFeld; C: Char);'#10'begin'#10'end;'#10'procedure Pruefen(F: TFeld);'#10'begin'#10 +
    '  F := nil;'#10'  F := [#$E4];'#10'  F := F + [#$E5];'#10'  Include(F, #$E6);'#10'  FListe.Include(F, #$E7);'#10 +
    '  Melde([#$E8]);'#10'end;'#10'end.')));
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
