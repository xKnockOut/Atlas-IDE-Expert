/// <summary>Einstellungen des Moduls Tests bei Base anmelden: Abschnitte im Optionsdialog und Grenzen der
/// Werte.</summary>
/// <remarks>
/// Teil der Composition, ausgegliedert, damit deren uses-Klausel klein bleibt. Die Abschnitte gelten ab der Anmeldung,
/// damit sich das Modul auch ausgeschaltet einstellen lässt.
/// </remarks>
unit Atlas.IDE.Tests.Shell.SettingsParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.Service;

/// <summary>Meldet Abschnitte und die Grenzen des Features ALifetime über AScope an; sie gelten, bis das Modul geht.
/// </summary>
procedure ProvideSettings(const AScope: IAtlasModuleScope; const ALifetime: IAtlasTestsLifetime);
/// <summary>Leckprüfung zum Einrichten anbieten (tests.leakSetup)?</summary>
function LeakSetupWanted: Boolean;

implementation

uses
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Tests.Testing.Hosting.SettingsSection,
  Atlas.IDE.Tests.Shell.Settings;

procedure ProvideSettings(const AScope: IAtlasModuleScope; const ALifetime: IAtlasTestsLifetime);
begin
  AScope.Own(ALifetime.AddSettingsRule);
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasTestsCompilerSection);
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasTestsDebugSection);
  TAtlasSettingsSectionAdapter.ProvideIn(AScope, TAtlasTestsEditorSection);
end;

function LeakSetupWanted: Boolean;
begin
  Result := TAtlasTestsShellSettings.Current.TestsLeakSetup;
end;

end.
