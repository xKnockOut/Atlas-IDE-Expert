unit Editing.Internals.QualifiedNames.Protocol.Tests;

// Befehl atlas.server.qualifiedName (#128): Argumente, Antwort und Fehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Documents.Contract;

type
  [TestFixture]
  TQualifiedNamesProtocolTests = class
  private
    FStore: IDocumentStore;
    function Run(const AArgumentsJson: string): string;
    procedure ExpectError(const AArgumentsJson: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswersWithName;
    [Test]
    procedure WrongArgumentsGiveError;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Editing.Internals.QualifiedNames.Protocol;

const
  cMainFile = 'C:\P\Haupt.pas';
  cText = 'unit Haupt;'#10'interface'#10'procedure Rechne(A: Integer);'#10'implementation'#10 +
    'procedure Rechne(A: Integer);'#10'begin'#10'end;'#10'end.';

procedure TQualifiedNamesProtocolTests.Setup;
begin
  FStore := TDocumentStore.Create;
  FStore.Open(TDocumentUris.FromPath(cMainFile), 'delphi', 1, cText);
end;

procedure TQualifiedNamesProtocolTests.TearDown;
begin
  FStore := nil;
end;

function TQualifiedNamesProtocolTests.Run(const AArgumentsJson: string): string;
var
  mIndex: ISymbolIndex;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cText, cMainFile, nil));
  mArguments := TJSONObject.ParseJSONValue(AArgumentsJson) as TJSONArray;
  try
    mAnswer := TQualifiedNamesProtocol.Execute(FStore, nil, mIndex, nil, nil, mArguments);
    try
      Result := mAnswer.Value;
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TQualifiedNamesProtocolTests.ExpectError(const AArgumentsJson: string);
var
  mFailed: Boolean;
begin
  mFailed := False;
  try
    Run(AArgumentsJson);
  except
    on EJsonRpcError do
      mFailed := True;
  end;
  Assert.IsTrue(mFailed, AArgumentsJson);
end;

procedure TQualifiedNamesProtocolTests.AnswersWithName;
var
  mUri: string;
begin
  mUri := TDocumentUris.FromPath(cMainFile);
  Assert.AreEqual('Haupt.Rechne', Run(Format('["%s", {"line": 2, "character": 11}]', [mUri])));
  Assert.AreEqual('Haupt.Rechne(Integer)', Run(Format('["%s", {"line": 2, "character": 11}, true]', [mUri])));
end;

procedure TQualifiedNamesProtocolTests.WrongArgumentsGiveError;
begin
  ExpectError('[]');
  ExpectError('["file:///c%3A/P/Fehlt.pas", {"line": 0, "character": 0}]');
  ExpectError(Format('["%s", {"line": 5, "character": 0}]', [TDocumentUris.FromPath(cMainFile)]));
end;

end.
