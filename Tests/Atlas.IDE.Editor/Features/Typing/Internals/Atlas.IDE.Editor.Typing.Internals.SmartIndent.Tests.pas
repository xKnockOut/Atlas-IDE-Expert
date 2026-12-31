unit Atlas.IDE.Editor.Typing.Internals.SmartIndent.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plugin-Kern der Einrückung beim Tippen (#1827): Argumente, Antwort, ob sie noch passt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSmartIndentTests = class
  public
    [Test]
    procedure BuildsArguments;
    [Test]
    procedure ReadsAnswer;
    [Test]
    procedure RejectsInvalidAnswers;
    [Test]
    procedure SortsEditsOfAnswer;
    [Test]
    procedure ReadsColumn;
    [Test]
    procedure DiscardsAnswerAfterTyping;
    [Test]
    procedure SkipsQuickCommandsAndOtherFiles;
    /// <summary>begin getippt (#3322): erkennen, Argumente, Antwort verfällt nach weiterem Tippen.</summary>
    [Test]
    procedure RecognizesTypedBegin;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Contract,
  System.Generics.Collections,
  Atlas.IDE.Editor.Typing.Internals.SmartIndent,
  Atlas.IDE.Editor.Typing.Contract.SmartIndent;

/// <summary>AText gelesen; nil bei ungültigem JSON.</summary>
function Parsed(const AText: string): TJSONValue;
begin
  Result := TJSONObject.ParseJSONValue(AText);
end;

{ TAtlasSmartIndentTests }

procedure TAtlasSmartIndentTests.BuildsArguments;
begin
  Assert.AreEqual('["file:///C:/P/U.pas",3,{"tabSize":2,"insertSpaces":true}]',
    TAtlasSmartIndent.Arguments('file:///C:/P/U.pas', 3, 2, True, False));
  Assert.AreEqual('["file:///C:/P/Ä.pas",0,{"tabSize":4,"insertSpaces":false},"column"]',
    TAtlasSmartIndent.Arguments('file:///C:/P/Ä.pas', 0, 4, False, True));
end;

procedure TAtlasSmartIndentTests.ReadsAnswer;
var
  mValue: TJSONValue;
  mAnswer: TAtlasSmartIndentAnswer;
begin
  mValue := Parsed('{"edits":[{"range":{"start":{"line":1,"character":0},"end":{"line":1,"character":2}},' +
    '"newText":"    "}],"cursor":{"line":1,"character":4}}');
  try
    Assert.IsTrue(TAtlasSmartIndent.ReadAnswer(mValue, mAnswer));
  finally
    mValue.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mAnswer.Edits)));
  Assert.AreEqual(2, mAnswer.Edits[0].EndPos.Character);
  Assert.AreEqual('    ', mAnswer.Edits[0].NewText);
  Assert.AreEqual(1, mAnswer.Cursor.Line);
  Assert.AreEqual(4, mAnswer.Cursor.Character);
  // Keine Änderung nötig: nur die Schreibmarke.
  mValue := Parsed('{"edits":[],"cursor":{"line":5,"character":2}}');
  try
    Assert.IsTrue(TAtlasSmartIndent.ReadAnswer(mValue, mAnswer));
  finally
    mValue.Free;
  end;
  Assert.AreEqual(0, Integer(Length(mAnswer.Edits)));
  Assert.AreEqual(5, mAnswer.Cursor.Line);
  mAnswer := Default(TAtlasSmartIndentAnswer);
end;

procedure TAtlasSmartIndentTests.RejectsInvalidAnswers;
var
  mValue: TJSONValue;
  mAnswer: TAtlasSmartIndentAnswer;
begin
  Assert.IsFalse(TAtlasSmartIndent.ReadAnswer(nil, mAnswer));
  mValue := Parsed('null');
  try
    Assert.IsFalse(TAtlasSmartIndent.ReadAnswer(mValue, mAnswer));
  finally
    mValue.Free;
  end;
  mValue := Parsed('{"edits":[]}');
  try
    Assert.IsFalse(TAtlasSmartIndent.ReadAnswer(mValue, mAnswer), 'ohne cursor');
  finally
    mValue.Free;
  end;
  mValue := Parsed('{"edits":[{"newText":"x"}],"cursor":{"line":1,"character":0}}');
  try
    Assert.IsFalse(TAtlasSmartIndent.ReadAnswer(mValue, mAnswer), 'Änderung ohne range');
  finally
    mValue.Free;
  end;
  mAnswer := Default(TAtlasSmartIndentAnswer);
end;

procedure TAtlasSmartIndentTests.SortsEditsOfAnswer;
const
  cEdit = '{"range":{"start":{"line":%d,"character":%d},"end":{"line":%0:d,"character":%1:d}},"newText":"%s"}';
var
  mValue: TJSONValue;
  mAnswer: TAtlasSmartIndentAnswer;
  mEdit: TLspTextEdit;
  mOrder: string;
begin
  mValue := Parsed('{"edits":[' + Format(cEdit, [3, 0, 'd']) + ',' + Format(cEdit, [1, 4, 'b']) + ',' +
    Format(cEdit, [1, 0, 'a']) + ',' + Format(cEdit, [1, 4, 'c']) + '],"cursor":{"line":1,"character":0}}');
  try
    Assert.IsTrue(TAtlasSmartIndent.ReadAnswer(mValue, mAnswer));
  finally
    mValue.Free;
  end;
  mOrder := '';
  for mEdit in mAnswer.Edits do
  begin
    mOrder := mOrder + mEdit.NewText;
  end;
  Assert.AreEqual('abcd', mOrder, 'nach dem Anfang, bei Gleichstand wie in der Antwort');
  mAnswer := Default(TAtlasSmartIndentAnswer);
end;

procedure TAtlasSmartIndentTests.ReadsColumn;
var
  mValue: TJSONValue;
  mColumn: Integer;
begin
  mValue := Parsed('{"column":6}');
  try
    Assert.IsTrue(TAtlasSmartIndent.ReadColumn(mValue, mColumn));
    Assert.AreEqual(6, mColumn);
  finally
    mValue.Free;
  end;
  mValue := Parsed('{"column":-1}');
  try
    Assert.IsFalse(TAtlasSmartIndent.ReadColumn(mValue, mColumn));
  finally
    mValue.Free;
  end;
  Assert.IsFalse(TAtlasSmartIndent.ReadColumn(nil, mColumn));
end;

procedure TAtlasSmartIndentTests.DiscardsAnswerAfterTyping;
var
  mAsked: TAtlasSmartIndentAsked;
begin
  mAsked := TAtlasSmartIndentAsked.Create('C:\P\U.pas', 2, '  ', '  if A then');
  Assert.IsTrue(TAtlasSmartIndent.StillValid(mAsked, mAsked, 2, 2));
  // Groß-/Kleinschreibung des Dateinamens zählt nicht.
  Assert.IsTrue(TAtlasSmartIndent.StillValid(mAsked, TAtlasSmartIndentAsked.Create('c:\p\u.pas', 2, '  ',
    '  if A then'), 2, 0));
  Assert.IsFalse(TAtlasSmartIndent.StillValid(mAsked, TAtlasSmartIndentAsked.Create('C:\P\U.pas', 2, '  B',
    '  if A then'), 2, 3), 'schon weitergetippt');
  Assert.IsFalse(TAtlasSmartIndent.StillValid(mAsked, TAtlasSmartIndentAsked.Create('C:\P\U.pas', 2, '  ',
    '  if A then X'), 2, 2), 'Zeile darüber geändert');
  Assert.IsFalse(TAtlasSmartIndent.StillValid(mAsked, mAsked, 3, 2), 'Schreibmarke in anderer Zeile');
  Assert.IsFalse(TAtlasSmartIndent.StillValid(mAsked, TAtlasSmartIndentAsked.Create('C:\P\V.pas', 2, '  ',
    '  if A then'), 2, 2), 'andere Datei');
  mAsked := Default(TAtlasSmartIndentAsked);
end;

procedure TAtlasSmartIndentTests.SkipsQuickCommandsAndOtherFiles;
begin
  Assert.IsTrue(TAtlasSmartIndent.Applies('  if A then'));
  Assert.IsFalse(TAtlasSmartIndent.Applies('  /todo'), 'Schnellbefehl');
  Assert.IsTrue(TAtlasSmartIndent.IsSource('C:\P\U.PAS'));
  Assert.IsTrue(TAtlasSmartIndent.IsSource('C:\P\Projekt.dpr'));
  Assert.IsTrue(TAtlasSmartIndent.IsSource('C:\P\Defs.inc'));
  Assert.IsFalse(TAtlasSmartIndent.IsSource('C:\P\Form.dfm'));
  Assert.IsFalse(TAtlasSmartIndent.IsSource('C:\P\Readme.md'));
end;

procedure TAtlasSmartIndentTests.RecognizesTypedBegin;
var
  mAsked: TAtlasSmartIndentAsked;
begin
  Assert.IsTrue(TAtlasSmartIndent.TypedBegin('    begin', 9));
  Assert.IsTrue(TAtlasSmartIndent.TypedBegin('    Begin  ', 9));
  Assert.IsFalse(TAtlasSmartIndent.TypedBegin('    begin', 8), 'Schreibmarke vor dem n');
  Assert.IsFalse(TAtlasSmartIndent.TypedBegin('    begin X', 9), 'mehr in der Zeile');
  Assert.IsFalse(TAtlasSmartIndent.TypedBegin('    begins', 10));
  Assert.IsFalse(TAtlasSmartIndent.TypedBegin('    begi', 8));
  Assert.AreEqual('["file:///C:/P/U.pas",2,{"tabSize":2,"insertSpaces":true},"begin"]',
    TAtlasSmartIndent.Arguments('file:///C:/P/U.pas', 2, 2, True, TAtlasSmartIndent.cBeginMode));
  mAsked := TAtlasSmartIndentAsked.Create('C:\P\U.pas', 2, '    begin', '  if A then');
  Assert.IsTrue(TAtlasSmartIndent.StillTyped(mAsked, mAsked, 2, 9));
  Assert.IsFalse(TAtlasSmartIndent.StillTyped(mAsked, TAtlasSmartIndentAsked.Create('C:\P\U.pas', 2, '    begin;',
    '  if A then'), 2, 10), 'weitergetippt');
  Assert.IsFalse(TAtlasSmartIndent.StillTyped(mAsked, mAsked, 3, 9), 'andere Zeile');
  Assert.IsFalse(TAtlasSmartIndent.StillTyped(mAsked, mAsked, 2, 4), 'Schreibmarke bewegt');
  mAsked := Default(TAtlasSmartIndentAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSmartIndentTests);

end.
