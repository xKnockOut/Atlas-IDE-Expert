unit Atlas.Vcl.Options.Texts.Tests;

// Texte des Dialogs der Einstellungsdateien: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasFileDialogStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FmtInsertsValues;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.Vcl.Options.Texts;

{ TAtlasFileDialogStringsTests }

procedure TAtlasFileDialogStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasFileDialogTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasFileDialogTextId) to High(TAtlasFileDialogTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasFileDialogStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasFileDialogStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasFileDialogStringsTests.FmtInsertsValues;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Datei: atlas.json', TAtlasFileDialogStrings.Fmt(TAtlasFileDialogTextId.FileName, ['atlas.json']));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('File: atlas.json', TAtlasFileDialogStrings.Fmt(TAtlasFileDialogTextId.FileName, ['atlas.json']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFileDialogStringsTests);

end.
