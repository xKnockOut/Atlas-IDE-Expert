unit Rules.Internals.Builtin.Properties.Shapes.Tests;

// Gelesene Property-Deklarationen (Rules.Internals.Builtin.Properties.Shapes): Zugriffe hinter read und write mit
// Feldselektoren, Typtext, Übergabeart der Parameter einer Signatur.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPropertyShapesTests = class
  public
    [Test]
    procedure ReadsAccessorsAndType;
    [Test]
    procedure ReadsFieldSelectors;
    [Test]
    procedure ParamModifiersPerName;
    [Test]
    procedure ClauseNamesReadAndWrite;
    /// <summary>#4588: {$I+} und {$I-} schalten die E/A-Prüfung um und binden nichts ein.</summary>
    [Test]
    procedure IoSwitchIsNoInclude;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Rules.Internals.Builtin.Properties.Shapes;

function Shape(const AText: string): TPropertyShape;
var
  mTokens: TArray<TPascalToken>;
begin
  mTokens := TPascalLexer.Tokenize(AText);
  Assert.IsTrue(ParseProperty(AText, mTokens, 0, Result), AText);
end;

/// <summary>TypeHasInclude für eine Klasse über drei Zeilen mit ADirective in der mittleren.</summary>
function HasInclude(const ADirective: string): Boolean;
var
  mType: TIndexSymbol;
begin
  mType := Default(TIndexSymbol);
  mType.Range.EndPos.Line := 2;
  Result := TypeHasInclude(TPascalLexer.Tokenize('TKunde = class'#10 + ADirective + #10'end;'), mType);
end;

{ TPropertyShapesTests }

procedure TPropertyShapesTests.ReadsAccessorsAndType;
var
  mShape: TPropertyShape;
begin
  mShape := Shape('property Name: string read FName write SetName;');
  Assert.AreEqual('string', mShape.TypeText);
  Assert.AreEqual(2, Integer(Length(mShape.Accessors)));
  Assert.IsFalse(mShape.Accessors[0].IsWrite);
  Assert.AreEqual('FName', mShape.Accessors[0].Name);
  Assert.IsTrue(mShape.Accessors[1].IsWrite);
  Assert.AreEqual('SetName', mShape.Accessors[1].Name);
end;

procedure TPropertyShapesTests.IoSwitchIsNoInclude;
begin
  Assert.IsTrue(HasInclude('{$I KundeFelder.inc}'));
  Assert.IsTrue(HasInclude('(*$INCLUDE KundeFelder.inc*)'));
  Assert.IsFalse(HasInclude('{$I-}'));
  Assert.IsFalse(HasInclude('{$I+}'));
end;

procedure TPropertyShapesTests.ReadsFieldSelectors;
var
  mShape: TPropertyShape;
begin
  mShape := Shape('property X: Integer read FPoint.X;');
  Assert.AreEqual(1, Integer(Length(mShape.Accessors)));
  Assert.AreEqual('FPoint', mShape.Accessors[0].Name);
  Assert.AreEqual('X', string.Join('.', mShape.Accessors[0].Selectors));
end;

procedure TPropertyShapesTests.ParamModifiersPerName;
begin
  Assert.AreEqual('const|const|var|', string.Join('|',
    ParamModifiers('procedure P(const A, B: string; var C: Integer; D: Byte)')));
  Assert.AreEqual(0, Integer(Length(ParamModifiers('procedure Ohne'))));
end;

procedure TPropertyShapesTests.ClauseNamesReadAndWrite;
var
  mAccessor: TPropertyAccessor;
begin
  mAccessor := Default(TPropertyAccessor);
  Assert.AreEqual('read', ClauseOf(mAccessor));
  mAccessor.IsWrite := True;
  Assert.AreEqual('write', ClauseOf(mAccessor));
end;

initialization
  TDUnitX.RegisterTestFixture(TPropertyShapesTests);

end.
