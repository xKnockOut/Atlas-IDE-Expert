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
  Atlas.Tests.SymbolPathSamples,
  Lsp.Internals.SymbolPathJson;

procedure TSymbolPathJsonTests.CarriesRouteAndTarget;
var
  mJson, mRoute, mStep: TJSONObject;
begin
  mJson := TSymbolPathJson.ToJson(TSymbolPathSamples.Found);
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
  mFound.Candidates := [TSymbolPathSamples.UnitNode('uRepo', 'C:\P\uRepo.pas')];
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
