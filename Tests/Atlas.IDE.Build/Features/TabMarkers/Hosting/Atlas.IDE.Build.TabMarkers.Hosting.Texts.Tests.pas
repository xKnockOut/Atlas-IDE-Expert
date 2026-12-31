unit Atlas.IDE.Build.TabMarkers.Hosting.Texts.Tests;

// Texte: Marken an den Editor-Reitern (#563). Jede Id in beiden Sprachen; der Hinweis am Reiter nennt nur, was nicht
// null ist, und folgt der Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTabMarkTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure TipNamesErrorsAndWarnings;
    [Test]
    procedure TipSkipsZeroCounts;
    [Test]
    procedure TipIsEmptyWithoutFindings;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.TabMarkers.Contract.Marks,
  Atlas.IDE.Build.TabMarkers.Hosting.Texts;

function Counts(AErrors, AWarnings: Integer): TAtlasTabCounts;
begin
  Result.Errors := AErrors;
  Result.Warnings := AWarnings;
end;

{ TAtlasTabMarkTextsTests }

procedure TAtlasTabMarkTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasTabMarkTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasTabMarkTextId) to High(TAtlasTabMarkTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTabMarkStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasTabMarkStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTabMarkTextsTests.TipNamesErrorsAndWarnings;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Errors: 2, Warnings: 3', TAtlasTabMarkStrings.Tip(Counts(2, 3)));
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Fehler: 2, Warnungen: 3', TAtlasTabMarkStrings.Tip(Counts(2, 3)));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTabMarkTextsTests.TipSkipsZeroCounts;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Errors: 1', TAtlasTabMarkStrings.Tip(Counts(1, 0)));
    Assert.AreEqual('Warnings: 4', TAtlasTabMarkStrings.Tip(Counts(0, 4)));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTabMarkTextsTests.TipIsEmptyWithoutFindings;
begin
  Assert.AreEqual('', TAtlasTabMarkStrings.Tip(Counts(0, 0)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTabMarkTextsTests);

end.
