unit Lsp.Adapters.Rename.Tests;

// Anfragen prepareRename und rename über den Dispatcher; Prüfung und Stellen selbst prüft
// Atlas.Common.Semantics.Renames.Tests.

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Lsp.Adapters.Rename;

type
  [TestFixture]
  TLspRenameTests = class
  private
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FFeature: TLspRename;
    FDispatcher: TJsonRpcDispatcher;
    /// <summary>Antwort auf AMethod mit AParams; der Aufrufer gibt sie frei.</summary>
    function Ask(const AMethod, AParams: string): TJSONObject;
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
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.JsonRpc.Contract;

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

{ TLspRenameTests }

procedure TLspRenameTests.Setup;
begin
  FStore := TDocumentStore.Create;
  FStore.Open(TDocumentUris.FromPath(cHauptFile), 'delphi', 1, cUnitHaupt);
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitHaupt, cHauptFile, nil));
  FFeature := TLspRename.Create(FStore, FIndex,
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

procedure TLspRenameTests.TearDown;
begin
  FDispatcher.Free;
  FFeature.Free;
  FIndex := nil;
  FStore := nil;
end;

function TLspRenameTests.Ask(const AMethod, AParams: string): TJSONObject;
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

procedure TLspRenameTests.PrepareNamesTheIdentifier;
var
  mResponse: TJSONObject;
begin
  mResponse := Ask(TLspRename.cPrepareMethod, PlaceOf(cHauptFile, 6, 3));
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
  mResponse := Ask(TLspRename.cPrepareMethod, PlaceOf(cHauptFile, 2, 0));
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
  mResponse := Ask(TLspRename.cRenameMethod, PlaceOf(cHauptFile, 6, 3, ',"newName":"TGrund"'));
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
