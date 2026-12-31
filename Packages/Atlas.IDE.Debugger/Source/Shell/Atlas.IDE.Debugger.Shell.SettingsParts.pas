/// <summary>Einstellungen des Moduls Debugger bei Base anmelden: Abschnitte im Optionsdialog und Grenzen der
/// Werte.</summary>
/// <remarks>
/// Teil der Composition, ausgegliedert, damit deren uses-Klausel klein bleibt. Die Abschnitte gelten ab der Anmeldung,
/// damit sich das Modul auch ausgeschaltet einstellen lässt.
/// </remarks>
unit Atlas.IDE.Debugger.Shell.SettingsParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Meldet Abschnitte und Grenzen über AScope an; sie gelten, bis das Modul geht.</summary>
procedure ProvideSettings(const AScope: IAtlasModuleScope);

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Providers.Visualizers,
  Atlas.IDE.Debugger.Shell.SettingsSection;

procedure ProvideSettings(const AScope: IAtlasModuleScope);
var
  mVisualizers: IAtlasDebugVisualizersLogic;
begin
  mVisualizers := TAtlasDebugVisualizersLogic.Create;
  AScope.Own(mVisualizers.AddSettingsRule);
  AScope.Own(TAtlasDebuggerSettings.AddRule);
  TAtlasDebugSettingsSection.ProvideIn(AScope);
end;

end.
