unit Atlas.IDE.Assistants.Shell.Composition;

// Modul KI-Assistenten (#1888): einzige Unit, die die Eingänge für
// Aufträge von MCP-Clients in der laufenden IDE erzeugt. Sie meldet in ihrer
// Initialisierung das Modul „atlas.assistants“ (Modulschalter assistants) bei
// der Registry von Base an und stellt über dessen Scope bereit:
// - Teil „AssistantBuilds“: Eingang des MCP-Werkzeugs build_project (#261);
//   gebaut wird über IAtlasBuildRequests des Moduls Build-Pipeline, das der
//   Eingang bei jedem Auftrag neu in der Registry sucht (Regel 2). Nur im
//   normalen Start und solange compiler.mcpBuild an ist.
// - Teil „AssistantEdits“: Eingang für Änderungen an offenen Dateien (#397),
//   solange assistants.edit an ist; Änderungen an ungespeicherten Dateien
//   wartet er mit assistants.editHoldModified auf den Menschen (#2605).
// - Teil „AssistantQuestions“: Eingang des MCP-Werkzeugs ask_user (#2620) mit
//   dem Fenster „KI-Assistent fragt“, solange assistants.questionsInIde an ist.
// - Teil „AssistantLog“: Fenster „Atlas-KI-Protokoll“ (#2049) samt Befehl, solange
//   assistants.log an ist. Das Protokoll selbst gehört dem Modul wie die
//   Aktivität; ausgeschaltet nimmt es nichts an und hält nichts.
// - Teil „AiGhostText“: Schattentext vom KI-Anbieter (#1922), solange
//   assistants.inlineSuggestions an ist; HTTP und Anmeldespeicher von Windows
//   entstehen nur in Atlas.IDE.Assistants.Shell.HostAdapters.
// - Teil „AssistantDebug“: Eingang der MCP-Werkzeuge debug_* (#1874); ausgeführt
//   wird über IAtlasDebugControl des Moduls Debugger, das der Eingang bei jedem
//   Auftrag neu in der Registry sucht (Regel 2). Nur im normalen Start und
//   solange debug.mcp an ist; Rechte aus debug.mcp.sideEffects, .modify, .attach.
//   Dazu die Leiste „KI-Assistent debuggt“ im Editor (debug.mcp.banner); in
//   Atlas.IDE.Assistants.Shell.Debug.
// - Teil „AssistantBanner“: Feld „KI-Assistent aktiv“ im Statusfeld mit Pause
//   für KI-Assistenten (#1906), solange assistants.banner an ist.
// - den Befehl „Pause für KI-Assistenten“ in der Palette (#1906).
// - Teil „AssistantContext“: Zustand der IDE für get_ide_context (#2050),
//   solange assistants.context an ist; den letzten Build bekommt er über
//   IAtlasBuildVerdictListener.
// - den Abschnitt mit dem Modulschalter im Optionsdialog und den Haken für die
//   Schlüssel der KI-Anbieter, „Verbindung testen“ und „Modelle abrufen“
//   (#2056, in Atlas.IDE.Assistants.Shell.HostAdapters, ab der Anmeldung).
// - Teil „AssistantLink“: RAD Studio als verbundene IDE für Kommandozeilen-Assistenten (#2377), solange
//   assistants.link an ist (WebSocket nur auf 127.0.0.1, Lock-Datei, Statusfeld „Assistent verbunden“); dazu der
//   Befehl „Auswahl an den Assistenten“ mit Taste (assistants.link.mentionKey) und Eintrag im Kontextmenü des
//   Editors, sichtbar nur mit verbundenem Assistenten.
// - Text für einfache Aufgaben anderer Module (IAtlasAiText, #2462): vom eigenen Anbieter oder einem Anbieter der
//   IDE (Smart CodeInsight, #2744) nach assistants.textSource; ab der Anmeldung.
// - Teil „AiIdePlugin“: der eigene Anbieter als „Atlas (…)“ bei Smart CodeInsight der IDE (#2745), solange
//   assistants.registerInIde an und ein eigener Anbieter eingerichtet ist.
// - Befehl „Anweisungen für KI-Assistenten aktualisieren“ samt Hinweis nach dem Speichern der atlas.json (#2615,
//   Atlas.IDE.Assistants.Instructions.Adapters.Command).
// - Randmarken an Zeilen, die ein Assistent geändert hat (#2616, Schicht der Rinne und Hörer aufs Speichern,
//   Atlas.IDE.Assistants.Shell.Marks), solange assistants.edit und assistants.editMarks an sind. Die
//   Nummern der Assistenten dieser Sitzung (TAtlasAssistantSessions) teilen KI-Protokoll und Randmarken: gleiche
//   Farbe je Sitzung.
// Was KI-Assistenten gerade tun und ob sie pausiert sind
// (TAtlasAssistantsActivity), gehört dem Modul und lebt von der Anmeldung bis
// nach dem Abmelden: Die Pause bleibt so über das Neustarten einzelner Teile
// hinweg stehen.
// Die Liste der offenen und ungespeicherten Dateien (DirtyExport) bleibt in
// Base: Sie schützt Dateien auch dann vor dem Überschreiben, wenn das Modul
// fehlt. Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt
// die Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
// Modulklasse, Befehle, Menü und Taste stehen in Atlas.IDE.Assistants.Adapters.Module.
// Die Teile haben keine eigenen Zeitgeber: Je laufendem Teil ruft ein TAtlasAssistantsTick (Shell.Ticks) dessen Tick;
// was sie von der IDE brauchen, bekommen sie als Dienste-Record aus Atlas.IDE.Assistants.Shell.IdeAccess.

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Assistants.Access.Activity,
  Atlas.IDE.Assistants.Access.BuildInbox,
  Atlas.IDE.Assistants.Access.Log,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Foundation.Host,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Assistants.Access.BuildIntake,
  Atlas.IDE.Assistants.Access.EditIntake,
  Atlas.IDE.Assistants.Shell.Marks,
  Atlas.IDE.Assistants.Access.QuestionIntake,
  Atlas.IDE.Assistants.Access.Hosting.LogWindow,
  Atlas.IDE.Assistants.Access.Hosting.QuestionDialog,
  Atlas.IDE.Assistants.Access.LogActions,
  Atlas.IDE.Assistants.Access.Services,
  Atlas.IDE.Assistants.Shell.IdeAccess,
  Atlas.IDE.Assistants.Shell.Ticks,
  Atlas.Text.IdeContext,
  Atlas.IDE.Assistants.Shell.HostAdapters,
  Atlas.IDE.Assistants.Shell.Debug,
  Atlas.IDE.Assistants.Access.Banner,
  Atlas.IDE.Assistants.Access.Hosting.Texts,
  Atlas.IDE.Assistants.Shell.Texts,
  Atlas.IDE.Assistants.Access.ContextExport,
  Atlas.IDE.Assistants.Access.Link,
  Atlas.IDE.Assistants.Instructions.Adapters.Command,
  Atlas.IDE.Assistants.Shell.SettingsSection,
  Atlas.IDE.Assistants.Adapters.Module;

var
  GScope: IAtlasModuleScope;
  GActivity: TAtlasAssistantsActivity;
  GBuildInbox: TAtlasIdeBuildInbox;
  GEditInbox: TAtlasIdeEditInbox;
  GBanner: TAtlasIdeAssistantsBanner;
  GContext: TAtlasIdeContextExport;
  GLink: TAtlasIdeLink;
  GLog: TAtlasAssistantsLog;
  GQuestionInbox: TAtlasIdeQuestionInbox;
  GLogView: TAtlasIdeAssistantsLogView;
  GIdeAccess: TAtlasAssistantsIdeAccess;
  GBuildTick: TAtlasAssistantsTick;
  GEditTick: TAtlasAssistantsTick;
  GQuestionTick: TAtlasAssistantsTick;
  GBannerTick: TAtlasAssistantsTick;
  GContextTick: TAtlasAssistantsTick;
  GLinkTick: TAtlasAssistantsTick;

{ Dienste von Base und anderer Module }

/// <summary>Builds des Moduls Build-Pipeline; nil, solange es fehlt oder nicht läuft.</summary>
function BuildRequests: IAtlasBuildRequests;
begin
  TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildRequests, Result);
end;

function ModuleScope: IAtlasModuleScope;
begin
  Result := GScope;
end;

{ Teile der Feature-Tabelle }

/// <summary>Teil „AssistantDebug“ (Atlas.IDE.Assistants.Shell.Debug); die Pause (#1906) gilt auch für
/// Debug-Aufträge.</summary>
procedure StartDebugPart;
begin
  StartDebug(GActivity.Paused);
end;

procedure StartBuilds;
begin
  GBuildInbox := TAtlasIdeBuildInbox.Create(BuildRequests, GActivity, GLog, TAtlasIdeHost.Warnings(),
    TAtlasAssistantsIdeAccess.OpenProject);
  GBuildTick := TAtlasAssistantsTick.Create(TAtlasIdeBuildInbox.cTickMs,
    procedure
    begin
      GBuildInbox.Tick;
    end);
end;

procedure StopBuilds;
var
  mRequests: IAtlasBuildRequests;
begin
  FreeAndNil(GBuildTick);
  // Ein laufender Build ruft danach nicht mehr in dieses Modul zurück (Regel 3, #1906).
  mRequests := BuildRequests;
  if mRequests <> nil then
  begin
    mRequests.Forget(TAtlasBuildInbox.cRequestedBy);
  end;
  // Der verworfene Rückruf meldet das Ende nicht mehr; sonst bliebe „baut …“ stehen.
  GActivity.BuildEnded;
  FreeAndNil(GBuildInbox);
end;

function BuildsStarted: Boolean;
begin
  Result := GBuildInbox <> nil;
end;

procedure StartEdits;
var
  mServices: TAtlasAccessServices;
begin
  mServices := TAtlasAssistantsIdeAccess.Services;
  // Meldungen der Änderungen als Warnung, wie bisher.
  mServices.Message := TAtlasIdeHost.Warnings();
  GEditInbox := TAtlasIdeEditInbox.Create(mServices, GActivity, GLog);
  GEditInbox.OnEdited := MarksEdited;
  GEditTick := TAtlasAssistantsTick.Create(TAtlasIdeEditInbox.cTickMs,
    procedure
    begin
      GEditInbox.Tick;
    end);
end;

procedure StopEdits;
begin
  FreeAndNil(GEditTick);
  FreeAndNil(GEditInbox);
end;

function EditsStarted: Boolean;
begin
  Result := GEditInbox <> nil;
end;

procedure StartQuestions;
begin
  GQuestionInbox := TAtlasIdeQuestionInbox.Create(GActivity, GLog, TAtlasQuestionWindow.Factory,
    TAtlasIdeHost.SetStatusItem);
  GQuestionTick := TAtlasAssistantsTick.Create(TAtlasIdeQuestionInbox.cTickMs,
    procedure
    begin
      GQuestionInbox.Tick;
    end);
end;

procedure StopQuestions;
begin
  FreeAndNil(GQuestionTick);
  // Offene Fragen bekommen „abgelehnt“; Fenster und Statusfeld gehen mit dem Eingang.
  FreeAndNil(GQuestionInbox);
end;

function QuestionsStarted: Boolean;
begin
  Result := GQuestionInbox <> nil;
end;

/// <summary>Protokoll nach den Einstellungen: aus = nichts annehmen, nichts halten.</summary>
procedure ApplyLogSettings;
begin
  GLog.Enabled := TAtlasSettings.Current.AssistantsLog;
  GLog.MaxEntries := TAtlasSettings.Current.AssistantsLogMax;
end;

procedure StartLog;
begin
  ApplyLogSettings;
  GLogView := TAtlasIdeAssistantsLogView.Create(TAtlasAssistantsLogActions.Create(GLog,
    TAtlasAssistantsIdeAccess.Services, TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.UndoActionRevert),
    TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.LogRevertDone)));
end;

procedure StopLog;
begin
  // Fenster schließt, Einträge werden freigegeben (Regel 3).
  FreeAndNil(GLogView);
  GLog.Enabled := False;
end;

function LogStarted: Boolean;
begin
  Result := GLogView <> nil;
end;

/// <summary>Befehl „Atlas-KI-Protokoll“.</summary>
procedure ShowLog;
begin
  if GLogView = nil then
  begin
    TAtlasIdeHost.Message(TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.LogOff));
    Exit;
  end;
  GLogView.ShowWindow;
end;

/// <summary>Pause für KI-Assistenten ein bzw. aus (Befehl und Klick auf die Anzeige).</summary>
procedure TogglePause;
begin
  GActivity.Paused := not GActivity.Paused;
  if GActivity.Paused then
  begin
    TAtlasIdeHost.Message(TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.PauseOn));
  end
  else
  begin
    TAtlasIdeHost.Message(TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.PauseOff));
  end;
  if GBanner <> nil then
  begin
    GBanner.Refresh;
  end;
  SetDebugPaused(GActivity.Paused);
end;

procedure StartBanner;
begin
  GBanner := TAtlasIdeAssistantsBanner.Create(GActivity, TogglePause, ShowLog, TAtlasIdeHost.SetStatusItem);
  GBannerTick := TAtlasAssistantsTick.Create(TAtlasIdeAssistantsBanner.cTickMs,
    procedure
    begin
      GBanner.Tick;
    end);
end;

procedure StopBanner;
begin
  FreeAndNil(GBannerTick);
  FreeAndNil(GBanner);
end;

function BannerStarted: Boolean;
begin
  Result := GBanner <> nil;
end;

function ReadContext: TIdeContext;
begin
  Result := GIdeAccess.ReadContext;
end;

procedure StartContext;
begin
  GIdeAccess := TAtlasAssistantsIdeAccess.Create;
  GContext := TAtlasIdeContextExport.Create(ReadContext);
  GContextTick := TAtlasAssistantsTick.Create(TAtlasIdeContextExport.cTickMs,
    procedure
    begin
      GContext.Tick;
    end);
end;

procedure StopContext;
begin
  FreeAndNil(GContextTick);
  FreeAndNil(GContext);
  FreeAndNil(GIdeAccess);
end;

function ContextStarted: Boolean;
begin
  Result := GContext <> nil;
end;

procedure StartLink;
begin
  GLink := TAtlasIdeLink.Create(GActivity, TAtlasAssistantsIdeAccess.Services, TAtlasAssistantsIdeAccess.LinkHost);
  GLinkTick := TAtlasAssistantsTick.Create(TAtlasIdeLink.cTickMs,
    procedure
    begin
      GLink.Tick;
    end);
end;

procedure StopLink;
begin
  FreeAndNil(GLinkTick);
  FreeAndNil(GLink);
end;

function LinkStarted: Boolean;
begin
  Result := GLink <> nil;
end;

/// <summary>Befehl „Auswahl an den Assistenten“ nur mit verbundenem Assistenten.</summary>
function MentionVisible: Boolean;
begin
  Result := (GLink <> nil) and GLink.IsConnected;
end;

procedure MentionRun;
begin
  if GLink <> nil then
  begin
    GLink.Mention;
  end;
end;

procedure StartIdePlugin;
begin
  StartAiIdePlugin(TAtlasAssistantsModule.cSwitch);
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Builds für KI-Assistenten (#261): nur im normalen Start und solange compiler.mcpBuild an ist.
    TAtlasFeaturePart.When('AssistantBuilds',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.McpBuild;
      end, BuildsStarted, StartBuilds, StopBuilds),
    // Änderungen an offenen Dateien (#397): nur im normalen Start und solange assistants.edit an ist.
    TAtlasFeaturePart.When('AssistantEdits',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.AssistantsEdit;
      end, EditsStarted, StartEdits, StopEdits),
    // Schattentext vom KI-Anbieter (#1922): nur im normalen Start und solange assistants.inlineSuggestions an ist.
    TAtlasFeaturePart.When('AiGhostText',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.AssistantsInlineSuggestions;
      end, AiGhostStarted, StartAiGhost, StopAiGhost),
    // Debuggen durch KI-Assistenten (#1874): nur im normalen Start und solange debug.mcp an ist.
    TAtlasFeaturePart.When('AssistantDebug',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.DebugMcp;
      end, DebugStarted, StartDebugPart, StopDebug),
    // Anzeige „KI-Assistent aktiv“ mit Pause (#1906): solange assistants.banner an ist.
    TAtlasFeaturePart.When('AssistantBanner',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.AssistantsBanner;
      end, BannerStarted, StartBanner, StopBanner),
    // Zustand der IDE für get_ide_context (#2050): solange assistants.context an ist.
    TAtlasFeaturePart.When('AssistantContext',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.AssistantsContext;
      end, ContextStarted, StartContext, StopContext),
    // Verbundene IDE für Kommandozeilen-Assistenten (#2377): solange assistants.link an ist.
    TAtlasFeaturePart.When('AssistantLink',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.AssistantsLink;
      end, LinkStarted, StartLink, StopLink),
    // Rückfragen in der IDE (#2620): solange assistants.questionsInIde an ist.
    TAtlasFeaturePart.When('AssistantQuestions',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.AssistantsQuestionsInIde;
      end, QuestionsStarted, StartQuestions, StopQuestions),
    // KI-Protokoll (#2049): solange assistants.log an ist.
    TAtlasFeaturePart.When('AssistantLog',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.AssistantsLog;
      end, LogStarted, StartLog, StopLog),
    // Eigener Anbieter bei Smart CodeInsight der IDE (#2745): solange assistants.registerInIde an ist und ein
    // eigener Anbieter eingerichtet ist.
    TAtlasFeaturePart.When('AiIdePlugin',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and AiIdePluginWanted;
      end, AiIdePluginStarted, StartIdePlugin, StopAiIdePlugin)];
end;

{ Zugriff der Modulklasse auf die Teile }

function Paused: Boolean;
begin
  Result := GActivity.Paused;
end;

/// <summary>debug.mcp.banner, assistants.link.shareSelection und .diffPreview, assistants.log.max gelten sofort;
/// aus schalten die Teile selbst.</summary>
procedure ApplyPartSettings;
begin
  DebugChanged;
  if GLink <> nil then
  begin
    GLink.ApplySettings;
  end;
  if GLogView <> nil then
  begin
    ApplyLogSettings;
  end;
end;

/// <summary>Thema an Leiste beim Debuggen und KI-Protokoll.</summary>
procedure ThemeChanged;
begin
  DebugThemeChanged;
  TAtlasIdeAssistantsLogWindow.ApplyTheme;
end;

/// <summary>Letzter Build für den IDE-Zustand (#2050); ohne laufenden Teil nichts.</summary>
procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  const AVerdict: TAtlasBuildVerdict);
begin
  if GContext <> nil then
  begin
    GContext.BuildRemembered(AMessages, AProject, AVerdict);
  end;
end;

/// <summary>Namen und Beschreibungen der Befehle.</summary>
function ModuleTexts: TAtlasAssistantsModuleTexts;
begin
  Result := Default(TAtlasAssistantsModuleTexts);
  Result.PauseOn := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.PauseCommandOn);
  Result.PauseOff := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.PauseCommandOff);
  Result.PauseHint := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.PauseCommandHint);
  Result.MentionCommand := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.LinkMentionCommand);
  Result.MentionHint := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.LinkMentionHint);
  Result.LogCaption := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogCaption);
  Result.LogHint := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.LogCommandHint);
end;

/// <summary>Was die Modulklasse von den Teilen braucht.</summary>
function ModuleHooks: TAtlasAssistantsModuleHooks;
begin
  Result := Default(TAtlasAssistantsModuleHooks);
  Result.TogglePause := TogglePause;
  Result.Paused := Paused;
  Result.ShowLog := ShowLog;
  Result.Mention := TAtlasIdeLink.Guarded(MentionRun);
  Result.MentionVisible := MentionVisible;
  Result.ApplySettings := ApplyPartSettings;
  Result.ThemeChanged := ThemeChanged;
  Result.BuildEvaluated := BuildEvaluated;
  Result.Texts := ModuleTexts;
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasAssistantsModule;
  mPart: IAtlasFeaturePart;
  mRef: IInterface;
  mInstructions: IInterface;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasAssistantsModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  GActivity := TAtlasAssistantsActivity.Create;
  // Ausgeschaltet, bis der Teil „AssistantLog“ startet.
  GLog := TAtlasAssistantsLog.Create;
  GLog.MethodAt := TAtlasAssistantsIdeAccess.MethodAt;
  mModule := TAtlasAssistantsModule.Create(ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  // Letzter Build für den IDE-Zustand (#2050).
  GScope.Provide(IAtlasBuildVerdictListener, mModule as IAtlasBuildVerdictListener);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  // „Auswahl an den Assistenten“ (#2377) im Kontextmenü und als Taste.
  GScope.Provide(IAtlasMenuSource, mModule as IAtlasMenuSource);
  GScope.Provide(IAtlasKeySource, mModule as IAtlasKeySource);
  // KI-Protokoll (#2049): früh bei der IDE anmelden, damit der Desktop das Fenster wiederherstellt.
  TAtlasIdeAssistantsLogWindow.Prepare;
  // Modulschalter im Optionsdialog ab der Anmeldung, damit sich das Modul auch ausgeschaltet einstellen lässt.
  StartAiProbe;
  // Text für andere Module (Zusammenfassen im Tracker, #2462); wer fragt, filtert nach aktiven Modulen.
  GScope.Provide(IAtlasAiText, StartAiText);
  TAtlasAssistantsSettingsSection.KeyHooks := AiKeyHooks;
  TAtlasAssistantsSettingsSection.ProvideIn(GScope);
  // Anweisungsdateien für KI-Assistenten (#2615): Befehl, Menüeintrag und Hinweis nach dem Speichern.
  mInstructions := TAtlasIdeInstructions.Create(ModuleScope, TAtlasAssistantsIdeAccess.InstructionsServices) as
    IAtlasCommandSource;
  GScope.Provide(IAtlasCommandSource, mInstructions);
  GScope.Provide(IAtlasMenuSource, mInstructions);
  GScope.Provide(IAtlasFollowsSaves, mInstructions);
  // Nummern und Farben der Assistenten für Protokoll und Randmarken geänderter Zeilen (#2616).
  StartMarks(GScope, GLog);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasAssistantsModule.cModuleId, HInstance,
    procedure
    begin
      TAtlasAssistantsSettingsSection.KeyHooks := Default(TAtlasAssistantsKeyHooks);
      StopAiProbe;
      StopAiText;
      TAtlasIdeAssistantsLogWindow.Release;
    end);
  // Erst nach dem Stoppen aller Teile: Eingänge und Anzeige halten Aktivität und Protokoll bis dahin.
  FreeAndNil(GActivity);
  StopMarks(GLog);
  FreeAndNil(GLog);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
