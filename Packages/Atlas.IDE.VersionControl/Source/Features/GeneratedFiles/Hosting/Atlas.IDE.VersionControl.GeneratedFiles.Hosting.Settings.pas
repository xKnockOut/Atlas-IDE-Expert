/// <summary>Einstellungen zu erzeugten Dateien, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Erzeugte Dateien.</summary>
  TAtlasGeneratedFilesValues = record
    /// <summary>Leiste im Editor über erzeugten Dateien (#3855, vcs.generatedFiles). Persönlich (Registry).</summary>
    VcsGeneratedFiles: Boolean;
  end;

  /// <summary>Zugang zu TAtlasGeneratedFilesValues.</summary>
  TAtlasGeneratedFilesSettings = class(TAtlasModuleSettings<TAtlasGeneratedFilesValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasGeneratedFilesValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasGeneratedFilesSettings }

class procedure TAtlasGeneratedFilesSettings.Exchange(
  var AValues: TAtlasGeneratedFilesValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('VcsGeneratedFiles', AValues.VcsGeneratedFiles);
end;

end.
