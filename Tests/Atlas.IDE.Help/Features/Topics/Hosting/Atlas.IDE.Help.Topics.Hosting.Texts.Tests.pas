unit Atlas.IDE.Help.Topics.Hosting.Texts.Tests;

// Texte zur Quelle der Hilfe (#1886): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasHelpSourceStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Help.Topics.Hosting.Texts;

{ TAtlasHelpSourceStringsTests }

procedure TAtlasHelpSourceStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasHelpSourceTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasHelpSourceTextId) to High(TAtlasHelpSourceTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHelpSourceStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasHelpSourceStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHelpSourceStringsTests);

end.
