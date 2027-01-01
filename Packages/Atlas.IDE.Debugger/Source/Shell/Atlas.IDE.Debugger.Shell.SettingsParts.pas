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
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.SettingsSection,
  Atlas.IDE.Debugger.Debug.Providers.EventLog,
  Atlas.IDE.Debugger.Debug.Providers.Visualizers;

procedure ProvideSettings(const AScope: IAtlasModuleScope);
var
  mEventLog: IAtlasDebugEventLogLogic;
  mVisualizers: IAtlasDebugVisualizersLogic;
begin
  mVisualizers := TAtlasDebugVisualizersLogic.Create;
  AScope.Own(mVisualizers.AddSettingsRule);
  AScope.Own(TAtlasDebuggerSettings.AddRule);
  mEventLog := TAtlasDebugEventLogLogic.Create;
  TAtlasSettingsSectionAdapter.ProvideFrom(AScope,
    function: TAtlasOptionsSection
    begin
      Result := TAtlasDebugSettingsSection.Create(mEventLog);
    end);
end;

end.
