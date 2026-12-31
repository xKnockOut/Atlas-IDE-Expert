/// <summary>Regel string-index-base: String-Index ab 0 oder Pos-Ergebnis mit -1 verglichen.</summary>
/// <remarks>
/// Regel string-index-base aus Rules.Internals.Builtin.Expressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Expressions.StringIndexBase;

interface

uses
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Internals.Builtin.Expressions.DuplicateConditions;

const
  cStringIndexBaseRuleId = 'string-index-base';

type
  TStringIndexBaseRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Ist AType ein String-Typ (string, AnsiString, ShortString, String[n] …)?</summary>
    class function IsStringType(const AType: string): Boolean; static;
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
  Atlas.Common.Semantics.ConditionalExpression,
  Rules.Internals.Builtin.Expressions.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Expressions.Shared,
  Atlas.Common.Severity.Contract;

{ TStringIndexBaseRule }
function TStringIndexBaseRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cStringIndexBaseRuleId, TRuleSeverity.Warning,
    cTexts[TExpressionsText.IndexTitle].Text);
end;

type
  /// <summary>Ein Lauf von TStringIndexBaseRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TStringIndexBaseScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TArray<TPascalToken>;
    FCode: TArray<Integer>;
    FTypes: TDeclaredTypes;
    function Token(APosition: Integer): TPascalToken;
    function IsSym(APosition: Integer; const ASymbol: string): Boolean;
    function IsName(APosition: Integer; const AName: string): Boolean;
    function Closing(AOpen: Integer): Integer;
    function Arguments(AOpen, AClose: Integer): TArray<Integer>;
    function IsStringArgument(AFirst, ANext: Integer): Boolean;
    function IsRtlCall(APosition: Integer): Boolean;
    procedure CheckStartIndex(APosition: Integer);
    function IsArithmeticAt(APosition: Integer): Boolean;
    function Comparison(AAfter: Integer; out AOperator, ALast: Integer; out AText: string): Boolean;
    function TextOf(AFirst, ALast: Integer): string;
    function InArithmetic(APosition: Integer): Boolean;
    procedure ReportComparison(AOperator, ALast: Integer; const AMessage, AReplacement: string;
      AConfidence: TRuleConfidence);
    procedure CheckPos(APosition: Integer);
    procedure CheckIndexOf(APosition: Integer);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TStringIndexBaseScan }
constructor TStringIndexBaseScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TStringIndexBaseScan.Token(APosition: Integer): TPascalToken;
begin
  Result := FTokens[FCode[APosition]];
end;

function TStringIndexBaseScan.IsSym(APosition: Integer; const ASymbol: string): Boolean;
begin
  Result := (APosition >= 0) and (APosition <= High(FCode)) and Token(APosition).IsSymbol(ASymbol);
end;

function TStringIndexBaseScan.IsName(APosition: Integer; const AName: string): Boolean;
begin
  Result := (APosition >= 0) and (APosition <= High(FCode)) and
    (Token(APosition).Kind = TPascalTokenKind.Identifier) and SameText(Token(APosition).Text, AName);
end;

function TStringIndexBaseScan.Closing(AOpen: Integer): Integer;
begin
  Result := CodeClosingParen(FTokens, FCode, AOpen);
end;

// Positionen der Argumente (erstes Token) zwischen AOpen und AClose.
function TStringIndexBaseScan.Arguments(AOpen, AClose: Integer): TArray<Integer>;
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
end;

// Ist das Argument ab AFirst bis vor ANext sicher ein String? Deklarierter Typ, Literal oder .Text/.Caption.
function TStringIndexBaseScan.IsStringArgument(AFirst, ANext: Integer): Boolean;
var
  mLast: Integer;
begin
  mLast := ANext - 1;
  if mLast < AFirst then
  begin
    Exit(False);
  end;
  if (AFirst = mLast) and (Token(AFirst).Kind = TPascalTokenKind.StringLiteral) then
  begin
    Exit(True);
  end;
  if (Token(mLast).Kind = TPascalTokenKind.Identifier) and IsSym(mLast - 1, '.') and
    MatchText(Token(mLast).Text, ['Text', 'Caption']) then
  begin
    Exit(True);
  end;
  if IsName(AFirst, 'Self') and IsSym(AFirst + 1, '.') then
  begin
    Inc(AFirst, 2);
  end;
  Result := (AFirst = mLast) and (Token(AFirst).Kind = TPascalTokenKind.Identifier) and
    TStringIndexBaseRule.IsStringType(FTypes.DeclaredType(Token(AFirst).Text, Token(AFirst).StartPos));
end;

// Ist ARoutine der Aufruf der RTL-Routine (ohne Punkt davor bzw. mit System./StrUtils.)?
function TStringIndexBaseScan.IsRtlCall(APosition: Integer): Boolean;
begin
  Result := not IsSym(APosition - 1, '.') or IsName(APosition - 2, 'System') or IsName(APosition - 2, 'StrUtils');
end;

// Copy(S, 0, N), Delete(S, 0, N), Insert(T, S, 0).
procedure TStringIndexBaseScan.CheckStartIndex(APosition: Integer);
var
  mClose, mIndex: Integer;
  mArgs: TArray<Integer>;
  mName, mMessage: string;
  mConfidence: TRuleConfidence;
  mLiteral: TPascalToken;
begin
  if not IsSym(APosition + 1, '(') or not IsRtlCall(APosition) then
  begin
    Exit;
  end;
  mClose := Closing(APosition + 1);
  if mClose < 0 then
  begin
    Exit;
  end;
  mArgs := Arguments(APosition + 1, mClose);
  mArgs := mArgs + [mClose + 1];
  mName := Token(APosition).Text;
  if SameText(mName, 'Insert') then
  begin
    mIndex := 2;
  end
  else
  begin
    mIndex := 1;
  end;
  if Length(mArgs) < mIndex + 2 then
  begin
    Exit;
  end;
  // Das Argument muss genau "0" sein; der String steht bei Insert an zweiter, sonst an erster Stelle.
  if (mArgs[mIndex + 1] - mArgs[mIndex] <> 2) or (Token(mArgs[mIndex]).Text <> '0') or
    not IsStringArgument(mArgs[mIndex - 1], mArgs[mIndex] - 1) then
  begin
    Exit;
  end;
  mLiteral := Token(mArgs[mIndex]);
  if SameText(mName, 'Delete') then
  begin
    mMessage := cTexts[TExpressionsText.DeleteZero].Text;
    mConfidence := TRuleConfidence.High;
  end
  else
  begin
    mMessage := cTexts[TExpressionsText.StartZero].Fmt([mName]);
    mConfidence := TRuleConfidence.Medium;
  end;
  FReport.Add(TTextRange.Create(mLiteral.StartPos, mLiteral.EndPos), mMessage, mConfidence,
    [TRuleFix.Create(cTexts[TExpressionsText.StartOne].Text, [TTextEdit.Create(TTextRange.Create(mLiteral.StartPos,
      mLiteral.EndPos), '1')])]);
end;

// Rechenoperator (+, -, *, div, mod) beim Code-Token APosition?
function TStringIndexBaseScan.IsArithmeticAt(APosition: Integer): Boolean;
begin
  Result := IsSym(APosition, '+') or IsSym(APosition, '-') or IsSym(APosition, '*');
  Result := Result or ((APosition >= 0) and (APosition <= High(FCode)) and (Token(APosition).IsKeyword('div') or
    Token(APosition).IsKeyword('mod')));
end;

// Vergleich hinter AClose: Operator, optional "-", Zahl. Liefert die Positionen und den Text.
function TStringIndexBaseScan.Comparison(AAfter: Integer; out AOperator, ALast: Integer; out AText: string): Boolean;
begin
  AOperator := AAfter;
  ALast := -1;
  AText := '';
  Result := (AAfter <= High(FCode)) and IsComparison(Token(AAfter));
  if not Result then
  begin
    Exit;
  end;
  if IsSym(AAfter + 1, '-') and (AAfter + 2 <= High(FCode)) and
    (Token(AAfter + 2).Kind = TPascalTokenKind.Number) then
  begin
    ALast := AAfter + 2;
    AText := Token(AAfter).Text + '-' + Token(AAfter + 2).Text;
  end
  else if (AAfter + 1 <= High(FCode)) and (Token(AAfter + 1).Kind = TPascalTokenKind.Number) then
  begin
    ALast := AAfter + 1;
    AText := Token(AAfter).Text + Token(AAfter + 1).Text;
  end;
  // "Pos(…) > 1 + X" vergleicht mit einem anderen Wert.
  Result := (ALast >= 0) and not IsArithmeticAt(ALast + 1);
end;

function TStringIndexBaseScan.TextOf(AFirst, ALast: Integer): string;
begin
  Result := SourceText(FContext.Text, FTokens, FCode[AFirst], FCode[ALast]);
end;

// Steht vor APosition ein Rechenoperator ("X + Pos(…) > 0")? Dann gilt der Vergleich der Summe.
function TStringIndexBaseScan.InArithmetic(APosition: Integer): Boolean;
begin
  if IsSym(APosition - 1, '.') then
  begin
    Dec(APosition, 2);
  end;
  Result := IsArithmeticAt(APosition - 1);
end;

procedure TStringIndexBaseScan.ReportComparison(AOperator, ALast: Integer; const AMessage, AReplacement: string;
  AConfidence: TRuleConfidence);
var
  mRange: TTextRange;
begin
  mRange := TTextRange.Create(Token(AOperator).StartPos, Token(ALast).EndPos);
  FReport.Add(mRange, AMessage, AConfidence, [TRuleFix.Create(cTexts[TExpressionsText.FixComparison].Fmt(
    [AReplacement]), [TTextEdit.Create(mRange, AReplacement)])]);
end;

// Pos(…) > -1, >= 0, <> -1 (immer wahr), = -1, < 0 (nie wahr).
procedure TStringIndexBaseScan.CheckPos(APosition: Integer);
var
  mClose, mOperator, mLast: Integer;
  mCompare, mName: string;
begin
  if not IsSym(APosition + 1, '(') or not IsRtlCall(APosition) or InArithmetic(APosition) then
  begin
    Exit;
  end;
  mClose := Closing(APosition + 1);
  // "Pos(…) > -1", aber nicht "Pos(…) - 1 > 0" oder "X.Pos".
  if (mClose < 0) or not Comparison(mClose + 1, mOperator, mLast, mCompare) then
  begin
    Exit;
  end;
  mName := Token(APosition).Text;
  if (mCompare = '>-1') or (mCompare = '>=0') or (mCompare = '<>-1') then
  begin
    ReportComparison(mOperator, mLast, cTexts[TExpressionsText.AlwaysTrue].Fmt(
      [mName, TextOf(mOperator, mLast)]), '> 0', TRuleConfidence.High);
  end
  else if (mCompare = '=-1') or (mCompare = '<0') or (mCompare = '<=-1') then
  begin
    ReportComparison(mOperator, mLast, cTexts[TExpressionsText.NeverTrue].Fmt(
      [mName, TextOf(mOperator, mLast)]), '= 0', TRuleConfidence.High);
  end;
end;

// S.IndexOf(…) > 0 bzw. >= 1 übersieht den Treffer am Anfang; < 1 bzw. <= 0 zählt ihn als "nicht gefunden".
procedure TStringIndexBaseScan.CheckIndexOf(APosition: Integer);
var
  mClose, mOperator, mLast: Integer;
  mCompare, mName: string;
begin
  if not IsSym(APosition - 1, '.') or not IsSym(APosition + 1, '(') then
  begin
    Exit;
  end;
  mClose := Closing(APosition + 1);
  if (mClose < 0) or not Comparison(mClose + 1, mOperator, mLast, mCompare) then
  begin
    Exit;
  end;
  mName := Token(APosition).Text;
  if (mCompare = '>0') or (mCompare = '>=1') then
  begin
    ReportComparison(mOperator, mLast, cTexts[TExpressionsText.MissesFirst].Fmt([mName, TextOf(mOperator, mLast)]),
      '>= 0',
      TRuleConfidence.Medium);
  end
  else if (mCompare = '<1') or (mCompare = '<=0') then
  begin
    ReportComparison(mOperator, mLast, cTexts[TExpressionsText.FirstNotFound].Fmt([mName, TextOf(mOperator, mLast)]),
      '< 0',
      TRuleConfidence.Medium);
  end;
end;

procedure TStringIndexBaseScan.Run;
var
  mIndex, mPosition: Integer;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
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
      if MatchText(Token(mPosition).Text, ['Copy', 'Delete', 'Insert']) then
      begin
        CheckStartIndex(mPosition);
      end
      else if MatchText(Token(mPosition).Text, ['Pos', 'PosEx', 'AnsiPos']) then
      begin
        CheckPos(mPosition);
      end
      // LastIndexOf(…) > 0 heißt meist bewusst "Trenner nicht am Anfang" (Name.LastIndexOf('.') > 0).
      else if MatchText(Token(mPosition).Text, ['IndexOf', 'IndexOfAny']) then
      begin
        CheckIndexOf(mPosition);
      end;
    end;
  finally
    FTypes.Free;
  end;
end;

procedure TStringIndexBaseRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TStringIndexBaseScan;
begin
  mScan := TStringIndexBaseScan.Create(AContext, AReport);
  mScan.Run;
end;

class function TStringIndexBaseRule.IsStringType(const AType: string): Boolean;
var
  mName: string;
begin
  mName := LowerCase(Trim(AType));
  if Pos('[', mName) > 0 then
  begin
    mName := Trim(Copy(mName, 1, Pos('[', mName) - 1));
  end;
  Result := MatchText(mName, ['string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string',
    'shortstring', 'tcaption', 'system.string']);
end;

end.
