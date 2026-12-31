/// <summary>Teil der Kompositionswurzel, der die Einstellungen von Base für die Module anmeldet.</summary>
/// <remarks>
/// Optionsseiten (IAtlasSettingsPages), atlas.json des Projekts (IAtlasProjectSettings) und AtlasServer.exe als
/// Kommandozeilenprogramm (IAtlasServerProgram): reicht den Adaptern die Aufrufe des Hostings der Einstellungen herein.
/// Atlas.IDE.Base.Shell.Composition.BaseContracts ruft ProvideSettingsContracts und nimmt die Anmeldungen
/// zurück.</remarks>
unit Atlas.IDE.Base.Shell.Composition.SettingsContracts;

interface

uses
  Atlas.Plugin.Registration.Contract;

/// <summary>Die Verträge in der Registry anmelden; der Aufrufer nimmt sie rückwärts zurück.</summary>
function ProvideSettingsContracts: TArray<IAtlasRegistration>;

implementation

uses
  Atlas.IDE.Base.Foundation.ProjectSettings,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Base.Foundation.SettingsPages,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Adapters.ProjectSettings,
  Atlas.IDE.Base.Adapters.ServerProgram,
  Atlas.IDE.Base.Adapters.SettingsPages,
  Atlas.IDE.Base.Settings.Hosting.ModuleNodes,
  Atlas.IDE.Base.Settings.Hosting.Options,
  Atlas.IDE.Base.Settings.Hosting.OptionsDialog,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.IDE.Base.Settings.Hosting.ServerActions,
  Atlas.IDE.Base.Settings.Hosting.ServerTool,
  Atlas.IDE.Base.Settings.Hosting.Texts;

/// <summary>Aufrufe des Optionsdialogs.</summary>
function PagesHooks: TAtlasSettingsPagesHooks;
begin
  Result.ShowSetting :=
    procedure(const AKey, AArgument: string)
    begin
      TAtlasOptionsRegistration.ShowSetting(AKey, AArgument);
    end;
  Result.ShowVcsServer :=
    procedure(const AFolder: string)
    begin
      TAtlasOptionsRegistration.ShowVcsServer(AFolder);
    end;
  Result.ShowIdePage :=
    function(const AName: string): Boolean
    begin
      Result := TAtlasIdeOptionsDialog.ShowPage(AName);
    end;
  Result.ShowModulePage :=
    function(const AName: string): Boolean
    begin
      Result := TAtlasIdeOptionsDialog.SelectNode([
        TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsModulesNode), TAtlasModuleNodes.NameOfSwitch(AName)]);
    end;
end;

/// <summary>Aufrufe der Einstellungsdateien.</summary>
function ProjectHooks: TAtlasProjectSettingsHooks;
begin
  Result.FileName :=
    function: string
    begin
      Result := TAtlasProjectSettings.SettingsFile;
    end;
  Result.Text :=
    function: string
    var
      mHasBom: Boolean;
    begin
      Result := TAtlasProjectSettings.ReadText(TAtlasProjectSettings.SettingsFile, mHasBom);
    end;
  Result.WriteValue :=
    function(const APath, AJson: string): Boolean
    begin
      Result := TAtlasProjectSettings.WriteValue(APath, AJson);
    end;
  Result.Edit :=
    procedure
    begin
      TAtlasProjectSettings.Execute;
    end;
  Result.EditGlobal :=
    procedure
    begin
      TAtlasProjectSettings.ExecuteGlobal;
    end;
  Result.ShowRule :=
    procedure(const ARuleId: string)
    begin
      TAtlasProjectSettings.ShowRule(ARuleId);
    end;
end;

/// <summary>Pfad und Aufruf von AtlasServer.exe.</summary>
function ProgramHooks: TAtlasServerProgramHooks;
begin
  Result.Path :=
    function: string
    begin
      Result := '';
      if Assigned(TAtlasIdeServerActions.ServerPath) then
      begin
        Result := TAtlasIdeServerActions.ServerPath();
      end;
    end;
  Result.Run :=
    function(const AArguments: string; out AOutput: string): string
    begin
      Result := TAtlasIdeServerActions.RunTool(AArguments, TAtlasServerTool.cCheckTimeoutMs, AOutput);
    end;
end;

function ProvideSettingsContracts: TArray<IAtlasRegistration>;
begin
  Result := [
    AtlasModuleRegistry.Provide(IAtlasSettingsPages,
      TAtlasIdeSettingsPages.Create(PagesHooks) as IAtlasSettingsPages),
    AtlasModuleRegistry.Provide(IAtlasProjectSettings,
      TAtlasIdeProjectSettings.Create(ProjectHooks) as IAtlasProjectSettings),
    AtlasModuleRegistry.Provide(IAtlasServerProgram,
      TAtlasIdeServerProgram.Create(ProgramHooks) as IAtlasServerProgram)];
end;

end.
