/// <summary>Texte des Abschnitts „Suche im Editor“ im Optionsdialog.
/// Jede Id in beiden Sprachen, gleiche Platzhalter.</summary>
unit Atlas.IDE.Search.Find.Hosting.SettingsTexts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Prüft die Texttabelle TAtlasSearchBarPageStrings.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchBarPageStringsTests = class
  public
    /// <summary>Kein Text fehlt, und deutscher und englischer Text haben dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Search.Find.Hosting.SettingsTexts;

{ TAtlasSearchBarPageStringsTests }

procedure TAtlasSearchBarPageStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasSearchBarPageTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasSearchBarPageTextId) to High(TAtlasSearchBarPageTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSearchBarPageStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasSearchBarPageStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchBarPageStringsTests);

end.
