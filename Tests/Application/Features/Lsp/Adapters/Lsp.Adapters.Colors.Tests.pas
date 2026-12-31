unit Lsp.Adapters.Colors.Tests;

// Tests für textDocument/documentColor und textDocument/colorPresentation (#26) über den Dispatcher: Fundstellen
// mit Bereich und Farbe, unbekanntes Dokument, Ausgangsformat der Fundstelle, Hex ohne Fundstelle, fehlende Felder.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspColorsTests = class
  public
    /// <summary>Jede Farbe im Text kommt mit Bereich und Farbe (Anteile 0 bis 1).</summary>
    [Test]
    procedure DocumentColorListsEveryColor;
    /// <summary>Ein nicht geöffnetes Dokument hat keine Farben.</summary>
    [Test]
    procedure UnknownDocumentHasNoColors;
    /// <summary>Der Farbwähler schreibt im Format der Fundstelle zurück und ersetzt genau ihren Bereich.</summary>
    [Test]
    procedure PresentationKeepsTheFormatOfTheMatch;
    /// <summary>Ohne Fundstelle an der Stelle beginnt die Auswahl mit Hex.</summary>
    [Test]
    procedure PresentationWithoutMatchStartsWithHex;
    /// <summary>Fehlen Felder, antwortet der Server mit InvalidParams.</summary>
    [Test]
    procedure MissingFieldsAreInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Pascal.Colors,
  Lsp.Adapters.Colors;

const
  cUri = 'file:///proj/Farben.pas';
  cText = 'unit Farben;'#10'const'#10'  C = RGB(255, 128, 0);'#10'  D = $000000FF;'#10'end.';

/// <summary>Antwort (result oder error) auf AMethod mit AParams; ohne AOpen kennt der Server das Dokument nicht.
/// </summary>
function Call(const AMethod, AParams: string; AOpen: Boolean): TJSONObject;
var
  mStore: IDocumentStore;
  mColors: TLspColors;
  mDispatcher: TJsonRpcDispatcher;
  mRequest: TJSONObject;
begin
  mStore := TDocumentStore.Create;
  if AOpen then
  begin
    mStore.Open(cUri, 'delphi', 1, cText);
  end;
  mDispatcher := TJsonRpcDispatcher.Create;
  mColors := TLspColors.Create(mStore);
  mRequest := nil;
  try
    mColors.Attach(mDispatcher);
    mRequest := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":7,"method":"' + AMethod + '","params":' + AParams +
      '}') as TJSONObject;
    Result := mDispatcher.DispatchMessage(mRequest);
  finally
    mRequest.Free;
    mColors.Free;
    mDispatcher.Free;
  end;
end;

function RangeJson(ALine, AStart, AEnd: Integer): string;
begin
  Result := Format('{"start":{"line":%d,"character":%d},"end":{"line":%d,"character":%d}}',
    [ALine, AStart, ALine, AEnd]);
end;

function PresentationParams(const ARange: string): string;
begin
  Result := '{"textDocument":{"uri":"' + cUri + '"},"color":{"red":1,"green":0,"blue":0,"alpha":1},"range":' +
    ARange + '}';
end;

{ TLspColorsTests }

procedure TLspColorsTests.DocumentColorListsEveryColor;
var
  mResponse: TJSONObject;
  mItems: TJSONArray;
  mColor: TRgbColor;
begin
  mResponse := Call(TLspColors.cColorMethod, '{"textDocument":{"uri":"' + cUri + '"}}', True);
  try
    mItems := mResponse.GetValue('result') as TJSONArray;
    Assert.AreEqual(2, mItems.Count);
    Assert.AreEqual(RangeJson(2, 6, 22), (mItems.Items[0] as TJSONObject).GetValue('range').ToJSON);
    Assert.IsTrue(TLspColors.TryReadColor((mItems.Items[0] as TJSONObject).GetValue('color'), mColor));
    Assert.IsTrue(mColor = TRgbColor.Create(255, 128, 0), 'RGB-Aufruf');
    Assert.IsTrue(TLspColors.TryReadColor((mItems.Items[1] as TJSONObject).GetValue('color'), mColor));
    Assert.IsTrue(mColor = TRgbColor.Create(255, 0, 0), 'Hex in BGR-Folge');
  finally
    mResponse.Free;
  end;
end;

procedure TLspColorsTests.UnknownDocumentHasNoColors;
var
  mResponse: TJSONObject;
begin
  mResponse := Call(TLspColors.cColorMethod, '{"textDocument":{"uri":"' + cUri + '"}}', False);
  try
    Assert.AreEqual('[]', mResponse.GetValue('result').ToJSON);
  finally
    mResponse.Free;
  end;
end;

procedure TLspColorsTests.PresentationKeepsTheFormatOfTheMatch;
var
  mResponse: TJSONObject;
  mFirst: TJSONObject;
begin
  mResponse := Call(TLspColors.cPresentationMethod, PresentationParams(RangeJson(2, 6, 22)), True);
  try
    mFirst := (mResponse.GetValue('result') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('RGB(255, 0, 0)', mFirst.GetValue<string>('label'));
    Assert.AreEqual('RGB(255, 0, 0)', mFirst.GetValue<string>('textEdit.newText'));
    Assert.AreEqual(RangeJson(2, 6, 22), mFirst.FindValue('textEdit.range').ToJSON, 'genau die Fundstelle');
  finally
    mResponse.Free;
  end;
end;

procedure TLspColorsTests.PresentationWithoutMatchStartsWithHex;
var
  mResponse: TJSONObject;
begin
  // Bereich ohne Fundstelle; ohne geöffnetes Dokument ebenso.
  mResponse := Call(TLspColors.cPresentationMethod, PresentationParams(RangeJson(0, 0, 4)), True);
  try
    Assert.AreEqual('$000000FF', ((mResponse.GetValue('result') as TJSONArray).Items[0] as TJSONObject)
      .GetValue<string>('label'));
  finally
    mResponse.Free;
  end;
  // Gleicher Anfang wie die Fundstelle, anderes Ende: keine Fundstelle.
  mResponse := Call(TLspColors.cPresentationMethod, PresentationParams(RangeJson(2, 6, 10)), True);
  try
    Assert.AreEqual('$000000FF', ((mResponse.GetValue('result') as TJSONArray).Items[0] as TJSONObject)
      .GetValue<string>('label'), 'nur der Anfang passt');
  finally
    mResponse.Free;
  end;
  mResponse := Call(TLspColors.cPresentationMethod, PresentationParams(RangeJson(2, 6, 22)), False);
  try
    Assert.AreEqual('$000000FF', ((mResponse.GetValue('result') as TJSONArray).Items[0] as TJSONObject)
      .GetValue<string>('label'), 'Dokument unbekannt');
  finally
    mResponse.Free;
  end;
end;

procedure TLspColorsTests.MissingFieldsAreInvalidParams;
const
  cCases: array[0..3] of string = ('{}', '[1]', '{"textDocument":{"uri":"file:///a.pas"},"range":{}}',
    '{"textDocument":{"uri":"file:///a.pas"},"color":{"red":1},"range":{}}');
var
  mResponse: TJSONObject;
  mCase: string;
begin
  mResponse := Call(TLspColors.cColorMethod, '{"textDocument":{}}', True);
  try
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mResponse.GetValue<Integer>('error.code'), 'documentColor');
  finally
    mResponse.Free;
  end;
  for mCase in cCases do
  begin
    mResponse := Call(TLspColors.cPresentationMethod, mCase, True);
    try
      Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mResponse.GetValue<Integer>('error.code'), mCase);
    finally
      mResponse.Free;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspColorsTests);

end.
