/// <summary>Einstellungen der Unit-Suche, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Search.UnitSearch.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Unit-Suche.</summary>
  TAtlasUnitSearchValues = record
    /// <summary>Alt+F11 und Datei › Unit verwenden öffnen das Atlas-Fenster im Modus „Unit verwenden“ (#786,
    /// unitSearch.replaceUseUnitDialog); Vorgabe an.</summary>
    UnitSearchReplaceUseUnitDialog: Boolean;
    /// <summary>Umschalt+F12 und Ansicht › Formulare öffnen das Atlas-Fenster mit Filter Formulare (#786,
    /// unitSearch.replaceFormsDialog); Vorgabe an.</summary>
    UnitSearchReplaceFormsDialog: Boolean;
    /// <summary>Eingeklappte Gruppen je Projektgruppe merken (#777, unitSearch.rememberCollapsed); Vorgabe
    /// an.</summary>
    UnitSearchRememberCollapsed: Boolean;
    /// <summary>Chipzeile mit Herkunft und Art (#777, unitSearch.filters); Vorgabe an.</summary>
    UnitSearchFilters: Boolean;
    /// <summary>Tippsyntax p:/t: im Suchfeld (#777, unitSearch.filterSyntax); Vorgabe an.</summary>
    UnitSearchFilterSyntax: Boolean;
    /// <summary>Formulare auch über ihre Caption finden (#1310, unitSearch.formCaptions); Vorgabe an.</summary>
    UnitSearchFormCaptions: Boolean;
    /// <summary>Vorschaubereich (#777, unitSearch.preview); Vorgabe an.</summary>
    UnitSearchPreview: Boolean;
    /// <summary>Formularskizze in der Vorschau (#777, unitSearch.preview.form); Vorgabe an.</summary>
    UnitSearchPreviewForm: Boolean;
    /// <summary>„Verwendet von“ in der Vorschau (#777, unitSearch.preview.usedBy); Vorgabe an.</summary>
    UnitSearchPreviewUsedBy: Boolean;
    /// <summary>Abschnitte der Vorschau einklappen, wenn sie nicht passen (#876,
    /// unitSearch.preview.autoCollapse); Vorgabe an.</summary>
    UnitSearchPreviewAutoCollapse: Boolean;
    /// <summary>Häkchen und Mehrfachauswahl (#777, unitSearch.multiSelect); Vorgabe an.</summary>
    UnitSearchMultiSelect: Boolean;
    /// <summary>Aktionsleiste (#777, unitSearch.actions); Vorgabe an.</summary>
    UnitSearchActions: Boolean;
    /// <summary>Aktion „In uses aufnehmen“ (#777, unitSearch.actions.addUses); Vorgabe an.</summary>
    UnitSearchActionsAddUses: Boolean;
    /// <summary>Pfadanzeige in der zweiten Zeile (#777, unitSearch.pathStyle): relative, compact, absolute.</summary>
    UnitSearchPathStyle: string;
    /// <summary>Gruppierung (#777, unitSearch.groupBy): none, project, folder.</summary>
    UnitSearchGroupBy: string;
    /// <summary>Vorgewählte Herkunft (#777, unitSearch.defaultScope): project, group, searchPath, library.</summary>
    UnitSearchDefaultScope: string;
    /// <summary>Höchstzahl der Einträge in der Gruppe „Zuletzt“ (#2288, unitSearch.recent), 0 bis 50; 0 = aus;
    /// Vorgabe 10.</summary>
    UnitSearchRecent: Integer;
  end;

  /// <summary>Zugang zu TAtlasUnitSearchValues.</summary>
  TAtlasUnitSearchSettings = class(TAtlasModuleSettings<TAtlasUnitSearchValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasUnitSearchValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasUnitSearchValues); override;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Höchstzahl der Gruppe „Zuletzt“ in „Units suchen“ (#2288, unitSearch.recent).</summary>
  cMaxUnitSearchRecent = 50;

{ TAtlasUnitSearchSettings }

class procedure TAtlasUnitSearchSettings.Exchange(
  var AValues: TAtlasUnitSearchValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('UnitSearchReplaceUseUnitDialog', AValues.UnitSearchReplaceUseUnitDialog);
  AIo.Flag('UnitSearchReplaceFormsDialog', AValues.UnitSearchReplaceFormsDialog);
  AIo.Flag('UnitSearchRememberCollapsed', AValues.UnitSearchRememberCollapsed);
  AIo.Flag('UnitSearchFilters', AValues.UnitSearchFilters);
  AIo.Flag('UnitSearchFilterSyntax', AValues.UnitSearchFilterSyntax);
  AIo.Flag('UnitSearchFormCaptions', AValues.UnitSearchFormCaptions);
  AIo.Flag('UnitSearchPreview', AValues.UnitSearchPreview);
  AIo.Flag('UnitSearchPreviewForm', AValues.UnitSearchPreviewForm);
  AIo.Flag('UnitSearchPreviewUsedBy', AValues.UnitSearchPreviewUsedBy);
  AIo.Flag('UnitSearchPreviewAutoCollapse', AValues.UnitSearchPreviewAutoCollapse);
  AIo.Flag('UnitSearchMultiSelect', AValues.UnitSearchMultiSelect);
  AIo.Flag('UnitSearchActions', AValues.UnitSearchActions);
  AIo.Flag('UnitSearchActionsAddUses', AValues.UnitSearchActionsAddUses);
  AIo.Text('UnitSearchPathStyle', AValues.UnitSearchPathStyle);
  AIo.Text('UnitSearchGroupBy', AValues.UnitSearchGroupBy);
  AIo.Text('UnitSearchDefaultScope', AValues.UnitSearchDefaultScope);
  AIo.Number('UnitSearchRecent', AValues.UnitSearchRecent);
end;

class procedure TAtlasUnitSearchSettings.Normalize(var AValues: TAtlasUnitSearchValues);
begin
  AValues.UnitSearchPathStyle := Choice(AValues.UnitSearchPathStyle, ['relative', 'compact', 'absolute']);
  AValues.UnitSearchGroupBy := Choice(AValues.UnitSearchGroupBy, ['project', 'folder', 'none']);
  AValues.UnitSearchDefaultScope := Choice(AValues.UnitSearchDefaultScope, ['group', 'project', 'searchPath',
    'library']);
  AValues.UnitSearchRecent := EnsureRange(AValues.UnitSearchRecent, 0, cMaxUnitSearchRecent);
end;

end.
