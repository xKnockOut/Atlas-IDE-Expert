unit Atlas.Plugin.Editor.CommentLexer.Tests;

// Kommentare, Direktiven und Strings in Pascal-Quelltext: Strings mit doppeltem Hochkomma, Zeilen- und
// Blockkommentare über Zeilen, Direktiven, Wörter außerhalb von Kommentaren und der Blockkommentar an einer Stelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCommentLexerTests = class
  private
    FLines: TArray<string>;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IgnoresStrings;
    [Test]
    procedure TokensSkipComments;
    [Test]
    procedure CommentAtFindsBlockComment;
    /// <summary>Mehrzeiliger String (Delphi 12): ein Bereich und ein Token, Klammern und // darin zählen nicht
    /// (#4552).</summary>
    [Test]
    procedure MultiLineStringIsOneSpan;
    /// <summary>Drei Hochkommas mitten in der Zeile sind ein gewöhnlicher String; fünf öffnen einen mehrzeiligen,
    /// den drei nicht schließen.</summary>
    [Test]
    procedure MultiLineStringNeedsMatchingQuotes;
  end;

implementation

uses
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Editor.CommentLexer;

{ TAtlasCommentLexerTests }

procedure TAtlasCommentLexerTests.TearDown;
begin
  FLines := nil;
end;

procedure TAtlasCommentLexerTests.IgnoresStrings;
var
  mSpans: TArray<TAtlasCommentSpan>;
begin
  FLines := ['S := ''{ kein Kommentar }'' + ''it''''s''; // Rest', '{ a', 'b } (* c *) {$X}'];
  mSpans := TAtlasCommentLexer.Spans(FLines);
  Assert.AreEqual(6, Integer(Length(mSpans)));
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.StringLiteral), Ord(mSpans[0].Kind));
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.StringLiteral), Ord(mSpans[1].Kind));
  Assert.AreEqual(35, mSpans[1].EndPos.Character, 'doppeltes Hochkomma im String');
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.LineComment), Ord(mSpans[2].Kind));
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.BraceComment), Ord(mSpans[3].Kind));
  Assert.AreEqual(2, mSpans[3].EndPos.Line);
  Assert.AreEqual(3, mSpans[3].EndPos.Character);
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.ParenComment), Ord(mSpans[4].Kind));
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.Directive), Ord(mSpans[5].Kind));
end;

procedure TAtlasCommentLexerTests.TokensSkipComments;
var
  mTokens: TArray<TAtlasCodeToken>;
begin
  FLines := ['Begin X { y } := ''a''; // z', '(* w *) End'];
  mTokens := TAtlasCommentLexer.Tokens(FLines);
  Assert.AreEqual(7, Integer(Length(mTokens)), 'Zeichen einzeln');
  Assert.AreEqual('begin', mTokens[0].Text);
  Assert.IsTrue(mTokens[0].IsWord);
  Assert.AreEqual('x', mTokens[1].Text);
  Assert.AreEqual(':', mTokens[2].Text);
  Assert.AreEqual('''a''', mTokens[4].Text, 'String als ein Token');
  Assert.IsFalse(mTokens[4].IsWord);
  Assert.AreEqual('end', mTokens[6].Text);
  Assert.AreEqual(1, mTokens[6].StartPos.Line);
end;

procedure TAtlasCommentLexerTests.CommentAtFindsBlockComment;
var
  mSpan: TAtlasCommentSpan;
begin
  FLines := ['X := 1; { a', 'b } {$IFDEF Y}'];
  Assert.IsTrue(TAtlasCommentLexer.CommentAt(FLines, TLspTextPosition.Create(1, 1), mSpan));
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.BraceComment), Ord(mSpan.Kind));
  Assert.AreEqual(0, mSpan.StartPos.Line);
  Assert.AreEqual(8, mSpan.StartPos.Character);
  Assert.IsFalse(TAtlasCommentLexer.CommentAt(FLines, TLspTextPosition.Create(1, 7), mSpan), 'Direktive');
  Assert.IsFalse(TAtlasCommentLexer.CommentAt(FLines, TLspTextPosition.Create(0, 2), mSpan));
end;

procedure TAtlasCommentLexerTests.MultiLineStringIsOneSpan;
var
  mSpans: TArray<TAtlasCommentSpan>;
  mTokens: TArray<TAtlasCodeToken>;
begin
  FLines := ['S := ''''''', '  it''s { // offen', '', '  ''''''; { zu }', 'end'];
  mSpans := TAtlasCommentLexer.Spans(FLines);
  Assert.AreEqual(2, Integer(Length(mSpans)));
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.StringLiteral), Ord(mSpans[0].Kind));
  Assert.AreEqual(0, mSpans[0].StartPos.Line);
  Assert.AreEqual(5, mSpans[0].StartPos.Character);
  Assert.AreEqual(3, mSpans[0].EndPos.Line);
  Assert.AreEqual(5, mSpans[0].EndPos.Character);
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.BraceComment), Ord(mSpans[1].Kind));
  mTokens := TAtlasCommentLexer.Tokens(FLines);
  Assert.AreEqual(6, Integer(Length(mTokens)), 's : = String ; end');
  Assert.IsFalse(mTokens[3].IsWord);
  Assert.AreEqual(0, mTokens[3].StartPos.Line);
  Assert.AreEqual(3, mTokens[3].EndPos.Line);
  Assert.AreEqual(5, mTokens[3].EndPos.Character);
  Assert.AreEqual('end', mTokens[5].Text);
end;

procedure TAtlasCommentLexerTests.MultiLineStringNeedsMatchingQuotes;
var
  mSpans: TArray<TAtlasCommentSpan>;
begin
  FLines := ['S := ''''''a'''''' + X; { b }', 'Y'];
  Assert.AreEqual(2, Integer(Length(TAtlasCommentLexer.Spans(FLines))));
  FLines := ['S := ''''''''''', '''''''', '{', ''''''''''';'];
  mSpans := TAtlasCommentLexer.Spans(FLines);
  Assert.AreEqual(1, Integer(Length(mSpans)));
  Assert.AreEqual(3, mSpans[0].EndPos.Line);
  // Nicht geschlossen: bis zum Textende.
  FLines := ['S := ''''''', '{ a'];
  mSpans := TAtlasCommentLexer.Spans(FLines);
  Assert.AreEqual(1, Integer(Length(mSpans)));
  Assert.AreEqual(Ord(TAtlasCommentSpanKind.StringLiteral), Ord(mSpans[0].Kind));
  Assert.AreEqual(1, mSpans[0].EndPos.Line);
  Assert.AreEqual(3, mSpans[0].EndPos.Character);
end;

end.
