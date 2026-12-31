unit Atlas.IDE.Help.Topics.Internals.Texts.Tests;

// Texte der Hilfeseiten (#1886): jede Id in beiden Sprachen, der Platzhalter wird gefüllt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasHelpTopicStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Help.Topics.Internals.Texts;

{ TAtlasHelpTopicStringsTests }

procedure TAtlasHelpTopicStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasHelpTopicTextId;
  mGerman, mEnglish: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasHelpTopicTextId) to High(TAtlasHelpTopicTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHelpTopicStrings.Fmt(mId, ['C:\Doku']);
      TAtlasStrings.Language := TAtlasLanguage.English;
      mEnglish := TAtlasHelpTopicStrings.Fmt(mId, ['C:\Doku']);
      AssertTextPair(mGerman, mEnglish, Ord(mId));
      Assert.Contains(mGerman, 'C:\Doku');
      Assert.Contains(mEnglish, 'C:\Doku');
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHelpTopicStringsTests);

end.
