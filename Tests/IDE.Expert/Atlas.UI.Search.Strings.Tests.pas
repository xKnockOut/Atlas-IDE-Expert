unit Atlas.UI.Search.Strings.Tests;

// Texte des Moduls Suche (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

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
  Atlas.UI.Search.Strings;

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

procedure TAtlasSearchStringsTests.RoutineHeadAndTitleInBothLanguages;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('TFoo.Bar · 3', TAtlasSearchStrings.RoutineHead('TFoo.Bar', 3));
    Assert.AreEqual('Unit-Ebene · 2', TAtlasSearchStrings.RoutineHead('', 2));
    Assert.AreEqual('Titel: 5 Treffer in 2 Routinen', TAtlasSearchStrings.TitleWithRoutines('Titel: 5 Treffer', 2));
    Assert.AreEqual('Titel: 5 Treffer', TAtlasSearchStrings.TitleWithRoutines('Titel: 5 Treffer', 0),
      'ohne Routine kein Zusatz');
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('TFoo.Bar · 3', TAtlasSearchStrings.RoutineHead('TFoo.Bar', 3));
    Assert.AreEqual('Unit level · 2', TAtlasSearchStrings.RoutineHead('', 2));
    Assert.AreEqual('Title: 5 matches in 2 routines', TAtlasSearchStrings.TitleWithRoutines('Title: 5 matches', 2));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasSearchStringsTests.FileMaskTextsFormat;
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
      Assert.IsTrue(Pos('*.pas;!Test\*', TAtlasSearchStrings.Fmt(TAtlasSearchTextId.SearchFilesMasks,
        ['*.pas;!Test\*'])) > 0);
      Assert.IsTrue(Pos('7', TAtlasSearchStrings.Fmt(TAtlasSearchTextId.SearchFilesMaskSkipped, [7])) > 0);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchStringsTests);

end.
