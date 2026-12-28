/// <summary>Einstellungen des Plugins, Bereich „Units suchen“ (unitSearch.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich „Units suchen“ (unitSearch.*, #777): Felder, Vorgaben, Grenzen, Lesen und
/// Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.Values) reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Editor.UnitSearch;

interface

uses
  Atlas.Plugin.Settings.Exchange;

type
  /// <summary>Plugin-Einstellungen: Units suchen (unitSearch.*).</summary>
  TAtlasPluginUnitSearchSettings = record
    /// <summary>Hauptschalter für das Fenster „Units suchen“ (#777, unitSearch.enabled); Vorgabe an.</summary>
    UnitSearchEnabled: Boolean;
    /// <summary>Strg+F12 und Ansicht › Units öffnen das Atlas-Fenster statt des IDE-Dialogs (#777,
    /// unitSearch.replaceIdeDialog); Vorgabe an.</summary>
    UnitSearchReplaceIdeDialog: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginUnitSearchSettings; static;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

{ TAtlasPluginUnitSearchSettings }

class function TAtlasPluginUnitSearchSettings.Defaults: TAtlasPluginUnitSearchSettings;
begin
  Result.UnitSearchEnabled := True;
  Result.UnitSearchReplaceIdeDialog := True;
end;

procedure TAtlasPluginUnitSearchSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('UnitSearchEnabled', UnitSearchEnabled);
  AIo.Flag('UnitSearchReplaceIdeDialog', UnitSearchReplaceIdeDialog);
end;

end.
