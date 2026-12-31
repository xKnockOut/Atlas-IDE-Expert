unit Atlas.IDE.VersionControl.MergeRisks.Hosting.Texts.Tests;

// Ansichtstexte der Merge-Risiken (#3637): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasMergeRisksTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Texts;

/// <summary>Tabelle der Texte für die gemeinsamen Prüfungen.</summary>
function Tables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 1);
  Result[0] := TextTable('Merge-Risiken', Ord(High(TAtlasMergeRisksTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasMergeRisksTexts.Text(TAtlasMergeRisksTextId(AIndex));
    end);
end;

{ TAtlasMergeRisksTextsTests }

procedure TAtlasMergeRisksTextsTests.EveryTextExistsInBothLanguages;
begin
  AssertTablesInBothLanguages(Tables);
end;

procedure TAtlasMergeRisksTextsTests.FollowsLanguageOfBase;
begin
  AssertTablesFollowLanguage(Tables);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMergeRisksTextsTests);

end.
