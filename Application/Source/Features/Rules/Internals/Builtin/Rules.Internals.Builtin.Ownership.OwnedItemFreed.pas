/// <summary>Regel owned-item-freed: Element einer besitzenden Liste zusätzlich freigegeben.</summary>
/// <remarks>
/// Regel owned-item-freed aus Rules.Internals.Builtin.Ownership (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Ownership.OwnedItemFreed;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Registry,
  Atlas.Common.Index.Contract;

type
  TOwnedItemFreedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Besitzt eine Liste, die mit ATypeName und den Argumenten AArguments von Create erzeugt wird,
    /// ihre Elemente? AIsDictionary meldet ein TObjectDictionary (besitzt nur mit doOwnsValues).</summary>
    class function CreatesOwning(const ATypeName, AArguments: string; out AIsDictionary: Boolean): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.RegularExpressions,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Ownership.Shared,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Ownership.TokenScan,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cOwnedItemFreedRuleId = 'owned-item-freed';
  cRemoveMethods: array[0..4] of string = ('Delete', 'Remove', 'RemoveItem', 'Clear', 'DeleteRange');
  cExtractMethods: array[0..3] of string = ('Extract', 'ExtractAt', 'ExtractItem', 'ExtractPair');

type
  /// <summary>Eine besitzende Liste der Unit.</summary>
  TOwningList = record
    Name: string;
    IsDictionary: Boolean;
  end;
  /// <summary>Eine Freigabe eines Listenelements in einer Routine.</summary>
  TItemFree = record
    List: TOwningList;
    /// <summary>Code-Position des ersten und letzten Tokens des freigegebenen Ausdrucks.</summary>
    First, Last: Integer;
    /// <summary>Indexausdruck bei Liste[Index].Free, sonst leer.</summary>
    IndexText: string;
    /// <summary>Name der Elementvariablen bei Element.Free, sonst leer.</summary>
    Alias: string;
  end;
  /// <summary>Wie eine Liste in einer Routine ein Element entfernt.</summary>
  TItemRemoval = record
    /// <summary>Methode (Delete, Remove …) oder "die Zuweisung an …"; leer ohne.</summary>
    Text: string;
    /// <summary>Code-Position der Methode, -1 ohne.</summary>
    Position: Integer;
    /// <summary>Nimmt die Routine Elemente mit Extract heraus?</summary>
    Extracted: Boolean;
  end;
  /// <summary>Prüft eine Datei auf owned-item-freed.</summary>
  TOwnedItemFreedScan = class(TOwnershipTokenScan)
  private
    FLists: TArray<TOwningList>;
    FCreated: TArray<string>;
    FNotOwning: TArray<string>;
    FDeclared: TArray<string>;
    procedure AddList(const AName: string; AIsDictionary: Boolean);
    function SkipUnitPrefix(APosition: Integer): Integer;
    function CreateArguments(AOpen: Integer): string;
    procedure CollectCreation(APosition: Integer);
    function IsOwnsObjectsFalse(APosition: Integer): Boolean;
    procedure CollectDeclared(APosition: Integer);
    procedure CollectAt(APosition: Integer; AInParameters: Boolean);
    procedure CollectLists;
    function ListAt(APosition: Integer; out AList: TOwningList): Boolean;
    function ElementAccess(APosition: Integer; out AAfter: Integer; out AIndex: string): Boolean;
    function FreeAfter(AExprLast: Integer): Boolean;
    function IsEndItem(APosition: Integer): Boolean;
    function IsElementRead(APosition: Integer): Boolean;
    function IsElementAssign(APosition: Integer; var AList: TOwningList): Boolean;
    function IsForInHead(APosition: Integer): Boolean;
    function IsLoopSource(APosition: Integer; const AList: TOwningList): Boolean;
    function FreeInLoop(APosition, AFreePosition: Integer): Boolean;
    function IsLoopAlias(APosition, AFreePosition: Integer; var AList: TOwningList): Boolean;
    function AliasList(ABlock: TSyntaxNode; AFreePosition: Integer; const AName: string;
      out AList: TOwningList): Boolean;
    function OwnStatement(APosition: Integer; out ANode: TSyntaxNode): Boolean;
    function RemoveFreeFix(APosition: Integer; out AFix: TRuleFix): Boolean;
    function DeleteFix(const AFree: TItemFree; out AFix: TRuleFix): Boolean;
    function FreeAndNilAt(ABlock: TSyntaxNode; APosition: Integer; var AItem: TItemFree): Boolean;
    function IndexedFreeAt(APosition: Integer; var AItem: TItemFree): Boolean;
    function AliasFreeAt(ABlock: TSyntaxNode; APosition: Integer; var AItem: TItemFree): Boolean;
    function FreeAt(ABlock: TSyntaxNode; APosition: Integer; out AItem: TItemFree): Boolean;
    function CollectFrees(ABlock: TSyntaxNode): TArray<TItemFree>;
    procedure NoteRemoval(APosition: Integer; var ARemoval: TItemRemoval);
    function RemovalOf(ABlock: TSyntaxNode; const AItem: TItemFree): TItemRemoval;
    function RemovalFixes(const AItem: TItemFree; const ARemoval: TItemRemoval): TArray<TRuleFix>;
    function ListFreeFixes(const AItem: TItemFree): TArray<TRuleFix>;
    procedure ReportFree(ABlock: TSyntaxNode; const AItem: TItemFree);
    procedure CheckRoutine(ARoutine: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode);
  public
    procedure Run;
  end;

/// <summary>Korrektur Extract bzw. ExtractPair statt Remove am Token AToken.</summary>
function ExtractFix(const AToken: TPascalToken; AIsDictionary: Boolean): TRuleFix;
var
  mMethod: string;
begin
  mMethod := 'Extract';
  if AIsDictionary then
  begin
    mMethod := 'ExtractPair';
  end;
  Result := TRuleFix.Create(cTexts[TOwnershipText.InsteadOfRemove].Fmt([mMethod]),
    [TTextEdit.Create(TTextRange.Create(AToken.StartPos,
    AToken.EndPos), mMethod)]);
end;

{ TOwnedItemFreedScan }
procedure TOwnedItemFreedScan.AddList(const AName: string; AIsDictionary: Boolean);
var
  mItem: TOwningList;
begin
  for mItem in FLists do
  begin
    if SameText(mItem.Name, AName) then
    begin
      Exit;
    end;
  end;
  mItem.Name := AName;
  mItem.IsDictionary := AIsDictionary;
  FLists := FLists + [mItem];
end;

/// <summary>Position des Typnamens nach "Unit.Unit." ab APosition.</summary>
function TOwnedItemFreedScan.SkipUnitPrefix(APosition: Integer): Integer;
begin
  Result := APosition;
  while IsWord(Result) and IsSym(Result + 1, '.') and IsWord(Result + 2) and
    not SameText(Token(Result).Text, 'TObjectList') and not SameText(Token(Result).Text, 'TObjectDictionary') do
  begin
    Inc(Result, 2);
  end;
end;

/// <summary>Text der Argumente von Create, wenn bei AOpen "(" steht; sonst leer.</summary>
function TOwnedItemFreedScan.CreateArguments(AOpen: Integer): string;
var
  mClose: Integer;
begin
  Result := '';
  if IsSym(AOpen, '(') then
  begin
    mClose := Closing(AOpen);
    if mClose > AOpen + 1 then
    begin
      Result := TextBetween(AOpen + 1, mClose - 1);
    end;
  end;
end;

/// <summary>Name := TObjectList&lt;T&gt;.Create(…);</summary>
procedure TOwnedItemFreedScan.CollectCreation(APosition: Integer);
var
  mTypePosition, mAfter: Integer;
  mIsDictionary: Boolean;
  mArguments: string;
begin
  mTypePosition := SkipUnitPrefix(APosition + 2);
  if not IsName(mTypePosition, 'TObjectList') and not IsName(mTypePosition, 'TObjectDictionary') then
  begin
    Exit;
  end;
  mAfter := SkipGenericArgs(mTypePosition + 1);
  if not IsSym(mAfter, '.') or not IsName(mAfter + 1, 'Create') then
  begin
    Exit;
  end;
  mArguments := CreateArguments(mAfter + 2);
  FCreated := FCreated + [Token(APosition).Text];
  if TOwnedItemFreedRule.CreatesOwning(Token(mTypePosition).Text, mArguments, mIsDictionary) then
  begin
    AddList(Token(APosition).Text, mIsDictionary);
  end
  else
  begin
    FNotOwning := FNotOwning + [Token(APosition).Text];
  end;
end;

/// <summary>Name.OwnsObjects := False;</summary>
function TOwnedItemFreedScan.IsOwnsObjectsFalse(APosition: Integer): Boolean;
begin
  Result := IsSym(APosition + 1, '.') and IsName(APosition + 2, 'OwnsObjects') and IsSym(APosition + 3, ':=') and
    IsName(APosition + 4, 'False');
end;

/// <summary>A, B: TObjectList; – die Namen stehen vor APosition durch Kommas getrennt.</summary>
procedure TOwnedItemFreedScan.CollectDeclared(APosition: Integer);
var
  mNames: Integer;
begin
  mNames := APosition;
  while IsWord(mNames) do
  begin
    FDeclared := FDeclared + [Token(mNames).Text];
    if not IsSym(mNames - 1, ',') then
    begin
      Break;
    end;
    Dec(mNames, 2);
  end;
end;

/// <summary>AInParameters: Die Position steht in einer Parameterliste. Dort deklarierte Listen erzeugt der
/// Aufrufer; ob sie besitzen, ist unbekannt.</summary>
procedure TOwnedItemFreedScan.CollectAt(APosition: Integer; AInParameters: Boolean);
begin
  if IsSym(APosition + 1, ':=') then
  begin
    CollectCreation(APosition);
  end
  else if IsOwnsObjectsFalse(APosition) then
  begin
    FNotOwning := FNotOwning + [Token(APosition).Text];
  end
  else if not AInParameters and IsSym(APosition + 1, ':') and
    IsName(SkipUnitPrefix(APosition + 2), 'TObjectList') then
  begin
    CollectDeclared(APosition);
  end;
end;

/// <summary>Besitzende Listen der Unit: Erzeugungen, sonst Deklarationen als TObjectList; ohne
/// OwnsObjects := False. Parameter zählen nicht als Deklaration.</summary>
procedure TOwnedItemFreedScan.CollectLists;
var
  mPosition, mIndex, mDepth: Integer;
  mName: string;
begin
  FLists := nil;
  FCreated := nil;
  FNotOwning := nil;
  FDeclared := nil;
  mDepth := 0;
  for mPosition := 0 to High(FCode) - 2 do
  begin
    if IsSym(mPosition, '(') then
    begin
      Inc(mDepth);
    end
    else if IsSym(mPosition, ')') and (mDepth > 0) then
    begin
      Dec(mDepth);
    end
    else if IsWord(mPosition) then
    begin
      CollectAt(mPosition, mDepth > 0);
    end;
  end;
  for mName in FDeclared do
  begin
    if IndexText(mName, FCreated) < 0 then
    begin
      AddList(mName, False);
    end;
  end;
  for mIndex := High(FLists) downto 0 do
  begin
    if IndexText(FLists[mIndex].Name, FNotOwning) >= 0 then
    begin
      Delete(FLists, mIndex, 1);
    end;
  end;
end;

function TOwnedItemFreedScan.ListAt(APosition: Integer; out AList: TOwningList): Boolean;
var
  mItem: TOwningList;
begin
  Result := False;
  // Nur der Name selbst oder Self.Name, keine fremden Objekte.
  if not IsWord(APosition) or (IsSym(APosition - 1, '.') and not IsName(APosition - 2, 'Self')) then
  begin
    Exit;
  end;
  for mItem in FLists do
  begin
    if SameText(mItem.Name, Token(APosition).Text) then
    begin
      AList := mItem;
      Exit(True);
    end;
  end;
end;

/// <summary>Liste[Index] bzw. Liste.Items[Index] ab APosition; liefert die Position nach "]" und den
/// Indextext.</summary>
function TOwnedItemFreedScan.ElementAccess(APosition: Integer; out AAfter: Integer; out AIndex: string): Boolean;
var
  mOpen, mClose: Integer;
begin
  Result := False;
  mOpen := APosition + 1;
  if IsSym(mOpen, '.') and IsName(mOpen + 1, 'Items') then
  begin
    Inc(mOpen, 2);
  end;
  if not IsSym(mOpen, '[') then
  begin
    Exit;
  end;
  mClose := Closing(mOpen);
  if mClose < 0 then
  begin
    Exit;
  end;
  AIndex := Trim(TextBetween(mOpen + 1, mClose - 1));
  AAfter := mClose + 1;
  Result := True;
end;

/// <summary>Steht nach AExprLast (letztes Token von X) eine Freigabe ".Free", ".Destroy", ".DisposeOf"?</summary>
function TOwnedItemFreedScan.FreeAfter(AExprLast: Integer): Boolean;
begin
  Result := IsSym(AExprLast + 1, '.') and (IsName(AExprLast + 2, 'Free') or IsName(AExprLast + 2, 'Destroy') or
    IsName(AExprLast + 2, 'DisposeOf'));
end;

/// <summary>Liste.First; bzw. Liste.Last; ab der Liste bei APosition.</summary>
function TOwnedItemFreedScan.IsEndItem(APosition: Integer): Boolean;
begin
  Result := IsSym(APosition + 1, '.') and (IsName(APosition + 2, 'First') or IsName(APosition + 2, 'Last')) and
    IsSym(APosition + 3, ';');
end;

/// <summary>Liste[I]; Liste.Items[I]; Liste.First; Liste.Last; ab der Liste bei APosition.</summary>
function TOwnedItemFreedScan.IsElementRead(APosition: Integer): Boolean;
var
  mAfter: Integer;
  mIndex: string;
begin
  Result := (ElementAccess(APosition, mAfter, mIndex) and IsSym(mAfter, ';')) or IsEndItem(APosition);
end;

/// <summary>V := Liste[I]; V := Liste.Items[I]; V := Liste.First mit V bei APosition.</summary>
function TOwnedItemFreedScan.IsElementAssign(APosition: Integer; var AList: TOwningList): Boolean;
begin
  Result := IsSym(APosition + 1, ':=') and ListAt(APosition + 2, AList) and IsElementRead(APosition + 2);
end;

/// <summary>for V in bzw. for var V in mit V bei APosition.</summary>
function TOwnedItemFreedScan.IsForInHead(APosition: Integer): Boolean;
begin
  Result := (APosition > 1) and (Token(APosition - 1).IsKeyword('for') or (Token(APosition - 1).IsKeyword('var') and
    Token(APosition - 2).IsKeyword('for'))) and Token(APosition + 1).IsKeyword('in');
end;

/// <summary>"do" nach einer Liste bzw. ".Values" nach einem Dictionary bei APosition.</summary>
function TOwnedItemFreedScan.IsLoopSource(APosition: Integer; const AList: TOwningList): Boolean;
begin
  if AList.IsDictionary then
  begin
    Result := IsSym(APosition, '.') and IsName(APosition + 1, 'Values');
  end
  else
  begin
    Result := Token(APosition).IsKeyword('do');
  end;
end;

/// <summary>Steht die Freigabe bei AFreePosition in der for-in-Schleife, deren Variable bei APosition steht?</summary>
function TOwnedItemFreedScan.FreeInLoop(APosition, AFreePosition: Integer): Boolean;
var
  mNode: TSyntaxNode;
begin
  mNode := NodeAt(FContext.Tree.Root, Token(APosition).Offset);
  while (mNode <> nil) and (mNode.Kind <> TSyntaxKind.ForInStatement) do
  begin
    mNode := mNode.Parent;
  end;
  Result := (mNode <> nil) and (Token(AFreePosition).Offset < mNode.EndOffset);
end;

/// <summary>for V in Liste do / for V in Dictionary.Values do: nur, wenn die Freigabe in der Schleife steht.</summary>
function TOwnedItemFreedScan.IsLoopAlias(APosition, AFreePosition: Integer; var AList: TOwningList): Boolean;
begin
  Result := IsForInHead(APosition) and ListAt(APosition + 2, AList) and IsLoopSource(APosition + 3, AList) and
    FreeInLoop(APosition, AFreePosition);
end;

/// <summary>Elementvariablen der Routine: V := L[I], V := L.Items[I], L.First/Last, for V in L / L.Values. Es
/// zählt die letzte Zuweisung an V vor der Freigabe: V := TX.Create danach macht V wieder zu einem eigenen Objekt.
/// </summary>
function TOwnedItemFreedScan.AliasList(ABlock: TSyntaxNode; AFreePosition: Integer; const AName: string;
  out AList: TOwningList): Boolean;
var
  mPosition: Integer;
  mList: TOwningList;
begin
  Result := False;
  AList := Default(TOwningList);
  for mPosition := 0 to AFreePosition - 1 do
  begin
    if (Token(mPosition).Offset < ABlock.StartOffset) or not IsName(mPosition, AName) then
    begin
      Continue;
    end;
    // Eigene Variable: ListAt hat einen out-Parameter, ein gescheiterter Versuch leerte sonst die gefundene Liste.
    mList := Default(TOwningList);
    if IsElementAssign(mPosition, mList) or IsLoopAlias(mPosition, AFreePosition, mList) then
    begin
      Result := True;
      AList := mList;
    end
    else if IsSym(mPosition + 1, ':=') and not IsSym(mPosition - 1, '.') then
    begin
      Result := False;
    end;
  end;
end;

/// <summary>Anweisung (CallStatement) um APosition, wenn sie allein in ihren Zeilen in einem Block steht. Ist sie
/// der einzige Rumpf einer for-in-Schleife, die ganze Schleife.</summary>
function TOwnedItemFreedScan.OwnStatement(APosition: Integer; out ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
  mRest: string;
begin
  Result := False;
  mNode := NodeAt(FContext.Tree.Root, Token(APosition).Offset);
  while (mNode <> nil) and (mNode.Kind <> TSyntaxKind.CallStatement) do
  begin
    mNode := mNode.Parent;
  end;
  if (mNode = nil) or (mNode.Parent = nil) then
  begin
    Exit;
  end;
  if (mNode.Parent.Kind = TSyntaxKind.ForInStatement) and (mNode.Parent[mNode.Parent.ChildCount - 1] = mNode) then
  begin
    mNode := mNode.Parent;
  end;
  if (mNode.Parent = nil) or not (mNode.Parent.Kind in [TSyntaxKind.Block, TSyntaxKind.TryStatement,
    TSyntaxKind.FinallyBlock, TSyntaxKind.ExceptBlock, TSyntaxKind.RepeatStatement]) or
    (mNode.StartPos.Line > High(FLines)) or (mNode.EndPos.Line > High(FLines)) then
  begin
    Exit;
  end;
  mRest := Trim(Copy(FLines[mNode.EndPos.Line], mNode.EndPos.Character + 1, MaxInt));
  if (Trim(Copy(FLines[mNode.StartPos.Line], 1, mNode.StartPos.Character)) <> '') or
    ((mRest <> '') and (mRest <> ';')) then
  begin
    Exit;
  end;
  ANode := mNode;
  Result := True;
end;

function TOwnedItemFreedScan.RemoveFreeFix(APosition: Integer; out AFix: TRuleFix): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := OwnStatement(APosition, mNode);
  if Result then
  begin
    AFix := TRuleFix.Create(cTexts[TOwnershipText.RemoveFree].Text,
      [TTextEdit.Create(TTextRange.Create(mNode.StartPos.Line, 0, mNode.EndPos.Line + 1, 0), '')]);
  end;
end;

/// <summary>Liste[I].Free → Liste.Delete(I) bzw. Dictionary.Remove(Key).</summary>
function TOwnedItemFreedScan.DeleteFix(const AFree: TItemFree; out AFix: TRuleFix): Boolean;
var
  mNode: TSyntaxNode;
  mMethod, mPrefix: string;
begin
  Result := (AFree.IndexText <> '') and OwnStatement(AFree.First, mNode) and
    (mNode.Kind = TSyntaxKind.CallStatement);
  if not Result then
  begin
    Exit;
  end;
  mMethod := 'Delete';
  if AFree.List.IsDictionary then
  begin
    mMethod := 'Remove';
  end;
  // "Self.Liste[I].Free": Self. bleibt stehen.
  mPrefix := '';
  if IsSym(AFree.First - 1, '.') then
  begin
    mPrefix := 'Self.';
  end;
  AFix := TRuleFix.Create(cTexts[TOwnershipText.InsteadOfFree].Fmt([mMethod]),
    [TTextEdit.Create(TTextRange.Create(mNode.StartPos, mNode.EndPos),
    Format('%s%s.%s(%s)', [mPrefix, Token(AFree.First).Text, mMethod, AFree.IndexText]))]);
end;

/// <summary>FreeAndNil(Liste[I]) bzw. FreeAndNil(V) mit FreeAndNil bei APosition.</summary>
function TOwnedItemFreedScan.FreeAndNilAt(ABlock: TSyntaxNode; APosition: Integer; var AItem: TItemFree): Boolean;
var
  mStart, mAfter: Integer;
  mList: TOwningList;
  mIndex: string;
begin
  mStart := APosition + 2;
  if IsName(mStart, 'Self') and IsSym(mStart + 1, '.') then
  begin
    Inc(mStart, 2);
  end;
  Result := True;
  if ListAt(mStart, mList) and ElementAccess(mStart, mAfter, mIndex) and IsSym(mAfter, ')') then
  begin
    AItem.List := mList;
    AItem.First := mStart;
    AItem.Last := mAfter;
    AItem.IndexText := mIndex;
  end
  else if IsWord(mStart) and IsSym(mStart + 1, ')') and AliasList(ABlock, APosition, Token(mStart).Text, mList) then
  begin
    AItem.List := mList;
    AItem.First := APosition;
    AItem.Last := mStart + 1;
    AItem.Alias := Token(mStart).Text;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Liste[I].Free mit der Liste bei APosition.</summary>
function TOwnedItemFreedScan.IndexedFreeAt(APosition: Integer; var AItem: TItemFree): Boolean;
var
  mAfter: Integer;
  mList: TOwningList;
  mIndex: string;
begin
  Result := ListAt(APosition, mList) and ElementAccess(APosition, mAfter, mIndex) and FreeAfter(mAfter - 1);
  if Result then
  begin
    AItem.List := mList;
    AItem.First := APosition;
    AItem.Last := mAfter + 1;
    AItem.IndexText := mIndex;
  end;
end;

/// <summary>V.Free für eine Elementvariable V bei APosition.</summary>
function TOwnedItemFreedScan.AliasFreeAt(ABlock: TSyntaxNode; APosition: Integer; var AItem: TItemFree): Boolean;
var
  mList: TOwningList;
begin
  Result := IsWord(APosition) and not IsSym(APosition - 1, '.') and FreeAfter(APosition) and
    AliasList(ABlock, APosition, Token(APosition).Text, mList);
  if Result then
  begin
    AItem.List := mList;
    AItem.First := APosition;
    AItem.Last := APosition + 2;
    AItem.Alias := Token(APosition).Text;
  end;
end;

/// <summary>Freigabe eines Listenelements bei APosition?</summary>
function TOwnedItemFreedScan.FreeAt(ABlock: TSyntaxNode; APosition: Integer; out AItem: TItemFree): Boolean;
begin
  AItem := Default(TItemFree);
  if IsName(APosition, 'FreeAndNil') and IsSym(APosition + 1, '(') then
  begin
    Result := FreeAndNilAt(ABlock, APosition, AItem);
  end
  else
  begin
    Result := IndexedFreeAt(APosition, AItem) or AliasFreeAt(ABlock, APosition, AItem);
  end;
end;

/// <summary>Freigaben von Listenelementen im Block ABlock.</summary>
function TOwnedItemFreedScan.CollectFrees(ABlock: TSyntaxNode): TArray<TItemFree>;
var
  mPosition: Integer;
  mItem: TItemFree;
begin
  Result := nil;
  for mPosition := 0 to High(FCode) do
  begin
    if InBlock(ABlock, Token(mPosition).Offset) and FreeAt(ABlock, mPosition, mItem) then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

/// <summary>Extract, Entfernen (Delete, Remove …) oder Zuweisung an Liste[…] an der Liste bei APosition; das erste
/// Entfernen zählt.</summary>
procedure TOwnedItemFreedScan.NoteRemoval(APosition: Integer; var ARemoval: TItemRemoval);
var
  mAfter: Integer;
  mIndex: string;
begin
  if IsSym(APosition + 1, '.') and (IndexText(Token(APosition + 2).Text, cExtractMethods) >= 0) then
  begin
    ARemoval.Extracted := True;
  end
  else if ARemoval.Text <> '' then
  begin
    // Das erste Entfernen ist schon gemerkt.
  end
  else if IsSym(APosition + 1, '.') and (IndexText(Token(APosition + 2).Text, cRemoveMethods) >= 0) then
  begin
    ARemoval.Text := Token(APosition + 2).Text;
    ARemoval.Position := APosition + 2;
  end
  else if ElementAccess(APosition, mAfter, mIndex) and IsSym(mAfter, ':=') then
  begin
    ARemoval.Text := cTexts[TOwnershipText.AssignmentTo].Fmt([Token(APosition).Text]);
  end;
end;

/// <summary>Entfernen bzw. Extract derselben Liste im Block ABlock.</summary>
function TOwnedItemFreedScan.RemovalOf(ABlock: TSyntaxNode; const AItem: TItemFree): TItemRemoval;
var
  mPosition: Integer;
  mList: TOwningList;
begin
  Result := Default(TItemRemoval);
  Result.Position := -1;
  for mPosition := 0 to High(FCode) - 2 do
  begin
    if InBlock(ABlock, Token(mPosition).Offset) and ListAt(mPosition, mList) and
      SameText(mList.Name, AItem.List.Name) then
    begin
      NoteRemoval(mPosition, Result);
    end;
  end;
end;

/// <summary>Korrekturen bei Entfernen vor der Freigabe: Free entfernen, Extract statt Remove.</summary>
function TOwnedItemFreedScan.RemovalFixes(const AItem: TItemFree; const ARemoval: TItemRemoval): TArray<TRuleFix>;
var
  mFix: TRuleFix;
begin
  Result := nil;
  if RemoveFreeFix(AItem.First, mFix) then
  begin
    Result := Result + [mFix];
  end;
  // Remove(V) vor V.Free: Extract nimmt das Element heraus, ohne es freizugeben.
  if (ARemoval.Position >= 0) and SameText(Token(ARemoval.Position).Text, 'Remove') and (AItem.Alias <> '') then
  begin
    mFix := ExtractFix(Token(ARemoval.Position), AItem.List.IsDictionary);
    mFix.Alternative := Result <> nil;
    Result := Result + [mFix];
  end;
end;

/// <summary>Korrekturen, wenn erst die Liste das Element freigibt: Delete bzw. Remove statt Free, Free
/// entfernen.</summary>
function TOwnedItemFreedScan.ListFreeFixes(const AItem: TItemFree): TArray<TRuleFix>;
var
  mFix: TRuleFix;
begin
  Result := nil;
  if DeleteFix(AItem, mFix) then
  begin
    Result := Result + [mFix];
  end
  else if (AItem.Alias <> '') and RemoveFreeFix(AItem.First, mFix) then
  begin
    Result := Result + [mFix];
  end;
end;

procedure TOwnedItemFreedScan.ReportFree(ABlock: TSyntaxNode; const AItem: TItemFree);
var
  mRemoval: TItemRemoval;
  mMessage, mOwns: string;
  mFixes: TArray<TRuleFix>;
begin
  mRemoval := RemovalOf(ABlock, AItem);
  if mRemoval.Extracted then
  begin
    Exit;
  end;
  mOwns := cTexts[TOwnershipText.OwnsElements].Text;
  if AItem.List.IsDictionary then
  begin
    mOwns := cTexts[TOwnershipText.OwnsValues].Text;
  end;
  if mRemoval.Text <> '' then
  begin
    mMessage := cTexts[TOwnershipText.DoubleFree].Fmt([AItem.List.Name, mOwns,
      mRemoval.Text]);
    mFixes := RemovalFixes(AItem, mRemoval);
  end
  else
  begin
    mMessage := cTexts[TOwnershipText.DoubleFreeList].Fmt([AItem.List.Name, mOwns]);
    mFixes := ListFreeFixes(AItem);
  end;
  FReport.Add(TTextRange.Create(Token(AItem.First).StartPos, Token(AItem.Last).EndPos), mMessage, mFixes);
end;

procedure TOwnedItemFreedScan.CheckRoutine(ARoutine: TSyntaxNode);
var
  mBlock: TSyntaxNode;
  mItem: TItemFree;
begin
  mBlock := ARoutine.FindChild(TSyntaxKind.Block);
  if mBlock <> nil then
  begin
    for mItem in CollectFrees(mBlock) do
    begin
      ReportFree(mBlock, mItem);
    end;
  end;
end;

procedure TOwnedItemFreedScan.Visit(ANode: TSyntaxNode);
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
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        CheckRoutine(mNode);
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

procedure TOwnedItemFreedScan.Run;
begin
  CollectLists;
  if FLists <> nil then
  begin
    Visit(FContext.Tree.Root);
  end;
end;

{ TOwnedItemFreedRule }
function TOwnedItemFreedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cOwnedItemFreedRuleId, TRuleSeverity.Error,
    cTexts[TOwnershipText.OwnedFreedTitle].Text);
end;

procedure TOwnedItemFreedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TOwnedItemFreedScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or
    (not ContainsText(AContext.Text, 'TObjectList') and not ContainsText(AContext.Text, 'TObjectDictionary')) then
  begin
    Exit;
  end;
  mScan := TOwnedItemFreedScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TOwnedItemFreedRule.CreatesOwning(const ATypeName, AArguments: string;
  out AIsDictionary: Boolean): Boolean;
begin
  AIsDictionary := ContainsText(ATypeName, 'TObjectDictionary');
  if AIsDictionary then
  begin
    Result := ContainsText(AArguments, 'doOwnsValues');
  end
  else
  begin
    Result := not TRegEx.IsMatch(AArguments, '\bFalse\b', [roIgnoreCase]);
  end;
end;

end.
