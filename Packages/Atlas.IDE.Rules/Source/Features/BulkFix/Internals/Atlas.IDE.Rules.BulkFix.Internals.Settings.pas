/// <summary>Einstellungen der Sammelkorrektur, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Rules.BulkFix.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Sammelkorrektur.</summary>
  TAtlasBulkFixValues = record
    /// <summary>„Alle sicheren Treffer korrigieren …“ im Fenster Atlas-Prüfung (#1352, fix.bulk).</summary>
    FixBulk: Boolean;
    /// <summary>Glühbirne und sichere Korrekturen für Compilermeldungen im Fenster Atlas-Prüfung (#2631,
    /// fix.compilerBulk).</summary>
    FixCompilerBulk: Boolean;
  end;

  /// <summary>Zugang zu TAtlasBulkFixValues.</summary>
  TAtlasBulkFixSettings = class(TAtlasModuleSettings<TAtlasBulkFixValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasBulkFixValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasBulkFixSettings }

class procedure TAtlasBulkFixSettings.Exchange(var AValues: TAtlasBulkFixValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('FixBulk', AValues.FixBulk);
  AIo.Flag('FixCompilerBulk', AValues.FixCompilerBulk);
end;

end.
