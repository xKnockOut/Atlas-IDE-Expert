unit Atlas.IDE.Search.Find.Hosting.Texts.Tests;

// Texte der Atlas-Suche (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasFindStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure RoutineHeadAndTitleInBothLanguages;
    [Test]
    procedure FileMaskTextsFormat;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Search.Find.Hosting.Texts;

{ TAtlasFindStringsTests }

procedure TAtlasFindStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasFindTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasFindTextId) to High(TAtlasFindTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasFindStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasFindStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasFindStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasFindTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasFindTextId) to High(TAtlasFindTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasFindStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasFindStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasFindStringsTests.RoutineHeadAndTitleInBothLanguages;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('TFoo.Bar · 3', TAtlasFindStrings.RoutineHead('TFoo.Bar', 3));
    Assert.AreEqual('Unit-Ebene · 2', TAtlasFindStrings.RoutineHead('', 2));
    Assert.AreEqual('Titel: 5 Treffer in 2 Routinen', TAtlasFindStrings.TitleWithRoutines('Titel: 5 Treffer', 2));
    Assert.AreEqual('Titel: 5 Treffer', TAtlasFindStrings.TitleWithRoutines('Titel: 5 Treffer', 0),
      'ohne Routine kein Zusatz');
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('TFoo.Bar · 3', TAtlasFindStrings.RoutineHead('TFoo.Bar', 3));
    Assert.AreEqual('Unit level · 2', TAtlasFindStrings.RoutineHead('', 2));
    Assert.AreEqual('Title: 5 matches in 2 routines', TAtlasFindStrings.TitleWithRoutines('Title: 5 matches', 2));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasFindStringsTests.FileMaskTextsFormat;
var
  mLanguage: TAtlasLanguage;
  mSaved: TAtlasLanguage;
begin
  // Dateimasken (#2287): Maskentext (%s) und Zahl (%d) kommen in beiden Sprachen an.
  mSaved := TAtlasStrings.Language;
  try
    for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
    begin
      TAtlasStrings.Language := mLanguage;
      Assert.IsTrue(Pos('*.pas;!Test\*', TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesMasks,
        ['*.pas;!Test\*'])) > 0);
      Assert.IsTrue(Pos('7', TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesMaskSkipped, [7])) > 0);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFindStringsTests);

end.
