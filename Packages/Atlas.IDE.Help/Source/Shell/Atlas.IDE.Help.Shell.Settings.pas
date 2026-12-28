/// <summary>Einstellungen der Hilfe, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Help.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Hilfe.</summary>
  TAtlasHelpShellValues = record
    /// <summary>Quelle der Hilfe (#1886, help.source): cHelpSourceOnline oder cHelpSourceLocal.</summary>
    HelpSource: string;
  end;

  /// <summary>Zugang zu TAtlasHelpShellValues.</summary>
  TAtlasHelpShellSettings = class(TAtlasModuleSettings<TAtlasHelpShellValues>)
  public const
    /// <summary>Werte von help.source (#1886): GitHub-Doku des installierten Versionstags bzw. lokale HTML-Seiten.
    /// </summary>
    cHelpSourceOnline = 'online';
    cHelpSourceLocal = 'local';
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasHelpShellValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasHelpShellValues); override;
  end;

implementation

{ TAtlasHelpShellSettings }

class procedure TAtlasHelpShellSettings.Exchange(var AValues: TAtlasHelpShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('HelpSource', AValues.HelpSource);
end;

class procedure TAtlasHelpShellSettings.Normalize(var AValues: TAtlasHelpShellValues);
begin
  AValues.HelpSource := Choice(AValues.HelpSource, [cHelpSourceOnline, cHelpSourceLocal]);
end;

end.
