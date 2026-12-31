/// <summary>Bausteine der Besitzregeln für frisch erzeugte Objekte in Sammlungen.</summary>
/// <remarks>
/// Gemeinsame Bausteine der Besitzregeln für frisch erzeugte Objekte in Sammlungen (stringlist-objects-leak,
/// container-items-not-freed): Erzeugung T.Create(…) ohne Owner direkt oder über eine lokale Variable, die sonst nur
/// gelesen wird, sowie die Fragen „wird weitergegeben“ und „gibt die Routine etwas frei“.
/// </remarks>
unit Rules.Internals.Builtin.Ownership.CreatedObjects;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Ancestry;

type
  /// <summary>Erkennt neu erzeugte Objekte im Syntaxbaum einer Unit.</summary>
  TCreatedObjects = class
  private
    FText: string;
    FAncestry: TAncestry;
    /// <summary>Erste Erzeugung der Variablen AName in AFound; False, wenn sie außer V.Name und im Argument von AAdd
    /// vorkommt.</summary>
    function ScanLocal(ARoutine: TSyntaxNode; const AName: string; AAdd: TSyntaxNode; out AFound: string): Boolean;
    /// <summary>Wertet ein Vorkommen ANode der lokalen Variablen aus: Erzeugung, V.Name oder Argument von AAdd ergibt
    /// True.</summary>
    function ConsiderLocalUse(ANode, AAdd: TSyntaxNode; var AFound: string): Boolean;
    /// <summary>Klasse der lokalen Variablen AName, wenn die Routine sie aus T.Create erzeugt und nur liest oder an
    /// AAdd gibt.</summary>
    function LocalCreatedClass(ARoutine: TSyntaxNode; const AName: string; AAdd: TSyntaxNode): string;
  public
    /// <summary>AText ist der Quelltext der Unit, AAncestry (nicht besessen) liefert die Klassenketten.</summary>
    constructor Create(const AText: string; AAncestry: TAncestry);
    /// <summary>X.Create mit einem Typnamen X (auch mit Unit-Präfix).</summary>
    class function IsCreateAccess(AAccess: TSyntaxNode): Boolean; static;
    /// <summary>Der Knoten ANode als Argument (FreeObjects(Liste)), auf der rechten Seite einer Zuweisung oder mit
    /// @.</summary>
    class function IsPassedOn(ANode: TSyntaxNode): Boolean; static;
    /// <summary>Ist AName im var-Abschnitt von ARoutine deklariert?</summary>
    class function IsLocalVariable(ARoutine: TSyntaxNode; const AName: string): Boolean; static;
    /// <summary>Kommt unter ANode ein Free, FreeAndNil, DisposeOf oder Destroy vor?</summary>
    class function ContainsFree(ANode: TSyntaxNode): Boolean; static;
    /// <summary>Erzeugtes Objekt T.Create(…) ohne Owner: Name der Klasse, sonst ''.</summary>
    function CreatedClass(ANode: TSyntaxNode): string;
    /// <summary>Klasse des an AAdd übergebenen Objekts AArgument: direkt T.Create(…) oder eine lokale Variable
    /// daraus; sonst ''.</summary>
    function ClassOfArgument(AAdd, AArgument: TSyntaxNode): string;
    /// <summary>Quelltext des Knotens ANode.</summary>
    function TextOf(ANode: TSyntaxNode): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.SyntaxNodes,
  Rules.Internals.Builtin.Ownership,
  Rules.Internals.Builtin.Ownership.CreateWithoutAssignment;

const
  cFreeWords: array[0..3] of string = ('Free', 'FreeAndNil', 'DisposeOf', 'Destroy');

{ TCreatedObjects }

constructor TCreatedObjects.Create(const AText: string; AAncestry: TAncestry);
begin
  inherited Create;
  FText := AText;
  FAncestry := AAncestry;
end;

class function TCreatedObjects.IsCreateAccess(AAccess: TSyntaxNode): Boolean;
begin
  Result := (AAccess.Kind = TSyntaxKind.MemberAccess) and SameText(AAccess.Name, 'Create') and
    (AAccess.ChildCount = 1) and (AAccess[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]);
end;

class function TCreatedObjects.IsPassedOn(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  if mParent = nil then
  begin
    Exit(False);
  end;
  case mParent.Kind of
    TSyntaxKind.Call:
      Result := (mParent[0] <> ANode) and not MatchText(mParent.Name, ['FreeAndNil', 'Assigned']);
    TSyntaxKind.AssignStatement:
      Result := mParent[0] <> ANode;
    TSyntaxKind.AddressOf:
      Result := True;
  else
    Result := False;
  end;
end;

class function TCreatedObjects.IsLocalVariable(ARoutine: TSyntaxNode; const AName: string): Boolean;
var
  mIndex, mInner: Integer;
  mName: string;
begin
  for mIndex := 0 to ARoutine.ChildCount - 1 do
  begin
    if ARoutine[mIndex].Kind <> TSyntaxKind.VarSection then
    begin
      Continue;
    end;
    for mInner := 0 to ARoutine[mIndex].ChildCount - 1 do
    begin
      for mName in ARoutine[mIndex][mInner].Name.Split([',']) do
      begin
        if SameText(Trim(mName), AName) then
        begin
          Exit(True);
        end;
      end;
    end;
  end;
  Result := False;
end;

class function TCreatedObjects.ContainsFree(ANode: TSyntaxNode): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.Call]) and
        MatchText(mNode.Name, cFreeWords) then
      begin
        Exit(True);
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

function TCreatedObjects.TextOf(ANode: TSyntaxNode): string;
begin
  Result := TRoutineBody.TextOf(FText, ANode);
end;

function TCreatedObjects.CreatedClass(ANode: TSyntaxNode): string;
var
  mAccess: TSyntaxNode;
  mName, mFirst: string;
begin
  Result := '';
  mAccess := ANode;
  mFirst := '';
  if (mAccess.Kind = TSyntaxKind.Call) and (mAccess.ChildCount > 0) then
  begin
    if mAccess.ChildCount > 1 then
    begin
      mFirst := TextOf(mAccess[1]);
    end;
    mAccess := mAccess[0];
  end;
  if not IsCreateAccess(mAccess) then
  begin
    Exit;
  end;
  mName := mAccess[0].Name;
  // Komponenten mit Owner gibt der Owner frei (wie create-without-assignment).
  if (mFirst <> '') and not SameText(mFirst, 'nil') and (MatchText(mFirst, ['Self', 'Owner', 'AOwner',
    'Application']) or FAncestry.DescendsFrom(mName, 'TComponent')) then
  begin
    Exit;
  end;
  if TCreateWithoutAssignmentRule.LooksLikeType(mName) then
  begin
    Result := mName;
  end;
end;

// Lokale Variable AName, in der Routine aus T.Create(…) erzeugt und sonst nur gelesen (V.Name) oder an AAdd
// übergeben: Name der Klasse, sonst ''.
function TCreatedObjects.LocalCreatedClass(ARoutine: TSyntaxNode; const AName: string; AAdd: TSyntaxNode): string;
var
  mFound: string;
begin
  Result := '';
  if IsLocalVariable(ARoutine, AName) and ScanLocal(ARoutine, AName, AAdd, mFound) then
  begin
    Result := mFound;
  end;
end;

// Erste Erzeugung der Variablen AName in AFound; False, wenn sie außer V.Name und dem Argument von AAdd anders
// vorkommt (weitergegeben oder freigegeben).
function TCreatedObjects.ScanLocal(ARoutine: TSyntaxNode; const AName: string; AAdd: TSyntaxNode;
  out AFound: string): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht), Reihenfolge wie die frühere Rekursion (die erste Erzeugung
  // zählt).
  Result := True;
  AFound := '';
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoutine);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.Identifier) and SameText(mNode.Name, AName) and (mNode.Parent <> nil) then
      begin
        Result := Result and ConsiderLocalUse(mNode, AAdd, AFound);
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

// Ein Vorkommen ANode der lokalen Variablen: Erzeugung (merkt die Klasse) oder V.Name bzw. das Argument von AAdd
// (True); sonst False.
function TCreatedObjects.ConsiderLocalUse(ANode, AAdd: TSyntaxNode; var AFound: string): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  Result := True;
  if (mParent.Kind = TSyntaxKind.AssignStatement) and (mParent[0] = ANode) and (mParent.ChildCount = 2) and
    (CreatedClass(mParent[1]) <> '') then
  begin
    if AFound = '' then
    begin
      AFound := CreatedClass(mParent[1]);
    end;
  end
  // V.Name liest nur; alles andere außer dem Argument von AAdd gibt V weiter oder frei.
  else if not ((mParent.Kind = TSyntaxKind.MemberAccess) and (mParent[0] = ANode) and
    not MatchText(mParent.Name, cFreeWords)) and (mParent <> AAdd) then
  begin
    Result := False;
  end;
end;

function TCreatedObjects.ClassOfArgument(AAdd, AArgument: TSyntaxNode): string;
var
  mRoutine: TSyntaxNode;
begin
  Result := CreatedClass(AArgument);
  if (Result = '') and (AArgument.Kind = TSyntaxKind.Identifier) then
  begin
    mRoutine := TSyntaxNodes.Enclosing(AAdd, [TSyntaxKind.RoutineDecl]);
    if mRoutine <> nil then
    begin
      Result := LocalCreatedClass(mRoutine, AArgument.Name, AAdd);
    end;
  end;
end;

end.
