/// <summary>Einstellungen der Editorleiste (editorToolbar.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Toolbar.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Editorleiste.</summary>
  TAtlasEditorToolbarValues = record
    /// <summary>Atlas-Editorleiste mit Symbolen über dem Editor (#1101, editor.toolbar); Hauptschalter.</summary>
    EditorToolbar: Boolean;
    /// <summary>Lage zur Brotkrumenleiste: belowBreadcrumbs, aboveBreadcrumbs oder inBreadcrumbs (#1101,
    /// editor.toolbar.position).</summary>
    EditorToolbarPosition: string;
    /// <summary>Knöpfe in Reihenfolge: Befehlskennungen, durch Komma getrennt, „|“ = Trennstrich (#1101,
    /// editor.toolbar.items); leer = keine Knöpfe.</summary>
    EditorToolbarItems: string;
    /// <summary>Knopf „Zurück zu Zeile …“ nach Abschnittssprüngen (#1101, editor.toolbar.returnButton).</summary>
    EditorToolbarReturnButton: Boolean;
    /// <summary>Text neben den Symbolen (#1101, editor.toolbar.labels).</summary>
    EditorToolbarLabels: Boolean;
  end;

  /// <summary>Zugang zu TAtlasEditorToolbarValues.</summary>
  TAtlasEditorToolbarSettings = class(TAtlasModuleSettings<TAtlasEditorToolbarValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasEditorToolbarValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasEditorToolbarValues); override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.ToolbarItems;

{ TAtlasEditorToolbarSettings }

class procedure TAtlasEditorToolbarSettings.Exchange(
  var AValues: TAtlasEditorToolbarValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('EditorToolbar', AValues.EditorToolbar);
  AIo.Text('EditorToolbarPosition', AValues.EditorToolbarPosition);
  AIo.Text('EditorToolbarItems', AValues.EditorToolbarItems);
  AIo.Flag('EditorToolbarReturnButton', AValues.EditorToolbarReturnButton);
  AIo.Flag('EditorToolbarLabels', AValues.EditorToolbarLabels);
end;

class procedure TAtlasEditorToolbarSettings.Normalize(var AValues: TAtlasEditorToolbarValues);
begin
  AValues.EditorToolbarPosition := Choice(AValues.EditorToolbarPosition, ['belowBreadcrumbs', 'aboveBreadcrumbs',
    'inBreadcrumbs']);
  AValues.EditorToolbarItems := TAtlasToolbarItems.Normalize(AValues.EditorToolbarItems);
end;

end.
