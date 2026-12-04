unit Atlas.IDE.Assistants.Shell.Parts;

// Teile der Feature-Tabelle des Moduls KI-Assistenten (#1888), aus Atlas.IDE.Assistants.Shell.Composition gelöst:
// Start und Stopp der Eingänge (Builds, Änderungen, Rückfragen, Debuggen), des KI-Protokolls, der Anzeige
// „KI-Assistent aktiv“ mit Pause, des IDE-Zustands, der Kopplung und der Teile mit KI-Anbieter, dazu ein
// TAtlasAssistantsTick je laufendem Teil. Aktivität und Protokoll gehören der Composition, die sie mit AttachParts
// übergibt; die Modulklasse erreicht die Teile über ModuleHooks. Das KI-Protokoll ist der Eintrag „Assistent“ der
// Aktivitätsleisten (#3055).

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Assistants.Access.Activity,
  Atlas.IDE.Assistants.Access.Log,
  Atlas.IDE.Assistants.Adapters.Module;

/// <summary>Aktivität und Protokoll des Moduls an die Teile; beide gehören der Composition und leben länger als
/// jeder Teil.</summary>
procedure AttachParts(AActivity: TAtlasAssistantsActivity; ALog: TAtlasAssistantsLog);
/// <summary>Teile für die Feature-Tabelle von Base.</summary>
function Parts: TArray<IAtlasFeaturePart>;
/// <summary>Was die Modulklasse von den Teilen braucht.</summary>
function ModuleHooks: TAtlasAssistantsModuleHooks;
/// <summary>Fenster „Atlas-KI-Protokoll“ als Eintrag „Assistent“ der Aktivitätsleisten (#3055), rechts.</summary>
function ActivityItem: IAtlasActivityItem;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Assistants.Access.BuildInbox,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Assistants.Access.BuildIntake,
  Atlas.IDE.Assistants.Access.EditIntake,
  Atlas.IDE.Assistants.Shell.Marks,
  Atlas.IDE.Assistants.Access.QuestionIntake,
  Atlas.IDE.Assistants.Access.Hosting.LogWindow,
  Atlas.IDE.Assistants.Access.Hosting.QuestionDialog,
  Atlas.IDE.Assistants.Access.LogActions,
  Atlas.IDE.Assistants.Shell.IdeAccess,
  Atlas.IDE.Assistants.Shell.Ticks,
  Atlas.Text.IdeContext,
  Atlas.IDE.Assistants.Shell.HostAdapters,
  Atlas.IDE.Assistants.Shell.Debug,
  Atlas.IDE.Assistants.Access.Banner,
  Atlas.IDE.Assistants.Access.Hosting.Texts,
  Atlas.IDE.Assistants.Shell.Texts,
  Atlas.IDE.Assistants.Access.ContextExport,
  Atlas.IDE.Assistants.Access.Link;

var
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
begin
  // Meldungen der Änderungen als Warnung, wie bisher.
  GEditInbox := TAtlasIdeEditInbox.Create(TAtlasAssistantsIdeAccess.EditServices, GActivity, GLog);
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
  GQuestionInbox := TAtlasIdeQuestionInbox.Create(GActivity, GLog, TAtlasQuestionWindow.Factory(),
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
function ActivityItem: IAtlasActivityItem;
const
  cId = 'atlas.assistant';
  /// <summary>Codepunkt „Roboter“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E99A;
  /// <summary>Rechte Leiste unter „Issues“.</summary>
  cOrder = 40;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId,
    TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.ActivityAssistant), cGlyph,
    TAtlasActivitySide.Right, cOrder);
  mParts.IsShown := TAtlasIdeAssistantsLogWindow.Visible;
  mParts.Show := ShowLog;
  mParts.Hide := TAtlasIdeAssistantsLogWindow.Hide;
  mParts.DockTo := TAtlasIdeAssistantsLogWindow.DockTo;
  Result := TAtlasActivityItem.Create(mParts);
end;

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

procedure AttachParts(AActivity: TAtlasAssistantsActivity; ALog: TAtlasAssistantsLog);
begin
  GActivity := AActivity;
  GLog := ALog;
end;

end.
