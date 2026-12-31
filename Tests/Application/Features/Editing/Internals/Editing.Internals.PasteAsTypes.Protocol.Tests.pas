unit Editing.Internals.PasteAsTypes.Protocol.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Befehl atlas.server.pasteAs (#2558): Argumente, Antwort, Optionen je Datei.</summary>
  [TestFixture]
  TPasteAsProtocolTests = class
  private
    /// <summary>Antwort auf AArguments (JSON-Text) als JSON-Text; AText: Puffer.</summary>
    function Answer(const AArguments, AText: string): string;
  public
    [Test]
    procedure AnswersJsonCode;
    [Test]
    procedure AnswersTableWithLineBreakOfDocument;
    [Test]
    procedure TakesRootNameKindAndEditorOptions;
    [Test]
    procedure LeavesOutTypeInTypeSection;
    [Test]
    procedure AnswersNoneForUnknown;
    [Test]
    procedure RejectsMissingArgumentsAndUnknownDocument;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Editing.Internals.PasteAsTypes.Code,
  Editing.Internals.PasteAsTypes.Protocol;

const
  cUri = 'file:///C:/P/U.pas';
  cText = 'unit U;'#10#10'interface'#10#10'implementation'#10#10'end.'#10;

{ TPasteAsProtocolTests }

function TPasteAsProtocolTests.Answer(const AArguments, AText: string): string;
var
  mStore: IDocumentStore;
  mArguments: TJSONArray;
  mValue: TJSONValue;
begin
  mStore := TDocumentStore.Create;
  mStore.Open(cUri, 'delphi', 1, AText);
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    mValue := TPasteAsProtocol.Execute(mStore,
      function(const AUri: string; const AEditorOptions: TJSONValue): TPasteAsOptions
      begin
        Result := TPasteAsOptions.Default;
        Result.Prefixes.ConstantPrefix := 'c';
        if AEditorOptions is TJSONObject then
        begin
          Result.IndentSize := TJSONObject(AEditorOptions).GetValue<Integer>('tabSize');
        end;
      end, mArguments);
    try
      Result := mValue.ToJSON;
    finally
      mValue.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TPasteAsProtocolTests.AnswersJsonCode;
begin
  Assert.AreEqual('{"kind":"json","code":"type\n  TRoot = record\n    A: Integer;\n  end;\n"}',
    Answer('["' + cUri + '",4,"{\"a\": 1}"]', cText));
end;

procedure TPasteAsProtocolTests.AnswersTableWithLineBreakOfDocument;
begin
  Assert.AreEqual('{"kind":"table","code":"type\r\n  TRoot = record\r\n    A: Integer;\r\n    B: Integer;\r\n' +
    '  end;\r\n\r\nconst\r\n  cRoot: array[0..0] of TRoot = (\r\n    (A: 1; B: 2));\r\n"}',
    Answer('["' + cUri + '",4,"a\tb\n1\t2\n"]', StringReplace(cText, #10, #13#10, [rfReplaceAll])));
end;

procedure TPasteAsProtocolTests.TakesRootNameKindAndEditorOptions;
begin
  Assert.AreEqual('{"kind":"json","code":"type\n    TOrder = class\n    private\n        FA: Integer;\n' +
    '    public\n        property A: Integer read FA write FA;\n    end;\n"}',
    Answer('["' + cUri + '",4,"{\"a\": 1}",{"rootName":"Order","objectKind":"class"},' +
    '{"tabSize":4,"insertSpaces":true}]', cText));
end;

procedure TPasteAsProtocolTests.LeavesOutTypeInTypeSection;
const
  cTyped = 'unit U;'#10'interface'#10'type'#10'  TA = record'#10'  end;'#10#10'implementation'#10'end.'#10;
begin
  Assert.AreEqual('{"kind":"json","code":"  TRoot = record\n    A: Integer;\n  end;\n"}',
    Answer('["' + cUri + '",5,"{\"a\": 1}"]', cTyped));
end;

procedure TPasteAsProtocolTests.AnswersNoneForUnknown;
begin
  Assert.AreEqual('{"kind":"none"}', Answer('["' + cUri + '",4,"hello"]', cText));
end;

procedure TPasteAsProtocolTests.RejectsMissingArgumentsAndUnknownDocument;
begin
  Assert.WillRaise(
    procedure
    begin
      Answer('["' + cUri + '",4]', cText);
    end, EArgumentException);
  Assert.WillRaise(
    procedure
    begin
      Answer('["' + cUri + '","4","x"]', cText);
    end, EArgumentException);
  Assert.WillRaise(
    procedure
    begin
      Answer('["file:///C:/P/Fremd.pas",4,"{}"]', cText);
    end, EArgumentException);
end;

end.
