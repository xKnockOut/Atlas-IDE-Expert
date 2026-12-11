unit Atlas.Plugin.Problems.Explanation.Tests;

// „Regel erklären“ (#909, #1755): Katalogtext einer Regel aus der Antwort von atlas.server.settingsCatalog;
// Compilermeldungen nach ihrer Nummer (#54).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasRuleExplanationTests = class
  public
    [Test]
    procedure FindsRuleIgnoringCase;
    [Test]
    procedure MissingRuleOrCatalogIsFalse;
    [Test]
    procedure FindsCompilerMessageByCode;
    [Test]
    procedure MessageCodeFromCodeOrText;
    [Test]
    procedure KeyPrefersMessageCodeThenRule;
    /// <summary>#145: Beispiele für den Hover ohne Leerzeilen am Ende, lange gekürzt.</summary>
    [Test]
    procedure ExampleLinesShortenLongExamples;
    /// <summary>#2618: Antwort von atlas.server.explainCompilerMessage als Erklärung mit Stelle.</summary>
    [Test]
    procedure ReadsTheLocationAnswer;
    [Test]
    procedure LocationAnswerWithoutLocationHasNone;
    [Test]
    procedure UnreadableLocationAnswerIsFalse;
    [Test]
    procedure LocationArgumentsAreOneBasedAndKeepTheLanguage;
    [Test]
    procedure FixPreviewAnswerHasTheShapeOfTheBulkFix;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.Explanation;

const
  cCatalog = '{"rules": [{"id": "no-with", "name": "Kein with"},' +
    ' {"id": "empty-except", "name": "Leerer except-Block", "description": "Fehler werden verschluckt.",' +
    ' "bad": "except end;", "good": "except raise; end;", "experimental": true}],' +
    ' "messages": [{"code": "E2003", "name": "Undeklarierter Bezeichner", "description": "Unbekannt.",' +
    ' "cause": "Unit fehlt in uses.", "bad": "x := 1;", "good": "var x: Integer;",' +
    ' "docWiki": "https://docwiki.embarcadero.com/RADStudio/Athens/e/index.php?search=E2003"}]}';

const
  cLocation = '{"messages": [{"code": "E2010", "file": "U.pas", "line": 231, "known": true,' +
    ' "name": "Inkompatible Typen", "description": "Beschreibung.", "cause": "Ursache.", "bad": "a", "good": "b",' +
    ' "followUpOf": "E2003", "lineNow": 233, "sourceLine": "FOnLine := LogLine;",' +
    ' "pitfalls": [{"id": "const-param", "title": "const-Parameter", "marked": true, "evidence": "LogLine",' +
    ' "reason": "Grund.", "fix": "Parameter ohne const.", "rule": "signature-mismatch"},' +
    ' {"id": "two-ref-types", "title": "Zwei Typen", "marked": false, "reason": "R.", "fix": "F.",' +
    ' "project": true}], "rules": ["signature-mismatch"],' +
    ' "fix": {"title": "const entfernen", "safe": true, "diff": "-a\n+b",' +
    ' "edit": {"changes": {"file:///U.pas": [{"range": {"start": {"line": 230, "character": 0},' +
    ' "end": {"line": 230, "character": 1}}, "newText": "b"}]}}},' +
    ' "docWiki": "https://docwiki.embarcadero.com/x"}], "notes": ["fallen.json: Eintrag ohne id"]}';

function Problem(const ASource, ACode, AMessage: string): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Source := ASource;
  Result.Code := ACode;
  Result.Message := AMessage;
end;

{ TAtlasRuleExplanationTests }

procedure TAtlasRuleExplanationTests.FindsRuleIgnoringCase;
var
  mCatalog: TJSONValue;
  mExplanation: TAtlasRuleExplanation;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalog);
  try
    Assert.IsTrue(TAtlasRuleExplanation.Find(mCatalog, 'Empty-Except', mExplanation));
    Assert.AreEqual('empty-except', mExplanation.Id);
    Assert.AreEqual('Leerer except-Block', mExplanation.Name);
    Assert.AreEqual('Fehler werden verschluckt.', mExplanation.Description);
    Assert.AreEqual('except end;', mExplanation.Bad);
    Assert.AreEqual('except raise; end;', mExplanation.Good);
    Assert.IsTrue(mExplanation.Experimental);
    // Fehlende Felder bleiben leer.
    Assert.IsTrue(TAtlasRuleExplanation.Find(mCatalog, 'no-with', mExplanation));
    Assert.AreEqual('', mExplanation.Bad);
    Assert.IsFalse(mExplanation.Experimental);
  finally
    mCatalog.Free;
  end;
end;

procedure TAtlasRuleExplanationTests.MissingRuleOrCatalogIsFalse;
var
  mCatalog: TJSONValue;
  mExplanation: TAtlasRuleExplanation;
begin
  Assert.IsFalse(TAtlasRuleExplanation.Find(nil, 'no-with', mExplanation), 'ohne Katalog (Server läuft nicht)');
  Assert.AreEqual('', mExplanation.Id);
  mCatalog := TJSONObject.ParseJSONValue(cCatalog);
  try
    Assert.IsFalse(TAtlasRuleExplanation.Find(mCatalog, 'unbekannt', mExplanation));
    Assert.IsFalse(TAtlasRuleExplanation.Find(mCatalog, '', mExplanation), 'Compilermeldung ohne Regel');
  finally
    mCatalog.Free;
  end;
  mCatalog := TJSONObject.ParseJSONValue('{"rules": 1}');
  try
    Assert.IsFalse(TAtlasRuleExplanation.Find(mCatalog, 'no-with', mExplanation), '"rules" keine Liste');
  finally
    mCatalog.Free;
  end;
end;

procedure TAtlasRuleExplanationTests.FindsCompilerMessageByCode;
var
  mCatalog: TJSONValue;
  mExplanation: TAtlasRuleExplanation;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalog);
  try
    Assert.IsTrue(TAtlasRuleExplanation.Find(mCatalog, 'e2003', mExplanation));
    Assert.AreEqual('E2003', mExplanation.Id);
    Assert.AreEqual('Undeklarierter Bezeichner', mExplanation.Name);
    Assert.AreEqual('Unit fehlt in uses.', mExplanation.Cause);
    Assert.AreEqual('var x: Integer;', mExplanation.Good);
    Assert.IsTrue(Pos('search=E2003', mExplanation.DocWiki) > 0);
    // Regeln haben weder Ursache noch DocWiki.
    Assert.IsTrue(TAtlasRuleExplanation.Find(mCatalog, 'empty-except', mExplanation));
    Assert.AreEqual('', mExplanation.Cause);
    Assert.AreEqual('', mExplanation.DocWiki);
    Assert.IsFalse(TAtlasRuleExplanation.Find(mCatalog, 'E2004', mExplanation));
  finally
    mCatalog.Free;
  end;
end;

procedure TAtlasRuleExplanationTests.MessageCodeFromCodeOrText;
begin
  Assert.AreEqual('E2003', TAtlasRuleExplanation.MessageCode(Problem('dcc', 'e2003', 'Undeklarierter Bezeichner')));
  Assert.AreEqual('W1036', TAtlasRuleExplanation.MessageCode(Problem('dcc', '',
    '[dcc32 Warnung] W1036 Variable X ist möglicherweise nicht initialisiert')));
  Assert.AreEqual('E2010', TAtlasRuleExplanation.MessageCode(Problem('IDE', '', 'E2010 Inkompatible Typen')));
  // Teil eines Worts ist keine Nummer.
  Assert.AreEqual('', TAtlasRuleExplanation.MessageCode(Problem('dcc', '', 'Feld XE20031 fehlt')));
  // Regelbefunde haben keine Meldungsnummer, auch wenn der Text eine nennt.
  Assert.AreEqual('', TAtlasRuleExplanation.MessageCode(Problem('Atlas', 'exit-array-literal', 'wie E2010')));
end;

procedure TAtlasRuleExplanationTests.KeyPrefersMessageCodeThenRule;
begin
  Assert.AreEqual('E2003', TAtlasRuleExplanation.Key(Problem('dcc', 'E2003', '')));
  Assert.AreEqual('empty-except', TAtlasRuleExplanation.Key(Problem('Atlas', 'empty-except', '')));
  Assert.AreEqual('', TAtlasRuleExplanation.Key(Problem('dcc', '', 'Fatal: kein Code')));
end;

procedure TAtlasRuleExplanationTests.ReadsTheLocationAnswer;
var
  mAnswer: TJSONValue;
  mExplanation: TAtlasRuleExplanation;
begin
  mAnswer := TJSONObject.ParseJSONValue(cLocation);
  try
    Assert.IsTrue(TAtlasRuleExplanation.FromLocation(mAnswer, mExplanation));
    Assert.AreEqual('E2010', mExplanation.Id);
    Assert.AreEqual('Inkompatible Typen', mExplanation.Name);
    Assert.AreEqual('Ursache.', mExplanation.Cause);
    Assert.AreEqual('U.pas', mExplanation.FileName);
    Assert.AreEqual(231, mExplanation.Line);
    Assert.AreEqual('FOnLine := LogLine;', mExplanation.SourceLine);
    Assert.AreEqual('E2003', mExplanation.FollowUpOf);
    Assert.AreEqual(233, mExplanation.LineNow);
    Assert.AreEqual(2, Integer(Length(mExplanation.Traps)));
    Assert.IsTrue(mExplanation.Traps[0].Marked);
    Assert.AreEqual('signature-mismatch', mExplanation.Traps[0].Rule);
    Assert.AreEqual('LogLine', mExplanation.Traps[0].Evidence);
    Assert.IsFalse(mExplanation.Traps[1].Marked);
    Assert.IsTrue(mExplanation.Traps[1].FromProject);
    Assert.IsTrue(mExplanation.HasMarked);
    Assert.AreEqual(1, Integer(Length(mExplanation.Rules)));
    Assert.AreEqual(1, Integer(Length(mExplanation.Notes)));
    Assert.IsTrue(mExplanation.HasFix);
    Assert.AreEqual('const entfernen', mExplanation.FixTitle);
    Assert.IsTrue(mExplanation.FixEdit.Contains('file:///U.pas'));
    Assert.IsTrue(mExplanation.HasLocation);
  finally
    mAnswer.Free;
  end;
end;

procedure TAtlasRuleExplanationTests.LocationAnswerWithoutLocationHasNone;
var
  mAnswer: TJSONValue;
  mExplanation: TAtlasRuleExplanation;
begin
  mAnswer := TJSONObject.ParseJSONValue('{"messages": [{"code": "E2003", "file": "", "line": 0, "known": true,' +
    ' "name": "N", "pitfalls": [], "rules": []}]}');
  try
    Assert.IsTrue(TAtlasRuleExplanation.FromLocation(mAnswer, mExplanation));
    Assert.IsFalse(mExplanation.HasLocation, 'nur die allgemeine Erklärung');
    Assert.IsFalse(mExplanation.HasFix);
    Assert.IsFalse(mExplanation.HasMarked);
    Assert.AreEqual('', mExplanation.FixPreviewAnswer);
  finally
    mAnswer.Free;
  end;
end;

procedure TAtlasRuleExplanationTests.UnreadableLocationAnswerIsFalse;
var
  mAnswer: TJSONValue;
  mExplanation: TAtlasRuleExplanation;
begin
  Assert.IsFalse(TAtlasRuleExplanation.FromLocation(nil, mExplanation));
  mAnswer := TJSONObject.ParseJSONValue('{"messages": []}');
  try
    Assert.IsFalse(TAtlasRuleExplanation.FromLocation(mAnswer, mExplanation));
  finally
    mAnswer.Free;
  end;
  mAnswer := TJSONObject.ParseJSONValue('[1]');
  try
    Assert.IsFalse(TAtlasRuleExplanation.FromLocation(mAnswer, mExplanation));
  finally
    mAnswer.Free;
  end;
end;

procedure TAtlasRuleExplanationTests.LocationArgumentsAreOneBasedAndKeepTheLanguage;
var
  mProblem: TAtlasProblem;
  mArguments: TJSONValue;
  mMessage: TJSONObject;
begin
  mProblem := Problem('dcc', 'E2003', 'E2003 Undeklarierter Bezeichner: ''Foo''');
  mProblem.StartLine := 6;
  mProblem.StartCharacter := 2;
  mArguments := TJSONObject.ParseJSONValue(TAtlasRuleExplanation.LocationArguments(mProblem, 'C:\P\U.pas', 'de',
    '37.0'));
  try
    Assert.IsTrue(mArguments is TJSONArray);
    Assert.AreEqual('de', TJSONObject(TJSONArray(mArguments).Items[0]).GetValue<string>('language'));
    Assert.AreEqual('37.0', TJSONObject(TJSONArray(mArguments).Items[0]).GetValue<string>('delphiVersion'));
    mMessage := (TJSONObject(TJSONArray(mArguments).Items[0]).GetValue('messages') as TJSONArray).Items[0] as
      TJSONObject;
    Assert.AreEqual('E2003', mMessage.GetValue<string>('code'));
    Assert.AreEqual('C:\P\U.pas', mMessage.GetValue<string>('file'));
    Assert.AreEqual(7, mMessage.GetValue<Integer>('line'));
    Assert.AreEqual(3, mMessage.GetValue<Integer>('column'));
  finally
    mArguments.Free;
  end;
  mArguments := TJSONObject.ParseJSONValue(TAtlasRuleExplanation.LocationArguments(mProblem, 'U.pas', 'en', ''));
  try
    Assert.IsNull(TJSONObject(TJSONArray(mArguments).Items[0]).GetValue('delphiVersion'), 'ohne Version nichts');
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasRuleExplanationTests.FixPreviewAnswerHasTheShapeOfTheBulkFix;
var
  mAnswer: TJSONValue;
  mExplanation: TAtlasRuleExplanation;
  mPreview: TJSONValue;
  mFile: TJSONObject;
begin
  mAnswer := TJSONObject.ParseJSONValue(cLocation);
  try
    Assert.IsTrue(TAtlasRuleExplanation.FromLocation(mAnswer, mExplanation));
  finally
    mAnswer.Free;
  end;
  mPreview := TJSONObject.ParseJSONValue(mExplanation.FixPreviewAnswer);
  try
    Assert.AreEqual('const entfernen', TJSONObject(mPreview).GetValue<string>('summary'));
    mFile := (TJSONObject(mPreview).GetValue('files') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('U.pas', mFile.GetValue<string>('file'));
    Assert.AreEqual(1, mFile.GetValue<Integer>('fixes'));
    Assert.IsFalse(mFile.GetValue<Boolean>('rejected'));
    Assert.IsTrue(mFile.GetValue<string>('diff').Contains('+b'));
    Assert.IsNotNull(mFile.GetValue('edit'));
  finally
    mPreview.Free;
  end;
end;

procedure TAtlasRuleExplanationTests.ExampleLinesShortenLongExamples;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasRuleExplanation.ExampleLines('a' + #13#10 + 'b' + #9 + 'c' + #10 + #10, 8);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('a', mLines[0]);
  Assert.AreEqual('b  c', mLines[1]);
  mLines := TAtlasRuleExplanation.ExampleLines('1' + #10 + '2' + #10 + '3' + #10 + '4' + #10 + '5' + #10 + '6' + #10 +
    '7' + #10 + '8' + #10 + '9' + #10 + '10', 8);
  Assert.AreEqual(8, Integer(Length(mLines)));
  Assert.AreEqual('7', mLines[6]);
  Assert.AreEqual('…', mLines[7]);
  Assert.AreEqual(0, Integer(Length(TAtlasRuleExplanation.ExampleLines('', 8))));
  mLines := TAtlasRuleExplanation.ExampleLines('a' + #10 + #10 + 'b', 2);
  Assert.AreEqual('…', mLines[1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleExplanationTests);

end.
