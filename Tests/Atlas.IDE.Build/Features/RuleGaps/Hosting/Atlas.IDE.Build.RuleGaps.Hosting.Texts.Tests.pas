unit Atlas.IDE.Build.RuleGaps.Hosting.Texts.Tests;

// Texte: Dialog „Atlas-Regellücken“ (#3933). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Texte mit Platzhaltern (%s, %d) bleiben nach Format lesbar.</summary>
    [Test]
    procedure PlaceholdersFormat;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts;

procedure TAtlasRuleGapTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasRuleGapTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasRuleGapTextId) to High(TAtlasRuleGapTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasRuleGapStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasRuleGapStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasRuleGapTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasRuleGapTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasRuleGapTextId) to High(TAtlasRuleGapTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasRuleGapStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasRuleGapStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasRuleGapTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Messages without a matching Atlas finding: 5 from 2 Delphi builds, codes: 3.',
      TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Summary, [5, 2, 3]));
    Assert.AreEqual('Unit1.pas, line 12', TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Place, ['Unit1.pas', 12]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

end.
