/// <summary>Abschnitte des Moduls Analyse im Optionsdialog bei Base anmelden.</summary>
/// <remarks>Teil der Composition, ausgegliedert, damit deren uses-Klausel klein bleibt (#1456). Die Abschnitte gelten
/// ab der Anmeldung, damit sich das Modul auch ausgeschaltet einstellen lässt.</remarks>
unit Atlas.IDE.Analysis.Shell.SettingsParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Meldet die Abschnitte über AScope an; die Reihenfolge ist die der Zeilen auf der Seite.</summary>
procedure ProvideSettings(const AScope: IAtlasModuleScope);

implementation

uses
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Analysis.Architecture.Hosting.SettingsSection,
  Atlas.IDE.Analysis.Hotspots.Hosting.SettingsSection,
  Atlas.IDE.Analysis.MetricsLens.Hosting.SettingsSection;

procedure ProvideSettings(const AScope: IAtlasModuleScope);
begin
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasArchitectureSettingsSection);
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasHotspotsSettingsSection);
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasMetricsLensSettingsSection);
end;

end.
