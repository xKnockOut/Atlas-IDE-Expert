/// <summary>Regel null-compare: Vergleich mit Null statt VarIsNull oder IsNull.</summary>
/// <remarks>
/// Regel null-compare aus Rules.Internals.Builtin.Expressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Expressions.NullCompare;

interface

uses
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Internals.Builtin.Expressions.DuplicateConditions;

const
  cNullCompareRuleId = 'null-compare';

type
  TNullCompareRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Ist AType ein Datenbankfeld oder Parameter (TField, TStringField, TParam, TFDParam …)?</summary>
    class function IsDataType(const AType: string): Boolean; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.ConditionalExpression,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Expressions.Shared,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Severity.Contract;

{ TNullCompareRule }
function TNullCompareRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cNullCompareRuleId, TRuleSeverity.Warning,
    cTexts[TExpressionsText.NullTitle].Text);
end;

type
  /// <summary>Ein Lauf von TNullCompareRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TNullCompareScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TTokens;
    FCode: TArray<Integer>;
    FTypes: TDeclaredTypes;
    function Token(APosition: Integer): TPascalToken;
    function IsSym(APosition: Integer; const ASymbol: string): Boolean;
    function IsKey(APosition: Integer; const AKeyword: string): Boolean;
    function IsWord(APosition: Integer): Boolean;
    function IsName(APosition: Integer; const AName: string): Boolean;
    function TextOf(AFirst, ALast: Integer): string;
    function BeforeBrackets(APosition: Integer): Integer;
    function AfterBrackets(APosition: Integer): Integer;
    function ChainStart(ALast: Integer): Integer;
    function ChainEnd(AFirst: Integer): Integer;
    function OpensExpression(APosition: Integer): Boolean;
    function ClosesExpression(APosition: Integer): Boolean;
    function DataValue(AFirst, ALast: Integer; out ABase: string): Boolean;
    procedure ReportAt(AFirst, ALast, AOperator, AExprFirst, AExprLast: Integer);
    procedure CheckAt(APosition: Integer);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TNullCompareScan }
constructor TNullCompareScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TNullCompareScan.Token(APosition: Integer): TPascalToken;
begin
  Result := FTokens[FCode[APosition]];
end;

function TNullCompareScan.IsSym(APosition: Integer; const ASymbol: string): Boolean;
begin
  Result := (APosition >= 0) and (APosition <= High(FCode)) and Token(APosition).IsSymbol(ASymbol);
end;

function TNullCompareScan.IsKey(APosition: Integer; const AKeyword: string): Boolean;
begin
  Result := (APosition >= 0) and (APosition <= High(FCode)) and Token(APosition).IsKeyword(AKeyword);
end;

function TNullCompareScan.IsWord(APosition: Integer): Boolean;
begin
  Result := (APosition >= 0) and (APosition <= High(FCode)) and
    (Token(APosition).Kind = TPascalTokenKind.Identifier);
end;

function TNullCompareScan.IsName(APosition: Integer; const AName: string): Boolean;
begin
  Result := IsWord(APosition) and SameText(Token(APosition).Text, AName);
end;

function TNullCompareScan.TextOf(AFirst, ALast: Integer): string;
begin
  Result := Copy(FContext.Text, Token(AFirst).Offset + 1,
    Token(ALast).Offset + Length(Token(ALast).Text) - Token(AFirst).Offset);
end;

// Position vor der öffnenden Klammer zur schließenden bei APosition; -1, wenn keine passt.
function TNullCompareScan.BeforeBrackets(APosition: Integer): Integer;
var
  mDepth: Integer;
begin
  Result := APosition;
  mDepth := 0;
  repeat
    if Token(Result).IsSymbol(')') or Token(Result).IsSymbol(']') then
    begin
      Inc(mDepth);
    end
    else if Token(Result).IsSymbol('(') or Token(Result).IsSymbol('[') then
    begin
      Dec(mDepth);
    end;
    Dec(Result);
  until (mDepth = 0) or (Result < 0);
end;

// Position hinter der schließenden Klammer zur öffnenden bei APosition; -1, wenn keine passt.
function TNullCompareScan.AfterBrackets(APosition: Integer): Integer;
var
  mDepth: Integer;
begin
  Result := APosition;
  mDepth := 0;
  repeat
    if Token(Result).IsSymbol('(') or Token(Result).IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if Token(Result).IsSymbol(')') or Token(Result).IsSymbol(']') then
    begin
      Dec(mDepth);
    end;
    Inc(Result);
  until (mDepth = 0) or (Result > High(FCode));
  if mDepth <> 0 then
  begin
    Result := -1;
  end;
end;

// Erstes Token der Kette (A, A.B, A(…), A[…]), die bei ALast endet; -1 bei anderen Ausdrücken.
function TNullCompareScan.ChainStart(ALast: Integer): Integer;
var
  mPosition: Integer;
begin
  Result := -1;
  mPosition := ALast;
  while mPosition >= 0 do
  begin
    if Token(mPosition).IsSymbol(')') or Token(mPosition).IsSymbol(']') then
    begin
      mPosition := BeforeBrackets(mPosition);
    end;
    if (mPosition < 0) or not IsWord(mPosition) then
    begin
      Exit;
    end;
    if not IsSym(mPosition - 1, '.') then
    begin
      Exit(mPosition);
    end;
    Dec(mPosition, 2);
  end;
end;

// Letztes Token der Kette ab AFirst; -1, wenn dort keine beginnt.
function TNullCompareScan.ChainEnd(AFirst: Integer): Integer;
var
  mPosition: Integer;
begin
  mPosition := AFirst;
  while IsWord(mPosition) do
  begin
    Result := mPosition;
    Inc(mPosition);
    while IsSym(mPosition, '(') or IsSym(mPosition, '[') do
    begin
      mPosition := AfterBrackets(mPosition);
      if mPosition < 0 then
      begin
        Exit(-1);
      end;
      Result := mPosition - 1;
    end;
    if not IsSym(mPosition, '.') then
    begin
      Exit;
    end;
    Inc(mPosition);
  end;
  Result := -1;
end;

// Vor dem Vergleich: Anfang einer Bedingung oder eines Arguments (sonst bindet ein Operator anders).
function TNullCompareScan.OpensExpression(APosition: Integer): Boolean;
begin
  Result := IsSym(APosition, '(') or IsSym(APosition, ',') or IsSym(APosition, ':=') or IsKey(APosition, 'if') or
    IsKey(APosition, 'while') or IsKey(APosition, 'until') or IsKey(APosition, 'not');
end;

// Nach dem Vergleich: Ende der Bedingung oder des Arguments.
function TNullCompareScan.ClosesExpression(APosition: Integer): Boolean;
begin
  Result := (APosition > High(FCode)) or IsSym(APosition, ')') or IsSym(APosition, ',') or
    IsSym(APosition, ';') or IsKey(APosition, 'then') or IsKey(APosition, 'do') or IsKey(APosition, 'else') or
    IsKey(APosition, 'end');
end;

// Ist die Kette AFirst..ALast "X.Value" auf einem Feld oder Parameter? ABase liefert X.
function TNullCompareScan.DataValue(AFirst, ALast: Integer; out ABase: string): Boolean;
var
  mPosition: Integer;
begin
  Result := False;
  if (ALast - AFirst < 2) or not IsName(ALast, 'Value') or not IsSym(ALast - 1, '.') then
  begin
    Exit;
  end;
  ABase := TextOf(AFirst, ALast - 2);
  // FieldByName('…'), FindField, Fields[…], ParamByName, Params[…] in der Kette.
  for mPosition := AFirst to ALast - 2 do
  begin
    if IsWord(mPosition) and (MatchText(Token(mPosition).Text, ['FieldByName', 'FindField', 'ParamByName',
      'FindParam']) or (MatchText(Token(mPosition).Text, ['Fields', 'Params']) and IsSym(mPosition + 1, '['))) then
    begin
      Exit(True);
    end;
  end;
  // Feld mit deklariertem Typ TStringField, TIntegerField, TParam …
  Result := (ALast - 2 = AFirst) and TNullCompareRule.IsDataType(FTypes.DeclaredType(Token(AFirst).Text,
    Token(AFirst).StartPos));
end;

procedure TNullCompareScan.ReportAt(AFirst, ALast, AOperator, AExprFirst, AExprLast: Integer);
var
  mBase, mReplacement, mMessage, mPrefix: string;
begin
  if Token(AOperator).IsSymbol('<>') then
  begin
    mPrefix := 'not ';
  end
  else
  begin
    mPrefix := '';
  end;
  if DataValue(AExprFirst, AExprLast, mBase) then
  begin
    mReplacement := mPrefix + mBase + '.IsNull';
    mMessage := cTexts[TExpressionsText.NullField].Text;
  end
  else
  begin
    mReplacement := mPrefix + 'VarIsNull(' + TextOf(AExprFirst, AExprLast) + ')';
    mMessage := cTexts[TExpressionsText.NullVariant].Text;
  end;
  // "not X = Null" bindet als "(not X) = Null": dann keine Korrektur, die Bedeutung ist unklar.
  if IsKey(AFirst - 1, 'not') then
  begin
    FReport.Add(TTextRange.Create(Token(AFirst).StartPos, Token(ALast).EndPos), mMessage);
  end
  else
  begin
    FReport.Add(TTextRange.Create(Token(AFirst).StartPos, Token(ALast).EndPos), mMessage,
      [TRuleFix.Create(cTexts[TExpressionsText.ReplaceWith].Fmt([mReplacement]),
      [TTextEdit.Create(TTextRange.Create(Token(AFirst).StartPos, Token(ALast).EndPos), mReplacement)])]);
  end;
end;

procedure TNullCompareScan.CheckAt(APosition: Integer);
var
  mFirst, mLast: Integer;
begin
  // X = Null bzw. X <> Null
  if IsSym(APosition - 1, '=') or IsSym(APosition - 1, '<>') then
  begin
    mFirst := ChainStart(APosition - 2);
    if (mFirst >= 0) and OpensExpression(mFirst - 1) and ClosesExpression(APosition + 1) then
    begin
      ReportAt(mFirst, APosition, APosition - 1, mFirst, APosition - 2);
    end;
  end
  // Null = X bzw. Null <> X
  else if (IsSym(APosition + 1, '=') or IsSym(APosition + 1, '<>')) and OpensExpression(APosition - 1) then
  begin
    mLast := ChainEnd(APosition + 2);
    if (mLast >= 0) and ClosesExpression(mLast + 1) then
    begin
      ReportAt(APosition, mLast, APosition + 1, APosition + 2, mLast);
    end;
  end;
end;

procedure TNullCompareScan.Run;
var
  mIndex, mPosition: Integer;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) or not ContainsText(FContext.Text, 'Null') then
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
      // Null als Wert: nicht Teil einer Kette (X.Null) und kein Aufruf.
      if IsName(mPosition, 'Null') and not IsSym(mPosition - 1, '.') and not IsSym(mPosition + 1, '.') and
        not IsSym(mPosition + 1, '(') then
      begin
        CheckAt(mPosition);
      end;
    end;
  finally
    FTypes.Free;
  end;
end;

procedure TNullCompareRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TNullCompareScan;
begin
  mScan := TNullCompareScan.Create(AContext, AReport);
  mScan.Run;
end;

class function TNullCompareRule.IsDataType(const AType: string): Boolean;
var
  mName: string;
begin
  mName := Copy(Trim(AType), LastDelimiter('.', Trim(AType)) + 1, MaxInt);
  Result := (Length(mName) > 1) and (mName[1] = 'T') and (EndsText('Field', mName) or EndsText('Param', mName));
end;

end.
