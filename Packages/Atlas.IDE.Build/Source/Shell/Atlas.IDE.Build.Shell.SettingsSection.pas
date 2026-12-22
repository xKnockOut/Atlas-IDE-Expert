/// <summary>Abschnitt „Compiler“ des Moduls Build-Werkzeuge im Optionsdialog.</summary>
/// <remarks>
/// Abschnitt „Compiler“ des Moduls Build-Werkzeuge im Optionsdialog (#1456):
/// Modulschalter, wirksame Compiler-Schalter (#558), Startprofile (#575),
/// laufendes Programm vor dem Build beenden (#551), Bauen beim Öffnen (build.onOpen, #1293) und Projektaufgaben aus
/// atlas.json (#900). „Bauen beim Öffnen“ fasst build.onOpen und build.onOpenKind in einer Auswahl zusammen; der
/// Abschnitt liest und schreibt sie selbst.</remarks>
unit Atlas.IDE.Build.Shell.SettingsSection;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasBuildSettingsSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.buildTools';
    cAreaId = 'Compiler';
  private
    FOpenBuild: TAtlasChoiceBox;
    FOpenBuildExclude: TEdit;
    /// <summary>Baut die Einstellungen zu „Bauen beim Öffnen“.</summary>
    procedure BuildOpenBuild;
    /// <summary>Baut die Einstellungen der Projektaufgaben.</summary>
    procedure BuildTasks;
    /// <summary>Baut die Einstellungen zu gemerkten Ständen und langsamen Builds.</summary>
    procedure BuildSnapshots;
    /// <summary>Baut die Einstellungen des Bau-Zwillings (#2303).</summary>
    procedure BuildTwin;
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Zum Testen: nicht bauen, prüfen, Make, Build.</summary>
    property OpenBuildChoice: TAtlasChoiceBox read FOpenBuild;
    /// <summary>Eingabefeld der Projekte, die beim Öffnen nicht gebaut werden.</summary>
    property OpenBuildExcludeEdit: TEdit read FOpenBuildExclude;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.OpenBuildSettings,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Build.VersionInfo.Hosting.Texts,
  Atlas.IDE.Build.Shell.Texts;

const
  cOnOpenKey = 'build.onOpen';
  cOnOpenKindKey = 'build.onOpenKind';
  cOnOpenExcludeKey = 'build.onOpenExclude';
  /// <summary>Zielplattformen für Bauen beim Öffnen (#1293), Namen wie in der IDE; Eintrag 0 = wie im Projekt.
  /// </summary>
  cPlatforms: array[0..7] of string = ('', 'Win32', 'Win64', 'Win64x', 'Linux64', 'OSXARM64', 'Android64',
    'iOSDevice64');

{ TAtlasBuildSettingsSection }

procedure TAtlasBuildSettingsSection.BuildRows;
begin
  ModuleSwitch('buildTools.enabled');
  // Wirksame Compiler-Schalter an der Cursorposition (#558).
  Switch('build.compilerSwitches', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildCompilerSwitches));
  Switch('build.showSwitchesInStatusBar', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildSwitchesInStatusBar));
  // Laufzeitdateien nach dem Release-Build melden (#573).
  Switch('build.runtimeFilesAfterRelease', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsRuntimeFilesAfterRelease));
  // Größe der exe nach dem Build melden (#559).
  Switch('build.analyzeExeSize', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsAnalyzeExeSize));
  // Installierte Design-Packages vor dem Bauen entladen, danach neu laden (#534).
  Switch('build.reloadPackages', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsReloadPackages));
  // Folgefehler im Fenster „Compilermeldungen“ abschwächen (#560).
  Switch('build.dimFollowUpErrors', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildDimFollowUpErrors));
  // Error Insight nach dem Bauen mit dem Compiler vergleichen (#567).
  Switch('build.errorInsightCheck', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildErrorInsightCheck));
  // Compilermeldungen ohne passende Atlas-Regel nach jedem Bau sammeln (#3933).
  Switch('build.ruleGaps', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildRuleGaps));
  // Marken an den Editor-Reitern (#563); Reihenfolge wie cBuildTabMarkerNames.
  Choice('build.tabMarkers', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildTabMarkers),
    [TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildTabMarkersAll),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildTabMarkersCompiler),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildTabMarkersOff)],
    [cBuildTabMarkerNames[0], cBuildTabMarkerNames[1], cBuildTabMarkerNames[2]]);
  // Hilfe bei internen Compilerfehlern (#566).
  Switch('build.internalErrorHelp', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildInternalErrorHelp));
  // Kosten einer Änderung im interface (#2636).
  Switch('build.interfaceChangeCost', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildInterfaceChangeCost));
  // Suchfenster für Projektoptionen (#792).
  Switch('dialogs.projectOptionsSearch', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsProjectOptionsSearch));
  // Pfad-Editor für Such- und Bibliothekspfade (#781).
  Switch('dialogs.pathEditor', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsPathEditor));
  // Suchpfad-Doktor (#2624).
  Switch('build.searchPathDoctor', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsSearchPathDoctor));
  // Bedingte Symbole (#572).
  Switch('build.conditionalSymbols', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsConditionalSymbols));
  // Veraltete Versionszweige (#574).
  Switch('build.obsoleteBranches', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsObsoleteBranches));
  // Startprofile (#575).
  Switch('startProfiles.enabled', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsStartProfiles));
  Switch('startProfiles.statusField', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsStartProfilesStatusField));
  // Laufendes Programm vor dem Build beenden (#551); Reihenfolge wie cStopRunningProgramNames.
  Choice('build.stopRunningProgram', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsStopRunningProgram),
    [TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsStopRunningProgramAsk),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsStopRunningProgramAlways),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsStopRunningProgramNever)],
    [cStopRunningProgramNames[0], cStopRunningProgramNames[1], cStopRunningProgramNames[2]]);
  // Sauber neu bauen, wenn der Make nicht reicht (#569); Reihenfolge wie cAutoRebuildNames.
  Choice('build.autoRebuild', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsAutoRebuild),
    [TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsAutoRebuildAsk),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsAutoRebuildAlways),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsAutoRebuildNever)],
    [cAutoRebuildNames[0], cAutoRebuildNames[1], cAutoRebuildNames[2]]);
  // Kompilierreihenfolge der Projektgruppe (#557).
  Switch('build.checkGroupOrder', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsCheckGroupOrder));
  // Ausgabeordner der Projektgruppe (#562).
  Switch('build.checkOutputDirs', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsCheckOutputDirs));
  // Veraltete und fremde .dcu nach F2051, F2063 und F2084 (#552).
  Switch('build.checkDcus', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsCheckDcus));
  // Alle Kombinationen bauen (#553).
  Line('build.matrix', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildMatrix));
  BuildTwin;
  // Versionsinfo aller Konfigurationen (#790); Reihenfolge wie cVersionAutoIncrementNames.
  Switch('dialogs.versionInfo', TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.SettingsWindow));
  Choice('dialogs.versionInfo.autoIncrement',
    TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.SettingsAutoIncrement),
    [TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.AutoOff),
    TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.AutoRelease),
    TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.AutoAlways)],
    [cVersionAutoIncrementNames[0], cVersionAutoIncrementNames[1], cVersionAutoIncrementNames[2]]);
  // Fenster „Atlas Components“ (#3618).
  Switch('build.componentsWindow', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsBuildComponentsWindow));
  // CSV-Export des Fensters (#3886).
  Line('build.componentsCsvSeparator', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsComponentsCsvSeparator));
  BuildOpenBuild;
  BuildTasks;
  BuildSnapshots;
end;

function TAtlasBuildSettingsSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasBuildSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasBuildSettingsSection.Load(const AValues: IAtlasSettingsValues);
var
  mIndex: Integer;
  mKind: string;
begin
  if Closed then
  begin
    Exit;
  end;
  FOpenBuild.Choice := 0;
  if AValues.ReadBoolean(cOnOpenKey) then
  begin
    mKind := TAtlasOpenBuildSettings.KindName(TAtlasOpenBuildSettings.KindOf(AValues.ReadString(cOnOpenKindKey)));
    for mIndex := Low(TAtlasOpenBuildSettings.cKindNames) to High(TAtlasOpenBuildSettings.cKindNames) do
    begin
      if SameText(TAtlasOpenBuildSettings.cKindNames[mIndex], mKind) then
      begin
        FOpenBuild.Choice := mIndex + 1;
      end;
    end;
  end;
  FOpenBuildExclude.Text := TAtlasOpenBuildSettings.NormalizedExclude(AValues.ReadString(cOnOpenExcludeKey));
end;

procedure TAtlasBuildSettingsSection.Save(const AValues: IAtlasSettingsValues);
begin
  if Closed then
  begin
    Exit;
  end;
  // „nicht bauen“ behält die Art für das nächste Einschalten (Schnellschalter).
  AValues.WriteBoolean(cOnOpenKey, FOpenBuild.Choice > 0);
  if (FOpenBuild.Choice > 0) and (FOpenBuild.Choice - 1 <= High(TAtlasOpenBuildSettings.cKindNames)) then
  begin
    AValues.WriteString(cOnOpenKindKey, TAtlasOpenBuildSettings.cKindNames[FOpenBuild.Choice - 1]);
  end;
  AValues.WriteString(cOnOpenExcludeKey,
    TAtlasOpenBuildSettings.NormalizedExclude(AValues.ReadString(cOnOpenExcludeKey)));
end;

procedure TAtlasBuildSettingsSection.Close;
begin
  // Die Elemente gehören der Seite: nur die Verweise lösen.
  FOpenBuild := nil;
  FOpenBuildExclude := nil;
  inherited Close;
end;

procedure TAtlasBuildSettingsSection.BuildOpenBuild;
var
  mScope: TAtlasOpenBuildScope;
  mScopes, mPlatforms: TArray<string>;
  mPlatform: string;
begin
  Title(TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildTitle));
  // Reihenfolge: nicht bauen, dann wie TAtlasOpenBuildSettings.cKindNames (check, make, build).
  FOpenBuild := OwnChoice(TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuild),
    [TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildNone),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildCheck),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildMake),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildBuild)], [cOnOpenKey, cOnOpenKindKey]);
  mScopes := nil;
  for mScope := Low(TAtlasOpenBuildScope) to High(TAtlasOpenBuildScope) do
  begin
    mScopes := mScopes + [TAtlasOpenBuildSettings.cScopeNames[mScope]];
  end;
  Choice('build.onOpenScope', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildScope),
    [TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildScopeAll),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildScopeActive)], mScopes);
  Number('build.onOpenDelayMs', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildDelay));
  FOpenBuildExclude := Line(cOnOpenExcludeKey, TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildExclude));
  Line('build.onOpenConfig', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildConfig));
  // Auswahl statt Freitext (#1293): Tippfehler griffen still nicht; der leere Eintrag heißt wie im Projekt.
  mPlatforms := nil;
  for mPlatform in cPlatforms do
  begin
    mPlatforms := mPlatforms + [mPlatform];
  end;
  Choice('build.onOpenPlatform', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsOpenBuildPlatform), mPlatforms,
    mPlatforms);
end;

procedure TAtlasBuildSettingsSection.BuildTwin;
begin
  Switch('build.twin.enabled', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinEnabled));
  // Reihenfolge wie cBuildTwinWayNames.
  Choice('build.twin.way', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinWay),
    [TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinWayAuto),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinWayCompiler),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinWayIde)],
    [cBuildTwinWayNames[0], cBuildTwinWayNames[1], cBuildTwinWayNames[2]]);
  Line('build.twin.script', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinScript));
  Line('build.twin.targets', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinTargets));
  // Reihenfolge wie cBuildTwinTriggerNames.
  Choice('build.twin.trigger', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinTrigger),
    [TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinTriggerManual),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinTriggerCommit),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinTriggerIdle)],
    [cBuildTwinTriggerNames[0], cBuildTwinTriggerNames[1], cBuildTwinTriggerNames[2]]);
  Switch('build.twin.snapshot', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinSnapshot));
  Line('build.twin.tests', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTwinTests));
end;

procedure TAtlasBuildSettingsSection.BuildSnapshots;
begin
  // Schnappschüsse für „Was hat den Build kaputt gemacht?“ (#555).
  Number('build.snapshots', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsSnapshots));
  // Hinweis auf langsame Builds (#570).
  Number('build.slowBuildPercent', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsSlowBuild));
end;

procedure TAtlasBuildSettingsSection.BuildTasks;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  // Projektaufgaben aus atlas.json (#900); Reihenfolge der Auswahl wie TasksBeforeBuildNames: off, warn, block.
  Title(TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksTitle));
  Switch('taskRunner.enabled', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksEnabled));
  Switch('taskRunner.problemsFromOutput', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksProblemsFromOutput));
  mNames := nil;
  for mIndex := Low(cTasksBeforeBuildNames) to High(cTasksBeforeBuildNames) do
  begin
    mNames := mNames + [cTasksBeforeBuildNames[mIndex]];
  end;
  Choice('taskRunner.beforeBuild', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksBeforeBuild),
    [TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksBeforeBuildOff),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksBeforeBuildWarn),
    TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksBeforeBuildBlock)], mNames);
  Switch('taskRunner.saveBeforeRun', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksSaveBeforeRun));
  Switch('taskRunner.runChecksParallel', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksRunChecksParallel));
  Switch('taskRunner.onlyFindings', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksOnlyFindings));
  Switch('taskRunner.suggestSetup', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksSuggestSetup));
  Switch('taskRunner.runOnSave', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksRunOnSave));
  Switch('taskRunner.startProfiles', TAtlasBuildTexts.Text(TAtlasBuildTextId.SettingsTasksStartProfiles));
end;

end.
