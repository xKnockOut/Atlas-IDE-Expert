unit Atlas.IDE.Build.Framework.BuildReport.History.Tests;

// Compilermeldungen gruppieren und vergleichen (#518): neu und behoben gegen den vorigen Build desselben Ziels,
// dieselbe Meldung mehrerer Plattformen einmal, Gruppen nach Unit, Nummer und Schweregrad, Filter, Verlauf der letzten
// 20 Builds.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Framework.BuildReport.History;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasMessageReportTests = class
  private
    FHistory: TAtlasBuildHistory;
    FClock: Integer;
    function Msg(ASeverity: TAtlasCompilerSeverity; const AFileName: string; ALine: Integer;
      const ACode, AText: string): TAtlasCompilerMessage;
    function Warn(const AFileName: string; ALine: Integer; const ACode, AText: string): TAtlasCompilerMessage;
    /// <summary>Build von AProject für Plattform und Konfiguration; die Zeit läuft je Aufruf eine Minute weiter.
    /// </summary>
    procedure Build(const AProject, APlatform, AConfiguration: string; const AMessages: TArray<TAtlasCompilerMessage>;
      ADurationMs: Int64);
    function Report(AGrouping: TAtlasMessageGrouping): TAtlasMessageReport;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstBuildHasNothingNewOrFixed;
    [Test]
    procedure NewWarningIsMarkedAdded;
    [Test]
    procedure MovedWarningIsNeitherNewNorFixed;
    [Test]
    procedure FixedWarningStandsInFixedGroup;
    [Test]
    procedure RepeatedMessageCountsOccurrences;
    [Test]
    procedure SameWarningOnTwoPlatformsAppearsOnce;
    [Test]
    procedure WarningOnlyOnOnePlatformNamesIt;
    [Test]
    procedure ConfigurationsJoinTheTargetName;
    [Test]
    procedure InfoMessagesAreLeftOut;
    [Test]
    procedure GroupsByUnit;
    [Test]
    procedure GroupsByCode;
    [Test]
    procedure GroupsBySeverityWorstFirst;
    [Test]
    procedure FilterBySeverity;
    [Test]
    procedure FilterByText;
    [Test]
    procedure FilterOnlyChanges;
    [Test]
    procedure TotalsIgnoreTheFilter;
    [Test]
    procedure HistoryKeepsTheLastTwentyBuilds;
    [Test]
    procedure OlderBuildsKeepOnlyTheirCounts;
    [Test]
    procedure HistoryKeepsAtMostEightProjects;
    [Test]
    procedure RecordCountsErrorsWarningsAndHints;
    [Test]
    procedure DurationTextShortAndLong;
    [Test]
    procedure ProjectNamesIgnoreCase;
  end;

implementation

const
  cProject = 'C:\P\App.dproj';

{ TAtlasMessageReportTests }

procedure TAtlasMessageReportTests.Setup;
begin
  FHistory := TAtlasBuildHistory.Create;
  FClock := 0;
end;

procedure TAtlasMessageReportTests.TearDown;
begin
  FreeAndNil(FHistory);
end;

function TAtlasMessageReportTests.Msg(ASeverity: TAtlasCompilerSeverity; const AFileName: string; ALine: Integer;
  const ACode, AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := ASeverity;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := 1;
  Result.Code := ACode;
  Result.Text := AText;
end;

function TAtlasMessageReportTests.Warn(const AFileName: string; ALine: Integer; const ACode,
  AText: string): TAtlasCompilerMessage;
begin
  Result := Msg(TAtlasCompilerSeverity.Warning, AFileName, ALine, ACode, AText);
end;

procedure TAtlasMessageReportTests.Build(const AProject, APlatform, AConfiguration: string;
  const AMessages: TArray<TAtlasCompilerMessage>; ADurationMs: Int64);
var
  mProject: TAtlasCompileProject;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := AProject;
  mProject.Platform := APlatform;
  mProject.Configuration := AConfiguration;
  mProject.DurationMs := ADurationMs;
  Inc(FClock);
  FHistory.Add(TAtlasBuildRecord.Create(AMessages, mProject, True, 46000.0 + FClock / 1440.0));
end;

function TAtlasMessageReportTests.Report(AGrouping: TAtlasMessageGrouping): TAtlasMessageReport;
begin
  Result := FHistory.Report(cProject, AGrouping, TAtlasReportFilter.All);
end;

procedure TAtlasMessageReportTests.FirstBuildHasNothingNewOrFixed;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.IsFalse(mReport.Comparable);
  Assert.AreEqual(1, mReport.Total);
  Assert.AreEqual(0, mReport.AddedCount);
  Assert.AreEqual(0, mReport.FixedCount);
  Assert.AreEqual(Ord(TAtlasMessageChange.Unchanged), Ord(mReport.Groups[0].Items[0].Change));
end;

procedure TAtlasMessageReportTests.NewWarningIsMarkedAdded;
var
  mReport: TAtlasMessageReport;
  mItem: TAtlasReportItem;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('B.pas', 9, 'W1035', 'Rückgabe')],
    1200);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.IsTrue(mReport.Comparable);
  Assert.AreEqual(2, mReport.Total);
  Assert.AreEqual(1, mReport.AddedCount);
  for mItem in mReport.Groups[0].Items do
  begin
    Assert.AreEqual(Ord(TAtlasMessageChange.Unchanged), Ord(mItem.Change));
  end;
  Assert.AreEqual('B.pas', mReport.Groups[1].Title);
  Assert.AreEqual(Ord(TAtlasMessageChange.Added), Ord(mReport.Groups[1].Items[0].Change));
end;

procedure TAtlasMessageReportTests.MovedWarningIsNeitherNewNorFixed;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 40, 'W1036', 'Variable x')], 1000);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(0, mReport.AddedCount);
  Assert.AreEqual(0, mReport.FixedCount);
  Assert.AreEqual(40, mReport.Groups[0].Items[0].Message.Line);
end;

procedure TAtlasMessageReportTests.FixedWarningStandsInFixedGroup;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('B.pas', 9, 'W1035', 'Rückgabe')],
    1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(1, mReport.Total);
  Assert.AreEqual(1, mReport.FixedCount);
  Assert.AreEqual(1, Integer(Length(mReport.Fixed)));
  Assert.AreEqual('W1035', mReport.Fixed[0].Message.Code);
  Assert.AreEqual(Ord(TAtlasMessageChange.Fixed), Ord(mReport.Fixed[0].Change));
  Assert.AreEqual(1, Integer(Length(mReport.Groups)));
end;

procedure TAtlasMessageReportTests.RepeatedMessageCountsOccurrences;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('A.pas', 50, 'W1036', 'Variable x')],
    1000);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(1, mReport.AddedCount);
  Assert.AreEqual(Ord(TAtlasMessageChange.Unchanged), Ord(mReport.Groups[0].Items[0].Change));
  Assert.AreEqual(Ord(TAtlasMessageChange.Added), Ord(mReport.Groups[0].Items[1].Change));
  Assert.AreEqual(50, mReport.Groups[0].Items[1].Message.Line);
end;

procedure TAtlasMessageReportTests.SameWarningOnTwoPlatformsAppearsOnce;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win64', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1500);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(1, mReport.Total);
  Assert.AreEqual('Win32, Win64', mReport.Groups[0].Items[0].TargetsText);
  Assert.AreEqual(2, Integer(Length(mReport.Targets)));
end;

procedure TAtlasMessageReportTests.WarningOnlyOnOnePlatformNamesIt;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win64', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win64', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('A.pas', 7, 'W1010', 'Methode')],
    1000);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(2, mReport.Total);
  Assert.AreEqual(1, mReport.AddedCount);
  Assert.AreEqual('Win64', mReport.Groups[0].Items[1].TargetsText);
  Assert.AreEqual(Ord(TAtlasMessageChange.Added), Ord(mReport.Groups[0].Items[1].Change));
end;

procedure TAtlasMessageReportTests.ConfigurationsJoinTheTargetName;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win32', 'Release', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(1, mReport.Total);
  Assert.AreEqual('Win32 Debug, Win32 Release', mReport.Groups[0].Items[0].TargetsText);
end;

procedure TAtlasMessageReportTests.InfoMessagesAreLeftOut;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Msg(TAtlasCompilerSeverity.Info, '', 0, '', 'Build succeeded'),
    Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(1, mReport.Total);
end;

procedure TAtlasMessageReportTests.GroupsByUnit;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('C:\P\b.pas', 9, 'W1035', 'Rückgabe'),
    Warn('C:\P\A.pas', 30, 'W1036', 'Variable y'), Warn('C:\P\A.pas', 3, 'W1036', 'Variable x'),
    Msg(TAtlasCompilerSeverity.Hint, '', 0, 'H2443', 'Inline')], 1000);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(3, Integer(Length(mReport.Groups)));
  // Meldungen ohne Datei zuerst (leerer Name), dann A.pas, dann b.pas.
  Assert.AreEqual('', mReport.Groups[0].Title);
  Assert.AreEqual('A.pas', mReport.Groups[1].Title);
  Assert.AreEqual('b.pas', mReport.Groups[2].Title);
  Assert.AreEqual(3, mReport.Groups[1].Items[0].Message.Line);
  Assert.AreEqual(30, mReport.Groups[1].Items[1].Message.Line);
end;

procedure TAtlasMessageReportTests.GroupsByCode;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('B.pas', 9, 'W1035', 'Rückgabe'), Warn('A.pas', 3, 'w1036', 'Variable x'),
    Warn('C.pas', 4, 'W1036', 'Variable z')], 1000);
  mReport := Report(TAtlasMessageGrouping.ByCode);
  Assert.AreEqual(2, Integer(Length(mReport.Groups)));
  Assert.AreEqual('W1035', mReport.Groups[0].Title);
  Assert.AreEqual('W1036', mReport.Groups[1].Title);
  Assert.AreEqual(2, Integer(Length(mReport.Groups[1].Items)));
end;

procedure TAtlasMessageReportTests.GroupsBySeverityWorstFirst;
var
  mReport: TAtlasMessageReport;
begin
  Build(cProject, 'Win32', 'Debug', [Msg(TAtlasCompilerSeverity.Hint, 'A.pas', 1, 'H2443', 'Inline'),
    Warn('A.pas', 3, 'W1036', 'Variable x'), Msg(TAtlasCompilerSeverity.Error, 'A.pas', 5, 'E2003', 'Undeklariert'),
    Msg(TAtlasCompilerSeverity.Fatal, 'A.pas', 6, 'F1026', 'Datei')], 1000);
  mReport := Report(TAtlasMessageGrouping.BySeverity);
  Assert.AreEqual(4, Integer(Length(mReport.Groups)));
  Assert.AreEqual('fatal', mReport.Groups[0].Title);
  Assert.AreEqual('error', mReport.Groups[1].Title);
  Assert.AreEqual('warning', mReport.Groups[2].Title);
  Assert.AreEqual('hint', mReport.Groups[3].Title);
  Assert.AreEqual(Ord(TAtlasCompilerSeverity.Fatal), Ord(mReport.Groups[0].Severity));
end;

procedure TAtlasMessageReportTests.FilterBySeverity;
var
  mReport: TAtlasMessageReport;
  mFilter: TAtlasReportFilter;
begin
  Build(cProject, 'Win32', 'Debug', [Msg(TAtlasCompilerSeverity.Hint, 'A.pas', 1, 'H2443', 'Inline'),
    Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  mFilter := TAtlasReportFilter.All;
  mFilter.Severities := [TAtlasCompilerSeverity.Warning];
  mReport := FHistory.Report(cProject, TAtlasMessageGrouping.ByUnit, mFilter);
  Assert.AreEqual(1, mReport.Shown);
  Assert.AreEqual('W1036', mReport.Groups[0].Items[0].Message.Code);
end;

procedure TAtlasMessageReportTests.FilterByText;
var
  mReport: TAtlasMessageReport;
  mFilter: TAtlasReportFilter;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('C:\P\Alpha.pas', 3, 'W1036', 'Variable x'),
    Warn('C:\P\Beta.pas', 4, 'W1035', 'Rückgabewert')], 1000);
  mFilter := TAtlasReportFilter.All;
  mFilter.Text := 'beta';
  mReport := FHistory.Report(cProject, TAtlasMessageGrouping.ByUnit, mFilter);
  Assert.AreEqual(1, mReport.Shown);
  mFilter.Text := 'w1036';
  mReport := FHistory.Report(cProject, TAtlasMessageGrouping.ByUnit, mFilter);
  Assert.AreEqual('Alpha.pas', mReport.Groups[0].Title);
  mFilter.Text := 'win32';
  mReport := FHistory.Report(cProject, TAtlasMessageGrouping.ByUnit, mFilter);
  Assert.AreEqual(2, mReport.Shown);
  mFilter.Text := 'gibt es nicht';
  mReport := FHistory.Report(cProject, TAtlasMessageGrouping.ByUnit, mFilter);
  Assert.AreEqual(0, mReport.Shown);
  Assert.AreEqual(0, Integer(Length(mReport.Groups)));
end;

procedure TAtlasMessageReportTests.FilterOnlyChanges;
var
  mReport: TAtlasMessageReport;
  mFilter: TAtlasReportFilter;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('B.pas', 9, 'W1035', 'Rückgabe')],
    1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('C.pas', 2, 'W1000', 'Veraltet')],
    1000);
  mFilter := TAtlasReportFilter.All;
  mFilter.OnlyChanges := True;
  mReport := FHistory.Report(cProject, TAtlasMessageGrouping.ByUnit, mFilter);
  Assert.AreEqual(1, mReport.Shown);
  Assert.AreEqual('W1000', mReport.Groups[0].Items[0].Message.Code);
  Assert.AreEqual(1, Integer(Length(mReport.Fixed)));
  Assert.AreEqual('W1035', mReport.Fixed[0].Message.Code);
end;

procedure TAtlasMessageReportTests.TotalsIgnoreTheFilter;
var
  mReport: TAtlasMessageReport;
  mFilter: TAtlasReportFilter;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('C.pas', 2, 'W1000', 'Veraltet')],
    1000);
  mFilter := TAtlasReportFilter.All;
  mFilter.Text := 'nichts davon';
  mReport := FHistory.Report(cProject, TAtlasMessageGrouping.ByUnit, mFilter);
  Assert.AreEqual(2, mReport.Total);
  Assert.AreEqual(1, mReport.AddedCount);
  Assert.AreEqual(0, mReport.Shown);
end;

procedure TAtlasMessageReportTests.HistoryKeepsTheLastTwentyBuilds;
var
  mIndex: Integer;
  mBuilds: TArray<TAtlasBuildRecord>;
begin
  for mIndex := 1 to 25 do
  begin
    Build(cProject, 'Win32', 'Debug', nil, mIndex * 1000);
  end;
  mBuilds := FHistory.Builds(cProject);
  Assert.AreEqual(20, Integer(Length(mBuilds)));
  // Der jüngste zuerst, mit seiner Dauer.
  Assert.AreEqual(Int64(25000), mBuilds[0].DurationMs);
  Assert.AreEqual(Int64(6000), mBuilds[19].DurationMs);
  Assert.IsTrue(mBuilds[0].Time > mBuilds[1].Time);
end;

procedure TAtlasMessageReportTests.OlderBuildsKeepOnlyTheirCounts;
var
  mBuilds: TArray<TAtlasBuildRecord>;
begin
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build(cProject, 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  mBuilds := FHistory.Builds(cProject);
  Assert.AreEqual(1, Integer(Length(mBuilds[0].Messages)));
  Assert.AreEqual(1, Integer(Length(mBuilds[1].Messages)));
  Assert.AreEqual(0, Integer(Length(mBuilds[2].Messages)));
  Assert.AreEqual(1, mBuilds[2].Warnings);
end;

procedure TAtlasMessageReportTests.HistoryKeepsAtMostEightProjects;
var
  mIndex: Integer;
begin
  for mIndex := 1 to 10 do
  begin
    Build(Format('C:\P\App%d.dproj', [mIndex]), 'Win32', 'Debug', nil, 1000);
  end;
  Assert.AreEqual(8, Integer(Length(FHistory.Projects)));
  // Das jüngste zuerst; die beiden ältesten sind weg.
  Assert.AreEqual('C:\P\App10.dproj', FHistory.Projects[0]);
  Assert.AreEqual(0, Integer(Length(FHistory.Builds('C:\P\App1.dproj'))));
  Assert.AreEqual(1, Integer(Length(FHistory.Builds('C:\P\App3.dproj'))));
end;

procedure TAtlasMessageReportTests.RecordCountsErrorsWarningsAndHints;
var
  mProject: TAtlasCompileProject;
  mRecord: TAtlasBuildRecord;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := cProject;
  mProject.Platform := 'Win64';
  mProject.Configuration := 'Release';
  mProject.DurationMs := 4200;
  mRecord := TAtlasBuildRecord.Create([Msg(TAtlasCompilerSeverity.Error, 'A.pas', 1, 'E2003', 'x'),
    Msg(TAtlasCompilerSeverity.Fatal, 'A.pas', 2, 'F1026', 'y'), Warn('A.pas', 3, 'W1036', 'z'),
    Msg(TAtlasCompilerSeverity.Hint, 'A.pas', 4, 'H2443', 'h'), Msg(TAtlasCompilerSeverity.Hint, 'A.pas', 5, 'H2077', 'i'),
    Msg(TAtlasCompilerSeverity.Info, '', 0, '', 'ok')], mProject, False, 46000.0);
  Assert.AreEqual(2, mRecord.Errors);
  Assert.AreEqual(1, mRecord.Warnings);
  Assert.AreEqual(2, mRecord.Hints);
  Assert.IsFalse(mRecord.Succeeded);
  Assert.AreEqual(Int64(4200), mRecord.DurationMs);
  Assert.AreEqual('Win64|Release', mRecord.Target);
end;

procedure TAtlasMessageReportTests.DurationTextShortAndLong;
begin
  Assert.AreEqual('0,0 s', TAtlasBuildHistory.DurationText(0, ','));
  Assert.AreEqual('3,4 s', TAtlasBuildHistory.DurationText(3456, ','));
  Assert.AreEqual('59.9 s', TAtlasBuildHistory.DurationText(59999, '.'));
  Assert.AreEqual('1:00 min', TAtlasBuildHistory.DurationText(60000, ','));
  Assert.AreEqual('2:03 min', TAtlasBuildHistory.DurationText(123400, ','));
  Assert.AreEqual('0,0 s', TAtlasBuildHistory.DurationText(-5, ','));
end;

procedure TAtlasMessageReportTests.ProjectNamesIgnoreCase;
begin
  Build('C:\P\App.dproj', 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Build('c:\p\app.dproj', 'Win32', 'Debug', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000);
  Assert.AreEqual(1, Integer(Length(FHistory.Projects)));
  Assert.AreEqual(2, Integer(Length(FHistory.Builds('C:\P\APP.DPROJ'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMessageReportTests);

end.
