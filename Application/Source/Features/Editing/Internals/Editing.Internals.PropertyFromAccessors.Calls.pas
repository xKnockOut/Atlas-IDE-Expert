/// <summary>Property aus Getter und Setter: Aufrufe der Zugriffsmethoden einordnen und auf die Property
/// umstellen.</summary>
/// <remarks>
/// Property aus Getter und Setter (#682): Aufrufe der Zugriffsmethoden einordnen (UseOf) und auf die Property
/// umstellen (CallEdit), samt den Token-Hilfen dafür (#3096: aus Editing.Internals.PropertyFromAccessors gelöst). Einstieg
/// bleibt TPropertyFromAccessors.</remarks>
unit Editing.Internals.PropertyFromAccessors.Calls;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Editing.Internals.PropertyFromAccessors.Shared;

type
  /// <summary>Verwendungen einer Zugriffsmethode einordnen und umstellen.</summary>
  TAccessorCalls = record
  public
    /// <summary>Verwendung des Bezeichners ANameToken (Getter bzw. Setter).</summary>
    class function UseOf(const ATokens: TArray<TPascalToken>; ANameToken: Integer; AIsGetter: Boolean):
      TAccessorUse; static;
    /// <summary>Token vor einem unklaren Getter: das Ziel der Zuweisung bzw. der Name des Aufrufs, dem er als
    /// Argument dient; AArgument ist dann dessen Stelle (ab 0), sonst -1. -1, wenn es keins gibt.</summary>
    class function UnclearTarget(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
      out AArgument: Integer): Integer; static;
    /// <summary>Aufruf bei ANameToken auf die Property umstellen; False, wenn die Zahl der Argumente nicht passt.
    /// Die Änderungen lassen die Argumente selbst aus, damit Aufrufe darin eigene Änderungen bekommen können.
    /// </summary>
    class function CallEdit(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
      const AProperty: TAccessorProperty; AIsGetter: Boolean; out AEdits: TArray<TTextEdit>): Boolean; static;
    /// <summary>Steht ANameToken im Kopf einer Routine (Deklaration oder Implementierung)?</summary>
    class function IsHeaderName(const ATokens: TArray<TPascalToken>; ANameToken: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.TokenCursor;

const
  cStatementStarts: array[0..8] of string = (';', 'begin', 'then', 'else', 'do', 'try', 'finally', 'except', 'repeat');
  cStatementEnds: array[0..5] of string = (';', 'end', 'else', 'until', 'except', 'finally');

{ Tokens }

function IsSymbolAt(const ATokens: TArray<TPascalToken>; AIndex: Integer; const ASymbol: string): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(ATokens)) and ATokens[AIndex].IsSymbol(ASymbol);
end;

function IsWordAt(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AWords: array of string): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(ATokens)) and
    (ATokens[AIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword, TPascalTokenKind.Symbol]) and
    (IndexText(ATokens[AIndex].Text, AWords) >= 0);
end;

/// <summary>Schließende Klammer zu AOpen ("(" oder "["); -1 ohne.</summary>
function Closing(const ATokens: TArray<TPascalToken>; AOpen: Integer): Integer;
var
  mDepth: Integer;
begin
  mDepth := 0;
  Result := AOpen;
  while Result <= High(ATokens) do
  begin
    if IsSymbolAt(ATokens, Result, '(') or IsSymbolAt(ATokens, Result, '[') then
    begin
      Inc(mDepth);
    end
    else if IsSymbolAt(ATokens, Result, ')') or IsSymbolAt(ATokens, Result, ']') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit;
      end;
    end;
    Inc(Result);
  end;
  Result := -1;
end;

/// <summary>Öffnende Klammer zu AClose (")" oder "]"); -1 ohne.</summary>
function Opening(const ATokens: TArray<TPascalToken>; AClose: Integer): Integer;
var
  mDepth: Integer;
begin
  mDepth := 0;
  Result := AClose;
  while Result >= 0 do
  begin
    if IsSymbolAt(ATokens, Result, ')') or IsSymbolAt(ATokens, Result, ']') then
    begin
      Inc(mDepth);
    end
    else if IsSymbolAt(ATokens, Result, '(') or IsSymbolAt(ATokens, Result, '[') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit;
      end;
    end;
    Dec(Result);
  end;
end;

/// <summary>Hinter einem generischen Namen (Foo&lt;T&gt;) das Token nach "&gt;"; sonst AIndex.</summary>
function SkipGenericArgs(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mDepth: Integer;
begin
  Result := AIndex;
  if not IsSymbolAt(ATokens, AIndex, '<') then
  begin
    Exit;
  end;
  mDepth := 0;
  while Result <= High(ATokens) do
  begin
    if IsSymbolAt(ATokens, Result, '<') then
    begin
      Inc(mDepth);
    end
    else if IsSymbolAt(ATokens, Result, '>') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit(FollowingCode(ATokens, Result));
      end;
    end
    else if IsSymbolAt(ATokens, Result, ';') or IsSymbolAt(ATokens, Result, ':=') then
    begin
      Exit(AIndex);
    end;
    Inc(Result);
  end;
  Result := AIndex;
end;

/// <summary>Anfang eines Teils A, B[1] bzw. C(2) einer Kette, der bei APart endet; -1 ohne.</summary>
function PartStart(const ATokens: TArray<TPascalToken>; APart: Integer): Integer;
var
  mBefore: Integer;
begin
  Result := APart;
  while IsSymbolAt(ATokens, Result, ')') or IsSymbolAt(ATokens, Result, ']') do
  begin
    Result := Opening(ATokens, Result);
    if Result < 0 then
    begin
      Exit;
    end;
    // Name vor der Klammer (Aufruf, Index); ohne Name ist die Klammer der Anfang.
    mBefore := PreviousCode(ATokens, Result);
    if ((mBefore >= 0) and (ATokens[mBefore].Kind = TPascalTokenKind.Identifier)) or
      IsSymbolAt(ATokens, mBefore, ')') or IsSymbolAt(ATokens, mBefore, ']') then
    begin
      Result := mBefore;
    end
    else
    begin
      Break;
    end;
  end;
end;

/// <summary>Erstes Token des Ausdrucks A.B[1].C(2).Name, dessen Name bei ANameToken steht.</summary>
function ChainStart(const ATokens: TArray<TPascalToken>; ANameToken: Integer): Integer;
var
  mDot, mPart: Integer;
begin
  Result := ANameToken;
  mDot := PreviousCode(ATokens, Result);
  while IsSymbolAt(ATokens, mDot, '.') do
  begin
    mPart := PartStart(ATokens, PreviousCode(ATokens, mDot));
    if mPart < 0 then
    begin
      Exit;
    end;
    Result := mPart;
    mDot := PreviousCode(ATokens, Result);
  end;
end;

/// <summary>Kommas der obersten Ebene zwischen AOpen und AClose.</summary>
function TopLevelCommas(const ATokens: TArray<TPascalToken>; AOpen, AClose: Integer): TArray<Integer>;
var
  mIndex, mDepth: Integer;
begin
  Result := nil;
  mDepth := 0;
  mIndex := FollowingCode(ATokens, AOpen);
  while (mIndex >= 0) and (mIndex < AClose) do
  begin
    if IsSymbolAt(ATokens, mIndex, '(') or IsSymbolAt(ATokens, mIndex, '[') then
    begin
      Inc(mDepth);
    end
    else if IsSymbolAt(ATokens, mIndex, ')') or IsSymbolAt(ATokens, mIndex, ']') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 0) and IsSymbolAt(ATokens, mIndex, ',') then
    begin
      Result := Result + [mIndex];
    end;
    mIndex := FollowingCode(ATokens, mIndex);
  end;
end;

/// <summary>Beginnt hinter ABefore eine Anweisung (bzw. steht dort ":" eines case-Zweigs)?</summary>
function StartsStatement(const ATokens: TArray<TPascalToken>; ABefore: Integer): Boolean;
begin
  Result := (ABefore < 0) or IsWordAt(ATokens, ABefore, cStatementStarts) or IsSymbolAt(ATokens, ABefore, ':');
end;

/// <summary>Endet vor AIndex eine Anweisung?</summary>
function EndsStatement(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
begin
  Result := (AIndex < 0) or IsWordAt(ATokens, AIndex, cStatementEnds);
end;

function GetterUse(const ATokens: TArray<TPascalToken>; ANameToken, ABefore: Integer): TAccessorUse;
var
  mAfter, mArgument: Integer;
begin
  mAfter := SkipGenericArgs(ATokens, FollowingCode(ATokens, ANameToken));
  if IsSymbolAt(ATokens, mAfter, '(') then
  begin
    Result := TAccessorUse.Call;
  end
  else if IsSymbolAt(ATokens, mAfter, ':=') then
  begin
    Result := TAccessorUse.Keep;
  end
  // Als Anweisung (X.GetCaption;) gibt es keine Property-Form.
  else if ((ABefore < 0) or IsWordAt(ATokens, ABefore, cStatementStarts)) and
    IsWordAt(ATokens, mAfter, cStatementEnds) then
  begin
    Result := TAccessorUse.Keep;
  end
  // Zuweisung oder Argument: Methodenzeiger möglich, der Typ des Ziels entscheidet.
  else if TAccessorCalls.UnclearTarget(ATokens, ANameToken, mArgument) >= 0 then
  begin
    Result := TAccessorUse.Unclear;
  end
  else
  begin
    Result := TAccessorUse.Call;
  end;
end;

function SetterUse(const ATokens: TArray<TPascalToken>; ANameToken, ABefore: Integer): TAccessorUse;
var
  mAfter, mClose: Integer;
begin
  mAfter := SkipGenericArgs(ATokens, FollowingCode(ATokens, ANameToken));
  if not IsSymbolAt(ATokens, mAfter, '(') then
  begin
    Exit(TAccessorUse.Pointer_);
  end;
  mClose := Closing(ATokens, mAfter);
  Result := TAccessorUse.Keep;
  if (mClose >= 0) and StartsStatement(ATokens, ABefore) and EndsStatement(ATokens, FollowingCode(ATokens, mClose)) then
  begin
    Result := TAccessorUse.Call;
  end;
end;

/// <summary>Ziel der Zuweisung, deren Wert der Getter ist (AAfter: Token hinter ihm); -1 ohne.</summary>
function AssignTarget(const ATokens: TArray<TPascalToken>; AAssign, AAfter: Integer): Integer;
begin
  Result := -1;
  if not EndsStatement(ATokens, AAfter) then
  begin
    Exit;
  end;
  Result := PreviousCode(ATokens, AAssign);
  if (Result >= 0) and (ATokens[Result].Kind <> TPascalTokenKind.Identifier) then
  begin
    Result := -1;
  end;
end;

/// <summary>Öffnende Klammer des Aufrufs vor AFrom; AArgument zählt die Kommas davor (Stelle ab 0).</summary>
function ArgumentOpen(const ATokens: TArray<TPascalToken>; AFrom: Integer; out AArgument: Integer): Integer;
var
  mDepth: Integer;
begin
  mDepth := 0;
  AArgument := 0;
  Result := AFrom;
  while Result >= 0 do
  begin
    if IsSymbolAt(ATokens, Result, ')') or IsSymbolAt(ATokens, Result, ']') then
    begin
      Inc(mDepth);
    end
    else if IsSymbolAt(ATokens, Result, '(') or IsSymbolAt(ATokens, Result, '[') then
    begin
      if mDepth = 0 then
      begin
        Exit;
      end;
      Dec(mDepth);
    end
    else if (mDepth = 0) and IsSymbolAt(ATokens, Result, ',') then
    begin
      Inc(AArgument);
    end
    else if (mDepth = 0) and (IsSymbolAt(ATokens, Result, ';') or
      IsWordAt(ATokens, Result, ['begin', 'then', 'do'])) then
    begin
      Exit;
    end;
    Dec(Result);
  end;
end;

/// <summary>Name des Aufrufs, dessen Argument bei ABefore beginnt; -1 ohne (AArgument dann -1).</summary>
function ArgumentCall(const ATokens: TArray<TPascalToken>; ABefore: Integer; out AArgument: Integer): Integer;
var
  mOpen, mCallee: Integer;
begin
  Result := -1;
  mOpen := ArgumentOpen(ATokens, ABefore, AArgument);
  if IsSymbolAt(ATokens, mOpen, '(') then
  begin
    mCallee := PreviousCode(ATokens, mOpen);
    if (mCallee >= 0) and (ATokens[mCallee].Kind = TPascalTokenKind.Identifier) then
    begin
      Result := mCallee;
    end;
  end;
  if Result < 0 then
  begin
    AArgument := -1;
  end;
end;

type
  /// <summary>Klammern und Argumente eines Aufrufs der Zugriffsmethode.</summary>
  TCallShape = record
    NameToken: Integer;
    /// <summary>Token hinter dem Namen ("(" bei Argumenten).</summary>
    Open: Integer;
    /// <summary>Schließende Klammer; -1 ohne Klammern.</summary>
    Close: Integer;
    Count: Integer;
    Commas: TArray<Integer>;
  end;

/// <summary>Aufruf bei ANameToken lesen; False bei einer Klammer ohne Gegenstück.</summary>
function ReadCall(const ATokens: TArray<TPascalToken>; ANameToken: Integer; out ACall: TCallShape): Boolean;
begin
  ACall := Default(TCallShape);
  ACall.NameToken := ANameToken;
  ACall.Open := SkipGenericArgs(ATokens, FollowingCode(ATokens, ANameToken));
  ACall.Close := -1;
  Result := True;
  if not IsSymbolAt(ATokens, ACall.Open, '(') then
  begin
    Exit;
  end;
  ACall.Close := Closing(ATokens, ACall.Open);
  Result := ACall.Close >= 0;
  if Result then
  begin
    ACall.Commas := TopLevelCommas(ATokens, ACall.Open, ACall.Close);
    if FollowingCode(ATokens, ACall.Open) <> ACall.Close then
    begin
      ACall.Count := Length(ACall.Commas) + 1;
    end;
  end;
end;

function GetterEdits(const ATokens: TArray<TPascalToken>; const ACall: TCallShape;
  const AProperty: TAccessorProperty; out AEdits: TArray<TTextEdit>): Boolean;
var
  mNameStart: TTextPosition;
begin
  AEdits := nil;
  Result := ACall.Count = AProperty.IndexCount;
  if not Result then
  begin
    Exit;
  end;
  mNameStart := ATokens[ACall.NameToken].StartPos;
  if ACall.Close < 0 then
  begin
    AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNameStart, ATokens[ACall.NameToken].EndPos),
      AProperty.Name)];
  end
  else if not AProperty.IsIndexed then
  begin
    AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNameStart, ATokens[ACall.Close].EndPos), AProperty.Name)];
  end
  else
  begin
    // GetItem(I) → Items[I]: nur Name und Klammern, das Argument bleibt.
    AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNameStart, ATokens[ACall.Open].EndPos),
      AProperty.Name + '['), TTextEdit.Create(TTextRange.Create(ATokens[ACall.Close].StartPos,
      ATokens[ACall.Close].EndPos), ']')];
  end;
end;

function SetterEdits(const ATokens: TArray<TPascalToken>; const ACall: TCallShape;
  const AProperty: TAccessorProperty; out AEdits: TArray<TTextEdit>): Boolean;
var
  mNameStart: TTextPosition;
  mValue, mComma: Integer;
begin
  AEdits := nil;
  Result := (ACall.Close >= 0) and (ACall.Count = AProperty.IndexCount + 1);
  if not Result then
  begin
    Exit;
  end;
  mNameStart := ATokens[ACall.NameToken].StartPos;
  if AProperty.IsIndexed then
  begin
    // SetItem(I, V) → Items[I] := V
    mComma := ACall.Commas[High(ACall.Commas)];
    mValue := FollowingCode(ATokens, mComma);
    AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNameStart, ATokens[ACall.Open].EndPos),
      AProperty.Name + '['), TTextEdit.Create(TTextRange.Create(ATokens[mComma].StartPos,
      ATokens[mValue].StartPos), '] := ')];
  end
  else
  begin
    // SetCaption(V) → Caption := V
    mValue := FollowingCode(ATokens, ACall.Open);
    AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNameStart, ATokens[mValue].StartPos),
      AProperty.Name + ' := ')];
  end;
  AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(ATokens[PreviousCode(ATokens, ACall.Close)].EndPos,
    ATokens[ACall.Close].EndPos), '')];
end;

{ TAccessorCalls }

class function TAccessorCalls.IsHeaderName(const ATokens: TArray<TPascalToken>; ANameToken: Integer): Boolean;
var
  mBefore: Integer;
begin
  mBefore := PreviousCode(ATokens, ChainStart(ATokens, ANameToken));
  Result := IsWordAt(ATokens, mBefore, ['function', 'procedure', 'constructor', 'destructor']);
end;

class function TAccessorCalls.UseOf(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
  AIsGetter: Boolean): TAccessorUse;
var
  mBefore: Integer;
begin
  mBefore := PreviousCode(ATokens, ChainStart(ATokens, ANameToken));
  if IsWordAt(ATokens, mBefore, ['read', 'write', 'stored', 'inherited', 'function', 'procedure']) then
  begin
    Result := TAccessorUse.Keep;
  end
  else if IsSymbolAt(ATokens, mBefore, '@') or IsSymbolAt(ATokens, mBefore, '@@') then
  begin
    Result := TAccessorUse.Pointer_;
  end
  else if AIsGetter then
  begin
    Result := GetterUse(ATokens, ANameToken, mBefore);
  end
  else
  begin
    Result := SetterUse(ATokens, ANameToken, mBefore);
  end;
end;

class function TAccessorCalls.UnclearTarget(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
  out AArgument: Integer): Integer;
var
  mBefore, mAfter: Integer;
begin
  AArgument := -1;
  Result := -1;
  mBefore := PreviousCode(ATokens, ChainStart(ATokens, ANameToken));
  // Der Getter muss der ganze Ausdruck sein: nach ihm ";" bzw. "," oder ")".
  mAfter := SkipGenericArgs(ATokens, FollowingCode(ATokens, ANameToken));
  if IsSymbolAt(ATokens, mBefore, ':=') then
  begin
    Result := AssignTarget(ATokens, mBefore, mAfter);
  end
  else if (IsSymbolAt(ATokens, mBefore, '(') or IsSymbolAt(ATokens, mBefore, ',')) and
    (IsSymbolAt(ATokens, mAfter, ')') or IsSymbolAt(ATokens, mAfter, ',')) then
  begin
    // Öffnende Klammer des Aufrufs und die Stelle des Arguments suchen.
    Result := ArgumentCall(ATokens, mBefore, AArgument);
  end;
end;

class function TAccessorCalls.CallEdit(const ATokens: TArray<TPascalToken>; ANameToken: Integer;
  const AProperty: TAccessorProperty; AIsGetter: Boolean; out AEdits: TArray<TTextEdit>): Boolean;
var
  mCall: TCallShape;
begin
  AEdits := nil;
  Result := ReadCall(ATokens, ANameToken, mCall);
  if Result and AIsGetter then
  begin
    Result := GetterEdits(ATokens, mCall, AProperty, AEdits);
  end
  else if Result then
  begin
    Result := SetterEdits(ATokens, mCall, AProperty, AEdits);
  end;
end;

end.
