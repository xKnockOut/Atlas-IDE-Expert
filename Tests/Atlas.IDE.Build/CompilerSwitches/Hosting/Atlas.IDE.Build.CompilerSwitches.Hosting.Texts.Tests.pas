unit Atlas.IDE.Build.CompilerSwitches.Hosting.Texts.Tests;

// Texte: wirksame Compiler-Schalter (#558). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasCompilerSwitchesTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>"-" als typografisches Minus, andere Werte unverändert.</summary>
    [Test]
    procedure MinusIsTypographic;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Texts;

{ TAtlasCompilerSwitchesTextsTests }

procedure TAtlasCompilerSwitchesTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasCompilerSwitchesTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasCompilerSwitchesTextId) to High(TAtlasCompilerSwitchesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasCompilerSwitchesTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasCompilerSwitchesTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasCompilerSwitchesTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasCompilerSwitchesTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasCompilerSwitchesTextId) to High(TAtlasCompilerSwitchesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasCompilerSwitchesTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasCompilerSwitchesTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasCompilerSwitchesTextsTests.MinusIsTypographic;
begin
  Assert.AreEqual(string(#$2212), TAtlasCompilerSwitchesTexts.DisplayValue('-'));
  Assert.AreEqual('+', TAtlasCompilerSwitchesTexts.DisplayValue('+'));
  Assert.AreEqual('OFF', TAtlasCompilerSwitchesTexts.DisplayValue('OFF'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompilerSwitchesTextsTests);

end.
