/// <summary>Fundstellen eines Symbols für die Menge usages der Code-Abfragen (#3924) aus den Token der Units und dem
/// Index.</summary>
/// <remarks>
/// Stellen, an denen ein Symbol verwendet wird, für die Menge usages der Code-Abfragen (#3924). Gelesen werden die
/// Token einer Unit (ohne Kommentare und Direktiven) und ihre Symbole aus dem Index; eine zweite Datenhaltung gibt es
/// nicht.
///
/// - Stelle: jeder Bezeichner mit dem Kurznamen des Symbols (ohne Groß-/Kleinschreibung) außer der Deklaration
///   selbst (Symbole des Index, Namen vor ":" in var-, const- und Parameterlisten, auch in „A, B: T“) und den Köpfen
///   der Rümpfe (procedure TFoo.Bar). Marken einer case-Anweisung, Feldnamen einer Record-Konstanten und Werte mit
///   Breitenangabe (Str(X:0:2, S)) stehen auch vor ":", verwenden den Namen aber.
/// - Art: inherit (Vorfahr in class(…) bzw. interface(…)), assign (links von :=), call (vor "(" oder als Anweisung
///   ohne Klammern, auch hinter „A.B.“), member (vor "."), type (nach dem ":" einer Deklaration, nach is, as und dem
///   of von array, set, file, class, als Typargument in "&lt;…>"), sonst read.
/// - Anweisung: von einem „;“ oder einem Wort wie begin, then, else, private bis zum nächsten „;“, then, do oder of,
///   auch in einer anonymen Methode als Argument. Marke und Zweig einer case-Anweisung zählen einzeln. In
///   Parameterlisten, Argumenten und Konstanten trennt nichts, sie gehören ganz dazu.
/// - Muster (Stufe 1): die Anweisung um die Stelle mit Platzhaltern: "_" für Namen außer dem Symbol, Mitgliedern nach
///   "." und gerufenen Routinen, '_' für Texte, 0 für Zahlen. Bei inherit der Klassenkopf und die überschriebenen
///   Methoden ohne die geschachtelter Typen.
/// - Beispiel: die Anweisung wie geschrieben, bei inherit der Klassenkopf mit den Methoden mit override; höchstens
///   cMaxExampleLines Zeilen.
/// - Routine: die Routine im implementation-Teil, in deren Rumpf die Stelle steht; '' außerhalb.</remarks>
unit Atlas.Common.Query.Internals.Engine.Usages;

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
  cHeaderWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'operator');
  /// <summary>Wörter, nach denen im Code eine Anweisung beginnt.</summary>
  cCodeWords: array[0..9] of string = ('begin', 'then', 'do', 'else', 'try', 'finally', 'except', 'repeat',
    'initialization', 'finalization');
  /// <summary>Wörter, nach denen eine Deklaration beginnt.</summary>
  cDeclarationWords: array[0..11] of string = ('type', 'var', 'const', 'threadvar', 'resourcestring', 'interface',
    'implementation', 'uses', 'private', 'protected', 'public', 'published');
  /// <summary>Wörter, mit denen eine Anweisung endet (sie selbst gehört dazu); ebenso das of von case.</summary>
  cEndWordsIncluded: array[0..1] of string = ('then', 'do');
  /// <summary>Wörter, vor denen eine Anweisung endet.</summary>
  cEndWordsExcluded: array[0..4] of string = ('end', 'else', 'until', 'except', 'finally');
  /// <summary>Wörter, die Deklarationen ohne eigenes end einleiten.</summary>
  cSectionWords: array[0..4] of string = ('var', 'const', 'type', 'threadvar', 'resourcestring');
  cBlockWords: array[0..2] of string = ('begin', 'try', 'asm');
  cTypeWords: array[0..4] of string = ('class', 'record', 'object', 'interface', 'dispinterface');
  /// <summary>Zusätze zwischen class bzw. record und der Vorfahrenliste.</summary>
  cHeadWords: array[0..2] of string = ('abstract', 'sealed', 'helper');
  cDirectives: array[0..14] of string = ('override', 'overload', 'virtual', 'dynamic', 'abstract', 'reintroduce',
    'final', 'inline', 'static', 'stdcall', 'cdecl', 'register', 'safecall', 'message', 'deprecated');
  cMemberWords: array[0..3] of string = ('procedure', 'function', 'constructor', 'destructor');

type
  TTokens = TArray<TPascalToken>;

  /// <summary>Was ein Token öffnet.</summary>
  TNestingKind = (
    /// <summary>"(" bzw. "[" bis zur schließenden Klammer.</summary>
    Bracket,
    /// <summary>begin, try, asm und das of einer case-Anweisung bis end.</summary>
    Block,
    /// <summary>Rumpf eines Typs ab dem letzten Token seines Kopfs bis end.</summary>
    Body,
    /// <summary>Deklarationen ohne eigenes end (cSectionWords) und das of im varianten Teil eines Records; keine
    /// eigene Ebene.</summary>
    Section);
  TNestingKinds = set of TNestingKind;

  /// <summary>Bedeutung eines Tokens für die Verschachtelung; None für alle übrigen.</summary>
  TNestingRole = (None, BracketOpen, BracketClose, Semicolon, BlockWord, EndWord, TypeWord, SectionWord, OfWord,
    ImplementationWord);

  TNesting = record
    Kind: TNestingKind;
    /// <summary>Token, das geöffnet hat.</summary>
    Opener: Integer;
    /// <summary>Ebene der Token darin.</summary>
    Level: Integer;
  end;

  /// <summary>Was vor einem ":" steht: der Name einer Deklaration, die Marke eines Zweigs von case oder ein Wert (Feld
  /// einer Record-Konstanten, Wert mit Breitenangabe).</summary>
  TColonRole = (Declaration, CaseLabel, Value);

  /// <summary>Token einer Unit mit ihrer Verschachtelung aus einem Durchlauf. Gelesen wird auch Code in nicht geltenden
  /// Zweigen von {$IFDEF}; fehlt dadurch ein Ende, stimmen die Ebenen ab dem nächsten Routinenkopf wieder.</summary>
  TNestedTokens = class
  private
    FNesting: TList<TNesting>;
    /// <summary>Bedeutung der reservierten Wörter in Kleinbuchstaben.</summary>
    FRoles: TDictionary<string, TNestingRole>;
    /// <summary>Token, nach dem der Rumpf des zuletzt gelesenen Typkopfs beginnt; -1 ohne.</summary>
    FBodyAt: Integer;
    procedure AddRole(ARole: TNestingRole; const AWords: array of string);
    function RoleOf(const AToken: TPascalToken): TNestingRole;
    procedure Nest;
    procedure Open(AKind: TNestingKind; AIndex: Integer);
    /// <summary>Öffnet den Block einer case-Anweisung ab ihrem of bzw. den varianten Teil eines Records.</summary>
    procedure OpenCase(AIndex: Integer);
    /// <summary>Öffnet, was mit dem Token AIndex der Bedeutung ARole beginnt.</summary>
    procedure OpenAt(AIndex: Integer; ARole: TNestingRole);
    /// <summary>Schließt den innersten Eintrag, wenn er von einer der Arten AKinds ist, und die der Arten AThrough
    /// darin; sein Token, sonst -1.</summary>
    function Close(AKinds, AThrough: TNestingKinds): Integer;
    /// <summary>Schließt, was das Token AIndex der Bedeutung ARole beendet; das Token, das eine Klammer bzw. ein end
    /// geöffnet hat, sonst -1.</summary>
    function CloseAt(AIndex: Integer; ARole: TNestingRole): Integer;
    procedure CloseAtSemicolon(AIndex: Integer);
    /// <summary>Letztes Token des Kopfs eines Typs ab class, record …; -1, wenn kein Rumpf folgt (class;, class of,
    /// class procedure, Bedingung &lt;T: record>, of object).</summary>
    function HeadLast(AIndex: Integer): Integer;
  protected
    FTokens: TTokens;
    /// <summary>Ebene je Token; öffnende und schließende Token stehen selbst auf der äußeren.</summary>
    FLevel: TArray<Integer>;
    /// <summary>Token, das die Ebene bzw. den Abschnitt um ein Token geöffnet hat, -1 außerhalb; bei schließenden
    /// Token das zugehörige öffnende.</summary>
    FOpener: TArray<Integer>;
    function IsWord(AIndex: Integer; const AWords: array of string): Boolean;
    function IsSymbolAt(AIndex: Integer; const ASymbol: string): Boolean;
    function IsOneOf(AIndex: Integer; const ASymbols: array of string): Boolean;
    function IsBracket(AIndex: Integer): Boolean;
    /// <summary>Trennen „;“ und Wörter wie then auf der Ebene des Tokens AIndex Anweisungen? In Klammern nicht, außer im
    /// Rumpf einer anonymen Methode darin.</summary>
    function IsStatementLevel(AIndex: Integer): Boolean;
    function SkipNameBack(AIndex: Integer): Integer;
    function InRoutineHeader(AIndex: Integer): Boolean;
    /// <summary>Klammer einer Parameterliste: "(" nach einem Routinenkopf, "[" nach dem Namen einer Property.</summary>
    function IsParameterBracket(AIndex: Integer): Boolean;
    /// <summary>Gehört das of zu einer case-Anweisung (nicht zu array, set, file, class oder „of object“)?</summary>
    function IsCaseOf(AIndex: Integer): Boolean;
    function ColonRole(AIndex: Integer): TColonRole;
    function IsCaseColon(AIndex: Integer): Boolean;
    function DesignatorFirst(AIndex: Integer): Integer;
    function AngleFrom(AIndex, AStep: Integer): Integer;
    function IsTypeArgument(AIndex: Integer): Boolean;
  public
    constructor Create(const ATokens: TTokens);
    destructor Destroy; override;
  end;

  /// <summary>Suche in einer Unit: verschachtelte Token und Deklarationen des gesuchten Namens.</summary>
  TUsageScan = class(TNestedTokens)
  private
    FName: string;
    FDeclared: TDictionary<Int64, Boolean>;
    FRoutines: TArray<TIndexSymbol>;
    function IsInherit(AIndex: Integer): Boolean;
    function IsDeclarationName(AIndex: Integer): Boolean;
    function IsStatementCall(AIndex, AFirst: Integer): Boolean;
    function KindAt(AIndex: Integer): TQueryUsageKind;
    function IsStartWord(AIndex: Integer): Boolean;
    function StartsAfter(AIndex, AInner: Integer): Boolean;
    function EndsBefore(AIndex, AInner, AUsage: Integer): Boolean;
    function EndsWith(AIndex, AInner: Integer): Boolean;
    function StatementFirst(AIndex: Integer): Integer;
    function StatementLast(AIndex, AFirst: Integer): Integer;
    function HeaderLast(AIndex: Integer): Integer;
    function MemberLast(AIndex: Integer): Integer;
    function NormalToken(AIndex, AUsage: Integer): string;
    function Normalized(AFirst, ALast, AUsage: Integer): string;
    function Rendered(AFirst, ALast: Integer): TArray<string>;
    function RoutineAt(const APosition: TTextPosition): string;
    function HasWordBetween(AFirst, ALast: Integer; const AWord: string): Boolean;
    function CollectOverride(AIndex: Integer; var ALines, ANames: TArray<string>): Integer;
    procedure CollectOverrides(AHead: Integer; var ALines, ANames: TArray<string>);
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

{ TNestedTokens }

constructor TNestedTokens.Create(const ATokens: TTokens);
begin
  inherited Create;
  FTokens := ATokens;
  FBodyAt := -1;
  FNesting := TList<TNesting>.Create;
  FRoles := TDictionary<string, TNestingRole>.Create(32);
  AddRole(TNestingRole.BlockWord, cBlockWords);
  AddRole(TNestingRole.EndWord, ['end']);
  AddRole(TNestingRole.TypeWord, cTypeWords);
  AddRole(TNestingRole.SectionWord, cSectionWords);
  AddRole(TNestingRole.OfWord, ['of']);
  AddRole(TNestingRole.ImplementationWord, ['implementation']);
  Nest;
end;

destructor TNestedTokens.Destroy;
begin
  FRoles.Free;
  FNesting.Free;
  inherited;
end;

procedure TNestedTokens.AddRole(ARole: TNestingRole; const AWords: array of string);
var
  mWord: string;
begin
  for mWord in AWords do
  begin
    FRoles.Add(mWord, ARole);
  end;
end;

function TNestedTokens.RoleOf(const AToken: TPascalToken): TNestingRole;
begin
  Result := TNestingRole.None;
  if AToken.Kind = TPascalTokenKind.Keyword then
  begin
    if not FRoles.TryGetValue(LowerCase(AToken.Text), Result) then
    begin
      Result := TNestingRole.None;
    end;
  end
  else if AToken.IsSymbol('(') or AToken.IsSymbol('[') then
  begin
    Result := TNestingRole.BracketOpen;
  end
  else if AToken.IsSymbol(')') or AToken.IsSymbol(']') then
  begin
    Result := TNestingRole.BracketClose;
  end
  else if AToken.IsSymbol(';') then
  begin
    Result := TNestingRole.Semicolon;
  end;
end;

procedure TNestedTokens.Nest;
var
  mIndex: Integer;
  mRole: TNestingRole;
begin
  SetLength(FLevel, Length(FTokens));
  SetLength(FOpener, Length(FTokens));
  for mIndex := 0 to High(FTokens) do
  begin
    mRole := RoleOf(FTokens[mIndex]);
    FOpener[mIndex] := CloseAt(mIndex, mRole);
    if FNesting.Count > 0 then
    begin
      FLevel[mIndex] := FNesting.Last.Level;
      if FOpener[mIndex] < 0 then
      begin
        FOpener[mIndex] := FNesting.Last.Opener;
      end;
    end;
    OpenAt(mIndex, mRole);
    if mIndex = FBodyAt then
    begin
      Open(TNestingKind.Body, mIndex);
    end;
  end;
end;

procedure TNestedTokens.Open(AKind: TNestingKind; AIndex: Integer);
var
  mNesting: TNesting;
begin
  mNesting.Kind := AKind;
  mNesting.Opener := AIndex;
  mNesting.Level := Ord(AKind <> TNestingKind.Section);
  if AKind = TNestingKind.Section then
  begin
    Close([TNestingKind.Section], []);
  end;
  if FNesting.Count > 0 then
  begin
    Inc(mNesting.Level, FNesting.Last.Level);
  end;
  FNesting.Add(mNesting);
end;

procedure TNestedTokens.OpenCase(AIndex: Integer);
var
  mTop: Integer;
begin
  mTop := FNesting.Count - 1;
  if (mTop >= 0) and (FNesting[mTop].Kind = TNestingKind.Section) then
  begin
    Dec(mTop);
  end;
  // Der variante Teil endet mit dem end seines Records.
  if (mTop >= 0) and (FNesting[mTop].Kind = TNestingKind.Body) then
  begin
    Open(TNestingKind.Section, AIndex);
  end
  else
  begin
    Open(TNestingKind.Block, AIndex);
  end;
end;

procedure TNestedTokens.OpenAt(AIndex: Integer; ARole: TNestingRole);
begin
  case ARole of
    TNestingRole.BracketOpen:
      Open(TNestingKind.Bracket, AIndex);
    TNestingRole.BlockWord:
      Open(TNestingKind.Block, AIndex);
    TNestingRole.TypeWord:
      FBodyAt := HeadLast(AIndex);
    TNestingRole.SectionWord:
      // const und var vor einem Parameter leiten keinen Abschnitt ein.
      if not IsParameterBracket(FOpener[AIndex]) then
      begin
        Open(TNestingKind.Section, AIndex);
      end;
    TNestingRole.OfWord:
      if IsCaseOf(AIndex) then
      begin
        OpenCase(AIndex);
      end;
  else
    // Alle anderen Token schließen etwas oder bedeuten nichts.
  end;
end;

function TNestedTokens.Close(AKinds, AThrough: TNestingKinds): Integer;
var
  mTop: Integer;
begin
  mTop := FNesting.Count - 1;
  while (mTop >= 0) and (FNesting[mTop].Kind in AThrough) do
  begin
    Dec(mTop);
  end;
  if (mTop < 0) or not (FNesting[mTop].Kind in AKinds) then
  begin
    Exit(-1);
  end;
  Result := FNesting[mTop].Opener;
  FNesting.DeleteRange(mTop, FNesting.Count - mTop);
end;

function TNestedTokens.CloseAt(AIndex: Integer; ARole: TNestingRole): Integer;
begin
  Result := -1;
  case ARole of
    TNestingRole.BracketClose:
      Result := Close([TNestingKind.Bracket], [TNestingKind.Block, TNestingKind.Body, TNestingKind.Section]);
    TNestingRole.EndWord:
      Result := Close([TNestingKind.Block, TNestingKind.Body], [TNestingKind.Section]);
    TNestingRole.Semicolon:
      CloseAtSemicolon(AIndex);
    TNestingRole.BlockWord:
      // Der Rumpf beendet die Deklarationen davor.
      Close([TNestingKind.Section], []);
    TNestingRole.ImplementationWord:
      FNesting.Clear;
  else
    // Alle anderen Token öffnen etwas oder bedeuten nichts.
  end;
end;

procedure TNestedTokens.CloseAtSemicolon(AIndex: Integer);
begin
  // Eine Variable mitten im Code („var X := 1;“) reicht bis zu ihrem „;“, danach stehen wieder Anweisungen.
  if (FNesting.Count > 1) and (FNesting[FNesting.Count - 2].Kind = TNestingKind.Block) then
  begin
    Close([TNestingKind.Section], []);
  end;
  // Hinter „;“ beginnt eine Routine nur außerhalb von Klammern und Rümpfen: Was dort noch offen ist, stammt aus
  // zwei Fassungen unter {$IFDEF} mit nur einem Ende.
  if IsWord(AIndex + 1, cMemberWords) or (IsWord(AIndex + 1, ['class']) and IsWord(AIndex + 2, cHeaderWords)) then
  begin
    while (FNesting.Count > 0) and (FNesting.Last.Kind <> TNestingKind.Body) do
    begin
      FNesting.Delete(FNesting.Count - 1);
    end;
  end;
end;

function TNestedTokens.HeadLast(AIndex: Integer): Integer;
begin
  // Hinter of steht ein Rumpf in „array of record … end“, nicht aber in „procedure of object“.
  if not IsOneOf(AIndex - 1, ['=', ':']) and not IsWord(AIndex - 1, ['packed']) and
    not (IsWord(AIndex - 1, ['of']) and IsWord(AIndex, ['record'])) then
  begin
    Exit(-1);
  end;
  Result := AIndex + Ord(IsWord(AIndex + 1, cHeadWords));
  if IsSymbolAt(Result + 1, '(') then
  begin
    while (Result < High(FTokens)) and not IsSymbolAt(Result, ')') do
    begin
      Inc(Result);
    end;
  end;
  if IsWord(Result + 1, ['for']) then
  begin
    Inc(Result, 2);
    while IsSymbolAt(Result + 1, '.') do
    begin
      Inc(Result, 2);
    end;
  end;
  if IsOneOf(Result + 1, [';', ',', '>', ')']) or IsWord(Result + 1, ['of']) then
  begin
    Result := -1;
  end;
end;

function TNestedTokens.IsWord(AIndex: Integer; const AWords: array of string): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FTokens)) and
    (FTokens[AIndex].Kind in [TPascalTokenKind.Keyword, TPascalTokenKind.Identifier]) and
    MatchText(FTokens[AIndex].Text, AWords);
end;

function TNestedTokens.IsSymbolAt(AIndex: Integer; const ASymbol: string): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FTokens)) and FTokens[AIndex].IsSymbol(ASymbol);
end;

function TNestedTokens.IsOneOf(AIndex: Integer; const ASymbols: array of string): Boolean;
var
  mSymbol: string;
begin
  for mSymbol in ASymbols do
  begin
    if IsSymbolAt(AIndex, mSymbol) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TNestedTokens.IsBracket(AIndex: Integer): Boolean;
begin
  Result := IsOneOf(AIndex, ['(', '[']);
end;

function TNestedTokens.IsStatementLevel(AIndex: Integer): Boolean;
begin
  Result := not IsBracket(FOpener[AIndex]);
end;

/// <summary>Erstes Token vor AIndex, das nicht zu einem Namen mit Punkten, Kommas und Typargumenten gehört.
/// </summary>
function TNestedTokens.SkipNameBack(AIndex: Integer): Integer;
begin
  Result := AIndex - 1;
  // operator ist kein reserviertes Wort, nach class aber der Anfang eines Routinenkopfs.
  while (Result >= 0) and ((FTokens[Result].Kind = TPascalTokenKind.Identifier) or
    IsOneOf(Result, ['.', ',', '<', '>'])) and
    not (IsWord(Result, ['operator']) and IsWord(Result - 1, ['class'])) do
  begin
    Dec(Result);
  end;
end;

function TNestedTokens.InRoutineHeader(AIndex: Integer): Boolean;
begin
  Result := IsWord(SkipNameBack(AIndex), cHeaderWords);
end;

function TNestedTokens.IsParameterBracket(AIndex: Integer): Boolean;
begin
  Result := (IsSymbolAt(AIndex, '(') and InRoutineHeader(AIndex)) or
    (IsSymbolAt(AIndex, '[') and IsWord(SkipNameBack(AIndex), ['property']));
end;

function TNestedTokens.IsCaseOf(AIndex: Integer): Boolean;
var
  mBefore: Integer;
begin
  Result := False;
  if IsWord(AIndex, ['of']) and not IsWord(AIndex + 1, ['object']) then
  begin
    mBefore := AIndex - 1;
    if IsSymbolAt(mBefore, ']') then
    begin
      mBefore := FOpener[mBefore] - 1;
    end;
    Result := not IsWord(mBefore, ['array', 'set', 'file', 'class']);
  end;
end;

function TNestedTokens.ColonRole(AIndex: Integer): TColonRole;
var
  mOpener, mHead: Integer;
begin
  mOpener := FOpener[AIndex];
  // Vor dem ":" eines Ergebnistyps steht der Kopf der Routine oder ihre Parameterliste.
  mHead := AIndex;
  if IsOneOf(AIndex - 1, [')', ']']) then
  begin
    mHead := FOpener[AIndex - 1];
  end;
  if InRoutineHeader(mHead) then
  begin
    Result := TColonRole.Declaration;
  end
  else if IsWord(mOpener, ['of']) then
  begin
    Result := TColonRole.CaseLabel;
  end
  // Die Klammer hinter einer Marke enthält die Felder eines varianten Teils.
  else if not IsBracket(mOpener) or IsParameterBracket(mOpener) or IsCaseColon(mOpener - 1) then
  begin
    Result := TColonRole.Declaration;
  end
  else
  begin
    Result := TColonRole.Value;
  end;
end;

function TNestedTokens.IsCaseColon(AIndex: Integer): Boolean;
begin
  Result := IsSymbolAt(AIndex, ':') and (ColonRole(AIndex) = TColonRole.CaseLabel);
end;

/// <summary>Erstes Token des Ausdrucks, zu dem das Mitglied AIndex gehört: A in „A.B[1].Name“, "(" in
/// „(A as T).Name“, inherited in „inherited Name“; AIndex selbst ohne Punkt davor.</summary>
function TNestedTokens.DesignatorFirst(AIndex: Integer): Integer;
var
  mBefore: Integer;
begin
  Result := AIndex;
  while IsSymbolAt(Result - 1, '.') do
  begin
    mBefore := Result - 2;
    while IsOneOf(mBefore, [')', ']', '^']) do
    begin
      if not IsSymbolAt(mBefore, '^') then
      begin
        mBefore := FOpener[mBefore];
      end;
      Dec(mBefore);
    end;
    Result := mBefore;
    if (mBefore < 0) or (FTokens[mBefore].Kind <> TPascalTokenKind.Identifier) then
    begin
      Inc(Result);
    end;
  end;
  Dec(Result, Ord(IsWord(Result - 1, ['inherited'])));
end;

/// <summary>Von AIndex in Schritten AStep (-1 bzw. 1) über Namen und Typargumente bis zum "&lt;" bzw. ">", das sie
/// einschließt; -1, wenn vorher etwas steht, das in Typargumenten nicht vorkommt.</summary>
function TNestedTokens.AngleFrom(AIndex, AStep: Integer): Integer;
const
  cAngles: array[Boolean] of string = ('<', '>');
var
  mNested: Integer;
begin
  mNested := 0;
  Result := AIndex + AStep;
  while IsOneOf(Result, ['.', ',', '<', '>']) or IsWord(Result, ['string']) or
    ((Result >= 0) and (Result <= High(FTokens)) and (FTokens[Result].Kind = TPascalTokenKind.Identifier)) do
  begin
    if IsSymbolAt(Result, cAngles[AStep < 0]) then
    begin
      Inc(mNested);
    end
    else if IsSymbolAt(Result, cAngles[AStep > 0]) then
    begin
      if mNested = 0 then
      begin
        Exit;
      end;
      Dec(mNested);
    end;
    Inc(Result, AStep);
  end;
  Result := -1;
end;

/// <summary>Steht der Name in „&lt;…>“ als Typargument? „Tu(A &lt; B, C > D)“ sind zwei Vergleiche: In Klammern
/// folgt auf Typargumente kein Operand.</summary>
function TNestedTokens.IsTypeArgument(AIndex: Integer): Boolean;
var
  mLast: Integer;
begin
  mLast := AngleFrom(AIndex, 1);
  Result := (mLast >= 0) and (AngleFrom(AIndex, -1) >= 0) and (IsStatementLevel(AIndex) or (mLast = High(FTokens)) or
    (FTokens[mLast + 1].Kind in [TPascalTokenKind.Keyword, TPascalTokenKind.Symbol]));
end;

{ TUsageScan }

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
  inherited Create(ATokens);
  FName := AName;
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

function TUsageScan.IsInherit(AIndex: Integer): Boolean;
var
  mOpen, mHead: Integer;
begin
  mOpen := FOpener[AIndex];
  mHead := mOpen - 1 - Ord(IsWord(mOpen - 1, cHeadWords));
  // Typargumente des Vorfahren (class(TList<TFoo>)) sind keine Vorfahren.
  Result := IsSymbolAt(mOpen, '(') and IsWord(mHead, ['class', 'interface', 'object', 'dispinterface']) and
    (AngleFrom(AIndex, -1) < 0);
end;

/// <summary>Deklariert der Name AIndex etwas, allein oder in einer Liste „A, B: T“ (var, const, Parameter, Feld)?
/// </summary>
function TUsageScan.IsDeclarationName(AIndex: Integer): Boolean;
var
  mColon: Integer;
begin
  mColon := AIndex + 1;
  while IsSymbolAt(mColon, ',') and (mColon < High(FTokens)) and
    (FTokens[mColon + 1].Kind = TPascalTokenKind.Identifier) do
  begin
    Inc(mColon, 2);
  end;
  Result := IsSymbolAt(mColon, ':') and (ColonRole(mColon) = TColonRole.Declaration);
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

/// <summary>Anweisung nur aus dem Ausdruck AFirst bis AIndex (Aufruf ohne Klammern)?</summary>
function TUsageScan.IsStatementCall(AIndex, AFirst: Integer): Boolean;
begin
  Result := (IsSymbolAt(AFirst - 1, ';') or IsWord(AFirst - 1, cCodeWords) or IsCaseColon(AFirst - 1)) and
    (IsSymbolAt(AIndex + 1, ';') or IsWord(AIndex + 1, cEndWordsExcluded));
end;

function TUsageScan.KindAt(AIndex: Integer): TQueryUsageKind;
var
  mFirst: Integer;
begin
  mFirst := DesignatorFirst(AIndex);
  if IsInherit(AIndex) then
  begin
    Result := TQueryUsageKind.Inherit;
  end
  else if IsSymbolAt(AIndex + 1, ':=') then
  begin
    Result := TQueryUsageKind.Assign;
  end
  else if IsSymbolAt(AIndex + 1, '(') or IsStatementCall(AIndex, mFirst) then
  begin
    Result := TQueryUsageKind.Call;
  end
  else if IsSymbolAt(AIndex + 1, '.') then
  begin
    Result := TQueryUsageKind.Member;
  end
  else if (IsSymbolAt(mFirst - 1, ':') and (ColonRole(mFirst - 1) = TColonRole.Declaration)) or
    IsWord(mFirst - 1, ['is', 'as']) or (IsWord(mFirst - 1, ['of']) and not IsCaseOf(mFirst - 1)) or
    IsTypeArgument(AIndex) then
  begin
    Result := TQueryUsageKind.TypeRef;
  end
  else
  begin
    Result := TQueryUsageKind.Read;
  end;
end;

/// <summary>Beginnt nach dem Wort AIndex eine Anweisung oder Deklaration? Nicht nach interface im Kopf eines Typs mit
/// Vorfahren und nicht nach type in „TA = type TB“.</summary>
function TUsageScan.IsStartWord(AIndex: Integer): Boolean;
begin
  Result := IsWord(AIndex, cCodeWords) or (IsWord(AIndex, cDeclarationWords) and
    not (IsWord(AIndex, ['interface']) and IsSymbolAt(AIndex + 1, '(')) and
    not (IsWord(AIndex, ['type']) and IsSymbolAt(AIndex - 1, '=')));
end;

/// <summary>Beginnt die Anweisung auf der Ebene des Tokens AInner nach dem Token AIndex davor? Was davor schon wieder
/// geschlossen ist, liegt auf einer tieferen Ebene und trennt nicht.</summary>
function TUsageScan.StartsAfter(AIndex, AInner: Integer): Boolean;
begin
  if FLevel[AIndex] < FLevel[AInner] then
  begin
    // Das Token hat die Ebene geöffnet: begin, of oder der Kopf eines Typs. Eine Klammer gehört zur Anweisung.
    Result := not IsBracket(AIndex);
  end
  else
  begin
    Result := (FLevel[AIndex] = FLevel[AInner]) and IsStatementLevel(AInner) and
      (IsSymbolAt(AIndex, ';') or IsStartWord(AIndex) or IsCaseColon(AIndex) or IsCaseOf(AIndex));
  end;
end;

/// <summary>Endet die Anweisung auf der Ebene des Tokens AInner vor dem Token AIndex (end, else …)? Das end einer
/// anonymen Methode, die erst nach der Stelle AUsage beginnt, gehört zur Anweisung.</summary>
function TUsageScan.EndsBefore(AIndex, AInner, AUsage: Integer): Boolean;
begin
  if FLevel[AIndex] < FLevel[AInner] then
  begin
    Result := IsWord(AIndex, ['end']);
  end
  else
  begin
    Result := (FLevel[AIndex] = FLevel[AInner]) and IsStatementLevel(AInner) and IsWord(AIndex, cEndWordsExcluded) and
      not (IsWord(AIndex, ['end']) and (FOpener[AIndex] > AUsage));
  end;
end;

/// <summary>Endet die Anweisung auf der Ebene des Tokens AInner mit dem Token AIndex (";", then, do, of von case, ":"
/// einer Marke)?</summary>
function TUsageScan.EndsWith(AIndex, AInner: Integer): Boolean;
begin
  Result := (FLevel[AIndex] <= FLevel[AInner]) and IsStatementLevel(AInner) and
    (IsSymbolAt(AIndex, ';') or IsWord(AIndex, cEndWordsIncluded) or IsCaseColon(AIndex) or IsCaseOf(AIndex));
end;

/// <summary>Erstes Token der Anweisung um AIndex, höchstens cMaxExampleLines Zeilen vor der Stelle.</summary>
function TUsageScan.StatementFirst(AIndex: Integer): Integer;
var
  mMinLine, mInner: Integer;
begin
  mMinLine := FTokens[AIndex].StartPos.Line - TQueryUsages.cMaxExampleLines + 1;
  mInner := AIndex;
  Result := AIndex;
  while (Result > 0) and (FTokens[Result - 1].StartPos.Line >= mMinLine) and not StartsAfter(Result - 1, mInner) do
  begin
    Dec(Result);
    if FLevel[Result] < FLevel[mInner] then
    begin
      mInner := Result;
    end;
  end;
end;

/// <summary>Letztes Token der Anweisung um AIndex, höchstens cMaxExampleLines Zeilen ab AFirst.</summary>
function TUsageScan.StatementLast(AIndex, AFirst: Integer): Integer;
var
  mMaxLine, mInner: Integer;
begin
  mMaxLine := FTokens[AFirst].StartPos.Line + TQueryUsages.cMaxExampleLines - 1;
  mInner := AIndex;
  Result := AIndex;
  while (Result < High(FTokens)) and (FTokens[Result + 1].StartPos.Line <= mMaxLine) and
    not EndsBefore(Result + 1, mInner, AIndex) do
  begin
    Inc(Result);
    if EndsWith(Result, mInner) then
    begin
      Break;
    end;
    if FLevel[Result] < FLevel[mInner] then
    begin
      mInner := FOpener[Result];
    end;
  end;
end;

/// <summary>Die Klammer, die die Vorfahrenliste um AIndex schließt; AIndex, wenn sie fehlt.</summary>
function TUsageScan.HeaderLast(AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result < High(FTokens)) and not (IsSymbolAt(Result, ')') and (FOpener[Result] = FOpener[AIndex])) do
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
    while (Result < High(FTokens)) and not (IsSymbolAt(Result, ';') and (FLevel[Result] = FLevel[AIndex])) do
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

/// <summary>Trägt die Methode ab AIndex (procedure, function …) ein, wenn sie override hat: Zeilen eingerückt nach
/// ALines, Name nach ANames. Ergebnis ist ihr letztes Token.</summary>
function TUsageScan.CollectOverride(AIndex: Integer; var ALines, ANames: TArray<string>): Integer;
var
  mFirst: Integer;
  mLine: string;
begin
  mFirst := AIndex - Ord(IsWord(AIndex - 1, ['class']));
  Result := MemberLast(AIndex);
  if HasWordBetween(mFirst, Result, 'override') then
  begin
    ANames := ANames + [FTokens[Min(AIndex + 1, High(FTokens))].Text];
    for mLine in Rendered(mFirst, Result) do
    begin
      ALines := ALines + ['  ' + mLine];
    end;
  end;
end;

/// <summary>Methoden mit override im Rumpf der Klasse, deren Vorfahrenliste mit AHead endet; geschachtelte Typen
/// liegen eine Ebene tiefer und zählen nicht.</summary>
procedure TUsageScan.CollectOverrides(AHead: Integer; var ALines, ANames: TArray<string>);
var
  mIndex, mLevel: Integer;
begin
  mLevel := FLevel[AHead];
  mIndex := AHead + 1;
  while (mIndex <= High(FTokens)) and not (IsWord(mIndex, ['end']) and (FLevel[mIndex] <= mLevel)) do
  begin
    if FLevel[mIndex] = mLevel + 1 then
    begin
      if IsWord(mIndex, cMemberWords) then
      begin
        mIndex := CollectOverride(mIndex, ALines, ANames);
      end
      // Ein Typ beginnt im Rumpf nur in einem Abschnitt type. Ohne ihn ist es der zweite Kopf derselben Klasse unter
      // {$IFDEF}, der Rumpf gehört zu beiden.
      else if IsSymbolAt(mIndex, '=') and not IsWord(FOpener[mIndex], cSectionWords) then
      begin
        Inc(mLevel);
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
    CollectOverrides(mLast, mLines, mOverrides);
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
