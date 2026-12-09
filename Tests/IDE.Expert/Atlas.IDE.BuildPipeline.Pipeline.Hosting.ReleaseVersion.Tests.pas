unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseVersion.Tests;

// Tests der Abfrage der Versionsquelle in der IDE (#2642): Argumente und Antwort des Serverbefehls, Texte zur Herkunft
// und zum Grund, wenn sich die Version nicht bestimmen lässt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasIdeReleaseVersionTests = class
  public
    [Test]
    procedure ReadsServerAnswer;
    [Test]
    procedure NoServerNoLookup;
    [Test]
    procedure OriginNamesConstantOrTag;
    [Test]
    procedure ProblemTextsNameTheReason;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseVersion;

function Resolved(AProblem: TAtlasVersionProblem; AIsTag: Boolean; const AName, ADetail: string): TAtlasResolvedVersion;
begin
  Result := Default(TAtlasResolvedVersion);
  Result.Problem := AProblem;
  Result.IsTag := AIsTag;
  Result.Name := AName;
  Result.Detail := ADetail;
end;

/// <summary>Liest AAnswer als JSON und wertet es wie die Antwort des Servers aus.</summary>
function Answer(const AAnswer: string; out AValue, AError: string): Boolean;
var
  mJson: TJSONValue;
begin
  mJson := TJSONObject.ParseJSONValue(AAnswer);
  try
    Result := TAtlasIdeReleaseVersion.ConstantOfAnswer(mJson, AValue, AError);
  finally
    mJson.Free;
  end;
end;

procedure TAtlasIdeReleaseVersionTests.ReadsServerAnswer;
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
  Assert.IsFalse(TAtlasIdeReleaseVersion.ConstantOfAnswer(nil, mValue, mError), 'ohne Antwort');
end;

procedure TAtlasIdeReleaseVersionTests.NoServerNoLookup;
begin
  Assert.IsFalse(Assigned(TAtlasIdeReleaseVersion.ConstantLookup(nil)));
end;

procedure TAtlasIdeReleaseVersionTests.OriginNamesConstantOrTag;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Konstante App.cVersion',
      TAtlasIdeReleaseVersion.OriginText(Resolved(TAtlasVersionProblem.None, False, 'App.cVersion', '')));
    Assert.AreEqual('Tag v2.0.0',
      TAtlasIdeReleaseVersion.OriginText(Resolved(TAtlasVersionProblem.None, True, 'v2.0.0', '')));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('tag v2.0.0',
      TAtlasIdeReleaseVersion.OriginText(Resolved(TAtlasVersionProblem.None, True, 'v2.0.0', '')));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasIdeReleaseVersionTests.ProblemTextsNameTheReason;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Konstante X nicht im Index',
      TAtlasIdeReleaseVersion.ProblemText(Resolved(TAtlasVersionProblem.ConstantFailed, False, 'App.cX',
      'Konstante X nicht im Index')));
    Assert.IsTrue(TAtlasIdeReleaseVersion.ProblemText(
      Resolved(TAtlasVersionProblem.NoNumber, True, 'nightly', 'nightly')).Contains('„nightly“'));
    Assert.IsTrue(TAtlasIdeReleaseVersion.ProblemText(
      Resolved(TAtlasVersionProblem.ServerMissing, False, 'App.cX', '')).Contains('Server'));
    Assert.IsTrue(TAtlasIdeReleaseVersion.ProblemText(
      Resolved(TAtlasVersionProblem.ConstantFailed, False, 'App.cX', '')).Contains('Server'),
      'ohne Text des Servers: keine Antwort');
    Assert.IsTrue(TAtlasIdeReleaseVersion.ProblemText(
      Resolved(TAtlasVersionProblem.NoTag, True, '', '')).Contains('Tag'));
    Assert.AreEqual('', TAtlasIdeReleaseVersion.ProblemText(Resolved(TAtlasVersionProblem.None, False, '', '')));
    Assert.AreEqual('', TAtlasIdeReleaseVersion.ProblemText(Resolved(TAtlasVersionProblem.NoSource, False, '', '')));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeReleaseVersionTests);

end.
