unit Atlas.Common.Pascal.EnumTables.Shared;

// Gemeinsames von Atlas.Common.Pascal.EnumTables und Atlas.Common.Pascal.EnumTables.Repair (#667): die auf
// oberster Ebene deklarierten Namen, gegen die neue Tabellen und resourcestrings geprüft werden.

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

/// <summary>Auf oberster Ebene der Datei deklarierte Namen.</summary>
function DeclaredNames(ATree: TSyntaxTree): TArray<string>;

implementation

function DeclaredNames(ATree: TSyntaxTree): TArray<string>;
var
  mNames: TArray<string>;
begin
  mNames := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl] then
      begin
        mNames := mNames + [ANode.Name];
      end;
      Result := not (ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.TypeDecl]);
    end);
  Result := mNames;
end;

end.
