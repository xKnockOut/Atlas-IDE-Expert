unit Atlas.Plugin.Status.Strings.Tests;

// Texte des Features Statusfenster: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasStatusStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Befund-Cache (#3957): nur die Gründe, die vorkamen; '' ohne Cache.</summary>
    [Test]
    procedure FindingsCacheNamesTheReasons;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.Plugin.Status.Server,
  Atlas.Plugin.Status.Strings;

{ TAtlasStatusStringsTests }

procedure TAtlasStatusStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasStatusTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasStatusTextId) to High(TAtlasStatusTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasStatusStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasStatusStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasStatusTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasStatusStringsTests.FindingsCacheNamesTheReasons;
var
  mCache: TAtlasServerFindingsCache;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mCache := Default(TAtlasServerFindingsCache);
    Assert.AreEqual('', TAtlasStatusStrings.FindingsCache(mCache), 'ohne Cache');
    mCache.Reused := 780;
    Assert.AreEqual('Befund-Cache: 780 Dateien übernommen · 0 nur mit projektweiten Regeln geprüft · 0 ganz geprüft',
      TAtlasStatusStrings.FindingsCache(mCache));
    mCache.ProjectRules := 7;
    mCache.Checked := 3;
    mCache.Reasons[TAtlasServerCheckReason.Changed] := 1;
    mCache.Reasons[TAtlasServerCheckReason.UsedUnitChanged] := 2;
    Assert.AreEqual('Befund-Cache: 780 Dateien übernommen · 7 nur mit projektweiten Regeln geprüft · 3 ganz geprüft ' +
      '(geändert 1, verwendete Unit geändert 2)', TAtlasStatusStrings.FindingsCache(mCache));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStatusStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasStatusTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasStatusTextId) to High(TAtlasStatusTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasStatusStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasStatusStrings.Text(mId) then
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
  TDUnitX.RegisterTestFixture(TAtlasStatusStringsTests);

end.
