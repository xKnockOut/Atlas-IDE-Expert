unit Atlas.Common.Architecture.Report.Tests;

// Tests der Ausgaben der Architekturübersicht (#1118): Markdown, JSON, HTML
// (offline, Daten eingebettet), MCP-Abschnitte und Unit-Steckbrief;
// Zuordnung der Units mit Erklärung (#1368).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TArchitectureReportTests = class
  public
    [Test]
    procedure MarkdownHasAllSections;
    [Test]
    procedure JsonIsValidAndComplete;
    [Test]
    procedure HtmlEmbedsDataWithoutExternalLinks;
    /// <summary>Die Karte erscheint in der Sprache der Servertexte (#1458).</summary>
    [Test]
    procedure HtmlFollowsLanguage;
    [Test]
    procedure TextSectionsAndLimit;
    [Test]
    procedure UnitProfileText;
    [Test]
    procedure ParsesSections;
    [Test]
    procedure SameOverviewSameReports;
    [Test]
    procedure TemplateHasPlaceholdersOnce;
    [Test]
    procedure ReportsCarryComparison;
    /// <summary>Feinheit γ (#1366): im Kopf nur, wenn sie von 1,0 abweicht; JSON immer.</summary>
    [Test]
    procedure HeaderNamesChangedResolution;
    [Test]
    procedure NamesParentOfSplitSubsystem;
    [Test]
    procedure MarksFoundation;
    [Test]
    procedure ExplainsAssignment;
    [Test]
    procedure WithoutExplainAssignmentUnchanged;
    [Test]
    procedure AssignmentFoundationRowDoesNotCount;
    [Test]
    procedure ExplanationNamesActiveSettings;
    [Test]
    procedure EnglishMarkdownWithoutFindingsIsEnglish;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.UsesLocator,
  Atlas.Common.Architecture.Overview,
  Atlas.Common.Architecture.Overview.Model,
  Atlas.Common.Architecture.Grouping,
  Atlas.Common.Architecture.Layout,
  Atlas.Common.Architecture.Report,
  Atlas.Common.Architecture.Internals.MapTemplate,
  Atlas.Common.Architecture.Internals.MapTemplateEn,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Architecture.Snapshot,
  Atlas.Common.Architecture.Comparison,
  Atlas.Common.Architecture.UsesGraph.Tests,
  Atlas.Common.Architecture.Overview.Tests,
  Atlas.Common.Architecture.Contract;

/// <summary>Drei Namensräume wie in den Übersichtstests, dazu ein Zyklus über implementation in Data und eine
/// Fundstelle für Ui.Main → Data.Model.</summary>
function Sample: TArchitectureOverview;
var
  mUnits: TArray<TUnitIndex>;
  mGraph: TUsesGraph;
  mLocator: TUsesLocator;
  mFiles: TDictionary<string, string>;
begin
  mUnits := nil;
  mUnits := mUnits + [UsesUnit('App.Core.Base', nil, nil), UsesUnit('App.Core.Types', ['App.Core.Base'], nil),
    UsesUnit('App.Core.Log', ['App.Core.Base', 'App.Core.Types'], nil),
    UsesUnit('App.Core.Util', ['App.Core.Base', 'App.Core.Types'], nil)];
  mUnits := mUnits + [UsesUnit('App.Data.Db', nil, ['App.Core.Base', 'App.Data.Cache']), UsesUnit('App.Data.Model',
    ['App.Data.Db'], nil), UsesUnit('App.Data.Query', ['App.Data.Db', 'App.Data.Model'], nil),
    UsesUnit('App.Data.Cache', ['App.Data.Query', 'App.Data.Model'], nil)];
  mUnits := mUnits + [UsesUnit('App.Ui.Theme', nil, nil), UsesUnit('App.Ui.Grid', ['App.Ui.Theme'], nil),
    UsesUnit('App.Ui.Form', ['App.Ui.Theme', 'App.Ui.Grid'], nil),
    UsesUnit('App.Ui.Main', ['App.Ui.Form', 'App.Ui.Grid'], ['App.Data.Model'])];
  mFiles := nil;
  mGraph := nil;
  mLocator := nil;
  try
    mFiles := TDictionary<string, string>.Create;
    mFiles.Add(mUnits[11].FileName, 'unit App.Ui.Main;'#10'interface'#10'uses App.Ui.Form, App.Ui.Grid;'#10 +
      'implementation'#10'uses'#10'  App.Data.Model;'#10'end.');
    mGraph := TUsesGraph.Create(mUnits, TUsesGraphOptions.Default);
    mLocator := TUsesLocator.Create(
      function(const AFileName: string; out AText: string): Boolean
      begin
        Result := mFiles.TryGetValue(AFileName, AText);
      end,
      function(const AFileName: string): TArray<string>
      begin
        Result := nil;
      end);
    Result := TArchitectureAnalyzer.Analyze(mGraph, mLocator, 5);
  finally
    mLocator.Free;
    mGraph.Free;
    mFiles.Free;
  end;
  Result.Title := 'Beispiel';
  Result.Root := 'C:\Projekt';
  Result.Scope := 'projectGroup';
  Result.Created := EncodeDate(2026, 10, 23) + EncodeTime(10, 30, 0, 0);
  Result.Generation := 7;
  Result.DurationMs := 12;
end;

function Item(ARoot: TJSONObject; const AArray: string; AIndex: Integer): TJSONObject;
begin
  Result := ARoot.GetValue<TJSONArray>(AArray).Items[AIndex] as TJSONObject;
end;

{ TArchitectureReportTests }

procedure TArchitectureReportTests.MarkdownHasAllSections;
var
  mText: string;
begin
  mText := TArchitectureReport.Markdown(Sample);
  Assert.StartsWith('# Architektur: Beispiel', mText);
  Assert.Contains(mText, 'Stand 2026-10-23 10:30 · Index-Generation 7 · Rechendauer 12 ms');
  Assert.Contains(mText, 'Units: 12 · uses-Kanten: 18 · Teilsysteme: 3 · Zyklen: 1');
  Assert.Contains(mText, '## Zentrale Units');
  Assert.Contains(mText, '| 1 | App.Core.Base | Core | 4 | 4 | 0 | Fundament |');
  Assert.Contains(mText, '## Teilsysteme');
  Assert.Contains(mText, '### Data');
  Assert.Contains(mText, '## Ausreißer');
  Assert.Contains(mText, '### 1. Zyklus über implementation');
  Assert.Contains(mText, 'App.Data.Db → App.Data.Cache (implementation)');
  Assert.Contains(mText, '| App.Ui.Main | App.Data.Model | implementation | Ui → Data | selten (1 hin, 0 zurück) | ' +
    'App/Ui/Main.pas:6:3 |');
end;

procedure TArchitectureReportTests.JsonIsValidAndComplete;
var
  mData: TArchitectureOverview;
  mValue: TJSONValue;
  mRoot: TJSONObject;
begin
  mData := Sample;
  mValue := TJSONObject.ParseJSONValue(TArchitectureReport.Json(mData, TArchitectureLayouter.Compute(mData)));
  try
    Assert.IsNotNull(mValue);
    mRoot := mValue as TJSONObject;
    Assert.AreEqual(1, mRoot.GetValue<Integer>('format'));
    Assert.AreEqual('Beispiel', mRoot.GetValue<string>('title'));
    Assert.AreEqual('2026-10-23T10:30:00', mRoot.GetValue<string>('created'));
    Assert.AreEqual(12, Integer(mRoot.GetValue<TJSONArray>('units').Count));
    Assert.AreEqual(18, Integer(mRoot.GetValue<TJSONArray>('edges').Count));
    Assert.AreEqual(3, mRoot.GetValue<Integer>('summary.subsystems'));
    Assert.AreEqual('App/Core/Base.pas', Item(mRoot, 'units', 0).GetValue<string>('file'));
    Assert.AreEqual('foundation', Item(mRoot, 'units', 0).GetValue<string>('role'));
    Assert.AreEqual('implementation', Item(mRoot, 'crossLinks', 1).GetValue<string>('section'));
    Assert.AreEqual(6, Item(mRoot, 'crossLinks', 1).GetValue<Integer>('line'));
    Assert.AreEqual(3, Item(mRoot, 'crossLinks', 1).GetValue<Integer>('character'));
    Assert.IsFalse(Item(mRoot, 'cycles', 0).GetValue<Boolean>('interfaceOnly'));
    Assert.IsTrue(Item(mRoot, 'subsystems', 0).GetValue<Double>('r') > 0);
  finally
    mValue.Free;
  end;
end;

procedure TArchitectureReportTests.HtmlEmbedsDataWithoutExternalLinks;
var
  mData: TArchitectureOverview;
  mHtml: string;
begin
  mData := Sample;
  mData.Title := 'A</script><b>';
  mHtml := TArchitectureReport.Html(mData);
  Assert.StartsWith('<!doctype html>', mHtml);
  Assert.Contains(mHtml, '<title>Architektur: A&lt;/script&gt;&lt;b&gt;</title>');
  Assert.Contains(mHtml, '"title":"A<\/script><b>"');
  Assert.DoesNotContain(mHtml, '{{DATA}}');
  Assert.DoesNotContain(mHtml, '{{TITLE}}');
  Assert.DoesNotContain(mHtml, 'src="http');
  Assert.DoesNotContain(mHtml, 'href="http');
  Assert.Contains(mHtml, '"name":"App.Core.Base"');
  Assert.Contains(mHtml, 'Weg zeigen');
  Assert.Contains(mHtml, 'Zyklen markieren');
end;

procedure TArchitectureReportTests.HtmlFollowsLanguage;
var
  mHtml: string;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mHtml := TArchitectureReport.Html(Sample);
  finally
    TAtlasLocale.Use(TTextLanguage.German);
  end;
  Assert.Contains(mHtml, '<html lang="en">');
  Assert.Contains(mHtml, 'Show path');
  Assert.IsFalse(Pos('Weg zeigen', mHtml) > 0, 'kein deutscher Knopf');
  Assert.Contains(mHtml, '"name":"App.Core.Base"');
  // Beide Vorlagen sind gleich aufgebaut.
  Assert.AreEqual(Integer(Length(ArchitectureMapHtml.Split([#10]))),
    Integer(Length(ArchitectureMapHtmlEn.Split([#10]))));
end;

procedure TArchitectureReportTests.TextSectionsAndLimit;
var
  mData: TArchitectureOverview;
  mText: string;
begin
  mData := Sample;
  mText := TArchitectureReport.Text(mData, TArchitectureSection.Overview, 30);
  Assert.Contains(mText, 'Architektur Beispiel (Projektgruppe, ohne Bibliotheks-Units)');
  Assert.Contains(mText, 'Core: 4 Units, Zusammenhalt');
  mText := TArchitectureReport.Text(mData, TArchitectureSection.Central, 2);
  Assert.Contains(mText, 'App.Core.Base | Core | 4 | 4 | 0 | Fundament');
  Assert.Contains(mText, '… 3 weitere (insgesamt 5)');
  mText := TArchitectureReport.Text(mData, TArchitectureSection.Cycles, 30);
  Assert.Contains(mText, '1. Zyklus über implementation: App.Data.');
  mText := TArchitectureReport.Text(mData, TArchitectureSection.CrossLinks, 30);
  Assert.Contains(mText, 'App.Ui.Main → App.Data.Model (implementation, App/Ui/Main.pas:6:3) Ui → Data, selten');
  mText := TArchitectureReport.Text(mData, TArchitectureSection.Subsystems, 1);
  Assert.Contains(mText, '… 2 weitere (insgesamt 3)');
end;

procedure TArchitectureReportTests.UnitProfileText;
var
  mData: TArchitectureOverview;
  mText: string;
begin
  mData := Sample;
  mText := TArchitectureReport.UnitText(mData, 'app.data.model');
  Assert.StartsWith('App.Data.Model (App/Data/Model.pas)', mText);
  Assert.Contains(mText, 'Teilsystem: Data');
  Assert.Contains(mText, 'verwendet von: App.Data.Cache, App.Data.Query, App.Ui.Main');
  Assert.Contains(mText, 'Querverbindung: App.Ui.Main → App.Data.Model');
  Assert.Contains(TArchitectureReport.UnitText(mData, 'Fehlt'), 'nicht in der Architekturübersicht');
end;

procedure TArchitectureReportTests.ParsesSections;
var
  mSection: TArchitectureSection;
begin
  Assert.IsTrue(TArchitectureReport.ParseSection('', mSection));
  Assert.AreEqual<TArchitectureSection>(TArchitectureSection.Overview, mSection);
  Assert.IsTrue(TArchitectureReport.ParseSection('crosslinks', mSection));
  Assert.AreEqual<TArchitectureSection>(TArchitectureSection.CrossLinks, mSection);
  Assert.IsFalse(TArchitectureReport.ParseSection('alles', mSection));
  Assert.AreEqual('crossLinks', TArchitectureReport.SectionName(TArchitectureSection.CrossLinks));
end;

procedure TArchitectureReportTests.SameOverviewSameReports;
begin
  Assert.AreEqual(TArchitectureReport.Markdown(Sample), TArchitectureReport.Markdown(Sample));
  Assert.AreEqual(TArchitectureReport.Html(Sample), TArchitectureReport.Html(Sample));
end;

procedure TArchitectureReportTests.TemplateHasPlaceholdersOnce;
var
  mHtml: string;
begin
  for mHtml in TArray<string>.Create(ArchitectureMapHtml, ArchitectureMapHtmlEn) do
  begin
    Assert.AreEqual(1, Integer(Length(mHtml.Split(['{{DATA}}'])) - 1));
    Assert.AreEqual(1, Integer(Length(mHtml.Split(['{{TITLE}}'])) - 1));
    Assert.Contains(mHtml, '</html>');
  end;
end;

procedure TArchitectureReportTests.ReportsCarryComparison;
var
  mData, mOlder: TArchitectureOverview;
  mComparison: TArchitectureComparison;
  mText: string;
  mRoot: TJSONValue;
begin
  // Vergleich (#1121): Der alte Stand hatte den Zyklus in Data noch nicht.
  mData := Sample;
  mOlder := mData;
  mOlder.Cycles := nil;
  mComparison := TArchitectureComparer.Compare(TArchitectureSnapshots.FromOverview(mOlder),
    TArchitectureSnapshots.FromOverview(mData));
  Assert.AreEqual(1, Integer(Length(mComparison.NewCycles)));
  mText := TArchitectureReport.Markdown(mData, mComparison);
  Assert.Contains(mText, '- [Vergleich](#vergleich)');
  Assert.Contains(mText, '## Vergleich');
  Assert.Contains(mText, '### Neue Zyklen (1)');
  Assert.DoesNotContain(TArchitectureReport.Markdown(mData), '## Vergleich');
  mText := TArchitectureReport.Json(mData, TArchitectureLayouter.Compute(mData), mComparison,
    TArchitectureComparer.DefaultFailOn);
  mRoot := TJSONObject.ParseJSONValue(mText);
  try
    Assert.IsTrue(mRoot is TJSONObject);
    Assert.AreEqual(1, ((mRoot as TJSONObject).GetValue('comparison') as TJSONObject).GetValue<TJSONArray>(
      'newCycles').Count);
  finally
    mRoot.Free;
  end;
  mText := TArchitectureReport.Html(mData, mComparison, TArchitectureComparer.DefaultFailOn);
  Assert.Contains(mText, '"comparison":{"baseline":');
  Assert.Contains(mText, 'id="vergleich"');
  Assert.Contains(TArchitectureReport.ForFile(mData, 'bericht.htm', mComparison, []), '"comparison":');
  Assert.Contains(TArchitectureReport.ForFile(mData, 'bericht.md', mComparison, []), '## Vergleich');
end;

procedure TArchitectureReportTests.HeaderNamesChangedResolution;
var
  mOverview: TArchitectureOverview;
  mText: string;
begin
  mOverview := Sample;
  mText := TArchitectureReport.Markdown(mOverview);
  // Die Erklärung der Zuordnung (#1368) nennt alle Einstellungen; im Kopf steht γ nur, wenn es abweicht.
  Assert.IsFalse(Pos('Feinheit γ', mText) > 0, 'γ = 1,0 steht nicht im Kopf');
  Assert.Contains(TArchitectureReport.Json(mOverview, TArchitectureLayouter.Compute(mOverview)),
    '"grouping":{"resolution":1,"maxShare":0.25,"minCohesion":0.3,"foundations":"separate"}');
  mOverview.Grouping.Resolution := 2.5;
  mText := TArchitectureReport.Markdown(mOverview);
  Assert.Contains(mText, 'Umfang: Projektgruppe, ohne Bibliotheks-Units, Feinheit γ = 2,5', False);
  Assert.Contains(TArchitectureReport.Text(mOverview, TArchitectureSection.Overview, 10), 'Feinheit γ = 2,5', False);
  Assert.Contains(TArchitectureReport.Json(mOverview, TArchitectureLayouter.Compute(mOverview)),
    '"grouping":{"resolution":2.5,');
  // Die HTML-Seite liest denselben Wert aus den Daten.
  Assert.Contains(TArchitectureReport.Html(mOverview), 'Feinheit γ = ', False);
end;

procedure TArchitectureReportTests.NamesParentOfSplitSubsystem;
var
  mOverview: TArchitectureOverview;
  mJson, mName: string;
begin
  mOverview := Sample;
  mJson := TArchitectureReport.Json(mOverview, TArchitectureLayouter.Compute(mOverview));
  Assert.IsFalse(Pos('"parent"', mJson) > 0, 'ohne Nachteilung kein "parent"');
  Assert.Contains(mJson, '"color":1,"shade":0');
  // Teil eines nachgeteilten Teilsystems (#1364).
  mName := mOverview.Subsystems[0].Name;
  mOverview.Subsystems[0].Parent := 'App';
  mOverview.Subsystems[0].Shade := 1;
  mJson := TArchitectureReport.Json(mOverview, TArchitectureLayouter.Compute(mOverview));
  Assert.Contains(mJson, '"color":0,"shade":1,"parent":"App"');
  Assert.Contains(TArchitectureReport.Markdown(mOverview), '### ' + mName + ' (Teil von App)');
  Assert.Contains(TArchitectureReport.Text(mOverview, TArchitectureSection.Subsystems, 10),
    mName + ' (Teil von App): ');
end;

procedure TArchitectureReportTests.MarksFoundation;
var
  mOverview: TArchitectureOverview;
  mJson, mMarkdown, mText: string;
begin
  mOverview := Sample;
  Assert.IsFalse(Pos('"foundation":true', TArchitectureReport.Json(mOverview, TArchitectureLayouter.Compute(mOverview))) > 0);
  // Teilsystem „Fundament“ (#1365): Kennzeichen, kein Zusammenhalt, Regel als Hinweis.
  mOverview.Subsystems[0].Name := TArchitectureAnalyzer.cFoundationName;
  mOverview.Subsystems[0].Foundation := True;
  mOverview.Subsystems[0].ColorSlot := -1;
  mJson := TArchitectureReport.Json(mOverview, TArchitectureLayouter.Compute(mOverview));
  Assert.Contains(mJson, '"color":-1,"shade":0,"foundation":true');
  mMarkdown := TArchitectureReport.Markdown(mOverview);
  Assert.Contains(mMarkdown, '| Fundament | ');
  Assert.Contains(mMarkdown, ' | – | ');
  Assert.Contains(mMarkdown, 'Fundament: ' + TArchitectureAnalyzer.FoundationRule);
  mText := TArchitectureReport.Text(mOverview, TArchitectureSection.Subsystems, 10);
  Assert.Contains(mText, 'Fundament: ' + IntToStr(Length(mOverview.Subsystems[0].Units)) + ' Units, Zusammenhalt –');
  Assert.Contains(mText, TArchitectureAnalyzer.FoundationRule);
end;

function AnalyzeUnits(const AUnits: TArray<TUnitIndex>; const AGrouping: TArchitectureGrouping):
  TArchitectureOverview;
var
  mGraph: TUsesGraph;
begin
  mGraph := TUsesGraph.Create(AUnits, TUsesGraphOptions.Default);
  try
    Result := TArchitectureAnalyzer.Analyze(mGraph, nil, 5, AGrouping);
  finally
    mGraph.Free;
  end;
  Result.Title := 'Zuordnung';
end;

function UnitJson(const AOverview: TArchitectureOverview; const AName: string): TJSONObject;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(TArchitectureReport.Json(AOverview, TArchitectureLayouter.Compute(AOverview)));
  try
    Result := Item(mValue as TJSONObject, 'units', AOverview.IndexOf(AName)).Clone as TJSONObject;
  finally
    mValue.Free;
  end;
end;

procedure TArchitectureReportTests.ExplainsAssignment;
var
  mOverview: TArchitectureOverview;
  mMarkdown, mText, mJson, mHtml, mExplanation: string;
  mUnit: TJSONObject;
  mRows: TJSONArray;
  mOwn, mOther: Integer;
begin
  mOverview := AnalyzeUnits(AssignmentProject, TArchitectureGrouping.Default);
  mOwn := mOverview.Units[mOverview.IndexOf('Z.Own.Mid')].Subsystem;
  mOther := mOverview.Units[mOverview.IndexOf('Z.Oth.U1')].Subsystem;
  mExplanation := TArchitectureReport.GroupingExplanation(mOverview.Grouping);
  // Markdown: Erklärung als Absatz unter „Teilsysteme“, knappe Units je Teilsystem.
  mMarkdown := TArchitectureReport.Markdown(mOverview);
  Assert.Contains(mMarkdown, mExplanation);
  Assert.IsTrue(Pos('## Teilsysteme', mMarkdown) < Pos(mExplanation, mMarkdown));
  Assert.Contains(mMarkdown, 'Knapp zugeordnet:'#13#10#13#10'- Z.Own.Mid: Oth erreicht 6 von 8, 3 Kanten fehlen zum Wechsel');
  // MCP: Block „Zuordnung“.
  mText := TArchitectureReport.UnitText(mOverview, 'Z.Own.Mid');
  Assert.Contains(mText, 'Zuordnung (Kanten je Teilsystem, interface 2, implementation 1):');
  Assert.Contains(mText, '  Own (eigenes) | 3 | 2 | 8'#13#10'  Oth | 2 | 2 | 6'#13#10);
  Assert.Contains(mText, '  knapp: Oth erreicht 6 von 8, 3 Kanten fehlen zum Wechsel');
  Assert.IsFalse(Pos('knapp', TArchitectureReport.UnitText(mOverview, 'Z.Own.U1')) > 0);
  // JSON: Zeilen je Teilsystem und fehlende Kanten.
  mUnit := UnitJson(mOverview, 'Z.Own.Mid');
  try
    mRows := mUnit.GetValue<TJSONArray>('assignment');
    Assert.AreEqual(2, Integer(mRows.Count));
    Assert.AreEqual(Format('[%d,3,2]', [mOwn]), mRows.Items[0].ToJSON);
    Assert.AreEqual(Format('[%d,2,2]', [mOther]), mRows.Items[1].ToJSON);
    Assert.AreEqual(3, mUnit.GetValue<Integer>('close'));
  finally
    mUnit.Free;
  end;
  mUnit := UnitJson(mOverview, 'Z.Own.U1');
  try
    Assert.IsNull(mUnit.GetValue('close'));
  finally
    mUnit.Free;
  end;
  mJson := TArchitectureReport.Json(mOverview, TArchitectureLayouter.Compute(mOverview));
  Assert.Contains(mJson, '"explanation":"Atlas bildet die Teilsysteme');
  // HTML: Daten und Darstellung im Steckbrief.
  mHtml := TArchitectureReport.Html(mOverview);
  Assert.Contains(mHtml, '"assignment":[[');
  Assert.Contains(mHtml, 'function assignmentInfo');
  Assert.Contains(mHtml, 'id="explanation"');
end;

procedure TArchitectureReportTests.WithoutExplainAssignmentUnchanged;
var
  mOverview, mBefore: TArchitectureOverview;
begin
  mOverview := AnalyzeUnits(AssignmentProject, TArchitectureGrouping.Default);
  mOverview.ExplainAssignment := False;
  // Wie eine Übersicht ohne Zuordnung (Stand vor #1368).
  mBefore := mOverview;
  mBefore.Assignments := nil;
  Assert.IsFalse(mOverview.ShowsAssignment);
  Assert.AreEqual(TArchitectureReport.Markdown(mBefore), TArchitectureReport.Markdown(mOverview));
  Assert.AreEqual(TArchitectureReport.UnitText(mBefore, 'Z.Own.Mid'), TArchitectureReport.UnitText(mOverview,
    'Z.Own.Mid'));
  Assert.AreEqual(TArchitectureReport.Json(mBefore, TArchitectureLayouter.Compute(mBefore)),
    TArchitectureReport.Json(mOverview, TArchitectureLayouter.Compute(mOverview)));
  Assert.IsFalse(Pos('Knapp zugeordnet', TArchitectureReport.Markdown(mOverview)) > 0);
  Assert.IsFalse(Pos('Zuordnung', TArchitectureReport.UnitText(mOverview, 'Z.Own.Mid')) > 0);
  Assert.IsFalse(Pos('"assignment"', TArchitectureReport.Html(mOverview)) > 0);
  Assert.IsFalse(Pos('"explanation":', TArchitectureReport.Html(mOverview)) > 0);
end;

procedure TArchitectureReportTests.AssignmentFoundationRowDoesNotCount;
var
  mOverview: TArchitectureOverview;
  mGrouping: TArchitectureGrouping;
  mText: string;
  mUnit: TJSONObject;
begin
  mGrouping := TArchitectureGrouping.Default;
  mGrouping.MaxShare := 0;
  mGrouping.MinCohesion := 0;
  mOverview := AnalyzeUnits(FoundationProject, mGrouping);
  mText := TArchitectureReport.UnitText(mOverview, 'App.Ui.U2');
  Assert.Contains(mText, '  Fundament | 1 | 0 | 2 (zählt nicht)');
  Assert.Contains(mText, '  Ui (eigenes) | 0 | 2 | 2');
  mUnit := UnitJson(mOverview, 'App.Ui.U2');
  try
    Assert.Contains(mUnit.GetValue<TJSONArray>('assignment').ToJSON, Format('[%d,1,0,0]',
      [mOverview.Units[mOverview.IndexOf('App.Common.Logging')].Subsystem]));
  finally
    mUnit.Free;
  end;
end;

procedure TArchitectureReportTests.ExplanationNamesActiveSettings;
var
  mGrouping: TArchitectureGrouping;
  mText: string;
begin
  mText := TArchitectureReport.GroupingExplanation(TArchitectureGrouping.Default);
  Assert.Contains(mText, 'uses-Kanten');
  Assert.Contains(mText, 'Louvain');
  Assert.Contains(mText, 'Einstellungen: Feinheit 1,0 · nachteilen ab 25 Prozent aller Units oder unter Zusammenhalt ' +
    '0,3 (ab 30 Units) · Fundamente getrennt');
  mGrouping := TArchitectureGrouping.Default;
  mGrouping.Resolution := 1.5;
  mGrouping.MaxShare := 0;
  mGrouping.MinCohesion := 0;
  mGrouping.Foundations := TArchitectureFoundations.Group;
  mText := TArchitectureReport.GroupingExplanation(mGrouping);
  Assert.Contains(mText, 'Einstellungen: Feinheit 1,5 · nicht nachteilen · Fundamente mitgruppiert.');
  mGrouping.Foundations := TArchitectureFoundations.Attach;
  mGrouping.MinCohesion := 0.5;
  Assert.Contains(TArchitectureReport.GroupingExplanation(mGrouping),
    '· nachteilen unter Zusammenhalt 0,5 (ab 30 Units) · Fundamente angehängt.');
end;

procedure TArchitectureReportTests.EnglishMarkdownWithoutFindingsIsEnglish;
var
  mOverview: TArchitectureOverview;
  mText: string;
begin
  mOverview := Sample;
  mOverview.Outliers := nil;
  mOverview.Cycles := nil;
  mOverview.CrossLinks := nil;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := TArchitectureReport.Markdown(mOverview);
  finally
    TAtlasLocale.Use(TTextLanguage.German);
  end;
  Assert.Contains(mText, ' · index generation 7');
  Assert.AreEqual(4, Integer(Length(mText.Split(['None.']))), 'Ausreißer, Zyklen und Querverbindungen');
  Assert.IsFalse(mText.Contains('Keine.'), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TArchitectureReportTests);

end.
