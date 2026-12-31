unit Atlas.IDE.Help.Topics.Adapters.Pages.Tests;

// Hilfeseiten als IAtlasHelpProvider (#1886): welche Elemente eine Seite haben. Geöffnet wird hier keine Seite.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasHelpPagesTests = class
  public
    [Test]
    procedure KnowsRulesSettingsAndWindows;
    [Test]
    procedure UnknownElementsHaveNoPageAndOpenNothing;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.Help.Topics.Adapters.Pages;

function Pages: IAtlasHelpProvider;
begin
  Result := TAtlasHelpPages.Create(Default(TAtlasHelpPageServices));
end;

function Topic(AKind: TAtlasHelpKind; const AId: string): TAtlasHelpTopic;
begin
  Result.Kind := AKind;
  Result.Id := AId;
end;

{ TAtlasHelpPagesTests }

procedure TAtlasHelpPagesTests.KnowsRulesSettingsAndWindows;
var
  mPages: IAtlasHelpProvider;
begin
  mPages := Pages;
  Assert.IsTrue(mPages.HasHelp(Topic(TAtlasHelpKind.Rule, 'use-after-free')));
  Assert.IsTrue(mPages.HasHelp(Topic(TAtlasHelpKind.Setting, 'help.source')));
  Assert.IsTrue(mPages.HasHelp(Topic(TAtlasHelpKind.Window, 'AtlasProblems')));
end;

procedure TAtlasHelpPagesTests.UnknownElementsHaveNoPageAndOpenNothing;
var
  mPages: IAtlasHelpProvider;
begin
  mPages := Pages;
  Assert.IsFalse(mPages.HasHelp(Topic(TAtlasHelpKind.Rule, 'E2003')));
  Assert.IsFalse(mPages.HasHelp(Topic(TAtlasHelpKind.Window, 'Unknown')));
  Assert.IsFalse(mPages.ShowHelp(Topic(TAtlasHelpKind.Rule, 'E2003')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHelpPagesTests);

end.
