unit Atlas.IDE.Base.Shell.Composition.BaseContracts;

// Verträge von Base für die Editor-Funktionen (#2929) anmelden: die Einstellungen als Quelle von TAtlasSettings
// (Atlas.Plugin.Settings.Access, #3093), die gezeichneten Elemente als IAtlasEditorElements, die Änderungen am
// Code als IAtlasCodeEdits und die Befehle für Rückgängig, Ergebnisfenster und „Atlas-Prüfung“
// (IAtlasUndoCommands, IAtlasResultsCommands, IAtlasResultsItems, IAtlasProblemsCommands) samt den Befunden der
// Dateien (IAtlasProblemStore), die Sprünge (IAtlasNavigationCommands, IAtlasNavigationWindows), das Kontextmenü
// (IAtlasEditorMenuState), die Änderungsmarken (IAtlasLineChangesLookup) und die Debugwerte
// (IAtlasDebugValueLookup), für alle Module die Dienste des Hosts (IAtlasHostServices, #3093) und den
// Vorschautext im Editor (IAtlasEditorPreviews) und der Verlauf von „Schnell öffnen“ (IAtlasRecentFiles, #2288).
// Atlas.IDE.Base.Shell.Composition.IdeAdapters ruft ProvideBaseContracts ab der Unit-Initialisierung und
// RevokeBaseContracts nach dem Abbau der Editor-Funktionen.

interface

/// <summary>Die Verträge in der Registry anmelden; mehrfacher Aufruf schadet nicht.</summary>
procedure ProvideBaseContracts;
/// <summary>Die Anmeldungen rückwärts zurücknehmen.</summary>
procedure RevokeBaseContracts;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.HostServices,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Base.Foundation.EditorPreview,
  Atlas.IDE.Base.Foundation.ModuleContributions,
  Atlas.IDE.Base.Foundation.RecentFiles,
  Atlas.IDE.Base.Adapters.ModuleContributions,
  Atlas.IDE.Base.Shell.Adapters.EditorPreview,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.StructureSwitch,
  Atlas.IDE.Base.Shell.Adapters.EditorElements,
  Atlas.IDE.Base.Shell.Adapters.CodeEdits,
  Atlas.IDE.Base.Shell.Adapters.ResultsItems,
  Atlas.IDE.Base.Shell.Adapters.Workbench,
  Atlas.IDE.Base.Shell.Adapters.HostServices,
  Atlas.IDE.Base.Shell.Adapters.RecentFiles,
  Atlas.IDE.Base.Shell.Composition.Commands;

var
  /// <summary>Anmeldung von IAtlasEditorElements bis RevokeBaseContracts.</summary>
  GEditorElements: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasCodeEdits bis RevokeBaseContracts.</summary>
  GCodeEdits: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasEditorPreviews bis RevokeBaseContracts.</summary>
  GEditorPreviews: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasModuleContributions bis RevokeBaseContracts.</summary>
  GModuleContributions: IAtlasRegistration;
  /// <summary>Anmeldungen der Befehle (Rückgängig, Ergebnisfenster, Prüfung) bis RevokeBaseContracts.</summary>
  GCommands: TArray<IAtlasRegistration>;

/// <summary>Registry von Base für IAtlasModuleContributions; bei jedem Aufruf neu gelesen.</summary>
function RegistrySource: TFunc<IAtlasModuleRegistry>;
begin
  Result :=
    function: IAtlasModuleRegistry
    begin
      Result := AtlasModuleRegistry;
    end;
end;

/// <summary>Schnellschalter für die Quelle von TAtlasSettings: Sitzungswerte, Beschriftung, Abgleich mit der IDE.
/// </summary>
procedure AddSessionAccess(var ASource: TAtlasSettingsSource);
begin
  ASource.SessionValue :=
    function(const AKey: string; out AValue: Boolean): Boolean
    begin
      AValue := False;
      Result := TAtlasIdeSettings.Session.TryGet(AKey, AValue);
    end;
  ASource.PutSessionValue :=
    procedure(AKey: string; AValue: Boolean)
    var
      mSession: TAtlasToggleSession;
    begin
      mSession := TAtlasIdeSettings.Session;
      mSession.Put(AKey, AValue);
      TAtlasIdeSettings.SetSession(mSession);
    end;
  ASource.DropSessionValue :=
    procedure(AKey: string)
    var
      mSession: TAtlasToggleSession;
    begin
      mSession := TAtlasIdeSettings.Session;
      mSession.Drop(AKey);
      TAtlasIdeSettings.SetSession(mSession);
    end;
  ASource.ToggleCaption :=
    function(AKey: string): string
    var
      mToggle: TAtlasQuickToggle;
    begin
      Result := '';
      if TAtlasQuickToggles.Find(TAtlasIdeSettings.QuickToggles, AKey, mToggle) then
      begin
        Result := mToggle.Caption;
      end;
    end;
  ASource.SyncIde :=
    procedure
    begin
      TAtlasIdeStructureSwitch.Sync;
    end;
end;

/// <summary>Quelle von TAtlasSettings über TAtlasIdeSettings: So lesen die Module die Einstellungen, ohne
/// Atlas.IDE.Base.Core.Settings einzubinden.</summary>
function IdeSettingsSource: TAtlasSettingsSource;
begin
  Result := Default(TAtlasSettingsSource);
  Result.Current :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasIdeSettings.Current;
    end;
  Result.Stored :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasIdeSettings.Stored;
    end;
  Result.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      TAtlasIdeSettings.Update(ASettings);
    end;
  Result.Revision :=
    function: Cardinal
    begin
      Result := TAtlasIdeSettings.Revision;
    end;
  AddSessionAccess(Result);
end;

procedure ProvideBaseContracts;
begin
  if not Assigned(TAtlasSettings.Source.Current) then
  begin
    TAtlasSettings.Use(IdeSettingsSource);
  end;
  if GEditorElements = nil then
  begin
    GEditorElements := AtlasModuleRegistry.Provide(IAtlasEditorElements,
      TAtlasIdeEditorElements.Create as IAtlasEditorElements);
  end;
  if GCodeEdits = nil then
  begin
    GCodeEdits := AtlasModuleRegistry.Provide(IAtlasCodeEdits, TAtlasIdeCodeEdits.Create as IAtlasCodeEdits);
  end;
  if GEditorPreviews = nil then
  begin
    GEditorPreviews := AtlasModuleRegistry.Provide(IAtlasEditorPreviews,
      TAtlasEditorPreviews.Create as IAtlasEditorPreviews);
  end;
  if GModuleContributions = nil then
  begin
    GModuleContributions := AtlasModuleRegistry.Provide(IAtlasModuleContributions,
      TAtlasModuleContributionsAdapter.Create(RegistrySource()) as IAtlasModuleContributions);
  end;
  if GCommands = nil then
  begin
    GCommands := [
      AtlasModuleRegistry.Provide(IAtlasUndoCommands, TAtlasIdeUndoCommands.Create as IAtlasUndoCommands),
      AtlasModuleRegistry.Provide(IAtlasResultsCommands, TAtlasIdeResultsCommands.Create as IAtlasResultsCommands),
      AtlasModuleRegistry.Provide(IAtlasResultsItems, TAtlasIdeResultsItems.Create as IAtlasResultsItems),
      AtlasModuleRegistry.Provide(IAtlasHostServices, TAtlasIdeHostServices.Create as IAtlasHostServices),
      AtlasModuleRegistry.Provide(IAtlasProblemsCommands,
        TAtlasIdeProblemsCommands.Create as IAtlasProblemsCommands),
      AtlasModuleRegistry.Provide(IAtlasProblemStore, TAtlasIdeProblemStore.Create as IAtlasProblemStore),
      AtlasModuleRegistry.Provide(IAtlasNavigationCommands,
        TAtlasIdeNavigationCommands.Create as IAtlasNavigationCommands),
      AtlasModuleRegistry.Provide(IAtlasNavigationWindows,
        TAtlasIdeNavigationWindows.Create as IAtlasNavigationWindows),
      AtlasModuleRegistry.Provide(IAtlasEditorMenuState, TAtlasIdeEditorMenuState.Create as IAtlasEditorMenuState),
      AtlasModuleRegistry.Provide(IAtlasLineChangesLookup,
        TAtlasIdeLineChangesLookup.Create as IAtlasLineChangesLookup),
      AtlasModuleRegistry.Provide(IAtlasDebugValueLookup, TAtlasIdeDebugValueLookup.Create as IAtlasDebugValueLookup),
      AtlasModuleRegistry.Provide(IAtlasRecentFiles, TAtlasIdeRecentFiles.Create as IAtlasRecentFiles)];
  end;
  // Dienste der Befehle und die Verträge Tasten/F1 (#3093) brauchen IAtlasModuleContributions von oben.
  InstallCommandsServices;
end;

procedure RevokeBaseContracts;
var
  mIndex: Integer;
begin
  RevokeCommandsServices;
  for mIndex := High(GCommands) downto 0 do
  begin
    GCommands[mIndex].Revoke;
  end;
  GCommands := nil;
  if GModuleContributions <> nil then
  begin
    GModuleContributions.Revoke;
    GModuleContributions := nil;
  end;
  if GEditorPreviews <> nil then
  begin
    GEditorPreviews.Revoke;
    GEditorPreviews := nil;
  end;
  if GCodeEdits <> nil then
  begin
    GCodeEdits.Revoke;
    GCodeEdits := nil;
  end;
  if GEditorElements <> nil then
  begin
    GEditorElements.Revoke;
    GEditorElements := nil;
  end;
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
end;

end.
