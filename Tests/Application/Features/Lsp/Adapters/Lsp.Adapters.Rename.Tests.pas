unit Lsp.Adapters.Rename.Tests;

// Anfragen prepareRename und rename über den Dispatcher; Prüfung und Stellen selbst prüft
// Atlas.Common.Semantics.Renames.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.LspFeatureBench,
  Lsp.Adapters.Rename;

type
  [TestFixture]
  TLspRenameTests = class
  private
    FBench: TLspFeatureBench;
    FFeature: TLspRename;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Bereich und Platzhalter des Namens an der Stelle.</summary>
    [Test]
    procedure PrepareNamesTheIdentifier;
    /// <summary>Ohne Bezeichner an der Stelle nennt die Antwort den Grund als Fehler.</summary>
    [Test]
    procedure PrepareWithoutIdentifierFails;
    /// <summary>Deklaration und Verwendung stehen in changes.</summary>
    [Test]
    procedure RenameChangesEveryPlace;
    /// <summary>Die Fähigkeit nennt prepareProvider.</summary>
    [Test]
    procedure CapabilityOffersPrepare;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract;

{ TLspRenameTests }

procedure TLspRenameTests.Setup;
begin
  FBench := TLspFeatureBench.Create;
  FFeature := TLspRename.Create(FBench.Store, nil, FBench.Index, FBench.ReadText, FBench.Files);
  FFeature.Attach(FBench.Dispatcher);
end;

procedure TLspRenameTests.TearDown;
begin
  FBench.Free;
  FFeature.Free;
end;

procedure TLspRenameTests.PrepareNamesTheIdentifier;
var
  mResponse: TJSONObject;
begin
  mResponse := FBench.Ask(TLspRename.cPrepareMethod, TLspFeatureBench.PlaceOf(TLspFeatureBench.cFileName, 6, 3));
  try
    Assert.AreEqual('TBasis', mResponse.GetValue<string>('result.placeholder'));
    Assert.AreEqual(2, mResponse.GetValue<Integer>('result.range.start.character'));
  finally
    mResponse.Free;
  end;
end;

procedure TLspRenameTests.PrepareWithoutIdentifierFails;
var
  mResponse: TJSONObject;
begin
  mResponse := FBench.Ask(TLspRename.cPrepareMethod, TLspFeatureBench.PlaceOf(TLspFeatureBench.cFileName, 2, 0));
  try
    Assert.AreEqual(TJsonRpcErrorCode.cRequestFailed, mResponse.GetValue<Integer>('error.code'));
  finally
    mResponse.Free;
  end;
end;

procedure TLspRenameTests.RenameChangesEveryPlace;
var
  mResponse, mChanges: TJSONObject;
begin
  mResponse := FBench.Ask(TLspRename.cRenameMethod,
    TLspFeatureBench.PlaceOf(TLspFeatureBench.cFileName, 6, 3, ',"newName":"TGrund"'));
  try
    mChanges := mResponse.GetValue<TJSONObject>('result.changes');
    Assert.AreEqual(1, Integer(mChanges.Count), mResponse.ToJSON);
    Assert.AreEqual(2, Integer((mChanges.Pairs[0].JsonValue as TJSONArray).Count), mResponse.ToJSON);
  finally
    mResponse.Free;
  end;
end;

procedure TLspRenameTests.CapabilityOffersPrepare;
var
  mCapability: TJSONObject;
begin
  mCapability := TLspRename.Capability;
  try
    Assert.IsTrue(mCapability.GetValue<Boolean>('prepareProvider'));
  finally
    mCapability.Free;
  end;
end;

end.
