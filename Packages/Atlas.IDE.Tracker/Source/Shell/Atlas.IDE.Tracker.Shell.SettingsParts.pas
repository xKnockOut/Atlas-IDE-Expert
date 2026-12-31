/// <summary>Einstellungen des Moduls Tracker bei Base anmelden: Abschnitte im Optionsdialog und Grenzen der
/// Werte.</summary>
/// <remarks>
/// Teil der Composition, ausgegliedert, damit deren uses-Klausel klein bleibt. Die Abschnitte gelten ab der Anmeldung,
/// damit sich das Modul auch ausgeschaltet einstellen lässt.
/// </remarks>
unit Atlas.IDE.Tracker.Shell.SettingsParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Meldet Abschnitte und Grenzen über AScope an; sie gelten, bis das Modul geht.</summary>
procedure ProvideSettings(const AScope: IAtlasModuleScope);

implementation

uses
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Tracker.Issues.Hosting.Settings,
  Atlas.IDE.Tracker.Shell.SettingsProvider,
  Atlas.IDE.Tracker.Issues.Contract.Settings,
  Atlas.IDE.Tracker.Issues.Providers.Settings;

/// <summary>Abschnitt „Issue-Tracker“ einer Optionsseite.</summary>
function NewTrackerSection: IAtlasSettingsSection;
begin
  Result := TAtlasIdeTrackerSettings.NewSection;
end;

/// <summary>Unterpunkt „Versionsverwaltung“ einer Optionsseite; nil ohne sie.</summary>
function NewBranchSection: IAtlasSettingsSection;
begin
  Result := TAtlasIdeTrackerBranchSettings.NewSection;
end;

procedure ProvideSettings(const AScope: IAtlasModuleScope);
begin
  AScope.Own((TAtlasIssuesSettingsAccess.Create as IAtlasIssuesSettings).AddRule);
  AScope.Own(TAtlasIssueLinksSettings.AddRule);
  AScope.Provide(IAtlasSettingsSectionProvider,
    TAtlasSettingsSectionSource.Create(NewTrackerSection) as IAtlasSettingsSectionProvider);
  AScope.Provide(IAtlasSettingsSectionProvider,
    TAtlasSettingsSectionSource.Create(NewBranchSection) as IAtlasSettingsSectionProvider);
end;

end.
