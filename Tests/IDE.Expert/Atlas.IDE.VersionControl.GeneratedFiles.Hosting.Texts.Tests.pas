/// <summary>Tests der Texte der Leiste über erzeugten Dateien (#3855): jede Id in beiden Sprachen, gleiche Platzhalter.
/// </summary>
unit Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Beide Sprachen der Leiste.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasGeneratedFilesTextsTests = class
  public
    /// <summary>Jede Id hat einen deutschen und einen englischen Text mit denselben Platzhaltern.</summary>
    [Test]
    procedure TextsMatchInBothLanguages;
    /// <summary>Die Leiste nennt das Skript (Akzeptanzkriterium „Diese Datei wird erzeugt von …“).</summary>
    [Test]
    procedure BarNamesTheScript;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Texts;

/// <summary>Text AId in der Sprache ALanguage; die Sprache der Oberfläche bleibt.</summary>
function TextIn(ALanguage: TAtlasLanguage; AId: TAtlasGeneratedFilesTextId): string;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := ALanguage;
  try
    Result := TAtlasGeneratedFilesTexts.Text(AId);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

{ TAtlasGeneratedFilesTextsTests }

procedure TAtlasGeneratedFilesTextsTests.TextsMatchInBothLanguages;
var
  mId: TAtlasGeneratedFilesTextId;
begin
  for mId := Low(TAtlasGeneratedFilesTextId) to High(TAtlasGeneratedFilesTextId) do
  begin
    AssertTextPair(TextIn(TAtlasLanguage.German, mId), TextIn(TAtlasLanguage.English, mId), Ord(mId));
  end;
end;

procedure TAtlasGeneratedFilesTextsTests.BarNamesTheScript;
begin
  Assert.EndsWith('Tools/Update-ConfigDoc.ps1',
    TAtlasGeneratedFilesTexts.Fmt(TAtlasGeneratedFilesTextId.BarText, ['Tools/Update-ConfigDoc.ps1']));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGeneratedFilesTextsTests);

end.
