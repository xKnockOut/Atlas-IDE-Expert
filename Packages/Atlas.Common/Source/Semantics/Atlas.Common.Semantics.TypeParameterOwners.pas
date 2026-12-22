/// <summary>Wer vergibt die Typparameter einer Datei, und welcher Vergeber gilt an einer Stelle?</summary>
/// <remarks>
/// Vergeber von Typparametern im Baum einer Datei: die Typdeklaration (TListe&lt;T&gt; = class), der
/// Methodenkopf in der Klasse und im Rumpf (Suche&lt;U&gt;) und der Typ im Kopf eines Rumpfs
/// (TListe&lt;T&gt;.Suche). Ein Typparameter gilt in der Deklaration bzw. Routine seines Vergebers; ein innerer
/// Vergeber desselben Namens verdeckt ihn (Wandle&lt;T&gt; in TListe&lt;T&gt;). Grundlage für das Umbenennen von
/// Typparametern und ihre Symbole im SCIP-Export.
/// </remarks>
unit Atlas.Common.Semantics.TypeParameterOwners;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Wer einen Typparameter vergibt: Typ oder Routinenkopf mit seiner Gruppe in spitzen Klammern.</summary>
  TTypeParameterOwner = record
    /// <summary>Typdeklaration oder Routinenkopf.</summary>
    Node: TSyntaxNode;
    /// <summary>Gruppe eines Typs: in seiner Deklaration oder im Kopf eines Rumpfs (TListe&lt;T&gt;.Add); sonst die
    /// Gruppe einer Methode.</summary>
    TypePart: Boolean;
    /// <summary>Gruppe in spitzen Klammern mit einem Kind je Typparameter.</summary>
    Group: TSyntaxNode;
    /// <summary>Qualifizierter Typ- oder Methodenname, gleich in Deklaration und Rumpf.</summary>
    Key: string;
    /// <summary>Bereich, in dem der Typparameter gilt.</summary>
    StartOffset: Integer;
    EndOffset: Integer;
    /// <summary>Token des Namens vor der Gruppe (TListe, Suche); -1 ohne.</summary>
    NameToken: Integer;
    /// <summary>Liegt AOffset im Geltungsbereich?</summary>
    function Contains(AOffset: Integer): Boolean;
    /// <summary>Liegt AOffset in der Gruppe in spitzen Klammern?</summary>
    function InGroup(AOffset: Integer): Boolean;
    /// <summary>Beginnt an AOffset einer der Typparameter der Gruppe? False auch bei seinen Verwendungen in den
    /// Einschränkungen der Gruppe (K; V: TListe&lt;K&gt;).</summary>
    function DeclaresAt(AOffset: Integer): Boolean;
    /// <summary>Liegt AOther in diesem Vergeber und verdeckt dort dessen Typparameter? Bei gleichem Bereich (Rumpf
    /// TListe&lt;T&gt;.Wandle&lt;T&gt;) verdeckt die Gruppe der Methode die des Typs.</summary>
    function IsHiddenBy(const AOther: TTypeParameterOwner): Boolean;
    /// <summary>Derselbe Typ bzw. dieselbe Methode (Deklaration und Rumpf)?</summary>
    function SameOwner(const AOther: TTypeParameterOwner): Boolean;
  end;

  /// <summary>Vergeber eines Namens in Baumreihenfolge.</summary>
  TTypeParameterOwnerList = TArray<TTypeParameterOwner>;

  /// <summary>Alle Vergeber von Typparametern eines Baums, nach dem Namen des Typparameters.</summary>
  TTypeParameterOwners = class
  private
    FTree: TSyntaxTree;
    /// <summary>Vergeber je Name des Typparameters (groß, ohne &amp;).</summary>
    FOwners: TDictionary<string, TTypeParameterOwnerList>;
    /// <summary>Trägt die Gruppe AGroup für jeden ihrer Namen ein.</summary>
    procedure AddGroup(AGroup: TSyntaxNode);
    /// <summary>Namenskette vor der Gruppe, die am Token AGroupToken beginnt (TAussen&lt;K&gt;.TInnen vor &lt;T&gt;:
    /// TAussen.TInnen); ANameToken: Token des letzten Namens, -1 ohne.</summary>
    function ChainBefore(AGroupToken: Integer; out ANameToken: Integer): string;
    /// <summary>Vergeber zur Gruppe AGroup: Typ, Methode in der Klasse oder Kopf eines Rumpfs.</summary>
    function OwnerOf(AGroup: TSyntaxNode): TTypeParameterOwner;
  public
    /// <summary>Liest die Vergeber aus ATree (gehört dem Aufrufer und muss länger leben).</summary>
    constructor Create(ATree: TSyntaxTree);
    destructor Destroy; override;
    /// <summary>Vergeber des Namens AName (ohne Groß-/Kleinschreibung und &amp;); leer ohne.</summary>
    function OwnersOf(const AName: string): TTypeParameterOwnerList;
    /// <summary>Vergibt die Datei gar keine Typparameter?</summary>
    function IsEmpty: Boolean;
    /// <summary>Stelle des Vergebers in AOwners, der an AOffset gilt: Die Gruppe um die Stelle entscheidet zuerst,
    /// dann der innerste Vergeber; -1 ohne.</summary>
    class function IndexAt(const AOwners: TTypeParameterOwnerList; AOffset: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.TokenCursor;

{ TTypeParameterOwner }

function TTypeParameterOwner.Contains(AOffset: Integer): Boolean;
begin
  Result := (AOffset >= StartOffset) and (AOffset < EndOffset);
end;

function TTypeParameterOwner.InGroup(AOffset: Integer): Boolean;
begin
  Result := (AOffset >= Group.StartOffset) and (AOffset < Group.EndOffset);
end;

function TTypeParameterOwner.DeclaresAt(AOffset: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to Group.ChildCount - 1 do
  begin
    Result := Result or (Group[mIndex].StartOffset = AOffset);
  end;
end;

function TTypeParameterOwner.IsHiddenBy(const AOther: TTypeParameterOwner): Boolean;
begin
  Result := (AOther.StartOffset >= StartOffset) and (AOther.EndOffset <= EndOffset) and
    ((AOther.StartOffset <> StartOffset) or (AOther.EndOffset <> EndOffset) or (TypePart and not AOther.TypePart));
end;

function TTypeParameterOwner.SameOwner(const AOther: TTypeParameterOwner): Boolean;
begin
  Result := (TypePart = AOther.TypePart) and SameText(Key, AOther.Key);
end;

{ TTypeParameterOwners }

constructor TTypeParameterOwners.Create(ATree: TSyntaxTree);
var
  mNode: TSyntaxNode;
begin
  inherited Create;
  FTree := ATree;
  FOwners := TDictionary<string, TTypeParameterOwnerList>.Create;
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    // In einer Methodenzuordnung (procedure IFoo<Integer>.Bar = MyBar) stehen Typargumente, keine Typparameter.
    if (mNode.Kind = TSyntaxKind.GenericParams) and (mNode.Parent <> nil) and not mNode.Parent.IsMethodResolution then
    begin
      AddGroup(mNode);
    end;
  end;
end;

destructor TTypeParameterOwners.Destroy;
begin
  FOwners.Free;
  inherited;
end;

procedure TTypeParameterOwners.AddGroup(AGroup: TSyntaxNode);
var
  mIndex: Integer;
  mKey: string;
  mOwner: TTypeParameterOwner;
  mList: TTypeParameterOwnerList;
begin
  mOwner := OwnerOf(AGroup);
  for mIndex := 0 to AGroup.ChildCount - 1 do
  begin
    mKey := AnsiUpperCase(TPascalLexer.PlainName(AGroup[mIndex].Name));
    if not FOwners.TryGetValue(mKey, mList) then
    begin
      mList := nil;
    end;
    FOwners.AddOrSetValue(mKey, mList + [mOwner]);
  end;
end;

function TTypeParameterOwners.ChainBefore(AGroupToken: Integer; out ANameToken: Integer): string;
var
  mIndex, mDot, mDepth: Integer;
begin
  Result := '';
  ANameToken := PreviousCode(FTree.Tokens, AGroupToken);
  if ANameToken < 0 then
  begin
    Exit;
  end;
  Result := TPascalLexer.PlainName(FTree.Tokens[ANameToken].Text);
  mDot := PreviousCode(FTree.Tokens, ANameToken);
  while (mDot > 0) and FTree.Tokens[mDot].IsSymbol('.') do
  begin
    mIndex := PreviousCode(FTree.Tokens, mDot);
    // Typparameter des umgebenden Typs (TAussen<K>.) überspringen.
    if (mIndex >= 0) and FTree.Tokens[mIndex].IsSymbol('>') then
    begin
      mDepth := 0;
      repeat
        Inc(mDepth, Ord(FTree.Tokens[mIndex].IsSymbol('>')) - Ord(FTree.Tokens[mIndex].IsSymbol('<')));
        mIndex := PreviousCode(FTree.Tokens, mIndex);
      until (mIndex < 0) or (mDepth = 0);
    end;
    if mIndex < 0 then
    begin
      Exit;
    end;
    Result := TPascalLexer.PlainName(FTree.Tokens[mIndex].Text) + '.' + Result;
    mDot := PreviousCode(FTree.Tokens, mIndex);
  end;
end;

function TTypeParameterOwners.OwnerOf(AGroup: TSyntaxNode): TTypeParameterOwner;
var
  mNode, mScope: TSyntaxNode;
  mNext: Integer;
  mChain: string;
begin
  mNode := AGroup.Parent;
  Result := Default(TTypeParameterOwner);
  Result.Node := mNode;
  Result.Group := AGroup;
  mChain := ChainBefore(FTree.FirstTokenFrom(AGroup.StartOffset), Result.NameToken);
  mScope := mNode;
  if mNode.Kind = TSyntaxKind.TypeDecl then
  begin
    Result.TypePart := True;
    Result.Key := mNode.EnclosingTypeName;
  end
  else
  begin
    // Rumpf: Kopf und Block gehören zur Routine.
    if (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.RoutineDecl) then
    begin
      mScope := mNode.Parent;
    end;
    // TListe<T>.Add: Gruppe des Typs vor dem Punkt.
    mNext := NextCode(FTree.Tokens, FTree.FirstTokenFrom(AGroup.EndOffset));
    Result.TypePart := (mNext <= High(FTree.Tokens)) and FTree.Tokens[mNext].IsSymbol('.');
    Result.Key := mChain;
    if not Result.TypePart and (Pos('.', mNode.Name) = 0) and (mNode.EnclosingTypeName <> '') then
    begin
      Result.Key := mNode.EnclosingTypeName + '.' + mChain;
    end;
  end;
  Result.StartOffset := mScope.StartOffset;
  Result.EndOffset := mScope.EndOffset;
end;

function TTypeParameterOwners.OwnersOf(const AName: string): TTypeParameterOwnerList;
begin
  if not FOwners.TryGetValue(AnsiUpperCase(TPascalLexer.PlainName(AName)), Result) then
  begin
    Result := nil;
  end;
end;

function TTypeParameterOwners.IsEmpty: Boolean;
begin
  Result := FOwners.Count = 0;
end;

class function TTypeParameterOwners.IndexAt(const AOwners: TTypeParameterOwnerList; AOffset: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AOwners) do
  begin
    if AOwners[mIndex].InGroup(AOffset) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
  for mIndex := 0 to High(AOwners) do
  begin
    if AOwners[mIndex].Contains(AOffset) and ((Result < 0) or AOwners[Result].IsHiddenBy(AOwners[mIndex])) then
    begin
      Result := mIndex;
    end;
  end;
end;

end.
