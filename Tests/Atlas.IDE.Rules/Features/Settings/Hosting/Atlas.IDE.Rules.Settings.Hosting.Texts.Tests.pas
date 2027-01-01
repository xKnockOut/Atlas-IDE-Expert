/// <summary>Texte der Abschnitte des Moduls Prüfregeln im Optionsdialog.
/// Jede Id in beiden Sprachen, gleiche Platzhalter.</summary>
unit Atlas.IDE.Rules.Settings.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Prüft die Texttabelle TAtlasRulesPageStrings.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulesPageStringsTests = class
  public
    /// <summary>Kein Text fehlt, und deutscher und englischer Text haben dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Rules.Settings.Hosting.Texts;

{ TAtlasRulesPageStringsTests }

procedure TAtlasRulesPageStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasRulesPageTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasRulesPageTextId) to High(TAtlasRulesPageTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasRulesPageStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasRulesPageStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulesPageStringsTests);

end.
