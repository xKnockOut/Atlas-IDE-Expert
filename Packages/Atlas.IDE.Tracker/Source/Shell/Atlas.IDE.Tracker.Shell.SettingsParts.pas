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
  Atlas.IDE.Tracker.Issues.Hosting.Settings,
  Atlas.IDE.Tracker.Issues.Settings,
  Atlas.IDE.Tracker.Shell.SettingsProvider;

procedure ProvideSettings(const AScope: IAtlasModuleScope);
begin
  AScope.Own(TAtlasTrackerIssuesSettings.AddRule);
  AScope.Own(TAtlasIssueLinksSettings.AddRule);
  AScope.Provide(IAtlasSettingsSectionProvider, TAtlasIdeTrackerSettings.Create as IAtlasSettingsSectionProvider);
  AScope.Provide(IAtlasSettingsSectionProvider,
    TAtlasIdeTrackerBranchSettings.Create as IAtlasSettingsSectionProvider);
end;

end.
