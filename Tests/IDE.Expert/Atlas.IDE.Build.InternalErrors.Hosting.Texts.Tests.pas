unit Atlas.IDE.Build.InternalErrors.Hosting.Texts.Tests;

// Texte: Hilfe bei internen Compilerfehlern (#566). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInternalTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Texte mit Platzhaltern (%s, %d) bleiben nach Format lesbar.</summary>
    [Test]
    procedure PlaceholdersFormat;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts;

{ TAtlasInternalTextsTests }

procedure TAtlasInternalTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasInternalTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasInternalTextId) to High(TAtlasInternalTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasInternalStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasInternalStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasInternalTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasInternalTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasInternalTextId) to High(TAtlasInternalTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasInternalStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasInternalStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasInternalTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Affected unit: Main.', TAtlasInternalStrings.Fmt(TAtlasInternalTextId.NoteUnit, ['Main']));
    Assert.AreEqual('Atlas: deleted 2 .dcu files: Main, Forms',
      TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgDeleted, [2, 'Main, Forms']));
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Betroffene Unit: Main.', TAtlasInternalStrings.Fmt(TAtlasInternalTextId.NoteUnit, ['Main']));
    Assert.IsTrue(Pos('Main', TAtlasInternalStrings.Fmt(TAtlasInternalTextId.StepDelete, ['Main'])) > 0,
      'Unit im Text des Schritts');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalTextsTests);

end.
