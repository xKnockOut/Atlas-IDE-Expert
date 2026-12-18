/// <summary>Einstellungen des Plugins, Bereich „Units suchen“ (unitSearch.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich „Units suchen“ (unitSearch.*, #777): Felder, Vorgaben, Grenzen, Lesen und
/// Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.Values) reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Editor.UnitSearch;

interface

uses
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>Höchstzahl der Gruppe „Zuletzt“ in „Units suchen“ (#2288, unitSearch.recent).</summary>
  cMaxUnitSearchRecent = 50;

type
  /// <summary>Plugin-Einstellungen: Units suchen (unitSearch.*).</summary>
  TAtlasPluginUnitSearchSettings = record
    /// <summary>Hauptschalter für das Fenster „Units suchen“ (#777, unitSearch.enabled); Vorgabe an.</summary>
    UnitSearchEnabled: Boolean;
    /// <summary>Strg+F12 und Ansicht › Units öffnen das Atlas-Fenster statt des IDE-Dialogs (#777,
    /// unitSearch.replaceIdeDialog); Vorgabe an.</summary>
    UnitSearchReplaceIdeDialog: Boolean;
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
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginUnitSearchSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math;

const
  cDefaultUnitSearchRecent = 10;

{ TAtlasPluginUnitSearchSettings }

class function TAtlasPluginUnitSearchSettings.Defaults: TAtlasPluginUnitSearchSettings;
begin
  Result.UnitSearchEnabled := True;
  Result.UnitSearchReplaceIdeDialog := True;
  Result.UnitSearchReplaceUseUnitDialog := True;
  Result.UnitSearchReplaceFormsDialog := True;
  Result.UnitSearchRememberCollapsed := True;
  Result.UnitSearchFilters := True;
  Result.UnitSearchFilterSyntax := True;
  Result.UnitSearchFormCaptions := True;
  Result.UnitSearchPreview := True;
  Result.UnitSearchPreviewForm := True;
  Result.UnitSearchPreviewUsedBy := True;
  Result.UnitSearchPreviewAutoCollapse := True;
  Result.UnitSearchMultiSelect := True;
  Result.UnitSearchActions := True;
  Result.UnitSearchActionsAddUses := True;
  Result.UnitSearchPathStyle := 'relative';
  Result.UnitSearchGroupBy := 'project';
  Result.UnitSearchDefaultScope := 'group';
  Result.UnitSearchRecent := cDefaultUnitSearchRecent;
end;

procedure TAtlasPluginUnitSearchSettings.Normalize;
begin
  UnitSearchPathStyle := Choice(UnitSearchPathStyle, ['relative', 'compact', 'absolute']);
  UnitSearchGroupBy := Choice(UnitSearchGroupBy, ['project', 'folder', 'none']);
  UnitSearchDefaultScope := Choice(UnitSearchDefaultScope, ['group', 'project', 'searchPath', 'library']);
  UnitSearchRecent := EnsureRange(UnitSearchRecent, 0, cMaxUnitSearchRecent);
end;

procedure TAtlasPluginUnitSearchSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('UnitSearchEnabled', UnitSearchEnabled);
  AIo.Flag('UnitSearchReplaceIdeDialog', UnitSearchReplaceIdeDialog);
  AIo.Flag('UnitSearchReplaceUseUnitDialog', UnitSearchReplaceUseUnitDialog);
  AIo.Flag('UnitSearchReplaceFormsDialog', UnitSearchReplaceFormsDialog);
  AIo.Flag('UnitSearchRememberCollapsed', UnitSearchRememberCollapsed);
  AIo.Flag('UnitSearchFilters', UnitSearchFilters);
  AIo.Flag('UnitSearchFilterSyntax', UnitSearchFilterSyntax);
  AIo.Flag('UnitSearchFormCaptions', UnitSearchFormCaptions);
  AIo.Flag('UnitSearchPreview', UnitSearchPreview);
  AIo.Flag('UnitSearchPreviewForm', UnitSearchPreviewForm);
  AIo.Flag('UnitSearchPreviewUsedBy', UnitSearchPreviewUsedBy);
  AIo.Flag('UnitSearchPreviewAutoCollapse', UnitSearchPreviewAutoCollapse);
  AIo.Flag('UnitSearchMultiSelect', UnitSearchMultiSelect);
  AIo.Flag('UnitSearchActions', UnitSearchActions);
  AIo.Flag('UnitSearchActionsAddUses', UnitSearchActionsAddUses);
  AIo.Text('UnitSearchPathStyle', UnitSearchPathStyle);
  AIo.Text('UnitSearchGroupBy', UnitSearchGroupBy);
  AIo.Text('UnitSearchDefaultScope', UnitSearchDefaultScope);
  AIo.Number('UnitSearchRecent', UnitSearchRecent);
end;

end.
