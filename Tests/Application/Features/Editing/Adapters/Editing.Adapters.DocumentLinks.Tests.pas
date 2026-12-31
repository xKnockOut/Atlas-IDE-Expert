unit Editing.Adapters.DocumentLinks.Tests;

// textDocument/documentLink: Verweise als JSON, Suchpfade des Hosts, nicht geöffnete Datei und fehlende URI.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Tests.LspRequests;

type
  [TestFixture]
  TDocumentLinksFeatureTests = class
  private
    FBench: TLspRequestBench;
    FFeature: IJsonRpcFeature;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswersLinksOfOpenDocument;
    [Test]
    procedure ClosedDocumentIsNull;
    [Test]
    procedure MissingUriIsInvalid;
  end;

implementation

uses
  System.SysUtils,
  Editing.Adapters.DocumentLinks;

const
  cFile = 'C:\P\A.pas';

{ TDocumentLinksFeatureTests }

procedure TDocumentLinksFeatureTests.Setup;
begin
  FBench := TLspRequestBench.Create;
  FFeature := TDocumentLinksProtocol.Create(FBench.Store);
  FFeature.Attach(FBench.Dispatcher);
end;

procedure TDocumentLinksFeatureTests.TearDown;
begin
  FreeAndNil(FBench);
  FFeature := nil;
end;

procedure TDocumentLinksFeatureTests.AnswersLinksOfOpenDocument;
begin
  FBench.OpenText(cFile, 'unit A;'#10'// https://example.org/seite'#10'interface'#10'implementation'#10'end.');
  Assert.Contains(FBench.ResultOf(TDocumentLinksProtocol.cMethod, '{"textDocument":{"uri":"file:///C:/P/A.pas"}}'),
    'example.org');
end;

procedure TDocumentLinksFeatureTests.ClosedDocumentIsNull;
begin
  Assert.AreEqual('null', FBench.ResultOf(TDocumentLinksProtocol.cMethod,
    '{"textDocument":{"uri":"file:///C:/P/Fehlt.pas"}}'));
end;

procedure TDocumentLinksFeatureTests.MissingUriIsInvalid;
begin
  Assert.AreEqual(TLspRequestBench.ErrorText(TJsonRpcErrorCode.cInvalidParams),
    FBench.ResultOf(TDocumentLinksProtocol.cMethod, '{}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDocumentLinksFeatureTests);

end.
