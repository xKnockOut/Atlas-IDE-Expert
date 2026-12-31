unit Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseConstant.Tests;

// Tests der Abfrage der Versionskonstanten beim Server (#2642): Argumente und Antwort des Serverbefehls, ohne laufenden
// Server.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasReleaseConstantTests = class
  public
    [Test]
    procedure ReadsServerAnswer;
    [Test]
    procedure NoServerNoLookup;
    [Test]
    procedure LookupAsksTheServerForTheConstant;
    [Test]
    procedure LookupReportsErrorsAndMissingAnswers;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Tests.LspSessionFake,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseConstant;

function Constant(ASession: TLspSession): IAtlasReleaseConstant;
begin
  Result := TAtlasReleaseConstant.Create(TAtlasLspSessionFake.Running(ASession));
end;

/// <summary>Liest AAnswer als JSON und wertet es wie die Antwort des Servers aus.</summary>
function Answer(const AAnswer: string; out AValue, AError: string): Boolean;
var
  mJson: TJSONValue;
begin
  mJson := TJSONObject.ParseJSONValue(AAnswer);
  try
    Result := TAtlasReleaseConstant.ConstantOfAnswer(mJson, AValue, AError);
  finally
    mJson.Free;
  end;
end;

procedure TAtlasReleaseConstantTests.ReadsServerAnswer;
var
  mValue, mError: string;
begin
  Assert.IsTrue(Answer('{"found":true,"value":"1.2.3","constant":"A.B"}', mValue, mError));
  Assert.AreEqual('1.2.3', mValue);
  Assert.IsFalse(Answer('{"found":false,"error":"nicht im Index"}', mValue, mError));
  Assert.AreEqual('nicht im Index', mError);
  Assert.AreEqual('', mValue);
  Assert.IsFalse(Answer('kein json', mValue, mError));
  Assert.IsFalse(Answer('', mValue, mError));
  Assert.IsFalse(Answer('{"found":true}', mValue, mError), 'ohne Wert');
  Assert.IsFalse(TAtlasReleaseConstant.ConstantOfAnswer(nil, mValue, mError), 'ohne Antwort');
end;

procedure TAtlasReleaseConstantTests.NoServerNoLookup;
begin
  Assert.IsFalse(Assigned(Constant(nil).Lookup()));
end;

procedure TAtlasReleaseConstantTests.LookupAsksTheServerForTheConstant;
var
  mFake: TAtlasLspSessionFake;
  mLookup: TAtlasVersionConstantFunc;
  mValue, mError: string;
begin
  mFake := TAtlasLspSessionFake.Create('"result":{"found":true,"value":"1.2.3"}');
  try
    mLookup := Constant(mFake.Session).Lookup();
    Assert.IsTrue(mLookup('App.cVersion', mValue, mError));
    Assert.AreEqual('1.2.3', mValue);
    Assert.IsTrue(mFake.Sent.Contains(TAtlasReleaseConstant.cCommand), 'Befehl');
    Assert.IsTrue(mFake.Sent.Contains('App.cVersion'), 'Argument ist der Pfad der Konstanten');
  finally
    mLookup := nil;
    mFake.Free;
  end;
end;

procedure TAtlasReleaseConstantTests.LookupReportsErrorsAndMissingAnswers;
var
  mFake: TAtlasLspSessionFake;
  mLookup: TAtlasVersionConstantFunc;
  mValue, mError: string;
begin
  mFake := TAtlasLspSessionFake.Create('"result":{"found":false,"error":"nicht im Index"}');
  try
    mLookup := Constant(mFake.Session).Lookup();
    Assert.IsFalse(mLookup('App.cX', mValue, mError));
    Assert.AreEqual('nicht im Index', mError);
    Assert.AreEqual('', mValue);
  finally
    mLookup := nil;
    mFake.Free;
  end;
  mFake := TAtlasLspSessionFake.Create('"error":{"code":-32603,"message":"kaputt"}');
  try
    mLookup := Constant(mFake.Session).Lookup();
    Assert.IsFalse(mLookup('App.cX', mValue, mError), 'Fehlerantwort: keine Version, der Build läuft weiter');
    Assert.AreEqual('', mValue);
  finally
    mLookup := nil;
    mFake.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasReleaseConstantTests);

end.
