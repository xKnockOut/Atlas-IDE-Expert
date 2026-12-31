/// <summary>Namen für „Klasse in eigene Unit verschieben“: welche Bezeichner der verschobene Code braucht und welche
/// Namen es schon gibt.</summary>
/// <remarks>
/// Namen für „Klasse in eigene Unit verschieben“ (#103 Teil B): welche Bezeichner der verschobene Code braucht und
/// welche Namen die Ursprungs-Unit und die Klasse selbst deklarieren.</remarks>
unit Editing.Internals.MoveClass.Needs;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree;

/// <summary>Namen der Deklarationen auf oberster Ebene mit Offset (Typen, Aufzählungswerte, Konstanten,
/// Variablen, Routinen; ohne Methodenrümpfe).</summary>
procedure CollectTopLevel(ASection: TSyntaxNode; ANames: TDictionary<string, Integer>);

/// <summary>Namen, die ohne uses bekannt sind: Mitglieder und Typparameter der Klasse, Parameter, Variablen
/// und Konstanten der Methoden samt Result und Self.</summary>
procedure CollectOwnNames(ANode: TSyntaxNode; ANames: TDictionary<string, Boolean>);

/// <summary>Name eines Attributs: [Weak] bzw. [Fixture('x')].</summary>
function IsAttributeName(ANode: TSyntaxNode): Boolean;

type
  TNeed = record
    Names: TArray<string>;
    Node: TSyntaxNode;
  end;

/// <summary>Bezeichner, die der Code unter ANodes braucht, in der Reihenfolge ihres Vorkommens.</summary>
function NeedsOf(const ANodes: TArray<TSyntaxNode>): TArray<TNeed>;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Text.Names;

procedure AddName(ANames: TDictionary<string, Integer>; const AName: string; AOffset: Integer);
begin
  if not ANames.ContainsKey(LowerCase(Trim(AName))) then
  begin
    ANames.Add(LowerCase(Trim(AName)), AOffset);
  end;
end;

/// <summary>Werte eines Aufzählungstyps; andere Typen haben keine.</summary>
procedure AddEnumValues(ANames: TDictionary<string, Integer>; ADecl: TSyntaxNode);
var
  mTypeNode: TSyntaxNode;
  mItem: Integer;
begin
  mTypeNode := TSyntaxNodes.FirstChildExcept(ADecl, [TSyntaxKind.GenericParams]);
  if (mTypeNode = nil) or (mTypeNode.Kind <> TSyntaxKind.EnumType) then
  begin
    Exit;
  end;
  for mItem := 0 to mTypeNode.ChildCount - 1 do
  begin
    if mTypeNode[mItem].Kind = TSyntaxKind.Identifier then
    begin
      AddName(ANames, mTypeNode[mItem].Name, mTypeNode[mItem].StartOffset);
    end;
  end;
end;

/// <summary>Namen eines type-, const- oder var-Abschnitts.</summary>
procedure AddDeclarations(ANames: TDictionary<string, Integer>; ASection: TSyntaxNode);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mName: string;
begin
  for mIndex := 0 to ASection.ChildCount - 1 do
  begin
    mChild := ASection[mIndex];
    if not (mChild.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl]) then
    begin
      Continue;
    end;
    for mName in mChild.Name.Split([',']) do
    begin
      AddName(ANames, mName, mChild.StartOffset);
    end;
    if mChild.Kind = TSyntaxKind.TypeDecl then
    begin
      AddEnumValues(ANames, mChild);
    end;
  end;
end;

procedure CollectTopLevel(ASection: TSyntaxNode; ANames: TDictionary<string, Integer>);
var
  mIndex: Integer;
  mNode: TSyntaxNode;
begin
  for mIndex := 0 to ASection.ChildCount - 1 do
  begin
    mNode := ASection[mIndex];
    case mNode.Kind of
      TSyntaxKind.TypeSection, TSyntaxKind.ConstSection, TSyntaxKind.VarSection:
        AddDeclarations(ANames, mNode);
      TSyntaxKind.RoutineDecl:
        if Pos('.', mNode.Name) = 0 then
        begin
          AddName(ANames, mNode.Name, mNode.StartOffset);
        end;
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
end;

procedure CollectOwnNames(ANode: TSyntaxNode; ANames: TDictionary<string, Boolean>);
var
  mNames: TDictionary<string, Boolean>;
begin
  mNames := ANames;
  // Walk statt Rekursion. Laufvariablen „for var I“ stehen als InlineVar im for.
  ANode.Walk(
    function(AChild: TSyntaxNode): Boolean
    var
      Index: Integer;
      Name: string;
    begin
      case AChild.Kind of
        TSyntaxKind.Field, TSyntaxKind.PropertyDecl, TSyntaxKind.RoutineHeader, TSyntaxKind.TypeDecl,
        TSyntaxKind.VarDecl, TSyntaxKind.ConstDecl, TSyntaxKind.Parameter, TSyntaxKind.InlineVar,
        TSyntaxKind.InlineConst, TSyntaxKind.RoutineDecl:
          for Name in AChild.Name.Split([',']) do
          begin
            if (Trim(Name) <> '') and (Pos('.', Name) = 0) then
            begin
              mNames.AddOrSetValue(LowerCase(Trim(Name)), True);
            end;
          end;
        TSyntaxKind.GenericParams:
          for Index := 0 to AChild.ChildCount - 1 do
          begin
            mNames.AddOrSetValue(LowerCase(AChild[Index].Name), True);
          end;
      else
        // Übrige Werte bewusst ohne Wirkung.
      end;
      Result := True;
    end);
end;

function IsAttributeName(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  Result := (ANode.Kind = TSyntaxKind.Identifier) and (mParent <> nil) and
    ((mParent.Kind = TSyntaxKind.Attribute) or ((mParent.Kind = TSyntaxKind.Call) and (mParent[0] = ANode) and
    (mParent.Parent <> nil) and (mParent.Parent.Kind = TSyntaxKind.Attribute)));
end;

procedure CollectNeeds(ANode: TSyntaxNode; var ANeeds: TArray<TNeed>);
var
  mNeeds: TList<TNeed>;
begin
  // Walk statt Rekursion.
  mNeeds := TList<TNeed>.Create;
  try
    ANode.Walk(
      function(AChild: TSyntaxNode): Boolean
      var
        Need: TNeed;
      begin
        Need.Node := AChild;
        Need.Names := nil;
        case AChild.Kind of
          TSyntaxKind.Identifier:
            if (AChild.Parent = nil) or (AChild.Parent.Kind <> TSyntaxKind.GenericParams) then
            begin
              Need.Names := [TTextNames.WithoutAmpersand(AChild.Name)];
            end;
          TSyntaxKind.TypeReference:
            if AChild.Name <> '' then
            begin
              Need.Names := AChild.Name.Split(['.']);
            end;
        else
          // Übrige Werte bewusst ohne Wirkung.
        end;
        if Need.Names <> nil then
        begin
          mNeeds.Add(Need);
        end;
        Result := True;
      end);
    ANeeds := ANeeds + mNeeds.ToArray;
  finally
    mNeeds.Free;
  end;
end;

function NeedsOf(const ANodes: TArray<TSyntaxNode>): TArray<TNeed>;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  for mNode in ANodes do
  begin
    CollectNeeds(mNode, Result);
  end;
end;

end.
