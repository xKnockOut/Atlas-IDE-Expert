/// <summary>Einstellungen zu gemerkten Knöpfen der Designer-Leiste (designer.rememberButtons).</summary>
/// <remarks>
/// Eigene Unit neben Atlas.IDE.Designer.Forms.Hosting.Settings, weil Atlas.IDE.Designer.Forms.Internals.StoredButtons
/// keine Hosting-Unit einbinden darf.
/// </remarks>
unit Atlas.IDE.Designer.Forms.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Gemerkte Knöpfe der Designer-Leiste.</summary>
  TAtlasDesignerButtonsValues = record
    /// <summary>Zustand der Umschaltknöpfe der Designer-Leiste merken (#2546, designer.rememberButtons).</summary>
    DesignerRememberButtons: Boolean;
    /// <summary>Gemerkter Zustand der Umschaltknöpfe, „dataBindings=1, measure=0“ (#2546, designer.barButtons,
    /// Zustand).</summary>
    DesignerBarButtons: string;
  end;

  /// <summary>Zugang zu TAtlasDesignerButtonsValues.</summary>
  TAtlasDesignerButtonsSettings = class(TAtlasModuleSettings<TAtlasDesignerButtonsValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasDesignerButtonsValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasDesignerButtonsSettings }

class procedure TAtlasDesignerButtonsSettings.Exchange(
  var AValues: TAtlasDesignerButtonsValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DesignerRememberButtons', AValues.DesignerRememberButtons);
  AIo.Text('DesignerBarButtons', AValues.DesignerBarButtons);
end;

end.
