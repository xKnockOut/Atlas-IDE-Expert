unit Atlas.IDE.Search.Shell.Texts.Tests;

// Texte des Moduls Suche für Befehle, Menü und Einstellungen (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Name der Modulseite unter Optionen › Atlas › Module folgt der Sprache (#3569).</summary>
    [Test]
    procedure ModuleNameFollowsLanguage;
    [Test]
    procedure FormattedTextsFollowLanguage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Search.Shell.Texts;

{ TAtlasSearchStringsTests }

procedure TAtlasSearchStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasSearchTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasSearchTextId) to High(TAtlasSearchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSearchStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasSearchStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasSearchStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasSearchTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasSearchTextId) to High(TAtlasSearchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSearchStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasSearchStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasSearchStringsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Suche', 'Search',
    function: string
    begin
      Result := TAtlasSearchStrings.Text(TAtlasSearchTextId.ModuleName);
    end);
end;

procedure TAtlasSearchStringsTests.FormattedTextsFollowLanguage;
begin
  AssertInBothLanguages('Bedeutung „Rabatt“ · 3 Stellen · ohne KI', 'Meaning “Rabatt” · 3 places · without AI',
    function: string
    begin
      Result := TAtlasSearchStrings.Fmt(TAtlasSearchTextId.MeaningListTitle, ['Rabatt', 3]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchStringsTests);

end.
