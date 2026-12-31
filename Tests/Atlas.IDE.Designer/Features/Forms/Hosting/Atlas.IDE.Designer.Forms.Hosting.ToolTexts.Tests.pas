unit Atlas.IDE.Designer.Forms.Hosting.ToolTexts.Tests;

// Texte der Designer-Werkzeuge mit eigenem Knopf (#734 ff.): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerToolStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt die Abstände in der Sprache von Base ein.</summary>
    [Test]
    procedure FmtFollowsLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Designer.Forms.Hosting.ToolTexts;

{ TAtlasDesignerToolStringsTests }

procedure TAtlasDesignerToolStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasDesignerToolTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasDesignerToolTextId) to High(TAtlasDesignerToolTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerToolStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasDesignerToolStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasDesignerToolStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasDesignerToolTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasDesignerToolTextId) to High(TAtlasDesignerToolTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerToolStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasDesignerToolStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasDesignerToolStringsTests.FmtFollowsLanguage;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Gaps: 4 × 8 px.', TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.GapDone, [4, 8]));
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Abstand „x“ ungültig: erlaubt sind 0 bis 99 Pixel.',
      TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.GapInvalid, ['x', 99]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerToolStringsTests);

end.
