/// <summary>Texte des Abschnitts „Units suchen“ im Optionsdialog.
/// Jede Id in beiden Sprachen, gleiche Platzhalter.</summary>
unit Atlas.IDE.Search.UnitSearch.Hosting.SettingsTexts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Prüft die Texttabelle TAtlasUnitSearchPageStrings.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasUnitSearchPageStringsTests = class
  public
    /// <summary>Kein Text fehlt, und deutscher und englischer Text haben dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Search.UnitSearch.Hosting.SettingsTexts;

{ TAtlasUnitSearchPageStringsTests }

procedure TAtlasUnitSearchPageStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasUnitSearchPageTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasUnitSearchPageTextId) to High(TAtlasUnitSearchPageTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitSearchPageStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasUnitSearchPageStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSearchPageStringsTests);

end.
