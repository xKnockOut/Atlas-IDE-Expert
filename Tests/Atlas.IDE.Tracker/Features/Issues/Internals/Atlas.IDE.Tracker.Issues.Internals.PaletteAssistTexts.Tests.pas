/// <summary>Tests der Statuszeile zu einer Fehlerstelle in der Issue-Suche der Palette (#2438).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.PaletteAssistTexts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Statuszeile in beiden Sprachen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasPaletteAssistStringsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: TAtlasLanguage;
  public
    /// <summary>Merkt die Sprache.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Zeile nennt die Fehlerstelle.</summary>
    [Test]
    procedure NamesThePlace;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.PaletteAssistTexts;

{ TAtlasPaletteAssistStringsTests }

procedure TAtlasPaletteAssistStringsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
end;

procedure TAtlasPaletteAssistStringsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasPaletteAssistStringsTests.NamesThePlace;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('YouTrack versteht „Offn“ nicht.', TAtlasPaletteAssistStrings.NotUnderstood('Offn'));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('YouTrack does not understand “Opne”.', TAtlasPaletteAssistStrings.NotUnderstood('Opne'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPaletteAssistStringsTests);

end.
