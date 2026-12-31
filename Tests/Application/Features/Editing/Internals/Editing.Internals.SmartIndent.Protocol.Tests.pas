unit Editing.Internals.SmartIndent.Protocol.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Befehl atlas.server.smartIndent (#1827): Argumente, Antwort, Schalter.</summary>
  [TestFixture]
  TSmartIndentProtocolTests = class
  private
    /// <summary>Antwort auf AArguments (JSON-Text) als JSON-Text; AEnabled: smartIndent an; AText: Puffer.</summary>
    function Answer(const AArguments: string; AEnabled: Boolean; const AText: string): string; overload;
    function Answer(const AArguments: string; AEnabled: Boolean): string; overload;
  public
    [Test]
    procedure AnswersEditsAndCursor;
    [Test]
    procedure AnswersColumn;
    /// <summary>Viertes Argument "begin" (#3322): begin beim Tippen zurückrücken.</summary>
    [Test]
    procedure AnswersTypedBegin;
    [Test]
    procedure AnswersNullWhenOffOrUnknown;
    [Test]
    procedure RejectsMissingArguments;
    [Test]
    procedure TakesOptionsFromSettings;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Configuration.Contract,
  Editing.Internals.SmartIndent,
  Editing.Internals.SmartIndent.Protocol,
  Editing.Internals.SmartIndent.Settings;

const
  cUri = 'file:///C:/P/U.pas';
  cText = 'begin'#10'  if A then'#10;

{ TSmartIndentProtocolTests }

function TSmartIndentProtocolTests.Answer(const AArguments: string; AEnabled: Boolean; const AText: string): string;
var
  mStore: IDocumentStore;
  mArguments: TJSONArray;
  mValue: TJSONValue;
begin
  mStore := TDocumentStore.Create;
  mStore.Open(cUri, 'delphi', 1, AText);
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    mValue := TSmartIndentProtocol.Execute(mStore,
      function(const AUri: string; const AEditorOptions: TJSONValue; out AOptions: TSmartIndentOptions): Boolean
      begin
        AOptions := TSmartIndentOptions.Default;
        if AEditorOptions is TJSONObject then
        begin
          AOptions.IndentSize := TJSONObject(AEditorOptions).GetValue<Integer>('tabSize');
        end;
        Result := AEnabled;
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

function TSmartIndentProtocolTests.Answer(const AArguments: string; AEnabled: Boolean): string;
begin
  Result := Answer(AArguments, AEnabled, cText);
end;

procedure TSmartIndentProtocolTests.AnswersEditsAndCursor;
begin
  Assert.AreEqual('{"edits":[{"range":{"start":{"line":2,"character":0},"end":{"line":2,"character":0}},' +
    '"newText":"    "}],"cursor":{"line":2,"character":4}}',
    Answer('["' + cUri + '",2,{"tabSize":2,"insertSpaces":true}]', True));
  // Ebene 4 aus den Editor-Optionen.
  Assert.AreEqual('{"edits":[{"range":{"start":{"line":2,"character":0},"end":{"line":2,"character":0}},' +
    '"newText":"      "}],"cursor":{"line":2,"character":6}}',
    Answer('["' + cUri + '",2,{"tabSize":4,"insertSpaces":true}]', True));
end;

procedure TSmartIndentProtocolTests.AnswersColumn;
begin
  Assert.AreEqual('{"column":4}', Answer('["' + cUri + '",2,{"tabSize":2,"insertSpaces":true},"column"]', True));
end;

procedure TSmartIndentProtocolTests.AnswersTypedBegin;
const
  cTyped = 'begin'#10'  if A then'#10'    begin'#10;
begin
  Assert.AreEqual('{"edits":[{"range":{"start":{"line":2,"character":0},"end":{"line":2,"character":4}},' +
    '"newText":"  "}],"cursor":{"line":2,"character":7}}',
    Answer('["' + cUri + '",2,{"tabSize":2,"insertSpaces":true},"begin"]', True, cTyped));
  Assert.AreEqual('null', Answer('["' + cUri + '",2,{"tabSize":2,"insertSpaces":true},"begin"]', True));
  Assert.AreEqual('null', Answer('["' + cUri + '",2,{"tabSize":2,"insertSpaces":true},"begin"]', False, cTyped));
end;

procedure TSmartIndentProtocolTests.AnswersNullWhenOffOrUnknown;
begin
  Assert.AreEqual('null', Answer('["' + cUri + '",2,{"tabSize":2,"insertSpaces":true}]', False));
  Assert.AreEqual('null', Answer('["file:///C:/P/Fremd.pas",2]', True));
  // Zeile 0: keine Zeile darüber.
  Assert.AreEqual('null', Answer('["' + cUri + '",0]', True));
end;

procedure TSmartIndentProtocolTests.RejectsMissingArguments;
begin
  Assert.WillRaise(
    procedure
    begin
      Answer('["' + cUri + '"]', True);
    end, EArgumentException);
  Assert.WillRaise(
    procedure
    begin
      Answer('["' + cUri + '","zwei"]', True);
    end, EArgumentException);
end;

procedure TSmartIndentProtocolTests.TakesOptionsFromSettings;
var
  mSettings: TSmartIndentSettings;
  mStyle: TFormatStyle;
  mOptions: TSmartIndentOptions;
begin
  mSettings := TSmartIndentSettings.Default;
  mStyle := TFormatStyle.Default;
  mStyle.IndentSize := 4;
  mStyle.UseTabs := True;
  Assert.IsTrue(TSmartIndentProtocol.OptionsFrom(mSettings, mStyle, mOptions));
  Assert.AreEqual(4, mOptions.IndentSize);
  Assert.IsTrue(mOptions.UseTabs);
  Assert.AreEqual<TStringContinuation>(TStringContinuation.Indent, mOptions.StringContinuation);
  Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Auto, mOptions.AfterThenDo);
  mSettings.AfterThenDo := 'keep';
  TSmartIndentProtocol.OptionsFrom(mSettings, mStyle, mOptions);
  Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Keep, mOptions.AfterThenDo);
  mSettings.AfterThenDo := 'indent';
  TSmartIndentProtocol.OptionsFrom(mSettings, mStyle, mOptions);
  Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Indent, mOptions.AfterThenDo);
  mSettings.SplitStringsIndent := 'align';
  mSettings.OutdentClosers := False;
  mSettings.Enabled := False;
  Assert.IsFalse(TSmartIndentProtocol.OptionsFrom(mSettings, mStyle, mOptions));
  Assert.AreEqual<TStringContinuation>(TStringContinuation.Align, mOptions.StringContinuation);
  Assert.IsFalse(mOptions.OutdentClosers);
  Assert.IsTrue(mOptions.AfterEnter);
end;

initialization
  TDUnitX.RegisterTestFixture(TSmartIndentProtocolTests);

end.
