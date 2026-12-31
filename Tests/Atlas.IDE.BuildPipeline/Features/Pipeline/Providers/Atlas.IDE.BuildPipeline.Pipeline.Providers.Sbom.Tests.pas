unit Atlas.IDE.BuildPipeline.Pipeline.Providers.Sbom.Tests;

// Tests der Abfrage der Stückliste in der IDE (#3617): Argumente und Antwort des Serverbefehls atlas.server.sbom, die
// Arten der Befunde und die Abfrage ohne Server.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasSbomServerTests = class
  public
    [Test]
    procedure ArgumentsNameTargetFormatAndWrite;
    [Test]
    procedure ReadsProblemsOfTheAnswer;
    [Test]
    procedure UnknownKindIsSkipped;
    /// <summary>Schwachstellen und der ausgebliebene Abgleich (#3616) tragen ihre Meldung in detail.</summary>
    [Test]
    procedure VulnerabilitiesCarryTheirText;
    [Test]
    procedure ErrorOrGarbageIsNoAnswer;
    [Test]
    procedure NoServerNoCheck;
    [Test]
    procedure CheckAsksTheServer;
    /// <summary>Der Release-Wächter sagt, dass er die Stückliste nicht prüfen konnte, statt sie wie eine saubere zu
    /// behandeln.</summary>
    [Test]
    procedure UnansweredCheckIsAProblem;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Tests.LspSessionFake,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Sbom,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Sbom;

const
  cAnswer = '{"format":"CycloneDX 1.6","components":11,"file":"C:\\P\\Kasse.cdx.json","written":true,"problems":[' +
    '{"kind":"versionMissing","component":"Spring4D","license":"","pattern":"","file":"C:\\P\\Kasse.dpr","line":12},' +
    '{"kind":"licenseDenied","component":"Abc","license":"GPL-3.0-only","pattern":"GPL-*","file":"","line":0}]}';

function Target: TAtlasSbomTarget;
begin
  Result := Default(TAtlasSbomTarget);
  Result.Project := 'C:\P\Kasse.dproj';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
  Result.Format := 'spdx';
end;

function Server(ASession: TLspSession): IAtlasSbomServer;
begin
  Result := TAtlasSbomServer.Create(TAtlasLspSessionFake.Running(ASession));
end;

/// <summary>Abfrage ohne Schreiben über ASession.</summary>
function CheckWith(ASession: TLspSession; out AAnswer: TAtlasSbomAnswer): Boolean;
var
  mServer: TAtlasSbomServer;
begin
  mServer := TAtlasSbomServer.Create(TAtlasLspSessionFake.Running(ASession));
  try
    Result := mServer.Check(Target, AAnswer);
  finally
    mServer.Free;
  end;
end;

procedure TAtlasSbomServerTests.ArgumentsNameTargetFormatAndWrite;
var
  mJson: TJSONValue;
  mObject: TJSONObject;
begin
  mJson := TJSONObject.ParseJSONValue(Server(nil).ArgumentsJson(Target, True));
  try
    Assert.IsTrue(mJson is TJSONArray);
    mObject := (mJson as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('C:\P\Kasse.dproj', mObject.GetValue<string>('project'));
    Assert.AreEqual('Release', mObject.GetValue<string>('config'));
    Assert.AreEqual('Win64', mObject.GetValue<string>('platform'));
    Assert.AreEqual('spdx', mObject.GetValue<string>('format'));
    Assert.IsTrue(mObject.GetValue<Boolean>('write'));
  finally
    mJson.Free;
  end;
  mJson := TJSONObject.ParseJSONValue(Server(nil).ArgumentsJson(Target, False));
  try
    Assert.IsFalse(TJsonRead.Flag((mJson as TJSONArray).Items[0] as TJSONObject, 'write'));
  finally
    mJson.Free;
  end;
end;

procedure TAtlasSbomServerTests.ReadsProblemsOfTheAnswer;
var
  mAnswer: TAtlasSbomAnswer;
begin
  Assert.IsTrue(Server(nil).AnswerOfText(cAnswer, mAnswer));
  Assert.AreEqual('CycloneDX 1.6', mAnswer.Format);
  Assert.AreEqual(11, mAnswer.Components);
  Assert.AreEqual('C:\P\Kasse.cdx.json', mAnswer.FileName);
  Assert.IsTrue(mAnswer.Written);
  Assert.AreEqual(2, Integer(Length(mAnswer.Problems)));
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.VersionMissing, mAnswer.Problems[0].Kind);
  Assert.AreEqual('Spring4D', mAnswer.Problems[0].Component);
  Assert.AreEqual('C:\P\Kasse.dpr', mAnswer.Problems[0].FileName);
  Assert.AreEqual(12, mAnswer.Problems[0].Line);
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.LicenseDenied, mAnswer.Problems[1].Kind);
  Assert.AreEqual('GPL-3.0-only', mAnswer.Problems[1].License);
  Assert.AreEqual('GPL-*', mAnswer.Problems[1].Pattern);
  Assert.AreEqual(0, mAnswer.Problems[1].Line, 'ohne uses-Eintrag keine Zeile');
end;

procedure TAtlasSbomServerTests.UnknownKindIsSkipped;
var
  mAnswer: TAtlasSbomAnswer;
  mKind: TAtlasReleaseSbomKind;
begin
  Assert.IsTrue(Server(nil).AnswerOfText('{"components":1,"problems":[{"kind":"neu","component":"X"},' +
    '{"kind":"LICENSEREVIEW","component":"Y"}]}', mAnswer));
  Assert.AreEqual(1, Integer(Length(mAnswer.Problems)));
  Assert.AreEqual('Y', mAnswer.Problems[0].Component);
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.LicenseReview, mAnswer.Problems[0].Kind);
  Assert.IsTrue(TAtlasSbomServer.TryKind('licenseMissing', mKind));
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.LicenseMissing, mKind);
  Assert.IsFalse(TAtlasSbomServer.TryKind('', mKind));
end;

procedure TAtlasSbomServerTests.VulnerabilitiesCarryTheirText;
var
  mAnswer: TAtlasSbomAnswer;
begin
  Assert.IsTrue(Server(nil).AnswerOfText('{"components":2,"problems":[{"kind":"vulnerability",' +
    '"component":"libeay32.dll","detail":"libeay32.dll: CVE-2023-0286","file":"C:\\P\\Kasse.dpr","line":7},' +
    '{"kind":"vulnerabilitiesUnchecked","detail":"kein Netz"}]}', mAnswer));
  Assert.AreEqual(2, Integer(Length(mAnswer.Problems)));
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.Vulnerability, mAnswer.Problems[0].Kind);
  Assert.AreEqual('libeay32.dll: CVE-2023-0286', mAnswer.Problems[0].Detail);
  Assert.AreEqual(7, mAnswer.Problems[0].Line);
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.VulnerabilitiesUnchecked, mAnswer.Problems[1].Kind);
  Assert.AreEqual('kein Netz', mAnswer.Problems[1].Detail);
end;

procedure TAtlasSbomServerTests.ErrorOrGarbageIsNoAnswer;
var
  mAnswer: TAtlasSbomAnswer;
begin
  Assert.IsFalse(Server(nil).AnswerOfText('{"error":"kein Projekt"}', mAnswer));
  Assert.IsFalse(Server(nil).AnswerOfText('kein json', mAnswer));
  Assert.IsFalse(Server(nil).AnswerOfText('', mAnswer));
  Assert.IsFalse(Server(nil).AnswerOfText('[1]', mAnswer));
end;

procedure TAtlasSbomServerTests.NoServerNoCheck;
var
  mAnswer: TAtlasSbomAnswer;
begin
  Assert.IsFalse(CheckWith(nil, mAnswer));
  Assert.AreEqual(0, Integer(Length(mAnswer.Problems)));
end;

procedure TAtlasSbomServerTests.CheckAsksTheServer;
var
  mFake: TAtlasLspSessionFake;
  mAnswer: TAtlasSbomAnswer;
begin
  mFake := TAtlasLspSessionFake.Create('"result":' + cAnswer);
  try
    Assert.IsTrue(CheckWith(mFake.Session, mAnswer));
    Assert.AreEqual(2, Integer(Length(mAnswer.Problems)));
    Assert.IsTrue(mFake.Sent.Contains('Kasse.dproj'), 'Projekt als Argument');
    Assert.IsFalse(mFake.Sent.Contains('"write"'), 'Prüfung schreibt keine Datei');
  finally
    mFake.Free;
  end;
  mFake := TAtlasLspSessionFake.Create('"error":{"code":-32603,"message":"kaputt"}');
  try
    Assert.IsFalse(CheckWith(mFake.Session, mAnswer));
  finally
    mFake.Free;
  end;
end;

/// <summary>Befunde des Release-Wächters, wenn der Server AReply antwortet.</summary>
function ProblemsWith(const AReply: string): TArray<TAtlasReleaseSbomProblem>;
var
  mFake: TAtlasLspSessionFake;
begin
  mFake := TAtlasLspSessionFake.Create(AReply);
  try
    Result := Server(mFake.Session).Problems(Target);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasSbomServerTests.UnansweredCheckIsAProblem;
var
  mProblems: TArray<TAtlasReleaseSbomProblem>;
begin
  Assert.AreEqual(2, Integer(Length(ProblemsWith('"result":' + cAnswer))), 'Befunde des Servers');
  Assert.AreEqual(0, Integer(Length(ProblemsWith('"result":{"components":1,"problems":[]}'))), 'nichts zu melden');
  mProblems := ProblemsWith('"error":{"code":-32603,"message":"kaputt"}');
  Assert.AreEqual(1, Integer(Length(mProblems)), 'Fehler oder Zeitlimit');
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.NotChecked, mProblems[0].Kind);
  mProblems := ProblemsWith('"result":{"error":"kein Projekt"}');
  Assert.AreEqual(1, Integer(Length(mProblems)), 'Fehlertext statt Stückliste');
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.NotChecked, mProblems[0].Kind);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSbomServerTests);

end.
