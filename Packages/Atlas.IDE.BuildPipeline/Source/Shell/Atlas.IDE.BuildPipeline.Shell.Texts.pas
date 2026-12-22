/// <summary>Texte der Shell des Moduls Build-Pipeline auf Deutsch und Englisch (Optionsseite und
/// Befehlsnamen).</summary>
/// <remarks>
/// Texte der Shell des Moduls Build-Pipeline auf Deutsch und Englisch (#1455): Optionsseite und Befehlsnamen. Die
/// Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasBuildPipelineShellTextId = (
    ReleaseCheckCommand, SettingsBuildZeroHints, SettingsReleaseGuard, SettingsBuildGate, SettingsBuildGateOff,
    SettingsBuildGateWarn, SettingsBuildGateBlock, SettingsReleaseConfigs, SettingsReleaseChecksTitle,
    SettingsReleaseCheckDebugDefine, SettingsReleaseCheckDebugInfo, SettingsReleaseCheckStackFrames,
    SettingsReleaseCheckAssertions, SettingsReleaseCheckRangeChecks, SettingsReleaseCheckOverflowChecks,
    SettingsReleaseCheckOptimization, SettingsReleaseCheckDebugDcus, SettingsReleaseCheckRuntimePackages,
    SettingsReleaseCheckMemoryLeaks, SettingsReleaseCheckDebugUnits, SettingsReleaseCheckVersionInfo,
    SettingsReleaseCheckOutputFolder, SettingsReleaseNotChecked, SettingsReleaseExpectOff, SettingsReleaseExpectOn,
    SettingsReleaseExpectAsDebug, SettingsReleaseDebugUnits, SettingsBuildGateTimeout,
    SettingsBuildSummary, SettingsBuildWarningsAsErrors, SettingsBuildGateByBranch, SettingsBuildSummaryCompare,
    SettingsBuildSummarySizePercent, SettingsBuildSummaryDurationPercent, SettingsBuildGateOverride, GateStatus,
    GateStatusHint, SettingsReleaseCheckVersionMatches, SettingsReleaseCheckDpiAware, SettingsReleaseCheckMapFile,
    SettingsReleaseExpectMapPublics, SettingsReleaseExpectMapDetailed, SettingsReleaseVersionSource,
    SettingsBuildSdkCheck, SettingsBuildDeploymentCheck, SettingsDeploymentOff,
    SettingsBuildSourceInfo, SettingsBuildSourceInfoFile, SettingsBuildSourceInfoKey, SettingsBuildSourceInfoIncrement,
    CommandSourceInfo, SourceInfoCreated, SourceInfoFailed, SourceInfoNoProject, SettingsBuildDelivery,
    SettingsBuildDeliveryChecks, CommandDelivery, SettingsReleaseCheckSbom, SettingsReleaseSbom,
    SettingsReleaseSbomAfter, SettingsReleaseSbomFormat, SettingsReleaseCheckBuildEvents,
    SettingsBuildEventsView, CommandBuildEvents, SettingsBuildGateCoChange);

  TAtlasBuildPipelineShellTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche (bei jedem Aufruf neu gelesen).</summary>
    class function Text(AId: TAtlasBuildPipelineShellTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBuildPipelineShellTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBuildPipelineShellTextId] of string = (
    ('Release-Build prüfen',
     'Build nur ohne Warnungen und Hinweise als erfolgreich werten (build.zeroHints)',
     'Release-Build-Wächter: vor make und build in einer Release-Konfiguration die Projektoptionen prüfen (build.releaseGuard)',
     'Prüfung vor dem Compile und Release-Wächter (build.gate)',
     'keine Prüfung vor dem Compile, Release-Wächter meldet nur (off)',
     'melden (warn)',
     'Build abbrechen (block)',
     'Release-Konfigurationen, durch Komma getrennt; „Release“ gilt immer (build.releaseConfigs)',
     'Prüfungen (build.releaseChecks)',
     'Symbol DEBUG definiert',
     'Debug-Informationen',
     'Stack-Frames',
     'Assertions',
     'Bereichsprüfung',
     'Überlaufprüfung',
     'Optimierung',
     'Debug-DCUs verwenden',
     'Mit Laufzeit-Packages linken',
     'ReportMemoryLeaksOnShutdown := True ohne {$IFDEF DEBUG}',
     'Units nur zum Entwickeln (z. B. TestInsight) in der uses der .dpr ohne {$IFDEF DEBUG}',
     'Versionsinformationen fehlen oder unverändert seit dem letzten Release-Build',
     'Ausgabeordner gleich dem der Konfiguration Debug',
     'nicht prüfen',
     'prüfen, Soll: aus',
     'prüfen, Soll: an',
     'prüfen, Soll: wie Debug',
     'Units nur zum Entwickeln, durch Komma getrennt, * ersetzt beliebig viele Zeichen (build.releaseDebugUnits)',
     'Zeitlimit der Prüfung vor dem Compile in ms (build.gateTimeoutMs)',
     'Zusammenfassung nach jedem Build (build.summary)',
     'Codes, die als Fehler zählen (build.warningsAsErrors, z. B. W1035, H2164)',
     'Stufe je Branch: „Muster=Stufe“ durch Semikolon, z. B. main=block; release/*=block; claude/*=off; die erste passende Zeile gilt, sonst build.gate (build.gateByBranch)',
     'Mit dem letzten Build vergleichen: neue und weggefallene Meldungen, Dauer und Größe (build.summary.compare)',
     'Größe der Ausgabe hervorheben ab einer Zunahme von … Prozent (build.summary.sizePercent)',
     'Dauer hervorheben ab einer Zunahme von … Prozent (build.summary.durationPercent)',
     'Blockierten Build einmal mit Grund übersteuern anbieten: Dialog nach dem Abbruch (build.gateOverride)',
     'Gate: %s (%s)',
     'Prüfung vor dem Compile: build.gate = %s für Branch %s (build.gateByBranch). Klick öffnet die Einstellung.',
     'Version der Projektoptionen gleich der Version der Quelle (Konstante oder Tag, build.releaseVersionSource)',
     'Manifest erklärt die Anwendung nicht als DPI-bewusst (PerMonitorV2)',
     'Map-Datei fehlt oder ist zu grob (Absturzberichte ohne Namen)',
     'prüfen: Publics genügen',
     'prüfen: detailliert',
     'Quelle der Programmversion: Konstante Unit.Typ.Name oder tag, leer = nicht prüfen (build.releaseVersionSource)',
     'SDK der Zielplattform vor dem Bauen prüfen (buildPipeline.sdkCheck)',
     'Geladene Bibliotheken und Pflichtdateien vor bzw. nach dem Bauen prüfen (buildPipeline.deploymentCheck)',
     'nicht prüfen (off)',
     'Vor dem Build Quelltextstand (Commit, Branch, Datum) in eine Include-Datei schreiben (build.sourceInfo)',
     'Name der Include-Datei, relativ zur .dproj; leer = <Projekt>.BuildInfo.inc (build.sourceInfo.file)',
     'Schlüssel der Versionsinformationen für „Branch Commit“, z. B. Comments; leer = keiner (build.sourceInfo.versionKey)',
     'Build-Nummer der Versionsinformationen bei jedem Build erhöhen (build.sourceInfo.incrementBuild)',
     'BuildInfo.inc anlegen',
     '%s angelegt. Einbinden mit {$I %s} in einem const-Abschnitt oder auf Unit-Ebene.',
     'BuildInfo.inc konnte nicht angelegt werden: %s',
     'Kein Projekt geöffnet.',
     'Befehl „Auslieferung prüfen“ anbieten (buildPipeline.delivery)',
     'Punkte der Auslieferungsseite: release, version, manifest, icon, resources, deployment; „-Name“ schaltet ab, leer = alle (buildPipeline.delivery.checks)',
     'Auslieferung prüfen',
     'Stückliste (SBOM): Bibliotheken ohne Version oder Lizenz und nicht erlaubte Lizenzen melden',
     'Stückliste (SBOM) schreiben (build.sbom)',
     'nach jedem erfolgreichen Release-Build',
     'Format der Stückliste (build.sbomFormat)',
     'Build-Ereignisse: absolute Pfade, ungeprüfte Dateibefehle, nur in Release oder nur in Debug',
     'Befehl „Build-Ereignisse anzeigen“ anbieten (buildPipeline.buildEvents)',
     'Build-Ereignisse anzeigen',
     'Vor dem Compile fehlende Begleitänderungen (coChange) melden (build.gateCoChange)'),
    ('Check release build',
     'Count a build as successful only without warnings and hints (build.zeroHints)',
     'Release build guard: check the project options before make and build in a release configuration (build.releaseGuard)',
     'Check before compiling and release guard (build.gate)',
     'no check before compiling, release guard only reports (off)',
     'report (warn)',
     'cancel the build (block)',
     'Release configurations, separated by commas; “Release” always counts (build.releaseConfigs)',
     'Checks (build.releaseChecks)',
     'Symbol DEBUG defined',
     'Debug information',
     'Stack frames',
     'Assertions',
     'Range checking',
     'Overflow checking',
     'Optimization',
     'Use debug DCUs',
     'Link with runtime packages',
     'ReportMemoryLeaksOnShutdown := True without {$IFDEF DEBUG}',
     'Units for development only (e.g. TestInsight) in the uses of the .dpr without {$IFDEF DEBUG}',
     'Version information missing or unchanged since the last release build',
     'Output folder same as in the Debug configuration',
     'do not check',
     'check, expected: off',
     'check, expected: on',
     'check, expected: as in Debug',
     'Units for development only, separated by commas, * stands for any number of characters (build.releaseDebugUnits)',
     'Time limit of the check before compiling in ms (build.gateTimeoutMs)',
     'Summary after every build (build.summary)',
     'Codes that count as errors (build.warningsAsErrors, e.g. W1035, H2164)',
     'Level per branch: “pattern=level” separated by semicolons, e.g. main=block; release/*=block; claude/*=off; the first matching line applies, otherwise build.gate (build.gateByBranch)',
     'Compare with the last build: new and gone messages, duration and size (build.summary.compare)',
     'Highlight the size of the output from an increase of … percent (build.summary.sizePercent)',
     'Highlight the duration from an increase of … percent (build.summary.durationPercent)',
     'Offer to override a blocked build once, with a reason: dialog after the cancel (build.gateOverride)',
     'Gate: %s (%s)',
     'Check before compiling: build.gate = %s for branch %s (build.gateByBranch). Click opens the setting.',
     'Version of the project options equal to the version of the source (constant or tag, build.releaseVersionSource)',
     'Manifest does not declare the application as DPI aware (PerMonitorV2)',
     'Map file missing or too coarse (crash reports without names)',
     'check: publics are enough',
     'check: detailed',
     'Source of the program version: constant Unit.Type.Name or tag, empty = do not check (build.releaseVersionSource)',
     'Check the SDK of the target platform before building (buildPipeline.sdkCheck)',
     'Check loaded libraries and required files before or after building (buildPipeline.deploymentCheck)',
     'do not check (off)',
     'Write the source state (commit, branch, date) to an include file before building (build.sourceInfo)',
     'Name of the include file, relative to the .dproj; empty = <project>.BuildInfo.inc (build.sourceInfo.file)',
     'Key of the version information that carries "branch commit", for example Comments; empty = none (build.sourceInfo.versionKey)',
     'Raise the build number of the version information with every build (build.sourceInfo.incrementBuild)',
     'Create BuildInfo.inc',
     '%s created. Include it with {$I %s} in a const section or at unit level.',
     'BuildInfo.inc could not be created: %s',
     'No project open.',
     'Offer the “Check delivery” command (buildPipeline.delivery)',
     'Points of the delivery page: release, version, manifest, icon, resources, deployment; “-name” switches one off, empty = all (buildPipeline.delivery.checks)',
     'Check delivery',
     'Bill of materials (SBOM): report libraries without version or license and licenses that are not allowed',
     'Write the bill of materials (SBOM) (build.sbom)',
     'after every successful Release build',
     'Format of the bill of materials (build.sbomFormat)',
     'Build events: absolute paths, unchecked file commands, only in Release or only in Debug',
     'Offer the “Show build events” command (buildPipeline.buildEvents)',
     'Show build events',
     'Report missing accompanying changes (coChange) before the compile (build.gateCoChange)'));

{ TAtlasBuildPipelineShellTexts }

class function TAtlasBuildPipelineShellTexts.Text(AId: TAtlasBuildPipelineShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBuildPipelineShellTexts.Fmt(AId: TAtlasBuildPipelineShellTextId;
  const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;


end.
