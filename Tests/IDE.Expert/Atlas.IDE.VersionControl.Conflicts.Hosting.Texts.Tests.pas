/// <summary>Ansichtstexte der Merge-Konflikte (#1892): jede Id in beiden Sprachen, gleiche Platzhalter.</summary>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Tests von TAtlasConflictTexts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasConflictTextsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Merkt die Sprache.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jeder Text ist deutsch und englisch da und hat dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Die Knopfzeile heißt wie im Issue und folgt der Sprache von Base.</summary>
    [Test]
    procedure ButtonsFollowTheLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Texts;

{ TAtlasConflictTextsTests }

procedure TAtlasConflictTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
end;

procedure TAtlasConflictTextsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasConflictTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasConflictTextId;
  mEnglish: string;
begin
  for mId := Low(TAtlasConflictTextId) to High(TAtlasConflictTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.English;
    mEnglish := TAtlasConflictTexts.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.German;
    AssertTextPair(TAtlasConflictTexts.Text(mId), mEnglish, Ord(mId));
  end;
end;

procedure TAtlasConflictTextsTests.ButtonsFollowTheLanguage;

  /// <summary>Beschriftungen aller Knöpfe hintereinander.</summary>
  function Buttons: string;
  var
    mId: TAtlasConflictTextId;
  begin
    Result := '';
    for mId := TAtlasConflictTextId.ButtonMine to TAtlasConflictTextId.ButtonCompare do
    begin
      Result := Result + TAtlasConflictTexts.Text(mId) + ' ';
    end;
  end;

begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Meine Andere Beide Vergleichen ', Buttons);
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Mine Theirs Both Compare ', Buttons);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConflictTextsTests);

end.
