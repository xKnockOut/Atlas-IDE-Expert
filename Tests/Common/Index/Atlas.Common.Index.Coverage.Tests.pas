unit Atlas.Common.Index.Coverage.Tests;

// Tests der Auswertung der Index-Lücken (#2993, TIndexCoverageAnalysis) und ihres Berichts (Markdown, JSON).

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Gaps,
  Atlas.Common.Index.Coverage,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TIndexCoverageAnalysisTests = class
  private
    FIndex: ISymbolIndex;
    FGaps: IIndexGaps;
    procedure AddUnit(const AName: string; ALibrary: Boolean; const AInterfaceUses: TArray<string>;
      const AImplementationUses: TArray<string> = nil; const AInactiveUses: TArray<string> = nil;
      AErrorLine: Integer = 0);
    function Options(AScope: TIndexCoverageScope): TIndexCoverageOptions;
    function Analyze(AScope: TIndexCoverageScope): TIndexCoverage;
    function ItemOf(const AResult: TIndexCoverage; const AUnitName: string): TIndexCoverageItem;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Projekt-Units geben ihre uses-Listen her; die der Bibliothek erst mit Scope Library_ bzw. All.
    /// </summary>
    [Test]
    procedure ScopeSelectsWhoseUsesCount;
    /// <summary>Der Grund kommt aus dem Speicher des Index; ohne Eintrag gilt NotOnPaths.</summary>
    [Test]
    procedure ReasonComesFromTheStore;
    [Test]
    procedure UnknownReasonIsNotOnPaths;
    /// <summary>Läuft ein Aufbau, kann die Unit noch kommen.</summary>
    [Test]
    procedure RunningBuildMarksTheGapAsBuilding;
    /// <summary>Inaktiver Zweig: kein Befund für die Regeln, aber in der Liste.</summary>
    [Test]
    procedure InactiveBranchHasNoConsequences;
    [Test]
    procedure InactiveUnitThatIsInTheIndexIsNoGap;
    /// <summary>Unit mit Parserfehler: Lücke für alle, die sie einbinden, obwohl sie im Index steht.</summary>
    [Test]
    procedure ParseErrorUnitIsAGapForItsUsers;
    [Test]
    procedure NamespacesResolveShortNames;
    [Test]
    procedure SortedByUsersThenName;
    [Test]
    procedure BothSectionsAreCounted;
    [Test]
    procedure ExamplesAreLimited;
    /// <summary>Nur die Lücken einer Unit, per Name oder Dateipfad.</summary>
    [Test]
    procedure UnitFilterKeepsOnlyGapsOfThatUnit;
    [Test]
    procedure RulesAreOnlyReportedWithConsequences;
    [Test]
    procedure HintsSayWhyTheRuntimeIsMissing;
    [Test]
    procedure NoteCountsMissingUsesOfOneUnit;
    [Test]
    procedure EmptyIndexHasNoGaps;
  end;

  [TestFixture]
  TIndexCoverageReportTests = class
  private
    FOldLanguage: TTextLanguage;
    function Sample: TIndexCoverage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MarkdownListsGapsRulesAndHints;
    [Test]
    procedure MarkdownLimitsRowsAndSeparatesInactive;
    [Test]
    procedure MarkdownWithoutGapsSaysSo;
    [Test]
    procedure MarkdownIsGermanInGermanProcess;
    [Test]
    procedure JsonHasAllFields;
    /// <summary>Der Namensindex der Bibliothek ist eine eigene Stufe mit Zahl der Units und Namen (#4020); ohne Angabe
    /// steht nichts.</summary>
    [Test]
    procedure LibraryNamesAreAStageOfTheirOwn;
    [Test]
    procedure ReasonsHaveNamesAndTexts;
    [Test]
    procedure NoteTextIsEmptyWithoutGaps;
    /// <summary>Ohne einzelne Datei gilt die Zahl für das ganze Projekt, nicht für eine Unit.</summary>
    [Test]
    procedure NoteTextForTheWholeProject;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Coverage.Report;

{ TIndexCoverageAnalysisTests }

procedure TIndexCoverageAnalysisTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  Supports(FIndex, IIndexGaps, FGaps);
end;

procedure TIndexCoverageAnalysisTests.TearDown;
begin
  FGaps := nil;
  FIndex := nil;
end;

procedure TIndexCoverageAnalysisTests.AddUnit(const AName: string; ALibrary: Boolean;
  const AInterfaceUses, AImplementationUses, AInactiveUses: TArray<string>; AErrorLine: Integer);
var
  mUnit: TUnitIndex;
begin
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := AName;
  mUnit.FileName := 'C:\X\' + AName + '.pas';
  mUnit.Library_ := ALibrary;
  mUnit.InterfaceUses := AInterfaceUses;
  mUnit.ImplementationUses := AImplementationUses;
  mUnit.InactiveUses := AInactiveUses;
  mUnit.ParseErrorLine := AErrorLine;
  FIndex.AddUnit(mUnit);
end;

function TIndexCoverageAnalysisTests.Options(AScope: TIndexCoverageScope): TIndexCoverageOptions;
begin
  Result := TIndexCoverageOptions.Default;
  Result.Scope := AScope;
end;

function TIndexCoverageAnalysisTests.Analyze(AScope: TIndexCoverageScope): TIndexCoverage;
begin
  Result := TIndexCoverageAnalysis.Analyze(FIndex, Options(AScope));
end;

function TIndexCoverageAnalysisTests.ItemOf(const AResult: TIndexCoverage;
  const AUnitName: string): TIndexCoverageItem;
var
  mItem: TIndexCoverageItem;
begin
  Result := Default(TIndexCoverageItem);
  for mItem in AResult.Items do
  begin
    if SameText(mItem.Gap.UnitName, AUnitName) then
    begin
      Exit(mItem);
    end;
  end;
  Assert.Fail('Keine Lücke für ' + AUnitName);
end;

procedure TIndexCoverageAnalysisTests.ScopeSelectsWhoseUsesCount;
var
  mResult: TIndexCoverage;
begin
  AddUnit('P', False, ['Present', 'Gone']);
  AddUnit('Present', True, ['LibGone']);
  mResult := Analyze(TIndexCoverageScope.Project);
  Assert.AreEqual(1, Integer(Length(mResult.Items)));
  Assert.AreEqual('Gone', mResult.Items[0].Gap.UnitName);
  Assert.AreEqual(1, mResult.Items[0].Users);
  Assert.AreEqual(1, mResult.Items[0].ProjectUsers);
  Assert.AreEqual(1, mResult.Missing);
  mResult := Analyze(TIndexCoverageScope.Library_);
  Assert.AreEqual(1, Integer(Length(mResult.Items)));
  Assert.AreEqual('LibGone', mResult.Items[0].Gap.UnitName);
  Assert.AreEqual(0, mResult.Items[0].ProjectUsers, 'nur eine Bibliotheks-Unit bindet sie ein');
  mResult := Analyze(TIndexCoverageScope.All);
  Assert.AreEqual(2, Integer(Length(mResult.Items)));
  Assert.AreEqual(2, mResult.UnitCount);
end;

procedure TIndexCoverageAnalysisTests.ReasonComesFromTheStore;
var
  mResult: TIndexCoverage;
begin
  AddUnit('P', False, ['Gone', 'Elsewhere']);
  FGaps.Note(TIndexGap.Make('Gone', TIndexGapReason.CompiledOnly, '.dcu'));
  FGaps.Note(TIndexGap.Make('Elsewhere', TIndexGapReason.Excluded, 'C:\Skip\**'));
  mResult := Analyze(TIndexCoverageScope.Project);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.CompiledOnly, ItemOf(mResult, 'Gone').Gap.Reason);
  Assert.AreEqual('.dcu', ItemOf(mResult, 'Gone').Gap.Detail);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.Excluded, ItemOf(mResult, 'Elsewhere').Gap.Reason);
end;

procedure TIndexCoverageAnalysisTests.UnknownReasonIsNotOnPaths;
begin
  AddUnit('P', False, ['Gone']);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.NotOnPaths, ItemOf(Analyze(TIndexCoverageScope.Project), 'Gone').Gap.Reason);
end;

procedure TIndexCoverageAnalysisTests.RunningBuildMarksTheGapAsBuilding;
var
  mResult: TIndexCoverage;
begin
  AddUnit('P', False, ['Later']);
  FGaps.BeginBuild;
  mResult := Analyze(TIndexCoverageScope.Project);
  Assert.IsTrue(mResult.Building);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.Building, ItemOf(mResult, 'Later').Gap.Reason);
  FGaps.EndBuild;
  mResult := Analyze(TIndexCoverageScope.Project);
  Assert.IsFalse(mResult.Building);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.NotOnPaths, ItemOf(mResult, 'Later').Gap.Reason);
end;

procedure TIndexCoverageAnalysisTests.InactiveBranchHasNoConsequences;
var
  mResult: TIndexCoverage;
  mOptions: TIndexCoverageOptions;
begin
  AddUnit('P', False, [], [], ['Hidden']);
  mOptions := Options(TIndexCoverageScope.Project);
  mOptions.Rules := [TIndexDependentRule.Make('unresolved-identifier', False)];
  mResult := TIndexCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.AreEqual(1, Integer(Length(mResult.Items)));
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.InactiveBranch, mResult.Items[0].Gap.Reason);
  Assert.AreEqual<TIndexUsesSection>(TIndexUsesSection.Inactive, mResult.Items[0].Examples[0].Section);
  Assert.AreEqual(0, mResult.Missing, 'ein inaktiver Zweig ändert für die Regeln nichts');
  Assert.AreEqual(0, Integer(Length(mResult.Rules)));
end;

procedure TIndexCoverageAnalysisTests.InactiveUnitThatIsInTheIndexIsNoGap;
begin
  AddUnit('P', False, [], [], ['Hidden']);
  AddUnit('Hidden', False, []);
  Assert.AreEqual(0, Integer(Length(Analyze(TIndexCoverageScope.Project).Items)));
end;

procedure TIndexCoverageAnalysisTests.ParseErrorUnitIsAGapForItsUsers;
var
  mResult: TIndexCoverage;
  mItem: TIndexCoverageItem;
begin
  AddUnit('Broken', False, [], [], [], 4);
  AddUnit('P', False, ['Broken']);
  AddUnit('Q', False, [], ['Broken']);
  mResult := Analyze(TIndexCoverageScope.Project);
  mItem := ItemOf(mResult, 'Broken');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.ParseError, mItem.Gap.Reason);
  Assert.AreEqual(4, mItem.Gap.Line);
  Assert.AreEqual(2, mItem.Users);
  Assert.AreEqual(1, mResult.Missing);
end;

procedure TIndexCoverageAnalysisTests.NamespacesResolveShortNames;
var
  mOptions: TIndexCoverageOptions;
begin
  AddUnit('Vcl.Forms', True, []);
  AddUnit('P', False, ['Forms']);
  Assert.AreEqual(1, Integer(Length(Analyze(TIndexCoverageScope.Project).Items)));
  mOptions := Options(TIndexCoverageScope.Project);
  mOptions.Namespaces := ['System', 'Vcl'];
  Assert.AreEqual(0, Integer(Length(TIndexCoverageAnalysis.Analyze(FIndex, mOptions).Items)));
end;

procedure TIndexCoverageAnalysisTests.SortedByUsersThenName;
var
  mResult: TIndexCoverage;
begin
  AddUnit('P1', False, ['Zed', 'Alpha', 'Common']);
  AddUnit('P2', False, ['Common', 'Beta']);
  mResult := Analyze(TIndexCoverageScope.Project);
  Assert.AreEqual(4, Integer(Length(mResult.Items)));
  Assert.AreEqual('Common', mResult.Items[0].Gap.UnitName);
  Assert.AreEqual('Alpha', mResult.Items[1].Gap.UnitName);
  Assert.AreEqual('Beta', mResult.Items[2].Gap.UnitName);
  Assert.AreEqual('Zed', mResult.Items[3].Gap.UnitName);
end;

procedure TIndexCoverageAnalysisTests.BothSectionsAreCounted;
var
  mItem: TIndexCoverageItem;
begin
  AddUnit('P', False, ['Gone'], ['Gone']);
  mItem := ItemOf(Analyze(TIndexCoverageScope.Project), 'Gone');
  Assert.AreEqual(2, mItem.Users);
  Assert.AreEqual<TIndexUsesSection>(TIndexUsesSection.Interface_, mItem.Examples[0].Section);
  Assert.AreEqual<TIndexUsesSection>(TIndexUsesSection.Implementation_, mItem.Examples[1].Section);
end;

procedure TIndexCoverageAnalysisTests.ExamplesAreLimited;
var
  mOptions: TIndexCoverageOptions;
  mItem: TIndexCoverageItem;
begin
  AddUnit('A', False, ['Gone']);
  AddUnit('B', False, ['Gone']);
  AddUnit('C', False, ['Gone']);
  AddUnit('D', False, ['Gone']);
  mItem := ItemOf(Analyze(TIndexCoverageScope.Project), 'Gone');
  Assert.AreEqual(4, mItem.Users);
  Assert.AreEqual(TIndexCoverageAnalysis.cDefaultExamples, Integer(Length(mItem.Examples)));
  mOptions := Options(TIndexCoverageScope.Project);
  mOptions.MaxExamples := 1;
  mItem := ItemOf(TIndexCoverageAnalysis.Analyze(FIndex, mOptions), 'Gone');
  Assert.AreEqual(1, Integer(Length(mItem.Examples)));
end;

procedure TIndexCoverageAnalysisTests.UnitFilterKeepsOnlyGapsOfThatUnit;
var
  mOptions: TIndexCoverageOptions;
  mResult: TIndexCoverage;
begin
  AddUnit('A', False, ['OnlyA', 'Both']);
  AddUnit('B', False, ['OnlyB', 'Both']);
  mOptions := Options(TIndexCoverageScope.Project);
  mOptions.UnitFilter := 'a';
  mResult := TIndexCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.AreEqual(2, Integer(Length(mResult.Items)));
  mOptions.UnitFilter := 'C:\X\B.pas';
  mResult := TIndexCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.AreEqual(2, Integer(Length(mResult.Items)));
  Assert.AreEqual('Both', mResult.Items[0].Gap.UnitName, 'auch die gemeinsame Lücke zählt alle Nutzer');
  Assert.AreEqual(2, mResult.Items[0].Users);
  mOptions.UnitFilter := 'Unbekannt';
  Assert.AreEqual(0, Integer(Length(TIndexCoverageAnalysis.Analyze(FIndex, mOptions).Items)));
end;

procedure TIndexCoverageAnalysisTests.RulesAreOnlyReportedWithConsequences;
var
  mOptions: TIndexCoverageOptions;
  mResult: TIndexCoverage;
begin
  mOptions := Options(TIndexCoverageScope.Project);
  mOptions.Rules := [TIndexDependentRule.Make('quiet-rule', False), TIndexDependentRule.Make('partial-rule', True)];
  mResult := TIndexCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.AreEqual(0, Integer(Length(mResult.Rules)), 'ohne Lücke keine Regeln');
  AddUnit('P', False, ['Gone']);
  mResult := TIndexCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.AreEqual(2, Integer(Length(mResult.Rules)));
  Assert.AreEqual('quiet-rule', mResult.Rules[0].Id);
  Assert.IsFalse(mResult.Rules[0].Partial);
  Assert.IsTrue(mResult.Rules[1].Partial);
end;

procedure TIndexCoverageAnalysisTests.HintsSayWhyTheRuntimeIsMissing;
var
  mOptions: TIndexCoverageOptions;
  mResult: TIndexCoverage;
begin
  AddUnit('P', False, ['Gone']);
  mOptions := Options(TIndexCoverageScope.Project);
  mOptions.LibraryPathsIndexed := False;
  mResult := TIndexCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.IsTrue(TIndexCoverageHint.NoRuntimeSources in mResult.Hints);
  Assert.IsTrue(TIndexCoverageHint.LibraryPathsOff in mResult.Hints);
  AddUnit('System', True, []);
  mResult := Analyze(TIndexCoverageScope.Project);
  Assert.IsFalse(TIndexCoverageHint.NoRuntimeSources in mResult.Hints);
  Assert.IsFalse(TIndexCoverageHint.LibraryPathsOff in mResult.Hints, 'Vorgabe: Bibliothekspfade an');
end;

procedure TIndexCoverageAnalysisTests.NoteCountsMissingUsesOfOneUnit;
var
  mNote: TIndexCoverageNote;
begin
  AddUnit('P', False, ['Gone', 'Present'], ['Forms']);
  AddUnit('Present', True, []);
  AddUnit('Vcl.Forms', True, []);
  mNote := TIndexCoverageAnalysis.NoteFor(FIndex, 'P', [], 5);
  Assert.IsTrue(mNote.Any);
  Assert.AreEqual(2, mNote.MissingUnits);
  Assert.AreEqual(5, mNote.Rules);
  mNote := TIndexCoverageAnalysis.NoteFor(FIndex, 'C:\X\P.pas', ['Vcl'], 5);
  Assert.AreEqual(1, mNote.MissingUnits);
  mNote := TIndexCoverageAnalysis.NoteFor(FIndex, 'Present', [], 5);
  Assert.IsFalse(mNote.Any);
  mNote := TIndexCoverageAnalysis.NoteFor(FIndex, 'Unbekannt', [], 5);
  Assert.IsFalse(mNote.Any);
  Assert.AreEqual(0, mNote.Rules);
end;

procedure TIndexCoverageAnalysisTests.EmptyIndexHasNoGaps;
var
  mResult: TIndexCoverage;
begin
  mResult := Analyze(TIndexCoverageScope.All);
  Assert.AreEqual(0, Integer(Length(mResult.Items)));
  Assert.AreEqual(0, mResult.Missing);
  Assert.IsTrue(mResult.Hints = []);
end;

{ TIndexCoverageReportTests }

procedure TIndexCoverageReportTests.Setup;
begin
  FOldLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
end;

procedure TIndexCoverageReportTests.TearDown;
begin
  TAtlasLocale.Use(FOldLanguage);
end;

function TIndexCoverageReportTests.Sample: TIndexCoverage;
var
  mItem: TIndexCoverageItem;
begin
  Result := Default(TIndexCoverage);
  Result.UnitCount := 1200;
  Result.Generation := 7;
  Result.Missing := 2;
  mItem := Default(TIndexCoverageItem);
  mItem.Gap := TIndexGap.Make('Vcl.Foo', TIndexGapReason.NotOnPaths);
  mItem.Users := 14;
  mItem.ProjectUsers := 3;
  mItem.Examples := [TIndexGapUser.Make('Main', TIndexUsesSection.Interface_),
    TIndexGapUser.Make('Other', TIndexUsesSection.Implementation_)];
  Result.Items := [mItem];
  mItem := Default(TIndexCoverageItem);
  mItem.Gap := TIndexGap.Make('Comp', TIndexGapReason.CompiledOnly, '.dcu');
  mItem.Users := 1;
  Result.Items := Result.Items + [mItem];
  mItem := Default(TIndexCoverageItem);
  mItem.Gap := TIndexGap.Make('Hidden', TIndexGapReason.InactiveBranch);
  mItem.Users := 1;
  Result.Items := Result.Items + [mItem];
  Result.Rules := [TIndexDependentRule.Make('unresolved-identifier', False),
    TIndexDependentRule.Make('inherited-call', True)];
  Result.Hints := [TIndexCoverageHint.NoRuntimeSources];
end;

procedure TIndexCoverageReportTests.MarkdownListsGapsRulesAndHints;
var
  mText: string;
begin
  mText := TIndexCoverageReport.Markdown(Sample);
  Assert.Contains(mText, '# Index gaps: 2 missing units (index of 1200 units)');
  Assert.Contains(mText, 'These rules stay quiet for units that use a missing unit: `unresolved-identifier`');
  Assert.Contains(mText, 'These rules then check only in part: `inherited-call`');
  Assert.Contains(mText, '| `Vcl.Foo` | not found on any search or library path | 14 (3 of them project units) |');
  Assert.Contains(mText, '`Main` (interface), `Other` (implementation), … 12 more');
  Assert.Contains(mText, '| `Comp` | only available compiled (.dcu), no source |');
  Assert.Contains(mText, 'System is missing');
end;

procedure TIndexCoverageReportTests.MarkdownLimitsRowsAndSeparatesInactive;
var
  mText: string;
begin
  mText := TIndexCoverageReport.Markdown(Sample, 1);
  Assert.IsFalse(mText.Contains('`Comp`'), 'Limit 1: nur die erste Lücke');
  Assert.Contains(mText, '… 1 more');
  Assert.Contains(mText, '## Only in inactive {$IFDEF} branches (no consequences for the rules)');
  Assert.Contains(mText, '| `Hidden` | only used in an inactive {$IFDEF} branch |');
  mText := TIndexCoverageReport.Markdown(Sample, -1);
  Assert.Contains(mText, '`Comp`');
end;

procedure TIndexCoverageReportTests.MarkdownWithoutGapsSaysSo;
var
  mResult: TIndexCoverage;
  mText: string;
begin
  mResult := Default(TIndexCoverage);
  mResult.UnitCount := 12;
  mText := TIndexCoverageReport.Markdown(mResult);
  Assert.Contains(mText, '# Index gaps: none (index of 12 units)');
  Assert.IsFalse(mText.Contains('|'), 'keine Tabelle');
  mResult.Building := True;
  Assert.Contains(TIndexCoverageReport.Markdown(mResult), 'still being built');
end;

procedure TIndexCoverageReportTests.MarkdownIsGermanInGermanProcess;
var
  mText: string;
begin
  TAtlasLocale.Use(TTextLanguage.German);
  mText := TIndexCoverageReport.Markdown(Sample);
  Assert.Contains(mText, '# Index-Lücken: 2 fehlende Units (Index mit 1200 Units)');
  Assert.Contains(mText, 'auf keinem Such- oder Bibliothekspfad gefunden');
end;

procedure TIndexCoverageReportTests.LibraryNamesAreAStageOfTheirOwn;
var
  mResult: TIndexCoverage;
  mValue: TJSONValue;
begin
  mResult := Default(TIndexCoverage);
  Assert.DoesNotContain(TIndexCoverageReport.Markdown(mResult), 'name index');
  Assert.DoesNotContain(TIndexCoverageReport.Json(mResult), 'libraryNames');
  mResult.LibraryNames := TLibraryNameStage.Make(TLibraryNameState.Ready, 9214, 412000);
  Assert.Contains(TIndexCoverageReport.Markdown(mResult), 'name index: 412000 names from 9214 units');
  mValue := TJSONObject.ParseJSONValue(TIndexCoverageReport.Json(mResult));
  try
    Assert.AreEqual('ready', mValue.GetValue<string>('libraryNames.state'));
    Assert.AreEqual(9214, mValue.GetValue<Integer>('libraryNames.units'));
    Assert.AreEqual(412000, mValue.GetValue<Integer>('libraryNames.names'));
  finally
    mValue.Free;
  end;
  mResult.LibraryNames := TLibraryNameStage.Make(TLibraryNameState.Pending, 0, 0);
  Assert.Contains(TIndexCoverageReport.Markdown(mResult), 'not built yet');
  mResult.LibraryNames := TLibraryNameStage.Make(TLibraryNameState.Off, 0, 0);
  Assert.Contains(TIndexCoverageReport.Markdown(mResult), 'index.libraryNames is off');
  mResult.LibraryNames := TLibraryNameStage.Make(TLibraryNameState.Covered, 0, 0);
  Assert.Contains(TIndexCoverageReport.Markdown(mResult), 'index.libraryPaths');
end;

procedure TIndexCoverageReportTests.JsonHasAllFields;
var
  mValue: TJSONValue;
  mRoot, mGap: TJSONObject;
  mGaps, mRules, mHints, mExamples: TJSONArray;
begin
  mValue := TJSONObject.ParseJSONValue(TIndexCoverageReport.Json(Sample));
  try
    Assert.IsTrue(mValue is TJSONObject);
    mRoot := TJSONObject(mValue);
    Assert.AreEqual(1, mRoot.GetValue<Integer>('format'));
    Assert.AreEqual(1200, mRoot.GetValue<Integer>('units'));
    Assert.AreEqual(2, mRoot.GetValue<Integer>('missing'));
    Assert.AreEqual(3, mRoot.GetValue<Integer>('gapCount'));
    Assert.IsFalse(mRoot.GetValue<Boolean>('building'));
    mRules := mRoot.GetValue<TJSONArray>('rules');
    Assert.AreEqual(2, Integer(mRules.Count));
    Assert.AreEqual('inherited-call', TJSONObject(mRules.Items[1]).GetValue<string>('id'));
    Assert.IsTrue(TJSONObject(mRules.Items[1]).GetValue<Boolean>('partial'));
    mHints := mRoot.GetValue<TJSONArray>('hints');
    Assert.AreEqual(1, Integer(mHints.Count));
    Assert.AreEqual('noRuntimeSources', mHints.Items[0].Value);
    mGaps := mRoot.GetValue<TJSONArray>('gaps');
    Assert.AreEqual(3, Integer(mGaps.Count));
    mGap := TJSONObject(mGaps.Items[0]);
    Assert.AreEqual('Vcl.Foo', mGap.GetValue<string>('unit'));
    Assert.AreEqual('notOnPaths', mGap.GetValue<string>('reason'));
    Assert.AreEqual(14, mGap.GetValue<Integer>('users'));
    Assert.AreEqual(3, mGap.GetValue<Integer>('projectUsers'));
    mExamples := mGap.GetValue<TJSONArray>('examples');
    Assert.AreEqual(2, Integer(mExamples.Count));
    Assert.AreEqual('implementation', TJSONObject(mExamples.Items[1]).GetValue<string>('section'));
    Assert.AreEqual('.dcu', TJSONObject(mGaps.Items[1]).GetValue<string>('detail'));
    Assert.AreEqual('inactiveBranch', TJSONObject(mGaps.Items[2]).GetValue<string>('reason'));
  finally
    mValue.Free;
  end;
end;

procedure TIndexCoverageReportTests.ReasonsHaveNamesAndTexts;
var
  mReason: TIndexGapReason;
  mGap: TIndexGap;
begin
  for mReason := Low(TIndexGapReason) to High(TIndexGapReason) do
  begin
    mGap := TIndexGap.Make('X', mReason, 'detail', 5);
    Assert.AreNotEqual('', TIndexCoverageReport.ReasonName(mReason));
    Assert.AreNotEqual('', TIndexCoverageReport.ReasonText(mGap));
  end;
  Assert.AreEqual('notOnPaths', TIndexCoverageReport.ReasonName(TIndexGapReason.NotOnPaths));
  Assert.AreEqual('read with a parser error (line 5)',
    TIndexCoverageReport.ReasonText(TIndexGap.Make('X', TIndexGapReason.ParseError, '', 5)));
  Assert.AreEqual('file not readable',
    TIndexCoverageReport.ReasonText(TIndexGap.Make('X', TIndexGapReason.ParseError)));
  Assert.AreEqual('excluded by index.exclude (**\Skip\**)',
    TIndexCoverageReport.ReasonText(TIndexGap.Make('X', TIndexGapReason.Excluded, '**\Skip\**')));
end;

procedure TIndexCoverageReportTests.NoteTextIsEmptyWithoutGaps;
var
  mNote: TIndexCoverageNote;
begin
  mNote := Default(TIndexCoverageNote);
  Assert.AreEqual('', TIndexCoverageReport.NoteText(mNote));
  mNote.MissingUnits := 3;
  mNote.Rules := 5;
  Assert.Contains(TIndexCoverageReport.NoteText(mNote), '3 units this unit uses are missing in the index');
  Assert.Contains(TIndexCoverageReport.NoteText(mNote), 'get_index_coverage');
end;

procedure TIndexCoverageReportTests.NoteTextForTheWholeProject;
var
  mNote: TIndexCoverageNote;
begin
  mNote := Default(TIndexCoverageNote);
  mNote.WholeProject := True;
  Assert.AreEqual('', TIndexCoverageReport.NoteText(mNote), 'nichts fehlt');
  mNote.MissingUnits := 2;
  mNote.Rules := 4;
  Assert.Contains(TIndexCoverageReport.NoteText(mNote), '2 units that units of the project use are missing');
  Assert.Contains(TIndexCoverageReport.NoteText(mNote), '4 rules');
  Assert.Contains(TIndexCoverageReport.NoteText(mNote), 'get_index_coverage');
end;

end.
