unit Atlas.IDE.Designer.Shell.Texts.Tests;

// Texte der Shell des Designers (#3093): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerShellTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure TextInIgnoresCurrentLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Designer.Shell.Texts;

{ TAtlasDesignerShellTextsTests }

procedure TAtlasDesignerShellTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasDesignerShellTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasDesignerShellTextId) to High(TAtlasDesignerShellTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerShellTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasDesignerShellTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasDesignerShellTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasDesignerShellTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasDesignerShellTextId) to High(TAtlasDesignerShellTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerShellTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasDesignerShellTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasDesignerShellTextsTests.TextInIgnoresCurrentLanguage;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Event Map', TAtlasDesignerShellTexts.TextIn(TAtlasLanguage.English,
      TAtlasDesignerShellTextId.ActivityEventMap));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual(TAtlasDesignerShellTexts.Text(TAtlasDesignerShellTextId.ActivityEventMap),
      TAtlasDesignerShellTexts.TextIn(TAtlasLanguage.English, TAtlasDesignerShellTextId.ActivityEventMap));
    Assert.AreNotEqual(TAtlasDesignerShellTexts.TextIn(TAtlasLanguage.German,
      TAtlasDesignerShellTextId.ActivityEventMap), TAtlasDesignerShellTexts.Text(
      TAtlasDesignerShellTextId.ActivityEventMap));
    Assert.AreEqual('Event Map', TAtlasDesignerShellTexts.Fmt(TAtlasDesignerShellTextId.ActivityEventMap, []));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerShellTextsTests);

end.
