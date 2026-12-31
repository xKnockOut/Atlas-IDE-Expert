unit Atlas.IDE.Debugger.Debug.Internals.AssistantTexts.Tests;

// Gründe der Steuerung für KI-Assistenten (#1874): jede Id in beiden Sprachen mit gleichen Platzhaltern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasAssistantStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Debugger.Debug.Internals.AssistantTexts;

function Tables: TArray<TAtlasTextTable>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := TextTable('Assistant', Ord(High(TAtlasAssistantTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasAssistantStrings.Text(TAtlasAssistantTextId(AIndex));
    end);
end;

{ TAtlasAssistantStringsTests }

procedure TAtlasAssistantStringsTests.EveryTextExistsInBothLanguages;
begin
  AssertTablesInBothLanguages(Tables);
end;

procedure TAtlasAssistantStringsTests.FollowsLanguageOfBase;
begin
  AssertTablesFollowLanguage(Tables);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAssistantStringsTests);

end.
