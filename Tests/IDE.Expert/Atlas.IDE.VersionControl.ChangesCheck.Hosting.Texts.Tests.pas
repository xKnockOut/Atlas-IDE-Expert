/// <summary>Texte zur Prüfung der Änderungen (#2585): jede Kennung in beiden Sprachen, gleiche
/// Platzhalter.</summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasChangesCheckTexts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckTextsTests = class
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
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

{ TAtlasChangesCheckTextsTests }

procedure TAtlasChangesCheckTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasChangesCheckTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasChangesCheckTextId) to High(TAtlasChangesCheckTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasChangesCheckTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasChangesCheckTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasChangesCheckTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasChangesCheckTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasChangesCheckTextId) to High(TAtlasChangesCheckTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasChangesCheckTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasChangesCheckTexts.Text(mId) then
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
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckTextsTests);

end.
