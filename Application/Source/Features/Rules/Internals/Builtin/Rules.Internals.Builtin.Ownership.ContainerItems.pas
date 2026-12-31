/// <summary>Regel container-items-not-freed: Objekte in einer Sammlung ohne Besitz.</summary>
/// <remarks>
/// Regel von Rules.Internals.Builtin.Ownership in eigener Unit (#3837):
///   container-items-not-freed  Add/Insert/AddOrSetValue/Enqueue/Push mit einem neu erzeugten Objekt (T.Create(…)
///                     direkt oder über eine lokale Variable, die sonst nur gelesen wird) in eine TList&lt;T>,
///                     TQueue&lt;T>, TStack&lt;T>, TDictionary&lt;K,V> oder eine TObject…-Sammlung ohne Besitz
///                     (TObjectList&lt;T>.Create(False), TObjectDictionary ohne doOwnsValues), die die Unit erzeugt,
///                     wenn T laut Index eine Klasse ist. Still, wenn irgendwo ein Element gelesen und etwas
///                     freigegeben wird, wenn Elemente oder die Sammlung weitergegeben werden und wenn die Besitzart
///                     nicht erkennbar ist. Gegenstück zu stringlist-objects-leak (nur TStringList.AddObject) und
///                     owned-item-freed (doppelte Freigabe in besitzenden Sammlungen).
///                     Korrektur: Typ des Felds und Create auf TObjectList&lt;T> bzw. TObjectDictionary&lt;K,V>
///                     umstellen.
/// </remarks>
unit Rules.Internals.Builtin.Ownership.ContainerItems;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

type
  TContainerItemsNotFreedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Registriert die Regel container-items-not-freed.</summary>
procedure RegisterOwnershipContainerItemsRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Index.Contract,
  Rules.Internals.Derived,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.Ownership.CreatedObjects,
  Rules.Internals.Builtin.Ownership.StringListObjects,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TContainerItemsText = (Title, NotOwned, SwitchType);

const
  cTexts: array[TContainerItemsText] of TAtlasText = (
    (De: 'Objekte in einer Sammlung ohne Besitz'; En: 'Objects in a collection without ownership'),
    (De: '%s (%s) besitzt seine Elemente nicht, und kein Code gibt die mit %s.Create angelegten Objekte frei.';
     En: '%s (%s) does not own its items, and no code frees the objects created with %s.Create.'),
    (De: 'Auf %s umstellen'; En: 'Switch to %s'));

{$SCOPEDENUMS OFF}

const
  cContainerRuleId = 'container-items-not-freed';
  // Sammlungen der Unit System.Generics.Collections und ihre besitzenden Gegenstücke.
  cPlainTypes: array[0..3] of string = ('TList', 'TQueue', 'TStack', 'TDictionary');
  cOwningTypes: array[0..3] of string = ('TObjectList', 'TObjectQueue', 'TObjectStack', 'TObjectDictionary');
  // Methoden, die ein Element aufnehmen; das Element ist das letzte Argument.
  cListAdds: array[0..3] of string = ('Add', 'Insert', 'Enqueue', 'Push');
  cDictionaryAdds: array[0..2] of string = ('Add', 'AddOrSetValue', 'TryAdd');
  // Mitglieder, die ein Element herausgeben.
  cReads: array[0..14] of string = ('Items', 'Values', 'Pop', 'Dequeue', 'Extract', 'ExtractPair', 'First', 'Last',
    'Peek', 'ToArray', 'TryGetValue', 'GetEnumerator', 'List', 'Remove', 'Delete');
  // Aufrufe, die ein Element aus der Sammlung lösen; die Korrektur würde es dann freigeben.
  cDetaching: array[0..3] of string = ('Extract', 'ExtractPair', 'Remove', 'Delete');

type
  /// <summary>Eine Sammlung der Unit: Feld, globale oder lokale Variable.</summary>
  TContainerHost = record
    /// <summary>Ausdruck in Kleinschreibung ohne Self. und Leerraum.</summary>
    Key: string;
    /// <summary>Wie im Quelltext, für die Meldung.</summary>
    Text: string;
    /// <summary>Deklarierter Typ der Sammlung (TypeReference) und der Typ ihrer Elemente bzw. Werte.</summary>
    DeclType: TSyntaxNode;
    ElementType: string;
    IsDictionary: Boolean;
    /// <summary>Nur eine Variable in der Deklaration (sonst keine Korrektur).</summary>
    DeclSingle: Boolean;
    /// <summary>Routine einer lokalen Variablen; nil bei Feldern und globalen Variablen.</summary>
    Scope: TSyntaxNode;
    /// <summary>Einzige Erzeugung X := TList&lt;T&gt;.Create(…); sonst nil bei keiner oder mehreren.</summary>
    Creation: TSyntaxNode;
    Creations: Integer;
    Owning: Boolean;
    /// <summary>Elemente werden freigegeben oder weitergegeben, oder die Besitzart ist unklar: die Regel schweigt.
    /// </summary>
    Handled: Boolean;
    /// <summary>Die Unit löst Elemente heraus (Extract, Remove, Delete): keine Korrektur.</summary>
    Detaching: Boolean;
  end;

  /// <summary>Ein Lauf der Regel über eine Unit.</summary>
  TContainerItemsScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FHosts: TArray<TContainerHost>;
    FAncestry: TAncestry;
    FCreated: TCreatedObjects;
    FFreeInRoutine: TDictionary<TSyntaxNode, Boolean>;
    function KeyOfNode(ANode: TSyntaxNode): string;
    function HostFor(const AKey: string; ARoutine: TSyntaxNode): Integer;
    function RoutineOf(ANode: TSyntaxNode): TSyntaxNode;
    function ContainerType(ANode: TSyntaxNode): string;
    function IsClassType(const AName: string): Boolean;
    procedure AddDeclared(ADecl: TSyntaxNode);
    procedure CollectDeclarations(ANode: TSyntaxNode);
    function CreationType(ANode: TSyntaxNode): TSyntaxNode;
    procedure NoteCreation(ATarget, ACreate: TSyntaxNode);
    procedure NoteAssignment(ANode: TSyntaxNode);
    procedure CollectCreations(ANode: TSyntaxNode);
    function FreesIn(ARoutine: TSyntaxNode): Boolean;
    procedure NoteReceiver(AHost: Integer; AMember, ARoutine: TSyntaxNode);
    procedure NoteElementRead(AHost: Integer; AExpression, ARoutine: TSyntaxNode);
    procedure NoteUse(ANode: TSyntaxNode);
    procedure CollectUses(ANode: TSyntaxNode);
    function IsAddCall(const AHost: TContainerHost; ANode: TSyntaxNode): Boolean;
    procedure CheckAdd(ANode: TSyntaxNode);
    procedure CheckAdds(ANode: TSyntaxNode);
    function SwitchFix(const AHost: TContainerHost; out AFix: TRuleFix): Boolean;
    function CreationEdits(const AHost: TContainerHost; out AEdits: TArray<TTextEdit>): Boolean;
    function ReplaceName(ANode: TSyntaxNode; const AOld, ANew: string; out AEdit: TTextEdit): Boolean;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TContainerItemsScan }

constructor TContainerItemsScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TContainerItemsScan.KeyOfNode(ANode: TSyntaxNode): string;
begin
  Result := TStringListObjectsLeakRule.KeyOf(FCreated.TextOf(ANode));
end;

function TContainerItemsScan.RoutineOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := TSyntaxNodes.Enclosing(ANode, [TSyntaxKind.RoutineDecl]);
end;

// Lokale Variable der Routine ARoutine vor dem Feld oder der globalen Variable gleichen Namens.
function TContainerItemsScan.HostFor(const AKey: string; ARoutine: TSyntaxNode): Integer;
begin
  for Result := 0 to High(FHosts) do
  begin
    if (FHosts[Result].Key = AKey) and (FHosts[Result].Scope = ARoutine) and (ARoutine <> nil) then
    begin
      Exit;
    end;
  end;
  for Result := 0 to High(FHosts) do
  begin
    if (FHosts[Result].Key = AKey) and (FHosts[Result].Scope = nil) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

// Name der Sammlung (ohne Unit-Präfix), wenn ANode ein TypeReference mit Typargumenten auf eine bekannte Sammlung
// ist; sonst ''.
function TContainerItemsScan.ContainerType(ANode: TSyntaxNode): string;
var
  mIndex: Integer;
  mName: string;
begin
  Result := '';
  if (ANode = nil) or (ANode.Kind <> TSyntaxKind.TypeReference) then
  begin
    Exit;
  end;
  mName := ANode.Name;
  mIndex := LastDelimiter('.', mName);
  if mIndex > 0 then
  begin
    mName := Copy(mName, mIndex + 1, MaxInt);
  end;
  if MatchText(mName, cPlainTypes) or MatchText(mName, cOwningTypes) then
  begin
    Result := mName;
  end;
end;

// Ist AName laut Datei oder Index eine Klasse (kein Record, Interface oder unbekannter Typ)?
function TContainerItemsScan.IsClassType(const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
begin
  Result := FAncestry.FindClass(AName, mLocation) and (mLocation.Symbol.Kind = TIndexSymbolKind.ClassType);
end;

// Eine Deklaration Name1, Name2: TList<T> (Feld oder Variable).
procedure TContainerItemsScan.AddDeclared(ADecl: TSyntaxNode);
var
  mHost: TContainerHost;
  mType, mArguments: TSyntaxNode;
  mNames: TArray<string>;
  mName: string;
  mIndex: Integer;
begin
  mType := ADecl[0];
  mArguments := nil;
  for mIndex := 0 to mType.ChildCount - 1 do
  begin
    if mType[mIndex].Kind = TSyntaxKind.GenericArgs then
    begin
      mArguments := mType[mIndex];
    end;
  end;
  if (mArguments = nil) or (mArguments.ChildCount = 0) then
  begin
    Exit;
  end;
  mHost := Default(TContainerHost);
  mHost.DeclType := mType;
  mHost.ElementType := mArguments[mArguments.ChildCount - 1].Name;
  mHost.IsDictionary := EndsText('Dictionary', ContainerType(mType));
  if ADecl.Kind = TSyntaxKind.VarDecl then
  begin
    mHost.Scope := RoutineOf(ADecl);
  end;
  mNames := ADecl.Name.Split([',']);
  mHost.DeclSingle := Length(mNames) = 1;
  for mName in mNames do
  begin
    mHost.Text := Trim(mName);
    mHost.Key := TStringListObjectsLeakRule.KeyOf(mName);
    FHosts := FHosts + [mHost];
  end;
end;

// Felder und Variablen mit dem Typ einer Sammlung von Klassen.
procedure TContainerItemsScan.CollectDeclarations(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind in [TSyntaxKind.Field, TSyntaxKind.VarDecl]) and (mNode.ChildCount > 0) and
        (ContainerType(mNode[0]) <> '') then
      begin
        AddDeclared(mNode);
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

// Der Knoten mit dem Typnamen von X<…>.Create(…) bzw. X<…>.Create; nil, wenn ANode keine Erzeugung einer
// Sammlung ist.
function TContainerItemsScan.CreationType(ANode: TSyntaxNode): TSyntaxNode;
var
  mAccess: TSyntaxNode;
begin
  Result := nil;
  mAccess := ANode;
  if (mAccess.Kind = TSyntaxKind.Call) and (mAccess.ChildCount > 0) then
  begin
    mAccess := mAccess[0];
  end;
  if TCreatedObjects.IsCreateAccess(mAccess) and (mAccess[0].Kind = TSyntaxKind.MemberAccess) and
    (mAccess[0].ChildCount = 2) and (mAccess[0][1].Kind = TSyntaxKind.GenericArgs) and
    (MatchText(mAccess[0].Name, cPlainTypes) or MatchText(mAccess[0].Name, cOwningTypes)) then
  begin
    Result := mAccess[0];
  end;
end;

// X := TObjectList<T>.Create(…): besitzt die Sammlung ihre Elemente? Unklare Fälle (Variable als Argument) lassen
// die Regel schweigen.
procedure TContainerItemsScan.NoteCreation(ATarget, ACreate: TSyntaxNode);
var
  mHost: Integer;
  mType: TSyntaxNode;
  mFirst: string;
  mOwning: Boolean;
begin
  mHost := HostFor(KeyOfNode(ATarget), RoutineOf(ATarget));
  if mHost < 0 then
  begin
    Exit;
  end;
  mType := CreationType(ACreate);
  mFirst := '';
  if (ACreate.Kind = TSyntaxKind.Call) and (ACreate.ChildCount > 1) then
  begin
    mFirst := FCreated.TextOf(ACreate[1]);
  end;
  mOwning := False;
  if MatchText(mType.Name, ['TObjectList', 'TObjectQueue', 'TObjectStack']) then
  begin
    mOwning := (ACreate.ChildCount < 2) or SameText(mFirst, 'True');
    FHosts[mHost].Handled := FHosts[mHost].Handled or not (mOwning or SameText(mFirst, 'False'));
  end
  else if SameText(mType.Name, 'TObjectDictionary') then
  begin
    mOwning := ContainsText(mFirst, 'doOwnsValues');
    FHosts[mHost].Handled := FHosts[mHost].Handled or not (mOwning or MatchText(mFirst, ['', '[]', '[doOwnsKeys]']));
  end;
  FHosts[mHost].Owning := FHosts[mHost].Owning or mOwning;
  Inc(FHosts[mHost].Creations);
  FHosts[mHost].Creation := ACreate;
end;

// Zuweisung an eine Sammlung: eine Erzeugung oder etwas anderes (dann schweigt die Regel), OwnsObjects := …
procedure TContainerItemsScan.NoteAssignment(ANode: TSyntaxNode);
var
  mHost: Integer;
begin
  if (ANode.Kind <> TSyntaxKind.AssignStatement) or (ANode.ChildCount <> 2) then
  begin
    Exit;
  end;
  if CreationType(ANode[1]) <> nil then
  begin
    NoteCreation(ANode[0], ANode[1]);
  end
  else if (ANode[0].Kind = TSyntaxKind.MemberAccess) and SameText(ANode[0].Name, 'OwnsObjects') and
    (ANode[0].ChildCount = 1) then
  begin
    mHost := HostFor(KeyOfNode(ANode[0][0]), RoutineOf(ANode));
    if mHost >= 0 then
    begin
      FHosts[mHost].Handled := True;
    end;
  end
  else
  begin
    mHost := HostFor(KeyOfNode(ANode[0]), RoutineOf(ANode));
    if mHost >= 0 then
    begin
      FHosts[mHost].Handled := True;
    end;
  end;
end;

procedure TContainerItemsScan.CollectCreations(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      NoteAssignment(mNode);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// Gibt die Routine irgendetwas frei? (je Routine einmal bestimmt)
function TContainerItemsScan.FreesIn(ARoutine: TSyntaxNode): Boolean;
begin
  if ARoutine = nil then
  begin
    Exit(False);
  end;
  if not FFreeInRoutine.TryGetValue(ARoutine, Result) then
  begin
    Result := TCreatedObjects.ContainsFree(ARoutine);
    FFreeInRoutine.Add(ARoutine, Result);
  end;
end;

// Ein Element wird aus der Sammlung gelesen: wird es weitergegeben, schweigt die Regel; wird in der Routine etwas
// freigegeben, gilt das als Freigabe der Elemente.
procedure TContainerItemsScan.NoteElementRead(AHost: Integer; AExpression, ARoutine: TSyntaxNode);
var
  mNode: TSyntaxNode;
begin
  mNode := AExpression;
  while (mNode.Parent <> nil) and (mNode.Parent.Kind in [TSyntaxKind.Call, TSyntaxKind.IndexAccess]) and
    (mNode.Parent[0] = mNode) do
  begin
    mNode := mNode.Parent;
  end;
  if TCreatedObjects.IsPassedOn(mNode) or FreesIn(ARoutine) then
  begin
    FHosts[AHost].Handled := True;
  end;
end;

// X.Member der Sammlung X: Lesen, Herauslösen von Elementen.
procedure TContainerItemsScan.NoteReceiver(AHost: Integer; AMember, ARoutine: TSyntaxNode);
begin
  if MatchText(AMember.Name, cDetaching) then
  begin
    FHosts[AHost].Detaching := True;
  end;
  if MatchText(AMember.Name, cReads) then
  begin
    NoteElementRead(AHost, AMember, ARoutine);
  end;
end;

// Ein Knoten, der die Sammlung nennt: Empfänger eines Mitglieds, Indexzugriff, for-in oder Weitergabe.
procedure TContainerItemsScan.NoteUse(ANode: TSyntaxNode);
var
  mHost, mIndex: Integer;
  mRoutine: TSyntaxNode;
begin
  if (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount >= 1) then
  begin
    mRoutine := RoutineOf(ANode);
    mHost := HostFor(KeyOfNode(ANode[0]), mRoutine);
    if mHost >= 0 then
    begin
      NoteReceiver(mHost, ANode, mRoutine);
    end;
  end
  else if (ANode.Kind = TSyntaxKind.IndexAccess) and (ANode.ChildCount >= 1) then
  begin
    mRoutine := RoutineOf(ANode);
    mHost := HostFor(KeyOfNode(ANode[0]), mRoutine);
    if mHost >= 0 then
    begin
      NoteElementRead(mHost, ANode, mRoutine);
    end;
  end
  else if ANode.Kind = TSyntaxKind.ForInStatement then
  begin
    mRoutine := RoutineOf(ANode);
    for mIndex := 0 to ANode.ChildCount - 1 do
    begin
      mHost := HostFor(KeyOfNode(ANode[mIndex]), mRoutine);
      if mHost >= 0 then
      begin
        NoteElementRead(mHost, ANode[mIndex], mRoutine);
      end;
    end;
  end;
  if (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and TCreatedObjects.IsPassedOn(ANode) then
  begin
    mHost := HostFor(KeyOfNode(ANode), RoutineOf(ANode));
    if mHost >= 0 then
    begin
      FHosts[mHost].Handled := True;
    end;
  end;
end;

procedure TContainerItemsScan.CollectUses(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      NoteUse(mNode);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// Nimmt ANode (X.Add(…) usw.) ein Element der Sammlung AHost auf?
function TContainerItemsScan.IsAddCall(const AHost: TContainerHost; ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount >= 2) and (ANode[0].Kind = TSyntaxKind.MemberAccess);
  if Result and AHost.IsDictionary then
  begin
    Result := MatchText(ANode.Name, cDictionaryAdds) and (ANode.ChildCount = 3);
  end
  else if Result then
  begin
    Result := MatchText(ANode.Name, cListAdds) and
      (ANode.ChildCount = 2 + Ord(SameText(ANode.Name, 'Insert')));
  end;
end;

procedure TContainerItemsScan.CheckAdd(ANode: TSyntaxNode);
var
  mHost: Integer;
  mClassName: string;
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  if (ANode.Kind <> TSyntaxKind.Call) or (ANode.ChildCount < 2) or (ANode[0].Kind <> TSyntaxKind.MemberAccess) or
    (ANode[0].ChildCount <> 1) then
  begin
    Exit;
  end;
  mHost := HostFor(KeyOfNode(ANode[0][0]), RoutineOf(ANode));
  if (mHost < 0) or not IsAddCall(FHosts[mHost], ANode) or (FHosts[mHost].Creations = 0) or
    FHosts[mHost].Owning or FHosts[mHost].Handled or not IsClassType(FHosts[mHost].ElementType) then
  begin
    Exit;
  end;
  mClassName := FCreated.ClassOfArgument(ANode, ANode[ANode.ChildCount - 1]);
  if mClassName = '' then
  begin
    Exit;
  end;
  mFixes := nil;
  if SwitchFix(FHosts[mHost], mFix) then
  begin
    mFixes := [mFix];
  end;
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
    cTexts[TContainerItemsText.NotOwned].Fmt([FHosts[mHost].Text, FCreated.TextOf(FHosts[mHost].DeclType),
    mClassName]), TRuleConfidence.Medium, mFixes);
end;

// Prüft jeden Knoten mit CheckAdd.
procedure TContainerItemsScan.CheckAdds(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      CheckAdd(mNode);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// Ersetzt den Typnamen AOld am Anfang von ANode durch ANew; False, wenn ANode anders beginnt (Unit-Präfix).
function TContainerItemsScan.ReplaceName(ANode: TSyntaxNode; const AOld, ANew: string; out AEdit: TTextEdit): Boolean;
begin
  Result := StartsStr(AOld + '<', FCreated.TextOf(ANode)) and (ANode.StartPos.Line = ANode.EndPos.Line);
  if Result then
  begin
    AEdit := TTextEdit.Create(TTextRange.Create(ANode.StartPos.Line, ANode.StartPos.Character, ANode.StartPos.Line,
      ANode.StartPos.Character + Length(AOld)), ANew);
  end;
end;

// Besitzende Gegenstück zu einer Sammlung: TList → TObjectList; Sammlungen, die schon besitzen, bleiben.
function OwningName(const AName: string): string;
var
  mIndex: Integer;
begin
  mIndex := IndexText(AName, cPlainTypes);
  Result := AName;
  if mIndex >= 0 then
  begin
    Result := cOwningTypes[mIndex];
  end;
end;

// Create anpassen: aus TList<T>.Create wird TObjectList<T>.Create, bei Dictionaries kommt [doOwnsValues] dazu, aus
// Create(False) wird Create(True). Nur für Create ohne Argumente bzw. mit dem besitzlosen Argument; sonst False.
function TContainerItemsScan.CreationEdits(const AHost: TContainerHost; out AEdits: TArray<TTextEdit>): Boolean;
var
  mCreate, mType: TSyntaxNode;
  mName, mArgument, mOwning: string;
  mEdit: TTextEdit;
begin
  mCreate := AHost.Creation;
  mType := CreationType(mCreate);
  mName := mType.Name;
  mArgument := '';
  AEdits := nil;
  if (mCreate.Kind = TSyntaxKind.Call) and (mCreate.ChildCount = 2) then
  begin
    mArgument := FCreated.TextOf(mCreate[1]);
  end;
  Result := (mCreate.Kind = TSyntaxKind.MemberAccess) or (mCreate.ChildCount = 1) or (mArgument <> '');
  if not Result then
  begin
    Exit;
  end;
  if MatchText(mName, cPlainTypes) then
  begin
    // Create() mit leeren Klammern lässt sich bei Dictionaries nicht einfach ergänzen.
    Result := ReplaceName(mType, mName, OwningName(mName), mEdit) and (mArgument = '') and
      (not SameText(mName, 'TDictionary') or (mCreate.Kind = TSyntaxKind.MemberAccess));
    if Result and SameText(mName, 'TDictionary') then
    begin
      AEdits := [mEdit, TTextEdit.Create(TTextRange.Create(mCreate.EndPos, mCreate.EndPos), '([doOwnsValues])')];
    end
    else if Result then
    begin
      AEdits := [mEdit];
    end;
  end
  else if SameText(mName, 'TObjectDictionary') then
  begin
    mOwning := IfThen(SameText(mArgument, '[doOwnsKeys]'), '[doOwnsKeys, doOwnsValues]', '[doOwnsValues]');
    Result := (mCreate.Kind = TSyntaxKind.MemberAccess) or MatchText(mArgument, ['[]', '[doOwnsKeys]']);
    if Result and (mArgument = '') then
    begin
      AEdits := [TTextEdit.Create(TTextRange.Create(mCreate.EndPos, mCreate.EndPos), '([doOwnsValues])')];
    end
    else if Result then
    begin
      AEdits := [TTextEdit.Create(TTextRange.Create(mCreate[1].StartPos, mCreate[1].EndPos), mOwning)];
    end;
  end
  else
  begin
    Result := SameText(mArgument, 'False');
    if Result then
    begin
      AEdits := [TTextEdit.Create(TTextRange.Create(mCreate[1].StartPos, mCreate[1].EndPos), 'True')];
    end;
  end;
end;

// Korrektur A: Typ der Variablen und Create auf die besitzende Sammlung umstellen. Nur bei einer Erzeugung, einer
// Variablen je Deklaration und wenn die Unit keine Elemente herauslöst (die Sammlung würde sie freigeben).
function TContainerItemsScan.SwitchFix(const AHost: TContainerHost; out AFix: TRuleFix): Boolean;
var
  mEdits: TArray<TTextEdit>;
  mTypeEdit: TTextEdit;
  mName: string;
begin
  Result := AHost.DeclSingle and (AHost.Creations = 1) and not AHost.Detaching and CreationEdits(AHost, mEdits);
  if not Result then
  begin
    Exit;
  end;
  mName := ContainerType(AHost.DeclType);
  if MatchText(mName, cPlainTypes) then
  begin
    Result := ReplaceName(AHost.DeclType, mName, OwningName(mName), mTypeEdit);
    mEdits := TArray<TTextEdit>.Create(mTypeEdit) + mEdits;
  end;
  if Result then
  begin
    AFix := TRuleFix.Create(cTexts[TContainerItemsText.SwitchType].Fmt([OwningName(CreationType(
      AHost.Creation).Name)]), mEdits);
  end;
end;

procedure TContainerItemsScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) or not (ContainsText(FContext.Text, 'Create')) then
  begin
    Exit;
  end;
  FHosts := nil;
  FFreeInRoutine := TDictionary<TSyntaxNode, Boolean>.Create;
  FAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
  FCreated := TCreatedObjects.Create(FContext.Text, FAncestry);
  try
    CollectDeclarations(FContext.Tree.Root);
    if FHosts <> nil then
    begin
      CollectCreations(FContext.Tree.Root);
      CollectUses(FContext.Tree.Root);
      CheckAdds(FContext.Tree.Root);
    end;
  finally
    FCreated.Free;
    FAncestry.Free;
    FFreeInRoutine.Free;
  end;
end;

{ TContainerItemsNotFreedRule }

function TContainerItemsNotFreedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cContainerRuleId, TRuleSeverity.Warning, cTexts[TContainerItemsText.Title].Text);
end;

procedure TContainerItemsNotFreedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mWorker: TContainerItemsScan;
begin
  mWorker := TContainerItemsScan.Create(AContext, AReport);
  try
    mWorker.Run;
  finally
    mWorker.Free;
  end;
end;

procedure RegisterOwnershipContainerItemsRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TContainerItemsNotFreedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Ownership.ContainerItems', cTexts);

end.
