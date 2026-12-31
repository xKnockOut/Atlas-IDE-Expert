unit Atlas.IDE.Editor.InlayHints.Hosting.Texts.Tests;

// Texte der Inlay-Hints: jede Id in beiden Sprachen, die Texte der Marken folgen der Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasInlayUiTextsTests = class
  public
    /// <summary>Jede Id hat einen deutschen und einen englischen Text mit gleichen Platzhaltern.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Marks liefert die Texte der Marken in der aktuellen Sprache, die Vorlage mit Platzhalter.</summary>
    [Test]
    procedure MarksFollowLanguageOfBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.InlayHints.Hosting.Texts;

{ TAtlasInlayUiTextsTests }

procedure TAtlasInlayUiTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasInlayUiTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasInlayUiTextId) to High(TAtlasInlayUiTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasInlayUiTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasInlayUiTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasInlayUiTextsTests.MarksFollowLanguageOfBase;
begin
  AssertInBothLanguages('braucht kein Self', 'Self unused',
    function: string
    begin
      Result := TAtlasInlayUiTexts.Marks.MethodWithoutSelf;
    end);
  AssertInBothLanguages('definiert %s', 'defines %s',
    function: string
    begin
      Result := TAtlasInlayUiTexts.Marks.DefineFormat;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInlayUiTextsTests);

end.
