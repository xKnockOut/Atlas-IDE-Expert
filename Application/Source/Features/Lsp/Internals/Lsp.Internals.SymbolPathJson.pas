/// <summary>Weg zwischen zwei Symbolen als JSON für das Plugin (Anfrage atlas/symbolPath, #1117).</summary>
/// <remarks>Gesucht wird in Atlas.Common.Architecture.SymbolPath.Search.</remarks>
unit Lsp.Internals.SymbolPathJson;

interface

uses
  System.JSON,
  Atlas.Common.Architecture.SymbolPath.Search;

type
  /// <summary>Ergebnis einer Wegsuche als JSON.</summary>
  TSymbolPathJson = class
  public
    /// <summary>Antwort als JSON für das Plugin (Zeilen und Spalten ab 0); der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AResult: TSymbolPathResult): TJSONObject; static;
  end;

implementation

function NodeJson(const ANode: TSymbolPathNode): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('caption', ANode.Caption);
  Result.AddPair('isUnit', TJSONBool.Create(ANode.IsUnit));
  Result.AddPair('unit', ANode.UnitName);
  if not ANode.IsUnit then
  begin
    Result.AddPair('name', ANode.Symbol.Name);
    Result.AddPair('container', ANode.Symbol.Container);
    Result.AddPair('kind', TJSONNumber.Create(Ord(ANode.Symbol.Kind)));
  end;
  Result.AddPair('file', ANode.FileName);
  Result.AddPair('line', TJSONNumber.Create(ANode.Position.Line));
  Result.AddPair('character', TJSONNumber.Create(ANode.Position.Character));
  Result.AddPair('library', TJSONBool.Create(ANode.Library_));
end;

function StepJson(const AStep: TSymbolPathStep; const AFrom: TSymbolPathNode): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', TSymbolPathSearch.EdgeName(AStep.Kind));
  Result.AddPair('caption', TSymbolPathSearch.StepCaption(AStep, AFrom));
  Result.AddPair('inferred', TJSONBool.Create(AStep.Inferred));
  Result.AddPair('reverse', TJSONBool.Create(AStep.Reverse));
  Result.AddPair('implementation', TJSONBool.Create(AStep.Implementation_));
  Result.AddPair('file', AStep.FileName);
  Result.AddPair('line', TJSONNumber.Create(AStep.Position.Line));
  Result.AddPair('character', TJSONNumber.Create(AStep.Position.Character));
end;

function RouteJson(const ARoute: TSymbolPathRoute): TJSONObject;
var
  mNodes, mSteps: TJSONArray;
  mNode: TSymbolPathNode;
  mIndex: Integer;
begin
  Result := TJSONObject.Create;
  mNodes := TJSONArray.Create;
  Result.AddPair('nodes', mNodes);
  for mNode in ARoute.Nodes do
  begin
    mNodes.AddElement(NodeJson(mNode));
  end;
  mSteps := TJSONArray.Create;
  Result.AddPair('steps', mSteps);
  for mIndex := 0 to High(ARoute.Steps) do
  begin
    mSteps.AddElement(StepJson(ARoute.Steps[mIndex], ARoute.Nodes[mIndex]));
  end;
end;

/// <summary>Kopfwerte der Antwort: Status, Angaben, Zähler und Gründe.</summary>
procedure AddResultPairs(AObject: TJSONObject; const AResult: TSymbolPathResult);
const
  cStatusNames: array[TSymbolPathStatus] of string = ('found', 'noPath', 'aborted', 'ambiguous', 'notFound');
begin
  AObject.AddPair('status', cStatusNames[AResult.Status]);
  AObject.AddPair('from', AResult.From);
  AObject.AddPair('to', AResult.To_);
  AObject.AddPair('maxSteps', TJSONNumber.Create(AResult.MaxSteps));
  AObject.AddPair('searchedSteps', TJSONNumber.Create(AResult.SearchedSteps));
  AObject.AddPair('visited', TJSONNumber.Create(AResult.Visited));
  AObject.AddPair('elapsedMs', TJSONNumber.Create(AResult.ElapsedMs));
  AObject.AddPair('routeCount', TJSONNumber.Create(AResult.RouteCount));
  AObject.AddPair('moreRoutes', TJSONBool.Create(AResult.MoreRoutes));
  AObject.AddPair('callsIncomplete', TJSONBool.Create(AResult.CallsIncomplete));
  AObject.AddPair('restricted', TJSONBool.Create(AResult.Restricted));
  if AResult.AbortReason <> '' then
  begin
    AObject.AddPair('abortReason', AResult.AbortReason);
  end;
  if AResult.Subject <> '' then
  begin
    AObject.AddPair('subject', AResult.Subject);
  end;
  if AResult.Status = TSymbolPathStatus.Found then
  begin
    AObject.AddPair('target', NodeJson(AResult.Target));
  end;
end;

{ TSymbolPathJson }

class function TSymbolPathJson.ToJson(const AResult: TSymbolPathResult): TJSONObject;
var
  mRoutes, mCandidates: TJSONArray;
  mRoute: TSymbolPathRoute;
  mNode: TSymbolPathNode;
begin
  Result := TJSONObject.Create;
  AddResultPairs(Result, AResult);
  mCandidates := TJSONArray.Create;
  Result.AddPair('candidates', mCandidates);
  for mNode in AResult.Candidates do
  begin
    mCandidates.AddElement(NodeJson(mNode));
  end;
  mRoutes := TJSONArray.Create;
  Result.AddPair('routes', mRoutes);
  for mRoute in AResult.Routes do
  begin
    mRoutes.AddElement(RouteJson(mRoute));
  end;
end;

end.
