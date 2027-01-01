/// <summary>Abschnitt „Units suchen“ des Moduls Suche im Optionsdialog.</summary>
/// <remarks>Modulschalter und Dialog „Units suchen“ (#777). Die Suchleiste steht als eigener Abschnitt darunter
/// (Atlas.IDE.Search.Find.Hosting.SettingsSection); Base behält auf dieser Seite nur
/// „Datei und Symbol schnell öffnen“.</remarks>
unit Atlas.IDE.Search.UnitSearch.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  /// <summary>Abschnitt „Units suchen“ des Moduls Suche im Optionsdialog.</summary>
  TAtlasUnitSearchSettingsSection = class(TAtlasOptionsSection)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Search.UnitSearch.Hosting.SettingsTexts,
  Atlas.IDE.Search.UnitSearch.Hosting.Texts;

const
  /// <summary>Kennung der Optionsseite „Units suchen“, kein angezeigter Text.</summary>
  cArea = 'Units suchen';

{ TAtlasUnitSearchSettingsSection }

procedure TAtlasUnitSearchSettingsSection.BuildRows;
begin
  ModuleSwitch('search.enabled');
  // Auswahllisten in der Reihenfolge der Werte der Einstellungen.
  Switch('unitSearch.enabled', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.Enabled));
  Switch('unitSearch.replaceIdeDialog', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.Replace));
  Switch('unitSearch.replaceUseUnitDialog',
    TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.ReplaceUseUnit));
  Switch('unitSearch.replaceFormsDialog', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.ReplaceForms));
  Key('unitSearch.key', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.Key));
  Choice('unitSearch.pathStyle', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.PathStyle),
    [TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.PathRelative),
    TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.PathCompact),
    TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.PathAbsolute)], ['relative', 'compact', 'absolute']);
  Choice('unitSearch.groupBy', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.GroupBy),
    [TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupProject),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupFolder),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupNone)], ['project', 'folder', 'none']);
  Switch('unitSearch.rememberCollapsed',
    TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.RememberCollapsed));
  Switch('unitSearch.filters', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.Filters));
  Choice('unitSearch.defaultScope', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.DefaultScope),
    [TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginGroup),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginActive),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginSearchPath),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginLibrary)], ['group', 'project', 'searchPath',
    'library']);
  Number('unitSearch.recent', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.Recent));
  Switch('unitSearch.filterSyntax', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.FilterSyntax));
  Switch('unitSearch.formCaptions', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.FormCaptions));
  Switch('unitSearch.preview', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.Preview));
  Switch('unitSearch.preview.form', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.PreviewForm));
  Switch('unitSearch.preview.usedBy', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.PreviewUsedBy));
  Switch('unitSearch.preview.autoCollapse',
    TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.PreviewAutoCollapse));
  Switch('unitSearch.multiSelect', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.MultiSelect));
  Switch('unitSearch.actions', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.Actions));
  Switch('unitSearch.actions.addUses', TAtlasUnitSearchPageStrings.Text(TAtlasUnitSearchPageTextId.AddUses));
end;

function TAtlasUnitSearchSettingsSection.AreaId: string;
begin
  Result := cArea;
end;

end.
