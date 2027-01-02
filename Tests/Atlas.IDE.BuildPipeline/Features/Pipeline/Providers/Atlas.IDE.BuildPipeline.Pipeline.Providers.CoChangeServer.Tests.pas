unit Atlas.IDE.BuildPipeline.Pipeline.Providers.CoChangeServer.Tests;

// Tests der Abfrage fehlender Begleitänderungen beim Server (#3921): Antwort des Befehls als Befunde der Prüfung vor
// dem Compile, Fehlerantworten und die Frage über eine nachgestellte Sitzung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasCoChangeServerTests = class
  public
    /// <summary>Jede Diagnose wird ein Befund an ihrer Datei, mit Regel, Schweregrad und Text.</summary>
    [Test]
    procedure AnswerListsFindingsWithFile;
    /// <summary>Ohne Arbeitskopie: keine Befunde, aber der Grund.</summary>
    [Test]
    procedure AnswerCarriesTheReason;
    /// <summary>Ob es Regeln gibt, sagt „rules“; Grund oder Befunde eines älteren Servers belegen sie auch
    /// (#4320).</summary>
    [Test]
    procedure AnswerSaysWhetherRulesExist;
    /// <summary>Ungespeicherte Dateien gehen mit, ohne sie bleibt die Anfrage wie bisher (#4320).</summary>
    [Test]
    procedure QuerySendsUnsavedFiles;
    /// <summary>Fehler des Servers, unlesbare oder fehlende Antwort: keine Prüfung.</summary>
    [Test]
    procedure ErrorOrJunkMeansNoCheck;
    /// <summary>Ohne Sitzung wird nichts gefragt; mit Sitzung geht die Projektdatei an den Befehl.</summary>
    [Test]
    procedure QueryAsksTheServer;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Tests.LspSessionFake,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.CoChangeServer;

function Server(ASession: TLspSession): IAtlasCoChangeServer;
begin
  Result := TAtlasCoChangeServer.Create(TAtlasLspSessionFake.Running(ASession));
end;

/// <summary>Liest AText als JSON und wertet es wie die Antwort des Servers aus.</summary>
function Answer(const AText: string; out AAnswer: TAtlasGateCoChangeAnswer): Boolean;
var
  mJson: TJSONValue;
begin
  mJson := TJSONObject.ParseJSONValue(AText);
  try
    Result := TAtlasCoChangeServer.ReadAnswer(mJson, AAnswer);
  finally
    mJson.Free;
  end;
end;

procedure TAtlasCoChangeServerTests.AnswerListsFindingsWithFile;
var
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  Assert.IsTrue(Answer('{"files":[{"file":"C:\\P\\README.md","diagnostics":[' +
    '{"severity":2,"code":"co-change-missing","source":"Atlas","message":"README_DE.md fehlt"},' +
    '{"severity":1,"code":"co-change-missing","source":"Atlas","message":"CHANGELOG.md fehlt"}]},' +
    '{"file":"C:\\P\\A.pas","diagnostics":[{"severity":2,"message":"docs fehlt"}]}]}', mAnswer));
  Assert.AreEqual(3, Integer(Length(mAnswer.Findings)));
  Assert.AreEqual('C:\P\README.md', mAnswer.Findings[0].FileName);
  Assert.AreEqual('co-change-missing', mAnswer.Findings[0].Problem.Code);
  Assert.AreEqual('README_DE.md fehlt', mAnswer.Findings[0].Problem.Message);
  Assert.AreEqual(Ord(TAtlasProblemSeverity.Warning), Ord(mAnswer.Findings[0].Problem.Severity));
  Assert.AreEqual(Ord(TAtlasProblemSeverity.Error), Ord(mAnswer.Findings[1].Problem.Severity));
  Assert.AreEqual('C:\P\A.pas', mAnswer.Findings[2].FileName);
  Assert.AreEqual('', mAnswer.Note);
end;

procedure TAtlasCoChangeServerTests.AnswerCarriesTheReason;
var
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  Assert.IsTrue(Answer('{"files":[],"note":"keine Arbeitskopie"}', mAnswer));
  Assert.AreEqual(0, Integer(Length(mAnswer.Findings)));
  Assert.AreEqual('keine Arbeitskopie', mAnswer.Note);
end;

procedure TAtlasCoChangeServerTests.AnswerSaysWhetherRulesExist;
var
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  Assert.IsTrue(Answer('{"files":[],"rules":true}', mAnswer));
  Assert.IsTrue(mAnswer.HasRules);
  Assert.IsTrue(Answer('{"files":[]}', mAnswer));
  Assert.IsFalse(mAnswer.HasRules, 'ohne Regeln');
  Assert.IsTrue(Answer('{"files":[],"note":"svn fehlt"}', mAnswer));
  Assert.IsTrue(mAnswer.HasRules, 'Grund');
  Assert.IsTrue(Answer('{"files":[{"file":"A.pas","diagnostics":[{"severity":2,"message":"fehlt"}]}]}', mAnswer));
  Assert.IsTrue(mAnswer.HasRules, 'Befund');
end;

procedure TAtlasCoChangeServerTests.QuerySendsUnsavedFiles;
var
  mFake: TAtlasLspSessionFake;
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  mFake := TAtlasLspSessionFake.Create('"result":{"files":[]}');
  try
    Server(mFake.Session).Query('K.dproj', TArray<string>.Create('A.md', 'B.pas'), 300, mAnswer);
    Assert.Contains(mFake.Sent, '"unsaved":["A.md","B.pas"]');
    Server(mFake.Session).Query('K.dproj', nil, 300, mAnswer);
    Assert.DoesNotContain(mFake.Sent, 'unsaved');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasCoChangeServerTests.ErrorOrJunkMeansNoCheck;
var
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  Assert.IsFalse(Answer('{"error":"Keine Projektdatei angegeben"}', mAnswer));
  Assert.IsFalse(Answer('kein json', mAnswer));
  Assert.IsFalse(TAtlasCoChangeServer.ReadAnswer(nil, mAnswer));
  Assert.AreEqual(0, Integer(Length(mAnswer.Findings)));
end;

procedure TAtlasCoChangeServerTests.QueryAsksTheServer;
var
  mFake: TAtlasLspSessionFake;
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  Assert.IsFalse(Server(nil).Query('K.dproj', nil, 300, mAnswer));
  mFake := TAtlasLspSessionFake.Create('"result":{"files":[],"note":"svn fehlt"}');
  try
    Assert.IsTrue(Server(mFake.Session).Query('K.dproj', nil, 300, mAnswer));
    Assert.AreEqual('svn fehlt', mAnswer.Note);
    Assert.IsTrue(mFake.Sent.Contains(TAtlasCoChangeServer.cCommand), 'Befehl');
    Assert.IsTrue(mFake.Sent.Contains('K.dproj'), 'Projekt als Argument');
  finally
    mFake.Free;
  end;
  mFake := TAtlasLspSessionFake.Create('"error":{"code":-32603,"message":"kaputt"}');
  try
    Assert.IsFalse(Server(mFake.Session).Query('K.dproj', nil, 300, mAnswer));
  finally
    mFake.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCoChangeServerTests);

end.
