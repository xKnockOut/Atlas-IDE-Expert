unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

// Texte des Features Pipeline im Modul Build-Pipeline auf Deutsch und Englisch (#1455): Meldungen von Läufer,
// Prüfung vor dem Kompilieren, Release-Wächter und Zusammenfassung. Die Sprache bestimmt Base
// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.

interface

uses
  Atlas.Plugin.Build.GateBranches;

{$SCOPEDENUMS ON}

type
  TAtlasBuildPipelineTextId = (
    ReleaseNoProject, ReleaseNoConfiguration, ReleaseUnreadable, ReleaseClean, ReleaseFindings, ReleaseBlocked,
    ReleaseOverridden, ReleaseBlockReason, ReleaseOn, ReleaseOff, ReleaseIssueDebugDefine, ReleaseIssueDebugInfo,
    ReleaseIssueDebugInfoInExe, ReleaseIssueStackFrames, ReleaseIssueAssertions, ReleaseIssueRangeChecks,
    ReleaseIssueOverflowChecks, ReleaseIssueOptimization, ReleaseIssueDebugDcus, ReleaseIssueRuntimePackages,
    ReleaseIssueRuntimePackagesDebug, ReleaseIssueMemoryLeaks, ReleaseIssueDebugUnit, ReleaseIssueVersionMissing,
    ReleaseIssueVersionUnchanged, ReleaseIssueOutputFolder, GateFindings, GateBlocked, GateOverridden, GateTimedOut,
    GateBlockReason,
    BuildSummaryClean, BuildSummaryCounts, BuildSummaryRejected, BuildSummaryRejectedCodes, BuildSummaryFailed,
    BuildSummaryBaselined, McpRefusedCancelled, McpRefusedShutdown, McpRefusedBusy, McpRefusedForeignBuild,
    McpRefusedDebugging, McpRefusedKind, McpRefusedProjectClosed, McpRefusedConfiguration, McpRefusedPlatform,
    McpBuildException, LevelOrigin, GateBlockedByBranch, ReleaseBlockedByBranch, StepGate, StepGateIdle,
    StepGatePassed, StepGateFindingOne, StepGateFindingMany, StepGateUnits, StepOverridden, StepGateTimedOut,
    StepRelease, StepReleasePassed, StepReleaseFindings, StepCompile, StepCompileFailed, StepOther,
    SummaryStepsHeader, SummaryNotRun, CompareNew, CompareMoreOne, CompareMoreMany, CompareGone, CompareDuration,
    CompareDurationHot, CompareSize, CompareSizeHot, OverrideTitleGate, OverrideTitleRelease, OverrideSourceGate,
    OverrideSourceRelease, OverrideKindsLabel, OverrideReasonLabel, OverrideReasonHint, OverrideBuildOnce,
    OverrideShowFindings, OverrideCancel, OverrideNeedReason, OverrideNote, OverrideLog, OverrideNotStarted,
    GateBlockedShort, GateBlockedShortByBranch, ReleaseBlockedShort, ReleaseBlockedShortByBranch);

  TAtlasBuildPipelineTexts = class
  public
    class function Text(AId: TAtlasBuildPipelineTextId): string; static;
    /// <summary>Zusatz für Kopfzeilen, wenn die Stufe aus der Zuordnung nach Branch kommt (#2634): " (build.gate =
    /// block für Branch main)"; '' ohne Zuordnung.</summary>
    class function Origin(const ALevel: TAtlasGateLevel): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBuildPipelineTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Build.PipelineSettings;

const
  cTexts: array[TAtlasLanguage, TAtlasBuildPipelineTextId] of string = (
    ('Release-Build prüfen: Kein Projekt geöffnet.',
     'Release-Build prüfen: %s hat keine Release-Konfiguration („Release“ oder build.releaseConfigs).',
     'Release-Wächter: Die Optionen von %s sind in der IDE nicht lesbar.',
     'Release-Wächter: %s (%s, %s) ohne Befund.',
     'Release-Wächter: %d Befund(e) in %s (%s, %s):',
     'Release-Wächter: Build abgebrochen (build.gate = block). Ein zweiter Build binnen 10 s läuft trotzdem.',
     'Release-Wächter: bewusst übergangen, der Build läuft trotz der Befunde.',
     '%d Befund(e) des Release-Wächters',
     'an',
     'aus',
     'Symbol DEBUG ist definiert. Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Bedingte Definitionen (%s, %s).',
     'Debug-Informationen sind %s (Soll: %s). Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Compilieren › Debuggen › Debug-Informationen (%s, %s).',
     'Debug-Informationen werden in die Ausgabedatei gelinkt. Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Linken › Debug-Informationen (%s, %s).',
     'Stack-Frames sind %s (Soll: %s). Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Compilieren › Codeerzeugung › Stack-Frames (%s, %s).',
     'Assertions sind %s (Soll: %s). Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Compilieren › Debuggen › Assertion (%s, %s).',
     'Bereichsprüfung ist %s (Soll: %s). Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Compilieren › Laufzeitfehler › Bereichsprüfung (%s, %s).',
     'Überlaufprüfung ist %s (Soll: %s). Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Compilieren › Laufzeitfehler › Überlaufprüfung (%s, %s).',
     'Optimierung ist %s (Soll: %s). Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Compilieren › Codeerzeugung › Optimierung (%s, %s).',
     'Debug-DCUs verwenden ist %s (Soll: %s). Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Compilieren › Debuggen › Debug-DCUs verwenden (%s, %s).',
     'Laufzeit-Packages sind %s (Soll: %s). Ändern: Projekt › Optionen › Packages › Laufzeit-Packages › Mit Laufzeit-Packages linken (%s, %s).',
     'Laufzeit-Packages sind %s, in Debug %s. Ändern: Projekt › Optionen › Packages › Laufzeit-Packages › Mit Laufzeit-Packages linken (%s, %s).',
     'ReportMemoryLeaksOnShutdown := True gilt auch im Release. Ändern: Zuweisung in {$IFDEF DEBUG} … {$ENDIF} setzen.',
     '%s in uses ohne {$IFDEF DEBUG}. Ändern: Eintrag in {$IFDEF DEBUG} … {$ENDIF} setzen.',
     'Keine Versionsinformationen. Ändern: Projekt › Optionen › Anwendung › Versionsinformationen › Versionsinformationen in Projekt aufnehmen (%s, %s).',
     'Version %s wie beim letzten Release-Build. Ändern: Projekt › Optionen › Anwendung › Versionsinformationen › Versionsnummer erhöhen (%s, %s).',
     'Ausgabeordner %s wie in Debug. Ändern: Projekt › Optionen › Erzeugen › Delphi-Compiler › Ausgabeverzeichnis (%s, %s).',
     'Prüfung vor dem Compile: %d Fehler in %s (%d geänderte Unit(s) geprüft):',
     'Prüfung vor dem Compile: Compile abgebrochen (build.gate = block). Ein zweiter Compile ohne Änderung binnen 10 s läuft trotzdem.',
     'Prüfung vor dem Compile: bewusst übergangen, der Compile läuft trotz der Fehler.',
     'Prüfung vor dem Compile: Zeitlimit von %d ms (build.gateTimeoutMs) überschritten, der Compile läuft ungeprüft. Dieser Hinweis erscheint einmal je Sitzung.',
     '%d Fehler der Prüfung vor dem Compile',
     'Build %s erfolgreich: 0 Fehler, 0 Warnungen, 0 Hinweise',
     'Build %s erfolgreich, aber %s',
     'Build %s gilt als gescheitert: %s (build.zeroHints)',
     'Build %s gilt als gescheitert: %s; %s zählt als Fehler (build.warningsAsErrors)',
     'Build %s fehlgeschlagen: %d Fehler',
     ' (%d weitere in der Basislinie)',
     'Ein Teilnehmer hat den Build abgebrochen',
     'Atlas wurde in der IDE beendet',
     'Atlas baut in der IDE schon ein Projekt',
     'In der IDE läuft schon ein Build oder eine Compilerprüfung',
     'In der IDE läuft der Debugger',
     'Nur make, build und check sind möglich',
     'Das Projekt %s ist in der IDE nicht offen',
     'Das Projekt kennt die Konfiguration %s nicht',
     'Die Plattform %s ist im Projekt nicht aktiviert',
     'Build in der IDE fehlgeschlagen: %s',
     ' (build.gate = %s für Branch %s)',
     'Prüfung vor dem Compile: Compile abgebrochen (build.gate = block für Branch %s). Ein zweiter Compile ohne Änderung binnen 10 s läuft trotzdem.',
     'Release-Wächter: Build abgebrochen (build.gate = block für Branch %s). Ein zweiter Build binnen 10 s läuft trotzdem.',
     'Prüfung vor dem Compile',
     'keine geänderten Units',
     '%d Units ohne Befund',
     '1 Fehler in %s',
     '%d Fehler in %s',
     '%d Units',
     'bewusst übergangen',
     'Zeitlimit überschritten',
     'Release-Wächter',
     'ohne Befund',
     '%d Befund(e)',
     'Compile (%s, %s, %s)',
     'Compile (%s, %s, %s): fehlgeschlagen',
     'Anderer Teilnehmer',
     'Ablauf: %d Schritte, %s',
     '%s: nicht gelaufen',
     'neu: %s',
     '… und 1 weitere neue Meldung',
     '… und %d weitere neue Meldungen',
     'weggefallen: %s',
     'Dauer %s (vorher %s)',
     '! Dauer %s (vorher %s, %s)',
     '%s %s (%s)',
     '! %s %s (%s, %s)',
     'Build blockiert · %d Befund(e) vor dem Compile',
     'Build blockiert · %d Befund(e) des Release-Wächters',
     'Prüfung vor dem Compile',
     'Release-Wächter',
     'Befunde',
     'Grund',
     'z. B. Probe für den Absturz beim Speichern',
     'Einmal trotzdem bauen',
     'Befunde zeigen',
     'Abbrechen',
     'Ohne Grund geht es nicht. Er steht im Meldungsfenster und in der Projekt-Zusammenfassung, nicht im Protokoll.',
     'Build %s übersteuert (Grund: %s)',
     'Build blockiert und einmal übersteuert: %s (%s, %d Befund(e))',
     'Build %s übersteuert, ließ sich aber nicht starten: %s',
     'Prüfung vor dem Compile: Compile abgebrochen (build.gate = block).',
     'Prüfung vor dem Compile: Compile abgebrochen (build.gate = block für Branch %s).',
     'Release-Wächter: Build abgebrochen (build.gate = block).',
     'Release-Wächter: Build abgebrochen (build.gate = block für Branch %s).'),
    ('Check release build: No project is open.',
     'Check release build: %s has no release configuration (“Release” or build.releaseConfigs).',
     'Release guard: The options of %s cannot be read in the IDE.',
     'Release guard: %s (%s, %s) has no findings.',
     'Release guard: %d finding(s) in %s (%s, %s):',
     'Release guard: Build cancelled (build.gate = block). A second build within 10 s runs anyway.',
     'Release guard: deliberately overridden, the build runs despite the findings.',
     '%d release guard finding(s)',
     'on',
     'off',
     'Symbol DEBUG is defined. Change: Project › Options › Building › Delphi Compiler › Conditional defines (%s, %s).',
     'Debug information is %s (expected: %s). Change: Project › Options › Building › Delphi Compiler › Compiling › Debugging › Debug information (%s, %s).',
     'Debug information is linked into the output file. Change: Project › Options › Building › Delphi Compiler › Linking › Debug information (%s, %s).',
     'Stack frames are %s (expected: %s). Change: Project › Options › Building › Delphi Compiler › Compiling › Code generation › Stack frames (%s, %s).',
     'Assertions are %s (expected: %s). Change: Project › Options › Building › Delphi Compiler › Compiling › Debugging › Assertions (%s, %s).',
     'Range checking is %s (expected: %s). Change: Project › Options › Building › Delphi Compiler › Compiling › Runtime errors › Range checking (%s, %s).',
     'Overflow checking is %s (expected: %s). Change: Project › Options › Building › Delphi Compiler › Compiling › Runtime errors › Overflow checking (%s, %s).',
     'Optimization is %s (expected: %s). Change: Project › Options › Building › Delphi Compiler › Compiling › Code generation › Optimization (%s, %s).',
     'Use debug DCUs is %s (expected: %s). Change: Project › Options › Building › Delphi Compiler › Compiling › Debugging › Use debug DCUs (%s, %s).',
     'Runtime packages are %s (expected: %s). Change: Project › Options › Packages › Runtime Packages › Link with runtime packages (%s, %s).',
     'Runtime packages are %s, in Debug %s. Change: Project › Options › Packages › Runtime Packages › Link with runtime packages (%s, %s).',
     'ReportMemoryLeaksOnShutdown := True also applies in release. Change: put the assignment inside {$IFDEF DEBUG} … {$ENDIF}.',
     '%s in uses without {$IFDEF DEBUG}. Change: put the entry inside {$IFDEF DEBUG} … {$ENDIF}.',
     'No version information. Change: Project › Options › Application › Version Info › Include version information in project (%s, %s).',
     'Version %s as in the last release build. Change: Project › Options › Application › Version Info › increase the version number (%s, %s).',
     'Output folder %s as in Debug. Change: Project › Options › Building › Delphi Compiler › Output directory (%s, %s).',
     'Check before compiling: %d error(s) in %s (%d changed unit(s) checked):',
     'Check before compiling: compile cancelled (build.gate = block). A second compile without changes within 10 s runs anyway.',
     'Check before compiling: deliberately overridden, the compile runs despite the errors.',
     'Check before compiling: time limit of %d ms (build.gateTimeoutMs) exceeded, the compile runs unchecked. This notice appears once per session.',
     '%d error(s) of the check before compiling',
     'Build %s succeeded: 0 errors, 0 warnings, 0 hints',
     'Build %s succeeded, but %s',
     'Build %s counts as failed: %s (build.zeroHints)',
     'Build %s counts as failed: %s; %s counts as an error (build.warningsAsErrors)',
     'Build %s failed: %d error(s)',
     ' (%d more in the baseline)',
     'A participant cancelled the build',
     'Atlas was shut down in the IDE',
     'Atlas is already building a project in the IDE',
     'A build or compiler check is already running in the IDE',
     'The debugger is running in the IDE',
     'Only make, build and check are possible',
     'The project %s is not open in the IDE',
     'The project has no configuration %s',
     'The platform %s is not enabled in the project',
     'Build in the IDE failed: %s',
     ' (build.gate = %s for branch %s)',
     'Check before compiling: compile cancelled (build.gate = block for branch %s). A second compile without changes within 10 s runs anyway.',
     'Release guard: Build cancelled (build.gate = block for branch %s). A second build within 10 s runs anyway.',
     'Check before compile',
     'no changed units',
     '%d unit(s) without findings',
     '1 error in %s',
     '%d errors in %s',
     '%d units',
     'deliberately overridden',
     'time limit exceeded',
     'Release guard',
     'no findings',
     '%d finding(s)',
     'Compile (%s, %s, %s)',
     'Compile (%s, %s, %s): failed',
     'Another participant',
     'Run: %d steps, %s',
     '%s: not run',
     'new: %s',
     '… and 1 more new message',
     '… and %d more new messages',
     'gone: %s',
     'Duration %s (before %s)',
     '! Duration %s (before %s, %s)',
     '%s %s (%s)',
     '! %s %s (%s, %s)',
     'Build blocked · %d finding(s) before the compile',
     'Build blocked · %d finding(s) of the release guard',
     'Check before compile',
     'Release guard',
     'Findings',
     'Reason',
     'e.g. test for the crash on save',
     'Build once anyway',
     'Show findings',
     'Cancel',
     'A reason is required. It goes to the messages window and the project summary, not to the log.',
     'Build %s overridden (reason: %s)',
     'Build blocked and overridden once: %s (%s, %d finding(s))',
     'Build %s overridden, but could not be started: %s',
     'Check before compiling: compile cancelled (build.gate = block).',
     'Check before compiling: compile cancelled (build.gate = block for branch %s).',
     'Release guard: Build cancelled (build.gate = block).',
     'Release guard: Build cancelled (build.gate = block for branch %s).'));

{ TAtlasBuildPipelineTexts }

class function TAtlasBuildPipelineTexts.Text(AId: TAtlasBuildPipelineTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBuildPipelineTexts.Origin(const ALevel: TAtlasGateLevel): string;
begin
  Result := '';
  if ALevel.ByBranch then
  begin
    Result := Fmt(TAtlasBuildPipelineTextId.LevelOrigin, [TAtlasBuildPipelineSettings.cGateNames[ALevel.Gate],
      ALevel.Branch]);
  end;
end;

class function TAtlasBuildPipelineTexts.Fmt(AId: TAtlasBuildPipelineTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
