unit Atlas.IDE.Build.Messages.View.Tests;

// Fenster „Compilermeldungen“ (#518), Kern: Zeilen aus dem Bericht (Köpfe der Gruppen, Meldungen, neu und behoben),
// Zusammenfassung, Zeilen des Verlaufs, Hover mit Erklärung und die Stelle zum Springen.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Report,
  Atlas.Plugin.Build.MessageReport,
  Atlas.IDE.Build.Messages.Contract,
  Atlas.IDE.Build.Messages.View;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasMessagesViewTests = class
  private
    FHistory: TAtlasBuildHistory;
    FClock: Integer;
    function Labels: TAtlasMessagesLabels;
    function Warn(const AFileName: string; ALine: Integer; const ACode, AText: string): TAtlasCompilerMessage;
    function Err(const AFileName: string; ALine: Integer; const ACode, AText: string): TAtlasCompilerMessage;
    /// <summary>Alle Zeilen einer Datei liegen in einer Routine: Folgefehler erkennt dann schon die Reihenfolge.
    /// </summary>
    procedure OneRoutinePerFile;
    procedure Build(const APlatform: string; const AMessages: TArray<TAtlasCompilerMessage>; ADurationMs: Int64;
      ASucceeded: Boolean);
    function Report(AGrouping: TAtlasMessageGrouping): TAtlasMessageReport;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RowsHaveAHeaderPerGroup;
    [Test]
    procedure HeaderOfMessagesWithoutFileUsesTheLabel;
    [Test]
    procedure SeverityHeadersUseTheLabels;
    [Test]
    procedure NewMessageCarriesItsState;
    [Test]
    procedure FixedGroupComesLast;
    [Test]
    procedure PlaceUnderAUnitIsTheLine;
    [Test]
    procedure PlaceInOtherGroupingsNamesTheFile;
    [Test]
    procedure TargetsColumnListsBothPlatforms;
    [Test]
    procedure SummaryWithoutComparison;
    [Test]
    procedure SummaryWithComparison;
    [Test]
    procedure HistoryRowsShowDurationResultAndCounts;
    [Test]
    procedure HoverNamesTheMessageTheExplanationAndTheState;
    [Test]
    procedure HoverOfAHeaderIsEmpty;
    [Test]
    procedure OnlyMessagesWithAPlaceCanJump;
    [Test]
    procedure ProjectNameDropsFolderAndExtension;
    [Test]
    procedure FollowUpRowsCarryStateAndCause;
    [Test]
    procedure FollowUpsAreNotMarkedWhenOff;
    [Test]
    procedure FollowUpAfterANewMessageKeepsBothStates;
    [Test]
    procedure FollowUpOfAnotherFileNamesTheFile;
    [Test]
    procedure SummaryCountsFollowUpsOnlyWhenAsked;
    [Test]
    procedure HoverAddsTheCauseOfAFollowUp;
    /// <summary>Der Hover einer behobenen Meldung nennt „behoben“, nicht „neu“.</summary>
    [Test]
    procedure HoverOfAFixedMessageSaysFixed;
    /// <summary>Der Kern für die IDE-Seite reicht jede Funktion an die Ansicht weiter.</summary>
    [Test]
    procedure LogicDelegatesToView;
  end;

implementation

const
  cProject = 'C:\P\App.dproj';

{ TAtlasMessagesViewTests }

procedure TAtlasMessagesViewTests.Setup;
begin
  FHistory := TAtlasBuildHistory.Create;
  FClock := 0;
end;

procedure TAtlasMessagesViewTests.TearDown;
begin
  FreeAndNil(FHistory);
end;

function TAtlasMessagesViewTests.Labels: TAtlasMessagesLabels;
begin
  Result := Default(TAtlasMessagesLabels);
  Result.NoUnit := '(ohne Datei)';
  Result.NoCode := '(ohne Nummer)';
  Result.Fatal := 'Fatale Fehler';
  Result.Error := 'Fehler';
  Result.Warning := 'Warnungen';
  Result.Hint := 'Hinweise';
  Result.FixedGroup := 'Behoben';
  Result.GroupCaption := '%s (%d)';
  Result.StateNew := 'neu';
  Result.StateFixed := 'behoben';
  Result.ResultOk := 'erfolgreich';
  Result.ResultFailed := 'fehlgeschlagen';
  Result.SummaryFirst := '%d von %d, kein Vergleich';
  Result.SummaryCompared := '%d von %d, %d neu, %d behoben seit %s';
  Result.Place := '%s (%d)';
  Result.HoverFixed := 'war im vorigen Build noch da';
  Result.HoverNew := 'neu seit dem vorigen Build';
  Result.StateFollowUp := 'Folgefehler';
  Result.HoverFollowUp := 'Wahrscheinlich Folgefehler von Zeile %d (%s)';
  Result.HoverFollowUpIn := 'Wahrscheinlich Folgefehler von %s, Zeile %d (%s)';
  Result.SummaryFollowUps := '%d wahrscheinliche Folgefehler';
end;

function TAtlasMessagesViewTests.Warn(const AFileName: string; ALine: Integer; const ACode,
  AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := TAtlasCompilerSeverity.Warning;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := 5;
  Result.Code := ACode;
  Result.Text := AText;
end;

function TAtlasMessagesViewTests.Err(const AFileName: string; ALine: Integer; const ACode,
  AText: string): TAtlasCompilerMessage;
begin
  Result := Warn(AFileName, ALine, ACode, AText);
  Result.Severity := TAtlasCompilerSeverity.Error;
end;

procedure TAtlasMessagesViewTests.OneRoutinePerFile;
begin
  FHistory.RoutineStart :=
    function(const AFileName: string; ALine: Integer): Integer
    begin
      Result := 1;
    end;
end;

procedure TAtlasMessagesViewTests.Build(const APlatform: string; const AMessages: TArray<TAtlasCompilerMessage>;
  ADurationMs: Int64; ASucceeded: Boolean);
var
  mProject: TAtlasCompileProject;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := cProject;
  mProject.Platform := APlatform;
  mProject.Configuration := 'Debug';
  mProject.DurationMs := ADurationMs;
  Inc(FClock);
  FHistory.Add(TAtlasBuildRecord.Create(AMessages, mProject, ASucceeded, 46000.0 + FClock / 1440.0));
end;

function TAtlasMessagesViewTests.Report(AGrouping: TAtlasMessageGrouping): TAtlasMessageReport;
begin
  Result := FHistory.Report(cProject, AGrouping, TAtlasReportFilter.All);
end;

procedure TAtlasMessagesViewTests.RowsHaveAHeaderPerGroup;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x'), Warn('C:\P\A.pas', 9, 'W1036', 'Variable y'),
    Warn('C:\P\B.pas', 4, 'W1035', 'Rückgabe')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  Assert.AreEqual(5, Integer(Length(mRows)));
  Assert.AreEqual(Ord(TAtlasMessageRowKind.Header), Ord(mRows[0].Kind));
  Assert.AreEqual('A.pas (2)', mRows[0].Caption);
  Assert.AreEqual('Variable x', mRows[1].Caption);
  Assert.AreEqual('W1036', mRows[1].Code);
  Assert.AreEqual('B.pas (1)', mRows[3].Caption);
end;

procedure TAtlasMessagesViewTests.HeaderOfMessagesWithoutFileUsesTheLabel;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('', 0, '', 'Linker meldet etwas')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  Assert.AreEqual('(ohne Datei) (1)', mRows[0].Caption);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByCode), Labels, False);
  Assert.AreEqual('(ohne Nummer) (1)', mRows[0].Caption);
end;

procedure TAtlasMessagesViewTests.SeverityHeadersUseTheLabels;
var
  mRows: TArray<TAtlasMessageRow>;
  mError: TAtlasCompilerMessage;
begin
  mError := Warn('A.pas', 1, 'E2003', 'Undeklariert');
  mError.Severity := TAtlasCompilerSeverity.Error;
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x'), mError], 1000, False);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.BySeverity), Labels, False);
  Assert.AreEqual('Fehler (1)', mRows[0].Caption);
  Assert.AreEqual('Warnungen (1)', mRows[2].Caption);
end;

procedure TAtlasMessagesViewTests.NewMessageCarriesItsState;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('A.pas', 9, 'W1035', 'Rückgabe')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  Assert.AreEqual('', mRows[1].State);
  Assert.AreEqual('neu', mRows[2].State);
  Assert.AreEqual(Ord(TAtlasMessageChange.Added), Ord(mRows[2].Change));
end;

procedure TAtlasMessagesViewTests.FixedGroupComesLast;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('B.pas', 9, 'W1035', 'Rückgabe')], 1000, True);
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  Assert.AreEqual(4, Integer(Length(mRows)));
  Assert.AreEqual('Behoben (1)', mRows[2].Caption);
  Assert.AreEqual('behoben', mRows[3].State);
  Assert.AreEqual('Rückgabe', mRows[3].Caption);
  Assert.IsFalse(mRows[3].CanJump, 'eine behobene Meldung hat keine Stelle mehr');
end;

procedure TAtlasMessagesViewTests.PlaceUnderAUnitIsTheLine;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  Assert.AreEqual('3', mRows[1].Place);
end;

procedure TAtlasMessagesViewTests.PlaceInOtherGroupingsNamesTheFile;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByCode), Labels, False);
  Assert.AreEqual('A.pas (3)', mRows[1].Place);
  Assert.AreEqual('C:\P\A.pas', mRows[1].FileName);
  Assert.AreEqual(3, mRows[1].Line);
  Assert.AreEqual(5, mRows[1].Column);
end;

procedure TAtlasMessagesViewTests.TargetsColumnListsBothPlatforms;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  Build('Win64', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('Win32, Win64', mRows[1].Targets);
end;

procedure TAtlasMessagesViewTests.SummaryWithoutComparison;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  Assert.AreEqual('1 von 1, kein Vergleich',
    TAtlasMessagesView.Summary(Report(TAtlasMessageGrouping.ByUnit), Labels, False));
end;

procedure TAtlasMessagesViewTests.SummaryWithComparison;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('B.pas', 1, 'W1035', 'Rückgabe')], 1000, True);
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('C.pas', 1, 'W1000', 'Veraltet')], 1000, True);
  Assert.AreEqual('2 von 2, 1 neu, 1 behoben seit ' + TAtlasMessagesView.TimeText(46000.0 + 1 / 1440.0),
    TAtlasMessagesView.Summary(Report(TAtlasMessageGrouping.ByUnit), Labels, False));
end;

procedure TAtlasMessagesViewTests.HistoryRowsShowDurationResultAndCounts;
var
  mRows: TArray<TAtlasHistoryRow>;
  mError: TAtlasCompilerMessage;
begin
  mError := Warn('A.pas', 1, 'E2003', 'Undeklariert');
  mError.Severity := TAtlasCompilerSeverity.Error;
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 3400, True);
  Build('Win64', [mError, Warn('A.pas', 3, 'W1036', 'Variable x')], 83000, False);
  mRows := TAtlasMessagesView.HistoryRows(FHistory.Builds(cProject), Labels, ',');
  Assert.AreEqual(2, Integer(Length(mRows)));
  // Der jüngste Build zuerst.
  Assert.AreEqual('Win64 Debug', mRows[0].Target);
  Assert.AreEqual('1:23 min', mRows[0].Duration);
  Assert.AreEqual('fehlgeschlagen', mRows[0].Result);
  Assert.AreEqual(1, mRows[0].Errors);
  Assert.AreEqual(1, mRows[0].Warnings);
  Assert.AreEqual('3,4 s', mRows[1].Duration);
  Assert.AreEqual('erfolgreich', mRows[1].Result);
  Assert.AreEqual(0, mRows[1].Hints);
end;

procedure TAtlasMessagesViewTests.HoverNamesTheMessageTheExplanationAndTheState;
var
  mRows: TArray<TAtlasMessageRow>;
  mHover: string;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('A.pas', 9, 'W1035', 'Rückgabe')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  mHover := TAtlasMessagesView.Hover(mRows[2], 'Rückgabewert fehlt: Ursache', Labels);
  Assert.IsTrue(mHover.Contains('W1035 Rückgabe'));
  Assert.IsTrue(mHover.Contains('Rückgabewert fehlt: Ursache'));
  Assert.IsTrue(mHover.Contains('neu seit dem vorigen Build'));
  // Ohne Erklärung steht nur die Zeile.
  mHover := TAtlasMessagesView.Hover(mRows[1], '', Labels);
  Assert.AreEqual('W1036 Variable x', mHover);
end;

procedure TAtlasMessagesViewTests.HoverOfAHeaderIsEmpty;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  Assert.AreEqual('', TAtlasMessagesView.Hover(mRows[0], 'x', Labels));
end;

procedure TAtlasMessagesViewTests.OnlyMessagesWithAPlaceCanJump;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('', 0, '', 'Linker meldet etwas')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  // Gruppe ohne Datei zuerst: Kopf, Meldung; dann A.pas: Kopf, Meldung.
  Assert.IsFalse(mRows[0].CanJump, 'Kopf');
  Assert.IsFalse(mRows[1].CanJump, 'ohne Datei');
  Assert.IsFalse(mRows[2].CanJump, 'Kopf');
  Assert.IsTrue(mRows[3].CanJump);
end;

procedure TAtlasMessagesViewTests.ProjectNameDropsFolderAndExtension;
begin
  Assert.AreEqual('App', TAtlasMessagesView.ProjectName('C:\P\App.dproj'));
  Assert.AreEqual('Tool.Server', TAtlasMessagesView.ProjectName('/home/x/Tool.Server.dpr'));
  Assert.AreEqual('App', TAtlasMessagesView.ProjectName('App'));
end;

procedure TAtlasMessagesViewTests.FollowUpRowsCarryStateAndCause;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  OneRoutinePerFile;
  Build('Win32', [Err('C:\P\A.pas', 9, 'E2066', 'Fehlendes ;'), Err('C:\P\A.pas', 11, 'E2003', 'Unbekannt')], 1000,
    False);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, True);
  Assert.IsFalse(mRows[1].FollowUp, 'Ursache');
  Assert.AreEqual('', mRows[1].State);
  Assert.IsTrue(mRows[2].FollowUp);
  Assert.AreEqual('Folgefehler', mRows[2].State);
  Assert.AreEqual('Wahrscheinlich Folgefehler von Zeile 9 (E2066)', mRows[2].FollowUpText);
end;

procedure TAtlasMessagesViewTests.FollowUpsAreNotMarkedWhenOff;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  OneRoutinePerFile;
  Build('Win32', [Err('C:\P\A.pas', 9, 'E2066', 'Fehlendes ;'), Err('C:\P\A.pas', 11, 'E2003', 'Unbekannt')], 1000,
    False);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  Assert.IsFalse(mRows[2].FollowUp);
  Assert.AreEqual('', mRows[2].State);
  Assert.AreEqual('', mRows[2].FollowUpText);
end;

procedure TAtlasMessagesViewTests.FollowUpAfterANewMessageKeepsBothStates;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  OneRoutinePerFile;
  Build('Win32', [Err('C:\P\A.pas', 9, 'E2066', 'Fehlendes ;')], 1000, False);
  Build('Win32', [Err('C:\P\A.pas', 9, 'E2066', 'Fehlendes ;'), Err('C:\P\A.pas', 11, 'E2003', 'Unbekannt')], 1000,
    False);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, True);
  Assert.AreEqual('neu, Folgefehler', mRows[2].State);
end;

procedure TAtlasMessagesViewTests.FollowUpOfAnotherFileNamesTheFile;
var
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Err('C:\P\B.pas', 3, 'E2003', 'Unbekannt'),
    Err('C:\P\A.pas', 1, 'F2063', 'Verwendete Unit ''B.pas'' kann nicht kompiliert werden')], 1000, False);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, True);
  // A.pas steht vor B.pas: Kopf, F2063, Kopf, E2003.
  Assert.IsTrue(mRows[1].FollowUp);
  Assert.AreEqual('Wahrscheinlich Folgefehler von B.pas, Zeile 3 (E2003)', mRows[1].FollowUpText);
  Assert.IsFalse(mRows[3].FollowUp);
end;

procedure TAtlasMessagesViewTests.SummaryCountsFollowUpsOnlyWhenAsked;
var
  mReport: TAtlasMessageReport;
begin
  OneRoutinePerFile;
  Build('Win32', [Err('C:\P\A.pas', 9, 'E2066', 'Fehlendes ;'), Err('C:\P\A.pas', 11, 'E2003', 'Unbekannt'),
    Err('C:\P\A.pas', 12, 'E2003', 'Unbekannt')], 1000, False);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  Assert.AreEqual(2, mReport.FollowUpCount);
  Assert.AreEqual('3 von 3, kein Vergleich 2 wahrscheinliche Folgefehler',
    TAtlasMessagesView.Summary(mReport, Labels, True));
  Assert.AreEqual('3 von 3, kein Vergleich', TAtlasMessagesView.Summary(mReport, Labels, False));
end;

procedure TAtlasMessagesViewTests.HoverAddsTheCauseOfAFollowUp;
var
  mRows: TArray<TAtlasMessageRow>;
  mHover: string;
begin
  OneRoutinePerFile;
  Build('Win32', [Err('C:\P\A.pas', 9, 'E2066', 'Fehlendes ;'), Err('C:\P\A.pas', 11, 'E2003', 'Unbekannt')], 1000,
    False);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, True);
  mHover := TAtlasMessagesView.Hover(mRows[2], '', Labels);
  Assert.IsTrue(mHover.Contains('E2003 Unbekannt'));
  Assert.IsTrue(mHover.Contains('Wahrscheinlich Folgefehler von Zeile 9 (E2066)'));
  Assert.IsFalse(TAtlasMessagesView.Hover(mRows[1], '', Labels).Contains('Folgefehler'));
end;

procedure TAtlasMessagesViewTests.HoverOfAFixedMessageSaysFixed;
var
  mRows: TArray<TAtlasMessageRow>;
  mRow: TAtlasMessageRow;
  mHover: string;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x'), Warn('B.pas', 1, 'W1035', 'Rückgabe')], 1000, True);
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 1000, True);
  mRows := TAtlasMessagesView.Rows(Report(TAtlasMessageGrouping.ByUnit), Labels, False);
  mHover := '';
  for mRow in mRows do
  begin
    if mRow.Change = TAtlasMessageChange.Fixed then
    begin
      mHover := TAtlasMessagesView.Hover(mRow, '', Labels);
    end;
  end;
  Assert.AreEqual('W1035 Rückgabe' + sLineBreak + Labels.HoverFixed, mHover);
end;

procedure TAtlasMessagesViewTests.LogicDelegatesToView;
var
  mLogic: TAtlasMessagesLogic;
  mReport: TAtlasMessageReport;
  mRows: TArray<TAtlasMessageRow>;
begin
  Build('Win32', [Warn('A.pas', 3, 'W1036', 'Variable x')], 3400, True);
  mReport := Report(TAtlasMessageGrouping.ByUnit);
  mLogic := TAtlasMessagesView.Logic;
  mRows := mLogic.Rows(mReport, Labels, False);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('Variable x', mRows[1].Caption);
  Assert.AreEqual('3,4 s', mLogic.HistoryRows(FHistory.Builds(cProject), Labels, ',')[0].Duration);
  Assert.AreEqual('1 von 1, kein Vergleich', mLogic.Summary(mReport, Labels, False));
  Assert.AreEqual('W1036 Variable x' + sLineBreak + 'Ursache', mLogic.Hover(mRows[1], 'Ursache', Labels));
  Assert.AreEqual('App', mLogic.ProjectName(cProject));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMessagesViewTests);

end.
