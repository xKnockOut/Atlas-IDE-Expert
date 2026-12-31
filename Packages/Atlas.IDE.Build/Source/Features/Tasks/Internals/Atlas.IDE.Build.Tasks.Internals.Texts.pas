/// <summary>Texte der Projektaufgaben (#900) in der Sprache der Oberfläche, ohne Fenster prüfbar.</summary>
/// <remarks>
/// - Kopfzeile je Lauf im Register „Atlas-Aufgaben“: Name, Exit-Code, Dauer,
///   Zahl der Befunde; bei Zeitlimit, Abbruch, fehlendem Programm (mit dem
///   Ordner, in dem gesucht wurde) und Startfehler ein eigener Text.
/// - Meldung der Prüfung vor dem Build („Delphi-12-Prüfung: 2 Fehler, Build
///   abgebrochen“).
/// - Letztes Ergebnis für Statusfeld, Befehlspalette und Menü.
/// - Verworfene Einträge aus tasks (#1458: Atlas.IDE.Build.Tasks.Internals.Definitions
///   liefert Art, Stelle und Wert als TAtlasTaskIssue).
/// - Die Texte selbst stehen in TAtlasTasksTexts, auf Deutsch und Englisch (#1455); die Sprache bestimmt Base
///   (TAtlasStrings.Language), jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Texts;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Definitions,
  Atlas.IDE.Build.Tasks.Internals.Runs;

type
  TAtlasTasksTextId = (
    Group, ChoosePrompt, FindingsPrompt, GroupCheck, GroupBuild, GroupTest, GroupOther, ItemDescription, Never,
    Passed, Errors, ExitCode, NotRun, RunningShort, FindingsShown, FindingsHidden, HeaderRunning, HeaderFinished,
    FindingsNone, FindingsOne, FindingsMany, HeaderTimedOut, HeaderCancelled, HeaderMissing, HeaderStartFailed,
    Seconds, Minutes, MoreLines, GateErrors, GateExit, GateNotRun, GateRunning, GateBusy, GatePassed, GateRebuild,
    None, NoChecks, NoLast, AlreadyRunning, NeedsCommandLine, Issue, CancelledAll, NothingRunning,
    OutputOnlyFindings, OutputAll, KeyWhat, WelcomeQuickReasonOff, IssueUnknownMatcher, IssueSeverityMapValue,
    IssueMatcherWithoutRegex, IssueMatcherType, IssueArgsValue, IssueArgsType, IssueKeyUnreadable,
    IssueTimeoutValue, IssueUnknownGroup, IssueBeforeBuildValue, IssueMissingName, IssueMissingCommand,
    IssueTasksType, IssueTaskType, IssueDuplicateName, OriginProject, OriginGroup, OriginGlobal,
    SourceGroupFile, SourceGlobalFile, IssueRunOnValue, IssueFilesType, IssueFilesValue, HeaderTrigger, TriggerSaved,
    TriggerSavedMore, StepName, StepStarted, StepBlocked, StepBusy, StepPassed,
    TrustTitle, TrustQuestion, TrustAllow, TrustNotNow, TrustNever, TrustKindSave, TrustKindBeforeBuild,
    TrustKindStartProfile, TrustRefused, TrustPending, TrustRebuild, BatchArgument);

  TAtlasTasksTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasTasksTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTasksTextId; const AArgs: array of const): string; static;
  end;

  TAtlasTaskTexts = class
  private
    /// <summary>Kopfzeile eines fertigen Laufs ohne den Auslöser.</summary>
    class function Outcome(const ARun: TAtlasTaskRun; ATimeoutSec: Integer): string; static;
  public
    /// <summary>„0,4 s“, „12,3 s“, „2:05 min“.</summary>
    class function Duration(AMs: Int64): string; static;
    /// <summary>Anzeigename der Gruppe AGroup.</summary>
    class function GroupName(AGroup: TAtlasTaskGroup): string; static;
    /// <summary>„keine Befunde“, „1 Befund“, „3 Befunde“.</summary>
    class function Findings(ACount: Integer): string; static;
    /// <summary>Kopfzeile eines laufenden Laufs.</summary>
    class function Running(const AName, ACommandLine: string): string; static;
    /// <summary>Kopfzeile eines fertigen Laufs; ATimeoutSec für den Text beim Zeitlimit. Ein Lauf nach dem
    /// Speichern nennt den Auslöser am Ende (#2299).</summary>
    class function Header(const ARun: TAtlasTaskRun; ATimeoutSec: Integer): string; static;
    /// <summary>Auslöser eines Laufs nach dem Speichern: „nach Speichern von A.pas“, bei mehreren Dateien mit
    /// „(+n weitere)“; '' ohne Dateien (#2299).</summary>
    class function SaveTrigger(const AFiles: TArray<string>): string; static;
    /// <summary>Grund des Abbruchs vor dem Build durch ARun.</summary>
    class function Blocked(const ARun: TAtlasTaskRun): string; static;
    /// <summary>Kurzes letztes Ergebnis („bestanden 14:03“, „2 Fehler 14:03“); ohne Lauf „noch nicht gelaufen“.
    /// </summary>
    class function LastResult(const ALast: TAtlasTaskLastRun; AHas: Boolean): string; static;
    /// <summary>Beschreibung in der Befehlspalette: Gruppe · Befehl · letztes Ergebnis · Herkunft.</summary>
    class function Description(const ATask: TAtlasTaskDefinition; const ALastText: string): string; static;
    /// <summary>Herkunft einer Aufgabe: „Projekt“, „Gruppe“, „Global“ (#2297).</summary>
    class function OriginName(AOrigin: TAtlasTaskOrigin): string; static;
    /// <summary>„Lint: args muss eine Liste sein“.</summary>
    class function Issue(const AIssue: TAtlasTaskIssue): string; static;
    /// <summary>Datei, aus der Einträge verworfen wurden, für die Meldung: Name der .dproj.</summary>
    class function ProjectFileLabel(const AProject: string): string; static;
    /// <summary>„atlas.json der Gruppe Atlas.groupproj“ (AGroupFile = die .groupproj).</summary>
    class function GroupFileLabel(const AGroupFile: string): string; static;
    /// <summary>„settings.json“ (die globale Datei).</summary>
    class function GlobalFileLabel: string; static;
    /// <summary>Meldung zu einem verworfenen Eintrag in der Datei AFileLabel: „Projektaufgaben (App.dproj): …“.
    /// </summary>
    class function IssueLine(const AFileLabel: string; const AIssue: TAtlasTaskIssue): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTasksTextId] of string = (
    ('Atlas-Aufgaben',
     'Aufgabe wählen',
     'Befunde einer Aufgabe ein- oder ausblenden',
     'Prüfung',
     'Build',
     'Test',
     'Sonstiges',
     '%s · %s · %s · %s',
     'noch nicht gelaufen',
     'bestanden %s',
     '%d Fehler %s',
     'Exit-Code %d %s',
     'nicht gelaufen %s',
     'läuft …',
     '%s: Befunde sichtbar',
     '%s: Befunde ausgeblendet',
     '▶ %s läuft: %s',
     '%s: Exit-Code %d, %s, %s',
     'keine Befunde',
     '1 Befund',
     '%d Befunde',
     '%s: nach %d s abgebrochen (Zeitlimit), %s',
     '%s: abgebrochen, %s',
     '%s: Programm „%s“ nicht gefunden (gesucht in %s und in PATH)',
     '%s: Start fehlgeschlagen: %s',
     '%d,%d s',
     '%d:%.2d min',
     '  … %d weitere Zeilen nicht gezeigt',
     '%s: %d Fehler, Build abgebrochen',
     '%s: Exit-Code %d, Build abgebrochen',
     '%s: nicht gelaufen, Build abgebrochen',
     'Atlas-Aufgaben vor dem Build laufen (%s); der Build startet danach.',
     'Atlas-Aufgaben vor dem Build laufen noch.',
     'Atlas-Aufgaben bestanden, %s wird gebaut.',
     'Atlas-Aufgaben bestanden; den Build bitte erneut starten (%s).',
     'Keine Projektaufgaben: Weder die atlas.json des Projekts oder der Projektgruppe noch die globale ' +
     'settings.json hat einen Abschnitt „tasks“.',
     'Keine Aufgaben der Gruppe „check“.',
     'Noch keine Aufgabe gelaufen.',
     '%s läuft schon.',
     '%s braucht einen Kommandozeilen-Compiler (%s); diese Edition von RAD Studio hat keinen. Bauen über die IDE ' +
       '(Projekt › Erzeugen) oder diagnostics.editionCheck ausschalten.',
     'Projektaufgaben (%s): %s',
     '%d Aufgaben abgebrochen.',
     'Keine Aufgabe läuft.',
     'Atlas-Aufgaben: nur Befunde',
     'Atlas-Aufgaben: ganze Ausgabe',
     'Projektaufgabe „%s“',
     'Projektaufgaben sind aus',
     '%s: unbekanntes Muster "%s", Ausgabe ohne Befunde',
     '%s: severityMap "%s" ist weder error, warning noch info',
     '%s: matcher ohne regex',
     '%s: matcher muss Name oder Objekt sein',
     '%s: args enthält einen Wert, der kein Text ist',
     '%s: args muss eine Liste sein',
     '%s: Taste "%s" nicht lesbar',
     '%s: timeoutSec muss eine ganze Zahl ab 0 sein',
     '%s: unbekannte group "%s", gilt als other',
     '%s: beforeBuild "%s" ist weder off, warn noch block',
     '%s: ohne name',
     '%s: ohne command',
     'tasks muss eine Liste sein',
     '%s: kein Objekt',
     '%s: Name doppelt, die erste Aufgabe gilt',
     'Projekt',
     'Gruppe',
     'Global',
     'atlas.json der Gruppe %s',
     'settings.json',
     '%s: runOn "%s" ist weder manual noch save, gilt als manual',
     '%s: files muss eine Liste von Masken sein, gilt als Vorgabe',
     '%s: files enthält einen Wert, der kein Text ist',
     '%s, %s',
     'nach Speichern von %s',
     'nach Speichern von %s (+%d weitere)',
     'Aufgaben vor dem Build',
     '%s gestartet',
     '%s läuft, der Build startet danach neu',
     'laufen noch',
     'bestanden, Build läuft durch',
     'Projektaufgabe ausführen?',
     'Die Aufgabe „%s“ aus der atlas.json soll %s starten:'#13#10#13#10'Befehl: %s'#13#10'Argumente: %s'#13#10 +
       'Arbeitsordner: %s'#13#10#13#10'Atlas startet sie erst, wenn Sie zustimmen. Ändert sich die Aufgabe, ' +
       'fragt Atlas erneut.',
     'Erlauben',
     'Nicht jetzt',
     'Für dieses Projekt nie',
     'nach dem Speichern',
     'vor dem Build',
     'vor dem Start oder nach dem Ende des Programms (Startprofil)',
     '%s: nicht gestartet, selbst startende Aufgaben sind für dieses Projekt nicht erlaubt',
     'Build abgebrochen: Atlas fragt nach dem Build-Ereignis, ob %s vor dem Build starten darf',
     'Frage beantwortet, %s wird neu gebaut',
     '„%s“ lässt sich nicht sicher an cmd.exe übergeben (", %%, Steuerzeichen; bei „cmd /c“ auch & | < > ^ aus Variablen)'),
    ('Atlas tasks',
     'Choose a task',
     'Show or hide the findings of a task',
     'Check',
     'Build',
     'Test',
     'Other',
     '%s · %s · %s · %s',
     'not run yet',
     'passed %s',
     '%d errors %s',
     'exit code %d %s',
     'did not run %s',
     'running …',
     '%s: findings shown',
     '%s: findings hidden',
     '▶ %s running: %s',
     '%s: exit code %d, %s, %s',
     'no findings',
     '1 finding',
     '%d findings',
     '%s: stopped after %d s (time limit), %s',
     '%s: cancelled, %s',
     '%s: program "%s" not found (searched %s and PATH)',
     '%s: could not start: %s',
     '%d.%d s',
     '%d:%.2d min',
     '  … %d more lines not shown',
     '%s: %d errors, build cancelled',
     '%s: exit code %d, build cancelled',
     '%s: did not run, build cancelled',
     'Atlas tasks run before the build (%s); the build starts afterwards.',
     'Atlas tasks before the build are still running.',
     'Atlas tasks passed, building %s.',
     'Atlas tasks passed; please start the build again (%s).',
     'No project tasks: neither the atlas.json of the project or of the project group nor the global ' +
     'settings.json has a "tasks" section.',
     'No tasks in the group "check".',
     'No task has run yet.',
     '%s is already running.',
     '%s needs a command-line compiler (%s); this edition of RAD Studio has none. Build through the IDE ' +
       '(Project › Build) or turn off diagnostics.editionCheck.',
     'Project tasks (%s): %s',
     '%d tasks cancelled.',
     'No task is running.',
     'Atlas tasks: findings only',
     'Atlas tasks: whole output',
     'project task "%s"',
     'Project tasks are off',
     '%s: unknown matcher "%s", output without findings',
     '%s: severityMap "%s" is neither error, warning nor info',
     '%s: matcher without regex',
     '%s: matcher must be a name or an object',
     '%s: args contains a value that is not text',
     '%s: args must be a list',
     '%s: key "%s" not readable',
     '%s: timeoutSec must be a whole number from 0',
     '%s: unknown group "%s", treated as other',
     '%s: beforeBuild "%s" is neither off, warn nor block',
     '%s: without name',
     '%s: without command',
     'tasks must be a list',
     '%s: not an object',
     '%s: duplicate name, the first task applies',
     'Project',
     'Group',
     'Global',
     'atlas.json of the group %s',
     'settings.json',
     '%s: runOn "%s" is neither manual nor save, treated as manual',
     '%s: files must be a list of masks, the default applies',
     '%s: files contains a value that is not text',
     '%s, %s',
     'after saving %s',
     'after saving %s (+%d more)',
     'Tasks before the build',
     '%s started',
     '%s running, the build restarts afterwards',
     'still running',
     'passed, the build goes ahead',
     'Run project task?',
     'The task "%s" from atlas.json is about to start %s:'#13#10#13#10'Command: %s'#13#10'Arguments: %s'#13#10 +
       'Working folder: %s'#13#10#13#10'Atlas only starts it once you agree. If the task changes, Atlas asks ' +
       'again.',
     'Allow',
     'Not now',
     'Never for this project',
     'after saving',
     'before the build',
     'before the program starts or after it ends (start profile)',
     '%s: not started, tasks that start on their own are not allowed for this project',
     'Build cancelled: after the build event Atlas asks whether %s may start before the build',
     'Question answered, rebuilding %s',
     '"%s" cannot be passed safely to cmd.exe (", %%, control characters; with "cmd /c" also & | < > ^ from variables)'));

{ TAtlasTasksTexts }

class function TAtlasTasksTexts.Text(AId: TAtlasTasksTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTasksTexts.Fmt(AId: TAtlasTasksTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

const
  cMsPerSecond = 1000;
  cMsPerTenth = 100;
  cSecondsPerMinute = 60;
  cIssueTexts: array[TAtlasTaskIssueKind] of TAtlasTasksTextId = (TAtlasTasksTextId.IssueUnknownMatcher,
    TAtlasTasksTextId.IssueSeverityMapValue, TAtlasTasksTextId.IssueMatcherWithoutRegex,
    TAtlasTasksTextId.IssueMatcherType, TAtlasTasksTextId.IssueArgsValue,
    TAtlasTasksTextId.IssueArgsType, TAtlasTasksTextId.IssueKeyUnreadable,
    TAtlasTasksTextId.IssueTimeoutValue, TAtlasTasksTextId.IssueUnknownGroup,
    TAtlasTasksTextId.IssueBeforeBuildValue, TAtlasTasksTextId.IssueMissingName,
    TAtlasTasksTextId.IssueMissingCommand, TAtlasTasksTextId.IssueTasksType,
    TAtlasTasksTextId.IssueTaskType, TAtlasTasksTextId.IssueDuplicateName, TAtlasTasksTextId.IssueRunOnValue,
    TAtlasTasksTextId.IssueFilesType, TAtlasTasksTextId.IssueFilesValue);

{ TAtlasTaskTexts }

class function TAtlasTaskTexts.Duration(AMs: Int64): string;
var
  mSeconds: Int64;
begin
  if AMs < 0 then
  begin
    AMs := 0;
  end;
  mSeconds := AMs div cMsPerSecond;
  if mSeconds < cSecondsPerMinute then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.Seconds,
      [mSeconds, (AMs mod cMsPerSecond) div cMsPerTenth]);
  end
  else
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.Minutes,
      [mSeconds div cSecondsPerMinute, mSeconds mod cSecondsPerMinute]);
  end;
end;

class function TAtlasTaskTexts.GroupName(AGroup: TAtlasTaskGroup): string;
begin
  case AGroup of
    TAtlasTaskGroup.Check:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.GroupCheck);
    TAtlasTaskGroup.Build:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.GroupBuild);
    TAtlasTaskGroup.Test:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.GroupTest);
  else
    Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.GroupOther);
  end;
end;

class function TAtlasTaskTexts.Findings(ACount: Integer): string;
begin
  if ACount <= 0 then
  begin
    Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.FindingsNone);
  end
  else if ACount = 1 then
  begin
    Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.FindingsOne);
  end
  else
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.FindingsMany, [ACount]);
  end;
end;

class function TAtlasTaskTexts.Running(const AName, ACommandLine: string): string;
begin
  Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.HeaderRunning, [AName, ACommandLine]);
end;

class function TAtlasTaskTexts.Header(const ARun: TAtlasTaskRun; ATimeoutSec: Integer): string;
begin
  Result := Outcome(ARun, ATimeoutSec);
  if ARun.Trigger <> '' then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.HeaderTrigger, [Result, ARun.Trigger]);
  end;
end;

class function TAtlasTaskTexts.SaveTrigger(const AFiles: TArray<string>): string;
begin
  Result := '';
  if Length(AFiles) = 1 then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TriggerSaved, [ExtractFileName(AFiles[0])]);
  end
  else if Length(AFiles) > 1 then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TriggerSavedMore,
      [ExtractFileName(AFiles[0]), Length(AFiles) - 1]);
  end;
end;

class function TAtlasTaskTexts.Outcome(const ARun: TAtlasTaskRun; ATimeoutSec: Integer): string;
begin
  case ARun.Outcome of
    TAtlasTaskOutcome.TimedOut:
      Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.HeaderTimedOut, [ARun.Name, ATimeoutSec,
        Findings(ARun.Counts.Total)]);
    TAtlasTaskOutcome.Cancelled:
      Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.HeaderCancelled,
        [ARun.Name, Findings(ARun.Counts.Total)]);
    TAtlasTaskOutcome.ProgramMissing:
      Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.HeaderMissing, [ARun.Name, ARun.Error, ARun.Cwd]);
    TAtlasTaskOutcome.StartFailed:
      Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.HeaderStartFailed, [ARun.Name, ARun.Error]);
  else
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.HeaderFinished, [ARun.Name, ARun.ExitCode,
      Duration(ARun.DurationMs), Findings(ARun.Counts.Total)]);
  end;
end;

class function TAtlasTaskTexts.Blocked(const ARun: TAtlasTaskRun): string;
begin
  if ARun.Counts.Errors > 0 then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateErrors, [ARun.Name, ARun.Counts.Errors]);
  end
  else if ARun.Outcome = TAtlasTaskOutcome.Finished then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateExit, [ARun.Name, ARun.ExitCode]);
  end
  else
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateNotRun, [ARun.Name]);
  end;
end;

class function TAtlasTaskTexts.LastResult(const ALast: TAtlasTaskLastRun; AHas: Boolean): string;
var
  mTime: string;
begin
  if not AHas then
  begin
    Exit(TAtlasTasksTexts.Text(TAtlasTasksTextId.Never));
  end;
  mTime := FormatDateTime('hh:nn', ALast.FinishedAt, FormatSettings);
  if ALast.Outcome <> TAtlasTaskOutcome.Finished then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.NotRun, [mTime]);
  end
  else if ALast.Counts.Errors > 0 then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.Errors, [ALast.Counts.Errors, mTime]);
  end
  else if ALast.ExitCode <> 0 then
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.ExitCode, [ALast.ExitCode, mTime]);
  end
  else
  begin
    Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.Passed, [mTime]);
  end;
end;

class function TAtlasTaskTexts.Description(const ATask: TAtlasTaskDefinition; const ALastText: string): string;
begin
  Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.ItemDescription, [GroupName(ATask.Group), ATask.CommandLine,
    ALastText, OriginName(ATask.Origin)]);
end;

class function TAtlasTaskTexts.OriginName(AOrigin: TAtlasTaskOrigin): string;
begin
  case AOrigin of
    TAtlasTaskOrigin.Group:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.OriginGroup);
    TAtlasTaskOrigin.Global:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.OriginGlobal);
  else
    Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.OriginProject);
  end;
end;

class function TAtlasTaskTexts.ProjectFileLabel(const AProject: string): string;
begin
  Result := ExtractFileName(AProject);
end;

class function TAtlasTaskTexts.GroupFileLabel(const AGroupFile: string): string;
begin
  Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.SourceGroupFile, [ExtractFileName(AGroupFile)]);
end;

class function TAtlasTaskTexts.GlobalFileLabel: string;
begin
  Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.SourceGlobalFile);
end;

class function TAtlasTaskTexts.IssueLine(const AFileLabel: string; const AIssue: TAtlasTaskIssue): string;
begin
  Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.Issue, [AFileLabel, Issue(AIssue)]);
end;

class function TAtlasTaskTexts.Issue(const AIssue: TAtlasTaskIssue): string;
begin
  // Texte ohne Wert bzw. ohne Stelle lassen die überzähligen Argumente weg.
  Result := TAtlasTasksTexts.Fmt(cIssueTexts[AIssue.Kind], [AIssue.Where, AIssue.Value]);
end;

end.
