/// <summary>Tests der Texte der Schnellbefehle.</summary>
unit Atlas.IDE.Editor.SlashCommands.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Jeder Text liegt in beiden Sprachen vor.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSlashTextsTests = class
  public
    /// <summary>Deutsch und Englisch sind gesetzt und folgen der Sprache von Atlas.</summary>
    [Test]
    procedure BothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.SlashCommands.Hosting.Texts;

function TextIn(ALanguage: TAtlasLanguage; AId: TAtlasSlashTextId): string;
begin
  TAtlasStrings.Language := ALanguage;
  Result := TAtlasSlashTexts.Text(AId);
end;

{ TAtlasSlashTextsTests }

procedure TAtlasSlashTextsTests.BothLanguages;
var
  mId: TAtlasSlashTextId;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasSlashTextId) to High(TAtlasSlashTextId) do
    begin
      AssertTextPair(TextIn(TAtlasLanguage.German, mId), TextIn(TAtlasLanguage.English, mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSlashTextsTests);

end.
