/// <summary>Einstellungen des Moduls Tracker bei Base anmelden: Abschnitte im Optionsdialog und Grenzen der
/// Werte.</summary>
/// <remarks>
/// Teil der Composition, ausgegliedert, damit deren uses-Klausel klein bleibt. Die Abschnitte gelten ab der Anmeldung,
/// damit sich das Modul auch ausgeschaltet einstellen lässt.
/// </remarks>
unit Atlas.IDE.Tracker.Shell.SettingsParts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract.Settings;

/// <summary>Meldet Abschnitte und Grenzen (die des Features aus ASettings) über AScope an; sie gelten, bis das Modul
/// geht. Den Unterpunkt „Versionsverwaltung“ bekommt eine Optionsseite nur, wenn AVcsProvided True liefert.</summary>
procedure ProvideSettings(const AScope: IAtlasModuleScope; const ASettings: IAtlasIssuesSettings;
  const AVcsProvided: TFunc<Boolean>);

implementation

uses
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Tracker.Issues.Hosting.Settings,
  Atlas.IDE.Tracker.Shell.SettingsBranches,
  Atlas.IDE.Tracker.Shell.SettingsProvider;

procedure ProvideSettings(const AScope: IAtlasModuleScope; const ASettings: IAtlasIssuesSettings;
  const AVcsProvided: TFunc<Boolean>);
var
  mModuleId: string;
begin
  mModuleId := AScope.ModuleId;
  AScope.Own(ASettings.AddRule);
  AScope.Own(TAtlasIssueLinksSettings.AddRule);
  TAtlasSettingsSectionAdapter.ProvideFrom(AScope,
    function: TAtlasOptionsSection
    begin
      Result := TAtlasIdeTrackerSettings.NewSection;
    end);
  // Nicht über ProvideFrom: Ohne Versionsverwaltung gibt es keinen Abschnitt.
  AScope.Provide(IAtlasSettingsSectionProvider, TAtlasSettingsSectionSource.Create(
    function: IAtlasSettingsSection
    begin
      Result := TAtlasIdeTrackerBranchSettings.NewSection(mModuleId, AVcsProvided);
    end) as IAtlasSettingsSectionProvider);
end;

end.
