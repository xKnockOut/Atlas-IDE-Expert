/// <summary>Regel managed-type-raw-memory: FillChar, Move oder GetMem auf verwaltete Typen.</summary>
/// <remarks>
/// FillChar, ZeroMemory, Move, CopyMemory, GetMem oder FreeMem auf Variablen, deren Typ Strings, Interfaces,
/// dynamische Arrays oder Variants enthält (#921). Records und Aliasse werden in der Datei und im Index aufgelöst.
/// Still bleibt FillChar(P^, …, 0) direkt nach New(P) bzw. GetMem(P, …): Das ist frischer Speicher.
/// Gehört zu Rules.Internals.Builtin.RtlTypePatterns; angemeldet wird sie dort in RegisterRtlTypePatternRules.
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.Memory.ManagedTypeRawMemory;

interface

uses
  Rules.Contract;

type
  TManagedTypeRawMemoryRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.ManagedTypes,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Rules.Internals.Builtin.RtlTypePatterns.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.Shared,
  Atlas.Common.Severity.Contract;

{ TManagedTypeRawMemoryRule }
function TManagedTypeRawMemoryRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('managed-type-raw-memory', TRuleSeverity.Error,
    cTexts[TRtlTypePatternsMemoryText.Title].Text);
end;

type
  /// <summary>Arbeitsklasse von managed-type-raw-memory: prüft FillChar, Move, GetMem und Verwandte auf Variablen
  /// verwalteter Typen.</summary>
  TRawMemoryScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TTokens;
    FTypes: TDeclaredTypes;
    FManaged: TManagedTypes;
    FCall: Integer;
    FOpen: Integer;
    FClose: Integer;
    FStarts: TArray<Integer>;
    FStops: TArray<Integer>;
    FRoutine: string;
    procedure SplitArguments;
    function Target(AArgument: Integer; out ADeref: Boolean): Integer;
    function DataType(AName: Integer; AAsPointer: Boolean): string;
    function Subject(const ATypeName, AKind: string): string;
    function IsStatement: Boolean;
    function IsSizeOf(AArgument: Integer; const AName, ATypeName: string): Boolean;
    function IsZero(AArgument: Integer): Boolean;
    procedure Report(const ATypeName, AKind, AText: string; const AFixes: TArray<TRuleFix>);
    procedure CheckOverwrite;
    procedure CheckCopy(ASource, ADestination: Integer);
    procedure CheckMemory(AAllocate: Boolean);
    function IsCallAt(AIndex: Integer): Boolean;
    function AllocatedJustBefore(const AName: string): Boolean;
    function ZeroedJustAfter(const AName: string): Boolean;
    procedure CheckCall;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TRawMemoryScan }
constructor TRawMemoryScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FTokens := AContext.Tree.Tokens;
  FTypes := TDeclaredTypes.Create(AContext.Tree, AContext.Text);
  FManaged := TManagedTypes.Create(AContext.Tree, AContext.Text, AContext.Index);
  // Stufe Fehler: Nur Typen aus Units, die die Datei erreicht (gleichnamige Typen anderer Units, z. B. TModuleInfo
  // aus Winapi.PsAPI gegen ein TModuleInfo mit dynamischem Array in einer fremden Unit, zählen nicht).
  FManaged.RestrictToVisibleUnits(AContext.UnitName);
end;

destructor TRawMemoryScan.Destroy;
begin
  FManaged.Free;
  FTypes.Free;
  inherited Destroy;
end;

// Argumente auf oberster Ebene: Start- und Endtoken.
procedure TRawMemoryScan.SplitArguments;
var
  mInner, mDepth, mFirst: Integer;
begin
  FStarts := nil;
  FStops := nil;
  mDepth := 0;
  mFirst := NextCode(FTokens, FOpen + 1);
  for mInner := FOpen + 1 to FClose do
  begin
    if (mInner = FClose) or ((mDepth = 0) and FTokens[mInner].IsSymbol(',')) then
    begin
      if mFirst < mInner then
      begin
        FStarts := FStarts + [mFirst];
        FStops := FStops + [PreviousCode(FTokens, mInner)];
      end;
      mFirst := NextCode(FTokens, mInner + 1);
    end
    else if FTokens[mInner].IsSymbol('(') or FTokens[mInner].IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if FTokens[mInner].IsSymbol(')') or FTokens[mInner].IsSymbol(']') then
    begin
      Dec(mDepth);
    end;
  end;
end;

// Argument AIndex als X, @X oder X^: Name (Tokenindex) und ob dereferenziert; -1 sonst.
function TRawMemoryScan.Target(AArgument: Integer; out ADeref: Boolean): Integer;
var
  mFirst, mLast: Integer;
begin
  Result := -1;
  ADeref := False;
  if AArgument > High(FStarts) then
  begin
    Exit;
  end;
  mFirst := FStarts[AArgument];
  mLast := FStops[AArgument];
  if FTokens[mFirst].IsSymbol('@') then
  begin
    mFirst := NextCode(FTokens, mFirst + 1);
  end;
  if (mLast > mFirst) and FTokens[mLast].IsSymbol('^') and (NextCode(FTokens, mFirst + 1) = mLast) then
  begin
    ADeref := True;
    mLast := mFirst;
  end;
  if (mFirst = mLast) and (FTokens[mFirst].Kind = TPascalTokenKind.Identifier) then
  begin
    Result := mFirst;
  end;
end;

// Typ der Daten hinter dem Argument; bei AAsPointer (GetMem, FreeMem, X^) der Zieltyp des Zeigers.
function TRawMemoryScan.DataType(AName: Integer; AAsPointer: Boolean): string;
begin
  Result := FTypes.DeclaredType(FTokens[AName].Text, FTokens[AName].StartPos);
  // Offener Array-Parameter: FillChar(A, ...) trifft die Elemente wie bei einem statischen Array.
  if not AAsPointer and FTypes.IsOpenArrayParameter(FTokens[AName].Text, FTokens[AName].StartPos) then
  begin
    Result := 'array[0..0] of ' + Trim(Copy(Result, Length('array of') + 1, MaxInt));
  end;
  if AAsPointer then
  begin
    Result := FManaged.Pointee(Result);
  end;
end;

function TRawMemoryScan.Subject(const ATypeName, AKind: string): string;
begin
  if FManaged.IsPrimitive(ATypeName) then
  begin
    Result := cTexts[TRtlTypePatternsMemoryText.IsManaged].Fmt([ATypeName]);
  end
  else
  begin
    Result := cTexts[TRtlTypePatternsMemoryText.Contains].Fmt([ATypeName, AKind]);
  end;
end;

// Anweisung: davor ;, begin, then, else, do, try, finally, except oder repeat; danach ;, end oder else.
function TRawMemoryScan.IsStatement: Boolean;
var
  mBefore, mAfter: Integer;
begin
  mBefore := PreviousCode(FTokens, FCall);
  mAfter := NextCode(FTokens, FClose + 1);
  Result := (mBefore >= 0) and (FTokens[mBefore].IsSymbol(';') or FTokens[mBefore].IsKeyword('begin') or
    FTokens[mBefore].IsKeyword('then') or FTokens[mBefore].IsKeyword('else') or FTokens[mBefore].IsKeyword('do') or
    FTokens[mBefore].IsKeyword('try') or FTokens[mBefore].IsKeyword('finally') or FTokens[mBefore].IsKeyword('except') or
    FTokens[mBefore].IsKeyword('repeat')) and (mAfter <= High(FTokens)) and (FTokens[mAfter].IsSymbol(';') or
    FTokens[mAfter].IsKeyword('end') or FTokens[mAfter].IsKeyword('else'));
end;

// Argument ist SizeOf(X) oder SizeOf(T) mit X bzw. T wie angegeben.
function TRawMemoryScan.IsSizeOf(AArgument: Integer; const AName, ATypeName: string): Boolean;
var
  mFirst, mInner, mLast: Integer;
begin
  Result := False;
  if AArgument > High(FStarts) then
  begin
    Exit;
  end;
  mFirst := FStarts[AArgument];
  mInner := NextCode(FTokens, NextCode(FTokens, mFirst + 1) + 1);
  mLast := FStops[AArgument];
  Result := SameText(FTokens[mFirst].Text, 'SizeOf') and (NextCode(FTokens, mInner + 1) = mLast) and
    FTokens[mLast].IsSymbol(')') and (SameText(FTokens[mInner].Text, AName) or SameText(FTokens[mInner].Text,
      ATypeName));
end;

function TRawMemoryScan.IsZero(AArgument: Integer): Boolean;
begin
  Result := (AArgument <= High(FStarts)) and (FStarts[AArgument] = FStops[AArgument]) and
    MatchText(FTokens[FStarts[AArgument]].Text, ['0', '#0', '$0', '$00']);
end;

procedure TRawMemoryScan.Report(const ATypeName, AKind, AText: string; const AFixes: TArray<TRuleFix>);
begin
  FReport.Add(RangeOf(FTokens, FCall, FClose), Format('%s; %s %s', [Subject(ATypeName, AKind), FRoutine, AText]),
    TRuleConfidence.High, AFixes);
end;

procedure TRawMemoryScan.CheckOverwrite;
var
  mName: Integer;
  mDeref: Boolean;
  mTypeName, mKind: string;
  mFixes: TArray<TRuleFix>;
begin
  mName := Target(0, mDeref);
  if mName < 0 then
  begin
    Exit;
  end;
  mTypeName := DataType(mName, mDeref);
  mKind := FManaged.Managed(mTypeName, 0);
  if (mKind = '') or mDeref and AllocatedJustBefore(FTokens[mName].Text) then
  begin
    Exit;
  end;
  mFixes := nil;
  // FillChar(X, SizeOf(X), 0) bzw. ZeroMemory(@X, SizeOf(X)): X := Default(T).
  if IsStatement and not mDeref and not StartsText('array[0..0] of ', mTypeName) and
    IsSizeOf(1, FTokens[mName].Text, mTypeName) and
    (SameText(FRoutine, 'ZeroMemory') or IsZero(2)) then
  begin
    mFixes := [TRuleFix.Create(Format('%s := Default(%s)', [FTokens[mName].Text, mTypeName]),
      [TTextEdit.Create(RangeOf(FTokens, FCall, FClose), Format('%s := Default(%s)', [FTokens[mName].Text,
      mTypeName]))], True)];
  end;
  Report(mTypeName, mKind, cTexts[TRtlTypePatternsMemoryText.Overwrites].Text,
    mFixes);
end;

procedure TRawMemoryScan.CheckCopy(ASource, ADestination: Integer);
var
  mSource, mDestination: Integer;
  mSourceDeref, mDestinationDeref: Boolean;
  mSourceType, mDestinationType, mKind, mTypeName: string;
  mFixes: TArray<TRuleFix>;
  mPlain: Boolean;
begin
  mSource := Target(ASource, mSourceDeref);
  mDestination := Target(ADestination, mDestinationDeref);
  mSourceType := '';
  mDestinationType := '';
  if mSource >= 0 then
  begin
    mSourceType := DataType(mSource, mSourceDeref);
  end;
  if mDestination >= 0 then
  begin
    mDestinationType := DataType(mDestination, mDestinationDeref);
  end;
  mTypeName := mDestinationType;
  mKind := FManaged.Managed(mDestinationType, 0);
  if mKind = '' then
  begin
    mTypeName := mSourceType;
    mKind := FManaged.Managed(mSourceType, 0);
  end;
  if mKind = '' then
  begin
    Exit;
  end;
  mFixes := nil;
  // Move(A, B, SizeOf(T)) mit gleichem Typ: B := A.
  mPlain := (mSource >= 0) and (mDestination >= 0) and not mSourceDeref and not mDestinationDeref;
  if mPlain and IsStatement and SameText(mSourceType, mDestinationType) and
    IsSizeOf(2, FTokens[mSource].Text, mSourceType) then
  begin
    mFixes := [TRuleFix.Create(Format('%s := %s', [FTokens[mDestination].Text, FTokens[mSource].Text]),
      [TTextEdit.Create(RangeOf(FTokens, FCall, FClose), Format('%s := %s', [FTokens[mDestination].Text,
      FTokens[mSource].Text]))], True)];
  end;
  Report(mTypeName, mKind, cTexts[TRtlTypePatternsMemoryText.CopiesRefs].Text, mFixes);
end;

procedure TRawMemoryScan.CheckMemory(AAllocate: Boolean);
var
  mName: Integer;
  mDeref: Boolean;
  mTypeName, mKind, mReplacement: string;
  mFixes: TArray<TRuleFix>;
begin
  mName := Target(0, mDeref);
  if (mName < 0) or mDeref then
  begin
    Exit;
  end;
  mTypeName := DataType(mName, True);
  mKind := FManaged.Managed(mTypeName, 0);
  if (mKind = '') or AAllocate and ZeroedJustAfter(FTokens[mName].Text) then
  begin
    Exit;
  end;
  mFixes := nil;
  if AAllocate then
  begin
    mReplacement := Format('New(%s)', [FTokens[mName].Text]);
  end
  else
  begin
    mReplacement := Format('Dispose(%s)', [FTokens[mName].Text]);
  end;
  // GetMem(P, SizeOf(T)) bzw. FreeMem(P) oder FreeMem(P, SizeOf(T)): New bzw. Dispose.
  if IsStatement and ((Length(FStarts) = 1) and not AAllocate or IsSizeOf(1, '', mTypeName)) then
  begin
    mFixes := [TRuleFix.Create(mReplacement, [TTextEdit.Create(RangeOf(FTokens, FCall, FClose), mReplacement)], True)];
  end;
  if AAllocate then
  begin
    Report(mTypeName, mKind, cTexts[TRtlTypePatternsMemoryText.Uninitialized].Text, mFixes);
  end
  else
  begin
    Report(mTypeName, mKind, cTexts[TRtlTypePatternsMemoryText.NotReleased].Text, mFixes);
  end;
end;

/// <summary>Aufruf von FillChar, Move, GetMem … bei AIndex mit vollständiger Argumentliste (FOpen, FClose);
/// Methoden anderer Objekte (Stream.Move) und geerbte (inherited Move) sind nicht gemeint.</summary>
function TRawMemoryScan.IsCallAt(AIndex: Integer): Boolean;
var
  mPrev: Integer;
begin
  mPrev := PreviousCode(FTokens, AIndex);
  FOpen := NextCode(FTokens, AIndex + 1);
  Result := (FTokens[AIndex].Kind = TPascalTokenKind.Identifier) and MatchText(FTokens[AIndex].Text, ['FillChar',
    'ZeroMemory', 'FillMemory', 'Move', 'CopyMemory', 'GetMem', 'FreeMem']) and
    not ((mPrev >= 0) and (FTokens[mPrev].IsSymbol('.') or FTokens[mPrev].IsKeyword('inherited')));
  Result := Result and (FOpen <= High(FTokens)) and FTokens[FOpen].IsSymbol('(');
  if Result then
  begin
    FClose := MatchingParen(FTokens, FOpen);
    Result := FClose >= 0;
  end;
end;

/// <summary>Steht direkt vor dem Aufruf "New(AName);" oder "GetMem(AName, …);"? Dann füllt FillChar frischen
/// Speicher: New hat die verwalteten Felder schon mit nil belegt, nach GetMem ist Nullen die Initialisierung
/// (häufig in Fremdcode).</summary>
function TRawMemoryScan.AllocatedJustBefore(const AName: string): Boolean;
var
  mSemicolon, mClose, mOpen, mDepth, mFirst: Integer;
begin
  Result := False;
  mSemicolon := PreviousCode(FTokens, FCall);
  if (mSemicolon < 0) or not FTokens[mSemicolon].IsSymbol(';') then
  begin
    Exit;
  end;
  mClose := PreviousCode(FTokens, mSemicolon);
  if (mClose < 0) or not FTokens[mClose].IsSymbol(')') then
  begin
    Exit;
  end;
  mOpen := mClose;
  mDepth := 0;
  repeat
    if FTokens[mOpen].IsSymbol(')') then
    begin
      Inc(mDepth);
    end
    else if FTokens[mOpen].IsSymbol('(') then
    begin
      Dec(mDepth);
    end;
    if mDepth > 0 then
    begin
      mOpen := PreviousCode(FTokens, mOpen);
    end;
  until (mDepth = 0) or (mOpen < 0);
  if mOpen <= 0 then
  begin
    Exit;
  end;
  mFirst := NextCode(FTokens, mOpen + 1);
  Result := MatchText(FTokens[PreviousCode(FTokens, mOpen)].Text, ['New', 'GetMem']) and
    SameText(FTokens[mFirst].Text, AName) and (FTokens[NextCode(FTokens, mFirst + 1)].IsSymbol(')') or
    FTokens[NextCode(FTokens, mFirst + 1)].IsSymbol(','));
end;

/// <summary>Folgt direkt auf den Aufruf "FillChar(AName^, …, 0);" oder "ZeroMemory(AName, …);"? Dann ist der mit
/// GetMem geholte Speicher initialisiert.</summary>
function TRawMemoryScan.ZeroedJustAfter(const AName: string): Boolean;
var
  mSemicolon, mCall, mOpen, mFirst, mClose: Integer;
begin
  Result := False;
  mSemicolon := NextCode(FTokens, FClose + 1);
  if (mSemicolon > High(FTokens)) or not FTokens[mSemicolon].IsSymbol(';') then
  begin
    Exit;
  end;
  mCall := NextCode(FTokens, mSemicolon + 1);
  mOpen := NextCode(FTokens, mCall + 1);
  if (mOpen > High(FTokens)) or not FTokens[mOpen].IsSymbol('(') then
  begin
    Exit;
  end;
  mClose := MatchingParen(FTokens, mOpen);
  mFirst := NextCode(FTokens, mOpen + 1);
  if (mClose < 0) or not SameText(FTokens[mFirst].Text, AName) then
  begin
    Exit;
  end;
  if SameText(FTokens[mCall].Text, 'FillChar') then
  begin
    Result := FTokens[NextCode(FTokens, mFirst + 1)].IsSymbol('^') and
      MatchText(FTokens[PreviousCode(FTokens, mClose)].Text, ['0', '#0', '$0', '$00']);
  end
  else if SameText(FTokens[mCall].Text, 'ZeroMemory') then
  begin
    Result := FTokens[NextCode(FTokens, mFirst + 1)].IsSymbol(',');
  end;
end;

procedure TRawMemoryScan.CheckCall;
begin
  if MatchText(FRoutine, ['FillChar', 'ZeroMemory', 'FillMemory']) then
  begin
    CheckOverwrite;
  end
  else if SameText(FRoutine, 'Move') then
  begin
    CheckCopy(0, 1);
  end
  else if SameText(FRoutine, 'CopyMemory') then
  begin
    CheckCopy(1, 0);
  end
  else
  begin
    CheckMemory(SameText(FRoutine, 'GetMem'));
  end;
end;

procedure TRawMemoryScan.Run;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FTokens) do
  begin
    if IsCallAt(mIndex) then
    begin
      FCall := mIndex;
      SplitArguments;
      FRoutine := FTokens[mIndex].Text;
      CheckCall;
    end;
  end;
end;

{ TManagedTypeRawMemoryRule }
procedure TManagedTypeRawMemoryRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mWorker: TRawMemoryScan;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mWorker := TRawMemoryScan.Create(AContext, AReport);
  try
    mWorker.Run;
  finally
    mWorker.Free;
  end;
end;

end.
