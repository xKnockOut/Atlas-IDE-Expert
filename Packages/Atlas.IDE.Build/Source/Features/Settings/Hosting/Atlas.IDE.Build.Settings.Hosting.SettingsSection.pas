/// <summary>Abschnitt „Compiler“ des Moduls Build-Werkzeuge im Optionsdialog (#1456).</summary>
/// <remarks>
/// Modulschalter und die Einstellungen aller Teile des Moduls; ein neuer Teil mit Einstellung bekommt hier seine Zeile.
/// Zeilen mit einem Schlüssel liest und schreibt die Basisklasse. „Bauen beim Öffnen“ (#1293) fasst build.onOpen und
/// build.onOpenKind in einer Auswahl zusammen; diese beiden und die Ausnahmen dazu behandelt der Abschnitt selbst.
/// </remarks>
unit Atlas.IDE.Build.Settings.Hosting.SettingsSection;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Options.Section;

type
  TAtlasBuildSettingsSection = class(TAtlasOptionsSection)
  public const
    cAreaId = 'Compiler';
  private
    FOpenBuild: TAtlasChoiceBox;
    FOpenBuildExclude: TEdit;
    /// <summary>Baut die Einstellungen zu Startprofilen, laufendem Programm und sauberem Neubau.</summary>
    procedure BuildRunning;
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
  Atlas.IDE.Build.Framework.OpenBuild.Options,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Build.Settings.Hosting.Texts;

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
  Switch('build.compilerSwitches',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildCompilerSwitches));
  Switch('build.showSwitchesInStatusBar',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildSwitchesInStatusBar));
  // Laufzeitdateien nach dem Release-Build melden (#573).
  Switch('build.runtimeFilesAfterRelease',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsRuntimeFilesAfterRelease));
  // Größe der exe nach dem Build melden (#559).
  Switch('build.analyzeExeSize', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsAnalyzeExeSize));
  // Installierte Design-Packages vor dem Bauen entladen, danach neu laden (#534).
  Switch('build.reloadPackages', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsReloadPackages));
  // Folgefehler im Fenster „Compilermeldungen“ abschwächen (#560).
  Switch('build.dimFollowUpErrors',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildDimFollowUpErrors));
  // Error Insight nach dem Bauen mit dem Compiler vergleichen (#567).
  Switch('build.errorInsightCheck',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildErrorInsightCheck));
  // Compilermeldungen ohne passende Atlas-Regel nach jedem Bau sammeln (#3933).
  Switch('build.ruleGaps', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildRuleGaps));
  // Marken an den Editor-Reitern (#563); Reihenfolge wie cBuildTabMarkerNames.
  Choice('build.tabMarkers', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildTabMarkers),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildTabMarkersAll),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildTabMarkersCompiler),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildTabMarkersOff)],
    [cBuildTabMarkerNames[0], cBuildTabMarkerNames[1], cBuildTabMarkerNames[2]]);
  // Hilfe bei internen Compilerfehlern (#566).
  Switch('build.internalErrorHelp',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildInternalErrorHelp));
  // Kosten einer Änderung im interface (#2636).
  Switch('build.interfaceChangeCost',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildInterfaceChangeCost));
  // Suchfenster für Projektoptionen (#792).
  Switch('dialogs.projectOptionsSearch',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsProjectOptionsSearch));
  // Pfad-Editor für Such- und Bibliothekspfade (#781).
  Switch('dialogs.pathEditor', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsPathEditor));
  // Suchpfad-Doktor (#2624).
  Switch('build.searchPathDoctor', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsSearchPathDoctor));
  // Bedingte Symbole (#572).
  Switch('build.conditionalSymbols',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsConditionalSymbols));
  // Veraltete Versionszweige (#574).
  Switch('build.obsoleteBranches', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsObsoleteBranches));
  BuildRunning;
  // Kompilierreihenfolge der Projektgruppe (#557).
  Switch('build.checkGroupOrder', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsCheckGroupOrder));
  // Ausgabeordner der Projektgruppe (#562).
  Switch('build.checkOutputDirs', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsCheckOutputDirs));
  // Veraltete und fremde .dcu nach F2051, F2063 und F2084 (#552).
  Switch('build.checkDcus', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsCheckDcus));
  // Alle Kombinationen bauen (#553).
  Line('build.matrix', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildMatrix));
  BuildTwin;
  // Versionsinfo aller Konfigurationen (#790); Reihenfolge wie cVersionAutoIncrementNames.
  Switch('dialogs.versionInfo', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.VersionInfoSettingsWindow));
  Choice('dialogs.versionInfo.autoIncrement',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.VersionInfoSettingsAutoIncrement),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.VersionInfoAutoOff),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.VersionInfoAutoRelease),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.VersionInfoAutoAlways)],
    [cVersionAutoIncrementNames[0], cVersionAutoIncrementNames[1], cVersionAutoIncrementNames[2]]);
  // Fenster „Atlas Components“ (#3618).
  Switch('build.componentsWindow',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsBuildComponentsWindow));
  // CSV-Export des Fensters (#3886).
  Line('build.componentsCsvSeparator',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsComponentsCsvSeparator));
  BuildOpenBuild;
  BuildTasks;
  BuildSnapshots;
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

procedure TAtlasBuildSettingsSection.BuildRunning;
begin
  // Startprofile (#575).
  Switch('startProfiles.enabled', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsStartProfiles));
  Switch('startProfiles.statusField',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsStartProfilesStatusField));
  // Laufendes Programm vor dem Build beenden (#551); Reihenfolge wie cStopRunningProgramNames.
  Choice('build.stopRunningProgram',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsStopRunningProgram),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsStopRunningProgramAsk),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsStopRunningProgramAlways),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsStopRunningProgramNever)],
    [cStopRunningProgramNames[0], cStopRunningProgramNames[1], cStopRunningProgramNames[2]]);
  // Sauber neu bauen, wenn der Make nicht reicht (#569); Reihenfolge wie cAutoRebuildNames.
  Choice('build.autoRebuild', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsAutoRebuild),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsAutoRebuildAsk),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsAutoRebuildAlways),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsAutoRebuildNever)],
    [cAutoRebuildNames[0], cAutoRebuildNames[1], cAutoRebuildNames[2]]);
end;

procedure TAtlasBuildSettingsSection.BuildOpenBuild;
var
  mScope: TAtlasOpenBuildScope;
  mScopes, mPlatforms: TArray<string>;
  mPlatform: string;
begin
  Title(TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildTitle));
  // Reihenfolge: nicht bauen, dann wie TAtlasOpenBuildSettings.cKindNames (check, make, build).
  FOpenBuild := OwnChoice(TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuild),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildNone),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildCheck),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildMake),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildBuild)], [cOnOpenKey, cOnOpenKindKey]);
  mScopes := nil;
  for mScope := Low(TAtlasOpenBuildScope) to High(TAtlasOpenBuildScope) do
  begin
    mScopes := mScopes + [TAtlasOpenBuildSettings.cScopeNames[mScope]];
  end;
  Choice('build.onOpenScope', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildScope),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildScopeAll),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildScopeActive)], mScopes);
  Number('build.onOpenDelayMs', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildDelay));
  FOpenBuildExclude := Line(cOnOpenExcludeKey,
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildExclude));
  Line('build.onOpenConfig', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildConfig));
  // Auswahl statt Freitext (#1293): Tippfehler griffen still nicht; der leere Eintrag heißt wie im Projekt.
  mPlatforms := nil;
  for mPlatform in cPlatforms do
  begin
    mPlatforms := mPlatforms + [mPlatform];
  end;
  Choice('build.onOpenPlatform', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsOpenBuildPlatform),
    mPlatforms,
    mPlatforms);
end;

procedure TAtlasBuildSettingsSection.BuildTwin;
begin
  Switch('build.twin.enabled', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinEnabled));
  // Reihenfolge wie cBuildTwinWayNames.
  Choice('build.twin.way', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinWay),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinWayAuto),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinWayCompiler),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinWayIde)],
    [cBuildTwinWayNames[0], cBuildTwinWayNames[1], cBuildTwinWayNames[2]]);
  Line('build.twin.script', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinScript));
  Line('build.twin.targets', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinTargets));
  // Reihenfolge wie cBuildTwinTriggerNames.
  Choice('build.twin.trigger', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinTrigger),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinTriggerManual),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinTriggerCommit),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinTriggerIdle)],
    [cBuildTwinTriggerNames[0], cBuildTwinTriggerNames[1], cBuildTwinTriggerNames[2]]);
  Switch('build.twin.snapshot', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinSnapshot));
  Line('build.twin.tests', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTwinTests));
end;

procedure TAtlasBuildSettingsSection.BuildSnapshots;
begin
  // Schnappschüsse für „Was hat den Build kaputt gemacht?“ (#555).
  Number('build.snapshots', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsSnapshots));
  // Hinweis auf langsame Builds (#570).
  Number('build.slowBuildPercent', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsSlowBuild));
end;

procedure TAtlasBuildSettingsSection.BuildTasks;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  // Projektaufgaben aus atlas.json (#900); Reihenfolge der Auswahl wie TasksBeforeBuildNames: off, warn, block.
  Title(TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksTitle));
  Switch('taskRunner.enabled', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksEnabled));
  Switch('taskRunner.problemsFromOutput',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksProblemsFromOutput));
  mNames := nil;
  for mIndex := Low(cTasksBeforeBuildNames) to High(cTasksBeforeBuildNames) do
  begin
    mNames := mNames + [cTasksBeforeBuildNames[mIndex]];
  end;
  Choice('taskRunner.beforeBuild', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksBeforeBuild),
    [TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksBeforeBuildOff),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksBeforeBuildWarn),
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksBeforeBuildBlock)], mNames);
  Switch('taskRunner.saveBeforeRun',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksSaveBeforeRun));
  Switch('taskRunner.runChecksParallel',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksRunChecksParallel));
  Switch('taskRunner.onlyFindings', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksOnlyFindings));
  Switch('taskRunner.suggestSetup', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksSuggestSetup));
  Switch('taskRunner.runOnSave', TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksRunOnSave));
  Switch('taskRunner.startProfiles',
    TAtlasBuildSettingsTexts.Text(TAtlasBuildSettingsTextId.SettingsTasksStartProfiles));
end;

end.
