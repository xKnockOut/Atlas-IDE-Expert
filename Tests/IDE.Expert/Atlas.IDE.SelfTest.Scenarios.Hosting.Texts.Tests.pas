unit Atlas.IDE.SelfTest.Scenarios.Hosting.Texts.Tests;

// Tests für die Texte des Fensters „Atlas-Selbsttest“ (#3638): jede Id in beiden Sprachen mit gleichen
// Platzhaltern, Folge der Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestHostingTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts;

function Table: TArray<TAtlasTextTable>;
begin
  Result := TArray<TAtlasTextTable>.Create(TextTable('Atlas.IDE.SelfTest.Scenarios.Hosting.Texts',
    Ord(High(TAtlasSelfTestHostingTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasSelfTestHostingTexts.Text(TAtlasSelfTestHostingTextId(AIndex));
    end));
end;

procedure TAtlasSelfTestHostingTextsTests.EveryTextExistsInBothLanguages;
begin
  AssertTablesInBothLanguages(Table);
end;

procedure TAtlasSelfTestHostingTextsTests.FollowsLanguageOfBase;
begin
  AssertTablesFollowLanguage(Table);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestHostingTextsTests);

end.
