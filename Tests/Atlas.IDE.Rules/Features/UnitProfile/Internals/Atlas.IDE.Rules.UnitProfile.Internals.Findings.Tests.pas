unit Atlas.IDE.Rules.UnitProfile.Internals.Findings.Tests;

// Abschnitt „Befunde“ des Reiters „Atlas“ (#2654): Zeilen aus Befunden mit Regel, erster Zeile der Meldung, Zeile
// und Sprungziel; Zeichen nach Schwere; Hinweise ohne Server und ohne Befunde; Knopf zum Fenster.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulesUnitFindingsTests = class
  public
    [Test]
    procedure ItemsFromProblems;
    [Test]
    procedure MarksFollowSeverity;
    [Test]
    procedure WithoutServerOnlyANote;
    [Test]
    procedure WithoutFindingsANote;
    [Test]
    procedure SectionSortsBySeverityInLayout;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.UnitProfile.Layout,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Rules.UnitProfile.Internals.Findings;

function Problem(ALine: Integer; ASeverity: TAtlasProblemSeverity; const ACode, AMessage: string): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ALine;
  Result.StartCharacter := 2;
  Result.EndLine := ALine;
  Result.EndCharacter := 9;
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Source := 'Atlas';
  Result.Message := AMessage;
end;

{ TAtlasRulesUnitFindingsTests }

procedure TAtlasRulesUnitFindingsTests.ItemsFromProblems;
var
  mSaved: TAtlasLanguage;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.German;
    mBlock := TAtlasRulesUnitFindings.Block(TArray<TAtlasProblem>.Create(
      Problem(119, TAtlasProblemSeverity.Warning, 'metric-method-length', 'Methode zu lang'#10'Grenze 60'),
      Problem(87, TAtlasProblemSeverity.Hint, 'naming-prefix', 'Index ohne Präfix')), True);
    Assert.AreEqual('Befunde (2)', mBlock.Title);
    Assert.IsFalse(mBlock.Empty);
    Assert.AreEqual(2, Integer(Length(mBlock.Items)));
    Assert.AreEqual('metric-method-length: Methode zu lang', mBlock.Items[0].Text);
    Assert.AreEqual('Z. 120', mBlock.Items[0].Detail);
    Assert.AreEqual(119, mBlock.Items[0].Line);
    Assert.AreEqual(2, mBlock.Items[0].Character);
    Assert.AreEqual('', mBlock.Items[0].FileName);
    Assert.AreNotEqual('', mBlock.ActionCaption);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

procedure TAtlasRulesUnitFindingsTests.MarksFollowSeverity;
begin
  Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Error, TAtlasRulesUnitFindings.MarkOf(TAtlasProblemSeverity.Error));
  Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Warning, TAtlasRulesUnitFindings.MarkOf(TAtlasProblemSeverity.Warning));
  Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Hint, TAtlasRulesUnitFindings.MarkOf(TAtlasProblemSeverity.Hint));
  Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Info, TAtlasRulesUnitFindings.MarkOf(TAtlasProblemSeverity.Information));
end;

procedure TAtlasRulesUnitFindingsTests.WithoutServerOnlyANote;
var
  mBlock: TAtlasUnitProfileBlock;
begin
  mBlock := TAtlasRulesUnitFindings.Block(nil, False);
  Assert.IsFalse(mBlock.Empty);
  Assert.AreEqual(0, Integer(Length(mBlock.Items)));
  Assert.AreNotEqual('', mBlock.Summary);
end;

procedure TAtlasRulesUnitFindingsTests.WithoutFindingsANote;
var
  mSaved: TAtlasLanguage;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.English;
    mBlock := TAtlasRulesUnitFindings.Block(nil, True);
    Assert.AreEqual('Findings (0)', mBlock.Title);
    Assert.AreEqual('No findings.', mBlock.Summary);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

procedure TAtlasRulesUnitFindingsTests.SectionSortsBySeverityInLayout;
var
  mItems: TAtlasUnitProfileItems;
begin
  mItems := TAtlasUnitProfileLayout.Sorted(TAtlasRulesUnitFindings.Block(TArray<TAtlasProblem>.Create(
    Problem(200, TAtlasProblemSeverity.Hint, 'magic-number', 'Zahl'),
    Problem(5, TAtlasProblemSeverity.Error, 'E2003', 'Unbekannt'),
    Problem(10, TAtlasProblemSeverity.Warning, 'naming-prefix', 'Name')), True).Items);
  Assert.AreEqual(5, mItems[0].Line);
  Assert.AreEqual(10, mItems[1].Line);
  Assert.AreEqual(200, mItems[2].Line);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulesUnitFindingsTests);

end.
