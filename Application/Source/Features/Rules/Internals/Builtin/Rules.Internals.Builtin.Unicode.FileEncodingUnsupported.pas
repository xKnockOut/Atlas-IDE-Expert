/// <summary>Regel file-encoding-unsupported: Kodierung oder Zeichen, die der Compiler nicht liest.</summary>
/// <remarks>
/// Regel file-encoding-unsupported aus Rules.Internals.Builtin.Unicode (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unicode.FileEncodingUnsupported;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TFileEncodingUnsupportedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Nimmt der Compiler das Zeichen außerhalb von Strings und Kommentaren sicher nicht an (E2038)?
    /// Satz- und Sonderzeichen, nie Buchstaben, Ziffern oder Verbinder.</summary>
    class function IsIllegal(ACode: Integer): Boolean; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.ConditionalBranches,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Unicode.Runs,
  Atlas.Common.Severity.Contract;

type
  {$SCOPEDENUMS ON}
  TQuoteKind = (None, Typographic, Double);
  {$SCOPEDENUMS OFF}
  /// <summary>Ein Zeichen im Code, das der Compiler nicht annimmt.</summary>
  TIllegalChar = record
    Code: Integer;
    /// <summary>Offset ab 0 im Text.</summary>
    Offset: Integer;
    /// <summary>UTF-16-Einheiten: 2 bei einem Ersatzpaar.</summary>
    Size: Integer;
    Pos: TTextPosition;
    Quote: TQuoteKind;
    /// <summary>Index des Tokens.</summary>
    Token: Integer;
  end;

{ TFileEncodingUnsupportedRule }
function TFileEncodingUnsupportedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('file-encoding-unsupported', TRuleSeverity.Error,
    cTexts[TUnicodeText.RejectedTitle].Text);
end;

function QuoteKindOf(ACode: Integer): TQuoteKind;
begin
  case ACode of
    $22:
      Result := TQuoteKind.Double;
    $AB, $BB, $2018..$201F, $2039, $203A:
      Result := TQuoteKind.Typographic;
  else
    Result := TQuoteKind.None;
  end;
end;

/// <summary>Schließt AClose das mit AOpen begonnene Zitat? Deutsch „…“ ‚…‘ »…« ›…‹, englisch “…” ‘…’,
/// französisch «…» ‹…›, ASCII "…".</summary>
function Closes(AOpen, AClose: Integer): Boolean;
begin
  case AOpen of
    $22:
      Result := AClose = $22;
    $201E, $201C, $201F:
      Result := (AClose = $201C) or (AClose = $201D);
    $201A, $2018, $201B:
      Result := (AClose = $2018) or (AClose = $2019);
    $BB:
      Result := AClose = $AB;
    $AB:
      Result := AClose = $BB;
    $203A:
      Result := AClose = $2039;
    $2039:
      Result := AClose = $203A;
  else
    Result := False;
  end;
end;

/// <summary>Eindeutiges ASCII-Gegenstück; '' ohne.</summary>
function AsciiOf(ACode: Integer): string;
begin
  case ACode of
    $2010..$2015, $2212:
      Result := '-';
    $D7:
      Result := '*';
    $F7:
      Result := '/';
    $2260:
      Result := '<>';
    $2264:
      Result := '<=';
    $2265:
      Result := '>=';
    $FF01..$FF5E:
      begin
        Result := Chr(ACode - $FEE0);
        if Pos(Result, '+-*/=<>[].,():;^@') = 0 then
        begin
          Result := '';
        end;
      end;
  else
    Result := '';
  end;
end;

/// <summary>Steht der Scanner nach AToken in einem asm-Block? Der Parser endet den Block am nächsten end.</summary>
function InAsmAfter(const AToken: TPascalToken; AInAsm: Boolean): Boolean;
begin
  Result := AInAsm;
  if AToken.IsKeyword('asm') then
  begin
    Result := True;
  end
  else if AToken.IsKeyword('end') then
  begin
    Result := False;
  end;
end;

/// <summary>Hängt die unzulässigen Zeichen des Tokens AIndex an AResult[0..ACount-1] an.</summary>
procedure CollectIllegal(const AToken: TPascalToken; AIndex: Integer; var AResult: TArray<TIllegalChar>;
  var ACount: Integer);
var
  mPosition, mSize: Integer;
  mItem: TIllegalChar;
begin
  mPosition := 1;
  while mPosition <= Length(AToken.Text) do
  begin
    mItem.Code := CodeAt(AToken.Text, mPosition, mSize);
    if TFileEncodingUnsupportedRule.IsIllegal(mItem.Code) then
    begin
      mItem.Offset := AToken.Offset + mPosition - 1;
      mItem.Size := mSize;
      mItem.Pos := TTextPosition.Create(AToken.StartPos.Line, AToken.StartPos.Character + mPosition - 1);
      mItem.Quote := QuoteKindOf(mItem.Code);
      mItem.Token := AIndex;
      if ACount = Length(AResult) then
      begin
        SetLength(AResult, ACount * 2 + 4);
      end;
      AResult[ACount] := mItem;
      Inc(ACount);
    end;
    Inc(mPosition, mSize);
  end;
end;

/// <summary>Zeichen im Code außerhalb von asm-Blöcken und {$IF…}-Zweigen, die der Compiler nicht annimmt.</summary>
function IllegalChars(const ATokens: TArray<TPascalToken>): TArray<TIllegalChar>;
var
  mPaths: TArray<string>;
  mIndex, mCount: Integer;
  mInAsm: Boolean;
begin
  Result := nil;
  mCount := 0;
  mPaths := TConditionalBranches.Paths(ATokens);
  mInAsm := False;
  for mIndex := 0 to High(ATokens) do
  begin
    // Im Assembler gelten andere Zeichen, etwa "…" als String.
    mInAsm := InAsmAfter(ATokens[mIndex], mInAsm);
    if not mInAsm and (TConditionalBranches.PathAt(mPaths, mIndex) = '') and
      (ATokens[mIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Unknown]) then
    begin
      CollectIllegal(ATokens[mIndex], mIndex, Result, mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Stehen zwischen den Tokens AFirst und ALast nur Code-Tokens? Sonst begänne im Zitat ein String
/// oder Kommentar, und die Korrektur änderte seine Bedeutung.</summary>
function OnlyCodeBetween(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := AFirst + 1 to ALast - 1 do
  begin
    if not (ATokens[mIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword,
      TPascalTokenKind.Number, TPascalTokenKind.Symbol, TPascalTokenKind.Unknown]) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Index des schließenden Anführungszeichens zu AChars[AOpen] auf derselben Zeile; -1 ohne.</summary>
function ClosingQuote(const AChars: TArray<TIllegalChar>; AOpen: Integer;
  const ATokens: TArray<TPascalToken>): Integer;
var
  mIndex: Integer;
begin
  for mIndex := AOpen + 1 to High(AChars) do
  begin
    if AChars[mIndex].Pos.Line <> AChars[AOpen].Pos.Line then
    begin
      Break;
    end;
    if Closes(AChars[AOpen].Code, AChars[mIndex].Code) then
    begin
      if OnlyCodeBetween(ATokens, AChars[AOpen].Token, AChars[mIndex].Token) then
      begin
        Exit(mIndex);
      end;
      Break;
    end;
  end;
  Result := -1;
end;

class function TFileEncodingUnsupportedRule.IsIllegal(ACode: Integer): Boolean;
begin
  case ACode of
    Ord('!'), Ord('"'), Ord('?'), Ord('\'), Ord('`'), Ord('|'), Ord('~'),
    $A1..$A9, $AB, $AC, $AE..$B1, $B4, $B6..$B8, $BB, $BF, $D7, $F7,
    // Allgemeine Interpunktion ohne die Verbinder U+203F, U+2040, U+2054 und ohne Zeilen-/Absatztrenner.
    $2010..$2027, $2030..$203E, $2041..$2053, $2055..$205E,
    // Währungen, Pfeile, mathematische und technische Zeichen, Rahmen, Formen, Symbole, Dingbats.
    $20A0..$20C0, $2190..$23FF, $2500..$27FF, $2900..$2BFF,
    // CJK-Interpunktion und Vollbreiten-ASCII ohne den Verbinder U+FF3F.
    $3001..$3003, $3008..$3011, $3014..$301F,
    $FF01..$FF0F, $FF1A..$FF20, $FF3B..$FF3E, $FF40, $FF5B..$FF65,
    // Emoji und Symbole jenseits der BMP.
    $1F000..$1FAFF:
      Result := True;
  else
    Result := False;
  end;
end;

/// <summary>Korrektur eines Zitats von AOpen bis AClose zum String; ARange deckt beide Anführungszeichen ab.</summary>
function QuoteFixes(const AText: string; const AOpen, AClose: TIllegalChar; out ARange: TTextRange):
  TArray<TRuleFix>;
var
  mLiteral: string;
begin
  ARange := TTextRange.Create(AOpen.Pos, TTextPosition.Create(AClose.Pos.Line, AClose.Pos.Character + AClose.Size));
  mLiteral := QuotedStr(Copy(AText, AOpen.Offset + AOpen.Size + 1, AClose.Offset - AOpen.Offset - AOpen.Size));
  Result := [TRuleFix.Create(cTexts[TUnicodeText.ReplaceWithString].Fmt([mLiteral]),
    [TTextEdit.Create(ARange, mLiteral)])];
end;

/// <summary>Ersatz eines einzelnen Zeichens durch sein ASCII-Gegenstück; nil ohne.</summary>
function CharFixes(const AChar: TIllegalChar; out ARange: TTextRange): TArray<TRuleFix>;
var
  mAscii: string;
begin
  ARange := TTextRange.Create(AChar.Pos, TTextPosition.Create(AChar.Pos.Line, AChar.Pos.Character + AChar.Size));
  Result := nil;
  mAscii := AsciiOf(AChar.Code);
  if mAscii <> '' then
  begin
    Result := [TRuleFix.Create(cTexts[TUnicodeText.ReplaceWithQuoted].Fmt([mAscii]), [TTextEdit.Create(ARange,
      mAscii)])];
  end;
end;

function IllegalMessage(const AText: string; const AChar: TIllegalChar): string;
begin
  case AChar.Quote of
    TQuoteKind.Typographic:
      Result := cTexts[TUnicodeText.Typographic].Text;
    TQuoteKind.Double:
      Result := cTexts[TUnicodeText.DoubleQuotes].Text;
  else
    Result := cTexts[TUnicodeText.CharNotAllowed].Fmt(
      [Copy(AText, AChar.Offset + 1, AChar.Size), IntToHex(AChar.Code, 4)]);
  end;
end;

procedure ReportIllegalChars(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mChars: TArray<TIllegalChar>;
  mIndex, mClosing: Integer;
  mRange: TTextRange;
  mFixes: TArray<TRuleFix>;
begin
  mChars := IllegalChars(AContext.Tree.Tokens);
  mIndex := 0;
  while mIndex <= High(mChars) do
  begin
    mClosing := -1;
    if mChars[mIndex].Quote <> TQuoteKind.None then
    begin
      mClosing := ClosingQuote(mChars, mIndex, AContext.Tree.Tokens);
    end;
    if mClosing >= 0 then
    begin
      mFixes := QuoteFixes(AContext.Text, mChars[mIndex], mChars[mClosing], mRange);
      mIndex := mClosing;
    end
    else
    begin
      mFixes := CharFixes(mChars[mIndex], mRange);
    end;
    AReport.Add(mRange, IllegalMessage(AContext.Text, mChars[mIndex]), TRuleConfidence.High, mFixes);
    Inc(mIndex);
  end;
end;

procedure TFileEncodingUnsupportedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mBytes: TBytes;
begin
  if ReadBytes(AContext, AContext.RelativePath, mBytes) and TFileEncoding.HasUtf32Bom(mBytes) then
  begin
    // Der Text ist dann falsch dekodiert; weitere Meldungen wären Folgefehler.
    AReport.Add(TTextRange.Create(TTextPosition.Create(0, 0), TTextPosition.Create(0, 1)),
      cTexts[TUnicodeText.Utf32].Text, TRuleConfidence.High);
    Exit;
  end;
  if AContext.Tree <> nil then
  begin
    ReportIllegalChars(AContext, AReport);
  end;
end;

end.
