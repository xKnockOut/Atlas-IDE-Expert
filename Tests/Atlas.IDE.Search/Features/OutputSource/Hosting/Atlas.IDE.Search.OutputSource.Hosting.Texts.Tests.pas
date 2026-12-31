unit Atlas.IDE.Search.OutputSource.Hosting.Texts.Tests;

// Texte von „Herkunft einer Ausgabe“ (#2613): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasOutputStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FormattedTextsFollowLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Search.OutputSource.Hosting.Texts;

{ TAtlasOutputStringsTests }

procedure TAtlasOutputStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasOutputTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasOutputTextId) to High(TAtlasOutputTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasOutputStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasOutputStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasOutputStringsTests.FormattedTextsFollowLanguage;
begin
  AssertInBothLanguages('Herkunft der Ausgabe · 2 von 5 Zeilen zugeordnet', 'Output source · 2 of 5 lines traced',
    function: string
    begin
      Result := TAtlasOutputStrings.Fmt(TAtlasOutputTextId.ListTitle, [2, 5]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutputStringsTests);

end.
