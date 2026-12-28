unit Atlas.IDE.Base.Peek.Hosting.Strings.Tests;

// Texte von „Definition und Referenzen einblenden“: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPeekStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt die Werte in den Text der aktuellen Sprache ein.</summary>
    [Test]
    procedure FmtInsertsValues;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Base.Peek.Hosting.Strings;

{ TAtlasPeekStringsTests }

procedure TAtlasPeekStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasPeekTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasPeekTextId) to High(TAtlasPeekTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasPeekStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasPeekStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasPeekTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasPeekStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasPeekTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasPeekTextId) to High(TAtlasPeekTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasPeekStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasPeekStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasPeekStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Referenzen auf TBar.Add (3)', 'References to TBar.Add (3)',
    function: string
    begin
      Result := TAtlasPeekStrings.Fmt(TAtlasPeekTextId.TitleReferences, ['TBar.Add', 3]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPeekStringsTests);

end.
