/// <summary>Löst Feldnamen in typisierten Record-Konstanten auf.</summary>
/// <remarks>
/// Feldnamen in typisierten Record-Konstanten (#3984): In const C: TPunkt = (X: 1; Y: 2) und in
/// cTexts: array[TArt] of TAtlasText = ((De: 'a'; En: 'b'), ...) steht links vom Doppelpunkt ein Feld des Record-Typs,
/// kein freier Bezeichner. Der Weg führt von der Deklaration (const, var, Inline-const) über die Klammerebenen: Ein
/// Array aus dem Baum der Datei (auch hinter einem Typ-Alias, je Dimension eine Klammerebene) führt zum Elementtyp,
/// ein Record über den Feldnamen vor der Klammer zum Typ dieses Felds. Ist der Record-Typ unbekannt (etwa ein
/// Array-Alias aus einer anderen Unit, dessen Aufbau der Index nicht kennt), entscheidet die gewöhnliche
/// Auflösung.</remarks>
unit Atlas.Common.Semantics.NameResolver.RecordConstants;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.NameResolver.Typing,
  Atlas.Common.Semantics.NameResolver.Members;

type
  /// <summary>Typ, für den der Typverweis ANode im Baum ATree der Datei AFileName an seiner Stelle steht; False, wenn
  /// er nicht auflöst.</summary>
  TResolverTypeRefFunc = reference to function(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
    out AType: TResolvedSymbol): Boolean;

  TResolverRecordConstants = class
  private type
    // Typ einer Klammerebene: ein Array aus dem Baum (ArrayNode, Dims = noch offene Dimensionen) oder ein Typ.
    TLevel = record
      ArrayNode: TSyntaxNode;
      Dims: Integer;
      TypeSymbol: TResolvedSymbol;
    end;
  private
    FTyping: TResolverTyping;
    FMembers: TResolverMembers;
    FTypeRef: TResolverTypeRefFunc;
    FTree: TSyntaxTree;
    FFileName: string;
    /// <summary>Ebene aus dem Typknoten ANode: ein Array mit seinen offenen Dimensionen oder der Typ eines
    /// Typverweises; False bei nil oder wenn der Typ nicht auflöst.</summary>
    function FromNode(ANode: TSyntaxNode; out ALevel: TLevel): Boolean;
    /// <summary>Typknoten der Deklaration von ASymbol im aktuellen Baum; nil, wenn das Symbol in einer anderen Datei
    /// steht.</summary>
    function DeclaredTypeNode(const ASymbol: TResolvedSymbol): TSyntaxNode;
    /// <summary>Folgt Typ-Aliassen der eigenen Datei, bis ALevel ein Array oder Record ist; False, wenn das nicht
    /// gelingt.</summary>
    function Settle(var ALevel: TLevel): Boolean;
    /// <summary>Steigt von ALevel in das Kind AChild der Klammer AParen ab: eine Array-Dimension weiter oder zum Typ
    /// des Felds davor; False, wenn der Typ dort unbekannt ist.</summary>
    function Descend(var ALevel: TLevel; AParen: TSyntaxNode; AChild: Integer): Boolean;
    /// <summary>Felder namens AName des Records ARecord (ohne Methoden und Properties); leer ohne.</summary>
    function FieldsOf(const ARecord: TResolvedSymbol; const AName: string): TArray<TResolvedSymbol>;
  public
    /// <summary>Über die Teile ATyping und AMembers des Auflösers; ATypeRef löst Typverweise im Baum auf. Die Teile
    /// gehören weiter dem Aufrufer.</summary>
    constructor Create(ATyping: TResolverTyping; AMembers: TResolverMembers; const ATypeRef: TResolverTypeRefFunc);
    /// <summary>Ist das Token AIndex der Feldname einer typisierten Record-Konstante, deren Record-Typ bekannt ist?
    /// AFields: die Felder dieses Namens; leer, wenn der Record kein solches Feld hat.</summary>
    function FieldAt(ATree: TSyntaxTree; const AFileName: string; AIndex: Integer;
      out AFields: TArray<TResolvedSymbol>): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.TokenCursor;

const
  /// <summary>Deklarationen, deren Wert eine Record-Konstante sein kann.</summary>
  cConstantKinds = [TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl, TSyntaxKind.InlineConst];
  /// <summary>Deklarationen, deren Typ DeclaredTypeNode im Baum nachliest.</summary>
  cTypedKinds = [TSyntaxKind.TypeDecl, TSyntaxKind.Field, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl];
  cTypeKinds = [TSyntaxKind.TypeReference, TSyntaxKind.ArrayType, TSyntaxKind.RecordType];
  cRecordKinds = [TIndexSymbolKind.RecordType, TIndexSymbolKind.ObjectType];
  /// <summary>Höchstzahl der Typ-Aliase, denen Settle folgt.</summary>
  cMaxAliases = 16;

/// <summary>Erster Typknoten unter ANode (A: T, TFoo = array of T); nil ohne.</summary>
function TypeChild(ANode: TSyntaxNode): TSyntaxNode;
var
  mIndex: Integer;
begin
  if ANode <> nil then
  begin
    for mIndex := 0 to ANode.ChildCount - 1 do
    begin
      if ANode[mIndex].Kind in cTypeKinds then
      begin
        Exit(ANode[mIndex]);
      end;
    end;
  end;
  Result := nil;
end;

/// <summary>Steht das Token AIndex wie ein Feldname in (A: 1; B: 2): hinter "(" oder ";", vor ":"?</summary>
function IsFieldLabel(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mNext, mPrevious: Integer;
begin
  mNext := NextCodeAfter(ATokens, AIndex);
  mPrevious := PreviousCode(ATokens, AIndex);
  Result := (mNext <= High(ATokens)) and ATokens[mNext].IsSymbol(':') and (mPrevious >= 0) and
    (ATokens[mPrevious].IsSymbol('(') or ATokens[mPrevious].IsSymbol(';'));
end;

/// <summary>Klammerebenen über dem Bezeichner ANode bis zur Deklaration ADecl, äußerste zuerst; False, wenn über den
/// Klammern keine Deklaration mit Wert steht.</summary>
function ParenPath(ANode: TSyntaxNode; out APath: TArray<TSyntaxNode>; out ADecl: TSyntaxNode): Boolean;
begin
  APath := nil;
  ADecl := ANode.Parent;
  while (ADecl <> nil) and (ADecl.Kind = TSyntaxKind.ParenExpr) do
  begin
    APath := [ADecl] + APath;
    ADecl := ADecl.Parent;
  end;
  Result := (Length(APath) > 0) and (ADecl <> nil) and (ADecl.Kind in cConstantKinds);
end;

{ TResolverRecordConstants }

constructor TResolverRecordConstants.Create(ATyping: TResolverTyping; AMembers: TResolverMembers;
  const ATypeRef: TResolverTypeRefFunc);
begin
  inherited Create;
  FTyping := ATyping;
  FMembers := AMembers;
  FTypeRef := ATypeRef;
end;

function TResolverRecordConstants.FromNode(ANode: TSyntaxNode; out ALevel: TLevel): Boolean;
var
  mReferenced: TResolvedSymbol;
begin
  ALevel := Default(TLevel);
  Result := False;
  if ANode = nil then
  begin
    Exit;
  end;
  // Ein Array hat mindestens den Elementtyp als Kind; ein Typverweis ist ein Blatt.
  if (ANode.Kind = TSyntaxKind.ArrayType) and (ANode.ChildCount > 0) then
  begin
    // array[A, B] of T: zwei Klammerebenen bis zum Element; array of T: eine.
    ALevel.ArrayNode := ANode;
    ALevel.Dims := Max(1, ANode.ChildCount - 1);
    Result := True;
  end
  else if ANode.Kind = TSyntaxKind.TypeReference then
  begin
    Result := FTypeRef(FTree, FFileName, ANode, mReferenced) and FTyping.TypeOf(mReferenced, ALevel.TypeSymbol);
  end;
end;

function TResolverRecordConstants.DeclaredTypeNode(const ASymbol: TResolvedSymbol): TSyntaxNode;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
begin
  // Nur in der eigenen Datei: Den Aufbau eines Arrays kennt der Index nicht (TypeName bleibt leer).
  Result := nil;
  if not ASymbol.Found or not TPathKeys.Same(ASymbol.FileName, FFileName) then
  begin
    Exit;
  end;
  mIndex := FTree.IdentifierAt(ASymbol.SelectionRange.StartPos);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mNode := FTree.InnermostAt(FTree.Tokens[mIndex].Offset);
  while (mNode <> nil) and not (mNode.Kind in cTypedKinds) do
  begin
    mNode := mNode.Parent;
  end;
  Result := TypeChild(mNode);
end;

function TResolverRecordConstants.Settle(var ALevel: TLevel): Boolean;
var
  mStep: Integer;
  mNode: TSyntaxNode;
begin
  // Bis zu einem Array aus dem Baum oder einem Record; ein Typ-Alias der eigenen Datei (TPunkte = array of TPunkt)
  // führt zu seinem Typknoten.
  for mStep := 1 to cMaxAliases do
  begin
    if ALevel.ArrayNode <> nil then
    begin
      Exit(True);
    end;
    if ALevel.TypeSymbol.Found and (ALevel.TypeSymbol.SymbolKind in cRecordKinds) then
    begin
      Exit(True);
    end;
    mNode := DeclaredTypeNode(ALevel.TypeSymbol);
    if not FromNode(mNode, ALevel) then
    begin
      Exit(False);
    end;
  end;
  Result := False;
end;

function TResolverRecordConstants.Descend(var ALevel: TLevel; AParen: TSyntaxNode; AChild: Integer): Boolean;
var
  mElement, mName: TSyntaxNode;
  mFields: TArray<TResolvedSymbol>;
  mType: TResolvedSymbol;
begin
  if (AChild < 0) or not Settle(ALevel) then
  begin
    Exit(False);
  end;
  if ALevel.ArrayNode <> nil then
  begin
    if ALevel.Dims > 1 then
    begin
      ALevel.Dims := ALevel.Dims - 1;
      Exit(True);
    end;
    mElement := ALevel.ArrayNode[ALevel.ArrayNode.ChildCount - 1];
    Exit(FromNode(mElement, ALevel));
  end;
  // Record: Der Wert steht hinter seinem Feldnamen (Start: (X: 0; Y: 0)).
  if AChild < 1 then
  begin
    Exit(False);
  end;
  mName := AParen[AChild - 1];
  mFields := nil;
  if mName.Kind = TSyntaxKind.Identifier then
  begin
    mFields := FieldsOf(ALevel.TypeSymbol, mName.Name);
  end;
  if Length(mFields) = 0 then
  begin
    Exit(False);
  end;
  if FTyping.TypeOf(mFields[0], mType) then
  begin
    ALevel := Default(TLevel);
    ALevel.TypeSymbol := mType;
    Exit(True);
  end;
  // Feld mit Array-Typ in derselben Datei: Punkte: array[0..1] of TPunkt.
  mElement := DeclaredTypeNode(mFields[0]);
  Result := FromNode(mElement, ALevel);
end;

function TResolverRecordConstants.FieldsOf(const ARecord: TResolvedSymbol; const AName: string):
  TArray<TResolvedSymbol>;
var
  mMember: TResolvedSymbol;
begin
  // Nur Felder: Eine Record-Konstante setzt keine Methoden oder Properties (TAtlasText.Text).
  Result := nil;
  for mMember in FMembers.FindMembers(ARecord, TPascalLexer.PlainName(AName)) do
  begin
    if mMember.SymbolKind = TIndexSymbolKind.Field then
    begin
      Result := Result + [mMember];
    end;
  end;
end;

function TResolverRecordConstants.FieldAt(ATree: TSyntaxTree; const AFileName: string; AIndex: Integer;
  out AFields: TArray<TResolvedSymbol>): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mNode, mDecl: TSyntaxNode;
  mPath: TArray<TSyntaxNode>;
  mLevel: TLevel;
  mStep: Integer;
begin
  AFields := nil;
  mTokens := ATree.Tokens;
  if not IsFieldLabel(mTokens, AIndex) then
  begin
    Exit(False);
  end;
  mNode := ATree.InnermostAt(mTokens[AIndex].Offset);
  if (mNode = nil) or (mNode.Kind <> TSyntaxKind.Identifier) or not ParenPath(mNode, mPath, mDecl) then
  begin
    Exit(False);
  end;
  FTree := ATree;
  FFileName := AFileName;
  if not FromNode(TypeChild(mDecl), mLevel) then
  begin
    Exit(False);
  end;
  for mStep := 0 to High(mPath) - 1 do
  begin
    if not Descend(mLevel, mPath[mStep], TSyntaxNodes.IndexOf(mPath[mStep], mPath[mStep + 1])) then
    begin
      Exit(False);
    end;
  end;
  Result := Settle(mLevel) and (mLevel.ArrayNode = nil);
  if Result then
  begin
    AFields := FieldsOf(mLevel.TypeSymbol, mTokens[AIndex].Text);
  end;
end;

end.
