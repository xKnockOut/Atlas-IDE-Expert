/// <summary>Code Lens mit Code-Metriken (#66, #1756) auf der Seite „Editor“, Unterpunkt „Code Lens“.</summary>
unit Atlas.IDE.Analysis.MetricsLens.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  /// <summary>Code Lens mit Code-Metriken (#66, #1756) auf der Seite „Editor“, Unterpunkt „Code Lens“.</summary>
  TAtlasMetricsLensSettingsSection = class(TAtlasOptionsSection)
  public const
    /// <summary>Seite im Optionsdialog.</summary>
    cAreaId = 'Editor';
  protected
    /// <inheritdoc/>
    procedure BuildRows; override;
  public
    /// <inheritdoc/>
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Analysis.MetricsLens.Hosting.Texts;

{ TAtlasMetricsLensSettingsSection }

procedure TAtlasMetricsLensSettingsSection.BuildRows;
begin
  Switch('codeLens.metrics',
    TAtlasMetricsLensSettingTexts.Text(TAtlasMetricsLensSettingTextId.SettingsCodeLensMetrics));
end;

function TAtlasMetricsLensSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
