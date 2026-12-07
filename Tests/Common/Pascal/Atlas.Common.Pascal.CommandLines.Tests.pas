unit Atlas.Common.Pascal.CommandLines.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPascalCommandLinesTests = class
  public
    [Test]
    procedure SplitsCommandLines;
    /// <summary>Befehlszeilen in Kommentar, String über mehrere Zeilen oder asm zählen nicht.</summary>
    [Test]
    procedure CodeLinesSkipCommentsAndAsm;
    /// <summary>IsCodeLineIn zerlegt nur bis zur Befehlszeile und urteilt wie IsCodeLine über die ganze Datei,
    /// auch mit Kommentar, der über die Befehlszeile hinaus reicht, und verschiedenen Zeilenenden.</summary>
    [Test]
    procedure CodeLineInTextMatchesWholeFile;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.CommandLines;

{ TPascalCommandLinesTests }

procedure TPascalCommandLinesTests.SplitsCommandLines;
var
  mName, mArguments: string;
begin
  Assert.IsTrue(TPascalCommandLines.Split('  /uses A, B', mName, mArguments));
  Assert.AreEqual('uses', mName);
  Assert.AreEqual('A, B', mArguments);
  Assert.IsTrue(TPascalCommandLines.Split('/const! X = 1', mName, mArguments));
  Assert.AreEqual('const!', mName);
  Assert.IsTrue(TPascalCommandLines.Split('/guid', mName, mArguments));
  Assert.AreEqual('', mArguments);
  Assert.IsFalse(TPascalCommandLines.Split('// Kommentar', mName, mArguments));
  Assert.IsFalse(TPascalCommandLines.Split('A / B', mName, mArguments));
  Assert.IsFalse(TPascalCommandLines.Split('/ 2', mName, mArguments));
end;

procedure TPascalCommandLinesTests.CodeLinesSkipCommentsAndAsm;
var
  mTokens: TArray<TPascalToken>;
begin
  mTokens := TPascalLexer.Tokenize('begin'#10'/a'#10'{'#10'/b'#10'}'#10'asm'#10'/c'#10'end;'#10'/d');
  Assert.IsTrue(TPascalCommandLines.IsCodeLine(mTokens, 1));
  Assert.IsFalse(TPascalCommandLines.IsCodeLine(mTokens, 3));
  Assert.IsFalse(TPascalCommandLines.IsCodeLine(mTokens, 6));
  Assert.IsTrue(TPascalCommandLines.IsCodeLine(mTokens, 8));
end;

procedure TPascalCommandLinesTests.CodeLineInTextMatchesWholeFile;
const
  cText = 'begin'#13#10'/a'#13#10'{'#13#10'/b'#13#10'}'#10'asm'#13'/c'#13#10'end;'#13#10'(* x'#13#10'/e'#13#10'*)'#13#10 +
    'X := '#39#39#39#13#10'/f'#13#10#39#39#39';'#13#10'/g';
var
  mTokens: TArray<TPascalToken>;
  mLine: Integer;
begin
  mTokens := TPascalLexer.Tokenize(cText);
  for mLine := 0 to 14 do
  begin
    Assert.AreEqual(TPascalCommandLines.IsCodeLine(mTokens, mLine), TPascalCommandLines.IsCodeLineIn(cText, mLine),
      'Zeile ' + IntToStr(mLine));
  end;
  Assert.IsTrue(TPascalCommandLines.IsCodeLineIn(cText, 1));
  Assert.IsFalse(TPascalCommandLines.IsCodeLineIn(cText, 3), 'Kommentar');
  Assert.IsFalse(TPascalCommandLines.IsCodeLineIn(cText, 6), 'asm nach #13');
  Assert.IsFalse(TPascalCommandLines.IsCodeLineIn(cText, 9), 'Kommentar (* *)');
  Assert.IsTrue(TPascalCommandLines.IsCodeLineIn(cText, 14));
  Assert.IsTrue(TPascalCommandLines.IsCodeLineIn('/a', 0), 'ohne Zeilenende');
end;

initialization
  TDUnitX.RegisterTestFixture(TPascalCommandLinesTests);

end.
