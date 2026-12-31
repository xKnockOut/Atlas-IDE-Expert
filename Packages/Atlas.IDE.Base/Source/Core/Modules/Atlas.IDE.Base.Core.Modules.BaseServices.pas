/// <summary>Verträge, die Base ab der Unit-Initialisierung bereitstellt, für die Shell der Module.</summary>
/// <remarks>
/// Die Shell eines Moduls holt damit die Dienste von Base aus der Registry, ohne ein Feature von Base einzubinden.
/// Jeder Aufruf fragt neu; niemand hebt das Ergebnis über die Laufzeit des Moduls hinaus auf (Regel 3). Base meldet
/// diese Verträge vor dem ersten Modul an und nimmt sie nach dem letzten zurück; fehlt einer, ist das ein Fehler
/// (EAtlasBaseContract). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.Modules.BaseServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CommandUsage,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Base.Foundation.KeyBindings,
  Atlas.IDE.Base.Foundation.ProjectSettings,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Base.Foundation.SettingsPages;

type
  /// <summary>Ein Vertrag von Base fehlt in der Registry.</summary>
  EAtlasBaseContract = class(Exception);

  TAtlasBaseServices = class
  private
    /// <summary>Vertrag AIID nach AItem (eine Interface-Variable dieses Typs); ohne ihn eine Ausnahme mit
    /// AName.</summary>
    class procedure Need(const AIID: TGUID; const AName: string; out AItem); static;
  public
    /// <summary>Optionsseiten öffnen.</summary>
    class function SettingsPages: IAtlasSettingsPages; static;
    /// <summary>atlas.json des aktiven Projekts.</summary>
    class function ProjectSettings: IAtlasProjectSettings; static;
    /// <summary>AtlasServer.exe als Kommandozeilenprogramm.</summary>
    class function ServerProgram: IAtlasServerProgram; static;
    /// <summary>Zählung der Befehle und Zustand der Tipps.</summary>
    class function CommandUsage: IAtlasCommandUsage; static;
    /// <summary>Tasten von Atlas in der IDE.</summary>
    class function KeyBindings: IAtlasKeyBindings; static;
    /// <summary>Lage beim Öffnen der Editormenüs und Tastenkürzel-Tipps.</summary>
    class function EditorMenuState: IAtlasEditorMenuState; static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry;

const
  // Ausnahmetext für Entwickler von Modulen (nie übersetzt).
  cMissing = 'Base stellt %s nicht bereit.'; // german-ok Protokoll

{ TAtlasBaseServices }

class procedure TAtlasBaseServices.Need(const AIID: TGUID; const AName: string; out AItem);
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, AIID, AItem) then
  begin
    raise EAtlasBaseContract.CreateFmt(cMissing, [AName]);
  end;
end;

class function TAtlasBaseServices.SettingsPages: IAtlasSettingsPages;
begin
  Need(IAtlasSettingsPages, 'IAtlasSettingsPages', Result);
end;

class function TAtlasBaseServices.ProjectSettings: IAtlasProjectSettings;
begin
  Need(IAtlasProjectSettings, 'IAtlasProjectSettings', Result);
end;

class function TAtlasBaseServices.ServerProgram: IAtlasServerProgram;
begin
  Need(IAtlasServerProgram, 'IAtlasServerProgram', Result);
end;

class function TAtlasBaseServices.CommandUsage: IAtlasCommandUsage;
begin
  Need(IAtlasCommandUsage, 'IAtlasCommandUsage', Result);
end;

class function TAtlasBaseServices.KeyBindings: IAtlasKeyBindings;
begin
  Need(IAtlasKeyBindings, 'IAtlasKeyBindings', Result);
end;

class function TAtlasBaseServices.EditorMenuState: IAtlasEditorMenuState;
begin
  Need(IAtlasEditorMenuState, 'IAtlasEditorMenuState', Result);
end;

end.
