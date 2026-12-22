/// <summary>Ansichtstexte des Fensters „Atlas-Branches“ (#2586): jede Kennung in beiden Sprachen, gleiche
/// Platzhalter.</summary>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasBranchOverviewTexts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchOverviewTextsTests = class
  public
    /// <summary>Jeder Text ist in beiden Sprachen da und hat dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Ein Wechsel der Sprache in Base gilt sofort.</summary>
    [Test]
    procedure FollowsLanguageOfBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Texts;

{ TAtlasBranchOverviewTextsTests }

procedure TAtlasBranchOverviewTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasBranchOverviewTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasBranchOverviewTextId) to High(TAtlasBranchOverviewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasBranchOverviewTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasBranchOverviewTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasBranchOverviewTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasBranchOverviewTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasBranchOverviewTextId) to High(TAtlasBranchOverviewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasBranchOverviewTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasBranchOverviewTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchOverviewTextsTests);

end.
