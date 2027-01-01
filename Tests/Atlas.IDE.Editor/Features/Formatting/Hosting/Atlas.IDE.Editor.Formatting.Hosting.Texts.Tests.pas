/// <summary>Tests der Meldungen des Formatierens.</summary>
unit Atlas.IDE.Editor.Formatting.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Jeder Text liegt in beiden Sprachen vor.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasFormattingTextsTests = class
  public
    /// <summary>Deutsch und Englisch sind gesetzt und folgen der Sprache von Atlas.</summary>
    [Test]
    procedure BothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.Formatting.Hosting.Texts;

function TextIn(ALanguage: TAtlasLanguage; AId: TAtlasFormattingTextId): string;
begin
  TAtlasStrings.Language := ALanguage;
  Result := TAtlasFormattingTexts.Text(AId);
end;

{ TAtlasFormattingTextsTests }

procedure TAtlasFormattingTextsTests.BothLanguages;
var
  mId: TAtlasFormattingTextId;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasFormattingTextId) to High(TAtlasFormattingTextId) do
    begin
      AssertTextPair(TextIn(TAtlasLanguage.German, mId), TextIn(TAtlasLanguage.English, mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFormattingTextsTests);

end.
