unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts.Tests;

// Ansichtstexte des Moduls Build-Pipeline (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildPipelineTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Der Zusatz nennt Stufe und Branch nur bei einer Zuordnung nach Branch (#2634).</summary>
    [Test]
    procedure OriginNamesGateAndBranch;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

{ TAtlasBuildPipelineTextsTests }

procedure TAtlasBuildPipelineTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasBuildPipelineTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasBuildPipelineTextId) to High(TAtlasBuildPipelineTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasBuildPipelineTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasBuildPipelineTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasBuildPipelineTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasBuildPipelineTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasBuildPipelineTextId) to High(TAtlasBuildPipelineTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasBuildPipelineTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasBuildPipelineTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasBuildPipelineTextsTests.OriginNamesGateAndBranch;
var
  mSaved: TAtlasLanguage;
  mRules: TAtlasGateBranchRules;
begin
  mSaved := TAtlasStrings.Language;
  try
    mRules := TAtlasGateBranches.Parse('main=block');
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual(' (build.gate = block für Branch main)',
      TAtlasBuildPipelineTexts.Origin(TAtlasGateBranches.Resolve(mRules, 'main', TAtlasBuildGate.Warn)));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual(' (build.gate = block for branch main)',
      TAtlasBuildPipelineTexts.Origin(TAtlasGateBranches.Resolve(mRules, 'main', TAtlasBuildGate.Warn)));
    Assert.AreEqual('', TAtlasBuildPipelineTexts.Origin(TAtlasGateBranches.Resolve(mRules, 'dev', TAtlasBuildGate.Warn)),
      'ohne Zuordnung kein Zusatz');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildPipelineTextsTests);

end.
