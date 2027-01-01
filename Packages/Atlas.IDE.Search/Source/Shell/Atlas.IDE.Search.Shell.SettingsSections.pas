/// <summary>Abschnitte des Moduls Suche im Optionsdialog der IDE anmelden (#1456).</summary>
/// <remarks>„Units suchen“, die Suchleiste (gleiche Seite, darunter) und die Code-Abfragen auf „Allgemein“; die
/// Abschnitte selbst stehen im Hosting ihrer Features.</remarks>
unit Atlas.IDE.Search.Shell.SettingsSections;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Abschnitte über AScope bereitstellen: ab der Anmeldung, damit sich das Modul auch ausgeschaltet einstellen
/// lässt.</summary>
procedure ProvideSettingsSections(const AScope: IAtlasModuleScope);

implementation

uses
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Search.Find.Hosting.SettingsSection,
  Atlas.IDE.Search.Query.Hosting.SettingsSection,
  Atlas.IDE.Search.UnitSearch.Hosting.SettingsSection;

procedure ProvideSettingsSections(const AScope: IAtlasModuleScope);
begin
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasUnitSearchSettingsSection);
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasSearchBarSettingsSection);
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasQuerySettingsSection);
end;

end.
