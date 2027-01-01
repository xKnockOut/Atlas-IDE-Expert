/// <summary>Tests der Meldungen der Sprünge im Editor.</summary>
unit Atlas.IDE.Editor.Navigation.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Jeder Text liegt in beiden Sprachen vor.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasNavigationTextsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Merkt die Sprache.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Setzt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Deutsch und Englisch sind gesetzt und verschieden.</summary>
    [Test]
    procedure BothLanguages;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Navigation.Hosting.Texts;

{ TAtlasNavigationTextsTests }

procedure TAtlasNavigationTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
end;

procedure TAtlasNavigationTextsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasNavigationTextsTests.BothLanguages;
var
  mId: TAtlasNavigationTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasNavigationTextId) to High(TAtlasNavigationTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasNavigationTexts.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.IsTrue(mGerman.StartsWith('Atlas: '), mGerman);
    Assert.AreNotEqual(mGerman, TAtlasNavigationTexts.Text(mId));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNavigationTextsTests);

end.
