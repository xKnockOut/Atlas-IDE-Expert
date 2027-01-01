unit Lsp.Adapters.Hierarchies.Tests;

// Anfragen der Typ- und Aufrufhierarchie über den Dispatcher; die Elemente selbst prüft
// Atlas.Common.Semantics.Hierarchies.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.LspFeatureBench,
  Lsp.Adapters.Hierarchies;

type
  [TestFixture]
  TLspHierarchiesTests = class
  private
    FBench: TLspFeatureBench;
    FFeature: TLspHierarchies;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Typ an der Stelle; sein Element liefert Nachfahren und Vorfahren.</summary>
    [Test]
    procedure PrepareTypeAndSubtypes;
    /// <summary>Aufrufe tragen Einstufung und die Art des Aufrufs.</summary>
    [Test]
    procedure CallsCarryConfidenceAndDispatch;
    /// <summary>Ein Element übersteht den Weg über JSON.</summary>
    [Test]
    procedure ItemRoundTripsThroughJson;
    /// <summary>Ein unvollständiges Element ist ein Fehler der Parameter.</summary>
    [Test]
    procedure IncompleteItemIsAnError;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Hierarchies;

{ TLspHierarchiesTests }

procedure TLspHierarchiesTests.Setup;
begin
  FBench := TLspFeatureBench.Create;
  FFeature := TLspHierarchies.Create(FBench.Store, nil, FBench.Index, FBench.ReadText, FBench.Files);
  FFeature.Attach(FBench.Dispatcher);
end;

procedure TLspHierarchiesTests.TearDown;
begin
  FBench.Free;
  FFeature.Free;
end;

procedure TLspHierarchiesTests.PrepareTypeAndSubtypes;
var
  mResponse: TJSONObject;
  mItem: string;
begin
  mResponse := FBench.Ask(TLspHierarchies.cPrepareTypeMethod,
    TLspFeatureBench.PlaceOf(TLspFeatureBench.cFileName, 6, 3));
  try
    Assert.AreEqual('TBasis', mResponse.GetValue<string>('result[0].name'));
    mItem := mResponse.GetValue<TJSONValue>('result[0]').ToJSON;
  finally
    mResponse.Free;
  end;
  mResponse := FBench.Ask(TLspHierarchies.cSubtypesMethod, '{"item":' + mItem + '}');
  try
    Assert.AreEqual(1, Integer(mResponse.GetValue<TJSONArray>('result').Count));
    Assert.AreEqual('TKind', mResponse.GetValue<string>('result[0].name'));
  finally
    mResponse.Free;
  end;
  mResponse := FBench.Ask(TLspHierarchies.cSupertypesMethod, '{"item":' + mItem + '}');
  try
    Assert.IsTrue(mResponse.GetValue('result') is TJSONArray, mResponse.ToJSON);
  finally
    mResponse.Free;
  end;
end;

procedure TLspHierarchiesTests.CallsCarryConfidenceAndDispatch;
var
  mResponse: TJSONObject;
  mItem, mCallee: string;
begin
  mResponse := FBench.Ask(TLspHierarchies.cPrepareCallMethod,
    TLspFeatureBench.PlaceOf(TLspFeatureBench.cFileName, 11, 10));
  try
    Assert.AreEqual('Start', mResponse.GetValue<string>('result[0].name'));
    mItem := mResponse.GetValue<TJSONValue>('result[0]').ToJSON;
  finally
    mResponse.Free;
  end;
  mResponse := FBench.Ask(TLspHierarchies.cOutgoingMethod, '{"item":' + mItem + '}');
  try
    Assert.AreEqual('Lade', mResponse.GetValue<string>('result[0].to.name'));
    Assert.AreEqual('interface', mResponse.GetValue<string>('result[0].atlasDispatch.kind'));
    Assert.AreEqual(1, mResponse.GetValue<Integer>('result[0].atlasDispatch.implementations'));
    mCallee := mResponse.GetValue<TJSONValue>('result[0].to').ToJSON;
  finally
    mResponse.Free;
  end;
  mResponse := FBench.Ask(TLspHierarchies.cIncomingMethod, '{"item":' + mCallee + '}');
  try
    Assert.AreEqual('Start', mResponse.GetValue<string>('result[0].from.name'));
    Assert.IsNotNull(mResponse.FindValue('result[0].atlasConfidence'), mResponse.ToJSON);
  finally
    mResponse.Free;
  end;
end;

procedure TLspHierarchiesTests.ItemRoundTripsThroughJson;
var
  mItem, mBack: THierarchyItem;
  mJson: TJSONObject;
begin
  mItem := Default(THierarchyItem);
  mItem.Name := 'Lade';
  mItem.Container := 'TKind';
  mItem.SymbolKind := TIndexSymbolKind.Method;
  mItem.FileName := TLspFeatureBench.cFileName;
  mItem.SelectionRange.StartPos.Line := 9;
  mJson := THierarchies.ItemToJson(mItem);
  try
    Assert.IsTrue(TLspHierarchies.ItemFromJson(mJson, mBack));
  finally
    mJson.Free;
  end;
  Assert.AreEqual('Lade', mBack.Name);
  Assert.AreEqual('TKind', mBack.Container);
  Assert.AreEqual(Ord(mItem.SymbolKind), Ord(mBack.SymbolKind));
  Assert.AreEqual(9, mBack.SelectionRange.StartPos.Line);
  // Die URI schreibt den Laufwerksbuchstaben wie VS Code klein (Atlas.Text.Uris); der Weg zurück behält ihn so.
  Assert.AreEqual('c:\P\Haupt.pas', mBack.FileName);
end;

procedure TLspHierarchiesTests.IncompleteItemIsAnError;
var
  mResponse: TJSONObject;
begin
  mResponse := FBench.Ask(TLspHierarchies.cSubtypesMethod, '{"item":{"name":"TBasis"}}');
  try
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mResponse.GetValue<Integer>('error.code'));
  finally
    mResponse.Free;
  end;
end;

end.
