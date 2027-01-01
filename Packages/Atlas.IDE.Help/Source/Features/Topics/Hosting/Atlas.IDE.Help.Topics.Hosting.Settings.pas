/// <summary>Einstellungen der Hilfe, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Help.Topics.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Hilfe.</summary>
  TAtlasHelpValues = record
    /// <summary>Quelle der Hilfe (#1886, help.source): cHelpSourceOnline oder cHelpSourceLocal.</summary>
    HelpSource: string;
  end;

  /// <summary>Zugang zu TAtlasHelpValues.</summary>
  TAtlasHelpSettings = class(TAtlasModuleSettings<TAtlasHelpValues>)
  public const
    /// <summary>Werte von help.source (#1886): GitHub-Doku des installierten Versionstags bzw. lokale HTML-Seiten.
    /// </summary>
    cHelpSourceOnline = 'online';
    cHelpSourceLocal = 'local';
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasHelpValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasHelpValues); override;
  end;

implementation

{ TAtlasHelpSettings }

class procedure TAtlasHelpSettings.Exchange(var AValues: TAtlasHelpValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('HelpSource', AValues.HelpSource);
end;

class procedure TAtlasHelpSettings.Normalize(var AValues: TAtlasHelpValues);
begin
  AValues.HelpSource := Choice(AValues.HelpSource, [cHelpSourceOnline, cHelpSourceLocal]);
end;

end.
