/// <summary>Zerlegt Pascal-Quelltext in Kommentare, Direktiven, Strings und Wörter, ohne VCL und Open Tools
/// API.</summary>
/// <remarks>
/// Kommentare, Direktiven und Strings in Pascal-Quelltext, ohne VCL und Open Tools API: zerlegt den Text in
/// Kommentare ({ … }, (* … *), //), Direktiven ({$…}, (*$…*), nie ein Kommentar), Strings (auch mehrzeilige, Delphi
/// 12) und Wörter bzw. Zeichen.
/// Gemeinsam für „Blockkommentar umschalten“ (#703), „Neue Zeile ober- oder unterhalb“ (#700) und „Markierung
/// umschließen“ (#672).
/// Positionen: Zeile und Zeichen ab 0, UTF-16 wie im LSP; Enden ausschließlich.
/// </remarks>
unit Atlas.Plugin.Editor.CommentLexer;

interface

uses
  Atlas.Plugin.Lsp.TextChanges;

type
  {$SCOPEDENUMS ON}
  TAtlasCommentSpanKind = (BraceComment, ParenComment, LineComment, Directive, StringLiteral);
  {$SCOPEDENUMS OFF}

  TAtlasCommentSpan = record
    Kind: TAtlasCommentSpanKind;
    StartPos: TLspTextPosition;
    /// <summary>Ausschließlich.</summary>
    EndPos: TLspTextPosition;
  end;

  TAtlasCodeToken = record
    /// <summary>Wörter klein geschrieben, sonst der Text.</summary>
    Text: string;
    IsWord: Boolean;
    StartPos: TLspTextPosition;
    EndPos: TLspTextPosition;
  end;

  TAtlasCommentLexer = class
  public
    /// <summary>Kommentare, Direktiven und Strings in ALines, nach Lage sortiert.</summary>
    class function Spans(const ALines: TArray<string>): TArray<TAtlasCommentSpan>; static;
    /// <summary>Wörter und Zeichen außerhalb von Kommentaren und Direktiven; Strings als ein Token.</summary>
    class function Tokens(const ALines: TArray<string>): TArray<TAtlasCodeToken>; static;
    /// <summary>Blockkommentar (keine Direktive), in dem APos liegt, Grenzen eingeschlossen.</summary>
    class function CommentAt(const ALines: TArray<string>; const APos: TLspTextPosition;
      out ASpan: TAtlasCommentSpan): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Chars;

type
  /// <summary>Kommentare, Direktiven und Strings als Bereiche, der Rest als Token; Zeile für Zeile.</summary>
  TCommentLexer = class
  private
    FSpans: TArray<TAtlasCommentSpan>;
    FTokens: TArray<TAtlasCodeToken>;
    FText: string;
    FCount: Integer;
    FLine: Integer;
    /// <summary>1-basiert.</summary>
    FIndex: Integer;
    FInside: Boolean;
    FClose: string;
    FOpen: TAtlasCommentSpan;
    /// <summary>Hochkommas eines offenen mehrzeiligen Strings; 0 = keiner. Seinen Anfang hält FOpen.</summary>
    FQuotes: Integer;
    function CharAt(AIndex: Integer): Char;
    procedure AddSpan(AKind: TAtlasCommentSpanKind; AStartLine, AStartChar, AEndLine, AEndChar: Integer);
    procedure AddToken(const AText: string; AIsWord: Boolean; AStart, AStop: Integer);
    procedure ScanInside;
    procedure OpenComment(AKind: TAtlasCommentSpanKind; const AClose: string; ALength: Integer);
    procedure LexBrace;
    procedure LexSlash;
    procedure LexParen;
    /// <summary>Am Zeilenanfang im mehrzeiligen String: Ende suchen, sonst gehört die Zeile ganz dazu.</summary>
    procedure ScanMultiLine;
    procedure LexString;
    procedure LexOther;
    procedure Step;
  public
    procedure Run(const ALines: TArray<string>; out ASpans: TArray<TAtlasCommentSpan>;
      out ATokens: TArray<TAtlasCodeToken>);
  end;

{ TCommentLexer }

function TCommentLexer.CharAt(AIndex: Integer): Char;
begin
  Result := #0;
  if (AIndex >= 1) and (AIndex <= FCount) then
  begin
    Result := FText[AIndex];
  end;
end;

procedure TCommentLexer.AddSpan(AKind: TAtlasCommentSpanKind; AStartLine, AStartChar, AEndLine, AEndChar: Integer);
var
  mSpan: TAtlasCommentSpan;
begin
  mSpan.Kind := AKind;
  mSpan.StartPos := TLspTextPosition.Create(AStartLine, AStartChar);
  mSpan.EndPos := TLspTextPosition.Create(AEndLine, AEndChar);
  FSpans := FSpans + [mSpan];
end;

procedure TCommentLexer.AddToken(const AText: string; AIsWord: Boolean; AStart, AStop: Integer);
var
  mToken: TAtlasCodeToken;
begin
  mToken.Text := AText;
  mToken.IsWord := AIsWord;
  mToken.StartPos := TLspTextPosition.Create(FLine, AStart);
  mToken.EndPos := TLspTextPosition.Create(FLine, AStop);
  FTokens := FTokens + [mToken];
end;

procedure TCommentLexer.ScanInside;
var
  mStart: Integer;
begin
  mStart := Pos(FClose, FText, FIndex);
  if mStart = 0 then
  begin
    FIndex := FCount + 1;
    Exit;
  end;
  FIndex := mStart + Length(FClose);
  AddSpan(FOpen.Kind, FOpen.StartPos.Line, FOpen.StartPos.Character, FLine, FIndex - 1);
  FInside := False;
end;

procedure TCommentLexer.OpenComment(AKind: TAtlasCommentSpanKind; const AClose: string; ALength: Integer);
begin
  FOpen.Kind := AKind;
  FOpen.StartPos := TLspTextPosition.Create(FLine, FIndex - 1);
  FClose := AClose;
  FInside := True;
  Inc(FIndex, ALength);
end;

procedure TCommentLexer.LexBrace;
begin
  if CharAt(FIndex + 1) = '$' then
  begin
    OpenComment(TAtlasCommentSpanKind.Directive, '}', 1);
  end
  else
  begin
    OpenComment(TAtlasCommentSpanKind.BraceComment, '}', 1);
  end;
end;

procedure TCommentLexer.LexSlash;
begin
  if CharAt(FIndex + 1) = '/' then
  begin
    AddSpan(TAtlasCommentSpanKind.LineComment, FLine, FIndex - 1, FLine, FCount);
    FIndex := FCount + 1;
  end
  else
  begin
    AddToken('/', False, FIndex - 1, FIndex);
    Inc(FIndex);
  end;
end;

procedure TCommentLexer.LexParen;
begin
  if CharAt(FIndex + 1) <> '*' then
  begin
    AddToken('(', False, FIndex - 1, FIndex);
    Inc(FIndex);
  end
  else if CharAt(FIndex + 2) = '$' then
  begin
    OpenComment(TAtlasCommentSpanKind.Directive, '*)', 2);
  end
  else
  begin
    OpenComment(TAtlasCommentSpanKind.ParenComment, '*)', 2);
  end;
end;

procedure TCommentLexer.ScanMultiLine;
var
  mStop: Integer;
  mToken: TAtlasCodeToken;
begin
  mStop := TTextChars.MultiLineEnd(FText, 1, FQuotes);
  if mStop = 0 then
  begin
    FIndex := FCount + 1;
    Exit;
  end;
  AddSpan(FOpen.Kind, FOpen.StartPos.Line, FOpen.StartPos.Character, FLine, mStop - 1);
  // Der Text des Tokens sind nur die Hochkommas: Den Inhalt über Zeilen braucht kein Nutzer.
  mToken.Text := StringOfChar('''', FQuotes);
  mToken.IsWord := False;
  mToken.StartPos := FOpen.StartPos;
  mToken.EndPos := TLspTextPosition.Create(FLine, mStop - 1);
  FTokens := FTokens + [mToken];
  FQuotes := 0;
  FIndex := mStop;
end;

procedure TCommentLexer.LexString;
var
  mStart: Integer;
  mDone: Boolean;
begin
  FQuotes := TTextChars.MultiLineQuotes(FText, FIndex);
  if FQuotes > 0 then
  begin
    FOpen.Kind := TAtlasCommentSpanKind.StringLiteral;
    FOpen.StartPos := TLspTextPosition.Create(FLine, FIndex - 1);
    FIndex := FCount + 1;
    Exit;
  end;
  mStart := FIndex;
  Inc(FIndex);
  mDone := False;
  while not mDone and (FIndex <= FCount) do
  begin
    if (FText[FIndex] = '''') and (CharAt(FIndex + 1) = '''') then
    begin
      Inc(FIndex, 2);
    end
    else if FText[FIndex] = '''' then
    begin
      mDone := True;
    end
    else
    begin
      Inc(FIndex);
    end;
  end;
  FIndex := Min(FIndex + 1, FCount + 1);
  AddSpan(TAtlasCommentSpanKind.StringLiteral, FLine, mStart - 1, FLine, FIndex - 1);
  AddToken(Copy(FText, mStart, FIndex - mStart), False, mStart - 1, FIndex - 1);
end;

procedure TCommentLexer.LexOther;
var
  mStart: Integer;
begin
  if not (TTextChars.IsIdentStart(FText[FIndex]) or (FText[FIndex] = '&')) then
  begin
    AddToken(FText[FIndex], False, FIndex - 1, FIndex);
    Inc(FIndex);
    Exit;
  end;
  mStart := FIndex;
  Inc(FIndex);
  while (FIndex <= FCount) and TTextChars.IsIdentChar(FText[FIndex]) do
  begin
    Inc(FIndex);
  end;
  AddToken(LowerCase(Copy(FText, mStart, FIndex - mStart)), True, mStart - 1, FIndex - 1);
end;

procedure TCommentLexer.Step;
begin
  case FText[FIndex] of
    ' ', #9:
      begin
        Inc(FIndex);
      end;
    '{':
      begin
        LexBrace;
      end;
    '/':
      begin
        LexSlash;
      end;
    '(':
      begin
        LexParen;
      end;
    '''':
      begin
        LexString;
      end;
  else
    begin
      LexOther;
    end;
  end;
end;

procedure TCommentLexer.Run(const ALines: TArray<string>; out ASpans: TArray<TAtlasCommentSpan>;
  out ATokens: TArray<TAtlasCodeToken>);
var
  mLine: Integer;
begin
  FSpans := nil;
  FTokens := nil;
  FInside := False;
  FQuotes := 0;
  FClose := '';
  FOpen := Default(TAtlasCommentSpan);
  for mLine := 0 to High(ALines) do
  begin
    FLine := mLine;
    FText := ALines[mLine];
    FCount := Length(FText);
    FIndex := 1;
    if FQuotes > 0 then
    begin
      ScanMultiLine;
    end;
    while FIndex <= FCount do
    begin
      if FInside then
      begin
        ScanInside;
      end
      else
      begin
        Step;
      end;
    end;
  end;
  // Nicht geschlossen: bis zum Textende.
  if (FInside or (FQuotes > 0)) and (Length(ALines) > 0) then
  begin
    AddSpan(FOpen.Kind, FOpen.StartPos.Line, FOpen.StartPos.Character, High(ALines), Length(ALines[High(ALines)]));
  end;
  ASpans := FSpans;
  ATokens := FTokens;
end;

procedure Lex(const ALines: TArray<string>; out ASpans: TArray<TAtlasCommentSpan>;
  out ATokens: TArray<TAtlasCodeToken>);
var
  mLexer: TCommentLexer;
begin
  mLexer := TCommentLexer.Create;
  try
    mLexer.Run(ALines, ASpans, ATokens);
  finally
    mLexer.Free;
  end;
end;

{ TAtlasCommentLexer }

class function TAtlasCommentLexer.Spans(const ALines: TArray<string>): TArray<TAtlasCommentSpan>;
var
  mFound: TArray<TAtlasCodeToken>;
begin
  Lex(ALines, Result, mFound);
end;

class function TAtlasCommentLexer.Tokens(const ALines: TArray<string>): TArray<TAtlasCodeToken>;
var
  mFound: TArray<TAtlasCommentSpan>;
begin
  Lex(ALines, mFound, Result);
end;

class function TAtlasCommentLexer.CommentAt(const ALines: TArray<string>; const APos: TLspTextPosition;
  out ASpan: TAtlasCommentSpan): Boolean;
var
  mSpan: TAtlasCommentSpan;
begin
  ASpan := Default(TAtlasCommentSpan);
  for mSpan in Spans(ALines) do
  begin
    if (mSpan.Kind in [TAtlasCommentSpanKind.BraceComment, TAtlasCommentSpanKind.ParenComment]) and
      (TLspTextPosition.Compare(mSpan.StartPos, APos) <= 0) and
      (TLspTextPosition.Compare(APos, mSpan.EndPos) <= 0) then
    begin
      ASpan := mSpan;
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
