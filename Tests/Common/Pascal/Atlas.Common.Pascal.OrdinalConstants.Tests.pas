unit Atlas.Common.Pascal.OrdinalConstants.Tests;

// Tests der Auswertung ordinaler Konstantenausdrücke (#983): Zahlen in allen
// Schreibweisen, Zeichen, Operatoren mit Vorrang, Ord/Chr/Succ/Pred und
// Umwandlungen, Namen über die Rückfrage und nicht auswertbare Ausdrücke.
// Umwandlungen schneiden ab wie Delphi (#1324): Cardinal(-1), Integer($80000000).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TOrdinalConstantsTests = class
  public
    [Test]
    procedure NumbersInAllNotations;
    [Test]
    procedure CharactersAndStrings;
    [Test]
    procedure OperatorsAndPrecedence;
    [Test]
    procedure FunctionsAndCasts;
    [Test]
    procedure NamesThroughLookup;
    [Test]
    procedure NotEvaluable;
    [Test]
    procedure SizeOfHighLowOfFixedTypes;
    [Test]
    procedure CheckGivesReason;
    [Test]
    procedure CastsTruncateLikeDelphi;
    [Test]
    procedure RangeCountWithoutOverflow;
    [Test]
    procedure NotOnBooleans;
    /// <summary>Typ einer Zahl: der erste, in den ihr Wert passt (#4590).</summary>
    [Test]
    procedure NumberTypeGrowsWithValue;
    /// <summary>Sehr viele Vorzeichen vor einem Wert sprengen den Stapel nicht (#4631).</summary>
    [Test]
    procedure ManySignsNeedNoStack;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.OrdinalConstants;

function ValueOf(const AText: string): Int64;
begin
  Assert.IsTrue(TOrdinalConstants.Evaluate(AText, nil, Result), AText);
end;

procedure Unknown(const AText: string);
var
  mValue: Int64;
begin
  Assert.IsFalse(TOrdinalConstants.Evaluate(AText, nil, mValue), AText);
end;

/// <summary>Kennt cEins (1) und cSieben (7).</summary>
function Lookup: TOrdinalNameLookup;
begin
  Result :=
    function(const ANames: TArray<string>; ATokenIndex: Integer; out AValue: Int64): Boolean
    begin
      AValue := 1;
      if ANames[0] = 'cSieben' then
      begin
        AValue := 7;
      end;
      Result := (ANames[0] = 'cEins') or (ANames[0] = 'cSieben');
    end;
end;

{ TOrdinalConstantsTests }

procedure TOrdinalConstantsTests.NumbersInAllNotations;
begin
  Assert.AreEqual(Int64(42), ValueOf('42'));
  Assert.AreEqual(Int64(255), ValueOf('$FF'));
  Assert.AreEqual(Int64(5), ValueOf('%101'));
  Assert.AreEqual(Int64(8), ValueOf('&10'));
  Assert.AreEqual(Int64(1000000), ValueOf('1_000_000'));
  Assert.AreEqual(Int64(-3), ValueOf('-3'));
end;

procedure TOrdinalConstantsTests.CharactersAndStrings;
begin
  Assert.AreEqual(Int64(97), ValueOf('''a'''));
  Assert.AreEqual(Int64(39), ValueOf(''''''''''));
  Assert.AreEqual(Int64(13), ValueOf('#13'));
  Assert.AreEqual(Int64(13), ValueOf('#$0D'));
  Unknown('''ab''');
  Unknown('#13#10');
  Unknown('''a''#0');
end;

procedure TOrdinalConstantsTests.OperatorsAndPrecedence;
begin
  Assert.AreEqual(Int64(7), ValueOf('1 + 2 * 3'));
  Assert.AreEqual(Int64(9), ValueOf('(1 + 2) * 3'));
  Assert.AreEqual(Int64(3), ValueOf('7 div 2'));
  Assert.AreEqual(Int64(1), ValueOf('7 mod 2'));
  Assert.AreEqual(Int64(16), ValueOf('1 shl 4'));
  Assert.AreEqual(Int64(6), ValueOf('$F and 6'));
  Assert.AreEqual(Int64(7), ValueOf('3 or 4'));
  Assert.AreEqual(Int64(6), ValueOf('5 xor 3'));
  Assert.AreEqual(Int64(-1), ValueOf('not 0'));
  Assert.AreEqual(Int64(1), ValueOf('True'));
end;

procedure TOrdinalConstantsTests.FunctionsAndCasts;
begin
  Assert.AreEqual(Int64(120), ValueOf('Ord(''x'')'));
  Assert.AreEqual(Int64(65), ValueOf('Chr(65)'));
  Assert.AreEqual(Int64(4), ValueOf('Succ(3)'));
  Assert.AreEqual(Int64(2), ValueOf('Pred(3)'));
  Assert.AreEqual(Int64(200), ValueOf('Byte(200)'));
  Unknown('Length(''abc'')');
  // Low und High eingebauter Typen, MaxInt (#1083).
  Assert.AreEqual(Int64(2147483647), ValueOf('High(Integer)'));
  Assert.AreEqual(Int64(-128), ValueOf('Low(ShortInt)'));
  Assert.AreEqual(Int64(4294967295), ValueOf('High(Cardinal)'));
  Assert.AreEqual(Int64(65535), ValueOf('High(Char)'));
  Assert.AreEqual(Int64(2147483646), ValueOf('MaxInt - 1'));
  Unknown('High(NativeInt)');
  Unknown('High(Werte)');
  Unknown('High(Integer');
end;

procedure TOrdinalConstantsTests.NamesThroughLookup;
var
  mTokens: TArray<TPascalToken>;
  mValue: Int64;
  mSeen: string;
  mLookup: TOrdinalNameLookup;
begin
  mSeen := '';
  mLookup :=
    function(const ANames: TArray<string>; ATokenIndex: Integer; out AValue: Int64): Boolean
    begin
      mSeen := mSeen + string.Join('.', ANames) + '@' + IntToStr(ATokenIndex) + ' ';
      AValue := 10;
      Result := ANames[High(ANames)] = 'Max';
    end;
  mTokens := TPascalLexer.Tokenize('Max + TGrenzen.Max');
  Assert.IsTrue(TOrdinalConstants.Evaluate(mTokens, 0, High(mTokens), mLookup, mValue));
  Assert.AreEqual(Int64(20), mValue);
  Assert.AreEqual('Max@0 TGrenzen.Max@2 ', mSeen);
  Assert.IsFalse(TOrdinalConstants.Evaluate('Min + 1', mLookup, mValue));
  // Nur die Token AFirst..ALast zählen.
  mTokens := TPascalLexer.Tokenize('1, 2..5');
  Assert.IsTrue(TOrdinalConstants.Evaluate(mTokens, 2, 2, nil, mValue));
  Assert.AreEqual(Int64(2), mValue);
  mSeen := '';
end;

procedure TOrdinalConstantsTests.NotEvaluable;
begin
  Unknown('');
  Unknown('1.5');
  Unknown('1 / 2');
  Unknown('1 div 0');
  Unknown('1 +');
  Unknown('(1');
  Unknown('1 2');
  Unknown('$7FFFFFFFFFFFFFFF * 2');
  Unknown('99999999999999999999');
  Unknown('Foo');
end;

procedure TOrdinalConstantsTests.SizeOfHighLowOfFixedTypes;
begin
  Assert.AreEqual(Int64(255), ValueOf('High(Byte)'));
  Assert.AreEqual(Int64(-128), ValueOf('Low(ShortInt)'));
  Assert.AreEqual(Int64(4), ValueOf('SizeOf(Integer)'));
  Assert.AreEqual(Int64(8), ValueOf('SizeOf(Double)'));
  Assert.AreEqual(Int64(2), ValueOf('SizeOf(Char)'));
  Assert.AreEqual(Int64(High(Int64)), ValueOf('High(Int64)'));
  Assert.AreEqual(Int64(16), ValueOf('SizeOf(Int64) * 2'));
  // Plattformabhängig oder unbekannt.
  Unknown('SizeOf(NativeInt)');
  Unknown('SizeOf(Pointer)');
  Unknown('High(UInt64)');
  Unknown('High(Double)');
  Unknown('SizeOf(TKunde)');
end;

procedure TOrdinalConstantsTests.CheckGivesReason;
var
  mValue: Int64;
  mLookup: TOrdinalNameLookup;
begin
  Assert.AreEqual(Ord(TOrdinalStatus.Value), Ord(TOrdinalConstants.Check('6 div 2', nil, mValue)));
  Assert.AreEqual(Int64(3), mValue);
  Assert.AreEqual(Ord(TOrdinalStatus.DivisionByZero), Ord(TOrdinalConstants.Check('100 div 0', nil, mValue)));
  Assert.AreEqual(Ord(TOrdinalStatus.DivisionByZero), Ord(TOrdinalConstants.Check('100 mod (2 - 2)', nil, mValue)));
  Assert.AreEqual(Ord(TOrdinalStatus.Overflow), Ord(TOrdinalConstants.Check('1000000 * 1000000 * 1000000 * 1000',
    nil, mValue)));
  Assert.AreEqual(Ord(TOrdinalStatus.Overflow), Ord(TOrdinalConstants.Check('Low(Int64) - 10', nil, mValue)));
  // Lauter Operanden mit Vorzeichen: dcc rechnet in Int64 und meldet E2099 (Fall Cm.E2099, #1372).
  Assert.AreEqual(Ord(TOrdinalStatus.Overflow), Ord(TOrdinalConstants.Check('High(Int64) + 1', nil, mValue)));
  Assert.AreEqual(Ord(TOrdinalStatus.Overflow), Ord(TOrdinalConstants.Check('$7FFFFFFFFFFFFFFF * 2', nil, mValue)));
  // Mit einem möglichen UInt64-Operanden rechnet Delphi vorzeichenlos weiter: nicht sicher.
  Assert.AreEqual(Ord(TOrdinalStatus.Unknown), Ord(TOrdinalConstants.Check('UInt64(High(Int64)) + 1', nil,
    mValue)));
  Assert.AreEqual(Ord(TOrdinalStatus.Unknown), Ord(TOrdinalConstants.Check('Low(UInt64) + High(Int64) + 1', nil,
    mValue)));
  // Der Typ einer Konstanten ist unbekannt.
  mLookup :=
    function(const ANames: TArray<string>; ATokenIndex: Integer; out AValue: Int64): Boolean
    begin
      AValue := High(Int64);
      Result := True;
    end;
  Assert.AreEqual(Ord(TOrdinalStatus.Unknown), Ord(TOrdinalConstants.Check('Grenze + 1', mLookup, mValue)));
  // Unbekannter linker Teil: kein Grund.
  Assert.AreEqual(Ord(TOrdinalStatus.Unknown), Ord(TOrdinalConstants.Check('Foo div 0', nil, mValue)));
  Assert.AreEqual(Ord(TOrdinalStatus.Unknown), Ord(TOrdinalConstants.Check('1.5', nil, mValue)));
end;

procedure TOrdinalConstantsTests.CastsTruncateLikeDelphi;
begin
  // Minimalfall aus #1324: InvalidVal = Cardinal(-1) ist 4294967295, nicht -1.
  Assert.AreEqual(Int64(4294967295), ValueOf('Cardinal(-1)'));
  Assert.AreEqual(Int64(4294967294), ValueOf('Cardinal(-2)'));
  Assert.AreEqual(Int64(4294967294), ValueOf('Cardinal(Cardinal(-1) - 1)'));
  Assert.AreEqual(Int64(-2147483648), ValueOf('Integer($80000000)'));
  Assert.AreEqual(Int64(-1), ValueOf('Integer($FFFFFFFF)'));
  Assert.AreEqual(Int64(-2128831035), ValueOf('Integer($811C9DC5)'));
  Assert.AreEqual(Int64(44), ValueOf('Byte(300)'));
  Assert.AreEqual(Int64(-1), ValueOf('ShortInt(255)'));
  Assert.AreEqual(Int64(65535), ValueOf('Word(-1)'));
  Assert.AreEqual(Int64(65535), ValueOf('UInt16(-1)'));
  Assert.AreEqual(Int64(4294967295), ValueOf('UInt32($FFFFFFFF)'));
  Assert.AreEqual(Int64(-1), ValueOf('Int64(-1)'));
  Assert.AreEqual(Int64(9223372036854775807), ValueOf('UInt64(High(Int64))'));
  // Werte, die in jeden Zieltyp passen, bleiben.
  Assert.AreEqual(Int64(200), ValueOf('Cardinal(200)'));
  Assert.AreEqual(Int64(-5), ValueOf('NativeInt(-5)'));
  Assert.AreEqual(Int64(-5), ValueOf('LongInt(-5)'));
  // Über High(Int64) bzw. abhängig von der Plattform: unbekannt.
  Unknown('UInt64(-1)');
  Unknown('NativeUInt(-1)');
  Unknown('LongWord(-1)');
  Unknown('NativeInt($100000000)');
end;

procedure TOrdinalConstantsTests.RangeCountWithoutOverflow;
begin
  Assert.AreEqual(Int64(3), TOrdinalConstants.RangeCount(0, 2, 100));
  Assert.AreEqual(Int64(1), TOrdinalConstants.RangeCount(-5, -5, 100));
  Assert.AreEqual(Int64(0), TOrdinalConstants.RangeCount(2, 1, 100));
  Assert.AreEqual(Int64(100), TOrdinalConstants.RangeCount(0, 99, 100));
  Assert.AreEqual(Int64(100), TOrdinalConstants.RangeCount(0, 100, 100));
  // Über High(Int64) Werte (#4083): High - Low + 1 liefe über.
  Assert.AreEqual(High(Int64), TOrdinalConstants.RangeCount(0, High(Int64), High(Int64)));
  Assert.AreEqual(High(Int64), TOrdinalConstants.RangeCount(-1, High(Int64), High(Int64)));
  Assert.AreEqual(Int64(100), TOrdinalConstants.RangeCount(Low(Int64), High(Int64), 100));
  Assert.AreEqual(High(Int64), TOrdinalConstants.RangeCount(Low(Int64), -1, High(Int64)));
  Assert.AreEqual(High(Int64), TOrdinalConstants.RangeCount(Low(Int64) + 1, 0, High(Int64)));
end;

procedure TOrdinalConstantsTests.NotOnBooleans;
var
  mValue: Int64;
begin
  // #4596: not verneint einen Boolean logisch, eine Ganzzahl bitweise.
  Assert.AreEqual(Int64(0), ValueOf('not True'));
  Assert.AreEqual(Int64(1), ValueOf('not False'));
  Assert.AreEqual(Int64(1), ValueOf('not (True and False)'));
  Assert.AreEqual(Int64(-2), ValueOf('not 1'));
  Assert.AreEqual(Int64(-3), ValueOf('not (1 + 1)'));
  // Der Wert 0 oder 1 einer Konstanten sagt nicht, ob sie ein Boolean ist.
  Assert.IsFalse(TOrdinalConstants.Evaluate('not cEins', Lookup(), mValue));
  Assert.IsTrue(TOrdinalConstants.Evaluate('not cSieben', Lookup(), mValue));
  Assert.AreEqual(Int64(-8), mValue);
end;

procedure TOrdinalConstantsTests.NumberTypeGrowsWithValue;
begin
  Assert.AreEqual('Integer', TOrdinalConstants.NumberType('2147483647'));
  Assert.AreEqual('Integer', TOrdinalConstants.NumberType('2147483648', True));
  Assert.AreEqual('Cardinal', TOrdinalConstants.NumberType('2147483648'));
  Assert.AreEqual('Cardinal', TOrdinalConstants.NumberType('$FFFF_FFFF'));
  Assert.AreEqual('Int64', TOrdinalConstants.NumberType('4294967296'));
  Assert.AreEqual('Int64', TOrdinalConstants.NumberType('4294967295', True));
  Assert.AreEqual('Int64', TOrdinalConstants.NumberType('9223372036854775808', True));
  Assert.AreEqual('UInt64', TOrdinalConstants.NumberType('$8000000000000000'));
  Assert.AreEqual('Extended', TOrdinalConstants.NumberType('1.5'));
  Assert.AreEqual('Extended', TOrdinalConstants.NumberType('1e3'));
  Assert.AreEqual('Integer', TOrdinalConstants.NumberType('$1E3'));
  Assert.AreEqual('Integer', TOrdinalConstants.NumberType('$'));
end;

procedure TOrdinalConstantsTests.ManySignsNeedNoStack;
var
  mValue: Int64;
begin
  Assert.IsTrue(TOrdinalConstants.Evaluate(StringOfChar('-', 400001) + '7', nil, mValue));
  Assert.AreEqual<Int64>(-7, mValue);
  // Die Reihenfolge der Vorzeichen zählt.
  Assert.IsTrue(TOrdinalConstants.Evaluate('not -+5', nil, mValue));
  Assert.AreEqual<Int64>(4, mValue);
  Assert.IsTrue(TOrdinalConstants.Evaluate('-not 5', nil, mValue));
  Assert.AreEqual<Int64>(6, mValue);
end;

initialization

  TDUnitX.RegisterTestFixture(TOrdinalConstantsTests);

end.
