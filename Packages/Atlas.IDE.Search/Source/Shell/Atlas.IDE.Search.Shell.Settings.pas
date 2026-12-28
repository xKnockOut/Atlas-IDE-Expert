/// <summary>Einstellungen der Suche nach Werten und Bedeutung, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Search.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Suche nach Werten und Bedeutung.</summary>
  TAtlasSearchShellValues = record
    /// <summary>Mit „Wert“ auch Systemfarben gleichen Standardwerts (#2607, search.valueSystemColors). Vorgabe aus.
    /// </summary>
    SearchValueSystemColors: Boolean;
    /// <summary>Suche nach Bedeutung in der Befehlspalette mit „?“ (#2294, search.meaning). Vorgabe an.</summary>
    SearchMeaning: Boolean;
    /// <summary>Befehl „Herkunft einer Ausgabe“ (#2613, search.output). Vorgabe an.</summary>
    SearchOutput: Boolean;
  end;

  /// <summary>Zugang zu TAtlasSearchShellValues.</summary>
  TAtlasSearchShellSettings = class(TAtlasModuleSettings<TAtlasSearchShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasSearchShellValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasSearchShellSettings }

class procedure TAtlasSearchShellSettings.Exchange(
  var AValues: TAtlasSearchShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('SearchValueSystemColors', AValues.SearchValueSystemColors);
  AIo.Flag('SearchMeaning', AValues.SearchMeaning);
  AIo.Flag('SearchOutput', AValues.SearchOutput);
end;

end.
