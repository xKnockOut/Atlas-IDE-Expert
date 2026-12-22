/// <summary>Abschnitte des Moduls Suche im Optionsdialog auf den Seiten „Units suchen“ und „Allgemein“.</summary>
/// <remarks>
/// Abschnitte des Moduls Suche im Optionsdialog (#1456) auf den
/// Seiten „Units suchen“ und „Allgemein“.
/// - „Units suchen“: Modulschalter, Dialog „Units suchen“ (#777) und Suchleiste im Editor (#878, #893). Base behält
///   auf dieser Seite nur „Datei und Symbol schnell öffnen“.
/// - „Allgemein“: Code-Abfragen (#1351).</remarks>
unit Atlas.IDE.Search.Shell.SettingsSection;

interface

uses
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasSearchUnitSearchSection = class(TAtlasSettingsSection)
  private
    /// <summary>Baut die Schalter und Auswahllisten für „Units suchen“ auf.</summary>
    procedure BuildUnitSearch;
    /// <summary>Baut die Einstellungen der Suchleiste im Editor auf.</summary>
    procedure BuildSearchBar;
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

  TAtlasSearchQuerySection = class(TAtlasSettingsSection)
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

const
  cSearchSettingsOwner = 'atlas.search';
  /// <summary>Bereich der Einstellungen für „Units suchen“ (Kennung).</summary>
  cUnitSearchAreaId = 'Units suchen';

implementation

uses
  Atlas.IDE.Search.Shell.Texts,
  Atlas.IDE.Search.UnitSearch.Hosting.Texts;

{ TAtlasSearchUnitSearchSection }

procedure TAtlasSearchUnitSearchSection.BuildRows;
begin
  ModuleSwitch('search.enabled');
  BuildUnitSearch;
  BuildSearchBar;
end;

function TAtlasSearchUnitSearchSection.OwnerId: string;
begin
  Result := cSearchSettingsOwner;
end;

function TAtlasSearchUnitSearchSection.AreaId: string;
begin
  Result := cUnitSearchAreaId;
end;

procedure TAtlasSearchUnitSearchSection.BuildUnitSearch;
begin
  // Auswahllisten in der Reihenfolge der Werte der Einstellungen.
  Switch('unitSearch.enabled', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchEnabled));
  Switch('unitSearch.replaceIdeDialog', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchReplace));
  Switch('unitSearch.replaceUseUnitDialog', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchReplaceUseUnit));
  Switch('unitSearch.replaceFormsDialog', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchReplaceForms));
  Key('unitSearch.key', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchKey));
  Choice('unitSearch.pathStyle', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchPathStyle),
    [TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchPathRelative),
    TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchPathCompact),
    TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchPathAbsolute)], ['relative', 'compact', 'absolute']);
  Choice('unitSearch.groupBy', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchGroupBy),
    [TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupProject),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupFolder),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupNone)], ['project', 'folder', 'none']);
  Switch('unitSearch.rememberCollapsed', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchRememberCollapsed));
  Switch('unitSearch.filters', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchFilters));
  Choice('unitSearch.defaultScope', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchDefaultScope),
    [TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginGroup),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginActive),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginSearchPath),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginLibrary)], ['group', 'project', 'searchPath', 'library']);
  Number('unitSearch.recent', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchRecent));
  Switch('unitSearch.filterSyntax', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchFilterSyntax));
  Switch('unitSearch.formCaptions', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchFormCaptions));
  Switch('unitSearch.preview', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchPreview));
  Switch('unitSearch.preview.form', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchPreviewForm));
  Switch('unitSearch.preview.usedBy', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchPreviewUsedBy));
  Switch('unitSearch.preview.autoCollapse',
    TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchPreviewAutoCollapse));
  Switch('unitSearch.multiSelect', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchMultiSelect));
  Switch('unitSearch.actions', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchActions));
  Switch('unitSearch.actions.addUses', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsUnitSearchAddUses));
end;

procedure TAtlasSearchUnitSearchSection.BuildSearchBar;
begin
  // Suchleiste im Editor (#878); Ersetzen, Regex, Verlauf und Bereiche über Dateien (#893).
  Title(TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchTitle));
  Switch('search.replaceIdeSearch', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchReplace));
  Switch('search.resultsInMessages', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchMessages));
  Switch('search.replace', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchReplaceBar));
  Switch('search.regex', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchRegex));
  Switch('search.preserveCase', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchPreserveCase));
  // Werte in allen Schreibweisen (#2607).
  Switch('search.value', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchValue));
  Switch('search.valueSystemColors', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchValueSystemColors));
  Switch('search.history.vcs', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchHistoryVcs));
  Switch('search.meaning', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchMeaning));
  Switch('search.output', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchOutput));
  Switch('search.selectAll', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchSelectAll));
  Number('search.history', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchHistory));
  Switch('search.multiFile', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchMultiFile));
  Switch('search.fileMasks', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchFileMasks));
  Line('search.fileMasks.default', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchFileMasksDefault));
  Switch('search.fromFirstHit', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchFromFirst));
  Switch('search.resultsByRoutine', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchByRoutine));
  Switch('search.formHitsInDesigner', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchFormHits));
  // Trefferlisten festhalten (#2292).
  Number('search.keptResults', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchKeptResults));
  Key('keys.searchKeepResults', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsSearchKeepKey));
end;

{ TAtlasSearchQuerySection }

procedure TAtlasSearchQuerySection.BuildRows;
begin
  // Code-Abfragen (#1351): Fenster „Atlas-Abfrage“, Befehl und Menüeintrag; Unterpunkt über x-node.
  Switch('query.enabled', TAtlasSearchStrings.Text(TAtlasSearchTextId.SettingsQuery));
end;

function TAtlasSearchQuerySection.OwnerId: string;
begin
  Result := cSearchSettingsOwner;
end;

function TAtlasSearchQuerySection.AreaId: string;
begin
  Result := 'Allgemein';
end;

end.
