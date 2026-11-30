unit Atlas.Common.Semantics.ConstantTexts.Tests;

// Werte konstanter Gleitkomma-, Text- und Mengenausdrücke für „Typ des Ausdrucks“ (#2561).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConstantTextsTests = class
  public
    [Test]
    procedure FloatDivisionAndPrecision;
    [Test]
    procedure TextConcatenationQuotedAndCut;
    [Test]
    procedure SetUnionDifferenceAndRange;
    [Test]
    procedure UnsafeExpressionsHaveNoValue;
    [Test]
    procedure IntegersStayInValue;
    [Test]
    procedure SwitchOffConstValue;
    [Test]
    [Category('Benchmark')]
    procedure ValuesStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ExpressionTypes.Contract,
  Atlas.Common.Semantics.ExpressionTypes;

const
  cFile = 'C:\P\Werte.pas';
  cUnit =
    'unit Werte;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TStil = (fsBold, fsItalic, fsUnderline);'#10 +
    '  TStile = set of TStil;'#10 +
    '  TZiffern = set of Byte;'#10 +
    'const'#10 +
    '  cTimeout = 2500;'#10 +
    '  cFaktor = 1.5;'#10 +
    '  cPrefix = ''Atlas'';'#10 +
    '  cTab = #9;'#10 +
    '  cExtra = [fsItalic];'#10 +
    '  cTyped: Double = 0.25;'#10 +
    '  cLang = ''0123456789012345678901234567890123456789012345678901234567890123456789'';'#10 +
    'procedure Lauf;'#10 +
    'implementation'#10 +
    'procedure Lauf;'#10 +
    'var'#10 +
    '  D: Double;'#10 +
    '  E: Extended;'#10 +
    '  S: Single;'#10 +
    '  T: string;'#10 +
    '  M: TStile;'#10 +
    '  Z: TZiffern;'#10 +
    'begin'#10 +
    '  E := cTimeout / 1000;'#10 +
    '  D := cFaktor * 2;'#10 +
    '  S := 1 / 3;'#10 +
    '  E := -cFaktor;'#10 +
    '  T := cPrefix + ''.x'';'#10 +
    '  T := cPrefix + cTab + ''It''''s'';'#10 +
    '  T := cLang + cLang;'#10 +
    '  M := [fsBold] + cExtra;'#10 +
    '  M := [fsBold, fsItalic, fsBold] - cExtra;'#10 +
    '  M := [fsBold, fsItalic] * cExtra;'#10 +
    '  Z := [1..3, 7];'#10 +
    '  E := cTimeout / 0;'#10 +
    '  D := cTyped * 2;'#10 +
    '  D := D * 2;'#10 +
    '  T := T + ''x'';'#10 +
    '  M := M + [fsBold];'#10 +
    '  E := cTimeout * 2;'#10 +
    'end;'#10 +
    'end.';

function Describe(const AExpression: string; AConstValue: Boolean): TExpressionTypeInfo;
var
  mIndex: ISymbolIndex;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mTypes: TExpressionTypes;
  mOptions: TExpressionTypeOptions;
  mStart: Integer;
begin
  mStart := Pos(AExpression, cUnit, Pos('begin', cUnit)) - 1;
  Assert.IsTrue(mStart >= 0, AExpression);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
  mOptions := TExpressionTypeOptions.Default;
  mOptions.ConstValue := AConstValue;
  mTree := TSyntaxTreeCache.Parse(cUnit);
  mResolver := TNameResolver.Create(mIndex);
  try
    mResolver.PinTree(mTree, cFile);
    try
      mTypes := TExpressionTypes.Create(mResolver, mTree, cFile, cUnit, mIndex, mOptions);
      try
        Result := mTypes.DescribeAt(mStart, mStart + Length(AExpression), False);
      finally
        mTypes.Free;
      end;
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

function ValueText(const AExpression: string): string;
var
  mInfo: TExpressionTypeInfo;
begin
  mInfo := Describe(AExpression, True);
  Assert.IsTrue(mInfo.Found, AExpression);
  Result := mInfo.ValueText;
end;

{ TConstantTextsTests }

procedure TConstantTextsTests.FloatDivisionAndPrecision;
var
  mInfo: TExpressionTypeInfo;
begin
  Assert.AreEqual('2.5', ValueText('cTimeout / 1000'));
  Assert.AreEqual('3.0', ValueText('cFaktor * 2'));
  // / rechnet immer in Extended: 15 Stellen.
  Assert.AreEqual('0.333333333333333', ValueText('1 / 3'));
  mInfo := Describe('cPrefix + cTab', True);
  Assert.AreEqual('string', mInfo.TypeName, 'Zeichenkonstante #9 ist Char, nicht Integer');
  Assert.AreEqual('-1.5', ValueText('-cFaktor'));
  Assert.AreEqual('1.5', ValueText('cFaktor'), 'Konstante allein');
end;

procedure TConstantTextsTests.TextConcatenationQuotedAndCut;
var
  mText: string;
begin
  Assert.AreEqual('''Atlas.x''', ValueText('cPrefix + ''.x'''));
  Assert.AreEqual('''Atlas''#9''It''''s''', ValueText('cPrefix + cTab + ''It''''s'''));
  mText := ValueText('cLang + cLang');
  Assert.IsTrue(mText.EndsWith('…'), mText);
  Assert.IsTrue(Length(mText) < 70, mText);
end;

procedure TConstantTextsTests.SetUnionDifferenceAndRange;
begin
  Assert.AreEqual('[fsBold, fsItalic]', ValueText('[fsBold] + cExtra'));
  Assert.AreEqual('[fsBold]', ValueText('[fsBold, fsItalic, fsBold] - cExtra'));
  Assert.AreEqual('[fsItalic]', ValueText('[fsBold, fsItalic] * cExtra'));
  Assert.AreEqual('[1, 2, 3, 7]', ValueText('[1..3, 7]'));
end;

procedure TConstantTextsTests.UnsafeExpressionsHaveNoValue;
begin
  Assert.AreEqual('', ValueText('cTimeout / 0'), 'Division durch null');
  Assert.AreEqual('', ValueText('cTyped * 2'), 'typisierte Konstante');
  Assert.AreEqual('', ValueText('D * 2'), 'Variable');
  Assert.AreEqual('', ValueText('T + ''x'''), 'Variable');
  Assert.AreEqual('', ValueText('M + [fsBold]'), 'Variable');
end;

procedure TConstantTextsTests.IntegersStayInValue;
var
  mInfo: TExpressionTypeInfo;
begin
  mInfo := Describe('cTimeout * 2', True);
  Assert.IsTrue(mInfo.HasValue);
  Assert.AreEqual(Int64(5000), mInfo.Value);
  Assert.AreEqual('', mInfo.ValueText);
end;

procedure TConstantTextsTests.SwitchOffConstValue;
begin
  Assert.AreEqual('', Describe('cTimeout / 1000', False).ValueText);
end;

procedure TConstantTextsTests.ValuesStayFast;
var
  mWatch: TStopwatch;
  mRound: Integer;
begin
  // Zwanzig Auswertungen samt Parsen und Index bleiben deutlich unter einer Sekunde.
  mWatch := TStopwatch.StartNew;
  for mRound := 1 to 20 do
  begin
    Assert.AreEqual('[fsBold, fsItalic]', ValueText('[fsBold] + cExtra'));
  end;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 1000, IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

end.
