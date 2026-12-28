unit Atlas.IDE.Editor.Toolbar.Hosting.Texts.Tests;

// Texte des Features Editorleiste: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorToolbarTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt die Werte in den Text der aktuellen Sprache ein.</summary>
    [Test]
    procedure FmtInsertsValues;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.Toolbar.Hosting.Texts;

{ TAtlasEditorToolbarTextsTests }

procedure TAtlasEditorToolbarTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasEditorToolbarTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasEditorToolbarTextId) to High(TAtlasEditorToolbarTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasEditorToolbarTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasEditorToolbarTexts.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasEditorToolbarTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasEditorToolbarTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasEditorToolbarTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasEditorToolbarTextId) to High(TAtlasEditorToolbarTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasEditorToolbarTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasEditorToolbarTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasEditorToolbarTextsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Methode in Main.pas', 'Method in Main.pas',
    function: string
    begin
      Result := TAtlasEditorToolbarTexts.Fmt(TAtlasEditorToolbarTextId.FindMethodPrompt, ['Main.pas']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorToolbarTextsTests);

end.
