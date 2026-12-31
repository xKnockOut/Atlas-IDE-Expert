/// <summary>Tests der Texte des Eingabefelds für Abfragen (#2438) in beiden Sprachen.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Texts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Tooltip einer Fehlerstelle.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryEditStringsTests = class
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
    /// <summary>Deutsch, mit und ohne Ersatz.</summary>
    [Test]
    procedure GermanHint;
    /// <summary>Englisch, mit und ohne Ersatz.</summary>
    [Test]
    procedure EnglishHint;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Texts;

{ TAtlasQueryEditStringsTests }

procedure TAtlasQueryEditStringsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
end;

procedure TAtlasQueryEditStringsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasQueryEditStringsTests.GermanHint;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('YouTrack versteht „Offn“ nicht.', TAtlasQueryEditStrings.ErrorHint('Offn', ''));
  Assert.AreEqual('YouTrack versteht „Offn“ nicht. Meintest du „Offen“?',
    TAtlasQueryEditStrings.ErrorHint('Offn', 'Offen'));
end;

procedure TAtlasQueryEditStringsTests.EnglishHint;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('YouTrack does not understand “Opne”.', TAtlasQueryEditStrings.ErrorHint('Opne', ''));
  Assert.AreEqual('YouTrack does not understand “Opne”. Did you mean “Open”?',
    TAtlasQueryEditStrings.ErrorHint('Opne', 'Open'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryEditStringsTests);

end.
