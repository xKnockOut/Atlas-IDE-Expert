unit Atlas.IDE.Designer.Forms.Hosting.Texts.Tests;

// Texte des Moduls Formulardesigner (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt die Werte in der Sprache von Base ein; TextIn liefert die gewünschte Sprache unabhängig
    /// davon.</summary>
    [Test]
    procedure FmtAndTextInPerLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

{ TAtlasDesignerStringsTests }

procedure TAtlasDesignerStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasDesignerTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasDesignerTextId) to High(TAtlasDesignerTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasDesignerStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasDesignerStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasDesignerTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasDesignerTextId) to High(TAtlasDesignerTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasDesignerStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasDesignerStringsTests.FmtAndTextInPerLanguage;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('2 von 5', TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSearchCount, [2, 5]));
    Assert.AreEqual('%d of %d', TAtlasDesignerStrings.TextIn(TAtlasLanguage.English,
      TAtlasDesignerTextId.DesignerSearchCount));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Same class (TButton)', TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSelectSameClass,
      ['TButton']));
    Assert.AreEqual('%d von %d', TAtlasDesignerStrings.TextIn(TAtlasLanguage.German,
      TAtlasDesignerTextId.DesignerSearchCount));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerStringsTests);

end.
