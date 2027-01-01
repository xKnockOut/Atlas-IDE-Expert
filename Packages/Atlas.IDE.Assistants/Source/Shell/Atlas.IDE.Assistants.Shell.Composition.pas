/// <summary>Modul KI-Assistenten (#1888): meldet das Modul an und stellt seine Teile bereit.</summary>
/// <remarks>
/// Meldet in der Initialisierung das Modul „atlas.assistants“ (Modulschalter
/// assistants) bei der Registry von Base an und stellt über dessen Scope
/// bereit, was Atlas.IDE.Assistants.Shell.Parts und Shell.Debug erzeugen:
/// - Teil „AssistantBuilds“: Eingang des MCP-Werkzeugs build_project (#261);
///   gebaut wird über IAtlasBuildRequests des Moduls Build-Pipeline, das der
///   Eingang bei jedem Auftrag neu in der Registry sucht (Regel 2). Nur im
///   normalen Start und solange compiler.mcpBuild an ist.
/// - Teil „AssistantEdits“: Eingang für Änderungen an offenen Dateien (#397),
///   solange assistants.edit an ist; Änderungen an ungespeicherten Dateien
///   wartet er mit assistants.editHoldModified auf den Menschen (#2605).
/// - Teil „AssistantQuestions“: Eingang des MCP-Werkzeugs ask_user (#2620) mit
///   dem Fenster „KI-Assistent fragt“, solange assistants.questionsInIde an ist.
/// - Teil „AssistantLog“: Fenster „Atlas-KI-Protokoll“ (#2049) samt Befehl, solange
///   assistants.log an ist. Das Protokoll selbst gehört dem Modul wie die
///   Aktivität; ausgeschaltet nimmt es nichts an und hält nichts.
/// - Teil „AiGhostText“: Schattentext vom KI-Anbieter (#1922), solange
///   assistants.inlineSuggestions an ist (Atlas.IDE.Assistants.Shell.HostAdapters).
/// - Teil „AssistantDebug“: Eingang der MCP-Werkzeuge debug_* (#1874); ausgeführt
///   wird über IAtlasDebugControl des Moduls Debugger, das der Eingang bei jedem
///   Auftrag neu in der Registry sucht (Regel 2). Nur im normalen Start und
///   solange debug.mcp an ist; Rechte aus debug.mcp.sideEffects, .modify, .attach.
///   Dazu die Leiste „KI-Assistent debuggt“ im Editor (debug.mcp.banner); in
///   Atlas.IDE.Assistants.Shell.Debug.
/// - Teil „AssistantBanner“: Feld „KI-Assistent aktiv“ im Statusfeld mit Pause
///   für KI-Assistenten (#1906), solange assistants.banner an ist.
/// - den Befehl „Pause für KI-Assistenten“ in der Palette (#1906).
/// - Teil „AssistantContext“: Zustand der IDE für get_ide_context (#2050),
///   solange assistants.context an ist; den letzten Build bekommt er über
///   IAtlasBuildVerdictListener.
/// - die Abschnitte der Features Access (mit dem Modulschalter) und Ai im Optionsdialog und den Haken für die
///   Schlüssel der KI-Anbieter, „Verbindung testen“ und „Modelle abrufen“
///   (#2056, in Atlas.IDE.Assistants.Shell.AiKeys, ab der Anmeldung).
/// - Teil „AssistantLink“: RAD Studio als verbundene IDE für Kommandozeilen-Assistenten (#2377), solange
///   assistants.link an ist (WebSocket nur auf 127.0.0.1, Lock-Datei, Statusfeld „Assistent verbunden“); dazu der
///   Befehl „Auswahl an den Assistenten“ mit Taste (assistants.link.mentionKey) und Eintrag im Kontextmenü des
///   Editors, sichtbar nur mit verbundenem Assistenten.
/// - Text für einfache Aufgaben anderer Module (IAtlasAiText, #2462): vom eigenen Anbieter oder einem Anbieter der
///   IDE (Smart CodeInsight, #2744) nach assistants.textSource; ab der Anmeldung.
/// - Teil „AiIdePlugin“: der eigene Anbieter als „Atlas (…)“ bei Smart CodeInsight der IDE (#2745), solange
///   assistants.registerInIde an und ein eigener Anbieter eingerichtet ist.
/// - Befehl „Anweisungen für KI-Assistenten aktualisieren“ samt Hinweis nach dem Speichern der atlas.json (#2615,
///   Atlas.IDE.Assistants.Instructions.Adapters.Command).
/// - Randmarken an Zeilen, die ein Assistent geändert hat (#2616, Schicht der Rinne und Hörer aufs Speichern,
///   Atlas.IDE.Assistants.Shell.Marks), solange assistants.edit und assistants.editMarks an sind. Die
///   Nummern der Assistenten dieser Sitzung teilen KI-Protokoll und Randmarken: gleiche
///   Farbe je Sitzung.
/// Was KI-Assistenten gerade tun und ob sie pausiert sind
/// (IAtlasAccessParts), gehört dem Modul und lebt von der Anmeldung bis
/// nach dem Abmelden: Die Pause bleibt so über das Neustarten einzelner Teile
/// hinweg stehen.
/// Die Liste der offenen und ungespeicherten Dateien (DirtyExport) bleibt in
/// Base: Sie schützt Dateien auch dann vor dem Überschreiben, wenn das Modul
/// fehlt. Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt
/// die Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
/// Modulklasse, Befehle, Menü und Taste stehen in Atlas.IDE.Assistants.Adapters.Module, Start und Stopp der Teile
/// in Atlas.IDE.Assistants.Shell.Parts.
/// Die Teile haben keine eigenen Zeitgeber: Je laufendem Teil ruft ein TAtlasAssistantsTick (Shell.Ticks) dessen Tick;
/// was sie von der IDE brauchen, bekommen sie als Dienste-Record aus Atlas.IDE.Assistants.Shell.IdeAccess.</remarks>
unit Atlas.IDE.Assistants.Shell.Composition;

interface

implementation

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Assistants.Ai.Contract.Services,
  Atlas.IDE.Assistants.Ai.Providers.Services,
  Atlas.IDE.Assistants.Shell.Activity,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Access.Providers.Parts,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Assistants.Shell.Marks,
  Atlas.IDE.Assistants.Core.IdeState,
  Atlas.IDE.Assistants.Shell.IdeAccess,
  Atlas.IDE.Assistants.Shell.HostAdapters,
  Atlas.IDE.Assistants.Shell.AiKeys,
  Atlas.IDE.Assistants.Instructions.Adapters.Command,
  Atlas.IDE.Assistants.Shell.Settings,
  Atlas.IDE.Assistants.Access.Hosting.SettingsSection,
  Atlas.IDE.Assistants.Ai.Hosting.SettingsSection,
  Atlas.IDE.Assistants.Adapters.Module,
  Atlas.IDE.Assistants.Shell.Parts,
  Atlas.IDE.Assistants.Shell.Texts;

var
  GScope: IAtlasModuleScope;
  GAccess: IAtlasAccessParts;
  GAi: IAtlasAiServices;

function ModuleScope: IAtlasModuleScope;
begin
  Result := GScope;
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
  mAiText: IAtlasAiText;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasAssistantsModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  // Das Protokoll bleibt ausgeschaltet, bis der Teil „AssistantLog“ startet.
  GAccess := TAtlasAccessParts.Create(TAtlasAssistantsIdeState.MethodAt);
  AttachParts(GAccess);
  mModule := TAtlasAssistantsModule.Create(TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.ModuleName),
    ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GAi := TAtlasAiServices.Create;
  GAi.OwnSettings(GScope);
  GScope.Own(TAtlasAssistantsShellSettings.AddRule);
  // Letzter Build für den IDE-Zustand (#2050).
  GScope.Provide(IAtlasBuildVerdictListener, mModule as IAtlasBuildVerdictListener);
  // Vor den Teilen: „AiIdePlugin“ fragt beim Bereitstellen, ob ein eigener Anbieter eingerichtet ist (#3926).
  mAiText := StartAiText(GAi);
  for mPart in Parts(GScope) do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  // „Auswahl an den Assistenten“ (#2377) im Kontextmenü und als Taste.
  GScope.Provide(IAtlasMenuSource, mModule as IAtlasMenuSource);
  GScope.Provide(IAtlasKeySource, mModule as IAtlasKeySource);
  ProvideAssistantActivity(GScope, ModuleHooks.ShowLog, LogActivity);
  // KI-Protokoll (#2049): früh bei der IDE anmelden, damit der Desktop das Fenster wiederherstellt.
  PrepareLog;
  // Modulschalter im Optionsdialog ab der Anmeldung, damit sich das Modul auch ausgeschaltet einstellen lässt.
  StartAiProbe(GAi);
  // Text für andere Module (Zusammenfassen im Tracker, #2462); wer fragt, filtert nach aktiven Modulen.
  GScope.Provide(IAtlasAiText, mAiText);
  // Reihenfolge der Anmeldung = Reihenfolge der Zeilen auf der Seite: Modulschalter zuerst.
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasAssistantsAccessSection);
  TAtlasSettingsSectionAdapter.ProvideFrom(GScope,
    function: TAtlasOptionsSection
    begin
      Result := TAtlasAssistantsAiSection.Create(AiKeyHooks());
    end);
  // Anweisungsdateien für KI-Assistenten (#2615): Befehl, Menüeintrag und Hinweis nach dem Speichern.
  mInstructions := TAtlasIdeInstructions.Create(ModuleScope, TAtlasAssistantsIdeAccess.InstructionsServices) as
    IAtlasCommandSource;
  GScope.Provide(IAtlasCommandSource, mInstructions);
  GScope.Provide(IAtlasMenuSource, mInstructions);
  GScope.Provide(IAtlasFollowsSaves, mInstructions);
  // Nummern und Farben der Assistenten für Protokoll und Randmarken geänderter Zeilen (#2616).
  StartMarks(GScope, GAccess.Marks);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasAssistantsModule.cModuleId, HInstance,
    procedure
    begin
      StopAiProbe;
      StopAiText;
      ReleaseLog;
    end);
  // Erst nach dem Stoppen aller Teile: Eingänge und Anzeige halten Pause und Protokoll bis dahin.
  AttachParts(nil);
  GAi := nil;
  StopMarks;
  GAccess := nil;
end;

initialization
  TAtlasModuleHost.Load(TAtlasAssistantsModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasAssistantsModule.cModuleId, HInstance, UnregisterModule);

end.
