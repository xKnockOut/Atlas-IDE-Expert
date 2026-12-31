unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseVersionTexts.Tests;

// Tests der Texte zur Versionsquelle (#2642): Herkunft der Version und Grund, wenn sie sich nicht bestimmen lässt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasReleaseVersionTextsTests = class
  public
    [Test]
    procedure OriginNamesConstantOrTag;
    [Test]
    procedure ProblemTextsNameTheReason;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseVersionTexts;

function Resolved(AProblem: TAtlasVersionProblem; AIsTag: Boolean; const AName, ADetail: string): TAtlasResolvedVersion;
begin
  Result := Default(TAtlasResolvedVersion);
  Result.Problem := AProblem;
  Result.IsTag := AIsTag;
  Result.Name := AName;
  Result.Detail := ADetail;
end;

procedure TAtlasReleaseVersionTextsTests.OriginNamesConstantOrTag;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Konstante App.cVersion',
      TAtlasReleaseVersionTexts.OriginText(Resolved(TAtlasVersionProblem.None, False, 'App.cVersion', '')));
    Assert.AreEqual('Tag v2.0.0',
      TAtlasReleaseVersionTexts.OriginText(Resolved(TAtlasVersionProblem.None, True, 'v2.0.0', '')));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('tag v2.0.0',
      TAtlasReleaseVersionTexts.OriginText(Resolved(TAtlasVersionProblem.None, True, 'v2.0.0', '')));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasReleaseVersionTextsTests.ProblemTextsNameTheReason;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Konstante X nicht im Index',
      TAtlasReleaseVersionTexts.ProblemText(Resolved(TAtlasVersionProblem.ConstantFailed, False, 'App.cX',
      'Konstante X nicht im Index')));
    Assert.IsTrue(TAtlasReleaseVersionTexts.ProblemText(
      Resolved(TAtlasVersionProblem.NoNumber, True, 'nightly', 'nightly')).Contains('„nightly“'));
    Assert.IsTrue(TAtlasReleaseVersionTexts.ProblemText(
      Resolved(TAtlasVersionProblem.ServerMissing, False, 'App.cX', '')).Contains('Server'));
    Assert.IsTrue(TAtlasReleaseVersionTexts.ProblemText(
      Resolved(TAtlasVersionProblem.ConstantFailed, False, 'App.cX', '')).Contains('Server'),
      'ohne Text des Servers: keine Antwort');
    Assert.IsTrue(TAtlasReleaseVersionTexts.ProblemText(
      Resolved(TAtlasVersionProblem.NoTag, True, '', '')).Contains('Tag'));
    Assert.AreEqual('', TAtlasReleaseVersionTexts.ProblemText(Resolved(TAtlasVersionProblem.None, False, '', '')));
    Assert.AreEqual('', TAtlasReleaseVersionTexts.ProblemText(Resolved(TAtlasVersionProblem.NoSource, False, '', '')));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasReleaseVersionTextsTests);

end.
