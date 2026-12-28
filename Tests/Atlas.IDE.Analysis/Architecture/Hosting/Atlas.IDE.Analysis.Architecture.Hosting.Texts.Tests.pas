unit Atlas.IDE.Analysis.Architecture.Hosting.Texts.Tests;

// Texte des Moduls Analyse (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasArchitectureStringsTests = class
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
  Atlas.IDE.Analysis.Architecture.Hosting.Texts;

{ TAtlasArchitectureStringsTests }

procedure TAtlasArchitectureStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasArchitectureTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasArchitectureTextId) to High(TAtlasArchitectureTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasArchitectureStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasArchitectureStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasArchitectureStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasArchitectureTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasArchitectureTextId) to High(TAtlasArchitectureTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasArchitectureStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasArchitectureStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasArchitectureStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Daten (4 Units, Zusammenhalt 75 %)', 'Daten (4 units, cohesion 75 %)',
    function: string
    begin
      Result := TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureSubsystemLine, ['Daten', 4, 75]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasArchitectureStringsTests);

end.
