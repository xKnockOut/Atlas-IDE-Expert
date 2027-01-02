unit Rules.Internals.Builtin.Expressions.Tests;

// Tests der Regel operator-precedence (#911): not vor in, is und Vergleichen bei
// Aufzählungen und Ganzzahlen, Klammern als Korrektur, keine Meldung bei
// Boolean, unbekanntem Typ und geklammerter Form, Abschalten und Ausnahmen;
// duplicate-condition (#928); string-index-base (#951); null-compare (#953);
// pos-arguments-swapped (#1045); integer-division-to-float (#1046);
// conditional-expression-version (#684).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TExpressionRulesTests = class
  public
    [Test]
    procedure NotBeforeInIsReportedWithFix;
    [Test]
    procedure NotOnIntegerComparisonIsBitwise;
    [Test]
    procedure NotOnEnumComparison;
    [Test]
    procedure NotBeforeIsIsReportedForAnyType;
    [Test]
    procedure ParenthesizedFormIsSilent;
    [Test]
    procedure BooleanAndUnknownTypesAreSilent;
    [Test]
    procedure RightOperandEndsAtAnd;
    [Test]
    procedure OffAndExcludeSilence;
    [Test]
    procedure RuleIsRegistered;
    [Test]
    procedure DuplicateConditionIssueExample;
    [Test]
    procedure DuplicateConditionVariants;
    [Test]
    procedure DuplicateConditionSilentCases;
    [Test]
    procedure StringIndexBaseIssueExample;
    [Test]
    procedure StringIndexBaseVariants;
    [Test]
    procedure StringIndexBaseSilentCases;
    [Test]
    procedure StringIndexBaseOffAndExclude;
    [Test]
    procedure NullCompareIssueExample;
    [Test]
    procedure NullCompareVariants;
    /// <summary>Null links vor einer Kette mit Aufruf und Index: Die Korrektur reicht bis hinter die Klammern
    /// (#3990).</summary>
    [Test]
    procedure NullCompareLeftBeforeCallChain;
    [Test]
    procedure NullCompareSilentCases;
    [Test]
    procedure NullCompareOffAndExclude;
    [Test]
    procedure PosArgumentsSwappedIssueExample;
    [Test]
    procedure PosArgumentsSwappedVariants;
    [Test]
    procedure PosArgumentsSwappedSilentCases;
    [Test]
    procedure PosArgumentsSwappedOptions;
    [Test]
    procedure IntegerDivisionIssueExample;
    [Test]
    procedure IntegerDivisionVariants;
    [Test]
    procedure IntegerDivisionSilentCases;
    [Test]
    procedure IntegerDivisionOffAndExclude;
    [Test]
    procedure ConditionalExpressionVersionReportsWithFix;
    [Test]
    procedure ConditionalExpressionVersionFixAll;
    [Test]
    procedure ConditionalExpressionVersionSilentCases;
    /// <summary>#4621: Sicher für die Sammelkorrektur, wenn der Ausdruck der ganze Wert ist.</summary>
    [Test]
    procedure ConditionalExpressionVersionSafeFixes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.Contract,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Expressions,
  Rules.Internals.Builtin.Expressions.StringIndexBase,
  Rules.Internals.Builtin.Expressions.PosArgumentsSwapped,
  Rules.Internals.Builtin.Expressions.OperatorPrecedence,
  Rules.Internals.Builtin.Expressions.NullCompare,
  Rules.Internals.Builtin.Expressions.IntegerDivisionToFloat,
  Rules.Internals.Builtin.Expressions.ConditionalExpressionVersion,
  Rules.Internals.Builtin.Expressions.DuplicateConditions,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cHeader =
    'unit Ablauf;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TZustand = (zsNeu, zsOffen, zsGesperrt);'#10 +
    '  TVorgang = class'#10 +
    '  private'#10 +
    '    FZustand: TZustand;'#10 +
    '    FAnzahl: Integer;'#10 +
    '    FFertig: Boolean;'#10 +
    '    procedure Bearbeiten;'#10 +
    '    procedure Pruefen(AWert: Variant);'#10 +
    '  end;'#10 +
    'implementation'#10;

function Body(const AStatements: string): string;
begin
  Result := cHeader + 'procedure TVorgang.Pruefen(AWert: Variant);'#10'var'#10'  Zustand: TZustand;'#10 +
    'begin'#10'  Zustand := FZustand;'#10 + AStatements + 'end;'#10'procedure TVorgang.Bearbeiten;'#10 +
    'begin'#10'end;'#10'end.';
end;

{ TExpressionRulesTests }

procedure TExpressionRulesTests.NotBeforeInIsReportedWithFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOperatorPrecedenceRule.Create,
    Body('  if not Zustand in [zsOffen, zsGesperrt] then'#10'    Bearbeiten;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cOperatorPrecedenceRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('„not“ gilt nur für Zustand, nicht für den in-Ausdruck. ' +
    'Gemeint ist vermutlich not (Zustand in […]).', mFindings[0].Message);
  Assert.AreEqual(18, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('Klammern setzen: not (Zustand in […])', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes[0].Edits)), 'ein Undo-Schritt');
  Assert.AreEqual('(Zustand in [zsOffen, zsGesperrt])', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual(9, mFindings[0].Fixes[0].Edits[0].Range.StartPos.Character);
  Assert.AreEqual(41, mFindings[0].Fixes[0].Edits[0].Range.EndPos.Character);
end;

procedure TExpressionRulesTests.NotOnIntegerComparisonIsBitwise;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOperatorPrecedenceRule.Create,
    Body('  if not FAnzahl = 0 then'#10'    Bearbeiten;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('„not“ kehrt die Ganzzahl FAnzahl bitweise um, nicht den Vergleich. ' +
    'Gemeint ist vermutlich not (FAnzahl = 0).', mFindings[0].Message);
  Assert.AreEqual('(FAnzahl = 0)', mFindings[0].Fixes[0].Edits[0].NewText);
end;

procedure TExpressionRulesTests.NotOnEnumComparison;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOperatorPrecedenceRule.Create,
    Body('  while not FZustand <> zsNeu do'#10'    Bearbeiten;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('„not“ gilt nur für FZustand, nicht für den Vergleich. ' +
    'Gemeint ist vermutlich not (FZustand <> zsNeu).', mFindings[0].Message);
end;

procedure TExpressionRulesTests.NotBeforeIsIsReportedForAnyType;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Der Typ von E ist in der Datei nicht deklariert; not E is T übersetzt trotzdem nie (E2015).
  mFindings := TRuleAssert.Findings(TOperatorPrecedenceRule.Create,
    Body('  if not E is EAbort then'#10'    Bearbeiten;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('„not“ gilt nur für E, „is“ prüft dann den Wahrheitswert: Delphi übersetzt das nicht ' +
    '(wie E2015). Gemeint ist not (E is EAbort).', mFindings[0].Message);
  Assert.AreEqual('(E is EAbort)', mFindings[0].Fixes[0].Edits[0].NewText);
end;

procedure TExpressionRulesTests.ParenthesizedFormIsSilent;
begin
  TRuleAssert.Silent(TOperatorPrecedenceRule.Create,
    Body('  if not (Zustand in [zsOffen, zsGesperrt]) then'#10'    Bearbeiten;'#10 +
    '  if not (FAnzahl = 0) then'#10'    Bearbeiten;'#10 +
    '  if not (E is EAbort) then'#10'    Bearbeiten;'#10));
end;

procedure TExpressionRulesTests.BooleanAndUnknownTypesAreSilent;
begin
  // not auf Boolean ist gemeint; Variant und Unbekanntes lassen sich nicht sicher beurteilen.
  TRuleAssert.Silent(TOperatorPrecedenceRule.Create,
    Body('  if not FFertig = True then'#10'    Bearbeiten;'#10 +
    '  if not AWert = 1 then'#10'    Bearbeiten;'#10 +
    '  if not Unbekannt in [1, 2] then'#10'    Bearbeiten;'#10 +
    '  if not Assigned(Self) = False then'#10'    Bearbeiten;'#10));
end;

procedure TExpressionRulesTests.RightOperandEndsAtAnd;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOperatorPrecedenceRule.Create,
    Body('  if not FAnzahl > 10 and FFertig then'#10'    Bearbeiten;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('(FAnzahl > 10)', mFindings[0].Fixes[0].Edits[0].NewText);
end;

procedure TExpressionRulesTests.OffAndExcludeSilence;
const
  cSource = '  if not Zustand in [zsOffen] then'#10'    Bearbeiten;'#10;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TOperatorPrecedenceRule.Create, Body(cSource),
    '{"rules": {"operator-precedence": "off"}}', 'Ablauf.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TOperatorPrecedenceRule.Create, Body(cSource),
    '{"rules": {"operator-precedence": {"exclude": ["Alt/*.pas"]}}}', 'Alt/Ablauf.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TOperatorPrecedenceRule.Create, Body(cSource),
    '{"rules": {"operator-precedence": {"exclude": ["Alt/*.pas"]}}}', 'Neu/Ablauf.pas'))));
end;

procedure TExpressionRulesTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    if mRule.Descriptor.Id = cOperatorPrecedenceRuleId then
    begin
      mFound := True;
    end;
  end;
  Assert.IsTrue(mFound);
end;

function Stufen(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure Einstufen(Betrag: Integer; Wert: Double; A, B: Boolean);'#10'var'#10'  Stufe: Integer;'#10 +
    'begin'#10 + ABody + #10'end;'#10'end.';
end;

procedure TExpressionRulesTests.DuplicateConditionIssueExample;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TDuplicateConditionRule.Create, Stufen('  if Betrag > 1000 then'#10 +
    '    Stufe := 3'#10'  else if Betrag > 500 then'#10'    Stufe := 2'#10'  else if Betrag  >  1000 then'#10 +
    '    Stufe := 1;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Gleiche Bedingung wie in Zeile 8; dieser Zweig wird nie erreicht.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(11, mFindings[0].Range.StartPos.Line);
  Assert.IsTrue(mFindings[0].Fixes[0].HasJump);
  Assert.AreEqual(7, mFindings[0].Fixes[0].JumpTo.Line);
  TRuleAssert.Silent(TDuplicateConditionRule.Create, Stufen('  if Betrag > 1000 then'#10'    Stufe := 3'#10 +
    '  else if Betrag > 500 then'#10'    Stufe := 2'#10'  else if Betrag > 100 then'#10'    Stufe := 1;'));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDuplicateConditionRule.Create,
    Stufen('  if A and A then'#10'    Exit;'), '{"rules": {"duplicate-condition": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDuplicateConditionRule.Create,
    Stufen('  if A and A then'#10'    Exit;'), '{"rules": {"duplicate-condition": {"exclude": ["Alt/*.pas"]}}}',
    'Alt/U.pas'))));
end;

procedure TExpressionRulesTests.DuplicateConditionVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Gleiche Zweige, A and B and a, X = X.
  mFindings := TRuleAssert.Findings(TDuplicateConditionRule.Create, Stufen('  if A then'#10'    Stufe := 1'#10 +
    '  else'#10'    Stufe := 1;'#10'  if A and (B and a) then'#10'    Exit;'#10'  if Betrag = Betrag then'#10 +
    '    Exit;'#10'  if Betrag < (Betrag) then'#10'    Exit;'));
  Assert.AreEqual(4, Integer(Length(mFindings)));
  Assert.AreEqual('then- und else-Zweig sind gleich; die Bedingung hat keine Wirkung.', mFindings[0].Message);
  Assert.AreEqual('a steht zweimal in derselben and-Verknüpfung; vermutlich ein Kopierfehler.', mFindings[1].Message);
  Assert.AreEqual('Betrag wird mit sich selbst verglichen; das Ergebnis ist immer True.', mFindings[2].Message);
  Assert.AreEqual('Betrag wird mit sich selbst verglichen; das Ergebnis ist immer False.', mFindings[3].Message);
end;

procedure TExpressionRulesTests.DuplicateConditionSilentCases;
begin
  // NaN-Prüfung, Lesen aus einem Strom, verschiedene Operatoren, else-if mit begin.
  TRuleAssert.Silent(TDuplicateConditionRule.Create, Stufen('  if Wert <> Wert then'#10'    Exit;'#10 +
    '  if Leser.Next = ''x'' then'#10'    Stufe := 1'#10'  else if Leser.Next = ''x'' then'#10'    Stufe := 2;'#10 +
    '  if A and B or A then'#10'    Exit;'#10'  if A then'#10'    Stufe := 1'#10'  else'#10'    Stufe := 2;'#10 +
    '  if A then'#10'    Stufe := 1'#10'  else'#10'  begin'#10'    if A then'#10'      Stufe := 2;'#10'  end;'));
  // Aufruf mit var-Parameter dazwischen, Singleton-Vergleich.
  TRuleAssert.Silent(TDuplicateConditionRule.Create, Stufen('  if Take(Stufe, ''.'') and Take(Stufe, ''.'') then'#10 +
    '    Exit;'#10'  if (Betrag = 0) and not Pruefen(Betrag) and (Betrag = 0) then'#10'    Exit;'#10 +
    '  if TKatalog.Shared = TKatalog.Shared then'#10'    Exit;'));
  // Funktion ohne Klammern: zwei Aufrufe, zwei Werte (NewRandomToken &lt;&gt; NewRandomToken, XML-Inspector).
  TRuleAssert.Silent(TDuplicateConditionRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'function NeuesZeichen: string;'#10'begin'#10'  Result := '''';'#10'end;'#10'procedure Lauf;'#10'begin'#10 +
    '  if NeuesZeichen <> NeuesZeichen then'#10'    Exit;'#10'end;'#10'end.');
  // Eine lokale Variable gleichen Namens wie eine Routine bleibt ein Wert.
  TRuleAssert.Reports(TDuplicateConditionRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'function Wert: Integer;'#10'begin'#10'  Result := 0;'#10'end;'#10'procedure Lauf;'#10'var'#10'  Wert: Integer;'#10 +
    'begin'#10'  Wert := 1;'#10'  if Wert = Wert then'#10'    Exit;'#10'end;'#10'end.');
  // Reine Funktionen zählen weiter.
  TRuleAssert.Reports(TDuplicateConditionRule.Create, Stufen('  if SameText(S, ''a'') or SameText(S, ''a'') then'#10 +
    '    Exit;'));
end;

function Zeilen(const AStatements: string): string;
begin
  Result := 'unit Zeilen;'#10'interface'#10'implementation'#10'procedure Lesen(const Zeile: string; Werte: TArray<Integer>);'#10 +
    'var'#10'  Felder: string;'#10'  Puffer: ShortString;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

/// <summary>Wendet alle Änderungen der Korrektur an, von hinten nach vorn (Zeilen mit #10).</summary>
function ApplyFixes(const AText: string; const AFindings: TArray<TRuleFinding>): string;
var
  mEdits: TArray<TTextEdit>;
  mIndex: Integer;
begin
  SetLength(mEdits, Length(AFindings));
  for mIndex := 0 to High(AFindings) do
  begin
    mEdits[mIndex] := AFindings[mIndex].Fixes[0].Edits[0];
  end;
  Result := TTestEdits.Apply(AText, mEdits);
end;

procedure TExpressionRulesTests.StringIndexBaseIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Zeilen('  if Pos('';'', Zeile) > -1 then'#10'    Felder := Copy(Zeile, 0, Pos('';'', Zeile) - 1);'#10);
  mFindings := TRuleAssert.Findings(TStringIndexBaseRule.Create, mSource);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('string-index-base', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('Pos liefert 0 bei keinem Treffer; der Vergleich > -1 ist immer wahr.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Vergleich auf "> 0" korrigieren', mFindings[0].Fixes[0].Title);
  Assert.AreEqual('Copy zählt Zeichen ab 1; der Startwert 0 wirkt nur zufällig wie 1.', mFindings[1].Message);
  Assert.AreEqual('Startwert 1', mFindings[1].Fixes[0].Title);
  mFixed := ApplyFixes(mSource, mFindings);
  Assert.AreEqual(Zeilen('  if Pos('';'', Zeile) > 0 then'#10'    Felder := Copy(Zeile, 1, Pos('';'', Zeile) - 1);'#10),
    mFixed);
  TRuleAssert.Silent(TStringIndexBaseRule.Create, mFixed);
end;

procedure TExpressionRulesTests.StringIndexBaseVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TStringIndexBaseRule.Create, Zeilen('  Delete(Felder, 0, 1);'#10));
  Assert.AreEqual('Delete zählt Zeichen ab 1; mit dem Startwert 0 löscht es nichts.', mFindings[0].Message);
  TRuleAssert.Reports(TStringIndexBaseRule.Create, Zeilen('  Insert(''x'', Felder, 0);'#10));
  TRuleAssert.Reports(TStringIndexBaseRule.Create, Zeilen('  Delete(Puffer, 0, 1);'#10));
  TRuleAssert.Reports(TStringIndexBaseRule.Create, Zeilen('  Felder := Copy(Edit1.Text, 0, 2);'#10));
  mFindings := TRuleAssert.Findings(TStringIndexBaseRule.Create, Zeilen('  if Pos(''a'', Zeile) >= 0 then Exit;'#10));
  Assert.AreEqual('Pos liefert 0 bei keinem Treffer; der Vergleich >= 0 ist immer wahr.', mFindings[0].Message);
  mFindings := TRuleAssert.Findings(TStringIndexBaseRule.Create,
    Zeilen('  if System.StrUtils.PosEx(''a'', Zeile, 2) = -1 then Exit;'#10));
  Assert.AreEqual('PosEx liefert 0 bei keinem Treffer; der Vergleich = -1 ist nie wahr.', mFindings[0].Message);
  Assert.AreEqual('Vergleich auf "= 0" korrigieren', mFindings[0].Fixes[0].Title);
  TRuleAssert.Reports(TStringIndexBaseRule.Create, Zeilen('  if Pos(''a'', Zeile) <> -1 then Exit;'#10));
  // String-Helper: nullbasiert.
  mFindings := TRuleAssert.Findings(TStringIndexBaseRule.Create, Zeilen('  if Zeile.IndexOf(''a'') > 0 then Exit;'#10));
  Assert.AreEqual('IndexOf zählt ab 0 und liefert -1 bei keinem Treffer; der Vergleich > 0 übersieht den Treffer ' +
    'am Anfang.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Vergleich auf ">= 0" korrigieren', mFindings[0].Fixes[0].Title);
  TRuleAssert.Reports(TStringIndexBaseRule.Create, Zeilen('  if Zeile.IndexOf(''a'') < 1 then Exit;'#10));
end;

procedure TExpressionRulesTests.StringIndexBaseSilentCases;
begin
  // Richtige Formen.
  TRuleAssert.Silent(TStringIndexBaseRule.Create, Zeilen('  if Pos('';'', Zeile) > 0 then'#10 +
    '    Felder := Copy(Zeile, 1, 2);'#10'  if Zeile.IndexOf(''a'') >= 0 then Exit;'#10 +
    '  if Zeile.IndexOf(''a'') = -1 then Exit;'#10'  if Pos(''a'', Zeile) = 0 then Exit;'#10 +
    '  if Zeile.LastIndexOf(''.'') > 0 then Exit;'#10));
  // Dynamische Arrays zählen ab 0; unbekannte Typen bleiben stumm.
  TRuleAssert.Silent(TStringIndexBaseRule.Create, Zeilen('  Werte := Copy(Werte, 0, 2);'#10 +
    '  Delete(Werte, 0, 1);'#10'  Insert(1, Werte, 0);'#10'  Delete(Unbekannt, 0, 1);'#10));
  // Methoden und Rechnungen.
  TRuleAssert.Silent(TStringIndexBaseRule.Create, Zeilen('  Liste.Delete(0);'#10'  Felder := Liste.Copy(0, 1);'#10 +
    '  if Pos(''a'', Zeile) - 1 > -1 then Exit;'#10'  if 1 + Pos(''a'', Zeile) >= 0 then Exit;'#10 +
    '  if Pos(''a'', Zeile) > -1 + Versatz then Exit;'#10));
end;

procedure TExpressionRulesTests.StringIndexBaseOffAndExclude;
var
  mSource: string;
begin
  mSource := Zeilen('  Delete(Felder, 0, 1);'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TStringIndexBaseRule.Create, mSource,
    '{"rules": {"string-index-base": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TStringIndexBaseRule.Create, mSource,
    '{"rules": {"string-index-base": {"exclude": ["Source/*.pas"]}}}', 'Source/Zeilen.pas'))));
  Assert.IsTrue(TStringIndexBaseRule.IsStringType('String[20]'));
  Assert.IsTrue(TStringIndexBaseRule.IsStringType('AnsiString'));
  Assert.IsFalse(TStringIndexBaseRule.IsStringType('TArray<Integer>'));
end;

function Kunden(const AStatements: string): string;
begin
  Result := 'unit Kunden;'#10'interface'#10'implementation'#10'uses System.Variants, Data.DB;'#10 +
    'procedure Berechnen(qryKunde: TDataSet; Feld: TDateField; Wert: Variant; var Alter: Integer);'#10 +
    'begin'#10 + AStatements + 'end;'#10'end.';
end;

procedure TExpressionRulesTests.NullCompareIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Kunden('  if qryKunde.FieldByName(''Geburtstag'').Value = Null then'#10'    Alter := 0;'#10);
  mFindings := TRuleAssert.Findings(TNullCompareRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('null-compare', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Der Vergleich mit Null hängt von NullEqualityRule ab (ncrStrict: nie wahr, ncrError: ' +
    'Exception); IsNull prüft das Feld unabhängig davon.', mFindings[0].Message);
  Assert.AreEqual(6, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('Durch "qryKunde.FieldByName(''Geburtstag'').IsNull" ersetzen', mFindings[0].Fixes[0].Title);
  mFixed := ApplyFixes(mSource, mFindings);
  Assert.AreEqual(Kunden('  if qryKunde.FieldByName(''Geburtstag'').IsNull then'#10'    Alter := 0;'#10), mFixed);
  TRuleAssert.Silent(TNullCompareRule.Create, mFixed);
end;

procedure TExpressionRulesTests.NullCompareVariants;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Variant: VarIsNull; <> mit not; Null links.
  mSource := Kunden('  if Wert <> Null then Exit;'#10'  if (Null = Feld.Value) and (Alter > 0) then Exit;'#10 +
    '  Alter := Ord(qryKunde.Fields[0].Value = Null);'#10);
  mFindings := TRuleAssert.Findings(TNullCompareRule.Create, mSource);
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('Der Vergleich mit Null hängt von NullEqualityRule ab (ncrStrict: nie wahr, ncrError: ' +
    'Exception); VarIsNull prüft den Wert unabhängig davon.', mFindings[0].Message);
  Assert.AreEqual(Kunden('  if not VarIsNull(Wert) then Exit;'#10'  if (Feld.IsNull) and (Alter > 0) then Exit;'#10 +
    '  Alter := Ord(qryKunde.Fields[0].IsNull);'#10), ApplyFixes(mSource, mFindings));
  // "not X = Null" bindet als "(not X) = Null": Meldung ohne Korrektur.
  mFindings := TRuleAssert.Findings(TNullCompareRule.Create, Kunden('  if not Wert = Null then Exit;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TExpressionRulesTests.NullCompareLeftBeforeCallChain;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Kunden('  if Null = qryKunde.FieldByName(''Geburtstag'').Value then Exit;'#10 +
    '  if Null = qryKunde.Fields[Ord(Alter > 0)].Value then Exit;'#10);
  mFindings := TRuleAssert.Findings(TNullCompareRule.Create, mSource);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(Kunden('  if qryKunde.FieldByName(''Geburtstag'').IsNull then Exit;'#10 +
    '  if qryKunde.Fields[Ord(Alter > 0)].IsNull then Exit;'#10), ApplyFixes(mSource, mFindings));
end;

procedure TExpressionRulesTests.NullCompareSilentCases;
begin
  // Richtige Formen, Zuweisung von Null, nil, andere Operatoren und andere Bindung.
  TRuleAssert.Silent(TNullCompareRule.Create, Kunden('  if VarIsNull(Wert) or Feld.IsNull then Exit;'#10 +
    '  Wert := Null;'#10'  if qryKunde = nil then Exit;'#10'  if (Alter > 0) and Wert = Null then Exit;'#10 +
    '  if Wert = Null + 1 then Exit;'#10'  if Wert = Werte.Null then Exit;'#10));
  Assert.IsTrue(TNullCompareRule.IsDataType('TStringField'));
  Assert.IsTrue(TNullCompareRule.IsDataType('Data.DB.TParam'));
  Assert.IsTrue(TNullCompareRule.IsDataType('TFDParam'));
  Assert.IsFalse(TNullCompareRule.IsDataType('Variant'));
  Assert.IsFalse(TNullCompareRule.IsDataType('TFieldDef'));
end;

procedure TExpressionRulesTests.NullCompareOffAndExclude;
var
  mSource: string;
begin
  mSource := Kunden('  if Wert = Null then Exit;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TNullCompareRule.Create, mSource,
    '{"rules": {"null-compare": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TNullCompareRule.Create, mSource,
    '{"rules": {"null-compare": {"exclude": ["Source/*.pas"]}}}', 'Source/Kunden.pas'))));
end;

function Suche(const AStatements: string): string;
begin
  Result := 'unit Suche;'#10'interface'#10'uses System.StrUtils;'#10'implementation'#10 +
    'procedure Finden(const Zeile: string; Zeichen: Char; Feld: TEdit);'#10'var'#10'  Treffer: Integer;'#10 +
    '  Gefunden: Boolean;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

procedure TExpressionRulesTests.PosArgumentsSwappedIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Suche('  if Pos(Zeile, '';'') > 0 then'#10'    Treffer := 1;'#10);
  mFindings := TRuleAssert.Findings(TPosArgumentsSwappedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('pos-arguments-swapped', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Pos(Teil, Text): vermutlich vertauscht, gesucht wird '';'' in Zeile.', mFindings[0].Message);
  Assert.AreEqual(9, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(9, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('Argumente tauschen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes[0].Edits)), 'ein Undo-Schritt');
  mFixed := ApplyFixes(mSource, mFindings);
  Assert.AreEqual(Suche('  if Pos('';'', Zeile) > 0 then'#10'    Treffer := 1;'#10), mFixed);
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, mFixed);
end;

procedure TExpressionRulesTests.PosArgumentsSwappedVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  // ContainsText erwartet den Text zuerst.
  mFindings := TRuleAssert.Findings(TPosArgumentsSwappedRule.Create,
    Suche('  Gefunden := ContainsText('', '', Zeile);'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('ContainsText(Text, Teil): vermutlich vertauscht, gesucht wird '', '' in Zeile.',
    mFindings[0].Message);
  Assert.AreEqual('Zeile, '', ''', mFindings[0].Fixes[0].Edits[0].NewText);
  // PosEx mit drittem Argument, StartsText, Kommentar zwischen den Argumenten bleibt erhalten.
  mFindings := TRuleAssert.Findings(TPosArgumentsSwappedRule.Create,
    Suche('  Treffer := PosEx(Zeile, #9, 3);'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('#9, Zeile', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := TRuleAssert.Findings(TPosArgumentsSwappedRule.Create,
    Suche('  Gefunden := System.StrUtils.StartsText(Trim(Zeile), {Kopf} ''//'');'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('''//'', {Kopf} Trim(Zeile)', mFindings[0].Fixes[0].Edits[0].NewText);
  // .Text, Verkettung und '''' als ein Zeichen.
  TRuleAssert.Reports(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Pos(Feld.Text, ''.'');'#10));
  TRuleAssert.Reports(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Pos(Zeile + ''x'', '''''''');'#10));
  TRuleAssert.Reports(TPosArgumentsSwappedRule.Create, Suche('  Gefunden := EndsStr(Zeile, ''\'');'#10));
end;

procedure TExpressionRulesTests.PosArgumentsSwappedSilentCases;
begin
  // Richtige Reihenfolge, Zeichen in einer Trennerliste, unbekannter Typ, langes Literal, zwei Literale.
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Pos('';'', Zeile);'#10 +
    '  Gefunden := ContainsText(Zeile, '';'');'#10'  Gefunden := StartsText(''//'', Zeile);'#10));
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Pos(Zeichen, '';,'');'#10));
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Pos(Unbekannt, '';'');'#10));
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Pos(Zeile, ''Ende'');'#10));
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Pos(''ab'', '';'');'#10));
  // Eigene Methode eines Objekts und Zeichen + Zeichen.
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Liste.Pos(Zeile, '';'');'#10));
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, Suche('  Treffer := Pos(Zeichen + Zeichen, '';'');'#10));
  Assert.AreEqual(1, TPosArgumentsSwappedRule.LiteralLength(''''''''''));
  Assert.AreEqual(3, TPosArgumentsSwappedRule.LiteralLength('''a''#13#$0A'));
  Assert.AreEqual(-1, TPosArgumentsSwappedRule.LiteralLength('X'));
end;

procedure TExpressionRulesTests.PosArgumentsSwappedOptions;
var
  mSource: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := Suche('  Treffer := Pos(Zeile, ''END;'');'#10);
  TRuleAssert.Silent(TPosArgumentsSwappedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TPosArgumentsSwappedRule.Create, mSource,
    '{"rules": {"pos-arguments-swapped": {"maxLiteralLength": 4}}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TPosArgumentsSwappedRule.Create,
    Suche('  Treffer := Pos(Zeile, ''//'');'#10), '{"rules": {"pos-arguments-swapped": {"maxLiteralLength": 1}}}'))));
  mSource := Suche('  Treffer := Pos(Zeile, '';'');'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TPosArgumentsSwappedRule.Create, mSource,
    '{"rules": {"pos-arguments-swapped": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TPosArgumentsSwappedRule.Create, mSource,
    '{"rules": {"pos-arguments-swapped": {"exclude": ["Source/*.pas"]}}}', 'Source/Suche.pas'))));
  TConfigurationParser.Parse('{"rules": {"pos-arguments-swapped": {"maxLiteralLength": 0}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"maxLiteralLength" muss eine ganze Zahl ab 1 sein', mIssues[0].Message);
end;

function Statistik(const AStatements: string): string;
begin
  Result := 'unit Statistik;'#10'interface'#10'implementation'#10 +
    'procedure Rechnen(Summe, Anzahl: Integer; Teil, Gesamt: Int64);'#10'var'#10'  Schnitt: Double;'#10 +
    '  Prozent: Single;'#10'  Ganz: Integer;'#10'  Datum: TDateTime;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

procedure TExpressionRulesTests.IntegerDivisionIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Statistik('  Schnitt := Summe div Anzahl;'#10);
  mFindings := TRuleAssert.Findings(TIntegerDivisionToFloatRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('integer-division-to-float', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('div rechnet ganzzahlig; Schnitt ist Double und verliert die Nachkommastellen.',
    mFindings[0].Message);
  Assert.AreEqual(10, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(13, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('div durch / ersetzen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes[0].Edits)), 'ein Undo-Schritt');
  mFixed := ApplyFixes(mSource, mFindings);
  Assert.AreEqual(Statistik('  Schnitt := Summe / Anzahl;'#10), mFixed);
  TRuleAssert.Silent(TIntegerDivisionToFloatRule.Create, mFixed);
end;

procedure TExpressionRulesTests.IntegerDivisionVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TIntegerDivisionToFloatRule.Create,
    Statistik('  Prozent := Teil div Gesamt * 100;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('div rechnet ganzzahlig; Prozent ist Single und verliert die Nachkommastellen.',
    mFindings[0].Message);
  Assert.AreEqual(Statistik('  Prozent := Teil / Gesamt * 100;'#10),
    ApplyFixes(Statistik('  Prozent := Teil div Gesamt * 100;'#10), mFindings));
  // Klammern, Vorzeichen, Summe, Inline-Variable und Result einer Funktion.
  TRuleAssert.Reports(TIntegerDivisionToFloatRule.Create, Statistik('  Schnitt := -(Summe div Anzahl) + 0.5;'#10));
  TRuleAssert.Reports(TIntegerDivisionToFloatRule.Create, Statistik('  var Mittel: Extended := Summe div 2;'#10));
  TRuleAssert.Reports(TIntegerDivisionToFloatRule.Create, 'unit F;'#10'interface'#10'implementation'#10 +
    'function Mittel(A, B: Integer): Double;'#10'begin'#10'  Result := A div B;'#10'end;'#10'end.');
  TRuleAssert.Reports(TIntegerDivisionToFloatRule.Create, 'unit F;'#10'interface'#10'type'#10 +
    '  TWert = class'#10'    FAnteil: Currency;'#10'    procedure Setzen(A, B: Integer);'#10'  end;'#10 +
    'implementation'#10'procedure TWert.Setzen(A, B: Integer);'#10'begin'#10'  Self.FAnteil := A div B;'#10 +
    'end;'#10'end.');
end;

procedure TExpressionRulesTests.IntegerDivisionSilentCases;
begin
  // Richtige Division, Ganzzahlziel, Aufruf, mod, TDateTime, unbekanntes Ziel.
  TRuleAssert.Silent(TIntegerDivisionToFloatRule.Create, Statistik('  Schnitt := Summe / Anzahl;'#10 +
    '  Ganz := Summe div Anzahl;'#10'  Schnitt := Round(Summe div Anzahl);'#10 +
    '  Schnitt := (Summe div Anzahl) mod 2;'#10'  Datum := Summe div 86400;'#10'  Fremd := Summe div Anzahl;'#10));
  // Funktion mit Ganzzahlergebnis und with-Block.
  TRuleAssert.Silent(TIntegerDivisionToFloatRule.Create, 'unit F;'#10'interface'#10'implementation'#10 +
    'function Mittel(A, B: Integer): Integer;'#10'begin'#10'  Result := A div B;'#10'end;'#10'end.');
  TRuleAssert.Silent(TIntegerDivisionToFloatRule.Create, Statistik('  with Liste do'#10 +
    '    Schnitt := Summe div Anzahl;'#10));
  // Ausdrücklich gewandelte Operanden: ganzzahlige Division ist gewollt.
  TRuleAssert.Silent(TIntegerDivisionToFloatRule.Create, Statistik('  Schnitt := Trunc(Schnitt) div Trunc(Prozent);'#10 +
    '  Schnitt := Summe div (Round(Prozent));'#10));
  Assert.IsTrue(TIntegerDivisionToFloatRule.IsFractional('Currency'));
  Assert.IsFalse(TIntegerDivisionToFloatRule.IsFractional('TDateTime'));
end;

procedure TExpressionRulesTests.IntegerDivisionOffAndExclude;
var
  mSource: string;
begin
  mSource := Statistik('  Schnitt := Summe div Anzahl;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TIntegerDivisionToFloatRule.Create, mSource,
    '{"rules": {"integer-division-to-float": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TIntegerDivisionToFloatRule.Create, mSource,
    '{"rules": {"group:find-bugs": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TIntegerDivisionToFloatRule.Create, mSource,
    '{"rules": {"integer-division-to-float": {"exclude": ["Source/*.pas"]}}}', 'Source/Statistik.pas'))));
end;

function Werte(const AStatements: string): string;
begin
  Result := 'unit Werte;'#10'interface'#10'implementation'#10'procedure Setzen(Fertig: Boolean);'#10'var'#10 +
    '  Wert: Integer;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

/// <summary>Treffer von conditional-expression-version auf ASource für die Delphi-Version AVersion.</summary>
function VersionFindings(const ASource, AVersion, AConfigJson: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.UnitName := 'Werte';
  mContext.Text := ASource;
  mContext.DelphiVersion := AVersion;
  Result := TRuleAssert.ContextFindings(TConditionalExpressionVersionRule.Create, mContext, AConfigJson);
end;

procedure TExpressionRulesTests.ConditionalExpressionVersionReportsWithFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := VersionFindings(Werte('  Wert := if Fertig then 1 else 2;'#10), '23.0', '');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cConditionalExpressionVersionRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual('Bedingungsausdrücke gibt es erst ab Delphi 13 Florence (eingestellt: Delphi 12 Athens)',
    mFindings[0].Message);
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(10, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('In if-Anweisung umwandeln', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes[0].Edits)), 'ein Undo-Schritt');
  Assert.AreEqual(Werte('  if Fertig then'#10'    Wert := 1'#10'  else'#10'    Wert := 2;'#10),
    ApplyFixes(Werte('  Wert := if Fertig then 1 else 2;'#10), mFindings));
  // Verschachtelt: nur der äußerste Ausdruck.
  mFindings := VersionFindings(Werte('  Wert := if Fertig then 1 else if Wert > 0 then 2 else 3;'#10), '23.0', '');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  // Ohne Umwandlung (Seiteneffekt im Rest) bleibt die Meldung ohne Korrektur.
  mFindings := VersionFindings(Werte('  Ausgeben(Lesen(1), if Fertig then 1 else 2);'#10), '22.0', '');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TExpressionRulesTests.ConditionalExpressionVersionFixAll;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mSource := Werte('  Wert := if Fertig then 1 else 2;'#10'  Exit(if Wert > 0 then Wert else 0);'#10);
  mFindings := VersionFindings(mSource, '23.0', '');
  Assert.AreEqual(2, Integer(Length(mFindings)));
  mFixed := ApplyFixes(mSource, mFindings);
  Assert.AreEqual(Werte('  if Fertig then'#10'    Wert := 1'#10'  else'#10'    Wert := 2;'#10 +
    '  if Wert > 0 then'#10'    Exit(Wert)'#10'  else'#10'    Exit(0);'#10), mFixed);
  mTree := TPascalParser.Parse(mFixed);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
  Assert.AreEqual(0, Integer(Length(VersionFindings(mFixed, '23.0', ''))));
end;

procedure TExpressionRulesTests.ConditionalExpressionVersionSilentCases;
var
  mSource: string;
begin
  mSource := Werte('  Wert := if Fertig then 1 else 2;'#10);
  // Ab Delphi 13 und ohne bekannte Version still.
  Assert.AreEqual(0, Integer(Length(VersionFindings(mSource, '37.0', ''))));
  Assert.AreEqual(0, Integer(Length(VersionFindings(mSource, '', ''))));
  Assert.AreEqual(0, Integer(Length(VersionFindings(mSource, '23.0',
    '{"rules": {"conditional-expression-version": "off"}}'))));
  // Zweige, die nach der Version fragen, sind gewollt; andere Bedingungen nicht.
  Assert.AreEqual(0, Integer(Length(VersionFindings(Werte('  {$IF CompilerVersion >= 37}'#10 +
    '  Wert := if Fertig then 1 else 2;'#10'  {$ELSE}'#10'  Wert := 1;'#10'  {$ENDIF}'#10), '23.0', ''))));
  Assert.AreEqual(0, Integer(Length(VersionFindings(Werte('  {$IFDEF VER370}'#10 +
    '  Wert := if Fertig then 1 else 2;'#10'  {$ENDIF}'#10), '23.0', ''))));
  Assert.AreEqual(1, Integer(Length(VersionFindings(Werte('  {$IFDEF DEBUG}'#10 +
    '  Wert := if Fertig then 1 else 2;'#10'  {$ENDIF}'#10), '23.0', ''))));
  Assert.IsTrue(TConditionalExpressionVersionRule.IsVersionDirective('{$IF RTLVersion >= 37}'));
  Assert.IsTrue(TConditionalExpressionVersionRule.IsVersionDirective('{$IFDEF VER360}'));
  Assert.IsFalse(TConditionalExpressionVersionRule.IsVersionDirective('{$IFDEF SERVER360}'));
  Assert.IsFalse(TConditionalExpressionVersionRule.IsVersionDirective('{$IFDEF DEBUG}'));
end;

procedure TExpressionRulesTests.ConditionalExpressionVersionSafeFixes;

  function IsSafe(const AStatements: string): Boolean;
  var
    mFindings: TArray<TRuleFinding>;
  begin
    mFindings := VersionFindings(Werte(AStatements), '23.0', '');
    Assert.AreEqual(1, Integer(Length(mFindings)), AStatements);
    Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)), AStatements);
    Result := mFindings[0].Fixes[0].Safe;
  end;

begin
  Assert.IsTrue(IsSafe('  Wert := if Fertig then 1 else 2;'#10), 'Zuweisung');
  Assert.IsTrue(IsSafe('  Wert := (if Fertig then 1 else 2);'#10), 'Zuweisung in Klammern');
  Assert.IsTrue(IsSafe('  Exit(if Fertig then 1 else 2);'#10), 'Exit');
  Assert.IsTrue(IsSafe('  var Neu: Integer := if Fertig then 1 else 2;'#10), 'Inline-Variable');
  // Als Argument kann jeder Zweig eine andere Überladung wählen; im größeren Ausdruck ebenso.
  Assert.IsFalse(IsSafe('  Ausgeben(if Fertig then 1 else 2.5);'#10), 'Argument');
  Assert.IsFalse(IsSafe('  Wert := Length(if Fertig then ''a'' else ''bc'');'#10), 'Argument in der Zuweisung');
end;

initialization
  TDUnitX.RegisterTestFixture(TExpressionRulesTests);

end.
