unit Atlas.IDE.Build.ProjectOptions.Hosting.Texts.Tests;

// Texte: Fenster „Projektoptionen“ (#525). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionsTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Texte mit Platzhaltern (%s, %d) bleiben nach Format lesbar.</summary>
    [Test]
    procedure PlaceholdersFormat;
    /// <summary>Menüeinträge wörtlich laut Issue #3875.</summary>
    [Test]
    procedure MenuTextsMatchSpec;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

{ TAtlasProjectOptionsTextsTests }

procedure TAtlasProjectOptionsTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasProjectOptionsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasProjectOptionsTextId) to High(TAtlasProjectOptionsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasProjectOptionsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasProjectOptionsStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasProjectOptionsTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasProjectOptionsTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasProjectOptionsTextId) to High(TAtlasProjectOptionsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasProjectOptionsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasProjectOptionsStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasProjectOptionsTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('3 of 10 options, 2 differ.', TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.Summary,
      [3, 10, 2]));
    Assert.AreEqual('Project options: App', TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.Title,
      ['App']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasProjectOptionsTextsTests.MenuTextsMatchSpec;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Auf Basis übernehmen',
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuMoveToBase));
    Assert.AreEqual('In alle Spalten übernehmen',
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuCopyToAll));
    Assert.AreEqual('Zurücksetzen auf geerbten Wert',
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuReset));
    Assert.AreEqual('Wert aus dem anderen Projekt übernehmen',
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuTakeFromOther));
    Assert.AreEqual('Die Ebene Debug · Win32 gibt es im Projekt App nicht.',
      TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.MissingSite, ['Debug · Win32', 'App']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectOptionsTextsTests);

end.
