/// <summary>Lokale Namen der Namensauflösung in den umgebenden Routinen von innen nach außen.</summary>
/// <remarks>
/// Lokale Namen der Namensauflösung: Parameter, Result, Typparameter aus dem Kopf, lokale var/const/type,
/// verschachtelte Routinen, Inline-Variablen vor der Stelle und die Variable von on E: …, in den umgebenden Routinen
/// von innen nach
/// außen.</remarks>
unit Atlas.Common.Semantics.NameResolver.Locals;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.NameResolver.Place,
  Atlas.Common.Semantics.NameResolver.Units,
  Atlas.Common.Semantics.NameResolver.Lookup;

type
  TResolverLocals = class
  private
    FPlace: TResolverPlace;
    FUnits: TResolverUnits;
    FLookup: TResolverLookup;
    /// <summary>Deklariert ANode (Namensliste "A, B") den Namen AName? Dann AResult als lokaler Name.</summary>
    function NamedLocal(ANode: TSyntaxNode; const AName: string; AKind: TIndexSymbolKind; AIsParameter: Boolean;
      out AResult: TResolvedSymbol): Boolean;
    /// <summary>Ein Eintrag eines Deklarationsteils: Abschnitt, var/const, type oder Routine. AFoundBefore: Eine
    /// Variable oder Konstante davor heißt schon so; AFinal: weitere Einträge zählen nicht mehr.</summary>
    function LookupInChild(AChild: TSyntaxNode; const AName: string; AFoundBefore: Boolean;
      out AFound: TResolvedSymbol; out AFinal: Boolean): Boolean;
    /// <summary>Wert AName der Aufzählung, die der lokale Typ ADecl deklariert (type TArt = (taEins, taZwei)).
    /// </summary>
    function LocalEnumValue(ADecl: TSyntaxNode; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Inline-Variable, for-var-Variable bzw. Variable eines on E: … ANode namens AName, wenn die Stelle
    /// darin liegt.</summary>
    function InlineDeclaration(ANode: TSyntaxNode; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>for var I := ...: das Wort nach "for" ist "var".</summary>
    function IsForVar(ANode: TSyntaxNode): Boolean;
    /// <summary>Parameter, Typparameter oder Result aus dem Kopf von ARoutine.</summary>
    function LookupInHeader(ARoutine: TSyntaxNode; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Parameter AName im Kopf AHeader als lokales Symbol; False ohne Parameterliste oder Treffer.</summary>
    function LookupParameter(AHeader: TSyntaxNode; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Typparameter aus dem Kopf: die des Typs (TFoo&lt;K, V&gt;.Bar) und die der Methode (Bar&lt;T&gt;).
    /// </summary>
    function LookupTypeParameter(AHeader: TSyntaxNode; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Result in der Funktion ARoutine mit Kopf AHeader; bei abweichendem Kopf gilt der Ergebnistyp aus dem
    /// interface-Teil. False für andere Namen und ohne Ergebnistyp.</summary>
    function LookupResult(ARoutine, AHeader: TSyntaxNode; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Deklaration von ARoutine im interface-Teil, wenn ihr Ergebnistyp für den Rumpf gilt (#1369).
    /// </summary>
    function InterfaceRoutine(ARoutine: TSyntaxNode; out ADeclared: TResolvedSymbol): Boolean;
    /// <summary>Steht die Stelle im Kopf von ARoutine im Namen einer Typangabe (Parametertyp, Ergebnistyp,
    /// Typargument)?</summary>
    function InHeaderType(ARoutine: TSyntaxNode): Boolean;
  public
    /// <summary>Lokale Suche über Stelle, Units und Nachschlagen des Namensauflösers; gehören dem Aufrufer.</summary>
    constructor Create(APlace: TResolverPlace; AUnits: TResolverUnits; ALookup: TResolverLookup);
    /// <summary>Hat die Routine mit dem Kopf AHeader ein Result: Ergebnistyp im Kopf oder Kurzform einer Funktion
    /// ohne Parameterliste und Ergebnistyp (function TFoo.Bar;). In der Kurzform verdeckt Result wie sonst auch
    /// eine Eigenschaft Result der Klasse.</summary>
    function HasResult(AHeader: TSyntaxNode): Boolean;
    /// <summary>Knoten ANode des Baums als lokaler Name AName.</summary>
    function FromNode(ANode: TSyntaxNode; const AName: string; AKind: TIndexSymbolKind;
      AIsParameter: Boolean): TResolvedSymbol;
    /// <summary>Lokaler Typ ATypeName, wie er an der Deklaration des lokalen Namens ALocal gilt (type-Abschnitt
    /// der Routine oder einer umgebenden Routine). False bei Namen außerhalb der Datei der Stelle, qualifizierten
    /// oder generischen Typtexten und Typparametern.</summary>
    function LocalType(const ALocal: TResolvedSymbol; const ATypeName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Lokaler Name AName an der Stelle, innerste Routine zuerst.</summary>
    function LookupLocal(const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Deklarationsteil von ANode: Wie dcc gilt bei doppelt deklarierten Variablen die letzte (#1369).
    /// </summary>
    function LookupInDeclarations(ANode: TSyntaxNode; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Inline-Variablen in ANode vor der Stelle; verschachtelte Routinen nicht.</summary>
    function LookupInlineVars(ANode: TSyntaxNode; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Alle gleichnamigen verschachtelten Routinen neben der lokalen Routine ASymbol (#881), also
    /// ihre Überladungen in derselben umgebenden Routine, ASymbol eingeschlossen.</summary>
    function LocalOverloads(const ASymbol: TResolvedSymbol): TArray<TResolvedSymbol>;
    /// <summary>Überladene freie Routinen derselben Unit; bei verschachtelten Routinen die der umgebenden Routine
    /// (#881).</summary>
    function UnitRoutines(const ASymbol: TResolvedSymbol): TArray<TResolvedSymbol>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Lexer;

/// <summary>Hat die Deklaration ADeclared dieselben Parametertypen wie die Routine ARoutine des Baums? Dann ist
/// sie dieselbe Routine und keine andere Überladung.</summary>
function SameParamTypes(const ADeclared: TResolvedSymbol; ARoutine: TSyntaxNode): Boolean;
var
  mMinArgs, mMaxArgs, mIndex: Integer;
  mTypes: TArray<string>;
begin
  TIndexExtractor.ParamInfo(ARoutine, mMinArgs, mMaxArgs, mTypes);
  Result := Length(mTypes) = Length(ADeclared.ParamTypes);
  if Result then
  begin
    for mIndex := 0 to High(mTypes) do
    begin
      if not SameText(Trim(mTypes[mIndex]), Trim(ADeclared.ParamTypes[mIndex])) then
      begin
        Exit(False);
      end;
    end;
  end;
end;

/// <summary>Hat die Deklaration ANode eine Typangabe ohne Namen (array, set, record, Prozedurtyp …)?</summary>
function HasAnonymousType(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if ANode[mIndex].Kind in [TSyntaxKind.ArrayType, TSyntaxKind.PointerType, TSyntaxKind.ClassOfType,
      TSyntaxKind.SetType, TSyntaxKind.RecordType, TSyntaxKind.ProcedureType, TSyntaxKind.FileType,
      TSyntaxKind.EnumType, TSyntaxKind.SubrangeType] then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Ausdruck, aus dem der Typ einer Deklaration ohne Typangabe folgt; nil ohne.</summary>
function InitializerOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  // var X := TFoo.Create; const C = 5; for var I := 0 ...: Typ aus dem Ausdruck. Eine Typangabe ohne Namen
  // (const Klassen: array[0..1] of TFooClass = (TFoo, TBar)) hat keinen Typ des Ausdrucks: Das erste Element
  // der Liste ist nicht der Typ der Konstanten (#1326).
  if (ANode.Kind in [TSyntaxKind.InlineVar, TSyntaxKind.InlineConst, TSyntaxKind.ConstDecl]) and
    (ANode.ChildCount > 0) and not HasAnonymousType(ANode) then
  begin
    Result := ANode[ANode.ChildCount - 1];
  end
  else if (ANode.Kind = TSyntaxKind.ForStatement) and (ANode.ChildCount > 0) then
  begin
    Result := ANode[0];
  end;
end;

{ TResolverLocals }

constructor TResolverLocals.Create(APlace: TResolverPlace; AUnits: TResolverUnits; ALookup: TResolverLookup);
begin
  inherited Create;
  FPlace := APlace;
  FUnits := AUnits;
  FLookup := ALookup;
end;

function TResolverLocals.NamedLocal(ANode: TSyntaxNode; const AName: string; AKind: TIndexSymbolKind;
  AIsParameter: Boolean; out AResult: TResolvedSymbol): Boolean;
var
  mName: string;
begin
  for mName in ANode.Name.Split([',']) do
  begin
    // Deklarierte Namen tragen im Baum das Escape-& (&Type: string), gesucht wird ohne.
    if SameText(TPascalLexer.PlainName(mName.Trim), AName) then
    begin
      AResult := FromNode(ANode, TPascalLexer.PlainName(mName.Trim), AKind, AIsParameter);
      Exit(True);
    end;
  end;
  Result := False;
end;

function TResolverLocals.LookupInChild(AChild: TSyntaxNode; const AName: string; AFoundBefore: Boolean;
  out AFound: TResolvedSymbol; out AFinal: Boolean): Boolean;
begin
  AFinal := False;
  Result := False;
  case AChild.Kind of
    TSyntaxKind.VarSection, TSyntaxKind.ConstSection, TSyntaxKind.TypeSection:
      begin
        Result := LookupInDeclarations(AChild, AName, AFound);
        AFinal := Result and not (AFound.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Constant]);
      end;
    TSyntaxKind.VarDecl, TSyntaxKind.ConstDecl:
      Result := NamedLocal(AChild, AName, TResolverNodes.DeclarationKind(AChild), False, AFound);
    TSyntaxKind.TypeDecl:
      begin
        Result := not AFoundBefore and SameText(TPascalLexer.PlainName(AChild.Name), AName);
        if Result then
        begin
          AFound := FromNode(AChild, AName, TIndexSymbolKind.TypeAlias, False);
        end
        else
        begin
          Result := not AFoundBefore and LocalEnumValue(AChild, AName, AFound);
        end;
        AFinal := Result;
      end;
    TSyntaxKind.RoutineDecl:
      begin
        Result := not AFoundBefore and SameText(TPascalLexer.PlainName(AChild.Name), AName);
        AFinal := Result;
        if Result then
        begin
          AFound := FromNode(AChild, AName, TIndexSymbolKind.Routine, False);
        end;
      end;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

function TResolverLocals.LocalEnumValue(ADecl: TSyntaxNode; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mBody, mValue: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mBody := ADecl.FindChild(TSyntaxKind.EnumType);
  if mBody = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mBody.ChildCount - 1 do
  begin
    mValue := mBody[mIndex];
    if (mValue.Kind = TSyntaxKind.Identifier) and SameText(TPascalLexer.PlainName(mValue.Name), AName) then
    begin
      AResult := FromNode(mValue, AName, TIndexSymbolKind.EnumMember, False);
      // Typ des Werts ist der lokale Typ; LocalType findet ihn an dieser Stelle.
      AResult.TypeName := ADecl.Name;
      AResult.TypeArgs := '';
      AResult.Initializer := nil;
      Exit(True);
    end;
  end;
end;

/// <summary>Offset des ersten Tokens ab APosition in ATree; -1 ohne.</summary>
function OffsetAt(ATree: TSyntaxTree; const APosition: TTextPosition): Integer;
var
  mTokens: TArray<TPascalToken>;
  mLow, mHigh, mMiddle: Integer;
begin
  mTokens := ATree.Tokens;
  // Binäre Suche: Die Tokens liegen nach Position sortiert.
  mLow := 0;
  mHigh := High(mTokens);
  Result := -1;
  while mLow <= mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if (mTokens[mMiddle].StartPos.Line < APosition.Line) or ((mTokens[mMiddle].StartPos.Line = APosition.Line) and
      (mTokens[mMiddle].StartPos.Character < APosition.Character)) then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      Result := mTokens[mMiddle].Offset;
      mHigh := mMiddle - 1;
    end;
  end;
end;

/// <summary>Einfacher Typname ohne Unit, Punkt und Typargumente.</summary>
function IsPlainTypeName(const ATypeName: string): Boolean;
begin
  Result := (ATypeName <> '') and (Pos('.', ATypeName) = 0) and (Pos('<', ATypeName) = 0);
end;

function TResolverLocals.LocalType(const ALocal: TResolvedSymbol; const ATypeName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mOffset, mSavedOffset: Integer;
begin
  Result := False;
  if (ALocal.Kind <> TResolvedKind.Local) or (FPlace.Tree = nil) or not FPlace.IsCurrentFile(ALocal.FileName) or
    not IsPlainTypeName(ATypeName) then
  begin
    Exit;
  end;
  mOffset := OffsetAt(FPlace.Tree, ALocal.Range.StartPos);
  if mOffset < 0 then
  begin
    Exit;
  end;
  // Gesucht wird an der Deklaration: Eine verschachtelte Routine an der Stelle kann einen gleichnamigen Typ haben.
  mSavedOffset := FPlace.Offset;
  FPlace.Offset := mOffset;
  try
    Result := LookupLocal(ATypeName, AResult);
  finally
    FPlace.Offset := mSavedOffset;
  end;
  Result := Result and (AResult.SymbolKind = TIndexSymbolKind.TypeAlias) and not AResult.IsTypeParameter and
    not (AResult.Range.StartPos = ALocal.Range.StartPos);
end;

function TResolverLocals.InlineDeclaration(ANode: TSyntaxNode; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
begin
  if ANode.Kind in [TSyntaxKind.InlineVar, TSyntaxKind.InlineConst] then
  begin
    Exit(NamedLocal(ANode, AName, TIndexSymbolKind.Variable, False, AResult));
  end;
  // for var I := ... und for var X in ... (#1239): gilt nur in der Schleife.
  // on E: EFehler do … gilt nur in seiner Anweisung und verdeckt eine gleichnamige Variable der Routine.
  Result := (ANode.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.ExceptionHandler]) and
    TResolverNodes.Contains(ANode, FPlace.Offset) and SameText(TPascalLexer.PlainName(ANode.Name), AName) and
    ((ANode.Kind = TSyntaxKind.ExceptionHandler) or IsForVar(ANode));
  if Result then
  begin
    AResult := FromNode(ANode, AName, TIndexSymbolKind.Variable, False);
  end;
end;

function TResolverLocals.IsForVar(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  mIndex := FPlace.Tree.FirstTokenFrom(ANode.StartOffset);
  Result := (mIndex < High(FPlace.Tree.Tokens)) and FPlace.Tree.Tokens[mIndex].IsKeyword('for') and
    FPlace.Tree.Tokens[mIndex + 1].IsKeyword('var');
end;

function TResolverLocals.LookupInHeader(ARoutine: TSyntaxNode; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mHeader: TSyntaxNode;
begin
  mHeader := TResolverNodes.RoutineHeaderOf(ARoutine);
  Result := (mHeader <> nil) and (LookupParameter(mHeader, AName, AResult) or
    LookupTypeParameter(mHeader, AName, AResult) or LookupResult(ARoutine, mHeader, AName, AResult));
end;

function TResolverLocals.LookupParameter(AHeader: TSyntaxNode; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mParams: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mParams := AHeader.FindChild(TSyntaxKind.Parameters);
  if mParams = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mParams.ChildCount - 1 do
  begin
    if (mParams[mIndex].Kind = TSyntaxKind.Parameter) and
      NamedLocal(mParams[mIndex], AName, TIndexSymbolKind.Variable, True, AResult) then
    begin
      Exit(True);
    end;
  end;
end;

function TResolverLocals.LookupTypeParameter(AHeader: TSyntaxNode; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mGroup, mIndex: Integer;
  mParam: TSyntaxNode;
begin
  for mGroup := 0 to AHeader.ChildCount - 1 do
  begin
    if AHeader[mGroup].Kind <> TSyntaxKind.GenericParams then
    begin
      Continue;
    end;
    for mIndex := 0 to AHeader[mGroup].ChildCount - 1 do
    begin
      mParam := AHeader[mGroup][mIndex];
      if SameText(mParam.Name, AName) then
      begin
        AResult := FromNode(mParam, mParam.Name, TIndexSymbolKind.TypeAlias, False);
        AResult.IsTypeParameter := True;
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function TResolverLocals.LookupResult(ARoutine, AHeader: TSyntaxNode; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mDeclared: TResolvedSymbol;
begin
  Result := SameText(AName, 'Result') and HasResult(AHeader);
  if not Result then
  begin
    Exit;
  end;
  AResult := FromNode(AHeader, 'Result', TIndexSymbolKind.Variable, False);
  AResult.SelectionRange := AResult.Range;
  // Weicht der Kopf im implementation-Teil vom interface-Teil ab (E2037), gilt wie bei dcc der
  // Ergebnistyp aus dem interface-Teil (#1369, Fall Cm.E2037).
  if InterfaceRoutine(ARoutine, mDeclared) then
  begin
    AResult.TypeName := mDeclared.TypeName;
    AResult.TypeArgs := mDeclared.TypeArgs;
  end;
end;

function TResolverLocals.HasResult(AHeader: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mTokens: TArray<TPascalToken>;
begin
  Result := AHeader.FindChild(TSyntaxKind.TypeReference) <> nil;
  if Result or not TRoutineSignatures.IsShortForm(AHeader) then
  begin
    Exit;
  end;
  mTokens := FPlace.Tree.Tokens;
  mIndex := FPlace.Tree.FirstTokenFrom(AHeader.StartOffset);
  while (mIndex <= High(mTokens)) and (mTokens[mIndex].Kind = TPascalTokenKind.Comment) do
  begin
    Inc(mIndex);
  end;
  if (mIndex <= High(mTokens)) and SameText(mTokens[mIndex].Text, 'class') then
  begin
    Inc(mIndex);
  end;
  Result := (mIndex <= High(mTokens)) and SameText(mTokens[mIndex].Text, 'function');
end;

function TResolverLocals.InterfaceRoutine(ARoutine: TSyntaxNode; out ADeclared: TResolvedSymbol): Boolean;
begin
  Result := (ARoutine.Parent <> nil) and (ARoutine.Parent.Kind = TSyntaxKind.ImplementationSection) and
    (Pos('.', ARoutine.Name) = 0) and FLookup.LookupInUnit(FPlace.Current, ARoutine.Name, True, False, ADeclared);
  if Result then
  begin
    Result := (ADeclared.SymbolKind = TIndexSymbolKind.Routine) and (ADeclared.TypeName <> '') and
      not ContainsText(ADeclared.Signature, 'overload') and SameParamTypes(ADeclared, ARoutine);
  end;
end;

function TResolverLocals.FromNode(ANode: TSyntaxNode; const AName: string; AKind: TIndexSymbolKind;
  AIsParameter: Boolean): TResolvedSymbol;
var
  mIndex: Integer;
  mTree: TSyntaxTree;
begin
  mTree := FPlace.Tree;
  Result := TResolvedSymbol.Empty;
  Result.Kind := TResolvedKind.Local;
  Result.Name := AName;
  Result.UnitName := FPlace.Current.UnitName;
  Result.FileName := FPlace.Current.FileName;
  Result.Range := TTextRange.Create(ANode.StartPos, ANode.EndPos);
  Result.SelectionRange := Result.Range;
  // Auswahl auf den Namen selbst legen; ab dem ersten Token des Knotens, nicht ab Dateianfang: Das
  // kostete je lokalem Namen einen Lauf über alle Tokens davor (spürbar in großen Units).
  for mIndex := mTree.FirstTokenFrom(ANode.StartOffset) to High(mTree.Tokens) do
  begin
    if mTree.Tokens[mIndex].Offset >= ANode.EndOffset then
    begin
      Break;
    end;
    if (mTree.Tokens[mIndex].Kind = TPascalTokenKind.Identifier) and
      (SameText(mTree.Tokens[mIndex].Text, AName) or SameText(mTree.Tokens[mIndex].Text, '&' + AName)) then
    begin
      Result.SelectionRange := TTextRange.Create(mTree.Tokens[mIndex].StartPos, mTree.Tokens[mIndex].EndPos);
      Break;
    end;
  end;
  Result.SymbolKind := AKind;
  Result.TypeName := TIndexExtractor.DeclaredType(ANode);
  if Result.TypeName <> '' then
  begin
    Result.TypeArgs := TIndexExtractor.GenericArgsText(TIndexExtractor.DeclaredTypeNode(ANode));
  end
  else
  begin
    Result.Initializer := InitializerOf(ANode);
  end;
  Result.IsParameter := AIsParameter;
  if AKind in cRoutineKinds then
  begin
    TIndexExtractor.ParamInfo(ANode, Result.MinArgs, Result.MaxArgs, Result.ParamTypes);
  end;
end;

/// <summary>Der Teil von ARoutine mit Parametern und Ergebnistyp, der AOffset enthält; nil, wenn AOffset nicht
/// darin liegt. Bei einer anonymen Methode die Parameterliste oder der Ergebnistyp.</summary>
function HeaderPartAt(ARoutine: TSyntaxNode; AOffset: Integer): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  if ARoutine.Kind <> TSyntaxKind.AnonymousMethod then
  begin
    Result := TResolverNodes.RoutineHeaderOf(ARoutine);
    if (Result <> nil) and ((AOffset < Result.StartOffset) or (AOffset >= Result.EndOffset)) then
    begin
      Result := nil;
    end;
    Exit;
  end;
  for mIndex := 0 to ARoutine.ChildCount - 1 do
  begin
    if (ARoutine[mIndex].Kind in [TSyntaxKind.Parameters, TSyntaxKind.TypeReference]) and
      (AOffset >= ARoutine[mIndex].StartOffset) and (AOffset < ARoutine[mIndex].EndOffset) then
    begin
      Exit(ARoutine[mIndex]);
    end;
  end;
end;

function TResolverLocals.InHeaderType(ARoutine: TSyntaxNode): Boolean;
var
  mNode, mInner: TSyntaxNode;
begin
  mNode := HeaderPartAt(ARoutine, FPlace.Offset);
  if mNode = nil then
  begin
    Exit(False);
  end;
  // Der Name eines Typs ist kein eigener Knoten: Der innerste Knoten um die Stelle ist dann die Typangabe selbst.
  mInner := TResolverNodes.ChildAround(mNode, FPlace.Offset);
  while mInner <> nil do
  begin
    mNode := mInner;
    mInner := TResolverNodes.ChildAround(mNode, FPlace.Offset);
  end;
  Result := mNode.Kind = TSyntaxKind.TypeReference;
end;

function TResolverLocals.LookupLocal(const AName: string; out AResult: TResolvedSymbol): Boolean;
var
  mRoutine: TSyntaxNode;
begin
  for mRoutine in FPlace.EnclosingRoutines do
  begin
    // Typangaben im Kopf (WParam: WPARAM, Ergebnistyp) sehen die Parameter, Result und lokalen Namen der Routine
    // noch nicht, nur ihre Typparameter (#1896).
    if InHeaderType(mRoutine) then
    begin
      if LookupTypeParameter(TResolverNodes.RoutineHeaderOf(mRoutine), AName, AResult) then
      begin
        Exit(True);
      end;
      Continue;
    end;
    if LookupInlineVars(mRoutine, AName, AResult) or LookupInHeader(mRoutine, AName, AResult) or
      LookupInDeclarations(mRoutine, AName, AResult) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TResolverLocals.LookupInDeclarations(ANode: TSyntaxNode; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mIndex: Integer;
  mFound: TResolvedSymbol;
  mFinal: Boolean;
begin
  // Doppelt deklarierte Variablen und Konstanten (E2004): Wie dcc gilt die letzte Deklaration (#1369, Fall
  // Cm.E2004: "mZahl: Integer; mZahl: string" macht "mZahl := 1" zu E2010 'string' und 'Integer').
  Result := False;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if LookupInChild(ANode[mIndex], AName, Result, mFound, mFinal) then
    begin
      AResult := mFound;
      Result := True;
      if mFinal then
      begin
        Exit;
      end;
    end;
  end;
end;

function TResolverLocals.LookupInlineVars(ANode: TSyntaxNode; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mChild: TSyntaxNode;
  mFound: TResolvedSymbol;
begin
  // Inline-Variablen gelten ab ihrer Deklaration; verschachtelte Routinen nicht durchsuchen. Der letzte Treffer ist der
  // innerste: Nur umschließende Knoten werden durchsucht, von außen nach innen. Iterativ mit eigenem
  // Stapel: Der Weg zum Cursor kann durch lange Ausdrucksketten führen.
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    TResolverNodes.PushChildrenBefore(mPending, ANode, FPlace.Offset);
    while mPending.Count > 0 do
    begin
      mChild := mPending.Pop;
      if InlineDeclaration(mChild, AName, mFound) then
      begin
        AResult := mFound;
        Result := True;
      end;
      if not (mChild.Kind in [TSyntaxKind.InlineVar, TSyntaxKind.InlineConst,
        TSyntaxKind.RoutineDecl]) and TResolverNodes.Contains(mChild, FPlace.Offset) then
      begin
        TResolverNodes.PushChildrenBefore(mPending, mChild, FPlace.Offset);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Kann ANode die Zeile ALine enthalten? Unbekanntes Ende (0:0) zählt als ja.</summary>
function MayContainLine(ANode: TSyntaxNode; ALine: Integer): Boolean;
var
  mEndKnown: Boolean;
begin
  mEndKnown := (ANode.EndPos.Line > 0) or (ANode.EndPos.Character > 0);
  Result := (ANode.StartPos.Line <= ALine) and (not mEndKnown or (ANode.EndPos.Line >= ALine));
end;

function TResolverLocals.LocalOverloads(const ASymbol: TResolvedSymbol): TArray<TResolvedSymbol>;
var
  mNode, mParent, mSibling: TSyntaxNode;
  mIndex: Integer;
  mStartPos: TTextPosition;
  mName: string;
begin
  Result := [ASymbol];
  if (ASymbol.Kind <> TResolvedKind.Local) or (ASymbol.SymbolKind <> TIndexSymbolKind.Routine) or
    (FPlace.Tree = nil) then
  begin
    Exit;
  end;
  mStartPos := ASymbol.Range.StartPos;
  mName := ASymbol.Name;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mNode := FPlace.Tree.Root.Search(
    function(AVisited: TSyntaxNode): TSyntaxSearchStep
    begin
      if (AVisited.Kind = TSyntaxKind.RoutineDecl) and (AVisited.StartPos = mStartPos) and
        SameText(TPascalLexer.PlainName(AVisited.Name), mName) then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      // Nur in Knoten, die die Zeile umfassen: Vorher lief jede Auflösung einer lokalen Routine durch den
      // ganzen Baum, quadratisch in der Länge der Unit (verschachtelte Routinen in großen Units).
      if not MayContainLine(AVisited, mStartPos.Line) then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      Result := TSyntaxSearchStep.Descend;
    end);
  if (mNode = nil) or (mNode.Parent = nil) then
  begin
    Exit;
  end;
  mParent := mNode.Parent;
  // Überladungen stehen in derselben umgebenden Routine, vor oder hinter ASymbol; in der Reihenfolge der
  // Deklaration, unabhängig davon, welche die Auflösung gewählt hat.
  Result := nil;
  for mIndex := 0 to mParent.ChildCount - 1 do
  begin
    mSibling := mParent[mIndex];
    if mSibling = mNode then
    begin
      TResolvedSymbol.AddDistinct(Result, ASymbol);
    end
    else if (mSibling.Kind = TSyntaxKind.RoutineDecl) and
      SameText(TPascalLexer.PlainName(mSibling.Name), ASymbol.Name) then
    begin
      TResolvedSymbol.AddDistinct(Result, FromNode(mSibling, ASymbol.Name, TIndexSymbolKind.Routine, False));
    end;
  end;
end;

function TResolverLocals.UnitRoutines(const ASymbol: TResolvedSymbol): TArray<TResolvedSymbol>;
var
  mOwner: TUnitIndex;
  mPosition: Integer;
  mSameUnit: Boolean;
begin
  if (ASymbol.Kind = TResolvedKind.Local) and (ASymbol.SymbolKind = TIndexSymbolKind.Routine) then
  begin
    Exit(LocalOverloads(ASymbol));
  end;
  Result := [ASymbol];
  if (ASymbol.Kind <> TResolvedKind.Symbol) or (ASymbol.SymbolKind <> TIndexSymbolKind.Routine) or
    (ASymbol.Container <> '') or not FUnits.UnitOf(ASymbol, mOwner) then
  begin
    Exit;
  end;
  mSameUnit := FPlace.IsCurrentFile(mOwner.FileName);
  for mPosition in mOwner.SymbolsNamed(ASymbol.Name) do
  begin
    if (mOwner.Symbols[mPosition].Kind = TIndexSymbolKind.Routine) and (mOwner.Symbols[mPosition].Container = '') and
      (mSameUnit or mOwner.Symbols[mPosition].InInterface) then
    begin
      TResolvedSymbol.AddDistinct(Result, TResolvedSymbol.FromIndex(mOwner, mOwner.Symbols[mPosition]));
    end;
  end;
end;

end.
