unit Atlas.UI.Assistants.Strings.Tests;

// Texte des Moduls KI-Assistenten (#1888, #1906): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantsStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure NamesTheAssistant;
    /// <summary>Name der Modulseite unter Optionen › Atlas › Module folgt der Sprache (#3569).</summary>
    [Test]
    procedure ModuleNameFollowsLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.Text.AssistantOrigin,
  Atlas.UI.Assistants.Strings;

{ TAtlasAssistantsStringsTests }

procedure TAtlasAssistantsStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasAssistantsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasAssistantsTextId) to High(TAtlasAssistantsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasAssistantsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasAssistantsStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasAssistantsStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasAssistantsTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasAssistantsTextId) to High(TAtlasAssistantsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasAssistantsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasAssistantsStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasAssistantsStringsTests.NamesTheAssistant;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Assistent A · 3f2a', TAtlasAssistantsStrings.Assistant(TAtlasAssistantOrigin.Make('Assistent A',
      '3f2a')));
    // Älterer Server: Meldungen sagen „unbekannter Assistent“, Spalte und Statusfeld bleiben leer.
    Assert.AreEqual('unknown assistant', TAtlasAssistantsStrings.Assistant(Default(TAtlasAssistantOrigin)));
    Assert.AreEqual('', TAtlasAssistantsStrings.Display(Default(TAtlasAssistantOrigin)));
    Assert.AreEqual('unknown assistant · b001', TAtlasAssistantsStrings.Display(TAtlasAssistantOrigin.Make('',
      'b001')));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasAssistantsStringsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('KI-Assistenten', 'AI assistants',
    function: string
    begin
      Result := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.ModuleName);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAssistantsStringsTests);

end.
