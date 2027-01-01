unit Atlas.IDE.Editor.Folds.Hosting.Texts.Tests;

// Tests für die Texte zu „Regionen beim Öffnen“ (#1814) und großen Blöcken (#2795): Befehle und Meldungen. Die
// Auswahl der Optionsseite prüft Atlas.IDE.Editor.Settings.Hosting.CodeSection.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasRegionFoldsTextsTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Editor.Folds.Hosting.Texts;

{ TAtlasRegionFoldsTextsTests }

procedure TAtlasRegionFoldsTextsTests.TearDown;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
end;

procedure TAtlasRegionFoldsTextsTests.EnglishTexts;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  Assert.AreEqual('Collapse all regions', TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.CollapseCommand));
  Assert.AreEqual('Expand all regions', TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.ExpandCommand));
  Assert.AreEqual('Collapse block', TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.FoldBlockCommand));
  Assert.AreEqual('No collapsed blocks in this file.',
    TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.NoFoldedBlocks));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRegionFoldsTextsTests);

end.
