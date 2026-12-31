unit Atlas.IDE.Debugger.Debug.Hosting.TextFormats.Tests;

// Texte mit Platzhaltern des Moduls Debugger (#3990): Fmt jeder Tabelle setzt die Werte in den Text derselben Id
// und Sprache ein. Die Tabellen selbst prüft Atlas.IDE.Debugger.Debug.Hosting.Texts.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugTextFormatsTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Fmt der Tabellen von Zugriffsverletzung bis Lecks, in beiden Sprachen.</summary>
    [Test]
    procedure FormatsFirstTables;
    /// <summary>Fmt der Tabellen von Logpunkten bis Werten, in beiden Sprachen.</summary>
    [Test]
    procedure FormatsLastTables;
    /// <summary>Der Befehlsname „Gezielt hineinspringen“ kommt aus Base und folgt dessen Sprache.</summary>
    [Test]
    procedure StepIntoTargetCommandComesFromBase;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolationTexts,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleTexts,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreakpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateTexts,
  Atlas.IDE.Debugger.Debug.Hosting.EventBreakTexts,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ExplainTexts,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts,
  Atlas.IDE.Debugger.Debug.Hosting.MethodBreakpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatementTexts,
  Atlas.IDE.Debugger.Debug.Hosting.NoteTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.OpenedFilesTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelWatchTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportTexts,
  Atlas.IDE.Debugger.Debug.Hosting.SessionTexts,
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts;

/// <summary>Fmt liefert den Text mit eingesetzten Werten (nicht den Text mit Platzhaltern).</summary>
procedure AssertFormatted(const AActual, ATemplate: string; const AArgs: array of const);
begin
  Assert.AreEqual(Format(ATemplate, AArgs), AActual);
  Assert.AreNotEqual(ATemplate, AActual);
  Assert.IsTrue(Pos('7', AActual) > 0, AActual);
end;

procedure TAtlasDebugTextFormatsTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
end;

procedure TAtlasDebugTextFormatsTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasDebugTextFormatsTests.FormatsFirstTables;
var
  mLanguage: TAtlasLanguage;
begin
  for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
  begin
    TAtlasStrings.Language := mLanguage;
    AssertFormatted(TAtlasAccessViolationStrings.Fmt(TAtlasAccessViolationTextId.DebugAvNil, ['Kunde7']),
      TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvNil), ['Kunde7']);
    AssertFormatted(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointCheckSummary, [7]),
      TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointCheckSummary), [7]);
    AssertFormatted(TAtlasCallStackStrings.Fmt(TAtlasCallStackTextId.CallStackGroupMixed, [7]),
      TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackGroupMixed), [7]);
    AssertFormatted(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.NoteEnded, ['Kunde7']),
      TAtlasConsoleStrings.Text(TAtlasConsoleTextId.NoteEnded), ['Kunde7']);
    AssertFormatted(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataCommandFor, ['Kunde7']),
      TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.DataCommandFor), ['Kunde7']);
    AssertFormatted(TAtlasEvaluateStrings.Fmt(TAtlasEvaluateTextId.DebugEvaluateModifyPrompt, ['Kunde7']),
      TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluateModifyPrompt), ['Kunde7']);
    AssertFormatted(TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakFrequent, ['Kunde7']),
      TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakFrequent), ['Kunde7']);
    AssertFormatted(TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogNotFound, ['Kunde7']),
      TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogNotFound), ['Kunde7']);
    AssertFormatted(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsIgnoreClassNamed, ['Kunde7']),
      TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsIgnoreClassNamed), ['Kunde7']);
    AssertFormatted(TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableRelease, ['Kunde7']),
      TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableRelease), ['Kunde7']);
    AssertFormatted(TAtlasLeaksStrings.Fmt(TAtlasLeaksTextId.LeaksFromLogFile, ['Kunde7']),
      TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksFromLogFile), ['Kunde7']);
    AssertFormatted(TAtlasLogpointsStrings.Fmt(TAtlasLogpointsTextId.LogpointDialogTitle, ['Kunde7']),
      TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.LogpointDialogTitle), ['Kunde7']);
  end;
end;

procedure TAtlasDebugTextFormatsTests.FormatsLastTables;
var
  mLanguage: TAtlasLanguage;
begin
  for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
  begin
    TAtlasStrings.Language := mLanguage;
    AssertFormatted(TAtlasMemoryStrings.Fmt(TAtlasMemoryTextId.MemoryNow, ['Kunde7']),
      TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryNow), ['Kunde7']);
    AssertFormatted(TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsSet, [7]),
      TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsSet), [7]);
    AssertFormatted(TAtlasNextStatementStrings.Fmt(TAtlasNextStatementTextId.RerunOne, [7]),
      TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.RerunOne), [7]);
    AssertFormatted(TAtlasNoteStrings.Fmt(TAtlasNoteTextId.NoteSaved, ['Kunde7']),
      TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteSaved), ['Kunde7']);
    AssertFormatted(TAtlasObjectMarksStrings.Fmt(TAtlasObjectMarksTextId.MarkObjectPrompt, ['Kunde7']),
      TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.MarkObjectPrompt), ['Kunde7']);
    AssertFormatted(TAtlasOpenedFilesStrings.Fmt(TAtlasOpenedFilesTextId.OpenedAskText, [7]),
      TAtlasOpenedFilesStrings.Text(TAtlasOpenedFilesTextId.OpenedAskText), [7]);
    AssertFormatted(TAtlasParallelWatchStrings.Fmt(TAtlasParallelWatchTextId.ParallelWatchManual, [7]),
      TAtlasParallelWatchStrings.Text(TAtlasParallelWatchTextId.ParallelWatchManual), [7]);
    AssertFormatted(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileBuildFailed, ['Kunde7']),
      TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileBuildFailed), ['Kunde7']);
    AssertFormatted(TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportMapMissing, ['Kunde7']),
      TAtlasRuntimeReportStrings.Text(TAtlasRuntimeReportTextId.RuntimeReportMapMissing), ['Kunde7']);
    AssertFormatted(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.RestartReenabled, [7]),
      TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartReenabled), [7]);
    AssertFormatted(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepIntoTargetFailed, ['Kunde7']),
      TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepIntoTargetFailed), ['Kunde7']);
    AssertFormatted(TAtlasValuesStrings.Fmt(TAtlasValuesTextId.DebugVisualizerName, ['Kunde7']),
      TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugVisualizerName), ['Kunde7']);
  end;
end;

procedure TAtlasDebugTextFormatsTests.StepIntoTargetCommandComesFromBase;
var
  mLanguage: TAtlasLanguage;
  mGerman: string;
begin
  for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
  begin
    TAtlasStrings.Language := mLanguage;
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.StepIntoTargetCommand),
      TAtlasDebugCommandsStrings.StepIntoTargetCommand);
  end;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mGerman := TAtlasDebugCommandsStrings.StepIntoTargetCommand;
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreNotEqual(mGerman, TAtlasDebugCommandsStrings.StepIntoTargetCommand);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugTextFormatsTests);

end.
