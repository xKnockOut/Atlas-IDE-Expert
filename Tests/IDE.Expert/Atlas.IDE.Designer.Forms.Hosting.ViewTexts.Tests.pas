unit Atlas.IDE.Designer.Forms.Hosting.ViewTexts.Tests;

// Texte der eigenen Knöpfe der Designer-Leiste (#605 ff.): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerViewStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt den Namen in der Sprache von Base ein; TextIn liefert die gewünschte Sprache.</summary>
    [Test]
    procedure FmtAndTextInPerLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts;

{ TAtlasDesignerViewStringsTests }

procedure TAtlasDesignerViewStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasDesignerViewTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
  mCount: Integer;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasDesignerViewTextId) to High(TAtlasDesignerViewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerViewStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasDesignerViewStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasDesignerViewTextId)) + 1, mCount, 'alle Ids geprüft');
end;

procedure TAtlasDesignerViewStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasDesignerViewTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasDesignerViewTextId) to High(TAtlasDesignerViewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerViewStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasDesignerViewStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasDesignerViewStringsTests.FmtAndTextInPerLanguage;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Breite wie Button1', TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.MeasureSameWidth,
      ['Button1']));
    Assert.AreEqual('height as %s', TAtlasDesignerViewStrings.TextIn(TAtlasLanguage.English,
      TAtlasDesignerViewTextId.MeasureSameHeight));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Try size – Form1', TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.ResizeTitle,
      ['Form1']));
    Assert.AreEqual('Höhe wie %s', TAtlasDesignerViewStrings.TextIn(TAtlasLanguage.German,
      TAtlasDesignerViewTextId.MeasureSameHeight));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerViewStringsTests);

end.
