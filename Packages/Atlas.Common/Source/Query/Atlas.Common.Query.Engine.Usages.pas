/// <summary>Fundstellen eines Symbols für die Menge usages der Code-Abfragen (#3924) aus den Token der Units und dem
/// Index.</summary>
/// <remarks>
/// Stellen, an denen ein Symbol verwendet wird, für die Menge usages der Code-Abfragen (#3924). Gelesen werden die
/// Token einer Unit (ohne Kommentare und Direktiven) und ihre Symbole aus dem Index; eine zweite Datenhaltung gibt es
/// nicht.
///
/// - Stelle: jeder Bezeichner mit dem Kurznamen des Symbols (ohne Groß-/Kleinschreibung) außer der Deklaration
///   selbst (Symbole des Index, Namen vor ":" in var-, const- und Parameterlisten) und den Köpfen der Rümpfe
///   (procedure TFoo.Bar).
/// - Art: inherit (in class(…) bzw. interface(…)), assign (links von :=), call (vor "(" oder als Anweisung ohne
///   Klammern), member (vor "."), type (nach ":", is, as, of, "&lt;"), sonst read.
/// - Muster (Stufe 1): die Anweisung um die Stelle mit Platzhaltern: "_" für Namen außer dem Symbol, Mitgliedern nach
///   "." und gerufenen Routinen, '_' für Texte, 0 für Zahlen. Bei inherit der Klassenkopf und die überschriebenen
///   Methoden.
/// - Beispiel: die Anweisung wie geschrieben, bei inherit der Klassenkopf mit den Methoden mit override; höchstens
///   cMaxExampleLines Zeilen.
/// - Routine: die Routine im implementation-Teil, in deren Rumpf die Stelle steht; '' außerhalb.</remarks>
unit Atlas.Common.Query.Engine.Usages;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract;

{$SCOPEDENUMS ON}

type
  TQueryUsageKind = (Read, Call, Member, Assign, TypeRef, Inherit);

  /// <summary>Eine Verwendungsstelle.</summary>
  TQueryUsage = record
    /// <summary>Der Bezeichner, wie er im Code steht.</summary>
    Text: string;
    Range: TTextRange;
    Kind: TQueryUsageKind;
    /// <summary>Normalisierte Form der Anweisung (Platzhalter für Namen und Literale).</summary>
    Pattern: string;
    /// <summary>Umgebende Routine qualifiziert (TFoo.Bar); '' außerhalb einer Routine.</summary>
    Routine: string;
    /// <summary>Anweisung bzw. Klassenkopf wie geschrieben, Zeilen getrennt durch sLineBreak.</summary>
    Example: string;
    /// <summary>Name der Art: read, call, member, assign, type, inherit.</summary>
    function KindName: string;
  end;

  TQueryUsages = class
  public const
    /// <summary>Höchstzahl der Zeilen eines Beispiels.</summary>
    cMaxExampleLines = 8;
  public
    /// <summary>Stellen von AName (Kurzname ohne Unit und Typargumente) in ATokens (ohne Kommentare und
    /// Direktiven) in Reihenfolge; ASymbols sind die Symbole derselben Unit aus dem Index.</summary>
    class function Find(const AName: string; const ATokens: TArray<TPascalToken>;
      const ASymbols: TArray<TIndexSymbol>): TArray<TQueryUsage>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Pascal.Lexer;

const
  cKindNames: array[TQueryUsageKind] of string = ('read', 'call', 'member', 'assign', 'type', 'inherit');
  /// <summary>Token, die ein Rückwärtslauf über einen Namen höchstens prüft.</summary>
  cMaxLookBack = 2000;
  cHeaderWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'operator');
  /// <summary>Wörter, vor denen eine Anweisung beginnt.</summary>
  cStartWords: array[0..15] of string = ('begin', 'then', 'do', 'else', 'try', 'finally', 'except', 'repeat', 'type',
    'var', 'const', 'interface', 'implementation', 'uses', 'private', 'public');
  /// <summary>Wörter, mit denen eine Anweisung endet (sie selbst gehört dazu).</summary>
  cEndWordsIncluded: array[0..2] of string = ('then', 'do', 'of');
  /// <summary>Wörter, vor denen eine Anweisung endet.</summary>
  cEndWordsExcluded: array[0..4] of string = ('end', 'else', 'until', 'except', 'finally');
  /// <summary>Wörter, vor denen ein Name vor ":" eine Deklaration ist.</summary>
  cDeclarationWords: array[0..12] of string = ('var', 'const', 'threadvar', 'record', 'class', 'object', 'begin',
    'type', 'property', 'private', 'protected', 'public', 'published');
  cDirectives: array[0..14] of string = ('override', 'overload', 'virtual', 'dynamic', 'abstract', 'reintroduce',
    'final', 'inline', 'static', 'stdcall', 'cdecl', 'register', 'safecall', 'message', 'deprecated');
  cMemberWords: array[0..3] of string = ('procedure', 'function', 'constructor', 'destructor');

type
  TTokens = TArray<TPascalToken>;

  /// <summary>Suche in einer Unit: Token, Klammertiefe je Token und Deklarationen des gesuchten Namens.</summary>
  TUsageScan = class
  private
    FName: string;
    FTokens: TTokens;
    /// <summary>Klammertiefe je Token; "(" und ")" selbst stehen auf der äußeren Tiefe.</summary>
    FDepth: TArray<Integer>;
    FDeclared: TDictionary<Int64, Boolean>;
    FRoutines: TArray<TIndexSymbol>;
    function IsWord(AIndex: Integer; const AWords: array of string): Boolean;
    function IsSymbolAt(AIndex: Integer; const ASymbol: string): Boolean;
    function SkipNameBack(AIndex: Integer): Integer;
    function InRoutineHeader(AIndex: Integer): Boolean;
    function IsInherit(AIndex: Integer): Boolean;
    function IsDeclarationName(AIndex: Integer): Boolean;
    function IsStatementCall(AIndex: Integer): Boolean;
    function KindAt(AIndex: Integer): TQueryUsageKind;
    function StatementFirst(AIndex: Integer): Integer;
    function StatementLast(AIndex, AFirst: Integer): Integer;
    function HeaderLast(AIndex: Integer): Integer;
    function MemberLast(AIndex: Integer): Integer;
    function NormalToken(AIndex, AUsage: Integer): string;
    function Normalized(AFirst, ALast, AUsage: Integer): string;
    function Rendered(AFirst, ALast: Integer): TArray<string>;
    function RoutineAt(const APosition: TTextPosition): string;
    function HasWordBetween(AFirst, ALast: Integer; const AWord: string): Boolean;
    procedure CollectOverrides(AFrom: Integer; var ALines, ANames: TArray<string>);
    procedure DescribeStatement(AIndex: Integer; var AUsage: TQueryUsage);
    procedure DescribeInherit(AIndex: Integer; var AUsage: TQueryUsage);
  public
    constructor Create(const AName: string; const ATokens: TTokens; const ASymbols: TArray<TIndexSymbol>);
    destructor Destroy; override;
    function IsUsage(AIndex: Integer): Boolean;
    function UsageAt(AIndex: Integer): TQueryUsage;
  end;

function PositionKey(const APosition: TTextPosition): Int64;
begin
  Result := Int64(APosition.Line) shl 32 + APosition.Character;
end;

function ComparePositions(const ALeft, ARight: TTextPosition): Integer;
begin
  Result := CompareValue(PositionKey(ALeft), PositionKey(ARight));
end;

{ TQueryUsage }

function TQueryUsage.KindName: string;
begin
  Result := cKindNames[Kind];
end;

{ TUsageScan }

/// <summary>Klammertiefe je Token; "(" und "[" stehen auf der Tiefe davor, ")" und "]" auf der danach.</summary>
function DepthsOf(const ATokens: TTokens): TArray<Integer>;
var
  mIndex, mDepth: Integer;
begin
  SetLength(Result, Length(ATokens));
  mDepth := 0;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].IsSymbol(')') or ATokens[mIndex].IsSymbol(']') then
    begin
      mDepth := Max(0, mDepth - 1);
    end;
    Result[mIndex] := mDepth;
    if ATokens[mIndex].IsSymbol('(') or ATokens[mIndex].IsSymbol('[') then
    begin
      Inc(mDepth);
    end;
  end;
end;

/// <summary>Routinen mit Rumpf: im implementation-Teil (in Programmen alle).</summary>
function BodyRoutines(const ATokens: TTokens; const ASymbols: TArray<TIndexSymbol>): TArray<TIndexSymbol>;
var
  mStart: TTextPosition;
  mToken: TPascalToken;
  mSymbol: TIndexSymbol;
begin
  mStart := Default(TTextPosition);
  for mToken in ATokens do
  begin
    if mToken.IsKeyword('implementation') then
    begin
      mStart := mToken.StartPos;
      Break;
    end;
  end;
  Result := nil;
  for mSymbol in ASymbols do
  begin
    if (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine]) and
      (mSymbol.FileName = '') and (ComparePositions(mSymbol.Range.StartPos, mStart) >= 0) then
    begin
      Result := Result + [mSymbol];
    end;
  end;
end;

constructor TUsageScan.Create(const AName: string; const ATokens: TTokens; const ASymbols: TArray<TIndexSymbol>);
var
  mSymbol: TIndexSymbol;
begin
  inherited Create;
  FName := AName;
  FTokens := ATokens;
  FDepth := DepthsOf(ATokens);
  FDeclared := TDictionary<Int64, Boolean>.Create;
  for mSymbol in ASymbols do
  begin
    if SameText(mSymbol.Name, AName) and (mSymbol.FileName = '') then
    begin
      FDeclared.AddOrSetValue(PositionKey(mSymbol.SelectionRange.StartPos), True);
    end;
  end;
  FRoutines := BodyRoutines(ATokens, ASymbols);
end;

destructor TUsageScan.Destroy;
begin
  FDeclared.Free;
  inherited;
end;

function TUsageScan.IsWord(AIndex: Integer; const AWords: array of string): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FTokens)) and
    (FTokens[AIndex].Kind in [TPascalTokenKind.Keyword, TPascalTokenKind.Identifier]) and
    MatchText(FTokens[AIndex].Text, AWords);
end;

function TUsageScan.IsSymbolAt(AIndex: Integer; const ASymbol: string): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FTokens)) and FTokens[AIndex].IsSymbol(ASymbol);
end;

/// <summary>Erstes Token vor AIndex, das nicht zu einem Namen mit Punkten, Kommas und Typargumenten gehört.
/// </summary>
function TUsageScan.SkipNameBack(AIndex: Integer): Integer;
begin
  Result := AIndex - 1;
  while (Result >= 0) and ((FTokens[Result].Kind = TPascalTokenKind.Identifier) or IsSymbolAt(Result, '.') or
    IsSymbolAt(Result, ',') or IsSymbolAt(Result, '<') or IsSymbolAt(Result, '>')) do
  begin
    Dec(Result);
  end;
end;

function TUsageScan.InRoutineHeader(AIndex: Integer): Boolean;
begin
  Result := IsWord(SkipNameBack(AIndex), cHeaderWords);
end;

function TUsageScan.IsInherit(AIndex: Integer): Boolean;
var
  mOpen: Integer;
begin
  mOpen := SkipNameBack(AIndex);
  Result := IsSymbolAt(mOpen, '(') and IsWord(mOpen - 1, ['class', 'interface', 'object', 'dispinterface']);
end;

/// <summary>Steht der Name AIndex vor ":" in einer Deklaration (var, const, Parameter, Feld) statt als Marke
/// einer case-Anweisung?</summary>
function TUsageScan.IsDeclarationName(AIndex: Integer): Boolean;
var
  mIndex, mBlocks: Integer;
begin
  if not IsSymbolAt(AIndex + 1, ':') then
  begin
    Exit(False);
  end;
  mBlocks := 0;
  mIndex := AIndex - 1;
  while (mIndex >= 0) and (AIndex - mIndex < cMaxLookBack) do
  begin
    if IsWord(mIndex, ['end']) then
    begin
      Inc(mBlocks);
    end
    else if (mBlocks > 0) and IsWord(mIndex, ['begin', 'case', 'try', 'record', 'asm']) then
    begin
      Dec(mBlocks);
    end
    else if (mBlocks = 0) and IsWord(mIndex, ['of']) and
      not IsWord(mIndex - 1, ['array', 'set', 'class', 'file', 'procedure', 'function']) then
    begin
      Exit(False);
    end
    else if (mBlocks = 0) and (IsWord(mIndex, cDeclarationWords) or IsSymbolAt(mIndex, '(')) then
    begin
      Exit(True);
    end;
    Dec(mIndex);
  end;
  Result := True;
end;

function TUsageScan.IsUsage(AIndex: Integer): Boolean;
var
  mToken: TPascalToken;
begin
  mToken := FTokens[AIndex];
  Result := (mToken.Kind = TPascalTokenKind.Identifier) and SameText(TPascalLexer.PlainName(mToken.Text), FName) and
    not FDeclared.ContainsKey(PositionKey(mToken.StartPos)) and not InRoutineHeader(AIndex) and
    not IsDeclarationName(AIndex);
end;

/// <summary>Anweisung aus dem Namen allein (Aufruf ohne Klammern)?</summary>
function TUsageScan.IsStatementCall(AIndex: Integer): Boolean;
begin
  Result := (IsSymbolAt(AIndex - 1, ';') or IsWord(AIndex - 1, ['begin', 'then', 'do', 'else', 'try', 'finally',
    'except', 'repeat'])) and (IsSymbolAt(AIndex + 1, ';') or IsWord(AIndex + 1, cEndWordsExcluded));
end;

function TUsageScan.KindAt(AIndex: Integer): TQueryUsageKind;
begin
  if IsInherit(AIndex) then
  begin
    Result := TQueryUsageKind.Inherit;
  end
  else if IsSymbolAt(AIndex + 1, ':=') then
  begin
    Result := TQueryUsageKind.Assign;
  end
  else if IsSymbolAt(AIndex + 1, '(') or IsStatementCall(AIndex) then
  begin
    Result := TQueryUsageKind.Call;
  end
  else if IsSymbolAt(AIndex + 1, '.') then
  begin
    Result := TQueryUsageKind.Member;
  end
  else if IsSymbolAt(AIndex - 1, ':') or IsSymbolAt(AIndex - 1, '<') or IsWord(AIndex - 1, ['is', 'as', 'of']) then
  begin
    Result := TQueryUsageKind.TypeRef;
  end
  else
  begin
    Result := TQueryUsageKind.Read;
  end;
end;

/// <summary>Erstes Token der Anweisung um AIndex: nach ";" bzw. einem Wort aus cStartWords auf derselben
/// Klammertiefe; ";" in Parameterlisten trennt nicht. Höchstens cMaxExampleLines Zeilen vor der Stelle.</summary>
function TUsageScan.StatementFirst(AIndex: Integer): Integer;
var
  mMinLine, mDepth: Integer;
begin
  mMinLine := FTokens[AIndex].StartPos.Line - TQueryUsages.cMaxExampleLines + 1;
  mDepth := FDepth[AIndex];
  Result := AIndex;
  while (Result > 0) and (FTokens[Result - 1].StartPos.Line >= mMinLine) do
  begin
    if (FDepth[Result - 1] <= mDepth) and IsWord(Result - 1, cStartWords) then
    begin
      Break;
    end;
    if IsSymbolAt(Result - 1, ';') and ((FDepth[Result - 1] = 0) or (FDepth[Result - 1] < mDepth)) then
    begin
      Break;
    end;
    Dec(Result);
  end;
end;

/// <summary>Letztes Token der Anweisung ab AIndex: bis ";" (eingeschlossen) bzw. then, do, of oder vor end, else
/// und Ähnlichem; höchstens cMaxExampleLines Zeilen ab AFirst.</summary>
function TUsageScan.StatementLast(AIndex, AFirst: Integer): Integer;
var
  mMaxLine, mDepth: Integer;
begin
  mMaxLine := FTokens[AFirst].StartPos.Line + TQueryUsages.cMaxExampleLines - 1;
  mDepth := FDepth[AIndex];
  Result := AIndex;
  while (Result < High(FTokens)) and (FTokens[Result + 1].StartPos.Line <= mMaxLine) do
  begin
    if (FDepth[Result + 1] <= mDepth) and IsWord(Result + 1, cEndWordsExcluded) then
    begin
      Break;
    end;
    Inc(Result);
    if (FDepth[Result] <= mDepth) and IsWord(Result, cEndWordsIncluded) then
    begin
      Break;
    end;
    if IsSymbolAt(Result, ';') and ((FDepth[Result] = 0) or (FDepth[Result] < mDepth)) then
    begin
      Break;
    end;
  end;
end;

/// <summary>Die Klammer, die die Vorfahrenliste um AIndex schließt; AIndex, wenn sie fehlt.</summary>
function TUsageScan.HeaderLast(AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result < High(FTokens)) and not (IsSymbolAt(Result, ')') and (FDepth[Result] < FDepth[AIndex])) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Ende der Methodendeklaration ab AIndex samt Direktiven (procedure Foo; override;).</summary>
function TUsageScan.MemberLast(AIndex: Integer): Integer;
begin
  Result := AIndex;
  repeat
    Inc(Result);
    while (Result < High(FTokens)) and not (IsSymbolAt(Result, ';') and (FDepth[Result] = FDepth[AIndex])) do
    begin
      Inc(Result);
    end;
  until not IsWord(Result + 1, cDirectives);
end;

function TUsageScan.NormalToken(AIndex, AUsage: Integer): string;
var
  mToken: TPascalToken;
begin
  mToken := FTokens[AIndex];
  case mToken.Kind of
    TPascalTokenKind.Keyword:
      Result := LowerCase(mToken.Text);
    TPascalTokenKind.Identifier:
      if (AIndex = AUsage) or IsSymbolAt(AIndex - 1, '.') or
        (IsSymbolAt(AIndex + 1, '(') and not IsWord(AIndex - 1, cHeaderWords)) then
      begin
        Result := mToken.Text;
      end
      else
      begin
        Result := '_';
      end;
    TPascalTokenKind.StringLiteral:
      Result := '''_''';
    TPascalTokenKind.Number:
      Result := '0';
    TPascalTokenKind.CharLiteral:
      Result := '#0';
  else
    Result := mToken.Text;
  end;
end;

function TUsageScan.Normalized(AFirst, ALast, AUsage: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := AFirst to ALast do
  begin
    if (mIndex > AFirst) and (PositionKey(FTokens[mIndex].StartPos) <> PositionKey(FTokens[mIndex - 1].EndPos)) then
    begin
      Result := Result + ' ';
    end;
    Result := Result + NormalToken(mIndex, AUsage);
  end;
end;

/// <summary>Token AFirst bis ALast wie geschrieben, je Quelltextzeile eine Zeile; eingerückt relativ zu AFirst.
/// </summary>
function TUsageScan.Rendered(AFirst, ALast: Integer): TArray<string>;
var
  mIndex, mBase, mLine: Integer;
  mText: string;
  mToken: TPascalToken;
begin
  Result := nil;
  mBase := FTokens[AFirst].StartPos.Character;
  mLine := FTokens[AFirst].StartPos.Line;
  mText := '';
  for mIndex := AFirst to ALast do
  begin
    mToken := FTokens[mIndex];
    if mToken.StartPos.Line <> mLine then
    begin
      Result := Result + [mText];
      mText := StringOfChar(' ', Max(0, mToken.StartPos.Character - mBase));
      mLine := mToken.StartPos.Line;
    end
    else if mIndex > AFirst then
    begin
      mText := mText + StringOfChar(' ', Max(Ord(FTokens[mIndex - 1].EndPos.Line <> mLine),
        mToken.StartPos.Character - FTokens[mIndex - 1].EndPos.Character));
    end;
    mText := mText + mToken.Text;
  end;
  Result := Result + [mText];
end;

function TUsageScan.RoutineAt(const APosition: TTextPosition): string;
var
  mSymbol: TIndexSymbol;
  mBest: TTextPosition;
begin
  Result := '';
  mBest := Default(TTextPosition);
  for mSymbol in FRoutines do
  begin
    if (ComparePositions(mSymbol.Range.StartPos, APosition) <= 0) and
      (ComparePositions(APosition, mSymbol.Range.EndPos) < 0) and
      ((Result = '') or (ComparePositions(mSymbol.Range.StartPos, mBest) > 0)) then
    begin
      Result := mSymbol.QualifiedName;
      mBest := mSymbol.Range.StartPos;
    end;
  end;
end;

procedure TUsageScan.DescribeStatement(AIndex: Integer; var AUsage: TQueryUsage);
var
  mFirst, mLast: Integer;
begin
  mFirst := StatementFirst(AIndex);
  mLast := StatementLast(AIndex, mFirst);
  AUsage.Pattern := Normalized(mFirst, mLast, AIndex);
  AUsage.Example := string.Join(sLineBreak, Rendered(mFirst, mLast));
end;

function TUsageScan.HasWordBetween(AFirst, ALast: Integer; const AWord: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := AFirst to ALast do
  begin
    if IsWord(mIndex, [AWord]) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Methoden mit override im Rumpf der Klasse ab AFrom bis zu ihrem end: Zeilen eingerückt nach ALines,
/// Namen nach ANames.</summary>
procedure TUsageScan.CollectOverrides(AFrom: Integer; var ALines, ANames: TArray<string>);
var
  mIndex, mMember: Integer;
  mLine: string;
begin
  mIndex := AFrom;
  while (mIndex <= High(FTokens)) and not IsWord(mIndex, ['end']) do
  begin
    if IsWord(mIndex, cMemberWords) then
    begin
      mMember := mIndex - Ord(IsWord(mIndex - 1, ['class']));
      mIndex := MemberLast(mIndex);
      if HasWordBetween(mMember, mIndex, 'override') then
      begin
        ANames := ANames + [FTokens[Min(mMember + 1 + Ord(IsWord(mMember, ['class'])), High(FTokens))].Text];
        for mLine in Rendered(mMember, mIndex) do
        begin
          ALines := ALines + ['  ' + mLine];
        end;
      end;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Klassenkopf bis zur schließenden Klammer, dazu die Methoden mit override bis zum end der Klasse.
/// </summary>
procedure TUsageScan.DescribeInherit(AIndex: Integer; var AUsage: TQueryUsage);
var
  mFirst, mLast: Integer;
  mLines, mOverrides: TArray<string>;
begin
  mFirst := StatementFirst(AIndex);
  mLast := HeaderLast(AIndex);
  mLines := Rendered(mFirst, mLast);
  mOverrides := nil;
  if not IsSymbolAt(mLast + 1, ';') then
  begin
    CollectOverrides(mLast + 1, mLines, mOverrides);
  end;
  if Length(mLines) > TQueryUsages.cMaxExampleLines then
  begin
    SetLength(mLines, TQueryUsages.cMaxExampleLines);
  end;
  TArray.Sort<string>(mOverrides);
  AUsage.Pattern := Normalized(mFirst, mLast, AIndex);
  if mOverrides <> nil then
  begin
    AUsage.Pattern := AUsage.Pattern + ' override ' + string.Join(', ', mOverrides);
  end;
  AUsage.Example := string.Join(sLineBreak, mLines);
end;

function TUsageScan.UsageAt(AIndex: Integer): TQueryUsage;
var
  mToken: TPascalToken;
begin
  mToken := FTokens[AIndex];
  Result := Default(TQueryUsage);
  Result.Text := mToken.Text;
  Result.Range := TTextRange.Create(mToken.StartPos, mToken.EndPos);
  Result.Kind := KindAt(AIndex);
  Result.Routine := RoutineAt(mToken.StartPos);
  if Result.Kind = TQueryUsageKind.Inherit then
  begin
    DescribeInherit(AIndex, Result);
  end
  else
  begin
    DescribeStatement(AIndex, Result);
  end;
end;

{ TQueryUsages }

class function TQueryUsages.Find(const AName: string; const ATokens: TArray<TPascalToken>;
  const ASymbols: TArray<TIndexSymbol>): TArray<TQueryUsage>;
var
  mScan: TUsageScan;
  mIndex: Integer;
begin
  Result := nil;
  if AName = '' then
  begin
    Exit;
  end;
  mScan := TUsageScan.Create(AName, ATokens, ASymbols);
  try
    for mIndex := 0 to High(ATokens) do
    begin
      if mScan.IsUsage(mIndex) then
      begin
        Result := Result + [mScan.UsageAt(mIndex)];
      end;
    end;
  finally
    mScan.Free;
  end;
end;

end.
