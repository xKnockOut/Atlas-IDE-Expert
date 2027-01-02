unit Atlas.Plugin.Lsp.DebugQueries.Tests;

// Fragen des Debuggers an den Server (#4713), Plugin-Seite: Parameter und Lesen der Antworten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasLspDebugQueriesTests = class
  public
    [Test]
    procedure InlineValuesNameRangeAndStop;
    [Test]
    procedure UnavailableNamesLineAndIdentifier;
    [Test]
    procedure ExpressionCompletionNamesCaret;
    [Test]
    procedure QualifyKeepsExpressionWithoutAnswer;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.Plugin.Lsp.DebugQueries;

const
  cFile = 'C:\P\A.pas';

/// <summary>AParams als Text; gibt AParams frei.</summary>
function TextOf(AParams: TJSONObject): string;
begin
  try
    Result := AParams.ToJSON([]);
  finally
    AParams.Free;
  end;
end;

/// <summary>Anfang der Parameter: das Dokument cFile, wie es in JSON steht.</summary>
function DocumentText: string;
begin
  Result := '{"textDocument":{"uri":' + TJsonText.Quote(TTextUris.FromPath(cFile)) + '},';
end;

/// <summary>QualifiedExpression für „FKunde“ zur Antwort AAnswer.</summary>
function Qualified(const AAnswer: string): string;
var
  mAnswer: TJSONValue;
begin
  mAnswer := TJSONObject.ParseJSONValue(AAnswer);
  try
    Result := TAtlasDebugQueries.QualifiedExpression(mAnswer, 'FKunde');
  finally
    mAnswer.Free;
  end;
end;

{ TAtlasLspDebugQueriesTests }

procedure TAtlasLspDebugQueriesTests.InlineValuesNameRangeAndStop;
begin
  Assert.AreEqual(DocumentText + '"range":{"start":{"line":10,"character":0},"end":{"line":13,"character":0}},' +
    '"context":{"frameId":0,"stoppedLocation":{"start":{"line":11,"character":0},"end":{"line":11,"character":0}}}}',
    TextOf(TAtlasDebugQueries.InlineValuesParams(cFile, 10, 12, 11)));
end;

procedure TAtlasLspDebugQueriesTests.UnavailableNamesLineAndIdentifier;
begin
  Assert.AreEqual(DocumentText + '"position":{"line":7,"character":0},"name":"mKunde"}',
    TextOf(TAtlasDebugQueries.UnavailableParams(cFile, 7, 'mKunde')));
end;

procedure TAtlasLspDebugQueriesTests.ExpressionCompletionNamesCaret;
begin
  Assert.AreEqual(DocumentText + '"position":{"line":7,"character":0},"expression":"FKunde.","character":9}',
    TextOf(TAtlasDebugQueries.ExpressionCompletionParams(cFile, 7, 'FKunde.', 9)));
end;

procedure TAtlasLspDebugQueriesTests.QualifyKeepsExpressionWithoutAnswer;
begin
  Assert.AreEqual(DocumentText + '"position":{"line":3,"character":4},"expression":"FKunde"}',
    TextOf(TAtlasDebugQueries.QualifyWithParams(cFile, 3, 4, 'FKunde')));
  Assert.AreEqual('Self.FKunde', Qualified('{"expression":"Self.FKunde"}'));
  Assert.AreEqual('FKunde', Qualified('{"expression":"  "}'), 'leerer Ausdruck');
  Assert.AreEqual('FKunde', Qualified('{}'), 'ohne Ausdruck');
  Assert.AreEqual('FKunde', Qualified('null'));
  Assert.AreEqual('FKunde', TAtlasDebugQueries.QualifiedExpression(nil, 'FKunde'), 'ohne Antwort');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLspDebugQueriesTests);

end.
