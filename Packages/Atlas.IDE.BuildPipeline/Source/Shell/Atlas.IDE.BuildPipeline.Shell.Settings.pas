/// <summary>Einstellungen zu Bau, Auslieferung und Release, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.BuildPipeline.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Bau, Auslieferung und Release.</summary>
  TAtlasPipelineShellValues = record
    /// <summary>Ein Build gilt nur ohne Warnungen und Hinweise als erfolgreich (build.zeroHints, #530); Meldungen
    /// in der Basislinie zählen nicht. Bewertung in Atlas.Plugin.Build.Verdict.</summary>
    BuildZeroHints: Boolean;
    /// <summary>Zusammenfassung nach jedem Build in der Atlas-Gruppe des Meldungsfensters (build.summary, #530).
    /// Ein Build, den zeroHints oder warningsAsErrors scheitern lassen, wird auch ohne sie gemeldet.</summary>
    BuildSummary: Boolean;
    /// <summary>Die Zusammenfassung vergleicht den Build mit dem letzten erfolgreichen derselben Konfiguration und
    /// Plattform: neue und weggefallene Meldungen, Dauer, Größe der Ausgabe (build.summary.compare, #2637).
    /// </summary>
    BuildSummaryCompare: Boolean;
    /// <summary>Ab dieser Zunahme der Größe der Ausgabe in Prozent hebt die Zusammenfassung sie hervor
    /// (build.summary.sizePercent, #2637), cCompareMinPercent bis cCompareMaxPercent.</summary>
    BuildSummarySizePercent: Integer;
    /// <summary>Ab dieser Zunahme der Dauer in Prozent hebt die Zusammenfassung sie hervor
    /// (build.summary.durationPercent, #2637).</summary>
    BuildSummaryDurationPercent: Integer;
    /// <summary>Codes von Warnungen und Hinweisen, die als Fehler zählen (build.warningsAsErrors, #530), z. B.
    /// "W1035, H2164"; gespeichert in der Form von TAtlasBuildVerdicts.NormalizeCodes.</summary>
    BuildWarningsAsErrors: string;
    /// <summary>Verhalten bei Verstößen (build.gate, #529): off, warn oder block (bricht den Build ab). Gilt für die
    /// Prüfung vor dem Kompilieren (off = keine Prüfung) und den Release-Wächter (#533, off und warn melden nur).
    /// </summary>
    BuildGate: string;
    /// <summary>Zeitlimit der Prüfung vor dem Kompilieren in ms (build.gateTimeoutMs, #529); danach läuft der
    /// Compile ungeprüft.</summary>
    BuildGateTimeoutMs: Integer;
    /// <summary>Ein blockierter Build (build.gate = block) lässt sich einmal mit Grund übersteuern
    /// (build.gateOverride, #2639): Nach dem Abbruch erscheint der Dialog „Build blockiert“; aus = das Gate verhält
    /// sich wie bisher (stilles Übergehen binnen 10 s).</summary>
    BuildGateOverride: Boolean;
    /// <summary>Fehlende Begleitänderungen (coChange der atlas.json) in der Prüfung vor dem Compile melden
    /// (build.gateCoChange, #3921): verglichen werden die nicht eingecheckten Änderungen; mit Schweregrad Fehler zählen
    /// sie wie jeder Fehler für build.gate.</summary>
    BuildGateCoChange: Boolean;
    /// <summary>SDK der Zielplattform vor dem Bauen prüfen (buildPipeline.sdkCheck, #2659): Für Linux64, macOS,
    /// Android und iOS meldet die Pipeline ein fehlendes oder dem Profil nicht zugeordnetes SDK vor dem Bauen; mit
    /// build.gate = block bricht es den Lauf ab. Aus = kein Schritt.</summary>
    BuildSdkCheck: Boolean;
    /// <summary>Befehl „Auslieferung prüfen“ (buildPipeline.delivery, #2661): fasst Release-Optionen, Version,
    /// Manifest, Symbol, Ressourcen und Bereitstellung des aktiven Projekts mit einer Ampel je Punkt zusammen.
    /// </summary>
    BuildDelivery: Boolean;
    /// <summary>Punkte der Auslieferungsseite (buildPipeline.delivery.checks): Namen release, version, manifest, icon,
    /// resources, deployment durch Komma, "-Name" schaltet einen Punkt ab; leer = alle.</summary>
    BuildDeliveryChecks: string;
    /// <summary>Befehl „Build-Ereignisse anzeigen“ (buildPipeline.buildEvents, #3950): zeigt Pre-Build-, Pre-Link-
    /// und Post-Build-Ereignis der aktiven Konfiguration und Plattform mit Befunden im Meldungsfenster.</summary>
    BuildEventsView: Boolean;
    /// <summary>Geladene Bibliotheken und Pflichtdateien prüfen (buildPipeline.deploymentCheck, #2659): off, warn
    /// oder block. Fehlt eine Datei in der Bereitstellung der Plattform bzw. im Ausgabeordner, meldet die Pipeline
    /// es; nur mit block bricht sie den Lauf ab.</summary>
    BuildDeploymentCheck: string;
    /// <summary>Schlüssel der Versionsinformationen, der für den Build „Branch Commit“ trägt
    /// (build.sourceInfo.versionKey); leer = keiner.</summary>
    BuildSourceInfoVersionKey: string;
    /// <summary>Build-Nummer der Versionsinformationen mit jedem Build um eins erhöhen
    /// (build.sourceInfo.incrementBuild, #532).</summary>
    BuildSourceInfoIncrement: Boolean;
    /// <summary>Konfigurationen, die außer „Release“ als Release gelten (build.releaseConfigs), durch Komma
    /// getrennt.</summary>
    ReleaseConfigs: string;
    /// <summary>Prüfungen des Release-Wächters mit an/aus und Sollwert (build.releaseChecks), Textform wie
    /// TAtlasReleaseChecks.ToText, z. B. "debugDefine,debugInfo=off,-assertions=off,…".</summary>
    ReleaseChecks: string;
    /// <summary>Masken der Units nur zum Entwickeln, die in der uses der .dpr in {$IFDEF DEBUG} stehen sollen
    /// (build.releaseDebugUnits, #2301), durch Komma getrennt.</summary>
    ReleaseDebugUnits: string;
    /// <summary>Woher der Release-Wächter die Version nimmt, die das Programm führt (build.releaseVersionSource,
    /// #2642): "tag" oder Unit.Typ.Konstante; '' = keine Prüfung.</summary>
    ReleaseVersionSource: string;
    /// <summary>Stückliste (SBOM) schreiben (build.sbom, #3617): off oder afterRelease (nach jedem erfolgreichen
    /// Release-Build neben die Exe).</summary>
    ReleaseSbom: string;
  end;

  /// <summary>Zugang zu TAtlasPipelineShellValues.</summary>
  TAtlasPipelineShellSettings = class(TAtlasModuleSettings<TAtlasPipelineShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasPipelineShellValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasPipelineShellValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.Verdict;

{ TAtlasPipelineShellSettings }

class procedure TAtlasPipelineShellSettings.Exchange(
  var AValues: TAtlasPipelineShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BuildZeroHints', AValues.BuildZeroHints);
  AIo.Flag('BuildSummary', AValues.BuildSummary);
  AIo.Flag('BuildSummaryCompare', AValues.BuildSummaryCompare);
  AIo.Number('BuildSummarySizePercent', AValues.BuildSummarySizePercent);
  AIo.Number('BuildSummaryDurationPercent', AValues.BuildSummaryDurationPercent);
  AIo.Text('BuildWarningsAsErrors', AValues.BuildWarningsAsErrors);
  AIo.Text('BuildGate', AValues.BuildGate);
  AIo.Number('BuildGateTimeoutMs', AValues.BuildGateTimeoutMs);
  AIo.Flag('BuildGateOverride', AValues.BuildGateOverride);
  AIo.Flag('BuildGateCoChange', AValues.BuildGateCoChange);
  AIo.Flag('BuildSdkCheck', AValues.BuildSdkCheck);
  AIo.Flag('BuildDelivery', AValues.BuildDelivery);
  AIo.Text('BuildDeliveryChecks', AValues.BuildDeliveryChecks);
  AIo.Flag('BuildEventsView', AValues.BuildEventsView);
  AIo.Text('BuildDeploymentCheck', AValues.BuildDeploymentCheck);
  AIo.Text('BuildSourceInfoVersionKey', AValues.BuildSourceInfoVersionKey);
  AIo.Flag('BuildSourceInfoIncrement', AValues.BuildSourceInfoIncrement);
  AIo.Text('ReleaseConfigs', AValues.ReleaseConfigs);
  AIo.Text('ReleaseChecks', AValues.ReleaseChecks);
  AIo.Text('ReleaseDebugUnits', AValues.ReleaseDebugUnits);
  AIo.Text('ReleaseVersionSource', AValues.ReleaseVersionSource);
  AIo.Text('ReleaseSbom', AValues.ReleaseSbom);
end;

class procedure TAtlasPipelineShellSettings.Normalize(var AValues: TAtlasPipelineShellValues);
begin
  AValues.BuildGate := TAtlasBuildPipelineSettings.cGateNames[TAtlasBuildPipelineSettings.GateOf(AValues.BuildGate)];
  AValues.BuildGateTimeoutMs := EnsureRange(AValues.BuildGateTimeoutMs, TAtlasBuildPipelineSettings.cGateMinTimeoutMs,
    TAtlasBuildPipelineSettings.cGateMaxTimeoutMs);
  AValues.BuildDeploymentCheck :=
    TAtlasBuildPipelineSettings.cGateNames[TAtlasBuildPipelineSettings.GateOf( AValues.BuildDeploymentCheck)];
  AValues.BuildDeliveryChecks := Trim(AValues.BuildDeliveryChecks);
  AValues.BuildSourceInfoVersionKey := Trim(AValues.BuildSourceInfoVersionKey);
  AValues.BuildSummarySizePercent := EnsureRange(AValues.BuildSummarySizePercent,
    TAtlasBuildPipelineSettings.cCompareMinPercent, TAtlasBuildPipelineSettings.cCompareMaxPercent);
  AValues.BuildSummaryDurationPercent := EnsureRange(AValues.BuildSummaryDurationPercent,
    TAtlasBuildPipelineSettings.cCompareMinPercent, TAtlasBuildPipelineSettings.cCompareMaxPercent);
  AValues.BuildWarningsAsErrors := TAtlasBuildVerdicts.NormalizeCodes(AValues.BuildWarningsAsErrors);
  AValues.ReleaseConfigs := TAtlasBuildPipelineSettings.NormalizedConfigurations(AValues.ReleaseConfigs);
  AValues.ReleaseChecks := TAtlasReleaseChecks.Normalized(AValues.ReleaseChecks);
  AValues.ReleaseDebugUnits := TAtlasBuildPipelineSettings.NormalizedDebugUnits(AValues.ReleaseDebugUnits);
  AValues.ReleaseVersionSource := TAtlasBuildPipelineSettings.NormalizedVersionSource(AValues.ReleaseVersionSource);
  AValues.ReleaseSbom := TAtlasBuildPipelineSettings.NormalizedSbom(AValues.ReleaseSbom);
end;

end.
