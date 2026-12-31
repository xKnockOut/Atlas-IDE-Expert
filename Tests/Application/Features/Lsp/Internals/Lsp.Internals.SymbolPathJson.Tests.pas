unit Lsp.Internals.SymbolPathJson.Tests;

// Weg zwischen Symbolen als JSON für das Plugin (#1117).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSymbolPathJsonTests = class
  public
    [Test]
    procedure CarriesRouteAndTarget;
    [Test]
    procedure AmbiguousCarriesCandidates;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Architecture.SymbolPath.Search,
  Lsp.Internals.SymbolPathJson;

function UnitNode(const AName, AFileName: string): TSymbolPathNode;
begin
  Result := Default(TSymbolPathNode);
  Result.IsUnit := True;
  Result.UnitName := AName;
  Result.FileName := AFileName;
end;

function Step(AKind: TSymbolPathEdgeKind; const AFileName: string; ALine: Integer;
  AInferred: Boolean): TSymbolPathStep;
begin
  Result := Default(TSymbolPathStep);
  Result.Kind := AKind;
  Result.Reverse := AInferred;
  Result.Inferred := AInferred;
  Result.FileName := AFileName;
  Result.Position.Line := ALine;
end;

/// <summary>Ergebnis mit einem Weg aus zwei Schritten: Methode ruft Interface-Methode, deren Umsetzung im Ziel
/// liegt.</summary>
function Sample: TSymbolPathResult;
var
  mRoute: TSymbolPathRoute;
begin
  Result := Default(TSymbolPathResult);
  Result.Status := TSymbolPathStatus.Found;
  Result.From := 'uForm';
  Result.To_ := 'uRepo';
  mRoute := Default(TSymbolPathRoute);
  mRoute.Nodes := [UnitNode('uForm', 'C:\P\uForm.pas'), UnitNode('uDienst', 'C:\P\uDienst.pas'),
    UnitNode('uRepo', 'D:\Lib\uRepo.pas')];
  mRoute.Steps := [Step(TSymbolPathEdgeKind.Calls, 'C:\P\uForm.pas', 12, False),
    Step(TSymbolPathEdgeKind.Implements, 'D:\Lib\uRepo.pas', 6, True)];
  Result.Routes := [mRoute];
  Result.RouteCount := 1;
  Result.Visited := 7;
  Result.Target := UnitNode('uRepo', 'D:\Lib\uRepo.pas');
end;

procedure TSymbolPathJsonTests.CarriesRouteAndTarget;
var
  mJson, mRoute, mStep: TJSONObject;
begin
  mJson := TSymbolPathJson.ToJson(Sample);
  try
    Assert.AreEqual('found', mJson.GetValue<string>('status'));
    Assert.AreEqual(7, mJson.GetValue<Integer>('visited'));
    mRoute := mJson.GetValue<TJSONArray>('routes').Items[0] as TJSONObject;
    Assert.AreEqual(3, Integer(mRoute.GetValue<TJSONArray>('nodes').Count));
    mStep := mRoute.GetValue<TJSONArray>('steps').Items[1] as TJSONObject;
    Assert.AreEqual('implements', mStep.GetValue<string>('kind'));
    Assert.AreEqual('umgesetzt von', mStep.GetValue<string>('caption'));
    Assert.AreEqual(6, mStep.GetValue<Integer>('line'));
    Assert.IsTrue(mStep.GetValue<Boolean>('inferred'));
    Assert.AreEqual('uRepo', mJson.GetValue<TJSONObject>('target').GetValue<string>('caption'));
  finally
    mJson.Free;
  end;
end;

procedure TSymbolPathJsonTests.AmbiguousCarriesCandidates;
var
  mFound: TSymbolPathResult;
  mJson: TJSONObject;
begin
  mFound := Default(TSymbolPathResult);
  mFound.Status := TSymbolPathStatus.Ambiguous;
  mFound.Subject := 'Laden';
  mFound.Candidates := [UnitNode('uRepo', 'C:\P\uRepo.pas')];
  mJson := TSymbolPathJson.ToJson(mFound);
  try
    Assert.AreEqual('ambiguous', mJson.GetValue<string>('status'));
    Assert.AreEqual('Laden', mJson.GetValue<string>('subject'));
    Assert.AreEqual(1, Integer(mJson.GetValue<TJSONArray>('candidates').Count));
    Assert.IsNull(mJson.FindValue('target'));
  finally
    mJson.Free;
  end;
end;

end.
