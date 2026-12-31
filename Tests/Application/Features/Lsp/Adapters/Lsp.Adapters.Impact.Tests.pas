unit Lsp.Adapters.Impact.Tests;

// Anfrage atlas/impact über den Dispatcher; die Analyse selbst prüft Atlas.Common.Semantics.Impact.Tests.

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Lsp.Adapters.Impact;

type
  [TestFixture]
  TLspImpactTests = class
  private
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FFeature: TLspImpact;
    FDispatcher: TJsonRpcDispatcher;
    /// <summary>Antwort auf AMethod mit AParams; der Aufrufer gibt sie frei.</summary>
    function Ask(const AMethod, AParams: string): TJSONObject;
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

{ TLspImpactTests }

procedure TLspImpactTests.Setup;
begin
  FStore := TDocumentStore.Create;
  FStore.Open(TDocumentUris.FromPath(cHauptFile), 'delphi', 1, cUnitHaupt);
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitHaupt, cHauptFile, nil));
  FFeature := TLspImpact.Create(FStore, FIndex,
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

procedure TLspImpactTests.TearDown;
begin
  FDispatcher.Free;
  FFeature.Free;
  FIndex := nil;
  FStore := nil;
end;

function TLspImpactTests.Ask(const AMethod, AParams: string): TJSONObject;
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

procedure TLspImpactTests.AnswersWithPlacesAndDepth;
var
  mResponse: TJSONObject;
begin
  mResponse := Ask(TLspImpact.cMethod, PlaceOf(cHauptFile, 4, 14, ',"depth":1'));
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
  mResponse := Ask(TLspImpact.cMethod, PlaceOf('C:\P\Fehlt.pas', 0, 0));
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
  mResponse := Ask(TLspImpact.cMethod, '{}');
  try
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mResponse.GetValue<Integer>('error.code'));
  finally
    mResponse.Free;
  end;
end;

end.
