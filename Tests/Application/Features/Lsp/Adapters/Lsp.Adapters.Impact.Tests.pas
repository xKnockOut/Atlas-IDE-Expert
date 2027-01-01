unit Lsp.Adapters.Impact.Tests;

// Anfrage atlas/impact über den Dispatcher; die Analyse selbst prüft Atlas.Common.Semantics.Impact.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.LspFeatureBench,
  Lsp.Adapters.Impact;

type
  [TestFixture]
  TLspImpactTests = class
  private
    FBench: TLspFeatureBench;
    FFeature: TLspImpact;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Antwort nennt Stellen und die Tiefe aus der Anfrage.</summary>
    [Test]
    procedure AnswersWithPlacesAndDepth;
    /// <summary>Eine unbekannte Datei ergibt null.</summary>
    [Test]
    procedure UnknownDocumentIsNull;
    /// <summary>Ohne Stelle ist die Anfrage ein Fehler der Parameter.</summary>
    [Test]
    procedure MissingPositionIsAnError;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract;

{ TLspImpactTests }

procedure TLspImpactTests.Setup;
begin
  FBench := TLspFeatureBench.Create;
  FFeature := TLspImpact.Create(FBench.Store, nil, FBench.Index, FBench.ReadText, FBench.Files);
  FFeature.Attach(FBench.Dispatcher);
end;

procedure TLspImpactTests.TearDown;
begin
  FBench.Free;
  FFeature.Free;
end;

procedure TLspImpactTests.AnswersWithPlacesAndDepth;
var
  mResponse: TJSONObject;
begin
  mResponse := FBench.Ask(TLspImpact.cMethod,
    TLspFeatureBench.PlaceOf(TLspFeatureBench.cFileName, 4, 14, ',"depth":1'));
  try
    Assert.AreEqual(1, mResponse.GetValue<Integer>('result.depth'));
    Assert.IsTrue(mResponse.GetValue<TJSONArray>('result.places').Count > 0, mResponse.ToJSON);
  finally
    mResponse.Free;
  end;
end;

procedure TLspImpactTests.UnknownDocumentIsNull;
var
  mResponse: TJSONObject;
begin
  mResponse := FBench.Ask(TLspImpact.cMethod, TLspFeatureBench.PlaceOf('C:\P\Fehlt.pas', 0, 0));
  try
    Assert.IsTrue(mResponse.GetValue('result') is TJSONNull, mResponse.ToJSON);
  finally
    mResponse.Free;
  end;
end;

procedure TLspImpactTests.MissingPositionIsAnError;
var
  mResponse: TJSONObject;
begin
  mResponse := FBench.Ask(TLspImpact.cMethod, '{}');
  try
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mResponse.GetValue<Integer>('error.code'));
  finally
    mResponse.Free;
  end;
end;

end.
