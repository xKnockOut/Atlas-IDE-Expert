/// <summary>///-Blöcke einer Unit und die Deklarationen dahinter für die XMLDoc-Regeln.</summary>
/// <remarks>
/// ///-Blöcke einer Unit und die Deklarationen dahinter, gemeinsam für die
/// Regeln xmldoc-mismatch (#979) und xmldoc-inheritdoc (#2427): Blöcke aus den
/// Token, erstes Token der Deklaration hinter einem Block, Deklarationen nach
/// Anfangsoffset, umgebender Typ und Name einer Deklaration.
/// </remarks>
unit Rules.Internals.Builtin.XmlDoc.Blocks;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree;

const
  /// <summary>Wörter vor dem Namen einer Routine.</summary>

  cRoutineWords: array[0..5] of string = ('class', 'function', 'procedure', 'constructor', 'destructor', 'operator');


type
  /// <summary>Folge von ///-Zeilen: Inhalt ohne "///", Zeilen mit #10 verbunden.</summary>
  TDocBlock = record
    Xml: string;
    /// <summary>Je Zeile: Anfang im XML (1-basiert), Offset im Dokument (0-basiert) und Dokumentzeile.</summary>
    Starts: TArray<Integer>;
    Offsets: TArray<Integer>;
    Lines: TArray<Integer>;
    Indent: string;
    FirstToken: Integer;
    LastToken: Integer;
    /// <summary>Offset im Dokument zum Zeichen AIndex des XML.</summary>
    function OffsetOf(AIndex: Integer): Integer;
    /// <summary>Zeile des Blocks (ab 0) zum Zeichen AIndex des XML.</summary>
    function RowOf(AIndex: Integer): Integer;
    /// <summary>Steht in der Zeile von AStart vor AStart und in der von AStop ab AStop nur Leerraum?</summary>
    function OwnsLines(AStart, AStop: Integer): Boolean;
  end;

/// <summary>Ist AToken ein ///-Kommentar (nicht ////)?</summary>
function IsDocToken(const AToken: TPascalToken): Boolean;
/// <summary>Alle ///-Blöcke: aufeinanderfolgende Zeilen, in denen der Kommentar das erste Token ist.</summary>
function DocBlocks(const ATokens: TArray<TPascalToken>; const ALines: TArray<string>): TArray<TDocBlock>;
/// <summary>Erstes Token der Deklaration hinter dem Block (Attribute übersprungen); -1 ohne.</summary>
function DeclarationToken(const ATokens: TArray<TPascalToken>; ALast: Integer): Integer;
/// <summary>Routinenköpfe, Properties, Typen, Felder, Konstanten und Variablen unter ARoot nach Anfangsoffset;
/// Rümpfe (Block) werden übersprungen.</summary>
procedure CollectDeclarations(ARoot: TSyntaxNode; AMap: TDictionary<Integer, TSyntaxNode>);
/// <summary>Typ, in dem ANode deklariert ist ("TAussen.TInnen"), bei TFoo.Bar im implementation-Teil "TFoo";
/// bei Typen der Typ selbst.</summary>
function ContainerOf(ANode: TSyntaxNode): string;
/// <summary>Name der Deklaration ab Token AStart (hinter class, function …), bei TFoo.Bar die ganze Kette.</summary>
function NameRange(const ATokens: TArray<TPascalToken>; AStart: Integer; out AFrom, ATo: Integer): Boolean;
/// <summary>Trägt AMember die Direktive override?</summary>
function Overrides(AMember: TSyntaxNode): Boolean;
/// <summary>Deklaration hinter ABlock aus ADeclarations (CollectDeclarations); nil ohne.</summary>
function DocDeclaration(const ATokens: TArray<TPascalToken>; ADeclarations: TDictionary<Integer, TSyntaxNode>;
  const ABlock: TDocBlock): TSyntaxNode;
/// <summary>Bereich des Namens von ANode (NameRange), sonst leer am Anfang von ANode.</summary>
function DeclarationNameRange(const ATokens: TArray<TPascalToken>; ANode: TSyntaxNode): TTextRange;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.TokenCursor;

{ TDocBlock }

function TDocBlock.OffsetOf(AIndex: Integer): Integer;
var
  mRow: Integer;
begin
  mRow := RowOf(AIndex);
  Result := Offsets[mRow] + AIndex - Starts[mRow];
end;

function TDocBlock.RowOf(AIndex: Integer): Integer;
begin
  Result := High(Starts);
  while (Result > 0) and (Starts[Result] > AIndex) do
  begin
    Dec(Result);
  end;
end;

function TDocBlock.OwnsLines(AStart, AStop: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := Starts[RowOf(AStart)];
  while mIndex < AStart do
  begin
    if not CharInSet(Xml[mIndex], [' ', #9]) then
    begin
      Exit(False);
    end;
    Inc(mIndex);
  end;
  mIndex := AStop;
  while (mIndex <= Length(Xml)) and (Xml[mIndex] <> #10) do
  begin
    if not CharInSet(Xml[mIndex], [' ', #9]) then
    begin
      Exit(False);
    end;
    Inc(mIndex);
  end;
  Result := True;
end;

{ Blöcke und Deklarationen }

function IsDocToken(const AToken: TPascalToken): Boolean;
begin
  Result := (AToken.Kind = TPascalTokenKind.Comment) and StartsStr('///', AToken.Text) and
    not StartsStr('////', AToken.Text);
end;

/// <summary>Alle ///-Blöcke: aufeinanderfolgende Zeilen, in denen der Kommentar das erste Token ist.</summary>
function DocBlocks(const ATokens: TArray<TPascalToken>; const ALines: TArray<string>): TArray<TDocBlock>;
var
  mIndex: Integer;
  mBlock: TDocBlock;
  mLine: string;

  function StartsLine(AIndex: Integer): Boolean;
  begin
    Result := (AIndex = 0) or (ATokens[AIndex - 1].EndPos.Line < ATokens[AIndex].StartPos.Line);
  end;

begin
  Result := nil;
  mIndex := 0;
  while mIndex <= High(ATokens) do
  begin
    if not IsDocToken(ATokens[mIndex]) or not StartsLine(mIndex) then
    begin
      Inc(mIndex);
      Continue;
    end;
    mBlock := Default(TDocBlock);
    mBlock.FirstToken := mIndex;
    mLine := '';
    if ATokens[mIndex].StartPos.Line <= High(ALines) then
    begin
      mLine := ALines[ATokens[mIndex].StartPos.Line];
    end;
    mBlock.Indent := Copy(mLine, 1, ATokens[mIndex].StartPos.Character);
    repeat
      if mBlock.Xml <> '' then
      begin
        mBlock.Xml := mBlock.Xml + #10;
      end;
      mBlock.Starts := mBlock.Starts + [Length(mBlock.Xml) + 1];
      mBlock.Offsets := mBlock.Offsets + [ATokens[mIndex].Offset + 3];
      mBlock.Lines := mBlock.Lines + [ATokens[mIndex].StartPos.Line];
      mBlock.Xml := mBlock.Xml + Copy(ATokens[mIndex].Text, 4, MaxInt);
      mBlock.LastToken := mIndex;
      Inc(mIndex);
    until (mIndex > High(ATokens)) or not IsDocToken(ATokens[mIndex]) or
      (ATokens[mIndex].StartPos.Line <> ATokens[mIndex - 1].StartPos.Line + 1);
    Result := Result + [mBlock];
  end;
end;

/// <summary>Erstes Token der Deklaration hinter dem Block (Attribute übersprungen); -1 ohne.</summary>
function DeclarationToken(const ATokens: TArray<TPascalToken>; ALast: Integer): Integer;
var
  mDepth: Integer;
begin
  Result := ALast + 1;
  while (Result <= High(ATokens)) and ATokens[Result].IsSymbol('[') do
  begin
    mDepth := 0;
    repeat
      if ATokens[Result].IsSymbol('[') then
      begin
        Inc(mDepth);
      end
      else if ATokens[Result].IsSymbol(']') then
      begin
        Dec(mDepth);
      end;
      Inc(Result);
    until (Result > High(ATokens)) or (mDepth = 0);
  end;
  if Result > High(ATokens) then
  begin
    Result := -1;
  end;
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure CollectDeclarations(ARoot: TSyntaxNode; AMap: TDictionary<Integer, TSyntaxNode>);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.PropertyDecl, TSyntaxKind.TypeDecl,
        TSyntaxKind.Field, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl]) and not AMap.ContainsKey(mNode.StartOffset) then
      begin
        AMap.Add(mNode.StartOffset, mNode);
      end;
      if mNode.Kind = TSyntaxKind.Block then
      begin
        Continue;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Typ, in dem ANode deklariert ist ("TAussen.TInnen"), bei TFoo.Bar im implementation-Teil "TFoo";
/// bei Typen der Typ selbst.</summary>
function ContainerOf(ANode: TSyntaxNode): string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  if (ANode.Kind = TSyntaxKind.RoutineHeader) and (LastDelimiter('.', ANode.Name) > 0) then
  begin
    Exit(Copy(ANode.Name, 1, LastDelimiter('.', ANode.Name) - 1));
  end;
  mNode := ANode;
  while mNode <> nil do
  begin
    if mNode.Kind = TSyntaxKind.TypeDecl then
    begin
      if Result = '' then
      begin
        Result := mNode.Name;
      end
      else
      begin
        Result := mNode.Name + '.' + Result;
      end;
    end;
    mNode := mNode.Parent;
  end;
end;

/// <summary>Name der Deklaration ab Token AStart (hinter class, function …), bei TFoo.Bar die ganze Kette.</summary>
function NameRange(const ATokens: TArray<TPascalToken>; AStart: Integer; out AFrom, ATo: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AStart;
  while (mIndex <= High(ATokens)) and ((ATokens[mIndex].Kind = TPascalTokenKind.Comment) or
    MatchText(ATokens[mIndex].Text, cRoutineWords) or SameText(ATokens[mIndex].Text, 'property')) do
  begin
    Inc(mIndex);
  end;
  Result := (mIndex <= High(ATokens)) and (ATokens[mIndex].Kind in [TPascalTokenKind.Identifier,
    TPascalTokenKind.Keyword]);
  if not Result then
  begin
    Exit;
  end;
  AFrom := mIndex;
  ATo := mIndex;
  while (ATo + 2 <= High(ATokens)) and ATokens[ATo + 1].IsSymbol('.') and
    (ATokens[ATo + 2].Kind = TPascalTokenKind.Identifier) do
  begin
    Inc(ATo, 2);
  end;
end;

function Overrides(AMember: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AMember.ChildCount - 1 do
  begin
    if (AMember[mIndex].Kind = TSyntaxKind.Directive) and SameText(AMember[mIndex].Name, 'override') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function DocDeclaration(const ATokens: TArray<TPascalToken>; ADeclarations: TDictionary<Integer, TSyntaxNode>;
  const ABlock: TDocBlock): TSyntaxNode;
var
  mToken: Integer;
begin
  Result := nil;
  mToken := DeclarationToken(ATokens, ABlock.LastToken);
  if mToken >= 0 then
  begin
    ADeclarations.TryGetValue(ATokens[mToken].Offset, Result);
  end;
end;

function DeclarationNameRange(const ATokens: TArray<TPascalToken>; ANode: TSyntaxNode): TTextRange;
var
  mFirst, mLast: Integer;
begin
  mFirst := TokenExactly(ATokens, ANode.StartOffset);
  if (mFirst >= 0) and NameRange(ATokens, mFirst, mFirst, mLast) then
  begin
    Result := TTextRange.Create(ATokens[mFirst].StartPos, ATokens[mLast].EndPos);
  end
  else
  begin
    Result := TTextRange.Create(ANode.StartPos, ANode.StartPos);
  end;
end;

end.
