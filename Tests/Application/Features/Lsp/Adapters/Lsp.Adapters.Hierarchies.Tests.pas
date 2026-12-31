unit Lsp.Adapters.Hierarchies.Tests;

// Anfragen der Typ- und Aufrufhierarchie über den Dispatcher; die Elemente selbst prüft
// Atlas.Common.Semantics.Hierarchies.Tests.

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Lsp.Adapters.Hierarchies;

type
  [TestFixture]
  TLspHierarchiesTests = class
  private
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FFeature: TLspHierarchies;
    FDispatcher: TJsonRpcDispatcher;
    /// <summary>Antwort auf AMethod mit AParams; der Aufrufer gibt sie frei.</summary>
    function Ask(const AMethod, AParams: string): TJSONObject;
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
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Hierarchies;

const
  cHauptFile = 'C:\P\Haupt.pas';

  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  ILader = interface'#10 +
    '    procedure Lade;'#10 +
    '  end;'#10 +
    '  TBasis = class'#10 +
    '  end;'#10 +
    '  TKind = class(TBasis, ILader)'#10 +
    '    procedure Lade;'#10 +
    '  end;'#10 +
    'procedure Start(const ALader: ILader);'#10 +
    'implementation'#10 +
    'procedure TKind.Lade;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Start(const ALader: ILader);'#10 +
    'begin'#10 +
    '  ALader.Lade;'#10 +
    'end;'#10 +
    'end.';

/// <summary>Parameter textDocument und position in der Datei AFileName, dazu AMore.</summary>
function PlaceOf(const AFileName: string; ALine, ACharacter: Integer; const AMore: string = ''): string;
begin
  Result := Format('{"textDocument":{"uri":"%s"},"position":{"line":%d,"character":%d}%s}',
    [TDocumentUris.FromPath(AFileName), ALine, ACharacter, AMore]);
end;

{ TLspHierarchiesTests }

procedure TLspHierarchiesTests.Setup;
begin
  FStore := TDocumentStore.Create;
  FStore.Open(TDocumentUris.FromPath(cHauptFile), 'delphi', 1, cUnitHaupt);
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitHaupt, cHauptFile, nil));
  FFeature := TLspHierarchies.Create(FStore, FIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnitHaupt;
      Result := SameText(AFileName, cHauptFile);
    end,
    function: TArray<string>
    begin
      Result := TArray<string>.Create(cHauptFile);
    end);
  FDispatcher := TJsonRpcDispatcher.Create;
  FFeature.Attach(FDispatcher);
end;

procedure TLspHierarchiesTests.TearDown;
begin
  FDispatcher.Free;
  FFeature.Free;
  FIndex := nil;
  FStore := nil;
end;

function TLspHierarchiesTests.Ask(const AMethod, AParams: string): TJSONObject;
var
  mMessage: TJSONObject;
begin
  mMessage := TJSONObject.ParseJSONValue(Format('{"jsonrpc":"2.0","id":1,"method":"%s","params":%s}',
    [AMethod, AParams])) as TJSONObject;
  try
    Result := FDispatcher.DispatchMessage(mMessage);
  finally
    mMessage.Free;
  end;
end;

procedure TLspHierarchiesTests.PrepareTypeAndSubtypes;
var
  mResponse: TJSONObject;
  mItem: string;
begin
  mResponse := Ask(TLspHierarchies.cPrepareTypeMethod, PlaceOf(cHauptFile, 6, 3));
  try
    Assert.AreEqual('TBasis', mResponse.GetValue<string>('result[0].name'));
    mItem := mResponse.GetValue<TJSONValue>('result[0]').ToJSON;
  finally
    mResponse.Free;
  end;
  mResponse := Ask(TLspHierarchies.cSubtypesMethod, '{"item":' + mItem + '}');
  try
    Assert.AreEqual(1, Integer(mResponse.GetValue<TJSONArray>('result').Count));
    Assert.AreEqual('TKind', mResponse.GetValue<string>('result[0].name'));
  finally
    mResponse.Free;
  end;
  mResponse := Ask(TLspHierarchies.cSupertypesMethod, '{"item":' + mItem + '}');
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
  mResponse := Ask(TLspHierarchies.cPrepareCallMethod, PlaceOf(cHauptFile, 11, 10));
  try
    Assert.AreEqual('Start', mResponse.GetValue<string>('result[0].name'));
    mItem := mResponse.GetValue<TJSONValue>('result[0]').ToJSON;
  finally
    mResponse.Free;
  end;
  mResponse := Ask(TLspHierarchies.cOutgoingMethod, '{"item":' + mItem + '}');
  try
    Assert.AreEqual('Lade', mResponse.GetValue<string>('result[0].to.name'));
    Assert.AreEqual('interface', mResponse.GetValue<string>('result[0].atlasDispatch.kind'));
    Assert.AreEqual(1, mResponse.GetValue<Integer>('result[0].atlasDispatch.implementations'));
    mCallee := mResponse.GetValue<TJSONValue>('result[0].to').ToJSON;
  finally
    mResponse.Free;
  end;
  mResponse := Ask(TLspHierarchies.cIncomingMethod, '{"item":' + mCallee + '}');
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
  mItem.FileName := cHauptFile;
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
  mResponse := Ask(TLspHierarchies.cSubtypesMethod, '{"item":{"name":"TBasis"}}');
  try
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mResponse.GetValue<Integer>('error.code'));
  finally
    mResponse.Free;
  end;
end;

end.
