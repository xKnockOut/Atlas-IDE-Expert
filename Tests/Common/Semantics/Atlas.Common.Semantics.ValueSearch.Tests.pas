unit Atlas.Common.Semantics.ValueSearch.Tests;

// Tests für die Suche nach Werten (#2607): Eingabe lesen (dezimal, hex, binär, Trenner, Zeichen, RGB, benannte
// Farbe, Ausdruck) und Fundstellen in allen Schreibweisen samt Konstanten aus anderen Units.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.ValueSearch;

type
  [TestFixture]
  TValueSearchTests = class
  private
    FIndex: ISymbolIndex;
    FConstants: TValueConstants;
    function ValueOf(const AText: string): Int64;
    /// <summary>Fundstellen zu AQuery in cUnitFarben als "Zeile:Text (Form)", mit Komma getrennt.</summary>
    function Found(const AQuery: string; ASystemColors: Boolean = False): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ParsesAllNotations;
    [Test]
    procedure RejectsTextWithoutValue;
    [Test]
    procedure FindsColorInAllNotations;
    [Test]
    procedure SystemColorsOnlyOnRequest;
    [Test]
    procedure FindsExpressionsAndConstants;
    [Test]
    procedure IgnoresCommentsStringsAndBinaryMinus;
    [Test]
    procedure MatchesThirtyTwoBitNegatives;
    [Test]
    procedure ConstantFromOtherUnit;
    [Test]
    procedure SeparatorsBinaryAndChars;
    [Test]
    procedure FormNames;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor;

const
  cUnitBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'const'#10 +
    '  cSekunde = 1000;'#10 +
    '  cMinute = 60 * cSekunde;'#10 +
    '  cDoppelt = 1;'#10 +
    'implementation'#10 +
    'end.';

  cUnitAndere =
    'unit Andere;'#10 +
    'interface'#10 +
    'const'#10 +
    // Gleicher Name, anderer Wert: der Name ist mehrdeutig und zählt nicht.
    '  cDoppelt = 2;'#10 +
    'implementation'#10 +
    'end.';

  cUnitFarben =
    'unit Farben;'#10 +                         // 0
    'interface'#10 +                            // 1
    'uses Basis;'#10 +                          // 2
    'const'#10 +                                // 3
    '  cPanel = $00F0F0F0;'#10 +                // 4
    '  cTimeoutMs = 10 * cMinute;'#10 +         // 5
    'implementation'#10 +                       // 6
    'procedure P;'#10 +                         // 7
    'begin'#10 +                                // 8
    '  C := $F0F0F0;'#10 +                      // 9
    '  C := 15790320;'#10 +                     // 10
    '  C := RGB(240, 240, 240);'#10 +           // 11
    '  C := cPanel;'#10 +                       // 12
    '  C := clBtnFace;'#10 +                    // 13
    '  T := 600000;'#10 +                       // 14
    '  T := 10 * 60 * 1000;'#10 +               // 15
    '  T := cTimeoutMs;'#10 +                   // 16
    '  T := (cMinute * 10);'#10 +               // 17
    '  // 15790320 im Kommentar'#10 +           // 18
    '  S := ''15790320'';'#10 +                 // 19
    '  D := X - 5;'#10 +                        // 20
    '  D := -5;'#10 +                           // 21
    '  D := 1_000_000 + %1010;'#10 +            // 22
    '  D := Ord(#13) + cDoppelt;'#10 +          // 23
    '  D := $FFFFFFFB;'#10 +                    // 24
    '  D := Foo(255, clRed);'#10 +              // 25
    'end;'#10 +                                 // 26
    'end.';

procedure TValueSearchTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, 'C:\P\Basis.pas', nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitAndere, 'C:\P\Andere.pas', nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitFarben, 'C:\P\Farben.pas', nil));
  FConstants := TValueConstants.Create(FIndex);
end;

procedure TValueSearchTests.TearDown;
begin
  FConstants.Free;
  FIndex := nil;
end;

function TValueSearchTests.ValueOf(const AText: string): Int64;
var
  mQuery: TValueQuery;
  mError: string;
begin
  Assert.IsTrue(TValueQuery.TryParse(AText, FConstants, mQuery, mError), AText + ': ' + mError);
  Result := mQuery.Value;
end;

function TValueSearchTests.Found(const AQuery: string; ASystemColors: Boolean): string;
var
  mQuery: TValueQuery;
  mError: string;
  mHit: TValueHit;
begin
  Assert.IsTrue(TValueQuery.TryParse(AQuery, FConstants, mQuery, mError), mError);
  mQuery.SystemColors := ASystemColors;
  Result := '';
  for mHit in TValueSearch.Find(cUnitFarben, mQuery, FConstants) do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + Format('%d:%s (%s)', [mHit.Range.StartPos.Line, mHit.Text, TValueSearch.FormName(mHit)]);
  end;
end;

procedure TValueSearchTests.ParsesAllNotations;
begin
  Assert.AreEqual(Int64(15790320), ValueOf('$00F0F0F0'));
  Assert.AreEqual(Int64(15790320), ValueOf(' 15790320 '));
  Assert.AreEqual(Int64(255), ValueOf('0xFF'));
  Assert.AreEqual(Int64(10), ValueOf('%1010'));
  Assert.AreEqual(Int64(1000000), ValueOf('1_000_000'));
  Assert.AreEqual(Int64(13), ValueOf('#13'));
  Assert.AreEqual(Int64(15790320), ValueOf('RGB(240, 240, 240)'));
  Assert.AreEqual(Int64(255), ValueOf('clRed'));
  Assert.AreEqual(Int64(600000), ValueOf('10 * 60 * 1000'));
  Assert.AreEqual(Int64(-2147467259), ValueOf('-2147467259'));
  // Konstanten des Index als Eingabe.
  Assert.AreEqual(Int64(60000), ValueOf('cMinute'));
end;

procedure TValueSearchTests.RejectsTextWithoutValue;
var
  mQuery: TValueQuery;
  mError: string;
begin
  Assert.IsFalse(TValueQuery.TryParse('Kunde', FConstants, mQuery, mError));
  Assert.AreNotEqual('', mError);
  Assert.IsFalse(TValueQuery.TryParse('', FConstants, mQuery, mError));
  Assert.IsFalse(TValueQuery.TryParse('1.5', FConstants, mQuery, mError));
  // Mehrdeutige Konstante: kein Wert.
  Assert.IsFalse(TValueQuery.TryParse('cDoppelt', FConstants, mQuery, mError));
end;

procedure TValueSearchTests.FindsColorInAllNotations;
begin
  Assert.AreEqual('4:$00F0F0F0 (hex), 9:$F0F0F0 (hex), 10:15790320 (decimal), 11:RGB(240, 240, 240) (rgb), ' +
    '12:cPanel (constant cPanel)', Found('$00F0F0F0'));
end;

procedure TValueSearchTests.SystemColorsOnlyOnRequest;
begin
  Assert.Contains(Found('RGB(240, 240, 240)', True), '13:clBtnFace (system color)');
  Assert.DoesNotContain(Found('RGB(240, 240, 240)'), 'clBtnFace');
end;

procedure TValueSearchTests.FindsExpressionsAndConstants;
begin
  Assert.AreEqual('5:10 * cMinute (expression), 14:600000 (decimal), 15:10 * 60 * 1000 (expression), ' +
    '16:cTimeoutMs (constant cTimeoutMs), 17:cMinute * 10 (expression)', Found('600000'));
  // Die Konstante aus Basis zählt auch in Ausdrücken über ihren Namen.
  Assert.Contains(Found('cMinute'), '5:cMinute (constant cMinute)');
end;

procedure TValueSearchTests.IgnoresCommentsStringsAndBinaryMinus;
begin
  Assert.DoesNotContain(Found('15790320'), '18:');
  Assert.DoesNotContain(Found('15790320'), '19:');
  // X - 5 ist eine Subtraktion, kein -5; $FFFFFFFB ist als 32-Bit-Wert -5.
  Assert.AreEqual('21:-5 (decimal), 24:$FFFFFFFB (hex)', Found('-5'));
end;

procedure TValueSearchTests.MatchesThirtyTwoBitNegatives;
begin
  // $FFFFFFFB und -5 sind als 32-Bit-Wert gleich, wie $80004005 und -2147467259 (E_FAIL).
  Assert.AreEqual('21:-5 (decimal), 24:$FFFFFFFB (hex)', Found('$FFFFFFFB'));
  Assert.IsTrue(TValueSearch.SameValue(ValueOf('$80004005'), ValueOf('-2147467259')));
  Assert.IsFalse(TValueSearch.SameValue(ValueOf('$180004005'), ValueOf('-2147467259')));
  Assert.AreEqual('-5 ($FFFFFFFB)', TValueSearch.Display(-5));
  Assert.AreEqual('15790320 ($F0F0F0)', TValueSearch.Display(15790320));
end;

procedure TValueSearchTests.ConstantFromOtherUnit;
begin
  Assert.AreEqual('5:10 * cMinute (expression), 14:600000 (decimal), 15:10 * 60 * 1000 (expression), ' +
    '16:cTimeoutMs (constant cTimeoutMs), 17:cMinute * 10 (expression)', Found('10 * cMinute'));
  // Mehrdeutige Konstanten bleiben ungezählt.
  Assert.DoesNotContain(Found('1'), 'cDoppelt');
end;

procedure TValueSearchTests.SeparatorsBinaryAndChars;
begin
  Assert.AreEqual('22:1_000_000 (decimal)', Found('1000000'));
  // 10 steht auch in den Ausdrücken der Zeilen 5, 15 und 17, die als Ganzes einen anderen Wert haben.
  Assert.AreEqual('5:10 (decimal), 15:10 (decimal), 17:10 (decimal), 22:%1010 (binary)', Found('10'));
  Assert.AreEqual('23:#13 (char)', Found('13'));
end;

procedure TValueSearchTests.FormNames;
begin
  // 255 ist auch clRed.
  Assert.AreEqual('25:255 (decimal), 25:clRed (named color)', Found('255'));
end;

initialization
  TDUnitX.RegisterTestFixture(TValueSearchTests);

end.
