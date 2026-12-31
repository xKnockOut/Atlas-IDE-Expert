unit Lsp.Adapters.CompilerExplain.Tests;

// Tests für den Befehl atlas.server.explainCompilerMessage (#2618): Argumente, Sprache, Fallenkatalog des Projekts mit
// Hinweisen, Korrektur samt WorkspaceEdit, Fehler ohne Meldung, und dass er dieselben Inhalte liefert wie das
// MCP-Werkzeug (gleiche JSON-Form ohne das Edit).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspCompilerExplainTests = class
  public
    [Test]
    procedure ExplainsOneMessageFromFlatArguments;
    [Test]
    procedure ExplainsSeveralMessagesAndLanguage;
    [Test]
    procedure ProjectTrapsAndNotesComeFromTheCatalogOfTheFile;
    [Test]
    procedure SafeFixBringsAWorkspaceEdit;
    [Test]
    procedure WorksWithoutAnyService;
    [Test]
    procedure WithoutMessageTheCommandFails;
    [Test]
    procedure AnswerHasTheSameContentAsTheMcpJson;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  // Inline-Funktionen von TJSONArray und TJSONObject (H2443).
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.ExplainJson,
  Atlas.Common.Compiler.TrapCatalog,
  Lsp.Adapters.CompilerExplain;

const
  cFile = 'Source/Ref.Daten.pas';
  cUnit = 'unit Ref.Daten;'#10#10'implementation'#10#10'procedure Warte;'#10'begin'#10'  Altlast.Load(A);'#10'end;'#10#10'end.'#10;
  cTrapJson =
    '{"traps": [{"id": "altlast", "codes": ["E2003"], "names": ["Altlast"], "line": ["Altlast."],' +
    ' "title": {"de": "Altlast fehlt", "en": "Legacy missing"}, "reason": "Die Unit Altlast fehlt in uses.",' +
    ' "fix": "Unit Altlast aufnehmen."}, {"id": "kaputt"}]}';

function Services: TLspCompilerExplainServices;
begin
  Result := Default(TLspCompilerExplainServices);
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AFileName = cFile;
      AText := '';
      if Result then
      begin
        AText := cUnit;
      end;
    end;
end;

function Arguments(const AJson: string): TJSONArray;
begin
  Result := TJSONObject.ParseJSONValue('[' + AJson + ']') as TJSONArray;
end;

function Run(const AServices: TLspCompilerExplainServices; const AJson: string): TJSONObject;
var
  mCommand: TLspCompilerExplain;
  mArguments: TJSONArray;
begin
  mCommand := TLspCompilerExplain.Create(AServices);
  mArguments := Arguments(AJson);
  try
    Result := mCommand.Execute(mArguments) as TJSONObject;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

function First(const AAnswer: TJSONObject): TJSONObject;
begin
  Result := (AAnswer.GetValue('messages') as TJSONArray).Items[0] as TJSONObject;
end;

procedure TLspCompilerExplainTests.ExplainsOneMessageFromFlatArguments;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(Services, '{"code": "E2003", "message": "Undeclared identifier: ''Altlast''", "file": "' + cFile +
    '", "line": 7, "language": "en"}');
  try
    Assert.AreEqual('E2003', First(mAnswer).GetValue<string>('code'));
    Assert.AreEqual(cFile, First(mAnswer).GetValue<string>('file'));
    Assert.AreEqual('Altlast.Load(A);', First(mAnswer).GetValue<string>('sourceLine'));
    Assert.IsTrue(First(mAnswer).GetValue<Boolean>('known'));
    Assert.IsNull(mAnswer.GetValue('notes'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspCompilerExplainTests.ExplainsSeveralMessagesAndLanguage;
var
  mGerman, mEnglish: TJSONObject;
begin
  mGerman := Run(Services, '{"messages": [{"code": "E2003", "file": "' + cFile + '", "line": 7},' +
    ' {"code": "E2250", "file": "' + cFile + '", "line": 7}], "language": "de"}');
  mEnglish := Run(Services, '{"messages": [{"code": "E2003", "file": "' + cFile + '", "line": 7}], "language": "en"}');
  try
    Assert.AreEqual(2, (mGerman.GetValue('messages') as TJSONArray).Count);
    Assert.AreEqual('E2250', ((mGerman.GetValue('messages') as TJSONArray).Items[1] as TJSONObject).GetValue<string>('code'));
    Assert.AreNotEqual(First(mGerman).GetValue<string>('name'), First(mEnglish).GetValue<string>('name'),
      'Name des Katalogeintrags je Sprache');
  finally
    mGerman.Free;
    mEnglish.Free;
  end;
end;

procedure TLspCompilerExplainTests.ProjectTrapsAndNotesComeFromTheCatalogOfTheFile;
var
  mServices: TLspCompilerExplainServices;
  mAsked: string;
  mAnswer: TJSONObject;
  mTraps: TJSONArray;
begin
  mAsked := '';
  mServices := Services;
  mServices.TrapsFor :=
    function(const AFileName: string): TProjectTrapCatalog
    begin
      mAsked := AFileName;
      Result := TProjectTrapCatalogs.Parse(cTrapJson, 'fallen.json');
    end;
  mAnswer := Run(mServices, '{"code": "E2003", "message": "Undeclared identifier: ''Altlast''", "file": "' + cFile +
    '", "line": 7, "language": "de"}');
  try
    Assert.AreEqual(cFile, mAsked);
    mTraps := First(mAnswer).GetValue('pitfalls') as TJSONArray;
    Assert.AreEqual('altlast', (mTraps.Items[0] as TJSONObject).GetValue<string>('id'));
    Assert.IsTrue((mTraps.Items[0] as TJSONObject).GetValue<Boolean>('marked'));
    Assert.IsTrue((mTraps.Items[0] as TJSONObject).GetValue<Boolean>('project'));
    Assert.AreEqual(1, (mAnswer.GetValue('notes') as TJSONArray).Count, 'Eintrag ohne Pflichtfelder gibt einen Hinweis');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspCompilerExplainTests.SafeFixBringsAWorkspaceEdit;
var
  mServices: TLspCompilerExplainServices;
  mAnswer: TJSONObject;
  mFix: TJSONObject;
begin
  mServices := Services;
  mServices.Fixes :=
    function(const AText: string; const AQuery: TCompilerFixQuery): TArray<TCompilerSafeFix>
    begin
      Result := nil;
      SetLength(Result, 1);
      Result[0].Title := 'Altlast ersetzen';
      Result[0].Edits := [TTextEdit.Create(TTextRange.Create(AQuery.Line, 2, AQuery.Line, 9), 'Neu')];
      Result[0].Preferred := True;
    end;
  mAnswer := Run(mServices, '{"code": "E2003", "file": "' + cFile + '", "line": 7, "column": 3}');
  try
    mFix := First(mAnswer).GetValue('fix') as TJSONObject;
    Assert.IsNotNull(mFix);
    Assert.AreEqual('Altlast ersetzen', mFix.GetValue<string>('title'));
    Assert.IsNotNull(mFix.GetValue('edit'), 'der Befehl liefert das WorkspaceEdit für das Plugin');
    Assert.IsTrue(mFix.GetValue<string>('diff').Contains('Neu'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspCompilerExplainTests.WorksWithoutAnyService;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(Default(TLspCompilerExplainServices), '{"code": "E2003", "file": "x.pas", "line": 3}');
  try
    Assert.AreEqual('E2003', First(mAnswer).GetValue<string>('code'));
    Assert.IsNull(First(mAnswer).GetValue('sourceLine'));
    Assert.IsNull(First(mAnswer).GetValue('fix'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspCompilerExplainTests.WithoutMessageTheCommandFails;
var
  mCommand: TLspCompilerExplain;
  mArguments: TJSONArray;
begin
  mCommand := TLspCompilerExplain.Create(Services);
  try
    Assert.WillRaise(
      procedure
      begin
        mCommand.Execute(nil).Free;
      end, EJsonRpcError);
    mArguments := Arguments('{"file": "x.pas"}');
    try
      Assert.WillRaise(
        procedure
        begin
          mCommand.Execute(mArguments).Free;
        end, EJsonRpcError);
    finally
      mArguments.Free;
    end;
  finally
    mCommand.Free;
  end;
end;

procedure TLspCompilerExplainTests.AnswerHasTheSameContentAsTheMcpJson;
const
  cMessage = '{"code": "E2003", "message": "Undeclared identifier: ''Altlast''", "file": "' + cFile + '", "line": 7}';
var
  mAnswer: TJSONObject;
  mArguments: TJSONArray;
  mRequest: TCompilerExplainRequest;
  mMcp: TJSONObject;
begin
  mAnswer := Run(Services, cMessage);
  mArguments := Arguments(cMessage);
  try
    mRequest := TCompilerExplainRequest.Create(TCompilerExplainJson.MessagesOf(mArguments.Items[0] as TJSONObject),
      TAtlasLocale.Language);
    mRequest.ReadText := Services.ReadText;
    mMcp := TCompilerExplainJson.Answer(TCompilerExplainer.Explain(mRequest), nil, False);
    try
      Assert.AreEqual(First(mMcp).ToJSON, First(mAnswer).ToJSON,
        'Befehl und MCP-Werkzeug liefern dieselbe Erklärung');
    finally
      mMcp.Free;
    end;
  finally
    mArguments.Free;
    mAnswer.Free;
  end;
end;

end.
