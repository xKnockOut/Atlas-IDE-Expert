/// <summary>Ordnet die Glieder einer and-Kette einer Code-Abfrage nach Kosten, ohne das Ergebnis zu ändern.</summary>
/// <remarks>
/// Reihenfolge der Bedingungen einer Code-Abfrage (Query.Engine): In einer and-Kette laufen billige Glieder zuerst
/// (Felder aus dem Index vor Metriken, Metriken vor Aufrufen); das Ergebnis bleibt gleich.</remarks>
unit Atlas.Common.Query.Engine.Plan;

interface

uses
  Atlas.Common.Query.Language;

type
  TQueryPlan = class abstract
  public
    /// <summary>Ordnet die Glieder jeder and-Kette unter ANode nach Kosten, bei Gleichstand in der geschriebenen
    /// Reihenfolge.</summary>
    class procedure OrderByCost(ANode: TQueryNode); static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Query.Catalog;

function FieldCost(const AField: string): Integer;
begin
  case IndexText(AField, ['callers', 'callees', 'tested', 'findings', 'complexity', 'cognitive', 'nesting', 'locals',
    'exits', 'lines', 'usedBy', 'components']) of
    0..3:
      Result := 4;
    4..11:
      Result := 2;
  else
    Result := 1;
  end;
end;

function NodeCost(ANode: TQueryNode): Integer;
var
  mItem: TQueryNode;
begin
  Result := 1;
  if ANode is TQueryLogicNode then
  begin
    for mItem in TQueryLogicNode(ANode).Items do
    begin
      Result := Max(Result, NodeCost(mItem));
    end;
  end
  else if ANode is TQueryNotNode then
  begin
    Result := NodeCost(TQueryNotNode(ANode).Inner);
  end
  else if ANode is TQueryCompareNode then
  begin
    Result := FieldCost(TQueryCompareNode(ANode).Field.Name);
  end
  else if ANode is TQueryPredicateNode then
  begin
    case TQueryPredicateNode(ANode).Kind of
      TQueryPredicateKind.Calls:
        Result := 4;
      TQueryPredicateKind.Uses_:
        Result := 1;
    else
      Result := 2;
    end;
  end;
end;

{ TQueryPlan }

class procedure TQueryPlan.OrderByCost(ANode: TQueryNode);
var
  mItems: TArray<TQueryNode>;
  mCosts: TArray<Integer>;
  mIndex, mInner, mCost: Integer;
  mNode: TQueryNode;
  mList: TObjectList<TQueryNode>;
begin
  if ANode is TQueryNotNode then
  begin
    OrderByCost(TQueryNotNode(ANode).Inner);
  end;
  if not (ANode is TQueryLogicNode) then
  begin
    Exit;
  end;
  mList := TQueryLogicNode(ANode).Items;
  for mNode in mList do
  begin
    OrderByCost(mNode);
  end;
  if TQueryLogicNode(ANode).Logic <> TQueryLogic.And_ then
  begin
    Exit;
  end;
  mItems := mList.ToArray;
  SetLength(mCosts, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    mCosts[mIndex] := NodeCost(mItems[mIndex]);
  end;
  // Einfügen ist stabil.
  for mIndex := 1 to High(mItems) do
  begin
    mNode := mItems[mIndex];
    mCost := mCosts[mIndex];
    mInner := mIndex - 1;
    while (mInner >= 0) and (mCosts[mInner] > mCost) do
    begin
      mItems[mInner + 1] := mItems[mInner];
      mCosts[mInner + 1] := mCosts[mInner];
      Dec(mInner);
    end;
    mItems[mInner + 1] := mNode;
    mCosts[mInner + 1] := mCost;
  end;
  mList.OwnsObjects := False;
  try
    mList.Clear;
    for mNode in mItems do
    begin
      mList.Add(mNode);
    end;
  finally
    mList.OwnsObjects := True;
  end;
end;
end.
