unit Atlas.IDE.Rules.BaselineView.Internals.Report.Tests;

// Tests zur Ansicht „Baseline“ (#2606) ohne VCL: die Antwort des Servers lesen, Zeilen der Tabelle (Regel, Datei,
// Routine) mit Auf- und Zuklappen, die Schätzung des Aufwands, welche Regeln und Dateien die Sammelkorrektur
// bekommt, der Text für Aufgaben je Regel und Package und der Verlauf der Größe je Regel (ältere Punkte mit der
// Gesamtzahl).

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.BaselineView.Contract,
  Atlas.IDE.Rules.BaselineView.Internals.Report;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasBaselineReportTests = class
  private
    FLanguage: TAtlasLanguage;
    function Parsed(const AJson: string): TAtlasBaselineReport;
    function Model(const AJson: string): IAtlasBaselineView;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ParseReadsTotalsRulesAndGroups;
    [Test]
    procedure ParseRejectsWhatIsNoReport;
    [Test]
    procedure EstimateSplitsLiveEntriesIntoThreeKinds;
    [Test]
    procedure EstimateNeverCountsMoreThanLiveEntries;
    [Test]
    procedure EffortIsTheMainKindAndTiesTakeTheHarderOne;
    [Test]
    procedure EffortTextSaysMostlyForMixedEntries;
    [Test]
    procedure PackageIsTheFolderBeforeSource;
    [Test]
    procedure RulesStartCollapsedWithTheirNumbers;
    [Test]
    procedure ToggleOpensFilesAndRoutines;
    [Test]
    procedure AbsentEntriesAreMarked;
    [Test]
    procedure ExpandAllAndCollapseAll;
    [Test]
    procedure SummaryNamesAbsentAndCompiler;
    [Test]
    procedure DetailOfARuleGivesTheEstimateAsNumbers;
    [Test]
    procedure FixRulesAndFilesComeFromFixableEntriesOnly;
    [Test]
    procedure TasksSplitByRuleAndPackage;
    [Test]
    procedure TasksSuggestTheSafeWayForSafeFixes;
    [Test]
    procedure TasksWithoutLiveEntries;
    [Test]
    procedure HistoryShowsTheSizeOfOneRule;
    [Test]
    procedure HistoryShowsTheBiggestRulesAndOlderPointsAsTotal;
    [Test]
    procedure HistoryWithoutPoints;
    [Test]
    procedure TextsFollowTheLanguage;
    /// <summary>#4621: Gleichnamige Projekte der Gruppe tragen ihren Ordner, reicht der nicht, den ganzen
    /// Pfad.</summary>
    [Test]
    procedure ProjectsOfTheSameNameShowTheirFolder;
  end;

implementation

const
  // unused-uses: 5 Einträge (3 behebbar, 1 ohne Treffer), naming: 2 Einträge ohne Korrektur.
  cReport =
    '{"entries":7,"fixable":3,"absent":1,"compiler":4,"files":4,"rules":[' +
    '{"rule":"unused-uses","entries":5,"fixable":3,"withFix":4,"absent":1,"files":3,"groups":[' +
    '{"path":"Packages/Atlas.IDE.Rules/Source/A.pas","routine":"TFoo.Bar","line":10,"count":2,"fixable":2,' +
    '"withFix":2,"absent":false},' +
    '{"path":"Packages/Atlas.IDE.Rules/Source/A.pas","routine":"","line":1,"count":1,"fixable":1,"withFix":2,' +
    '"absent":false},' +
    '{"path":"Application/Source/B.pas","routine":"TBar.Baz","line":20,"count":1,"fixable":0,"withFix":0,' +
    '"absent":false},' +
    '{"path":"Application/Source/C.pas","routine":"Gone","line":0,"count":1,"fixable":0,"withFix":0,' +
    '"absent":true}]},' +
    '{"rule":"naming","entries":2,"fixable":0,"withFix":0,"absent":0,"files":1,"groups":[' +
    '{"path":"Tests/X.pas","routine":"Check","line":5,"count":2,"fixable":0,"withFix":0,"absent":false}]}]}';

  // Eine Regel, alles sicher behebbar.
  cSafeReport =
    '{"entries":3,"fixable":3,"absent":0,"compiler":0,"files":1,"rules":[' +
    '{"rule":"unused-uses","entries":3,"fixable":3,"withFix":3,"absent":0,"files":1,"groups":[' +
    '{"path":"Source/A.pas","routine":"","line":1,"count":3,"fixable":3,"withFix":3,"absent":false}]}]}';

  // Nur Einträge ohne Treffer.
  cAbsentReport =
    '{"entries":2,"fixable":0,"absent":2,"compiler":0,"files":1,"rules":[' +
    '{"rule":"naming","entries":2,"fixable":0,"withFix":0,"absent":2,"files":1,"groups":[' +
    '{"path":"Source/A.pas","routine":"X","line":0,"count":2,"fixable":0,"withFix":0,"absent":true}]}]}';

function RuleSize(const ARule: string; ACount: Integer): TAtlasBaselineRuleSize;
begin
  Result.Rule := ARule;
  Result.Count := ACount;
end;

function Point(const AWhen: string; ABuild, ATotal: Integer; const ARules: TArray<TAtlasBaselineRuleSize>)
  : TAtlasBaselineHistoryPoint;
begin
  Result := Default(TAtlasBaselineHistoryPoint);
  Result.When := AWhen;
  Result.Build := ABuild;
  Result.Total := ATotal;
  Result.Rules := ARules;
end;

{ TAtlasBaselineReportTests }

procedure TAtlasBaselineReportTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBaselineReportTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasBaselineReportTests.Parsed(const AJson: string): TAtlasBaselineReport;
begin
  Assert.IsTrue(TAtlasBaselineReports.ParseAnswer(AJson, Result), 'Antwort lesbar');
end;

function TAtlasBaselineReportTests.Model(const AJson: string): IAtlasBaselineView;
begin
  Result := TAtlasBaselineViewModel.Create(Parsed(AJson), nil);
end;

procedure TAtlasBaselineReportTests.ParseReadsTotalsRulesAndGroups;
var
  mReport: TAtlasBaselineReport;
begin
  mReport := Parsed(cReport);
  Assert.AreEqual(7, mReport.Entries);
  Assert.AreEqual(3, mReport.Fixable);
  Assert.AreEqual(1, mReport.Absent);
  Assert.AreEqual(4, mReport.Compiler);
  Assert.AreEqual(4, mReport.Files);
  Assert.AreEqual(2, Integer(Length(mReport.Rules)));
  Assert.AreEqual('unused-uses', mReport.Rules[0].Rule);
  Assert.AreEqual(4, mReport.Rules[0].WithFix);
  Assert.AreEqual(4, Integer(Length(mReport.Rules[0].Groups)));
  Assert.AreEqual('TFoo.Bar', mReport.Rules[0].Groups[0].Routine);
  Assert.AreEqual(10, mReport.Rules[0].Groups[0].Line);
  Assert.IsTrue(mReport.Rules[0].Groups[3].Absent);
  Assert.IsFalse(mReport.Rules[0].Groups[2].Absent);
end;

procedure TAtlasBaselineReportTests.ParseRejectsWhatIsNoReport;
var
  mReport: TAtlasBaselineReport;
begin
  Assert.IsFalse(TAtlasBaselineReports.ParseAnswer('', mReport));
  Assert.IsFalse(TAtlasBaselineReports.ParseAnswer('kein JSON', mReport));
  Assert.IsFalse(TAtlasBaselineReports.ParseAnswer('{"entries":3}', mReport));
  Assert.IsFalse(TAtlasBaselineReports.ParseAnswer('[1,2]', mReport));
  Assert.AreEqual(0, Integer(Length(mReport.Rules)));
end;

procedure TAtlasBaselineReportTests.EstimateSplitsLiveEntriesIntoThreeKinds;
var
  mEstimate: TAtlasBaselineEstimate;
begin
  // 5 Einträge, einer ohne Treffer: 4 mit Treffer; 3 sicher, einer mit Auswahl.
  mEstimate := TAtlasBaselineReports.Estimate(5, 1, 3, 4);
  Assert.AreEqual(3, mEstimate.Safe);
  Assert.AreEqual(1, mEstimate.Choice);
  Assert.AreEqual(0, mEstimate.Manual);
  mEstimate := TAtlasBaselineReports.Estimate(10, 0, 2, 5);
  Assert.AreEqual(2, mEstimate.Safe);
  Assert.AreEqual(3, mEstimate.Choice);
  Assert.AreEqual(5, mEstimate.Manual);
end;

procedure TAtlasBaselineReportTests.EstimateNeverCountsMoreThanLiveEntries;
var
  mEstimate: TAtlasBaselineEstimate;
begin
  mEstimate := TAtlasBaselineReports.Estimate(3, 0, 9, 9);
  Assert.AreEqual(3, mEstimate.Safe);
  Assert.AreEqual(0, mEstimate.Choice);
  Assert.AreEqual(0, mEstimate.Manual);
  mEstimate := TAtlasBaselineReports.Estimate(3, 3, 1, 1);
  Assert.AreEqual(0, mEstimate.Safe);
  Assert.AreEqual(0, mEstimate.Choice);
  Assert.AreEqual(0, mEstimate.Manual);
  mEstimate := TAtlasBaselineReports.Estimate(4, 0, 1, 0);
  Assert.AreEqual(1, mEstimate.Safe);
  Assert.AreEqual(0, mEstimate.Choice, 'mehr sichere als Korrekturen insgesamt: keine mit Auswahl');
  Assert.AreEqual(3, mEstimate.Manual);
end;

procedure TAtlasBaselineReportTests.EffortIsTheMainKindAndTiesTakeTheHarderOne;
begin
  Assert.AreEqual(Ord(TAtlasBaselineEffort.Safe), Ord(TAtlasBaselineReports.EffortOf(
    TAtlasBaselineReports.Estimate(10, 0, 8, 9))));
  Assert.AreEqual(Ord(TAtlasBaselineEffort.Choice), Ord(TAtlasBaselineReports.EffortOf(
    TAtlasBaselineReports.Estimate(10, 0, 1, 9))));
  Assert.AreEqual(Ord(TAtlasBaselineEffort.None), Ord(TAtlasBaselineReports.EffortOf(
    TAtlasBaselineReports.Estimate(10, 0, 1, 3))));
  // Gleichstand sicher/Auswahl: Auswahl; Gleichstand Auswahl/keine: keine.
  Assert.AreEqual(Ord(TAtlasBaselineEffort.Choice), Ord(TAtlasBaselineReports.EffortOf(
    TAtlasBaselineReports.Estimate(8, 0, 4, 8))));
  Assert.AreEqual(Ord(TAtlasBaselineEffort.None), Ord(TAtlasBaselineReports.EffortOf(
    TAtlasBaselineReports.Estimate(8, 0, 0, 4))));
end;

procedure TAtlasBaselineReportTests.EffortTextSaysMostlyForMixedEntries;
begin
  Assert.AreEqual('sichere Korrektur', TAtlasBaselineReports.EffortText(TAtlasBaselineReports.Estimate(3, 0, 3, 3)));
  Assert.AreEqual('überwiegend sichere Korrektur',
    TAtlasBaselineReports.EffortText(TAtlasBaselineReports.Estimate(5, 1, 3, 4)));
  Assert.AreEqual('Korrektur mit Auswahl',
    TAtlasBaselineReports.EffortText(TAtlasBaselineReports.Estimate(4, 0, 0, 4)));
  Assert.AreEqual('keine Korrektur', TAtlasBaselineReports.EffortText(TAtlasBaselineReports.Estimate(2, 0, 0, 0)));
  Assert.AreEqual('–', TAtlasBaselineReports.EffortText(TAtlasBaselineReports.Estimate(2, 2, 0, 0)),
    'ohne Treffer kein Aufwand');
end;

procedure TAtlasBaselineReportTests.PackageIsTheFolderBeforeSource;
begin
  Assert.AreEqual('Atlas.IDE.Rules', TAtlasBaselineReports.PackageOf('Packages/Atlas.IDE.Rules/Source/Features/Patterns/X.pas'));
  Assert.AreEqual('Application', TAtlasBaselineReports.PackageOf('Application\Source\Core\X.pas'));
  Assert.AreEqual('Tests', TAtlasBaselineReports.PackageOf('Tests/X.pas'));
  Assert.AreEqual('', TAtlasBaselineReports.PackageOf('X.pas'));
  Assert.AreEqual('', TAtlasBaselineReports.PackageOf(''));
end;

procedure TAtlasBaselineReportTests.RulesStartCollapsedWithTheirNumbers;
var
  mView: IAtlasBaselineView;
  mRow: TAtlasBaselineRow;
begin
  mView := Model(cReport);
  Assert.AreEqual(2, mView.RowCount);
  mRow := mView.Row(0);
  Assert.AreEqual(Ord(TAtlasBaselineRowKind.Rule), Ord(mRow.Kind));
  Assert.AreEqual('unused-uses', mRow.Name);
  Assert.AreEqual('5', mRow.Entries);
  Assert.AreEqual('3', mRow.Fixable);
  Assert.AreEqual('3', mRow.Files);
  Assert.AreEqual('überwiegend sichere Korrektur', mRow.Effort);
  Assert.IsTrue(mRow.Expandable);
  Assert.IsFalse(mRow.Expanded);
  Assert.AreEqual(0, mRow.Level);
  Assert.AreEqual('keine Korrektur', mView.Row(1).Effort);
end;

procedure TAtlasBaselineReportTests.ToggleOpensFilesAndRoutines;
var
  mView: IAtlasBaselineView;
begin
  mView := Model(cReport);
  mView.Toggle(0);
  // Regel, A.pas (3 Einträge), B.pas, C.pas (je 1, nach Pfad), naming.
  Assert.AreEqual(5, mView.RowCount);
  Assert.AreEqual(Ord(TAtlasBaselineRowKind.SourceFile), Ord(mView.Row(1).Kind));
  Assert.AreEqual('Packages/Atlas.IDE.Rules/Source/A.pas', mView.Row(1).Path);
  Assert.AreEqual('3', mView.Row(1).Entries);
  Assert.AreEqual(1, mView.Row(1).Line, 'die erste Zeile der Treffer');
  Assert.AreEqual('Application/Source/B.pas', mView.Row(2).Path);
  Assert.AreEqual('Application/Source/C.pas', mView.Row(3).Path);
  Assert.IsTrue(mView.Row(0).Expanded);
  mView.Toggle(1);
  Assert.AreEqual(7, mView.RowCount);
  Assert.AreEqual(Ord(TAtlasBaselineRowKind.Routine), Ord(mView.Row(2).Kind));
  Assert.AreEqual('TFoo.Bar', mView.Row(2).Name);
  Assert.AreEqual(10, mView.Row(2).Line);
  Assert.AreEqual(2, mView.Row(2).Level);
  Assert.AreEqual('(ganze Datei)', mView.Row(3).Name);
  mView.Toggle(2);
  Assert.AreEqual(7, mView.RowCount, 'eine Routine hat nichts darunter');
  mView.Toggle(0);
  Assert.AreEqual(2, mView.RowCount);
  mView.Toggle(1);
  mView.Toggle(99);
  mView.Toggle(-1);
  Assert.AreEqual(3, mView.RowCount, 'die zweite Regel zeigt ihre Datei');
end;

procedure TAtlasBaselineReportTests.AbsentEntriesAreMarked;
var
  mView: IAtlasBaselineView;
  mRow: TAtlasBaselineRow;
begin
  mView := Model(cReport);
  mView.ExpandAll;
  mRow := mView.Row(7);
  Assert.AreEqual('Gone (kein Treffer mehr)', mRow.Name);
  Assert.AreEqual('', mRow.Fixable);
  Assert.AreEqual('–', mRow.Effort);
  Assert.AreEqual(0, mRow.Line);
  Assert.IsTrue(mView.Detail(7).Contains('ohne Treffer: 1'), mView.Detail(7));
  Assert.IsTrue(mView.Detail(6).Contains('ohne Treffer: 1'), mView.Detail(6));
end;

procedure TAtlasBaselineReportTests.ExpandAllAndCollapseAll;
var
  mView: IAtlasBaselineView;
begin
  mView := Model(cReport);
  mView.ExpandAll;
  // 2 Regeln, 4 Dateien, 5 Routinen.
  Assert.AreEqual(11, mView.RowCount);
  mView.CollapseAll;
  Assert.AreEqual(2, mView.RowCount);
end;

procedure TAtlasBaselineReportTests.SummaryNamesAbsentAndCompiler;
var
  mView: IAtlasBaselineView;
begin
  mView := Model(cReport);
  Assert.AreEqual('Einträge: 7 · Regeln: 2 · Dateien: 4 · davon automatisch behebbar: 3 · ohne Treffer: 1 · ' +
    'Compilermeldungen: 4 (nicht Teil der Ansicht)', mView.Summary);
  Assert.AreEqual(1, mView.Totals.Absent);
  Assert.AreEqual(2, mView.Totals.Rules);
  Assert.AreEqual('Einträge: 3 · Regeln: 1 · Dateien: 1 · davon automatisch behebbar: 3', Model(cSafeReport).Summary);
end;

procedure TAtlasBaselineReportTests.DetailOfARuleGivesTheEstimateAsNumbers;
var
  mDetail: string;
begin
  mDetail := Model(cReport).Detail(0);
  Assert.IsTrue(mDetail.Contains('unused-uses: Einträge: 5, Dateien: 3, ohne Treffer: 1'), mDetail);
  Assert.IsTrue(mDetail.Contains('sichere Korrektur 3, Korrektur mit Auswahl 1, keine Korrektur 0'), mDetail);
  Assert.IsTrue(mDetail.Contains('kein Versprechen'), 'die Schätzung ist als solche benannt: ' + mDetail);
  Assert.AreEqual('', Model(cReport).Detail(99));
end;

procedure TAtlasBaselineReportTests.FixRulesAndFilesComeFromFixableEntriesOnly;
var
  mReport: TAtlasBaselineReport;
  mFiles: TArray<string>;
begin
  mReport := Parsed(cReport);
  Assert.AreEqual(1, Integer(Length(TAtlasBaselineReports.FixRules(mReport, nil))));
  Assert.AreEqual('unused-uses', TAtlasBaselineReports.FixRules(mReport, nil)[0]);
  Assert.AreEqual(0, Integer(Length(TAtlasBaselineReports.FixRules(mReport, ['naming']))));
  Assert.AreEqual(1, Integer(Length(TAtlasBaselineReports.FixRules(mReport, ['UNUSED-USES']))), 'Schreibweise egal');
  mFiles := TAtlasBaselineReports.FixFiles(mReport, nil);
  Assert.AreEqual(1, Integer(Length(mFiles)), 'B.pas hat nichts Behebbares, C.pas keinen Treffer');
  Assert.AreEqual('Packages/Atlas.IDE.Rules/Source/A.pas', mFiles[0]);
  Assert.AreEqual(0, Integer(Length(TAtlasBaselineReports.FixFiles(mReport, ['naming']))));
end;

procedure TAtlasBaselineReportTests.TasksSplitByRuleAndPackage;
var
  mTasks: string;
begin
  mTasks := Model(cReport).Tasks(nil);
  Assert.IsTrue(mTasks.StartsWith('### Baseline abbauen (Einträge: 6, Regeln: 2)'), mTasks);
  Assert.IsTrue(mTasks.Contains('- [ ] `unused-uses` in Atlas.IDE.Rules: Einträge 3, Dateien 1, davon automatisch ' +
    'behebbar 3. Vorschlag: „Alle automatischen beheben“'), mTasks);
  Assert.IsTrue(mTasks.Contains('- [ ] `unused-uses` in Application: Einträge 1, Dateien 1, davon automatisch ' +
    'behebbar 0. Vorschlag: von Hand'), mTasks);
  Assert.IsTrue(mTasks.Contains('- [ ] `naming` in Tests: Einträge 2, Dateien 1'), mTasks);
  Assert.IsFalse(mTasks.Contains('Gone'), 'Einträge ohne Treffer sind keine Aufgabe');
  mTasks := Model(cReport).Tasks(['naming']);
  Assert.IsTrue(mTasks.StartsWith('### Baseline abbauen (Einträge: 2, Regeln: 1)'), mTasks);
  Assert.IsFalse(mTasks.Contains('unused-uses'), mTasks);
end;

procedure TAtlasBaselineReportTests.TasksSuggestTheSafeWayForSafeFixes;
var
  mTasks: string;
begin
  mTasks := Model(cSafeReport).Tasks(nil);
  Assert.IsTrue(mTasks.Contains('„Alle automatischen beheben“, danach prüfen'), mTasks);
  Assert.IsTrue(mTasks.Contains('in Source: ') or mTasks.Contains('in (Projektordner)'), mTasks);
end;

procedure TAtlasBaselineReportTests.TasksWithoutLiveEntries;
begin
  Assert.AreEqual('Alle Einträge der Baseline passen zu keinem Treffer mehr.', Model(cAbsentReport).Tasks(nil));
end;

procedure TAtlasBaselineReportTests.HistoryShowsTheSizeOfOneRule;
var
  mView: IAtlasBaselineView;
  mLines: TArray<string>;
begin
  mView := TAtlasBaselineViewModel.Create(Parsed(cReport), [
    Point('2026-12-01 10:00', 3, 100, nil),
    Point('2026-12-05 09:30', 7, 95, [RuleSize('naming', 30), RuleSize('unused-uses', 50)])]);
  mLines := mView.History('naming');
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('2026-12-01 10:00 · Build 3 · nur die Gesamtzahl: 100', mLines[0]);
  Assert.AreEqual('2026-12-05 09:30 · Build 7 · naming: 30', mLines[1]);
  mLines := mView.History('missing');
  Assert.AreEqual('2026-12-05 09:30 · Build 7 · missing: 0', mLines[1]);
end;

procedure TAtlasBaselineReportTests.HistoryShowsTheBiggestRulesAndOlderPointsAsTotal;
var
  mView: IAtlasBaselineView;
  mLines: TArray<string>;
begin
  mView := TAtlasBaselineViewModel.Create(Parsed(cReport), [
    Point('2026-12-01 10:00', 3, 100, nil),
    Point('2026-12-05 09:30', 7, 95, [RuleSize('a', 10), RuleSize('unused-uses', 50), RuleSize('naming', 30),
      RuleSize('b', 5)])]);
  mLines := mView.History('');
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('2026-12-01 10:00 · Build 3 · nur die Gesamtzahl: 100', mLines[0]);
  Assert.AreEqual('2026-12-05 09:30 · Build 7 · Einträge: 95, größte Regeln: unused-uses 50, naming 30, a 10',
    mLines[1]);
end;

procedure TAtlasBaselineReportTests.HistoryWithoutPoints;
var
  mLines: TArray<string>;
begin
  mLines := Model(cReport).History('');
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('Noch kein Messpunkt mit Baseline im Projektverlauf.', mLines[0]);
end;

procedure TAtlasBaselineReportTests.TextsFollowTheLanguage;
var
  mView: IAtlasBaselineView;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  mView := Model(cReport);
  Assert.AreEqual('mostly safe fix', mView.Row(0).Effort);
  Assert.AreEqual('no fix', mView.Row(1).Effort);
  Assert.IsTrue(mView.Summary.StartsWith('Entries: 7 · rules: 2 · files: 4 · fixable automatically: 3'),
    mView.Summary);
  Assert.IsTrue(mView.Detail(0).Contains('not a promise'), mView.Detail(0));
end;

procedure TAtlasBaselineReportTests.ProjectsOfTheSameNameShowTheirFolder;

  function Labels(const AProjects: TArray<string>): string;
  begin
    Result := string.Join('|', TAtlasBaselineReports.ProjectLabels(AProjects)).Replace(PathDelim, '/');
  end;

  function Native(const APath: string): string;
  begin
    Result := APath.Replace('/', PathDelim);
  end;

begin
  Assert.AreEqual('', Labels(nil));
  Assert.AreEqual('App.dproj|Lib.dproj', Labels([Native('/p/App.dproj'), Native('/p/Lib.dproj')]));
  Assert.AreEqual('App.dproj (Kunde)|Lib.dproj|app.dproj (Server)',
    Labels([Native('/p/Kunde/App.dproj'), Native('/p/Lib.dproj'), Native('/p/Server/app.dproj')]));
  Assert.AreEqual('App.dproj (/a/Src)|App.dproj (/b/Src)|App.dproj (Neu)',
    Labels([Native('/a/Src/App.dproj'), Native('/b/Src/App.dproj'), Native('/b/Neu/App.dproj')]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBaselineReportTests);

end.
