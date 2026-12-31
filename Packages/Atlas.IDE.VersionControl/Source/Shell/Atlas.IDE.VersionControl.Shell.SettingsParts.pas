/// <summary>Einstellungen des Moduls VersionControl bei Base anmelden: Abschnitte im Optionsdialog und Grenzen der
/// Werte.</summary>
/// <remarks>
/// Teil der Composition, ausgegliedert, damit deren uses-Klausel klein bleibt. Die Abschnitte gelten ab der Anmeldung,
/// damit sich das Modul auch ausgeschaltet einstellen lässt.
/// </remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Meldet Abschnitte und Grenzen über AScope an; sie gelten, bis das Modul geht.</summary>
procedure ProvideSettings(const AScope: IAtlasModuleScope);

implementation

uses
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.VersionControl.Branching.Hosting.Settings,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Settings,
  Atlas.IDE.VersionControl.Shell.Settings,
  Atlas.IDE.VersionControl.Shell.SettingsHooks;

procedure ProvideSettings(const AScope: IAtlasModuleScope);
begin
  AScope.Own(TAtlasConflictsSettings.AddRule);
  AScope.Own(TAtlasBranchingSettings.AddRule);
  AScope.Own(TAtlasVersionControlShellSettings.AddRule);
  AScope.Provide(IAtlasSettingsSectionProvider, TAtlasSettingsSectionSource.Create(
    function: IAtlasSettingsSection
    begin
      Result := TAtlasVcsOptions.NewSection;
    end) as IAtlasSettingsSectionProvider);
end;

end.
