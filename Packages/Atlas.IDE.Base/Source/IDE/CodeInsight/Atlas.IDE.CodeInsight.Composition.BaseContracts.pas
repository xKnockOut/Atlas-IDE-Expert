unit Atlas.IDE.CodeInsight.Composition.BaseContracts;

// Verträge von Base für die Editor-Funktionen (#2929) anmelden: die Einstellungen als IAtlasPluginSettings, die
// gezeichneten Elemente als IAtlasEditorElements, die Änderungen am Code als IAtlasCodeEdits und die Befehle für
// Rückgängig, Ergebnisfenster und „Atlas-Prüfung“ (IAtlasUndoCommands, IAtlasResultsCommands,
// IAtlasProblemsCommands) samt den Befunden der Dateien (IAtlasProblemStore), die Sprünge
// (IAtlasNavigationCommands, IAtlasNavigationWindows), das Kontextmenü (IAtlasEditorMenuState), die
// Änderungsmarken (IAtlasLineChangesLookup) und die Debugwerte (IAtlasDebugValueLookup).
// Atlas.IDE.CodeInsight.Composition.IdeAdapters ruft ProvideBaseContracts ab der Unit-Initialisierung und
// RevokeBaseContracts nach dem Abbau der Editor-Funktionen.

interface

/// <summary>Die Verträge in der Registry anmelden; mehrfacher Aufruf schadet nicht.</summary>
procedure ProvideBaseContracts;
/// <summary>Die Anmeldungen rückwärts zurücknehmen.</summary>
procedure RevokeBaseContracts;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.PluginSettings,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.CodeInsight.Adapters.PluginSettings,
  Atlas.IDE.CodeInsight.Adapters.EditorElements,
  Atlas.IDE.CodeInsight.Adapters.CodeEdits,
  Atlas.IDE.CodeInsight.Adapters.Workbench;

var
  /// <summary>Anmeldung von IAtlasPluginSettings bis RevokeBaseContracts.</summary>
  GPluginSettings: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasEditorElements bis RevokeBaseContracts.</summary>
  GEditorElements: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasCodeEdits bis RevokeBaseContracts.</summary>
  GCodeEdits: IAtlasRegistration;
  /// <summary>Anmeldungen der Befehle (Rückgängig, Ergebnisfenster, Prüfung) bis RevokeBaseContracts.</summary>
  GCommands: TArray<IAtlasRegistration>;

procedure ProvideBaseContracts;
begin
  if GPluginSettings = nil then
  begin
    GPluginSettings := AtlasModuleRegistry.Provide(IAtlasPluginSettings,
      TAtlasIdePluginSettings.Create as IAtlasPluginSettings);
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
  if GCommands = nil then
  begin
    GCommands := [
      AtlasModuleRegistry.Provide(IAtlasUndoCommands, TAtlasIdeUndoCommands.Create as IAtlasUndoCommands),
      AtlasModuleRegistry.Provide(IAtlasResultsCommands, TAtlasIdeResultsCommands.Create as IAtlasResultsCommands),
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
      AtlasModuleRegistry.Provide(IAtlasDebugValueLookup, TAtlasIdeDebugValueLookup.Create as IAtlasDebugValueLookup)];
  end;
end;

procedure RevokeBaseContracts;
var
  mIndex: Integer;
begin
  for mIndex := High(GCommands) downto 0 do
  begin
    GCommands[mIndex].Revoke;
  end;
  GCommands := nil;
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
  if GPluginSettings <> nil then
  begin
    GPluginSettings.Revoke;
    GPluginSettings := nil;
  end;
end;

end.
