unit Atlas.IDE.Build.PackageReload.Hosting.Texts.Tests;

// Texte: Design-Packages neu laden (#534). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPackageReloadTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure PlaceholdersFormat;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.PackageReload.Hosting.Texts;

{ TAtlasPackageReloadTextsTests }

procedure TAtlasPackageReloadTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasPackageReloadTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasPackageReloadTextId) to High(TAtlasPackageReloadTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasPackageReloadStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasPackageReloadStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasPackageReloadTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Package Tools.bpl reloaded.',
      TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.Reloaded, ['Tools.bpl']));
    Assert.AreEqual('Open forms use components from Tools.bpl: A.dfm, B.dfm. They have to be closed to replace the ' +
      'package.', TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.AskText, ['Tools.bpl', 'A.dfm, B.dfm']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageReloadTextsTests);

end.
