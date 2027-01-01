/// <summary>Teile der Feature-Tabelle des Moduls KI-Assistenten: Start und Stopp der Eingänge, Anzeigen und
/// Kopplung.</summary>
/// <remarks>
/// Teile der Feature-Tabelle des Moduls KI-Assistenten (#1888), aus Atlas.IDE.Assistants.Shell.Composition gelöst:
/// Start und Stopp der Eingänge (Builds, Änderungen, Rückfragen, Debuggen), des KI-Protokolls, der Anzeige
/// „KI-Assistent aktiv“ mit Pause, des IDE-Zustands, der Kopplung und der Teile mit KI-Anbieter, dazu ein
/// TAtlasAssistantsTick je laufendem Teil. Pause, Protokoll und Randmarken (IAtlasAccessParts) gehören der Composition,
/// die sie mit AttachParts übergibt; die Modulklasse erreicht die Teile über ModuleHooks.</remarks>
unit Atlas.IDE.Assistants.Shell.Parts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Adapters.Module;

/// <summary>Teile des Features Access (Pause, Protokoll, Randmarken und alles, was damit arbeitet); nil nach dem
/// Stoppen aller Teile, dann lässt die Unit auch den Scope des Moduls los.</summary>
procedure AttachParts(const AAccess: IAtlasAccessParts);
/// <summary>Teile für die Feature-Tabelle von Base; Haken bei Base melden sie über AScope an.</summary>
function Parts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
/// <summary>Fenster „Atlas-KI-Protokoll“ (#2049) früh bei der IDE anmelden, damit der Desktop es wiederherstellt.
/// </summary>
procedure PrepareLog;
/// <summary>Fenster „Atlas-KI-Protokoll“ abmelden und freigeben.</summary>
procedure ReleaseLog;
/// <summary>Fenster „Atlas-KI-Protokoll“ für die Aktivitätsleisten (#3055): zu sehen, ausblenden, andocken; die übrigen
/// Felder bleiben leer.</summary>
function LogActivity: TAtlasActivityItemParts;
/// <summary>Was die Modulklasse von den Teilen braucht.</summary>
function ModuleHooks: TAtlasAssistantsModuleHooks;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Assistants.Shell.Marks,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Assistants.Access.Hosting.LogWindow,
  Atlas.IDE.Assistants.Access.Hosting.QuestionDialog,
  Atlas.IDE.Assistants.Core.IdeState,
  Atlas.IDE.Assistants.Shell.IdeAccess,
  Atlas.IDE.Assistants.Shell.Settings,
  Atlas.IDE.Assistants.Shell.Ticks,
  Atlas.Text.IdeContext.Contract,
  Atlas.IDE.Assistants.Shell.HostAdapters,
  Atlas.IDE.Assistants.Shell.Debug,
  Atlas.IDE.Assistants.Access.Hosting.Texts,
  Atlas.IDE.Assistants.Shell.Texts;

var
  /// <summary>Scope des Moduls von Parts bis AttachParts(nil).</summary>
  GScope: IAtlasModuleScope;
  GAccess: IAtlasAccessParts;
  GBuildInbox: IAtlasAccessBuilds;
  GEditInbox: IAtlasAccessPart;
  GBanner: IAtlasAccessBanner;
  GContext: IAtlasAccessContext;
  GLink: IAtlasAccessLink;
  GQuestionInbox: IAtlasAccessPart;
  /// <summary>Fenster „Atlas-KI-Protokoll“ von PrepareLog bis ReleaseLog; lebt länger als GLogView.</summary>
  GLogDock: TAtlasFrameDock;
  GLogView: TAtlasIdeAssistantsLogView;
  GIdeState: TAtlasAssistantsIdeState;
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

{ Teile der Feature-Tabelle }

/// <summary>Teil „AssistantDebug“ (Atlas.IDE.Assistants.Shell.Debug); die Pause (#1906) gilt auch für
/// Debug-Aufträge.</summary>
procedure StartDebugPart;
begin
  StartDebug(GAccess);
end;

procedure StartBuilds;
begin
  GBuildInbox := GAccess.NewBuilds(BuildRequests, TAtlasAssistantsIdeAccess.Services);
  GBuildTick := TAtlasAssistantsTick.Create(GBuildInbox.TickMs,
    procedure
    begin
      GBuildInbox.Tick;
    end);
end;

procedure StopBuilds;
begin
  FreeAndNil(GBuildTick);
  // Ein laufender Build ruft danach nicht mehr in dieses Modul zurück (Regel 3, #1906).
  if GBuildInbox <> nil then
  begin
    GBuildInbox.Forget;
  end;
  GBuildInbox := nil;
end;

function BuildsStarted: Boolean;
begin
  Result := GBuildInbox <> nil;
end;

procedure StartEdits;
begin
  // Meldungen der Änderungen als Warnung, wie bisher.
  GEditInbox := GAccess.NewEdits(TAtlasAssistantsIdeAccess.EditServices, MarksEdited);
  GEditTick := TAtlasAssistantsTick.Create(GEditInbox.TickMs,
    procedure
    begin
      GEditInbox.Tick;
    end);
end;

procedure StopEdits;
begin
  FreeAndNil(GEditTick);
  GEditInbox := nil;
end;

function EditsStarted: Boolean;
begin
  Result := GEditInbox <> nil;
end;

procedure StartQuestions;
begin
  GQuestionInbox := GAccess.NewQuestions(TAtlasQuestionWindow.Factory(), TAtlasIdeHost.SetStatusItem);
  GQuestionTick := TAtlasAssistantsTick.Create(GQuestionInbox.TickMs,
    procedure
    begin
      GQuestionInbox.Tick;
    end);
end;

procedure StopQuestions;
begin
  FreeAndNil(GQuestionTick);
  // Offene Fragen bekommen „abgelehnt“; Fenster und Statusfeld gehen mit dem Eingang.
  GQuestionInbox := nil;
end;

function QuestionsStarted: Boolean;
begin
  Result := GQuestionInbox <> nil;
end;

/// <summary>Protokoll nach den Einstellungen: aus = nichts annehmen, nichts halten.</summary>
procedure ApplyLogSettings;
begin
  GAccess.EnableLog(TAtlasAssistantsShellSettings.Current.AssistantsLog);
  GAccess.LimitLog(TAtlasAssistantsShellSettings.Current.AssistantsLogMax);
end;

procedure PrepareLog;
begin
  if GLogDock <> nil then
  begin
    Exit;
  end;
  GLogDock := TAtlasIdeAssistantsLogView.NewDock(
    procedure(AFrame: TCustomFrame)
    begin
      if GLogView <> nil then
      begin
        GLogView.FrameArrived(AFrame);
      end;
    end);
end;

procedure ReleaseLog;
begin
  FreeAndNil(GLogDock);
end;

function LogActivity: TAtlasActivityItemParts;
begin
  Result := Default(TAtlasActivityItemParts);
  Result.IsShown :=
    function: Boolean
    begin
      Result := TAtlasFrameDock.IsShown(GLogDock);
    end;
  Result.Hide :=
    procedure
    begin
      TAtlasFrameDock.HideIfAny(GLogDock);
    end;
  Result.DockTo :=
    procedure(ASide: TAtlasActivitySide)
    begin
      TAtlasFrameDock.DockIfAny(GLogDock, ASide);
    end;
end;

procedure StartLog;
begin
  // Läuft Base schon, startet das Teil beim Bereitstellen, also vor PrepareLog in der Composition.
  PrepareLog;
  ApplyLogSettings;
  GLogView := TAtlasIdeAssistantsLogView.Create(GAccess.LogAccess(TAtlasAssistantsIdeAccess.Services,
    TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.UndoActionRevert),
    TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.LogRevertDone)), GLogDock);
end;

procedure StopLog;
begin
  // Fenster schließt, Einträge werden freigegeben (Regel 3).
  FreeAndNil(GLogView);
  GAccess.EnableLog(False);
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
  GAccess.SetPaused(not GAccess.Paused);
  if GAccess.Paused then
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
  SetDebugPaused(GAccess.Paused);
end;

procedure StartBanner;
begin
  GBanner := GAccess.NewBanner(TogglePause, ShowLog, TAtlasIdeHost.SetStatusItem);
  GBannerTick := TAtlasAssistantsTick.Create(GBanner.TickMs,
    procedure
    begin
      GBanner.Tick;
    end);
end;

procedure StopBanner;
begin
  FreeAndNil(GBannerTick);
  GBanner := nil;
end;

function BannerStarted: Boolean;
begin
  Result := GBanner <> nil;
end;

function ReadContext: TIdeContext;
begin
  Result := GIdeState.ReadContext(TAtlasAssistantsShellSettings.Current.AssistantsContextSelection,
    TAtlasAssistantsShellSettings.Current.AssistantsContextSelectionMax);
end;

procedure StartContext;
begin
  GIdeState := TAtlasAssistantsIdeState.Create;
  GContext := GAccess.NewContext(ReadContext);
  GContextTick := TAtlasAssistantsTick.Create(GContext.TickMs,
    procedure
    begin
      GContext.Tick;
    end);
end;

procedure StopContext;
begin
  FreeAndNil(GContextTick);
  GContext := nil;
  FreeAndNil(GIdeState);
end;

function ContextStarted: Boolean;
begin
  Result := GContext <> nil;
end;

procedure StartLink;
begin
  GLink := GAccess.NewLink(TAtlasAssistantsIdeAccess.Services, TAtlasAssistantsIdeAccess.LinkHost);
  GLinkTick := TAtlasAssistantsTick.Create(GLink.TickMs,
    procedure
    begin
      GLink.Tick;
    end);
end;

procedure StopLink;
begin
  FreeAndNil(GLinkTick);
  GLink := nil;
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

procedure StartGhostPart;
begin
  StartAiGhost(GScope);
end;

function Parts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  GScope := AScope;
  Result := [
    // Builds für KI-Assistenten (#261): nur im normalen Start und solange compiler.mcpBuild an ist.
    TAtlasFeaturePart.When('AssistantBuilds',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasAssistantsShellSettings.Current.McpBuild;
      end, BuildsStarted, StartBuilds, StopBuilds),
    // Änderungen an offenen Dateien (#397): nur im normalen Start und solange assistants.edit an ist.
    TAtlasFeaturePart.When('AssistantEdits',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasAssistantsShellSettings.Current.AssistantsEdit;
      end, EditsStarted, StartEdits, StopEdits),
    // Schattentext vom KI-Anbieter (#1922): nur im normalen Start und solange assistants.inlineSuggestions an ist.
    TAtlasFeaturePart.When('AiGhostText',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and AiGhostWanted;
      end, AiGhostStarted, StartGhostPart, StopAiGhost),
    // Debuggen durch KI-Assistenten (#1874): nur im normalen Start und solange debug.mcp an ist.
    TAtlasFeaturePart.When('AssistantDebug',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasAssistantsShellSettings.Current.DebugMcp;
      end, DebugStarted, StartDebugPart, StopDebug),
    // Anzeige „KI-Assistent aktiv“ mit Pause (#1906): solange assistants.banner an ist.
    TAtlasFeaturePart.When('AssistantBanner',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasAssistantsShellSettings.Current.AssistantsBanner;
      end, BannerStarted, StartBanner, StopBanner),
    // Zustand der IDE für get_ide_context (#2050): solange assistants.context an ist.
    TAtlasFeaturePart.When('AssistantContext',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasAssistantsShellSettings.Current.AssistantsContext;
      end, ContextStarted, StartContext, StopContext),
    // Verbundene IDE für Kommandozeilen-Assistenten (#2377): solange assistants.link an ist.
    TAtlasFeaturePart.When('AssistantLink',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasAssistantsShellSettings.Shared.AssistantsLink;
      end, LinkStarted, StartLink, StopLink),
    // Rückfragen in der IDE (#2620): solange assistants.questionsInIde an ist.
    TAtlasFeaturePart.When('AssistantQuestions',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasAssistantsShellSettings.Current.AssistantsQuestionsInIde;
      end, QuestionsStarted, StartQuestions, StopQuestions),
    // KI-Protokoll (#2049): solange assistants.log an ist.
    TAtlasFeaturePart.When('AssistantLog',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasAssistantsShellSettings.Current.AssistantsLog;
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
  Result := GAccess.Paused;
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
  TAtlasFrameDock.ThemeIfAny(GLogDock);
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
  Result.Mention := TAtlasGuard.Wrap(TAtlasFeature.Server, MentionRun);
  Result.MentionVisible := MentionVisible;
  Result.ApplySettings := ApplyPartSettings;
  Result.ThemeChanged := ThemeChanged;
  Result.BuildEvaluated := BuildEvaluated;
  Result.Texts := ModuleTexts;
end;

procedure AttachParts(const AAccess: IAtlasAccessParts);
begin
  GAccess := AAccess;
  if AAccess = nil then
  begin
    GScope := nil;
  end;
end;

end.
