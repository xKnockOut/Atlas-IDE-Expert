unit Atlas.IDE.Debugger.Debug.Providers.Output.Tests;

// Tests der Composition für Ausgaben des Programms (#3990): Konsole, Speicher, Neustart, Laufzeitbericht, Lecks,
// Ereignisprotokoll, Debug-Notiz und „nicht verfügbar“ bekommen im Hosting eine Logik, die die passende
// Funktion der Internals ruft.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugProvidersOutputTests = class
  public
    /// <summary>Konsole: Puffer, Programmart, Startwahl, Exit-Code, Anhängen, Farben, Fundstellen.</summary>
    [Test]
    procedure ConsoleFollowsInternals;
    /// <summary>Speicher, Neustart und Laufzeitbericht wie die Internals.</summary>
    [Test]
    procedure MemoryRestartReportFollowInternals;
    /// <summary>Lecks: Erfassen, Verlauf, Zeilen und Texte wie die Internals.</summary>
    [Test]
    procedure LeaksFollowInternals;
    /// <summary>Ereignisprotokoll: Einordnen, Farben, Sprünge, Symbole und Ablauf wie die Internals.</summary>
    [Test]
    procedure EventLogFollowsInternals;
    /// <summary>Debug-Notiz und Erklärung „nicht verfügbar“ wie die Internals.</summary>
    [Test]
    procedure NoteAndUnavailableFollowInternals;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.LeakReport.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.Console,
  Atlas.IDE.Debugger.Debug.Contract.Memory,
  Atlas.IDE.Debugger.Debug.Contract.Restart,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Contract.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.ConsoleCapture,
  Atlas.IDE.Debugger.Debug.Internals.ConsoleLocations,
  Atlas.IDE.Debugger.Debug.Internals.MemoryTimeline,
  Atlas.IDE.Debugger.Debug.Internals.Restart,
  Atlas.IDE.Debugger.Debug.Internals.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Internals.LeakCapture,
  Atlas.IDE.Debugger.Debug.Internals.LeakFlow,
  Atlas.IDE.Debugger.Debug.Internals.LeakView,
  Atlas.IDE.Debugger.Debug.Internals.EventLog,
  Atlas.IDE.Debugger.Debug.Internals.EventLogFlow,
  Atlas.IDE.Debugger.Debug.Internals.Logpoint,
  Atlas.IDE.Debugger.Debug.Internals.Note,
  Atlas.IDE.Debugger.Debug.Internals.Unavailable,
  Atlas.IDE.Debugger.Debug.Internals.UnavailableNote,
  Atlas.IDE.Debugger.Debug.Providers.Console,
  Atlas.IDE.Debugger.Debug.Providers.Memory,
  Atlas.IDE.Debugger.Debug.Providers.Restart,
  Atlas.IDE.Debugger.Debug.Providers.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Providers.Leaks,
  Atlas.IDE.Debugger.Debug.Providers.EventLog,
  Atlas.IDE.Debugger.Debug.Providers.Note,
  Atlas.IDE.Debugger.Debug.Providers.Unavailable;

procedure TAtlasDebugProvidersOutputTests.ConsoleFollowsInternals;
var
  mLogic: IAtlasDebugConsoleLogic;
  mLocation, mExpected: TAtlasConsoleLocation;
begin
  mLogic := TAtlasDebugConsoleLogic.Create;
  Assert.IsNotNull(mLogic.NewBuffer(65001, 100));
  Assert.IsTrue(mLogic.KindOfFile('C:\fehlt\App.exe') = TAtlasConsoleImage.KindOfFile('C:\fehlt\App.exe'));
  Assert.IsTrue(mLogic.Choose(Default(TAtlasConsoleLaunchFacts)) =
    TAtlasConsoleLaunch.Choose(Default(TAtlasConsoleLaunchFacts)));
  Assert.AreEqual(TAtlasConsoleLaunch.ExitCodeText(3), mLogic.ExitCodeText(3));
  Assert.AreNotEqual(mLogic.ExitCodeText(3), mLogic.ExitCodeText(4));
  Assert.IsTrue(mLogic.AttachNext(Default(TAtlasConsoleAttachFacts)) =
    TAtlasConsoleAttach.Next(Default(TAtlasConsoleAttachFacts)));
  Assert.IsTrue(TAtlasConsoleColors.ForStream(TAtlasConsoleStream.Error, $FFFFFF, $000000) =
    mLogic.ColorFor(TAtlasConsoleStream.Error, $FFFFFF, $000000));
  Assert.IsTrue(mLogic.ColorFor(TAtlasConsoleStream.Error, $FFFFFF, $000000) <>
    mLogic.ColorFor(TAtlasConsoleStream.Input, $FFFFFF, $000000));
  Assert.IsTrue(mLogic.FindLocation('Fehler in C:\P\Kunden.pas(41): x', mLocation));
  Assert.IsTrue(TAtlasConsoleLocations.Find('Fehler in C:\P\Kunden.pas(41): x', mExpected));
  Assert.AreEqual(mExpected.Line, mLocation.Line);
  Assert.IsFalse(mLogic.FindLocation('nichts', mLocation));
  Assert.AreEqual(TAtlasConsoleLocations.Resolve('Src/Fehlt.pas', nil), mLogic.ResolveFile('Src/Fehlt.pas', nil));
end;

procedure TAtlasDebugProvidersOutputTests.MemoryRestartReportFollowInternals;
var
  mMemory: IAtlasDebugMemoryLogic;
  mRestart: IAtlasDebugRestartLogic;
  mReport: IAtlasDebugRuntimeReportLogic;
  mFormat: TFormatSettings;
  mRead: TAtlasRuntimeReport;
begin
  mMemory := TAtlasDebugMemoryLogic.Create;
  mFormat := TFormatSettings.Invariant;
  Assert.IsNotNull(mMemory.NewTimeline());
  Assert.AreEqual(TAtlasMemoryFormat.Bytes(5 * 1024 * 1024, mFormat), mMemory.Bytes(5 * 1024 * 1024, mFormat));
  Assert.AreEqual(TAtlasMemoryFormat.Value(TAtlasMemorySeries.Handles, 12, mFormat),
    mMemory.Value(TAtlasMemorySeries.Handles, 12, mFormat));
  Assert.AreEqual(TAtlasMemoryFormat.Signed(TAtlasMemorySeries.Handles, 12, mFormat),
    mMemory.Signed(TAtlasMemorySeries.Handles, 12, mFormat));
  Assert.AreNotEqual(mMemory.Value(TAtlasMemorySeries.Handles, 12, mFormat),
    mMemory.Signed(TAtlasMemorySeries.Handles, 12, mFormat));
  mRestart := TAtlasDebugRestartLogic.Create;
  Assert.IsNotNull(mRestart.NewRun(True, False));
  Assert.AreEqual(TAtlasRestartBreakpoints.KeyOf('C:\P\A.pas', 5), mRestart.KeyOf('C:\P\A.pas', 5));
  Assert.AreEqual(1, Integer(Length(mRestart.ToReenable(True, ['a', 'b'], ['b', 'c']))));
  Assert.AreEqual('b', mRestart.ToReenable(True, ['a', 'b'], ['b', 'c'])[0]);
  mReport := TAtlasDebugRuntimeReportLogic.Create;
  Assert.AreEqual(TAtlasRuntimeReports.ArgumentsJson('App', 'x'), mReport.Arguments('App', 'x'));
  Assert.AreEqual(TAtlasRuntimeReports.ClearArgumentsJson('App'), mReport.ClearArguments('App'));
  Assert.AreNotEqual(mReport.Arguments('App', ''), mReport.ClearArguments('App'));
  Assert.IsFalse(mReport.FromJson('kein JSON', mRead));
  Assert.AreEqual(0, Integer(Length(mReport.IssueStacks(nil, mRead))), 'ohne Tracker kein Eintrag');
  mReport.OpenIssue(nil, mRead, 0, Default(TAtlasRuntimeBuildState));
end;

procedure TAtlasDebugProvidersOutputTests.LeaksFollowInternals;
var
  mLogic: IAtlasDebugLeaksLogic;
  mBox, mLog: TAtlasLeakCapture;
  mHistory: TAtlasLeakHistory;
  mEntries: TArray<TAtlasLeakEntry>;
  mRow: TAtlasLeakRow;
begin
  mLogic := TAtlasDebugLeaksLogic.Create;
  Assert.IsFalse(mLogic.FromWindowTexts(['Hallo'], mBox));
  Assert.IsFalse(mLogic.FromLogFile('C:\P\App_MemoryManager_EventLog.txt', '', Now, Now, mLog));
  mBox := Default(TAtlasLeakCapture);
  mLog := Default(TAtlasLeakCapture);
  Assert.IsTrue(mLogic.Choose(mBox, mLog).Source = TAtlasLeakCaptures.Choose(mBox, mLog).Source);
  mHistory := TAtlasLeakCaptures.HistoryFromText('count:TKunde=3');
  Assert.AreEqual(TAtlasLeakCaptures.NextHistory(Default(TLeakReport), mHistory).CountOf('TKunde'),
    mLogic.NextHistory(Default(TLeakReport), mHistory).CountOf('TKunde'));
  Assert.AreEqual(TAtlasLeakFlow.HistoryPath('App', 'C:\P', 'h.txt'), mLogic.HistoryPath('App', 'C:\P', 'h.txt'));
  mRow := Default(TAtlasLeakRow);
  mRow.Kind := TAtlasLeakRowKind.Group;
  SetLength(mRow.Group.Frames, 1);
  mRow.Group.Frames[0].FileName := 'Kunden.pas';
  mRow.Group.Frames[0].Line := 41;
  mRow.Group.Site := 0;
  Assert.IsTrue(mLogic.OpenOf(mRow) = TAtlasLeakOpen.Site);
  Assert.AreEqual('Kunden.pas', mLogic.SiteOf(mRow).FileName);
  Assert.AreEqual('C:\P\Kunden.pas', mLogic.FileNamed(['C:\Q\A.pas', 'C:\P\Kunden.pas'], 'Kunden.pas'));
  Assert.AreEqual(TAtlasLeakFlow.Compared(mHistory, False).CountOf('TKunde'),
    mLogic.Compared(mHistory, False).CountOf('TKunde'));
  SetLength(mEntries, 1);
  mEntries[0].Name := 'TKunde';
  mLogic.ApplyKnown(mEntries, mLogic.MarkKnown(mHistory, 'TKunde', True));
  Assert.IsTrue(mEntries[0].Known);
  Assert.AreEqual(TAtlasLeakFlow.StatusWith('a', 'b'), mLogic.StatusWith('a', 'b'));
  Assert.AreEqual(TAtlasLeakViews.CandidateArgumentsJson('a', 'b'), mLogic.CandidateArguments('a', 'b'));
  Assert.AreEqual(TAtlasLeakViews.CanOpen(mRow), mLogic.CanOpen(mRow));
  Assert.IsTrue(mLogic.CanOpen(mRow));
end;

procedure TAtlasDebugProvidersOutputTests.EventLogFollowsInternals;
var
  mLogic: IAtlasDebugEventLogLogic;
  mText, mThread, mExpectedText, mExpectedThread, mOutput: string;
  mColor: Cardinal;
  mFound: TAtlasSymbol;
  mMerger: IAtlasLogpointMerger;
begin
  mLogic := TAtlasDebugEventLogLogic.Create;
  Assert.IsTrue(mLogic.EventClassify('Module Load: KERNEL32.dll', mText, mThread) =
    TAtlasEventLog.Classify('Module Load: KERNEL32.dll', mExpectedText, mExpectedThread));
  Assert.AreEqual(mExpectedText, mText);
  Assert.IsTrue(mLogic.EventColorOf(mLogic.EventColorsParse('Fehler=#FF0000'), 'Ein Fehler', mColor));
  Assert.IsFalse(mLogic.EventColorOf(mLogic.EventColorsParse('Fehler=#FF0000'), 'Alles gut', mColor));
  Assert.AreEqual('Fehler=#FF0000', mLogic.EventColorsNormalize(' Fehler = #ff0000 ; ohne Farbe'));
  Assert.AreEqual(Default(TAtlasEventEntry).TimeText, mLogic.EventTimeText(Default(TAtlasEventEntry)));
  Assert.AreEqual(Default(TAtlasEventFilter).Valid, mLogic.EventFilterValid(Default(TAtlasEventFilter)));
  Assert.IsTrue(mLogic.EventJumpFind('C:\P\Kunden.pas(41)').Kind = TAtlasEventJump.Find('C:\P\Kunden.pas(41)').Kind);
  Assert.AreEqual(TAtlasEventLogFlow.SkipFromWindow(True, TAtlasEventKind.Output),
    mLogic.EventSkipFromWindow(True, TAtlasEventKind.Output));
  Assert.AreEqual(TAtlasEventLogFlow.SkipFromWindow(False, TAtlasEventKind.Output),
    mLogic.EventSkipFromWindow(False, TAtlasEventKind.Output));
  Assert.AreEqual(1, mLogic.EventFirstNew(2, ['b'], 2,
    function(AIndex: Integer): string
    begin
      Result := Chr(Ord('b') + AIndex);
    end));
  Assert.IsFalse(mLogic.EventFindSymbol(nil, 'TKunde.Lies', mFound));
  Assert.AreEqual(TAtlasEventLogFlow.SymbolName('Kunden.TKunde.Lies'), mLogic.EventSymbolName('Kunden.TKunde.Lies'));
  Assert.AreEqual(Int64(500), mLogic.EventElapsed(1000, 1500));
  Assert.AreEqual(TAtlasEventLogFlow.SaveName('App'), mLogic.EventSaveName('App'));
  Assert.IsTrue(mLogic.EventNeedsMerger(nil, '[LOG]'));
  mMerger := TAtlasLogpointMerger.Create('[LOG]');
  Assert.IsFalse(mLogic.EventNeedsMerger(mMerger, '[LOG]'));
  Assert.IsTrue(mLogic.EventLogpointStep(mMerger, TAtlasEventKind.Output, 'x', mOutput) = TAtlasLogpointStep.Keep);
end;

procedure TAtlasDebugProvidersOutputTests.NoteAndUnavailableFollowInternals;
var
  mNote: IAtlasDebugNoteLogic;
  mUnavailable: IAtlasDebugUnavailableLogic;
  mValue: TAtlasDebugValue;
  mFix: TAtlasUnavailableFix;
begin
  mNote := TAtlasDebugNoteLogic.Create;
  Assert.AreEqual(TAtlasDebugNote.Markdown(Default(TAtlasDebugNoteData), Default(TAtlasDebugNoteTexts)),
    mNote.NoteMarkdown(Default(TAtlasDebugNoteData), Default(TAtlasDebugNoteTexts)));
  Assert.AreEqual(TAtlasDebugNote.FileName('notiz', EncodeDate(2026, 5, 4)),
    mNote.NoteFileName('notiz', EncodeDate(2026, 5, 4)));
  Assert.AreEqual(TAtlasDebugNote.HistoryText(nil, 3), mNote.NoteHistoryText(nil, 3));
  mUnavailable := TAtlasDebugUnavailableLogic.Create;
  Assert.IsTrue(TAtlasDebugUnavailable.Explain(Default(TAtlasUnavailableFacts)).Cause =
    mUnavailable.Explain(Default(TAtlasUnavailableFacts)).Cause);
  mValue := Default(TAtlasDebugValue);
  Assert.AreEqual(TAtlasUnavailableNote.CanExplain(mValue, ['*']), mUnavailable.CanExplain(mValue, ['*']));
  Assert.IsTrue(mUnavailable.AskServer(True, True, 'X'));
  Assert.IsFalse(mUnavailable.AskServer(False, True, 'X'));
  Assert.IsTrue(mUnavailable.OriginOf(Default(TAtlasUnavailableSwitch)) =
    TAtlasUnavailableNote.OriginOf(Default(TAtlasUnavailableSwitch)));
  Assert.AreEqual(TAtlasUnavailableNote.Joined('a', 'b'), mUnavailable.Joined('a', 'b'));
  Assert.AreEqual('a', mUnavailable.Joined('a', ''));
  Assert.IsFalse(mUnavailable.FixOf(mValue, 0, mFix));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugProvidersOutputTests);

end.
