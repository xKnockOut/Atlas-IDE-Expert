/// <summary>Einstellungen des Moduls Tests bei Base anmelden: Abschnitte im Optionsdialog und Grenzen der
/// Werte.</summary>
/// <remarks>
/// Teil der Composition, ausgegliedert, damit deren uses-Klausel klein bleibt. Die Abschnitte gelten ab der Anmeldung,
/// damit sich das Modul auch ausgeschaltet einstellen lässt.
/// </remarks>
unit Atlas.IDE.Tests.Shell.SettingsParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Meldet Abschnitte und Grenzen über AScope an; sie gelten, bis das Modul geht.</summary>
procedure ProvideSettings(const AScope: IAtlasModuleScope);
/// <summary>Leckprüfung zum Einrichten anbieten (tests.leakSetup)?</summary>
function LeakSetupWanted: Boolean;

implementation

uses
  Atlas.IDE.Tests.Shell.Settings,
  Atlas.IDE.Tests.Shell.SettingsSection,
  Atlas.IDE.Tests.Testing.Internals.Settings;

procedure ProvideSettings(const AScope: IAtlasModuleScope);
begin
  AScope.Own(TAtlasTestingSettings.AddRule);
  TAtlasTestsCompilerSection.ProvideIn(AScope);
  TAtlasTestsDebugSection.ProvideIn(AScope);
  TAtlasTestsEditorSection.ProvideIn(AScope);
end;

function LeakSetupWanted: Boolean;
begin
  Result := TAtlasTestsShellSettings.Current.TestsLeakSetup;
end;

end.
