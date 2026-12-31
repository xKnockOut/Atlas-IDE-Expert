/// <summary>Typen der Werte in einer Bedingung (#3927): Art, Klassenoperatoren und Element von Arrays und
/// Zeigern.</summary>
/// <remarks>
/// Grundlage für Lsp.Internals.ConditionSafety: Bevor der Debugger einen Ausdruck ohne Rückfrage auswertet, muss
/// feststehen, was seine Werte sind. Ein Record mit class operator ruft beim Vergleich Code auf, eine Methodenreferenz
/// schon beim Lesen, und eckige Klammern sind nur bei einem Array oder String ein Zugriff auf den Speicher.
///   - Benannte Typen löst die Namensauflösung auf (Aliase verfolgt, Typargumente eingesetzt).
///   - Typen ohne Namen (array of X, ^X, record … end) stehen im Index nur im Kopf der Deklaration, bei lokalen
///     Namen im Syntaxbaum. Das Element wird erst aufgelöst, wenn der Ausdruck es braucht, und zwar dort, wo die
///     Deklaration steht: lokale Typen, geschachtelte Typen (auch geerbte), dann die Unit in ihrem Abschnitt.
///   - Typparameter bleiben unbekannt, auch wenn die Unit einen gleichnamigen Typ hat, ebenso ein Typargument, das
///     nur an seiner eigenen Stelle eindeutig ist (HasForeignName).
/// Alles, was nicht sicher feststeht, hat die Art Unknown.</remarks>
unit Lsp.Internals.ConditionTypes;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.TypeKinds;

type
  /// <summary>Typ eines Werts, soweit er für das Auswerten zählt.</summary>
  TLspValueType = record
    /// <summary>Art des Typs; Unknown, wenn sie nicht sicher feststeht. Einfache Werte ohne eigenen Typ (Zahl,
    /// Ergebnis eines Vergleichs) stehen als Integer_.</summary>
    Kind: TResolvedTypeKind;
    /// <summary>Record mit class operator (auch Implicit, Assign …).</summary>
    Operators: Boolean;
    /// <summary>Deklaration des Typs bei Klasse, Interface und Record; bei Array und Zeiger das Symbol, in dessen
    /// Umgebung Element gilt.</summary>
    Symbol: TResolvedSymbol;
    /// <summary>Typtext des Elements bei Array und Zeiger; '' bei Pointer.</summary>
    Element: string;
    /// <summary>Steht die Art fest?</summary>
    function Known: Boolean;
    /// <summary>Unbekannter Typ.</summary>
    class function Unknown: TLspValueType; static;
    /// <summary>Einfacher Wert: Zahl, Zeichen, Wahrheitswert.</summary>
    class function Simple: TLspValueType; static;
    /// <summary>Typ der Art AKind ohne weitere Angaben.</summary>
    class function Of_(AKind: TResolvedTypeKind): TLspValueType; static;
  end;

  /// <summary>Bestimmt die Typen für die Ausdrücke einer Datei.</summary>
  TLspConditionTypes = class
  private
    FResolver: TNameResolver;
    FTree: TSyntaxTree;
    FFileName: string;
    FDepth: Integer;
    // Typparameter der Routinen um den Ausdruck samt denen ihrer Klasse (EnterScope).
    FTypeParameters: TArray<string>;
    // Records mit class operator je Datei und Typ; der Index sucht sonst je Vergleich durch die ganze Unit.
    FOperators: TDictionary<string, Boolean>;
    /// <summary>Hat der Record AType einen class operator? AKnown False, wenn seine Unit nicht im Index ist.</summary>
    function HasOperators(const AType: TResolvedSymbol; out AKnown: Boolean): Boolean;
    /// <summary>Setzt ABindings in den Typtext AText einen Namen ohne Unit ein, der kein eingebauter Typ ist? Das ist
    /// ein lokaler Typ, einer aus einem generischen Typ, ein Typparameter oder ein unbekannter: An der Deklaration,
    /// zu der AText gehört, kann derselbe Name etwas anderes heißen.</summary>
    function HasForeignName(const AText: string; const ABindings: TArray<string>): Boolean;
    /// <summary>Knoten der Deklaration von ASymbol in dieser Datei; nil ohne und bei Schleifenvariablen.</summary>
    function DeclarationOf(const ASymbol: TResolvedSymbol): TSyntaxNode;
    /// <summary>Typtext einer Deklaration ohne Typnamen: aus dem Baum (lokal) oder dem Kopf im Index; '' ohne.
    /// </summary>
    function DeclaredText(const ASymbol: TResolvedSymbol): string;
    /// <summary>Typ aus dem Text ATypeText, der an der Deklaration AOwner steht.</summary>
    function OfText(const ATypeText: string; const AOwner: TResolvedSymbol): TLspValueType;
    /// <summary>Typ mit dem Namen ATypeText (auch mit Typargumenten), wie er an der Deklaration AOwner gilt.
    /// </summary>
    function OfName(const ATypeText: string; const AOwner: TResolvedSymbol): TLspValueType;
    /// <summary>Ist AName ein Typparameter an der Stelle des Ausdrucks, des Typs, zu dem AOwner gehört, oder von
    /// AOwner selbst?</summary>
    function IsTypeParameter(const AName: string; const AOwner: TResolvedSymbol): Boolean;
    /// <summary>Typ einer Inline-Variablen ohne Typangabe, den die Namensauflösung nicht nennt.</summary>
    function OfInitializer(AInitializer: TSyntaxNode): TLspValueType;
  public
    /// <summary>AResolver hat ATree (AFileName) gepinnt; er gehört dem Aufrufer.</summary>
    constructor Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string);
    destructor Destroy; override;
    /// <summary>Merkt die Typparameter, die an ANode gelten: T meint dort nicht die gleichnamige Klasse der Unit.
    /// </summary>
    procedure EnterScope(ANode: TSyntaxNode);
    /// <summary>Typ der Variablen, Konstanten, Property oder des Felds ASymbol.</summary>
    function OfSymbol(const ASymbol: TResolvedSymbol): TLspValueType;
    /// <summary>Werte des Typs AType.</summary>
    function OfType(const AType: TResolvedSymbol): TLspValueType;
    /// <summary>Werte des eingebauten Typs AName; Unknown, wenn er keiner ist.</summary>
    class function OfBuiltin(const AName: string): TLspValueType; static;
    /// <summary>Element von AType nach einem Index (Array) bzw. Ziel des Zeigers; Unknown ohne.</summary>
    function ElementOf(const AType: TLspValueType): TLspValueType;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Semantics.NameResolver.Symbols;

const
  /// <summary>Grenze für Aliase auf Aliase und Arrays von Arrays.</summary>
  cMaxDepth = 16;
  /// <summary>Knoten, die in einer Deklaration den Typ nennen.</summary>
  cTypeNodes = [TSyntaxKind.ClassType, TSyntaxKind.ObjectType, TSyntaxKind.RecordType, TSyntaxKind.InterfaceType,
    TSyntaxKind.ClassOfType, TSyntaxKind.EnumType, TSyntaxKind.SetType, TSyntaxKind.ArrayType,
    TSyntaxKind.PointerType, TSyntaxKind.ProcedureType, TSyntaxKind.FileType, TSyntaxKind.SubrangeType,
    TSyntaxKind.TypeReference];
  /// <summary>Deklarationen, an denen ein Name mit seinem Typ steht.</summary>
  cDeclarationNodes = [TSyntaxKind.VarDecl, TSyntaxKind.ConstDecl, TSyntaxKind.TypeDecl, TSyntaxKind.Parameter,
    TSyntaxKind.Field, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst];
  /// <summary>Knoten, über die hinaus keine Deklaration mehr gemeint ist: for var X in … nennt keinen Typ, die
  /// Inline-Variable, in deren Zuweisung die Schleife steht, einen anderen.</summary>
  cDeclarationLimits = [TSyntaxKind.AnonymousMethod, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement,
    TSyntaxKind.RoutineDecl];

{ TLspValueType }

function TLspValueType.Known: Boolean;
begin
  Result := Kind <> TResolvedTypeKind.Unknown;
end;

class function TLspValueType.Of_(AKind: TResolvedTypeKind): TLspValueType;
begin
  Result := Default(TLspValueType);
  Result.Kind := AKind;
end;

class function TLspValueType.Unknown: TLspValueType;
begin
  Result := Of_(TResolvedTypeKind.Unknown);
end;

class function TLspValueType.Simple: TLspValueType;
begin
  Result := Of_(TResolvedTypeKind.Integer_);
end;

/// <summary>Code-Token von AText ohne Kommentare und Direktiven.</summary>
function CodeTokens(const AText: string): TArray<TPascalToken>;
var
  mToken: TPascalToken;
begin
  Result := nil;
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    if not (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      Result := Result + [mToken];
    end;
  end;
end;

/// <summary>AText ohne „packed“ und ohne „type“ eines eigenen Typs (type Integer).</summary>
function WithoutModifiers(const AText: string): string;
begin
  Result := Trim(AText);
  if StartsText('type ', Result) then
  begin
    Result := Trim(Copy(Result, 6, MaxInt));
  end;
  if StartsText('packed ', Result) then
  begin
    Result := Trim(Copy(Result, 8, MaxInt));
  end;
end;

/// <summary>Beginnt der Typtext mit den Token ATokens nicht mit einem Namen (array, ^, set of, record …)?</summary>
function IsNameless(const ATokens: TArray<TPascalToken>): Boolean;
begin
  if Length(ATokens) = 0 then
  begin
    Exit(False);
  end;
  Result := ((ATokens[0].Kind = TPascalTokenKind.Keyword) and not ATokens[0].IsKeyword('string')) or
    ATokens[0].IsSymbol('^') or ATokens[0].IsSymbol('(') or
    ((Length(ATokens) > 1) and SameText(ATokens[0].Text, 'reference') and ATokens[1].IsKeyword('to')) or
    ((Length(ATokens) > 1) and ATokens[0].IsKeyword('string') and ATokens[1].IsSymbol('['));
end;

/// <summary>Enthält der Typtext auf oberster Ebene einen Teilbereich (1..7)?</summary>
function IsSubrange(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
begin
  Result := False;
  for mToken in ATokens do
  begin
    if mToken.IsSymbol('[') or mToken.IsSymbol('<') then
    begin
      Exit(False);
    end;
    Result := Result or mToken.IsSymbol('..');
  end;
end;

/// <summary>Element des Array-Typs AText nach einem Index: hinter „of“ bzw. bei mehreren Dimensionen das Array der
/// übrigen; '' ohne.</summary>
function ArrayElement(const AText: string): string;
var
  mTokens: TArray<TPascalToken>;
  mIndex, mDepth: Integer;
begin
  Result := '';
  mTokens := CodeTokens(AText);
  mDepth := 0;
  for mIndex := 1 to High(mTokens) do
  begin
    if mTokens[mIndex].IsSymbol('[') or mTokens[mIndex].IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if mTokens[mIndex].IsSymbol(']') or mTokens[mIndex].IsSymbol(')') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 1) and mTokens[mIndex].IsSymbol(',') then
    begin
      Exit('array[' + Copy(AText, mTokens[mIndex].Offset + 2, MaxInt));
    end
    else if (mDepth = 0) and mTokens[mIndex].IsKeyword('of') then
    begin
      Exit(Trim(Copy(AText, mTokens[mIndex].Offset + 3, MaxInt)));
    end;
  end;
end;

/// <summary>Art eines Typtexts ohne Namen; Unknown, wenn sein Anfang keine Art festlegt.</summary>
function NamelessKind(const AText: string; const ATokens: TArray<TPascalToken>): TResolvedTypeKind;
begin
  if ATokens[0].IsKeyword('record') then
  begin
    Result := TResolvedTypeKind.Record_;
  end
  else if ATokens[0].IsKeyword('interface') or ATokens[0].IsKeyword('dispinterface') then
  begin
    Result := TResolvedTypeKind.Interface_;
  end
  else if ATokens[0].IsKeyword('object') then
  begin
    Result := TResolvedTypeKind.Object_;
  end
  else
  begin
    Result := TResolvedTypeKinds.OfText(AText);
    if (Result = TResolvedTypeKind.Unknown) and ATokens[0].IsKeyword('class') then
    begin
      Result := TResolvedTypeKind.Class_;
    end;
  end;
end;

/// <summary>Typtext im Kopf der Deklaration ASymbol aus dem Index: hinter dem Doppelpunkt, bei Typen hinter dem
/// Gleichheitszeichen; '' bei Konstanten ohne Typangabe und Aufzählungswerten.</summary>
function SignatureType(const ASymbol: TResolvedSymbol): string;
var
  mEquals: Integer;
begin
  Result := TResolvedTypeKinds.DeclaredText(ASymbol.Signature);
  if ASymbol.SymbolKind = TIndexSymbolKind.EnumMember then
  begin
    Result := '';
  end
  else if ASymbol.SymbolKind = TIndexSymbolKind.Constant then
  begin
    mEquals := Pos('=', ASymbol.Signature);
    if (Pos(':', ASymbol.Signature) = 0) or ((mEquals > 0) and (mEquals < Pos(':', ASymbol.Signature))) then
    begin
      Exit('');
    end;
    // cNamen: array[TArt] of string = ('a', 'b')
    Result := Trim(Copy(Result, 1, Pos('=', Result + '=') - 1));
  end;
end;

{ TLspConditionTypes }

constructor TLspConditionTypes.Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string);
begin
  inherited Create;
  FResolver := AResolver;
  FTree := ATree;
  FFileName := AFileName;
  FOperators := TDictionary<string, Boolean>.Create;
end;

destructor TLspConditionTypes.Destroy;
begin
  FOperators.Free;
  inherited Destroy;
end;

class function TLspConditionTypes.OfBuiltin(const AName: string): TLspValueType;
begin
  Result := TLspValueType.Of_(TResolvedTypeKinds.OfBuiltin(AName));
  case IndexText(TResolverText.LastPart(AName), ['TObject', 'TClass', 'IInterface', 'IUnknown', 'IDispatch', 'PChar',
    'PWideChar', 'PAnsiChar', 'PByte']) of
    0:
      Result := TLspValueType.Of_(TResolvedTypeKind.Class_);
    1:
      Result := TLspValueType.Of_(TResolvedTypeKind.ClassReference);
    2..4:
      Result := TLspValueType.Of_(TResolvedTypeKind.Interface_);
    5..7:
      Result.Element := 'Char';
    8:
      Result.Element := 'Byte';
  end;
end;

function TLspConditionTypes.HasOperators(const AType: TResolvedSymbol; out AKnown: Boolean): Boolean;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mKey: string;
begin
  AKnown := True;
  mKey := TPathKeys.KeyOf(AType.FileName) + UpperCase('|' + AType.QualifiedName);
  if FOperators.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := False;
  AKnown := FResolver.DeclaringUnit(AType, mUnit);
  if not AKnown then
  begin
    Exit;
  end;
  for mSymbol in mUnit.Symbols do
  begin
    if SameText(mSymbol.Container, AType.QualifiedName) and StartsText('class operator', mSymbol.Signature) then
    begin
      Result := True;
      Break;
    end;
  end;
  FOperators.Add(mKey, Result);
end;

function TLspConditionTypes.HasForeignName(const AText: string; const ABindings: TArray<string>): Boolean;
var
  mToken: TPascalToken;
  mBound: TArray<TPascalToken>;
  mText, mChain: string;
  mIndex: Integer;
begin
  Result := False;
  for mToken in CodeTokens(AText) do
  begin
    mText := TResolverText.Substitute(mToken.Text, ABindings);
    if mText = mToken.Text then
    begin
      Continue;
    end;
    mBound := CodeTokens(mText);
    mChain := '';
    for mIndex := 0 to High(mBound) do
    begin
      if (mBound[mIndex].Kind = TPascalTokenKind.Identifier) or mBound[mIndex].IsSymbol('.') then
      begin
        mChain := mChain + mBound[mIndex].Text;
      end;
      if (mChain <> '') and ((mIndex = High(mBound)) or not ((mBound[mIndex + 1].Kind = TPascalTokenKind.Identifier) or
        mBound[mIndex + 1].IsSymbol('.'))) then
      begin
        Result := Result or not (SameText(mChain, 'TArray') or OfBuiltin(mChain).Known or
          FResolver.StartsWithUnit(mChain));
        mChain := '';
      end;
    end;
  end;
end;

function TLspConditionTypes.DeclarationOf(const ASymbol: TResolvedSymbol): TSyntaxNode;
var
  mToken: Integer;
begin
  Result := nil;
  mToken := FTree.IdentifierAt(ASymbol.SelectionRange.StartPos);
  if (mToken < 0) or not TPathKeys.Same(ASymbol.FileName, FFileName) then
  begin
    Exit;
  end;
  Result := FTree.InnermostAt(FTree.Tokens[mToken].Offset);
  while (Result <> nil) and not (Result.Kind in cDeclarationNodes + cDeclarationLimits) do
  begin
    Result := Result.Parent;
  end;
  if (Result <> nil) and (Result.Kind in cDeclarationLimits) then
  begin
    Result := nil;
  end;
end;

function TLspConditionTypes.DeclaredText(const ASymbol: TResolvedSymbol): string;
var
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  if ASymbol.Kind <> TResolvedKind.Local then
  begin
    Exit(SignatureType(ASymbol));
  end;
  Result := '';
  mNode := DeclarationOf(ASymbol);
  if mNode = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mNode.ChildCount - 1 do
  begin
    if mNode[mIndex].Kind in cTypeNodes then
    begin
      Exit(TResolverNodes.NodeSource(FTree, mNode[mIndex]));
    end;
  end;
end;

procedure TLspConditionTypes.EnterScope(ANode: TSyntaxNode);
var
  mNode, mHeader: TSyntaxNode;
  mGroup, mIndex: Integer;
begin
  FTypeParameters := nil;
  mNode := ANode;
  while mNode <> nil do
  begin
    mHeader := nil;
    if mNode.Kind = TSyntaxKind.RoutineDecl then
    begin
      mHeader := TResolverNodes.RoutineHeaderOf(mNode);
    end;
    if mHeader <> nil then
    begin
      // procedure TKiste<T>.Lauf<U>: eine Gruppe je Klammer.
      for mGroup := 0 to mHeader.ChildCount - 1 do
      begin
        if mHeader[mGroup].Kind = TSyntaxKind.GenericParams then
        begin
          for mIndex := 0 to mHeader[mGroup].ChildCount - 1 do
          begin
            FTypeParameters := FTypeParameters + [mHeader[mGroup][mIndex].Name];
          end;
        end;
      end;
    end;
    mNode := mNode.Parent;
  end;
end;

function TLspConditionTypes.IsTypeParameter(const AName: string; const AOwner: TResolvedSymbol): Boolean;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  Result := MatchText(TResolverText.LastPart(AName), FTypeParameters) or
    MatchText(AName, TResolverText.SplitArgs(AOwner.TypeParams));
  if Result or (AOwner.Container = '') or not FResolver.DeclaringUnit(AOwner, mUnit) then
  begin
    Exit;
  end;
  for mSymbol in mUnit.Symbols do
  begin
    if (mSymbol.TypeParams <> '') and MatchText(AName, TResolverText.SplitArgs(mSymbol.TypeParams)) and
      StartsText(TResolvedSymbol.FromIndex(mUnit, mSymbol).QualifiedName + '.', AOwner.Container + '.') then
    begin
      Exit(True);
    end;
  end;
end;

function TLspConditionTypes.OfName(const ATypeText: string; const AOwner: TResolvedSymbol): TLspValueType;
var
  mType: TResolvedSymbol;
  mBase, mArgs: string;
begin
  TResolverText.SplitGeneric(ATypeText, mBase, mArgs);
  if IsTypeParameter(mBase, AOwner) then
  begin
    Exit(TLspValueType.Unknown);
  end;
  if SameText(TResolverText.LastPart(mBase), 'TArray') and (mArgs <> '') then
  begin
    Exit(OfText('array of ' + mArgs, AOwner));
  end;
  if FResolver.DeclaredTypeOf(AOwner, ATypeText, mType) then
  begin
    Result := OfType(mType);
  end
  else
  begin
    Result := OfBuiltin(ATypeText);
  end;
end;

function TLspConditionTypes.OfText(const ATypeText: string; const AOwner: TResolvedSymbol): TLspValueType;
var
  mText: string;
  mTokens: TArray<TPascalToken>;
begin
  Result := TLspValueType.Unknown;
  mText := WithoutModifiers(TResolverText.Substitute(ATypeText, AOwner.Bindings));
  mTokens := CodeTokens(mText);
  // Der Index kürzt lange Köpfe mit „…“: Dann fehlt womöglich das Entscheidende.
  if (Length(mTokens) = 0) or EndsStr('…', mText) or (FDepth > cMaxDepth) or
    HasForeignName(ATypeText, AOwner.Bindings) then
  begin
    Exit;
  end;
  Inc(FDepth);
  try
    if IsNameless(mTokens) then
    begin
      Result.Kind := NamelessKind(mText, mTokens);
      Result.Symbol := AOwner;
      Result.Operators := (Result.Kind = TResolvedTypeKind.Record_) and ContainsText(mText, 'operator');
      if Result.Kind = TResolvedTypeKind.Array_ then
      begin
        Result.Element := ArrayElement(mText);
      end
      else if Result.Kind = TResolvedTypeKind.Pointer_ then
      begin
        Result.Element := Trim(Copy(mText, 2, MaxInt));
      end;
    end
    else if IsSubrange(mTokens) then
    begin
      Result := TLspValueType.Simple;
    end
    else
    begin
      Result := OfName(mText, AOwner);
    end;
  finally
    Dec(FDepth);
  end;
end;

function TLspConditionTypes.OfType(const AType: TResolvedSymbol): TLspValueType;
var
  mKnown: Boolean;
begin
  if AType.IsTypeParameter or not AType.IsType then
  begin
    Exit(TLspValueType.Unknown);
  end;
  if AType.Builtin then
  begin
    Exit(OfBuiltin(AType.Name));
  end;
  if AType.SymbolKind = TIndexSymbolKind.TypeAlias then
  begin
    // Name = Typ: der Text hinter dem Gleichheitszeichen.
    Exit(OfText(DeclaredText(AType), AType));
  end;
  Result := TLspValueType.Of_(TResolvedTypeKinds.OfType(AType));
  Result.Symbol := AType;
  if Result.Kind = TResolvedTypeKind.Record_ then
  begin
    Result.Operators := HasOperators(AType, mKnown);
    if not mKnown then
    begin
      Result.Kind := TResolvedTypeKind.Unknown;
    end;
  end;
end;

function TLspConditionTypes.OfInitializer(AInitializer: TSyntaxNode): TLspValueType;
begin
  Result := TLspValueType.Unknown;
  if (AInitializer.Parent <> nil) and (AInitializer.Parent.Kind = TSyntaxKind.ForStatement) then
  begin
    // for var I := … to …: Die Schleifenvariable ist immer ein Ordinaltyp.
    Result := TLspValueType.Simple;
  end
  else if (AInitializer.Kind = TSyntaxKind.Literal) and not SameText(AInitializer.Name, 'nil') then
  begin
    Result := TLspValueType.Simple;
  end;
end;

function TLspConditionTypes.OfSymbol(const ASymbol: TResolvedSymbol): TLspValueType;
var
  mType: TResolvedSymbol;
  mText: string;
begin
  if ASymbol.TypeName <> '' then
  begin
    if HasForeignName(TResolverText.FullType(ASymbol.TypeName, ASymbol.TypeArgs), ASymbol.Bindings) then
    begin
      Exit(TLspValueType.Unknown);
    end;
    mText := TResolverText.Substitute(ASymbol.TypeName, ASymbol.Bindings);
    if not SameText(TResolverText.LastPart(mText), 'TArray') and not IsTypeParameter(mText, ASymbol) and
      FResolver.TypeOf(ASymbol, mType) then
    begin
      Exit(OfType(mType));
    end;
    Exit(OfText(TResolverText.FullType(ASymbol.TypeName, ASymbol.TypeArgs), ASymbol));
  end;
  if ASymbol.Initializer <> nil then
  begin
    if FResolver.TypeOf(ASymbol, mType) then
    begin
      Exit(OfType(mType));
    end;
    Exit(OfInitializer(ASymbol.Initializer));
  end;
  mText := DeclaredText(ASymbol);
  if (mText = '') and (ASymbol.SymbolKind in [TIndexSymbolKind.EnumMember, TIndexSymbolKind.Constant]) then
  begin
    // Aufzählungswert bzw. Konstante ohne Typangabe.
    Exit(TLspValueType.Simple);
  end;
  Result := OfText(mText, ASymbol);
end;

function TLspConditionTypes.ElementOf(const AType: TLspValueType): TLspValueType;
begin
  Result := TLspValueType.Unknown;
  if (AType.Element <> '') and (AType.Kind in [TResolvedTypeKind.Array_, TResolvedTypeKind.Pointer_]) then
  begin
    if AType.Symbol.Found then
    begin
      Result := OfText(AType.Element, AType.Symbol);
    end
    else
    begin
      Result := OfBuiltin(AType.Element);
    end;
  end;
end;

end.
