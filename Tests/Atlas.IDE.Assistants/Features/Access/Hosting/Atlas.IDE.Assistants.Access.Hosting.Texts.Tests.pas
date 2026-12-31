unit Atlas.IDE.Assistants.Access.Hosting.Texts.Tests;

// Ansichtstexte des Features Access (#3093): jede Id in beiden Sprachen, gleiche Platzhalter, Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantsViewStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure NamesTheAssistant;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Hosting.Texts;

{ TAtlasAssistantsViewStringsTests }

procedure TAtlasAssistantsViewStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasAssistantsViewTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasAssistantsViewTextId) to High(TAtlasAssistantsViewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasAssistantsViewStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasAssistantsViewStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasAssistantsViewStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasAssistantsViewTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für diese Texte.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasAssistantsViewTextId) to High(TAtlasAssistantsViewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasAssistantsViewStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasAssistantsViewStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasAssistantsViewStringsTests.NamesTheAssistant;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Assistent A · 3f2a',
      TAtlasAssistantsViewStrings.Assistant(TAtlasAssistantOrigin.Make('Assistent A', '3f2a')));
    // Älterer Server: die Spalte bleibt leer, Meldungen sagen „unbekannter Assistent“.
    Assert.AreEqual('unknown assistant', TAtlasAssistantsViewStrings.Assistant(Default(TAtlasAssistantOrigin)));
    Assert.AreEqual('', TAtlasAssistantsViewStrings.Display(Default(TAtlasAssistantOrigin)));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAssistantsViewStringsTests);

end.
