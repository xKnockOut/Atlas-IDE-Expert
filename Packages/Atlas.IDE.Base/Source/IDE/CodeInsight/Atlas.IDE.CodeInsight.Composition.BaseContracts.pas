unit Atlas.IDE.CodeInsight.Composition.BaseContracts;

// Verträge von Base für die Editor-Funktionen (#2929) anmelden: die Einstellungen als IAtlasPluginSettings, die
// gezeichneten Elemente als IAtlasEditorElements und die Änderungen am Code als IAtlasCodeEdits.
// Atlas.IDE.CodeInsight.Composition.IdeAdapters ruft ProvideBaseContracts ab der Unit-Initialisierung und
// RevokeBaseContracts nach dem Abbau der Editor-Funktionen.

interface

/// <summary>IAtlasPluginSettings, IAtlasEditorElements und IAtlasCodeEdits in der Registry anmelden; mehrfacher
/// Aufruf schadet nicht.</summary>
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
  Atlas.IDE.CodeInsight.Adapters.PluginSettings,
  Atlas.IDE.CodeInsight.Adapters.EditorElements,
  Atlas.IDE.CodeInsight.Adapters.CodeEdits;

var
  /// <summary>Anmeldung von IAtlasPluginSettings bis RevokeBaseContracts.</summary>
  GPluginSettings: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasEditorElements bis RevokeBaseContracts.</summary>
  GEditorElements: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasCodeEdits bis RevokeBaseContracts.</summary>
  GCodeEdits: IAtlasRegistration;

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
end;

procedure RevokeBaseContracts;
begin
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
