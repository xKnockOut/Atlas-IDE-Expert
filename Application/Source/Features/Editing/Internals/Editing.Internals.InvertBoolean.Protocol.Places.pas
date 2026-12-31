/// <summary>„Boolean umkehren“ über das Protokoll: Stellen je Datei sammeln – Verweise, Variablen, Startwerte,
/// Funktionen mit Settern, Parameter.</summary>
/// <remarks>
/// „Boolean umkehren“ über das Protokoll (#715): Stellen je Datei sammeln – Verweise, Variablen
/// und Startwerte, Funktionen samt Settern, Parameter (#3096: aus Editing.Internals.InvertBoolean.Protocol gelöst).
/// Properties, Formulare und das Ergebnis ergänzt Editing.Internals.InvertBoolean.Protocol.Plan.</remarks>
unit Editing.Internals.InvertBoolean.Protocol.Places;

interface

uses
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Editing.Internals.InvertBoolean,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References,
  Editing.Internals.ChangeSignature.Protocol,
  Editing.Internals.InvertBoolean.Protocol.Shared;

type
  TSourceFile = class(TParsedFile)
  public
    Lines: TLineTable;
    Targets: TInvertTargets;
    Extra: TArray<TTextEdit>;
    Resolver: TNameResolver;
    /// <summary>Offset von APosition im Text der Datei.</summary>
    function Offset(const APosition: TTextPosition): Integer;
    /// <summary>Index des Tokens genau an APosition; -1 ohne.</summary>
    function TokenAt(const APosition: TTextPosition): Integer;
    /// <summary>True, wenn das Argument AArgument von ACall an einen var- oder out-Parameter geht; False ohne
    /// Namensauflösung.</summary>
    function IsVarArgument(ACall: TSyntaxNode; AArgument: Integer): Boolean;
  end;

  /// <summary>Sammelt die Stellen je Datei: Verweise, Variablen, Funktionen und Parameter.</summary>
  TInvertPlanPlaces = class
  protected
    FResolver: TNameResolver;
    FContext: TInvertBooleanContext;
    FFileName: string;
    FText: string;
    FTree: TSyntaxTree;
    FSources: TObjectDictionary<string, TSourceFile>;
    FForms: TDictionary<string, TArray<TTextEdit>>;
  public
    Order: TList<string>;
    FormOrder: TList<string>;
    Warnings: TArray<string>;
    /// <summary>Sammler für das Symbol in AFileName mit Text AText und Syntaxbaum ATree (gehört dem
    /// Aufrufer).</summary>
    constructor Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const AContext: TInvertBooleanContext);
    destructor Destroy; override;
    /// <summary>Datei AFileName mit Text und Syntaxbaum, einmal gelesen; nil, wenn sie sich nicht lesen
    /// lässt.</summary>
    function Source(const AFileName: string): TSourceFile;
    /// <summary>Vorgeschlagener Gegenname zu AName nach den Gegensätzen und dem Präfix des Kontexts.</summary>
    function Suggest(const AName: string): string;
    /// <summary>Mitglied AName der Klasse AContainer aus der Datei AFileName.</summary>
    function Member(const AFileName, AContainer, AName: string; out ASymbol: TResolvedSymbol): Boolean;
    /// <summary>Property der Klasse, die AName liest oder schreibt; ''.</summary>
    function AccessingProperty(const AFileName, AContainer, AName: string): string;
    /// <summary>Hängt die Warnung AText an, ohne Doppelte.</summary>
    procedure Warn(const AText: string);
    /// <summary>Verweise samt Deklaration; AAccessorCheck: Fail, wenn eine Property es liest oder schreibt.
    /// </summary>
    procedure AddReferences(const AFileName: string; const APosition: TTextPosition; const ANewName: string;
      AInvert, AAccessorCheck: Boolean);
    /// <summary>Nimmt Verweise und Startwert der Variablen auf; mit AAccessorCheck Fehler, wenn das Feld Zugriff einer
    /// Property ist.</summary>
    procedure AddVariable(const ASymbol: TResolvedSymbol; const ANewName: string; AAccessorCheck: Boolean);
    /// <summary>Nimmt die Funktion an APosition samt Überschreibungen, Rümpfen und Aufrufen auf.</summary>
    procedure AddFunction(const AFileName: string; const APosition: TTextPosition; const ANewName: string;
      AAccessorCheck: Boolean);
    /// <summary>Nimmt den Setter an APosition samt Familie auf; sein Argument wird verneint.</summary>
    procedure AddSetter(const AFileName: string; const APosition: TTextPosition; const ANewName: string);
    /// <summary>Nimmt den Parameter samt gleichem Parameter der Familie und den Argumenten der Aufrufe auf.</summary>
    procedure AddParameter(const ASymbol: TResolvedSymbol; const ANewName: string);
    /// <summary>Kehrt den Startwert um: Felder und globale Variablen beginnen mit False und müssen nun mit True
    /// starten.</summary>
    procedure AddStartValue(const ASymbol: TResolvedSymbol; const ANewName: string);
    /// <summary>Warnt vor Zeichenketten mit dem alten Namen AOld, die RTTI danach nicht mehr findet.</summary>
    procedure CheckStrings(const AOld: string);
    /// <summary>Edits im Formular zu AFileName; nil ohne Formular.</summary>
    function FormEdits(const AFileName: string): TArray<TTextEdit>;
    /// <summary>Quelltext AFileName; Fail, wenn er sich nicht lesen lässt.</summary>
    function ReadableSource(const AFileName: string): TSourceFile;
    function ReferenceToken(const ALocation: TReferenceLocation; out AUnit: TSourceFile; out AToken: Integer): Boolean;
    /// <summary>Hängt alle Warnungen aus ATexts an.</summary>
    procedure WarnAll(const ATexts: TArray<string>);
    /// <summary>Setzt das Feld in den Konstruktoren seiner Klasse auf True; außerhalb einer Klasse nur eine
    /// Warnung.</summary>
    procedure AddFieldStart(AUnit: TSourceFile; AToken: Integer; const ASymbol: TResolvedSymbol;
      const ANewName: string);
    /// <summary>Fail, wenn die Funktion Zugriffsmethode einer Property ist.</summary>
    procedure CheckFunctionAccessor(const AFamily: TRoutineFamily; AOrigin: TSourceFile;
      const APosition: TTextPosition);
    /// <summary>Benennt den Parameter AParameter in AItem um und verneint seine Verwendungen im Rumpf.</summary>
    procedure AddParameterIn(const AItem: TRoutineFamilyHeader; AParameter: Integer; const ASymbol: TResolvedSymbol;
      const ANewName: string);
  end;

/// <summary>Token des Namens der Property ASymbol und ihre Deklaration; Fail ohne.</summary>
function PropertyDecl(AUnit: TSourceFile; const ASymbol: TResolvedSymbol; out AToken: Integer): TSyntaxNode;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Names,
  Atlas.Text.Arrays,
  Atlas.Text.PathKeys,
  Editing.Internals.InvertBoolean.Protocol.Target;

/// <summary>Ansatz für TChangeSignatureProtocol.Family an APosition, ohne Abbruch.</summary>
function FamilySource(AResolver: TNameResolver; const AContext: TInvertBooleanContext; ATree: TSyntaxTree;
  const AFileName: string; const APosition: TTextPosition): TChangeSignatureSource;
begin
  Result := Default(TChangeSignatureSource);
  Result.Resolver := AResolver;
  Result.Index := AContext.Index;
  Result.Tree := ATree;
  Result.FileName := AFileName;
  Result.Position := APosition;
  Result.Files := AContext.Files;
  Result.ReadText := AContext.ReadText;
end;

{ TSourceFile }

function TSourceFile.Offset(const APosition: TTextPosition): Integer;
begin
  Result := Lines.OffsetAt(APosition);
end;

function TSourceFile.TokenAt(const APosition: TTextPosition): Integer;
begin
  Result := TokenExactly(Tree.Tokens, Offset(APosition));
end;

function TSourceFile.IsVarArgument(ACall: TSyntaxNode; AArgument: Integer): Boolean;
var
  mCallee: TSyntaxNode;
  mCandidate: TResolvedSymbol;
  mModifier: string;
  mIndex: Integer;
  mTokens: TArray<TPascalToken>;
begin
  Result := False;
  if (Resolver = nil) or (ACall.ChildCount = 0) then
  begin
    Exit;
  end;
  mCallee := ACall[0];
  // Der Name ist das letzte Token des Aufgerufenen (Obj.Toggle → Toggle).
  mTokens := Tree.Tokens;
  for mIndex := High(mTokens) downto 0 do
  begin
    if (mTokens[mIndex].Offset < mCallee.EndOffset) and (mTokens[mIndex].Kind = TPascalTokenKind.Identifier) then
    begin
      for mCandidate in Resolver.ResolveAll(Tree, FileName, mTokens[mIndex].StartPos) do
      begin
        mModifier := ParameterModifierOf(mCandidate.Signature, AArgument);
        if (mModifier = 'var') or (mModifier = 'out') then
        begin
          Exit(True);
        end;
      end;
      Exit;
    end;
  end;
end;

{ TInvertPlanPlaces }

constructor TInvertPlanPlaces.Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
  const AContext: TInvertBooleanContext);
begin
  inherited Create;
  FResolver := AResolver;
  FTree := ATree;
  FFileName := AFileName;
  FText := AText;
  FContext := AContext;
  FSources := TObjectDictionary<string, TSourceFile>.Create([doOwnsValues]);
  FForms := TDictionary<string, TArray<TTextEdit>>.Create;
  Order := TList<string>.Create;
  FormOrder := TList<string>.Create;
end;

destructor TInvertPlanPlaces.Destroy;
begin
  FormOrder.Free;
  Order.Free;
  FForms.Free;
  FSources.Free;
  inherited;
end;

function TInvertPlanPlaces.Source(const AFileName: string): TSourceFile;
var
  mText: string;
  mCreated: TSourceFile;
begin
  if FSources.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Exit;
  end;
  Result := nil;
  if TPathKeys.Same(AFileName, FFileName) then
  begin
    Result := TSourceFile.Create;
    Result.Text := FText;
    Result.Tree := FTree;
  end
  else if Assigned(FContext.ReadText) and FContext.ReadText(AFileName, mText) then
  begin
    Result := TSourceFile.Create;
    Result.Text := mText;
    Result.Tree := TSyntaxTreeCache.Parse(mText);
    Result.OwnsTree := True;
  end;
  if Result = nil then
  begin
    Exit;
  end;
  Result.FileName := AFileName;
  Result.Lines := TLineTable.Build(Result.Text);
  Result.Resolver := FResolver;
  // Methodenzeiger über eine lokale Variable: Result lässt sich nicht erfassen (E2555).
  mCreated := Result;
  Result.Targets.VarArgument := mCreated.IsVarArgument;
  FSources.Add(TPathKeys.KeyOf(AFileName), Result);
  Order.Add(AFileName);
end;

function TInvertPlanPlaces.Suggest(const AName: string): string;
begin
  Result := TInvertBoolean.Suggest(AName, FContext.Antonyms, FContext.Prefix);
end;

function TInvertPlanPlaces.Member(const AFileName, AContainer, AName: string; out ASymbol: TResolvedSymbol): Boolean;
var
  mUnit_: TSourceFile;
  mSymbol: TIndexSymbol;
begin
  Result := False;
  ASymbol := Default(TResolvedSymbol);
  mUnit_ := Source(AFileName);
  if (mUnit_ = nil) or (mUnit_.Tree = nil) then
  begin
    Exit;
  end;
  for mSymbol in FResolver.ExtractedUnit(mUnit_.Tree, AFileName).Symbols do
  begin
    if SameText(mSymbol.Container, AContainer) and SameText(mSymbol.Name, AName) and
      (mSymbol.Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Method]) then
    begin
      ASymbol.Kind := TResolvedKind.Symbol;
      ASymbol.Name := mSymbol.Name;
      ASymbol.Container := mSymbol.Container;
      ASymbol.SymbolKind := mSymbol.Kind;
      ASymbol.FileName := AFileName;
      ASymbol.Range := mSymbol.Range;
      ASymbol.SelectionRange := mSymbol.SelectionRange;
      ASymbol.TypeName := mSymbol.TypeName;
      ASymbol.Visibility := mSymbol.Visibility;
      ASymbol.Signature := mSymbol.Signature;
      Exit(True);
    end;
  end;
end;

/// <summary>Liegt ANode (Property) in der Klasse AContainer?</summary>
function IsPropertyOf(ANode: TSyntaxNode; const AContainer: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.PropertyDecl) and (ANode.Parent <> nil) and (ANode.Parent.Parent <> nil) and
    SameText(ANode.Parent.Parent.Name, AContainer);
end;

/// <summary>Nennt die Property ANode AName in read oder write?</summary>
function ClauseMentions(const ATokens: TArray<TPascalToken>; ANode: TSyntaxNode; const AName: string): Boolean;
var
  mIndex: Integer;
  mInClause: Boolean;
begin
  mInClause := False;
  mIndex := TSyntaxTree.FirstTokenOf(ATokens, ANode.StartOffset);
  while (mIndex < High(ATokens)) and (ATokens[mIndex].Offset < ANode.EndOffset) do
  begin
    if MatchText(ATokens[mIndex].Text, ['read', 'write']) then
    begin
      mInClause := True;
    end
    else if mInClause and SameText(ATokens[mIndex].Text, AName) then
    begin
      Exit(True);
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

function TInvertPlanPlaces.AccessingProperty(const AFileName, AContainer, AName: string): string;
var
  mUnit: TSourceFile;
  mTokens: TArray<TPascalToken>;
  mFound: string;
begin
  Result := '';
  mUnit := Source(AFileName);
  if (mUnit = nil) or (mUnit.Tree = nil) or (AContainer = '') then
  begin
    Exit;
  end;
  mTokens := mUnit.Tree.Tokens;
  mFound := '';
  mUnit.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := mFound = '';
      if Result and IsPropertyOf(ANode, AContainer) and ClauseMentions(mTokens, ANode, AName) then
      begin
        mFound := ANode.Name;
      end;
    end);
  Result := mFound;
end;

procedure TInvertPlanPlaces.Warn(const AText: string);
begin
  TTextArrays.AddText(Warnings, AText);
end;

procedure TInvertPlanPlaces.AddVariable(const ASymbol: TResolvedSymbol; const ANewName: string; AAccessorCheck: Boolean);
var
  mOwner: string;
begin
  if AAccessorCheck and (ASymbol.SymbolKind = TIndexSymbolKind.Field) then
  begin
    mOwner := AccessingProperty(ASymbol.FileName, ASymbol.Container, ASymbol.Name);
    if mOwner <> '' then
    begin
      raise Fail(cTexts[TInvertBooleanProtocolText.IsAnAccessorOfThe].Fmt([ASymbol.Name, mOwner]));
    end;
  end;
  AddReferences(ASymbol.FileName, ASymbol.SelectionRange.StartPos, ANewName, True, AAccessorCheck);
  AddStartValue(ASymbol, ANewName);
end;

/// <summary>Fail, wenn das Token AToken in AUnit hinter read oder write steht.</summary>
procedure CheckNoAccessor(AUnit: TSourceFile; AToken: Integer; const ALocation: TReferenceLocation);
var
  mTokens: TArray<TPascalToken>;
  mPrevious: Integer;
begin
  mTokens := AUnit.Tree.Tokens;
  mPrevious := PreviousCode(mTokens, AToken);
  if (mPrevious >= 0) and MatchText(mTokens[mPrevious].Text, ['read', 'write']) then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.IsAnAccessorOfA].Fmt([Where(ALocation.FileName, ALocation.Range.StartPos),
      mTokens[AToken].Text]));
  end;
end;

procedure TInvertPlanPlaces.AddReferences(const AFileName: string; const APosition: TTextPosition;
  const ANewName: string; AInvert, AAccessorCheck: Boolean);
var
  mOrigin, mUnit: TSourceFile;
  mLocation: TReferenceLocation;
  mToken: Integer;
begin
  mOrigin := ReadableSource(AFileName);
  for mLocation in TReferences.Find(FResolver, FContext.Index, mOrigin.Tree, TReferenceSearch.Create(AFileName,
    APosition, True, FContext.Files, FContext.ReadText)) do
  begin
    if not ReferenceToken(mLocation, mUnit, mToken) then
    begin
      Continue;
    end;
    if AAccessorCheck then
    begin
      CheckNoAccessor(mUnit, mToken, mLocation);
    end;
    mUnit.Targets.AddName(mUnit.Tree.Tokens[mToken].Offset, ANewName, AInvert);
  end;
end;

procedure TInvertPlanPlaces.AddFunction(const AFileName: string; const APosition: TTextPosition; const ANewName: string;
  AAccessorCheck: Boolean);
var
  mOrigin, mUnit: TSourceFile;
  mFamily: TRoutineFamily;
  mHeader: TRoutineFamilyHeader;
  mCall: TRoutineFamilyCall;
  mToken: Integer;
begin
  mOrigin := ReadableSource(AFileName);
  mFamily := TChangeSignatureProtocol.Family(FamilySource(FResolver, FContext, mOrigin.Tree, AFileName, APosition));
  if AAccessorCheck then
  begin
    CheckFunctionAccessor(mFamily, mOrigin, APosition);
  end;
  if mFamily.BoundEvent <> '' then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.IsBoundToAnEvent].Fmt([mFamily.Name, mFamily.BoundEvent]));
  end;
  WarnAll(mFamily.Warnings);
  for mHeader in mFamily.Headers do
  begin
    mUnit := Source(mHeader.FileName);
    mToken := -1;
    if mUnit <> nil then
    begin
      mToken := mUnit.TokenAt(mHeader.NamePos);
    end;
    if mToken >= 0 then
    begin
      mUnit.Targets.AddName(mUnit.Tree.Tokens[mToken].Offset, ANewName, True);
      if mHeader.IsBody then
      begin
        mUnit.Targets.AddBody(mUnit.Tree.Tokens[mToken].Offset);
      end;
    end;
  end;
  for mCall in mFamily.Calls do
  begin
    mUnit := Source(mCall.FileName);
    if mUnit <> nil then
    begin
      mUnit.Targets.AddName(mUnit.Offset(mCall.NamePos), ANewName, True);
    end;
  end;
end;

procedure TInvertPlanPlaces.AddSetter(const AFileName: string; const APosition: TTextPosition; const ANewName: string);
var
  mOrigin, mUnit_: TSourceFile;
  mFamily: TRoutineFamily;
  mHeader: TRoutineFamilyHeader;
  mCall: TRoutineFamilyCall;
  mLast: Integer;
  mName: string;
begin
  mOrigin := Source(AFileName);
  if (mOrigin = nil) or (mOrigin.Tree = nil) then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.CannotBeRead].Fmt([ExtractFileName(AFileName)]));
  end;
  mFamily := TChangeSignatureProtocol.Family(FamilySource(FResolver, FContext, mOrigin.Tree, AFileName, APosition));
  mLast := -1;
  for mHeader in mFamily.Headers do
  begin
    mUnit_ := Source(mHeader.FileName);
    if mUnit_ = nil then
    begin
      Continue;
    end;
    mUnit_.Targets.AddName(mUnit_.Offset(mHeader.NamePos), ANewName, False);
    if mHeader.Parameters = nil then
    begin
      Continue;
    end;
    mLast := High(mHeader.Parameters);
    // Der Wertparameter steht zuletzt; sein Name bleibt, seine Bedeutung kehrt sich um.
    mName := mHeader.Parameters[mLast].Name;
    if mHeader.IsBody then
    begin
      mUnit_.Targets.AddLocal(mUnit_.Offset(mHeader.NamePos), mName, mName);
    end;
  end;
  for mCall in mFamily.Calls do
  begin
    mUnit_ := Source(mCall.FileName);
    if mUnit_ = nil then
    begin
      Continue;
    end;
    mUnit_.Targets.AddName(mUnit_.Offset(mCall.NamePos), ANewName, False);
    if mLast >= 0 then
    begin
      mUnit_.Targets.AddCall(mUnit_.Offset(mCall.NamePos), mLast);
    end;
  end;
  for mName in mFamily.Warnings do
  begin
    Warn(mName);
  end;
end;

/// <summary>Knoten der Art AKind, dessen Bereich APosition enthält (der innerste).</summary>
function NodeAt(ATree: TSyntaxTree; AKind: TSyntaxKind; AOffset: Integer): TSyntaxNode;
var
  mFound: TSyntaxNode;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := (ANode.StartOffset <= AOffset) and (AOffset <= ANode.EndOffset);
      if Result and (ANode.Kind = AKind) then
      begin
        mFound := ANode;
      end;
    end);
  Result := mFound;
end;

/// <summary>Globale Variable: " = True" hinter den Typ. False, wenn das so nicht geht (Warnung nötig), etwa bei
/// "A, B: Boolean" (E2196).</summary>
function AddVariableStart(AUnit: TSourceFile; AToken: Integer): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mDecl, mTypeRef: TSyntaxNode;
  mPosition: TTextPosition;
begin
  mTokens := AUnit.Tree.Tokens;
  mDecl := NodeAt(AUnit.Tree, TSyntaxKind.VarDecl, mTokens[AToken].Offset);
  // Schon mit Startwert: VisitDeclaration verneint ihn.
  if (mDecl = nil) or (mDecl.ChildCount > 1) then
  begin
    Exit(True);
  end;
  mTypeRef := mDecl.FindChild(TSyntaxKind.TypeReference);
  Result := (mTypeRef <> nil) and (FollowingCode(mTokens, AToken) >= 0) and
    mTokens[FollowingCode(mTokens, AToken)].IsSymbol(':') and not mTokens[PreviousCode(mTokens, AToken)].IsSymbol(',');
  if Result then
  begin
    mPosition := AUnit.Lines.PositionAt(mTypeRef.EndOffset);
    AUnit.Extra := AUnit.Extra + [TTextEdit.Create(TTextRange.Create(mPosition, mPosition), ' = True')];
  end;
end;

/// <summary>Konstruktoren der Klasse AClassName in AUnit (Rümpfe mit Kopf und Block), deren Kopf mit AKeywords
/// beginnt: "constructor" oder "class constructor".</summary>
function ClassConstructors(AUnit: TSourceFile; const AClassName, AKeywords: string): TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  AUnit.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mHeader: TSyntaxNode;
    begin
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      mHeader := nil;
      if not Result and StartsText(AClassName + '.', ANode.Name) and (ANode.FindChild(TSyntaxKind.Block) <> nil) then
      begin
        mHeader := ANode.FindChild(TSyntaxKind.RoutineHeader);
      end;
      if (mHeader <> nil) and StartsText(AKeywords, TrimLeft(Copy(AUnit.Text, mHeader.StartOffset + 1,
        mHeader.EndOffset - mHeader.StartOffset))) then
      begin
        mFound := mFound + [ANode];
      end;
    end);
  Result := mFound;
end;

/// <summary>Index des ersten begin ab AOffset; -1 ohne.</summary>
function BeginToken(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATokens) do
  begin
    if (ATokens[mIndex].Offset >= AOffset) and ATokens[mIndex].IsKeyword('begin') then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Ende der Anweisung AStatement samt ";".</summary>
function StatementEnd(AUnit: TSourceFile; AStatement: TSyntaxNode): Integer;
var
  mTokens: TArray<TPascalToken>;
  mAt: Integer;
begin
  mTokens := AUnit.Tree.Tokens;
  Result := AStatement.EndOffset;
  mAt := FollowingCode(mTokens, AUnit.TokenAt(AUnit.Lines.PositionAt(AStatement.StartOffset)));
  while (mAt >= 0) and (mTokens[mAt].Offset < AStatement.EndOffset) do
  begin
    mAt := FollowingCode(mTokens, mAt);
  end;
  if (mAt >= 0) and mTokens[mAt].IsSymbol(';') then
  begin
    Result := mTokens[mAt].Offset + 1;
  end;
end;

/// <summary>"ANewName := True;" im Konstruktor ARoutine: hinter inherited …, sonst gleich hinter begin.</summary>
procedure AddConstructorStart(AUnit: TSourceFile; ARoutine: TSyntaxNode; const ANewName: string);
var
  mTokens: TArray<TPascalToken>;
  mBlock, mStatement: TSyntaxNode;
  mBegin, mInsert, mIndex: Integer;
  mIndent: string;
  mPosition: TTextPosition;
begin
  mTokens := AUnit.Tree.Tokens;
  mBlock := ARoutine.FindChild(TSyntaxKind.Block);
  mBegin := BeginToken(mTokens, mBlock.StartOffset);
  if mBegin < 0 then
  begin
    Exit;
  end;
  mInsert := mTokens[mBegin].Offset + Length(mTokens[mBegin].Text);
  mIndent := '  ';
  if mBlock.ChildCount > 0 then
  begin
    mIndent := StringOfChar(' ', AUnit.Lines.PositionAt(mBlock[0].StartOffset).Character);
  end;
  for mIndex := 0 to mBlock.ChildCount - 1 do
  begin
    mStatement := mBlock[mIndex];
    if StartsText('inherited', Copy(AUnit.Text, mStatement.StartOffset + 1, 9)) then
    begin
      mInsert := StatementEnd(AUnit, mStatement);
      Break;
    end;
  end;
  mPosition := AUnit.Lines.PositionAt(mInsert);
  AUnit.Extra := AUnit.Extra + [TTextEdit.Create(TTextRange.Create(mPosition, mPosition),
    TTextLines.LineBreakOf(AUnit.Text) + mIndent + ANewName + ' := True;')];
end;

procedure TInvertPlanPlaces.AddStartValue(const ASymbol: TResolvedSymbol; const ANewName: string);
var
  mUnit: TSourceFile;
  mToken: Integer;
begin
  // Felder und globale Variablen beginnen mit False; umgekehrt muss es True sein.
  mUnit := nil;
  mToken := -1;
  if ASymbol.Kind <> TResolvedKind.Local then
  begin
    mUnit := Source(ASymbol.FileName);
  end;
  if (mUnit <> nil) and (mUnit.Tree <> nil) then
  begin
    mToken := mUnit.TokenAt(ASymbol.SelectionRange.StartPos);
  end;
  if mToken < 0 then
  begin
    Exit;
  end;
  if (ASymbol.SymbolKind = TIndexSymbolKind.Variable) and not AddVariableStart(mUnit, mToken) then
  begin
    Warn(cTexts[TInvertBooleanProtocolText.StartsWithFalsePleaseDeclare].Fmt([Where(ASymbol.FileName,
      ASymbol.SelectionRange.StartPos), ASymbol.Name, ANewName]));
  end
  else if ASymbol.SymbolKind = TIndexSymbolKind.Field then
  begin
    AddFieldStart(mUnit, mToken, ASymbol, ANewName);
  end;
end;

procedure TInvertPlanPlaces.CheckStrings(const AOld: string);
var
  mFileName, mText: string;
  mTree: TSyntaxTree;
  mToken: TPascalToken;
begin
  // Zeichenketten mit dem alten Namen: RTTI (GetPropValue, FindComponent, MethodAddress) findet ihn nicht mehr.
  for mFileName in FContext.Files do
  begin
    if not Assigned(FContext.ReadText) or not FContext.ReadText(mFileName, mText) or
      not ContainsText(mText, '''' + AOld + '''') then
    begin
      Continue;
    end;
    mTree := TSyntaxTreeCache.Parse(mText);
    try
      for mToken in mTree.Tokens do
      begin
        if (mToken.Kind = TPascalTokenKind.StringLiteral) and SameText(mToken.Text, '''' + AOld + '''') then
        begin
          Warn(cTexts[TInvertBooleanProtocolText.StringRTTIOrStreamingStays].Fmt([Where(mFileName, mToken.StartPos),
            mToken.Text]));
        end;
      end;
    finally
      mTree.Free;
    end;
  end;
end;

function TInvertPlanPlaces.FormEdits(const AFileName: string): TArray<TTextEdit>;
var
  mEdits: TArray<TTextEdit>;
begin
  // Ohne Eintrag (kein Formular zur Datei) keine Änderungen statt EListError.
  Result := nil;
  if FForms.TryGetValue(TPathKeys.KeyOf(AFileName), mEdits) then
  begin
    Result := mEdits;
  end;
end;

function TInvertPlanPlaces.ReadableSource(const AFileName: string): TSourceFile;
begin
  Result := Source(AFileName);
  if (Result = nil) or (Result.Tree = nil) then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.CannotBeRead].Fmt([ExtractFileName(AFileName)]));
  end;
end;

/// <summary>Datei und Token einer Fundstelle im Quelltext; False bei Formularen und Unlesbarem.</summary>
function TInvertPlanPlaces.ReferenceToken(const ALocation: TReferenceLocation; out AUnit: TSourceFile;
  out AToken: Integer): Boolean;
begin
  AUnit := nil;
  AToken := -1;
  if not MatchText(ExtractFileExt(ALocation.FileName), ['.dfm', '.fmx']) then
  begin
    AUnit := Source(ALocation.FileName);
  end;
  if (AUnit <> nil) and (AUnit.Tree <> nil) then
  begin
    AToken := AUnit.TokenAt(ALocation.Range.StartPos);
  end;
  Result := AToken >= 0;
end;

procedure TInvertPlanPlaces.WarnAll(const ATexts: TArray<string>);
var
  mText: string;
begin
  for mText in ATexts do
  begin
    Warn(mText);
  end;
end;

/// <summary>Literal True/False nach "=" ab Token AFrom bis vor ";" bzw. ")"; -1 ohne.</summary>
function DefaultToken(const ATokens: TArray<TPascalToken>; AFrom: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  mIndex := AFrom;
  while (mIndex >= 0) and (mIndex <= High(ATokens)) do
  begin
    if ATokens[mIndex].IsSymbol(';') or ATokens[mIndex].IsSymbol(')') then
    begin
      Exit;
    end;
    if ATokens[mIndex].IsSymbol('=') then
    begin
      mIndex := FollowingCode(ATokens, mIndex);
      if (mIndex >= 0) and (TInvertBoolean.NegateLiteral(ATokens[mIndex].Text) <> '') then
      begin
        Result := mIndex;
      end;
      Exit;
    end;
    mIndex := FollowingCode(ATokens, mIndex);
  end;
end;

/// <summary>Name der Routine im Kopf AHeader: letzter Bezeichner vor "(" bzw. "&lt;"; -1 ohne.</summary>
function RoutineNameToken(const ATokens: TArray<TPascalToken>; AHeader: TSyntaxNode): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  mIndex := TSyntaxTree.FirstTokenOf(ATokens, AHeader.StartOffset);
  while (mIndex <= High(ATokens)) and not ATokens[mIndex].IsSymbol('(') and not ATokens[mIndex].IsSymbol('<') do
  begin
    if (ATokens[mIndex].Offset >= AHeader.StartOffset) and (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) then
    begin
      Result := mIndex;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Stelle des Routinennamens zum Parameter ASymbol in AOrigin; Fail ohne Routine.</summary>
function ParameterRoutine(AOrigin: TSourceFile; const ASymbol: TResolvedSymbol): TTextPosition;
var
  mTokens: TArray<TPascalToken>;
  mToken, mNameToken: Integer;
  mHeader: TSyntaxNode;
begin
  mTokens := AOrigin.Tree.Tokens;
  mToken := AOrigin.TokenAt(ASymbol.SelectionRange.StartPos);
  mHeader := nil;
  mNameToken := -1;
  if mToken >= 0 then
  begin
    mHeader := NodeAt(AOrigin.Tree, TSyntaxKind.RoutineHeader, mTokens[mToken].Offset);
  end;
  if mHeader <> nil then
  begin
    mNameToken := RoutineNameToken(mTokens, mHeader);
  end;
  if mNameToken < 0 then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.TheRoutineForTheParameter].Fmt([ASymbol.Name]));
  end;
  Result := mTokens[mNameToken].StartPos;
end;

/// <summary>Stelle des Parameters ASymbol in der Familie: über seine Position im Kopf seiner Datei, sonst über
/// den Namen im ersten Kopf; -1 ohne.</summary>
function ParameterIndex(const AFamily: TRoutineFamily; const ASymbol: TResolvedSymbol): Integer;
var
  mItem: TRoutineFamilyHeader;
  mIndex: Integer;
begin
  Result := -1;
  for mItem in AFamily.Headers do
  begin
    for mIndex := 0 to High(mItem.ParameterPos) do
    begin
      if TPathKeys.Same(mItem.FileName, ASymbol.FileName) and
        (mItem.ParameterPos[mIndex] = ASymbol.SelectionRange.StartPos)
      then
      begin
        Result := mIndex;
      end;
    end;
  end;
  if (Result >= 0) or (AFamily.Headers = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AFamily.Headers[0].Parameters) do
  begin
    if SameText(AFamily.Headers[0].Parameters[mIndex].Name, ASymbol.Name) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Fail, wenn der Parameter AParameter der Familie nicht umkehrbar ist (Ereignis, var, out).</summary>
procedure CheckParameter(const AFamily: TRoutineFamily; AParameter: Integer; const ASymbol: TResolvedSymbol);
var
  mModifier: string;
begin
  if AFamily.BoundEvent <> '' then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.IsBoundToAnEvent2].Fmt([AFamily.Name,
      AFamily.BoundEvent]));
  end;
  if AParameter < 0 then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.TheParameterIsNotIn].Fmt([ASymbol.Name, AFamily.Name]));
  end;
  mModifier := LowerCase(Trim(AFamily.Headers[0].Parameters[AParameter].Modifier));
  if EndsText('var', mModifier) or EndsText('out', mModifier) then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.IsAParameterTheCaller].Fmt([ASymbol.Name, mModifier]));
  end;
end;

/// <summary>Standardwert des Parameters an AToken umdrehen: Aufrufer ohne Argument behalten ihr Verhalten.
/// </summary>
procedure InvertDefault(AUnit: TSourceFile; AToken: Integer);
var
  mTokens: TArray<TPascalToken>;
  mLiteral: Integer;
begin
  mTokens := AUnit.Tree.Tokens;
  mLiteral := DefaultToken(mTokens, AToken);
  if mLiteral >= 0 then
  begin
    AUnit.Extra := AUnit.Extra + [TTextEdit.Create(TTextRange.Create(mTokens[mLiteral].StartPos,
      mTokens[mLiteral].EndPos), TInvertBoolean.NegateLiteral(mTokens[mLiteral].Text))];
  end;
end;

procedure TInvertPlanPlaces.AddParameter(const ASymbol: TResolvedSymbol; const ANewName: string);
var
  mOrigin, mUnit: TSourceFile;
  mParameter: Integer;
  mFamily: TRoutineFamily;
  mItem: TRoutineFamilyHeader;
  mCall: TRoutineFamilyCall;
begin
  mOrigin := ReadableSource(ASymbol.FileName);
  mFamily := TChangeSignatureProtocol.Family(FamilySource(FResolver, FContext, mOrigin.Tree, ASymbol.FileName,
    ParameterRoutine(mOrigin, ASymbol)));
  mParameter := -1;
  if mFamily.BoundEvent = '' then
  begin
    mParameter := ParameterIndex(mFamily, ASymbol);
  end;
  CheckParameter(mFamily, mParameter, ASymbol);
  for mItem in mFamily.Headers do
  begin
    AddParameterIn(mItem, mParameter, ASymbol, ANewName);
  end;
  for mCall in mFamily.Calls do
  begin
    mUnit := Source(mCall.FileName);
    if mUnit <> nil then
    begin
      mUnit.Targets.AddCall(mUnit.Offset(mCall.NamePos), mParameter);
    end;
  end;
  WarnAll(mFamily.Warnings);
end;

/// <summary>Steht das Feld an Token AToken in einem Abschnitt "class var"? Die Namensauflösung sagt es nicht bei
/// jedem Weg, der Baum schon.</summary>
function InClassVarSection(AUnit: TSourceFile; AToken: Integer): Boolean;
var
  mSection: TSyntaxNode;
  mFirst: Integer;
begin
  Result := False;
  mSection := NodeAt(AUnit.Tree, TSyntaxKind.VarSection, AUnit.Tree.Tokens[AToken].Offset);
  if mSection <> nil then
  begin
    // "class" steht je nach Knoten am Anfang des Abschnitts oder davor.
    mFirst := TRoutineBody.TokenAt(AUnit.Tree.Tokens, mSection.StartOffset);
    Result := AUnit.Tree.Tokens[mFirst].IsKeyword('class') or
      ((PreviousCode(AUnit.Tree.Tokens, mFirst) >= 0) and
      AUnit.Tree.Tokens[PreviousCode(AUnit.Tree.Tokens, mFirst)].IsKeyword('class'));
  end;
end;

procedure TInvertPlanPlaces.AddFieldStart(AUnit: TSourceFile; AToken: Integer; const ASymbol: TResolvedSymbol;
  const ANewName: string);
var
  mTypeDecl, mRoutine: TSyntaxNode;
  mClassName: string;
  mConstructors: TArray<TSyntaxNode>;
  mShared: Boolean;
begin
  // Eine Klassenvariable gehört allen Instanzen: Ihr Konstruktor würde den gemeinsamen Wert zurücksetzen (#4531).
  mShared := InClassVarSection(AUnit, AToken);
  mTypeDecl := NodeAt(AUnit.Tree, TSyntaxKind.TypeDecl, AUnit.Tree.Tokens[AToken].Offset);
  mClassName := '';
  mConstructors := nil;
  if (mTypeDecl <> nil) and (mTypeDecl.FindChild(TSyntaxKind.ClassType) <> nil) then
  begin
    mClassName := TTextNames.WithoutGenerics(mTypeDecl.Name);
    mConstructors := ClassConstructors(AUnit, mClassName, IfThen(mShared, 'class constructor', 'constructor'));
  end;
  if (mClassName = '') or (mShared and (mConstructors = nil)) then
  begin
    Warn(cTexts[TInvertBooleanProtocolText.StartsWithFalsePleaseSet].Fmt([Where(ASymbol.FileName,
      ASymbol.SelectionRange.StartPos), ASymbol.Name, ANewName]));
    Exit;
  end;
  for mRoutine in mConstructors do
  begin
    AddConstructorStart(AUnit, mRoutine, ANewName);
  end;
  if mConstructors = nil then
  begin
    Warn(cTexts[TInvertBooleanProtocolText.HasNoConstructorInStarts].Fmt([mClassName, ExtractFileName(ASymbol.FileName),
      ASymbol.Name, ANewName]));
  end;
end;

/// <summary>Token des Namens der Property ASymbol und ihre Deklaration; Fail ohne.</summary>
function PropertyDecl(AUnit: TSourceFile; const ASymbol: TResolvedSymbol; out AToken: Integer): TSyntaxNode;
begin
  Result := nil;
  AToken := AUnit.TokenAt(ASymbol.SelectionRange.StartPos);
  if AToken >= 0 then
  begin
    Result := NodeAt(AUnit.Tree, TSyntaxKind.PropertyDecl, AUnit.Tree.Tokens[AToken].Offset);
  end;
  if Result = nil then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.TheDeclarationOfIsMissing].Fmt([ASymbol.Name]));
  end;
end;

procedure TInvertPlanPlaces.CheckFunctionAccessor(const AFamily: TRoutineFamily; AOrigin: TSourceFile;
  const APosition: TTextPosition);
var
  mOwner: TResolvedSymbol;
  mProperty: string;
begin
  if AFamily.Accessors <> nil then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.IsAnAccessorOfA2].Fmt([AFamily.Name, AFamily.Accessors[0]]));
  end;
  mOwner := ResolveAt(FResolver, AOrigin.Tree, AOrigin.FileName, APosition);
  mProperty := '';
  if mOwner.Container <> '' then
  begin
    mProperty := AccessingProperty(mOwner.FileName, mOwner.Container, mOwner.Name);
  end;
  if mProperty <> '' then
  begin
    raise Fail(cTexts[TInvertBooleanProtocolText.IsAnAccessorOfThe2].Fmt([mOwner.Name, mProperty]));
  end;
end;

procedure TInvertPlanPlaces.AddParameterIn(const AItem: TRoutineFamilyHeader; AParameter: Integer;
  const ASymbol: TResolvedSymbol; const ANewName: string);
var
  mUnit: TSourceFile;
  mToken: Integer;
  mName, mNewName: string;
begin
  mUnit := Source(AItem.FileName);
  mToken := -1;
  if (mUnit <> nil) and (AParameter <= High(AItem.Parameters)) and (AItem.ParameterPos[AParameter].Line >= 0) then
  begin
    mToken := mUnit.TokenAt(AItem.ParameterPos[AParameter]);
  end;
  if mToken < 0 then
  begin
    Exit;
  end;
  mName := AItem.Parameters[AParameter].Name;
  mNewName := ANewName;
  if not SameText(mName, ASymbol.Name) then
  begin
    mNewName := Suggest(mName);
  end;
  mUnit.Targets.AddName(mUnit.Tree.Tokens[mToken].Offset, mNewName, True);
  if AItem.IsBody then
  begin
    mUnit.Targets.AddLocal(mUnit.Offset(AItem.NamePos), mName, mNewName);
  end;
  InvertDefault(mUnit, mToken);
end;

end.
