unit Rules.Internals.Builtin.TypeMismatch.Check.Tests;

// Tests für den Ablauf der Prüfung type-mismatch (#1369): Bereich, Meldung und Konfidenz eines Befunds, mehrere Läufe
// mit demselben Objekt, Tiefengrenze der Ausdrücke, with, Namen von Mengen und string[N] in der Meldung, Prüfung ohne
// Index. Welche Typen zusammenpassen, prüft Rules.Internals.Builtin.TypeMismatch.Tests über die Regel.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TTypeMismatchCheck ohne die Regel davor.</summary>
  [TestFixture]
  TTypeMismatchCheckTests = class
  public
    /// <summary>Der Bereich umfasst genau den Ausdruck rechts, die Konfidenz ist hoch.</summary>
    [Test]
    procedure ReportsRangeMessageAndConfidence;
    /// <summary>Ein zweiter Lauf desselben Objekts meldet mit den gemerkten Werten dasselbe wie der erste.</summary>
    [Test]
    procedure SecondRunReportsTheSame;
    /// <summary>Unterhalb der Tiefengrenze wird gemeldet, darüber ist der Typ offen und die Prüfung still.</summary>
    [Test]
    procedure ExpressionBeyondDepthLimitIsSilent;
    /// <summary>Lange Verkettungen liest der Parser als ausgeglichenen Baum: Sie bleiben unter der Grenze.</summary>
    [Test]
    procedure LongConcatenationIsReported;
    /// <summary>with verdeckt Namen: der Rumpf bleibt ungeprüft, die Anweisung danach nicht.</summary>
    [Test]
    procedure WithBodyIsSkippedNextStatementIsChecked;
    /// <summary>Mengen aus Literalen stehen wie bei dcc mit dem Typ ihres Elements in der Meldung.</summary>
    [Test]
    procedure SetLiteralsShowTheirElementType;
    /// <summary>string[N] heißt in der Meldung ShortString, string bleibt string.</summary>
    [Test]
    procedure StringWithLengthIsShownAsShortString;
    /// <summary>Ohne Index (einzelne Datei) kennt die Prüfung die eingebauten Typen trotzdem.</summary>
    [Test]
    procedure BuiltinTypesNeedNoIndex;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Builtin.TypeMismatch.Check,
  Rules.Contract,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Lässt ein einziges TTypeMismatchCheck mehrmals über den Baum laufen.</summary>
  TRepeatedCheckRule = class(TInterfacedObject, IRule)
  private
    FRuns: Integer;
  public
    constructor Create(ARuns: Integer);
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

{ TRepeatedCheckRule }

constructor TRepeatedCheckRule.Create(ARuns: Integer);
begin
  inherited Create;
  FRuns := ARuns;
end;

function TRepeatedCheckRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('type-mismatch-check', TRuleSeverity.Error, 'TTypeMismatchCheck');
end;

procedure TRepeatedCheckRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TTypeMismatchCheck;
  mRun: Integer;
begin
  mCheck := TTypeMismatchCheck.Create(AContext, AReport);
  try
    for mRun := 1 to FRuns do
    begin
      mCheck.Run;
    end;
  finally
    mCheck.Free;
  end;
end;

/// <summary>Index, in dem nur die Unit System mit TObject steht.</summary>
function ObjectIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText('unit System;'#10'interface'#10'type'#10'  TObject = class'#10 +
    '  end;'#10'implementation'#10'end.', 'C:\BDS\source\System.pas', nil));
end;

/// <summary>Befunde nach ARuns Läufen über eine Routine mit den Anweisungen AStatements. Zeile 0 des Quelltexts ist
/// unit, die erste Anweisung steht in Zeile 14.</summary>
function RunFindings(const AStatements: string; ARuns: Integer; const AIndex: ISymbolIndex): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.IndexFindings(TRepeatedCheckRule.Create(ARuns), 'unit Fall;'#10'interface'#10'type'#10 +
    '  TKarte = record'#10'    Zahl: Integer;'#10'  end;'#10'implementation'#10'procedure Fall;'#10'var'#10 +
    '  mZahl: Integer;'#10'  mText: string;'#10'  mKurz: string[10];'#10'  mKarte: TKarte;'#10'begin'#10 +
    AStatements + 'end;'#10'end.', AIndex, '', 'Fall.pas');
end;

/// <summary>Befunde eines Laufs mit ObjectIndex als "Zeile:Spalte Meldung|" je Befund.</summary>
function RunMessages(const AStatements: string): string;
begin
  Result := TRuleAssert.PositionMessages(RunFindings(AStatements, 1, ObjectIndex));
end;

/// <summary>ATarget := AOperand, dahinter ACount - 1 mal AOperator und AOperand.</summary>
function LongAssignment(const ATarget, AOperand, AOperator: string; ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := '  ' + ATarget + ' := ' + AOperand;
  for mIndex := 2 to ACount do
  begin
    Result := Result + ' ' + AOperator + ' ' + AOperand;
  end;
  Result := Result + ';'#10;
end;

{ TTypeMismatchCheckTests }

procedure TTypeMismatchCheckTests.ReportsRangeMessageAndConfidence;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := RunFindings('  mZahl := ''abc'';'#10, 1, ObjectIndex);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Inkompatible Typen: ''Integer'' und ''string'' (wie E2010).', mFound[0].Message);
  Assert.AreEqual(14, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(11, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(14, mFound[0].Range.EndPos.Line);
  Assert.AreEqual(16, mFound[0].Range.EndPos.Character);
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence));
end;

procedure TTypeMismatchCheckTests.SecondRunReportsTheSame;
var
  mOnce, mTwice: TArray<TRuleFinding>;
  mText: string;
begin
  mText := '  mZahl := mText;'#10'  if mKarte = nil then'#10'    Exit;'#10;
  mOnce := RunFindings(mText, 1, ObjectIndex);
  mTwice := RunFindings(mText, 2, ObjectIndex);
  Assert.AreEqual(2, Integer(Length(mOnce)));
  Assert.AreEqual(4, Integer(Length(mTwice)));
  // Die Engine ordnet nach der Stelle: Jeder Befund steht zweimal hintereinander.
  Assert.AreEqual(TRuleAssert.PositionMessages([mOnce[0], mOnce[0], mOnce[1], mOnce[1]]),
    TRuleAssert.PositionMessages(mTwice));
end;

procedure TTypeMismatchCheckTests.ExpressionBeyondDepthLimitIsSilent;
begin
  // Minus ist nicht assoziativ: Der Baum ist so tief wie die Kette lang.
  Assert.AreEqual('14:11 Inkompatible Typen: ''string'' und ''Integer'' (wie E2010).|',
    RunMessages(LongAssignment('mText', 'mZahl', '-', 60)));
  Assert.AreEqual('', RunMessages(LongAssignment('mText', 'mZahl', '-', 70)));
  Assert.AreEqual('', RunMessages(LongAssignment('mText', 'mZahl', '-', 2000)));
end;

procedure TTypeMismatchCheckTests.LongConcatenationIsReported;
begin
  Assert.AreEqual('14:11 Inkompatible Typen: ''Integer'' und ''string'' (wie E2010).|',
    RunMessages(LongAssignment('mZahl', 'mText', '+', 2000)));
end;

procedure TTypeMismatchCheckTests.WithBodyIsSkippedNextStatementIsChecked;
begin
  Assert.AreEqual('16:11 Inkompatible Typen: ''Integer'' und ''string'' (wie E2010).|',
    RunMessages('  with mKarte do'#10'    mZahl := ''abc'';'#10'  mZahl := ''abc'';'#10));
end;

procedure TTypeMismatchCheckTests.SetLiteralsShowTheirElementType;
begin
  Assert.AreEqual('14:11 Inkompatible Typen: ''AnsiChar'' und ''Integer'' (wie E2010).|',
    RunMessages('  if 1 in ([''a''] + [1, 2]) then'#10'    Exit;'#10));
  Assert.AreEqual('', RunMessages('  if 1 in ([3] + [1, 2]) then'#10'    Exit;'#10));
end;

procedure TTypeMismatchCheckTests.StringWithLengthIsShownAsShortString;
begin
  Assert.AreEqual('14:11 Inkompatible Typen: ''Integer'' und ''ShortString'' (wie E2010).|',
    RunMessages('  mZahl := mKurz;'#10));
  Assert.AreEqual('14:11 Inkompatible Typen: ''Integer'' und ''string'' (wie E2010).|',
    RunMessages('  mZahl := mText;'#10));
end;

procedure TTypeMismatchCheckTests.BuiltinTypesNeedNoIndex;
begin
  Assert.AreEqual('14:11 Inkompatible Typen: ''Integer'' und ''string'' (wie E2010).|',
    TRuleAssert.PositionMessages(RunFindings('  mZahl := mText;'#10'  mText := ''abc'';'#10, 1, nil)));
end;

end.
