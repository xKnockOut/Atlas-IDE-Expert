/// <summary>Suchen in der Routine um einen Knoten, etwa nach einer vorherigen Prüfung desselben Ausdrucks.</summary>
/// <remarks>
/// Suchen in der Routine um einen Knoten, die mehrere Regeln brauchen (nil-result-dereferenced #3397,
/// variant-null-to-scalar #3398): Steht vorher in der Routine eine Prüfung, die der Aufrufer als Prädikat beschreibt?
/// Fängt ein try mit except die Ausnahme ab?
/// </remarks>
unit Rules.Internals.Builtin.RoutineScans;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Entscheidet für einen Knoten, ob er die gesuchte Prüfung ist.</summary>
  TRoutineNodeTest = reference to function(ANode: TSyntaxNode): Boolean;

  TRoutineScans = class
  public
    /// <summary>Gibt es in der Routine (bzw. Unit) um ANode vor dessen Beginn einen Knoten, für den ATest zutrifft?
    /// </summary>
    class function AnyBefore(ANode: TSyntaxNode; const ARoot: TSyntaxNode; const ATest: TRoutineNodeTest): Boolean;
      static;
    /// <summary>Die Routine bzw. anonyme Methode um ANode; nil außerhalb.</summary>
    class function RoutineOf(ANode: TSyntaxNode): TSyntaxNode; static;
    /// <summary>Steht ANode in einem try, dessen except die Ausnahme abfängt (nicht im except- oder finally-Teil)?
    /// </summary>
    class function InCatchingTry(ANode: TSyntaxNode): Boolean; static;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxNodes;

class function TRoutineScans.AnyBefore(ANode: TSyntaxNode; const ARoot: TSyntaxNode;
  const ATest: TRoutineNodeTest): Boolean;
var
  mRoot: TSyntaxNode;
  mLimit: Integer;
begin
  mRoot := TSyntaxNodes.Enclosing(ANode, [TSyntaxKind.RoutineDecl]);
  if mRoot = nil then
  begin
    mRoot := ARoot;
  end;
  mLimit := ANode.StartOffset;
  Result := mRoot.Search(
    function(AChild: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if AChild.StartOffset >= mLimit then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      if ATest(AChild) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

class function TRoutineScans.RoutineOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := TSyntaxNodes.Enclosing(ANode, [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
end;

class function TRoutineScans.InCatchingTry(ANode: TSyntaxNode): Boolean;
var
  mChild, mParent: TSyntaxNode;
begin
  Result := False;
  mChild := ANode;
  mParent := ANode.Parent;
  while (mParent <> nil) and not (mParent.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]) do
  begin
    if (mParent.Kind = TSyntaxKind.TryStatement) and not (mChild.Kind in [TSyntaxKind.ExceptBlock,
      TSyntaxKind.FinallyBlock]) and (mParent.FindChild(TSyntaxKind.ExceptBlock) <> nil) then
    begin
      Exit(True);
    end;
    mChild := mParent;
    mParent := mParent.Parent;
  end;
end;

end.
