/// <summary>Regel pos-arguments-swapped: Argumente von Pos vertauscht.</summary>
/// <remarks>
/// Regel pos-arguments-swapped aus Rules.Internals.Builtin.Expressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Expressions.PosArgumentsSwapped;

interface

uses
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Internals.Builtin.Expressions.DuplicateConditions;

const
  cPosArgumentsSwappedRuleId = 'pos-arguments-swapped';

type
  TPosArgumentsSwappedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Zeichenzahl eines Literals aus '…'- und #n-Teilen ('''' zählt als ein Zeichen); -1, wenn
    /// ALiteral kein solches Literal ist.</summary>
    class function LiteralLength(const ALiteral: string): Integer; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.ConditionalExpression,
  Rules.Internals.Builtin.Expressions.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Expressions.Shared,
  Rules.Internals.Builtin.Expressions.StringIndexBase,
  Atlas.Common.Severity.Contract;

{ TPosArgumentsSwappedRule }
function TPosArgumentsSwappedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cPosArgumentsSwappedRuleId, TRuleSeverity.Warning,
    cTexts[TExpressionsText.SwappedTitle].Text);
end;

type
  /// <summary>Ein Lauf von TPosArgumentsSwappedRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TPosArgumentsSwappedScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TArray<TPascalToken>;
    FCode: TArray<Integer>;
    FTypes: TDeclaredTypes;
    FMaxLength: Integer;
    function Token(APosition: Integer): TPascalToken;
    function IsSym(APosition: Integer; const ASymbol: string): Boolean;
    function IsName(APosition: Integer; const AName: string): Boolean;
    function Closing(AOpen: Integer): Integer;
    function Arguments(AOpen, AClose: Integer): TArray<Integer>;
    function TextOf(AFirst, ALast: Integer): string;
    function Literal(AFirst, ALast: Integer): Integer;
    function IsStringPart(AFirst, ALast: Integer): Boolean;
    function TopLevelPlus(AFirst, ALast: Integer): Integer;
    function IsStringArgument(AFirst, ALast: Integer): Boolean;
    procedure CheckCall(APosition: Integer; ATextFirst: Boolean);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TPosArgumentsSwappedScan }
constructor TPosArgumentsSwappedScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TPosArgumentsSwappedScan.Token(APosition: Integer): TPascalToken;
begin
  Result := FTokens[FCode[APosition]];
end;

function TPosArgumentsSwappedScan.IsSym(APosition: Integer; const ASymbol: string): Boolean;
begin
  Result := (APosition >= 0) and (APosition <= High(FCode)) and Token(APosition).IsSymbol(ASymbol);
end;

function TPosArgumentsSwappedScan.IsName(APosition: Integer; const AName: string): Boolean;
begin
  Result := (APosition >= 0) and (APosition <= High(FCode)) and
    (Token(APosition).Kind = TPascalTokenKind.Identifier) and SameText(Token(APosition).Text, AName);
end;

function TPosArgumentsSwappedScan.Closing(AOpen: Integer): Integer;
begin
  Result := CodeClosingParen(FTokens, FCode, AOpen);
end;

// Erstes Token jedes Arguments zwischen AOpen und AClose, dazu AClose + 1 als Ende des letzten.
function TPosArgumentsSwappedScan.Arguments(AOpen, AClose: Integer): TArray<Integer>;
var
  mPosition, mDepth: Integer;
begin
  Result := [AOpen + 1];
  mDepth := 0;
  for mPosition := AOpen + 1 to AClose - 1 do
  begin
    if Token(mPosition).IsSymbol('(') or Token(mPosition).IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if Token(mPosition).IsSymbol(')') or Token(mPosition).IsSymbol(']') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 0) and Token(mPosition).IsSymbol(',') then
    begin
      Result := Result + [mPosition + 1];
    end;
  end;
  Result := Result + [AClose + 1];
end;

function TPosArgumentsSwappedScan.TextOf(AFirst, ALast: Integer): string;
begin
  Result := SourceText(FContext.Text, FTokens, FCode[AFirst], FCode[ALast]);
end;

// Zeichenzahl des Literals AFirst..ALast (nur String- und Zeichenliterale, keine mehrzeiligen); -1 sonst.
function TPosArgumentsSwappedScan.Literal(AFirst, ALast: Integer): Integer;
var
  mPosition: Integer;
  mText: string;
begin
  if ALast < AFirst then
  begin
    Exit(-1);
  end;
  mText := '';
  for mPosition := AFirst to ALast do
  begin
    if not (Token(mPosition).Kind in [TPascalTokenKind.StringLiteral, TPascalTokenKind.CharLiteral]) or
      (Pos(#10, Token(mPosition).Text) > 0) then
    begin
      Exit(-1);
    end;
    mText := mText + Token(mPosition).Text;
  end;
  Result := TPosArgumentsSwappedRule.LiteralLength(mText);
end;

// Teil AFirst..ALast ohne + auf oberster Ebene: deklarierter String-Typ, .Text/.Caption oder Aufruf einer
// String-Funktion der RTL.
function TPosArgumentsSwappedScan.IsStringPart(AFirst, ALast: Integer): Boolean;
begin
  if ALast < AFirst then
  begin
    Exit(False);
  end;
  if (Token(ALast).Kind = TPascalTokenKind.Identifier) and IsSym(ALast - 1, '.') and
    MatchText(Token(ALast).Text, ['Text', 'Caption']) then
  begin
    Exit(True);
  end;
  if (Token(AFirst).Kind = TPascalTokenKind.Identifier) and IsSym(AFirst + 1, '(') and
    not IsSym(AFirst - 1, '.') and MatchText(Token(AFirst).Text, ['Trim', 'TrimLeft', 'TrimRight', 'UpperCase',
    'LowerCase', 'AnsiUpperCase', 'AnsiLowerCase', 'IntToStr', 'Format', 'QuotedStr', 'StringReplace',
    'ExtractFileName', 'ExtractFilePath', 'ExtractFileExt', 'ChangeFileExt', 'IncludeTrailingPathDelimiter',
    'ExcludeTrailingPathDelimiter', 'LeftStr', 'RightStr', 'MidStr', 'ReverseString', 'DupeString']) then
  begin
    Exit(Closing(AFirst + 1) = ALast);
  end;
  if IsName(AFirst, 'Self') and IsSym(AFirst + 1, '.') then
  begin
    Inc(AFirst, 2);
  end;
  Result := (AFirst = ALast) and (Token(AFirst).Kind = TPascalTokenKind.Identifier) and
    TStringIndexBaseRule.IsStringType(FTypes.DeclaredType(Token(AFirst).Text, Token(AFirst).StartPos));
end;

// Erstes + auf oberster Klammerebene in AFirst..ALast; -1 ohne.
function TPosArgumentsSwappedScan.TopLevelPlus(AFirst, ALast: Integer): Integer;
var
  mPosition, mDepth: Integer;
begin
  Result := -1;
  mDepth := 0;
  mPosition := AFirst;
  while (Result < 0) and (mPosition <= ALast) do
  begin
    if Token(mPosition).IsSymbol('(') or Token(mPosition).IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if Token(mPosition).IsSymbol(')') or Token(mPosition).IsSymbol(']') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 0) and Token(mPosition).IsSymbol('+') then
    begin
      Result := mPosition;
    end;
    Inc(mPosition);
  end;
end;

// Ist das Argument AFirst..ALast sicher ein String und kein Zeichen? Deklarierter String-Typ, .Text/.Caption,
// Aufruf einer String-Funktion der RTL oder Verkettung mit einem String-Teil. Iterativ (tiefe Bäume sprengen den
// Stapel nicht): die Teile einer langen Verkettung nacheinander statt einer Rekursionsebene je +.
function TPosArgumentsSwappedScan.IsStringArgument(AFirst, ALast: Integer): Boolean;
var
  mStart, mPlus: Integer;
begin
  Result := False;
  mStart := AFirst;
  while mStart <= ALast do
  begin
    mPlus := TopLevelPlus(mStart, ALast);
    if mPlus < 0 then
    begin
      Exit(IsStringPart(mStart, ALast));
    end;
    // Zeichen + Zeichen ist schon ein String, Zahl + Zahl nicht: ein Teil muss sicher String sein.
    if IsStringPart(mStart, mPlus - 1) or (Literal(mStart, mPlus - 1) >= 2) or (Literal(mPlus + 1, ALast) >= 2) then
    begin
      Exit(True);
    end;
    mStart := mPlus + 1;
  end;
end;

// ATextFirst: ContainsText(Text, Teil), sonst Pos(Teil, Text). Vertauscht steht an der Stelle des Textes ein
// kurzes Literal und an der Stelle des Teils ein String.
procedure TPosArgumentsSwappedScan.CheckCall(APosition: Integer; ATextFirst: Boolean);
var
  mClose, mTextArg, mPartArg, mSize: Integer;
  mArgs: TArray<Integer>;
  mName, mMessage, mBetween: string;
  mRange: TTextRange;
begin
  // Nur die RTL-Routine: ohne Punkt davor oder mit System. bzw. StrUtils. (auch System.StrUtils.).
  if not IsSym(APosition + 1, '(') or (IsSym(APosition - 1, '.') and not IsName(APosition - 2, 'System') and
    not IsName(APosition - 2, 'StrUtils')) then
  begin
    Exit;
  end;
  mClose := Closing(APosition + 1);
  if mClose < 0 then
  begin
    Exit;
  end;
  mArgs := Arguments(APosition + 1, mClose);
  if Length(mArgs) < 3 then
  begin
    Exit;
  end;
  if ATextFirst then
  begin
    mTextArg := 0;
    mPartArg := 1;
  end
  else
  begin
    mTextArg := 1;
    mPartArg := 0;
  end;
  mSize := Literal(mArgs[mTextArg], mArgs[mTextArg + 1] - 2);
  if (mSize < 1) or (mSize > FMaxLength) or (Literal(mArgs[mPartArg], mArgs[mPartArg + 1] - 2) >= 0) or
    not IsStringArgument(mArgs[mPartArg], mArgs[mPartArg + 1] - 2) then
  begin
    Exit;
  end;
  mName := Token(APosition).Text;
  if ATextFirst then
  begin
    mMessage := cTexts[TExpressionsText.SwappedText].Text;
  end
  else
  begin
    mMessage := cTexts[TExpressionsText.SwappedPart].Text;
  end;
  mMessage := Format(mMessage, [mName, TextOf(mArgs[mTextArg], mArgs[mTextArg + 1] - 2),
    TextOf(mArgs[mPartArg], mArgs[mPartArg + 1] - 2)]);
  // Eine Änderung über beide Argumente (ein Undo-Schritt); Komma, Leerraum und Kommentare dazwischen bleiben.
  mBetween := Copy(FContext.Text, FTokens[FCode[mArgs[1] - 2]].Offset + Length(FTokens[FCode[mArgs[1] - 2]].Text) + 1,
    FTokens[FCode[mArgs[1]]].Offset - FTokens[FCode[mArgs[1] - 2]].Offset -
      Length(FTokens[FCode[mArgs[1] - 2]].Text));
  mRange := TTextRange.Create(Token(mArgs[0]).StartPos, Token(mArgs[2] - 2).EndPos);
  FReport.Add(mRange, mMessage, TRuleConfidence.Medium, [TRuleFix.Create(cTexts[TExpressionsText.SwapArguments].Text,
    [TTextEdit.Create(mRange, TextOf(mArgs[1], mArgs[2] - 2) + mBetween + TextOf(mArgs[0], mArgs[1] - 2))])]);
end;

procedure TPosArgumentsSwappedScan.Run;
var
  mIndex, mPosition: Integer;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FMaxLength := TRuleOptions.Int(FContext.Options, 'maxLiteralLength', 3);
  FTokens := FContext.Tree.Tokens;
  FCode := nil;
  for mIndex := 0 to High(FTokens) do
  begin
    if not IsTrivia(FTokens[mIndex]) then
    begin
      FCode := FCode + [mIndex];
    end;
  end;
  FTypes := TDeclaredTypes.Create(FContext.Tree, FContext.Text);
  try
    for mPosition := 0 to High(FCode) do
    begin
      if Token(mPosition).Kind <> TPascalTokenKind.Identifier then
      begin
        Continue;
      end;
      if MatchText(Token(mPosition).Text, ['Pos', 'PosEx', 'AnsiPos', 'StartsText', 'StartsStr', 'EndsText',
        'EndsStr', 'AnsiStartsText', 'AnsiStartsStr', 'AnsiEndsText', 'AnsiEndsStr']) then
      begin
        CheckCall(mPosition, False);
      end
      else if MatchText(Token(mPosition).Text, ['ContainsText', 'ContainsStr', 'AnsiContainsText',
        'AnsiContainsStr']) then
      begin
        CheckCall(mPosition, True);
      end;
    end;
  finally
    FTypes.Free;
  end;
end;

procedure TPosArgumentsSwappedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TPosArgumentsSwappedScan;
begin
  mScan := TPosArgumentsSwappedScan.Create(AContext, AReport);
  mScan.Run;
end;

class function TPosArgumentsSwappedRule.LiteralLength(const ALiteral: string): Integer;
begin
  Result := PascalLiteralLength(ALiteral);
end;

end.
