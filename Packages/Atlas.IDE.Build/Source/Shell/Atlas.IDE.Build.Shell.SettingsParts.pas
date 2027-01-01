/// <summary>Einstellungen des Moduls Build bei Base anmelden: Abschnitte im Optionsdialog und Grenzen der
/// Werte.</summary>
/// <remarks>
/// Teil der Composition, ausgegliedert, damit deren uses-Klausel klein bleibt. Die Abschnitte gelten ab der Anmeldung,
/// damit sich das Modul auch ausgeschaltet einstellen lässt.
/// </remarks>
unit Atlas.IDE.Build.Shell.SettingsParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Meldet Abschnitte und Grenzen über AScope an; sie gelten, bis das Modul geht.</summary>
procedure ProvideSettings(const AScope: IAtlasModuleScope);
/// <summary>Compilerschalter anzeigen (build.compilerSwitches)?</summary>
function CompilerSwitchesWanted: Boolean;

implementation

uses
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Settings,
  Atlas.IDE.Build.OpenBuild.Hosting.Settings,
  Atlas.IDE.Build.RunningProgram.Adapters.Participant,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Settings.Hosting.SettingsSection,
  Atlas.IDE.Build.Tasks.Providers.Runner;

procedure ProvideSettings(const AScope: IAtlasModuleScope);
begin
  AScope.Own(TAtlasBuildOnOpenSettings.AddRule);
  AScope.Own(TAtlasRunningProgramParticipant.AddSettingsRule);
  AScope.Own(TAtlasTaskRunner.AddSettingsRule);
  AScope.Own(TAtlasBuildShellSettings.AddRule);
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasBuildSettingsSection);
end;

function CompilerSwitchesWanted: Boolean;
begin
  Result := TAtlasCompilerSwitchesSettings.Current.BuildCompilerSwitches;
end;

end.
