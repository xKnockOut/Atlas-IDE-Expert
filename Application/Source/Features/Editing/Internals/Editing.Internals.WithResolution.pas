/// <summary>„with auflösen“ ohne Protokollbezug: jeder Bezeichner, der zu einem with-Ausdruck gehört, bekommt ihn
/// vorangestellt.</summary>
/// <remarks>
/// „with auflösen“ (#50, Teil C) ohne Protokollbezug: Jeder Bezeichner im
/// Rumpf, der zu einem Mitglied eines with-Ausdrucks gehört, bekommt diesen
/// Ausdruck vorangestellt; danach entfällt der with-Kopf. Steht der Rumpf als
/// begin … end in einer Anweisungsliste, entfallen auch begin und end, und
/// die Anweisungen rücken eine Ebene nach links.
///
/// Wem ein Bezeichner gehört, sagt TWithOwnerLookup (Namensauflösung des
/// Servers: innerstes Element zuerst, bei with A, B also B vor A, dann der
/// umgebende Gültigkeitsbereich). Ist ein Bezeichner nicht eindeutig
/// auflösbar, gibt es die Aktion nicht. Einfache Ketten (A, A.B, A[I]) werden
/// so vorangestellt; ein aufwendiger Ausdruck (Aufruf, Typumwandlung) kommt
/// vorher in eine lokale Variable, wenn sein Typ eine Klasse oder ein
/// Interface ist. Bei Records würde die Kopie die Bedeutung ändern: dann gibt
/// es die Aktion nicht.</remarks>
unit Editing.Internals.WithResolution;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.CodeActions.Contract,
  Editing.Internals.Extract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Herkunft eines Bezeichners im with-Rumpf.</summary>
  TWithOwner = (
    /// <summary>Mitglied des Elements AElement der with-Anweisung.</summary>
    Element,
    /// <summary>Kein Mitglied der with-Anweisung (lokal, Feld, global oder ein inneres with).</summary>
    Other,
    /// <summary>Nicht auflösbar, z. B. weil der Typ eines Elements unbekannt ist.</summary>
    Unknown);
  {$SCOPEDENUMS OFF}

  /// <summary>Herkunft des Bezeichners AIdentifier im Rumpf oder in einem späteren Element von AWith; AElement ist der Index des Elements
  /// (0 = erstes nach with).</summary>
  TWithOwnerLookup = reference to function(AWith, AIdentifier: TSyntaxNode; out AElement: Integer): TWithOwner;

  /// <summary>Ergebnis von TWithResolution.Resolve mit Grund.</summary>
  TWithResolved = record
    Action: TCodeAction;
    /// <summary>Warum es die Aktion nicht gibt; '' bei Erfolg.</summary>
    Reason: string;
  end;

  TWithResolution = class
  public const
    cItemName = 'Item';
  public
    /// <summary>Innerste with-Anweisung, in der APosition liegt; nil ohne.</summary>
    class function WithAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode; static;
    /// <summary>Elemente der with-Anweisung (Ausdrücke vor do).</summary>
    class function Elements(ATree: TSyntaxTree; AWith: TSyntaxNode): TArray<TSyntaxNode>; static;
    /// <summary>Rumpf der with-Anweisung; nil bei leerem Rumpf.</summary>
    class function BodyOf(ATree: TSyntaxTree; AWith: TSyntaxNode): TSyntaxNode; static;
    /// <summary>Kette aus Namen, Indizes und Dereferenzierungen (A, A.B, A[I], P^), die man ohne Nebenwirkung
    /// voranstellen kann.</summary>
    class function IsChain(ANode: TSyntaxNode): Boolean; static;
    /// <summary>„with auflösen“ für AWith; False mit Grund in AResolved.Reason.</summary>
    class function Resolve(const AText: string; ATree: TSyntaxTree; AWith: TSyntaxNode;
      const ALookup: TWithOwnerLookup; const AOptions: TExtractOptions; out AResolved: TWithResolved): Boolean;
      overload; static;
    /// <summary>Wie Resolve mit TWithResolved, liefert nur die Code-Aktion; False, wenn es nicht geht (Grund
    /// entfällt).</summary>
    class function Resolve(const AText: string; ATree: TSyntaxTree; AWith: TSyntaxNode;
      const ALookup: TWithOwnerLookup; const AOptions: TExtractOptions; out AAction: TCodeAction): Boolean;
      overload; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TWithResolutionText = (NoWithStatement, NotInARoutine, CannotBeResolvedUnambiguously, TypeOfIsNotA, WithIsNotInA,
    ResolveWith, WithWithoutBody);

const
  cTexts: array[TWithResolutionText] of TAtlasText = (
    (De: 'keine with-Anweisung'; En: 'no with statement'),
    (De: 'nicht in einer Routine'; En: 'not in a routine'),
    (De: ' ist nicht eindeutig auflösbar'; En: ' cannot be resolved unambiguously'),
    (De: 'Typ von %s ist kein Klassentyp'; En: 'Type of %s is not a class type'),
    (De: 'with steht nicht in einer Anweisungsliste'; En: 'with is not in a statement list'),
    (De: 'with auflösen'; En: 'Resolve with'),
    (De: 'with ohne Rumpf'; En: 'with without body'));

{$SCOPEDENUMS OFF}

{ TWithResolution }

class function TWithResolution.WithAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode;
var
  mNode: TSyntaxNode;
  mIndex: Integer;
  mDescended: Boolean;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mNode := ATree.Root;
  repeat
    mDescended := False;
    for mIndex := 0 to mNode.ChildCount - 1 do
    begin
      if (TTextPosition.Compare(mNode[mIndex].StartPos, APosition) <= 0) and (TTextPosition.Compare(APosition, mNode[mIndex].EndPos) <= 0) then
      begin
        mNode := mNode[mIndex];
        if mNode.Kind = TSyntaxKind.WithStatement then
        begin
          Result := mNode;
        end;
        mDescended := True;
        Break;
      end;
    end;
  until not mDescended;
end;

/// <summary>Offset des "do" der with-Anweisung; -1 ohne.</summary>
function DoOffset(ATree: TSyntaxTree; AWith: TSyntaxNode): Integer;
var
  mTokens: TArray<TPascalToken>;
  mIndex, mDepth: Integer;
begin
  Result := -1;
  mTokens := ATree.Tokens;
  mIndex := TRoutineBody.TokenAt(mTokens, AWith.StartOffset);
  mDepth := 0;
  while (mIndex <= High(mTokens)) and (mTokens[mIndex].Offset < AWith.EndOffset) do
  begin
    if mTokens[mIndex].IsSymbol('(') or mTokens[mIndex].IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if mTokens[mIndex].IsSymbol(')') or mTokens[mIndex].IsSymbol(']') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 0) and mTokens[mIndex].IsKeyword('do') then
    begin
      Exit(mTokens[mIndex].Offset);
    end;
    Inc(mIndex);
  end;
end;

class function TWithResolution.Elements(ATree: TSyntaxTree; AWith: TSyntaxNode): TArray<TSyntaxNode>;
var
  mOffset, mIndex: Integer;
begin
  Result := nil;
  mOffset := DoOffset(ATree, AWith);
  if mOffset < 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to AWith.ChildCount - 1 do
  begin
    if AWith[mIndex].EndOffset <= mOffset then
    begin
      Result := Result + [AWith[mIndex]];
    end;
  end;
end;

class function TWithResolution.BodyOf(ATree: TSyntaxTree; AWith: TSyntaxNode): TSyntaxNode;
var
  mOffset: Integer;
begin
  Result := nil;
  mOffset := DoOffset(ATree, AWith);
  if (mOffset >= 0) and (AWith.ChildCount > 0) and (AWith[AWith.ChildCount - 1].StartOffset > mOffset) then
  begin
    Result := AWith[AWith.ChildCount - 1];
  end;
end;

procedure CollectIdentifiers(ANode: TSyntaxNode; AList: TList<TSyntaxNode>);
var
  mList: TList<TSyntaxNode>;
begin
  mList := AList;
  // Walk statt Rekursion.
  ANode.Walk(
    function(AChild: TSyntaxNode): Boolean
    begin
      if AChild.Kind = TSyntaxKind.Identifier then
      begin
        mList.Add(AChild);
      end;
      Result := True;
    end);
end;

/// <summary>Kette aus Namen und Indizes (A, A.B, A[I], Self): wird unverändert vorangestellt.</summary>
function IsSimple(ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  // Schleife statt Rekursion.
  mNode := ANode;
  while (mNode.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.Dereference, TSyntaxKind.IndexAccess]) and
    (mNode.ChildCount > 0) do
  begin
    mNode := mNode[0];
  end;
  Result := mNode.Kind = TSyntaxKind.Identifier;
end;

class function TWithResolution.IsChain(ANode: TSyntaxNode): Boolean;
begin
  Result := IsSimple(ANode);
end;

/// <summary>Name der Variablen für einen Typ: TKunde → Kunde, sonst Item.</summary>
function VariableFor(const ATypeName: string): string;
begin
  Result := ATypeName;
  if Pos('<', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos('<', Result) - 1);
  end;
  Result := Result.Substring(Result.LastIndexOf('.') + 1);
  if (Length(Result) > 1) and CharInSet(Result[1], ['T', 'I']) and CharInSet(Result[2], ['A'..'Z']) then
  begin
    Result := Copy(Result, 2, MaxInt);
  end;
  if (Result = '') or not CharInSet(Result[1], ['A'..'Z', 'a'..'z', '_']) then
  begin
    Result := TWithResolution.cItemName;
  end;
end;

const
  // TQualified.Place: im Rumpf.
  cInBody = -1;

type
  TQualified = record
    /// <summary>Wo der Bezeichner steht: Index des Elements bzw. cInBody.</summary>
    Place: Integer;
    /// <summary>Stelle im Text des Rumpfs bzw. des Elements.</summary>
    Offset: Integer;
    /// <summary>Element, zu dem der Bezeichner gehört.</summary>
    Element: Integer;
  end;

  /// <summary>Ablauf von „with auflösen“ für eine with-Anweisung.</summary>
  TWithResolver = class
  private
    FText: string;
    FTree: TSyntaxTree;
    FWith: TSyntaxNode;
    FLookup: TWithOwnerLookup;
    FOptions: TExtractOptions;
    FItems: TArray<TSyntaxNode>;
    FBody: TSyntaxNode;
    FRoutine: TSyntaxNode;
    FPrefixes: TArray<string>;
    FUsed: TArray<Boolean>;
    FQualified: TList<TQualified>;
    FLineBreak: string;
    FWithIndent: string;
    FInList: Boolean;
    FTaken: TArray<string>;
    FDeclarations: string;
    FEdits: TArray<TTextEdit>;
    FReason: string;
    function Fail(const AReason: string): Boolean;
    /// <summary>Elemente, Rumpf und Routine bestimmen; False mit Grund.</summary>
    function Prepare: Boolean;
    /// <summary>Bezeichner im Rumpf und in den gebrauchten Elementen, die einem (früheren) Element gehören, merken;
    /// False bei nicht auflösbarem.</summary>
    function CollectQualified: Boolean;
    /// <summary>Wie CollectQualified für ANode, den Rumpf (APlace = cInBody) oder das Element APlace.</summary>
    function CollectIn(ANode: TSyntaxNode; APlace: Integer): Boolean;
    /// <summary>Vorangestellter Text für Element AIndex; aufwendige Ausdrücke in eine Variable.</summary>
    function PrefixElement(AIndex: Integer): Boolean;
    /// <summary>Variable für das aufwendige Element AIndex vom Typ AProbed anlegen und belegen.</summary>
    procedure DeclareVariable(AIndex: Integer; const AProbed: TProbedType);
    /// <summary>Text von ANode an APlace mit vorangestellten Ausdrücken, von hinten nach vorn qualifiziert.</summary>
    function QualifiedText(ANode: TSyntaxNode; APlace: Integer): string;
    /// <summary>begin … end in einer Liste: begin und end entfallen, die Anweisungen rücken auf die Höhe von with.
    /// </summary>
    function UnwrappedBlock(const ABodyText: string): string;
    /// <summary>Einzelne Anweisung bzw. begin … end außerhalb einer Liste: auf die Höhe von with.</summary>
    function AlignedStatement(const ABodyText: string): string;
  public
    constructor Create(const AText: string; ATree: TSyntaxTree; AWith: TSyntaxNode; const ALookup: TWithOwnerLookup;
      const AOptions: TExtractOptions);
    destructor Destroy; override;
    /// <summary>Führt die Auflösung aus; False mit Grund in AResolved.Reason.</summary>
    function Run(out AResolved: TWithResolved): Boolean;
  end;

{ TWithResolver }

constructor TWithResolver.Create(const AText: string; ATree: TSyntaxTree; AWith: TSyntaxNode;
  const ALookup: TWithOwnerLookup; const AOptions: TExtractOptions);
begin
  inherited Create;
  FText := AText;
  FTree := ATree;
  FWith := AWith;
  FLookup := ALookup;
  FOptions := AOptions;
  FQualified := TList<TQualified>.Create;
end;

destructor TWithResolver.Destroy;
begin
  FQualified.Free;
  inherited;
end;

function TWithResolver.Fail(const AReason: string): Boolean;
begin
  FReason := AReason;
  Result := False;
end;

function TWithResolver.Prepare: Boolean;
begin
  if (FTree = nil) or (FWith = nil) or not Assigned(FLookup) then
  begin
    Exit(Fail(cTexts[TWithResolutionText.NoWithStatement].Text));
  end;
  FItems := TWithResolution.Elements(FTree, FWith);
  FBody := TWithResolution.BodyOf(FTree, FWith);
  if (FItems = nil) or (FBody = nil) then
  begin
    Exit(Fail(cTexts[TWithResolutionText.WithWithoutBody].Text));
  end;
  FRoutine := TRoutineBody.RoutineAt(FTree, FWith.StartOffset);
  if FRoutine = nil then
  begin
    Exit(Fail(cTexts[TWithResolutionText.NotInARoutine].Text));
  end;
  // SetLength füllt mit '' bzw. False.
  SetLength(FPrefixes, Length(FItems));
  SetLength(FUsed, Length(FItems));
  Result := True;
end;

function TWithResolver.CollectQualified: Boolean;
var
  mIndex: Integer;
begin
  Result := CollectIn(FBody, cInBody);
  // "with K, Adresse do": Adresse kann zu K gehören. Von hinten, damit FUsed der früheren Elemente feststeht.
  mIndex := High(FItems);
  while Result and (mIndex > 0) do
  begin
    Result := not FUsed[mIndex] or CollectIn(FItems[mIndex], mIndex);
    Dec(mIndex);
  end;
end;

function TWithResolver.CollectIn(ANode: TSyntaxNode; APlace: Integer): Boolean;
var
  mIdentifiers: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mElement: Integer;
  mEntry: TQualified;
begin
  Result := True;
  mIdentifiers := TList<TSyntaxNode>.Create;
  try
    CollectIdentifiers(ANode, mIdentifiers);
    for mNode in mIdentifiers do
    begin
      case FLookup(FWith, mNode, mElement) of
        TWithOwner.Unknown:
          Exit(Fail(mNode.Name + cTexts[TWithResolutionText.CannotBeResolvedUnambiguously].Text));
        TWithOwner.Element:
          if (mElement >= 0) and (mElement <= High(FItems)) and ((APlace = cInBody) or (mElement < APlace)) then
          begin
            FUsed[mElement] := True;
            mEntry.Place := APlace;
            mEntry.Offset := mNode.StartOffset - ANode.StartOffset;
            mEntry.Element := mElement;
            FQualified.Add(mEntry);
          end;
      else
        // Other: bleibt, wie es ist.
      end;
    end;
  finally
    mIdentifiers.Free;
  end;
end;

function TWithResolver.PrefixElement(AIndex: Integer): Boolean;
var
  mProbed: TProbedType;
begin
  Result := True;
  if IsSimple(FItems[AIndex]) then
  begin
    FPrefixes[AIndex] := QualifiedText(FItems[AIndex], AIndex);
    Exit;
  end;
  // Den Typ fragt Atlas an einer Stelle vor dem with ab; dort hat ein Ausdruck, der ein früheres Element braucht,
  // einen anderen oder keinen.
  if QualifiedText(FItems[AIndex], AIndex) <> TRoutineBody.TextOf(FText, FItems[AIndex]) then
  begin
    Exit(Fail(TRoutineBody.TextOf(FText, FItems[AIndex]) +
      cTexts[TWithResolutionText.CannotBeResolvedUnambiguously].Text));
  end;
  mProbed := TExtractRefactoring.TypeOfExpression(FText, FTree, FItems[AIndex], FWith, FOptions);
  if not mProbed.IsReference then
  begin
    Exit(Fail(cTexts[TWithResolutionText.TypeOfIsNotA].Fmt([TRoutineBody.TextOf(FText, FItems[AIndex])])));
  end;
  if not FInList then
  begin
    Exit(Fail(cTexts[TWithResolutionText.WithIsNotInA].Text));
  end;
  DeclareVariable(AIndex, mProbed);
end;

procedure TWithResolver.DeclareVariable(AIndex: Integer; const AProbed: TProbedType);
var
  mName: string;
  mNode: TSyntaxNode;
  mUsesEdit: TTextEdit;
begin
  mName := TRoutineBody.UniqueName(FTree.Tokens, FOptions.Names.Local(VariableFor(AProbed.Name)));
  while IndexText(mName, FTaken) >= 0 do
  begin
    mName := mName + '_';
  end;
  FTaken := FTaken + [mName];
  FPrefixes[AIndex] := mName;
  // Klammern um eine Typumwandlung braucht die Zuweisung nicht.
  mNode := FItems[AIndex];
  if (mNode.Kind = TSyntaxKind.ParenExpr) and (mNode.ChildCount = 1) then
  begin
    mNode := mNode[0];
  end;
  if FOptions.InlineVar then
  begin
    FDeclarations := FDeclarations + 'var ';
  end
  else
  begin
    FEdits := FEdits + [TRoutineBody.AddVariable(FText, FRoutine, mName, AProbed.Name, FOptions.Style)];
  end;
  FDeclarations := FDeclarations + mName + ' := ' + TRoutineBody.TextOf(FText, mNode) + ';' + FLineBreak +
    FWithIndent;
  if (AProbed.UnitName <> '') and TPascalUsesEdits.AddUnit(FTree.Tokens, FWith.StartOffset, AProbed.UnitName,
    FLineBreak, mUsesEdit) then
  begin
    FEdits := FEdits + [mUsesEdit];
  end;
end;

function TWithResolver.QualifiedText(ANode: TSyntaxNode; APlace: Integer): string;
var
  mEntry: TQualified;
begin
  FQualified.Sort(TComparer<TQualified>.Construct(
    function(const A, B: TQualified): Integer
    begin
      Result := B.Offset - A.Offset;
    end));
  Result := TRoutineBody.TextOf(FText, ANode);
  for mEntry in FQualified do
  begin
    if mEntry.Place = APlace then
    begin
      Result := Copy(Result, 1, mEntry.Offset) + FPrefixes[mEntry.Element] + '.' + Copy(Result, mEntry.Offset + 1,
        MaxInt);
    end;
  end;
end;

/// <summary>ALine ohne die Einrückung AIndent (sonst ohne führende Leerzeichen).</summary>
function Outdented(const ALine, AIndent: string): string;
begin
  if StartsStr(AIndent, ALine) then
  begin
    Result := Copy(ALine, Length(AIndent) + 1, MaxInt);
  end
  else
  begin
    Result := TrimLeft(ALine);
  end;
end;

function TWithResolver.UnwrappedBlock(const ABodyText: string): string;
var
  mLines: TArray<string>;
  mFirst, mLast, mIndex: Integer;
  mBodyIndent: string;
begin
  Result := '';
  mLines := TTextLines.SplitLines(Copy(ABodyText, 6, Length(ABodyText) - 8));
  mFirst := 0;
  while (mFirst <= High(mLines)) and (Trim(mLines[mFirst]) = '') do
  begin
    Inc(mFirst);
  end;
  mLast := High(mLines);
  while (mLast >= mFirst) and (Trim(mLines[mLast]) = '') do
  begin
    Dec(mLast);
  end;
  if mFirst > mLast then
  begin
    Exit;
  end;
  // Das ";" hinter der letzten Anweisung steht schon hinter der with-Anweisung.
  if EndsStr(';', TrimRight(mLines[mLast])) then
  begin
    mLines[mLast] := TrimRight(mLines[mLast]);
    mLines[mLast] := Copy(mLines[mLast], 1, Length(mLines[mLast]) - 1);
  end;
  mBodyIndent := TTextLines.IndentOf(mLines[mFirst]);
  for mIndex := mFirst to mLast do
  begin
    if mIndex > mFirst then
    begin
      Result := Result + FLineBreak + FWithIndent;
    end;
    Result := Result + Outdented(mLines[mIndex], mBodyIndent);
  end;
end;

function TWithResolver.AlignedStatement(const ABodyText: string): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
  mBodyIndent: string;
begin
  mBodyIndent := FWithIndent;
  if FBody.StartPos.Line > FWith.StartPos.Line then
  begin
    mBodyIndent := TTextLines.IndentOf(FText, FBody.StartPos.Line);
  end;
  mLines := TTextLines.SplitLines(TRoutineBody.Reindent(ABodyText, mBodyIndent, '', FLineBreak));
  Result := '';
  for mIndex := 0 to High(mLines) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + FLineBreak + FWithIndent;
    end;
    Result := Result + mLines[mIndex];
  end;
end;

function TWithResolver.Run(out AResolved: TWithResolved): Boolean;
var
  mIndex: Integer;
  mBodyText, mNewText: string;
begin
  AResolved := Default(TWithResolved);
  Result := Prepare and CollectQualified;
  if Result then
  begin
    FLineBreak := TTextLines.LineBreakOf(FText);
    FWithIndent := TTextLines.IndentOf(FText, FWith.StartPos.Line);
    FInList := TRoutineBody.InList(FWith);
    mIndex := 0;
    while Result and (mIndex <= High(FItems)) do
    begin
      Result := not FUsed[mIndex] or PrefixElement(mIndex);
      Inc(mIndex);
    end;
  end;
  if not Result then
  begin
    AResolved.Reason := FReason;
    Exit;
  end;
  mBodyText := QualifiedText(FBody, cInBody);
  if (FBody.Kind = TSyntaxKind.Block) and FInList and StartsText('begin', mBodyText) and
    EndsText('end', mBodyText) then
  begin
    mNewText := UnwrappedBlock(mBodyText);
  end
  else
  begin
    mNewText := AlignedStatement(mBodyText);
  end;
  AResolved.Action.Title := cTexts[TWithResolutionText.ResolveWith].Text;
  AResolved.Action.Kind := cRewriteKind;
  AResolved.Action.Edits := FEdits + [TTextEdit.Create(TTextRange.Create(FWith.StartPos, FWith.EndPos),
    FDeclarations + mNewText)];
end;

class function TWithResolution.Resolve(const AText: string; ATree: TSyntaxTree; AWith: TSyntaxNode;
  const ALookup: TWithOwnerLookup; const AOptions: TExtractOptions; out AResolved: TWithResolved): Boolean;
var
  mResolver: TWithResolver;
begin
  mResolver := TWithResolver.Create(AText, ATree, AWith, ALookup, AOptions);
  try
    Result := mResolver.Run(AResolved);
  finally
    mResolver.Free;
  end;
end;

class function TWithResolution.Resolve(const AText: string; ATree: TSyntaxTree; AWith: TSyntaxNode;
  const ALookup: TWithOwnerLookup; const AOptions: TExtractOptions; out AAction: TCodeAction): Boolean;
var
  mResolved: TWithResolved;
begin
  Result := Resolve(AText, ATree, AWith, ALookup, AOptions, mResolved);
  AAction := mResolved.Action;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.WithResolution', cTexts);

end.
