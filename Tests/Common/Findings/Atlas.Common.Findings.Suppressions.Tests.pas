unit Atlas.Common.Findings.Suppressions.Tests;

// Tests für die Unterdrückungskommentare: auf welche Zeile ein Kommentar wirkt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSuppressionsTests = class
  public
    [Test]
    procedure CommentAloneCoversNextLine;
    [Test]
    procedure CommentBehindCodeCoversItsLine;
    [Test]
    procedure CommentBeforeCodeCoversItsLine;
    [Test]
    procedure SecondCommentIsNoCode;
  end;

implementation

uses
  Atlas.Common.Findings.Suppressions,
  Atlas.Common.Pascal.Lexer;

/// <summary>Deckt ein Kommentar in AText die Regel "regel" in der Zeile ALine (ab 0)?</summary>
function Covered(const AText: string; ALine: Integer): Boolean;
var
  mSuppressions: TSuppressions;
begin
  mSuppressions := TSuppressions.Create(TPascalLexer.Tokenize(AText));
  try
    Result := mSuppressions.IsSuppressed('regel', ALine);
  finally
    mSuppressions.Free;
  end;
end;

{ TSuppressionsTests }

procedure TSuppressionsTests.CommentAloneCoversNextLine;
begin
  Assert.IsFalse(Covered('// lsp-ignore: regel'#13#10'A := 1;'#13#10'B := 2;', 0));
  Assert.IsTrue(Covered('// lsp-ignore: regel'#13#10'A := 1;'#13#10'B := 2;', 1));
  Assert.IsFalse(Covered('// lsp-ignore: regel'#13#10'A := 1;'#13#10'B := 2;', 2));
end;

procedure TSuppressionsTests.CommentBehindCodeCoversItsLine;
begin
  Assert.IsTrue(Covered('A := 1; // lsp-ignore: regel'#13#10'B := 2;', 0));
  Assert.IsFalse(Covered('A := 1; // lsp-ignore: regel'#13#10'B := 2;', 1));
end;

procedure TSuppressionsTests.CommentBeforeCodeCoversItsLine;
begin
  Assert.IsTrue(Covered('{ lsp-ignore: regel } A := 1;'#13#10'B := 2;', 0));
  Assert.IsFalse(Covered('{ lsp-ignore: regel } A := 1;'#13#10'B := 2;', 1));
end;

procedure TSuppressionsTests.SecondCommentIsNoCode;
begin
  Assert.IsTrue(Covered('{ lsp-ignore: regel } // Hinweis'#13#10'A := 1;', 1));
end;

initialization
  TDUnitX.RegisterTestFixture(TSuppressionsTests);

end.
