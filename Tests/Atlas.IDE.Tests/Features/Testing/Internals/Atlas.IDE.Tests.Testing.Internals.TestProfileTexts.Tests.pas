unit Atlas.IDE.Tests.Testing.Internals.TestProfileTexts.Tests;

// Texte des Steckbriefs eines Tests (#2627): jede Id in beiden Sprachen, gleiche Platzhalter, Sprache von Base,
// Zeilen der Unit und der Methode.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestProfileStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure UnitLineCountsMethods;
    [Test]
    procedure MethodLineShowsTheLevelFromTwo;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tests.Testing.Internals.TestProfile,
  Atlas.IDE.Tests.Testing.Internals.TestProfileTexts;

{ TAtlasTestProfileStringsTests }

procedure TAtlasTestProfileStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasTestProfileTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasTestProfileTextId) to High(TAtlasTestProfileTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTestProfileStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasTestProfileStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTestProfileStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasTestProfileTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasTestProfileTextId) to High(TAtlasTestProfileTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTestProfileStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasTestProfileStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Integer(Ord(High(TAtlasTestProfileTextId)) + 1), mDiffers, 'ein Text folgt der Sprache nicht');
end;

procedure TAtlasTestProfileStringsTests.UnitLineCountsMethods;
var
  mUnit: TAtlasTestProfileUnit;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mUnit := Default(TAtlasTestProfileUnit);
    mUnit.UnitName := 'Demo.Core';
    SetLength(mUnit.Methods, 1);
    Assert.AreEqual('Demo.Core: 1 method', TAtlasTestProfileStrings.UnitLine(mUnit));
    SetLength(mUnit.Methods, 4);
    Assert.AreEqual('Demo.Core: 4 methods', TAtlasTestProfileStrings.UnitLine(mUnit));
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Demo.Core: 4 Methoden', TAtlasTestProfileStrings.UnitLine(mUnit));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTestProfileStringsTests.MethodLineShowsTheLevelFromTwo;
var
  mMethod: TAtlasTestProfileMethod;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mMethod := Default(TAtlasTestProfileMethod);
    mMethod.Name := 'TIndex.Build';
    mMethod.Level := 1;
    Assert.AreEqual('  TIndex.Build', TAtlasTestProfileStrings.MethodLine(mMethod));
    mMethod.Level := 3;
    Assert.AreEqual('  TIndex.Build (level 3)', TAtlasTestProfileStrings.MethodLine(mMethod));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestProfileStringsTests);

end.
