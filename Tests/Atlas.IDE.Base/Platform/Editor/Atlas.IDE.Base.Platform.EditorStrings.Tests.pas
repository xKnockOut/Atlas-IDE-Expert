unit Atlas.IDE.Base.Platform.EditorStrings.Tests;

// Texte der Editor-Dienste von Base: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasEditorServiceStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt mehrere Argumente in ihrer Reihenfolge ein (alter, neuer Name, Stellen, Dateien).</summary>
    [Test]
    procedure FmtKeepsTheOrderOfArguments;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Base.Platform.EditorStrings;

{ TAtlasEditorServiceStringsTests }

procedure TAtlasEditorServiceStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasEditorServiceTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasEditorServiceTextId) to High(TAtlasEditorServiceTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasEditorServiceStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasEditorServiceStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasEditorServiceTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasEditorServiceStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasEditorServiceTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasEditorServiceTextId) to High(TAtlasEditorServiceTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasEditorServiceStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasEditorServiceStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasEditorServiceStringsTests.FmtKeepsTheOrderOfArguments;
begin
  AssertModuleName('Atlas: „Alt“ in „Neu“ umbenannt: 7 Stellen in 2 Dateien.',
    'Atlas: renamed “Alt” to “Neu”: 7 places in 2 files.',
    function: string
    begin
      Result := TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.RenameDone, ['Alt', 'Neu', 7, 2]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorServiceStringsTests);

end.
