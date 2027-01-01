/// <summary>Tests der Texte der Code-Aktionen.</summary>
unit Atlas.IDE.Editor.CodeActions.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Jeder Text liegt in beiden Sprachen vor.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCodeActionTextsTests = class
  public
    /// <summary>Deutsch und Englisch sind gesetzt und folgen der Sprache von Atlas.</summary>
    [Test]
    procedure BothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.CodeActions.Hosting.Texts;

function TextIn(ALanguage: TAtlasLanguage; AId: TAtlasCodeActionTextId): string;
begin
  TAtlasStrings.Language := ALanguage;
  Result := TAtlasCodeActionTexts.Text(AId);
end;

{ TAtlasCodeActionTextsTests }

procedure TAtlasCodeActionTextsTests.BothLanguages;
var
  mId: TAtlasCodeActionTextId;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasCodeActionTextId) to High(TAtlasCodeActionTextId) do
    begin
      AssertTextPair(TextIn(TAtlasLanguage.German, mId), TextIn(TAtlasLanguage.English, mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeActionTextsTests);

end.
