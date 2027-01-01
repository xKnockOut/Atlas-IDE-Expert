/// <summary>Abschnitt „Issue-Tracker“ für Tests anlegen, ohne Modul und Haken.</summary>
/// <remarks>
/// Tabellen, Umrechnungen und Regeln sind die echten der Providers.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsSection.TestSupport;

interface

uses
  Atlas.IDE.Tracker.Issues.Hosting.SettingsSection;

/// <summary>Neuer Abschnitt; gehört dem Aufrufer bzw. dem Adapter, der ihn übernimmt.</summary>
function NewTrackerSection: TAtlasTrackerSettingsSection;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Providers.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTables,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTexts;

function NewTrackerSection: TAtlasTrackerSettingsSection;
begin
  Result := TAtlasTrackerSettingsSection.Create(TAtlasTrackerSettingsTables.Create as IAtlasTrackerSettingsTables,
    TAtlasTrackerSettingsTexts.Create as IAtlasTrackerSettingsTexts,
    TAtlasTrackerSettingsPlan.Create as IAtlasTrackerSettingsPlan);
end;

end.
