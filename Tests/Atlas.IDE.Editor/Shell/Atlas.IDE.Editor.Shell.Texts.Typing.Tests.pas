unit Atlas.IDE.Editor.Shell.Texts.Typing.Tests;

// Tests für die Texte der Tipphilfen, die Befehle und Palette brauchen: Menübefehl der gelernten Vorschläge (#1890).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasTypingTextsTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure GermanTexts;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Editor.Shell.Texts.Typing;

{ TAtlasTypingTextsTests }

procedure TAtlasTypingTextsTests.TearDown;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
end;

procedure TAtlasTypingTextsTests.GermanTexts;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  Assert.AreEqual('Gelernte Vorschläge anzeigen …', TAtlasTypingTexts.Text(TAtlasTypingText.LearnedCommand));
end;

procedure TAtlasTypingTextsTests.EnglishTexts;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  Assert.AreEqual('Show learned suggestions …', TAtlasTypingTexts.Text(TAtlasTypingText.LearnedCommand));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTypingTextsTests);

end.
