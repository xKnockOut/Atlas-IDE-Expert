unit Atlas.IDE.Search.UnitSearch.Hosting.Texts.Tests;

// Texte von „Units suchen“ (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasUnitSearchStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure FormattedTextsFollowLanguage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Search.UnitSearch.Hosting.Texts;

{ TAtlasUnitSearchStringsTests }

procedure TAtlasUnitSearchStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasUnitSearchTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasUnitSearchTextId) to High(TAtlasUnitSearchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitSearchStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasUnitSearchStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasUnitSearchStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasUnitSearchTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasUnitSearchTextId) to High(TAtlasUnitSearchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitSearchStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasUnitSearchStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasUnitSearchStringsTests.FormattedTextsFollowLanguage;
begin
  AssertInBothLanguages('3 von 120', '3 of 120',
    function: string
    begin
      Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchCount, [3, 120]);
    end);
  AssertInBothLanguages('Kunden.pas gehört zu Haupt.dproj', 'Kunden.pas belongs to Haupt.dproj',
    function: string
    begin
      Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchProjectOf,
        ['Kunden.pas', 'Haupt.dproj']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSearchStringsTests);

end.
