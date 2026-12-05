unit Atlas.IDE.Assistants.Shell.Texts.Tests;

// Texte der Shell des Moduls KI-Assistenten (#3093): jede Id in beiden Sprachen, gleiche Platzhalter, Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantsShellStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Name der Modulseite unter Optionen › Atlas › Module folgt der Sprache (#3569).</summary>
    [Test]
    procedure ModuleNameFollowsLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Assistants.Shell.Texts;

{ TAtlasAssistantsShellStringsTests }

procedure TAtlasAssistantsShellStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasAssistantsShellTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasAssistantsShellTextId) to High(TAtlasAssistantsShellTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasAssistantsShellStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasAssistantsShellStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasAssistantsShellStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasAssistantsShellTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für diese Texte.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasAssistantsShellTextId) to High(TAtlasAssistantsShellTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasAssistantsShellStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasAssistantsShellStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasAssistantsShellStringsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('KI-Assistenten', 'AI assistants',
    function: string
    begin
      Result := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.ModuleName);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAssistantsShellStringsTests);

end.
