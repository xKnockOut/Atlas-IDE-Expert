unit Atlas.IDE.Base.Shell.Composition.Features;

// Teile des Plugins in Startreihenfolge in einer TAtlasFeatureTable: je Teil die Stufe des
// abgesicherten Starts (#722) bzw. die Einstellung, unter der es läuft, Start und Stop; danach die angemeldeten
// Module (#1455). RegisterFeatures startet beim Laden und nach jeder Einstellungsänderung, was gewünscht ist und
// noch fehlt; StopFeatures baut rückwärts ab.

interface

/// <summary>Gewünschte, noch fehlende Teile starten (beim Laden und nach jeder Einstellungsänderung); zuvor die
/// laufenden Teile ausgeschalteter Module stoppen (#1454).</summary>
procedure RegisterFeatures;
/// <summary>Startanteile beenden: Danach zählen weder Aktionen noch Teile mit.</summary>
procedure EndStartTimes;
/// <summary>Nachrichtenschleife frei nach ALoadMs: Ladezeit in die Startmarke (#722), Startanteile ins Protokoll
/// und bei einem langsamen Start (safeMode.startupTimeoutMs) eine Zeile im Meldungsfenster (abschaltbar mit
/// robustness.hangHint). Ein langsamer Start zählt nicht wie ein Absturz und schaltet beim
/// nächsten Start nichts ab; er nennt, was Atlas daran hatte, damit sich die Ursache beheben lässt.</summary>
procedure ReportStartup(ALoadMs: Int64);
/// <summary>Angemeldete Module melden keine Änderung mehr (vor ihrem Stopp, Regel 5).</summary>
procedure DetachModuleHosting;
/// <summary>Alle Teile rückwärts stoppen; Ergebnis: die fehlgeschlagenen als „Name: Klasse“.</summary>
function StopFeatures: TArray<string>;
/// <summary>Feature-Tabelle und Modulanbindung freigeben.</summary>
procedure FreeFeatures;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Session.Strings,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.FeatureTable,
  Atlas.IDE.Base.Core.ModuleHosting,
  Atlas.Plugin.Diagnostics.StartTimes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.TeamFile,
  Atlas.IDE.Base.Platform.StructureSwitch,
  Atlas.IDE.Base.Platform.InsightManagerSwitch,
  Atlas.IDE.Base.Core.Session.Sources,
  Atlas.IDE.Base.Core.Session.InsightManager,
  Atlas.IDE.Base.Platform.Undo.Changes,
  Atlas.IDE.Base.Platform.ExitPoints,
  Atlas.IDE.Base.Core.Diagnostics.KnownPackages,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Build,
  Atlas.IDE.Base.Shell.Composition.Background,
  Atlas.IDE.Base.Shell.Composition.Tools,
  Atlas.IDE.Base.Shell.Composition.Palette,
  Atlas.IDE.Base.Shell.Composition.ActivityBar,
  Atlas.IDE.Base.Shell.Composition.CodeTemplates,
  Atlas.IDE.Base.Shell.Composition.UnitProfile,
  Atlas.IDE.Base.Shell.Composition.EditorBars,
  Atlas.IDE.Base.Shell.Composition.Drawing,
  Atlas.IDE.Base.Shell.Composition.Keys,
  Atlas.IDE.Base.Shell.Composition.Startup,
  Atlas.IDE.Base.Shell.Composition.IdeAdapters,
  Atlas.IDE.Base.Core.Host;

var
  // Teile des Plugins in Startreihenfolge; gefüllt beim ersten RegisterFeatures.
  Features: TAtlasFeatureTable;
  // Angemeldete Module als Teile der Feature-Tabelle (#1455, Modulregeln 1, 2); lebt mit Features.
  ModuleHosting: TAtlasModuleHosting;

/// <summary>Notifier und Hintergrundaufgaben nur im normalen Betrieb bzw. wenn ihr Schalter wieder an ist.
/// </summary>
function CompileWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel = TAtlasSafeLevel.Normal) or TAtlasIdeSettings.Current.CheckOnSave;
end;

/// <summary>Manager, Zusammenfassungen, Compile-Ereignisse, Wächter, Prüfung beim Speichern, Befehle,
/// Projektdatei, Umbenennen von Units und Hinweis „Prüfregeln sind aus“.</summary>
procedure StartCheckOnSaveWithKeys;
begin
  StartCheckOnSave(CheckOnSaveKeys);
end;

procedure AddCoreFeatures;
begin
  Features.Add('Manager', TAtlasSafeLevel.Safe, ManagerStarted, StartManager, StopManager);
  // Projekt-Zusammenfassungen (#592, #1455): vor Compile, damit Builds sie finden; gehen nach Compile.
  Features.Add('ProjectSummaries', TAtlasSafeLevel.Normal, ProjectSummariesStarted, StartProjectSummaries,
    StopProjectSummaries);
  Features.AddWanted('Compile', CompileWanted, CompileStarted, RegisterCompileEvents, UnregisterCompileEvents);
  Features.Add('Watchdog', TAtlasSafeLevel.Normal, WatchdogStarted, StartWatchdog, StopWatchdog);
  Features.AddWanted('CheckOnSave',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := CompileStarted;
    end,
    CheckOnSaveStarted, StartCheckOnSaveWithKeys, StopCheckOnSave);
  Features.Add('Commands', TAtlasSafeLevel.Safe, CommandsStarted, StartCommands, StopCommands);
  // Projektdatei .atlas (#486): in jeder Stufe, solange die Einstellung TeamFile an ist (abgesichert erst nach dem
  // Schnellschalter); liest nur eine Datei.
  Features.AddWanted('TeamFile',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := TAtlasIdeSettings.Current.TeamFile;
    end,
    function: Boolean
    begin
      Result := TAtlasIdeTeamFile.Started;
    end,
    TAtlasIdeTeamFile.Start, TAtlasIdeTeamFile.Stop);
  // Builds für KI-Assistenten (#261, McpBuild) startet das Modul Build-Pipeline.
  // uses nachziehen nach dem Umbenennen einer Unit (#512): ob es angeboten wird, entscheidet der Server
  // (refactoring.unitRenameFollowUp).
  Features.Add('UnitRename', TAtlasSafeLevel.Normal, UnitRenameStarted, StartUnitRename, StopUnitRename);
  // Hinweis „Prüfregeln sind aus“ (#1454): je atlas.json mit Regeln einmal, solange das Modul aus ist.
  Features.Add('RuleChecksNotice', TAtlasSafeLevel.Normal, RuleChecksNoticeStarted, StartRuleChecksNotice,
    StopRuleChecksNotice);
  // Hinweis „kein Kommandozeilen-Compiler“ (#1822): einmal überhaupt, auch abgesichert (liest nur Dateien).
  Features.Add('EditionNotice', TAtlasSafeLevel.Safe, EditionNoticeStarted, StartEditionNotice, StopEditionNotice);
  // Module unter „Known Packages“: auch abgesichert, liest nur die Registry; meldet
  // fehlende Module und protokolliert Änderungen der Liste.
  Features.Add('KnownPackages', TAtlasSafeLevel.Safe, KnownPackagesStarted, StartKnownPackages, StopKnownPackages);
end;

/// <summary>Einrichtung (#625): auch abgesichert, sie fragt den Server nie selbst und startet ihn nur auf
/// Knopfdruck.</summary>
function SetupWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel <> TAtlasSafeLevel.Minimal) and (StatusLines <> nil);
end;

/// <summary>Tastenkürzel-Tipps (#600): Beobachtung an oder aus nach shortcutTips.enabled (ApplySettings); zählt
/// auch für „Atlas entdecken“ (#757), solange die Karte und die Zählung an sind.</summary>
function ShortcutTipsWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel = TAtlasSafeLevel.Normal) and CommandUsageStarted;
end;

/// <summary>Änderungsprotokoll, Updates, Tasten der Editorbefehle, Formulare, Diagnosemodus, Einrichtung,
/// Tastenübersicht, Zählung, Tipps und Palette.</summary>
procedure AddToolFeatures;
begin
  // Änderungsprotokoll vor den Tasten: Strg+Alt+Z braucht es (#721).
  Features.Add('Undo', TAtlasSafeLevel.Safe, UndoStarted, StartUndo, TAtlasIdeUndo.Stop);
  // Update-Prüfung nur nach Zustimmung und höchstens einmal täglich (#495).
  Features.Add('Updates', TAtlasSafeLevel.Safe, UpdatesStarted, StartUpdates, StopUpdates);
  Features.Add('EditorKeys', TAtlasSafeLevel.Safe, EditorKeysStarted, StartEditorKeys, StopEditorKeys);
  // Designer-Notifier nur im normalen Betrieb (#722).
  Features.Add('Forms', TAtlasSafeLevel.Normal, FormsStarted, StartForms, StopForms);
  // Diagnosemodus (#479): ohne Einstellung nur Taste und Befehl, keine Messung.
  Features.Add('DiagnosticMode', TAtlasSafeLevel.Safe, DiagnosticModeStarted, StartDiagnosticMode,
    StopDiagnosticMode);
  Features.AddWanted('Setup', SetupWanted, SetupStarted, StartSetup, StopSetup);
  // Tastenkürzel-Übersicht (#520): auch abgesichert, sie liest nur die Belegungen der IDE.
  Features.Add('KeyMap', TAtlasSafeLevel.Safe, KeyMapStarted, StartKeyMap, StopKeyMap);
  // Gemeinsame Zählung (#757): vor den Tastenkürzel-Tipps und der Willkommensseite, die sie nutzen; Abbau
  // danach, er speichert die Zählung.
  Features.Add('CommandUsage', TAtlasSafeLevel.Safe, CommandUsageStarted, StartCommandUsage, StopCommandUsage);
  Features.AddWanted('ShortcutTips', ShortcutTipsWanted, ShortcutTipsStarted, StartShortcutTips, StopShortcutTips);
  Features.Add('Palette', TAtlasSafeLevel.Safe, PaletteStarted, StartPalette, StopPalette);
  // Aktivitätsleisten (#3055): nach der Palette, deren Befehle sie anmeldet; ohne ui.activityBar.enabled leer.
  Features.Add('ActivityBar', TAtlasSafeLevel.Safe, ActivityBarsStarted, StartActivityBars, StopActivityBars);
  // Skript-Engine „atlas“ der Code-Vorlagen (#2656): nur im normalen Start; ausgewertet im Modul Editor.
  Features.Add('CodeTemplates', TAtlasSafeLevel.Normal, CodeTemplatesStarted, StartCodeTemplates, StopCodeTemplates);
  Features.Add('UnitProfile', TAtlasSafeLevel.Normal, UnitProfileStarted, StartUnitProfile, StopUnitProfile);
end;

function ElementsWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

/// <summary>Nicht minimal und dazu normal oder mit Einstellung AOn.</summary>
function NormalOrSetting(ALevel: TAtlasSafeLevel; AOn: Boolean): Boolean;
begin
  Result := (ALevel <> TAtlasSafeLevel.Minimal) and ((ALevel = TAtlasSafeLevel.Normal) or AOn);
end;

/// <summary>Rinne: sobald eine angemeldete Schicht (Module, Rekursionssymbole der Editor-Funktionen) will.
/// </summary>
function GutterMarksWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := NormalOrSetting(ALevel, ModuleGutterLayersWanted);
end;

function ExitPointsWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := NormalOrSetting(ALevel, TAtlasIdeSettings.Current.ExitPoints);
end;

function ExitPointsStarted: Boolean;
begin
  Result := TAtlasIdeExitPoints.Installed;
end;

/// <summary>Gezeichnete Elemente, Fenster „Atlas-Prüfung“, Rinne und Austrittspunkte. Ausblenden, Klammerpaare,
/// Atlas-Spalte, gleicher Text und neu zugewiesene Variablen melden die Editor-Funktionen an (#2935).</summary>
procedure AddDrawingFeatures;
begin
  // Gezeichnete Elemente (#628): vor den Zeichnern, Abbau nach ihnen.
  Features.AddWanted('Elements', ElementsWanted, ElementsStarted, StartElements, StopElements);
  // Fenster „Atlas-Prüfung“ (#909): liest den Problemspeicher des Managers.
  Features.Add('ProblemsWindow', TAtlasSafeLevel.Normal, ProblemsWindowStarted, StartProblemsWindow,
    StopProblemsWindow);
  // Gemeinsame Zeichenschicht der Rinne: Rekursionssymbole (#623) und die Schichten der Module (Notizen und
  // Lesezeichen, #545, #622, #1455), die sie über die Registry findet.
  Features.AddWanted('GutterMarks', GutterMarksWanted, GutterMarksStarted, StartGutterMarks, StopGutterMarks);
  // Austrittspunkte hervorheben (#698): nur im normalen Start oder mit Einstellung.
  Features.AddWanted('ExitPoints', ExitPointsWanted, ExitPointsStarted, StartExitPoints, StopExitPoints);
end;

/// <summary>Eigene Tasten für Vervollständigung und Parameter-Hint: nicht minimal, normal oder mit Atlas an.
/// </summary>
function CodeInsightKeyWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := NormalOrSetting(ALevel, TAtlasIdeSettings.Current.Enabled);
end;

/// <summary>Modul-Schalter (#1454) für die Feature-Tabelle; eigene Routine statt anonymer Methode.</summary>
function ModuleOn(const AModule: string): Boolean;
begin
  Result := TAtlasIdeSettings.ModuleOn(AModule);
end;

/// <summary>Tasten, Paketbeobachtung, Hauptmenü und die Dateiwege der MCP-Werkzeuge und des Neuladens.</summary>
procedure AddShellFeatures;
begin
  Features.AddWanted('CompletionKey', CodeInsightKeyWanted, CompletionKeyStarted, StartCompletionKey,
    StopCompletionKey);
  Features.AddWanted('SignatureKey', CodeInsightKeyWanted, SignatureKeyStarted, StartSignatureKey,
    StopSignatureKey);
  Features.Add('KeysWatched', TAtlasSafeLevel.Safe, KeysWatched, WatchKeys, UnwatchKeys);
  Features.Add('MainMenu', TAtlasSafeLevel.Safe, MainMenuStarted, StartMainMenu, StopMainMenu);
  // Untermenü Atlas in der Projektverwaltung (#1817); commands.projectContextMenu prüft es bei jedem Rechtsklick.
  Features.Add('ProjectMenu', TAtlasSafeLevel.Safe, ProjectMenuStarted, StartProjectMenu, StopProjectMenu);
  // Kategorie Atlas in Datei › Neu › Weitere (#1821); generate.galleryWizards prüft TAtlasIdeGallery.Refresh.
  Features.Add('Gallery', TAtlasSafeLevel.Safe, GalleryStarted, StartGallery, StopGallery);
  Features.Add('DirtyExport', TAtlasSafeLevel.Normal, DirtyExportStarted, StartDirtyExport, StopDirtyExport);
  Features.Add('Reloader', TAtlasSafeLevel.Normal, ReloaderStarted, StartReloader, StopReloader);
end;

/// <summary>Teile des Plugins in Startreihenfolge; StopAll baut sie rückwärts ab.
/// Normal = nur im normalen Start, Safe = auch abgesichert, Minimal = immer (#722).</summary>
procedure AddFeatures;
begin
  Features := TAtlasFeatureTable.Create;
  AddCoreFeatures;
  AddToolFeatures;
  AddDrawingFeatures;
  AddShellFeatures;
  // Module (#1454): Ist der Modul-Schalter aus, startet keines dieser Teile, laufende stoppt RegisterFeatures.
  // Die übrigen Teile eines Moduls folgen ihren eigenen Einstellungen, die bei ausgeschaltetem Modul „aus“
  // liefern (TAtlasModuleSwitches). Angemeldete Module (Debugger, #1455) bringen ihren Schalter selbst mit.
  Features.ModuleOn := ModuleOn;
  // Module zuletzt: Sie bauen auf den Teilen von Base auf und gehen beim Abbau zuerst (#1455).
  ModuleHosting := TAtlasModuleHosting.Create(AtlasModuleRegistry, Features);
end;

procedure RegisterFeatures;
var
  mFailure: string;
begin
  if Features = nil then
  begin
    AddFeatures;
  end;
  // Ein Modul, das sich nach dem Start anmeldet, startet über denselben Weg (Regel 2).
  if (ModuleHosting <> nil) and not Assigned(ModuleHosting.OnChanged) then
  begin
    ModuleHosting.OnChanged := RegisterFeatures;
  end;
  for mFailure in Features.StopOffModules do
  begin
    TAtlasGuard.Log('Modul ausgeschaltet, Teil nicht sauber gestoppt: ' + mFailure);
  end;
  // Bis zur freien Nachrichtenschleife zählt jedes Teil zu den Startanteilen.
  Features.Times := StartTimes;
  Features.StartWanted(Level);
  if MainMenu <> nil then
  begin
    MainMenu.UpdateKeyMap;
  end;
  // Phase und Fortschritt des Servers melden sich aus jedem Thread; gezeichnet wird gesammelt.
  if (Manager <> nil) and (StatusField <> nil) then
  begin
    Manager.OnServerChanged := RequestStatusRefresh;
  end;
  // Eigene Blocklinien: Strukturhervorhebung der IDE abgleichen (#514).
  TAtlasIdeStructureSwitch.Sync;
  RebindKeys;
end;

procedure EndStartTimes;
begin
  TAtlasActivity.TimeInto(nil);
  if Features <> nil then
  begin
    Features.Times := nil;
  end;
  FreeStartTimes;
end;

/// <summary>Zeile im Meldungsfenster bei einem langsamen Start mit den langsamsten Anteilen.</summary>
procedure ReportSlowStart(ALoadMs: Int64; ALimit: Integer);
var
  mParts: string;
begin
  mParts := StartTimes.SlowestText;
  if mParts <> '' then
  begin
    mParts := ': ' + mParts;
  end;
  TAtlasIdeHost.Message(TAtlasCodeInsightStrings.Fmt(TAtlasCodeInsightTextId.StartSlow,
    [ALoadMs, ALimit, StartTimes.Total, mParts]));
end;

/// <summary>Nach dem Laden aller Packages: Ohne Modul mit Vervollständigung oder Parameter-Hint den
/// Code-Insight-Manager der IDE wählen, sonst bliebe der Editor ohne Liste; mit einem solchen Modul zurückstellen,
/// was Atlas umgestellt hat. Wirkt ab dem nächsten Start der IDE.</summary>
procedure SyncInsightManager;
const
  cInsightManagerSwitched = 'Code-Insight-Manager der IDE auf %s gestellt, wirkt ab dem nächsten Start'; // german-ok
var
  mState, mNext: TAtlasInsightManagerState;
begin
  if not TAtlasIdeInsightManagerSwitch.Read(mState.Manager, mState.SwitchedByAtlas) then
  begin
    Exit;
  end;
  mNext := TAtlasInsightManagerChoice.Next(mState, (TAtlasCodeInsightSources.Completion <> nil) or
    (TAtlasCodeInsightSources.Signature <> nil));
  if (mNext.Manager = mState.Manager) and (mNext.SwitchedByAtlas = mState.SwitchedByAtlas) then
  begin
    Exit;
  end;
  if TAtlasIdeInsightManagerSwitch.Write(mNext.Manager, mNext.SwitchedByAtlas) then
  begin
    TAtlasGuard.Log(Format(cInsightManagerSwitched, [mNext.Manager]));
  end;
end;

procedure ReportStartup(ALoadMs: Int64);
var
  mLimit: Integer;
  mLine: string;
begin
  if SafeMode <> nil then
  begin
    SafeMode.Loaded(ALoadMs);
  end;
  SyncInsightManager;
  if StartTimes = nil then
  begin
    Exit;
  end;
  try
    // Erst anhalten, dann lesen: Keine Aktion zählt mehr mit.
    TAtlasActivity.TimeInto(nil);
    mLimit := TAtlasIdeSettings.Current.SafeStartupTimeoutMs;
    mLine := StartTimes.LogLine(ALoadMs, mLimit);
    TAtlasGuard.Log(mLine);
    LogLine(mLine);
    if TAtlasStartTimes.IsSlow(ALoadMs, mLimit) and TAtlasIdeSettings.Current.HangHint then
    begin
      ReportSlowStart(ALoadMs, mLimit);
    end;
  finally
    EndStartTimes;
  end;
end;

procedure DetachModuleHosting;
begin
  if ModuleHosting <> nil then
  begin
    ModuleHosting.OnChanged := nil;
  end;
end;

function StopFeatures: TArray<string>;
begin
  Result := nil;
  if Features <> nil then
  begin
    Result := Features.StopAll;
  end;
end;

procedure FreeFeatures;
begin
  FreeAndNil(ModuleHosting);
  FreeAndNil(Features);
end;

end.
