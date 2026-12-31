/// <summary>Reiter „Editor“, Teil von Base: Brotkrumenleiste, Maustasten, Statusleiste, Aufrufdiagramm und
/// Änderungsmarken.</summary>
/// <remarks>
/// Reiter „Editor“, Teil von Base: Brotkrumenleiste (#590), Maustasten vor/zurück, Statusleiste (#1155),
/// Aufrufdiagramm (#1122) und Änderungsmarken (#507) mit ihrer Vergleichsbasis (#898). Was nur die Editor-Funktionen
/// lesen (Tooltip, Paarfarben, Inlay Hints, Editorleiste, mitlaufender Kopf, Minimap, Atlas-Spalte, gleiche Stellen),
/// bringt das Modul Atlas.IDE.Editor als Abschnitt mit (#1455).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.EditorView;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Reiter „Editor“, Teil von Base: Brotkrumen, Maustasten, Statusleiste, Aufrufdiagramm,
  /// Änderungsmarken.</summary>
  TAtlasSettingsEditorViewPart = class(TAtlasSettingsPagePart)
  private
    FEditorStatusBarItems: TEdit;
    FGitGutter: TCheckBox;
    FGitGutterBase: TAtlasChoiceBox;
    /// <summary>Geladene Vergleichsbasis; bleibt erhalten, wenn sie nicht zu den festen Einträgen gehört.</summary>
    FLoadedBase: string;
    /// <summary>Baut den Abschnitt der Brotkrumenleiste.</summary>
    procedure BuildBreadcrumbs;
    /// <summary>Baut den Abschnitt der Änderungsmarken und der Zeilenhistorie.</summary>
    procedure BuildChanges;
    /// <summary>Einträge der Vergleichsbasis; ein Branch aus der Datei steht als eigener Eintrag am Ende.</summary>
    procedure ShowBases;
  public
    /// <summary>Baut den Teil des Reiters.</summary>
    procedure Build;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure Save(var ASettings: TAtlasPluginSettings); override;
    procedure BindMarks; override;
    /// <summary>Zum Testen: Elemente der Statusleiste (#1155).</summary>
    property EditorStatusBarItemsEdit: TEdit read FEditorStatusBarItems;
    /// <summary>Schalter der Änderungsmarken in der Rinne.</summary>
    property GitGutter: TCheckBox read FGitGutter;
    /// <summary>Auswahl der Vergleichsbasis der Änderungsmarken (#898).</summary>
    property GitGutterBase: TAtlasChoiceBox read FGitGutterBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Plugin.Settings.CompareBases,
  Atlas.Plugin.Settings.StatusBarItems;

{ TAtlasSettingsEditorViewPart }

procedure TAtlasSettingsEditorViewPart.Load(const ASettings: TAtlasPluginSettings);
begin
  FEditorStatusBarItems.Text := ASettings.EditorStatusBarItems;
  FLoadedBase := ASettings.GitGutterBase;
  ShowBases;
  FGitGutterBase.Choice := TAtlasCompareBases.ChoiceOf(FLoadedBase);
end;

procedure TAtlasSettingsEditorViewPart.Save(var ASettings: TAtlasPluginSettings);
begin
  ASettings.EditorStatusBarItems := TAtlasStatusBarItems.Normalize(FEditorStatusBarItems.Text);
  ASettings.GitGutterBase := TAtlasCompareBases.BaseOf(FGitGutterBase.Choice, FLoadedBase);
end;

procedure TAtlasSettingsEditorViewPart.BindMarks;
begin
  FPage.Marks.Bind(FEditorStatusBarItems, ['EditorStatusBarItems']);
  FPage.Bind('GitGutterBase', FGitGutterBase);
  FPage.Marks.Bind(FGitGutterBase, ['GitGutterBase']);
end;

procedure TAtlasSettingsEditorViewPart.ShowBases;
var
  mItems: TArray<string>;
begin
  // Reihenfolge wie TAtlasCompareBases.Fixed.
  mItems := TArray<string>.Create(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGitGutterBaseWorkingCopy),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGitGutterBaseUpstream),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGitGutterBaseBranchPoint));
  if TAtlasCompareBases.ChoiceOf(FLoadedBase) > High(mItems) then
  begin
    mItems := mItems + TArray<string>.Create(FLoadedBase);
  end;
  FGitGutterBase.SetChoices(mItems);
end;

/// <summary>Brotkrumenleiste (#590): Glieder, Sprungmenüs, Farben und Tastenkürzel.</summary>
procedure TAtlasSettingsEditorViewPart.BuildBreadcrumbs;
begin
  // Brotkrumenleiste (#590).
  BindCheck('Breadcrumbs', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbs)));
  BindCheck('BreadcrumbsShowUnit',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsShowUnit)));
  // Sichtbarkeitsabschnitt als Glied (#1759).
  BindCheck('BreadcrumbsVisibility',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsVisibility)));
  // Unterblock in Typen (#1767).
  BindCheck('BreadcrumbsMemberBlocks',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsMemberBlocks)));
  // Sichtbarkeitsmarke am Methodenglied (#1765).
  BindCheck('BreadcrumbsVisibilityMark',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsVisibilityMark)));
  // Deklarationsblock der Unit (#1766).
  BindCheck('BreadcrumbsDeclarationBlocks',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsDeclarationBlocks)));
  // Bedingungszweig (#1763).
  BindCheck('BreadcrumbsConditionals',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsConditionals)));
  // Region (#1764).
  BindCheck('BreadcrumbsRegions',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsRegions)));
  // try/except/finally und case-Zweig (#1769).
  BindCheck('BreadcrumbsStatements',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsStatements)));
  // Sprungmenü am Sichtbarkeitsglied (#1768).
  BindCheck('BreadcrumbsSectionCounts',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsSectionCounts)));
  BindCheck('BreadcrumbsSectionAppend',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsSectionAppend)));
  BindCheck('BreadcrumbsSectionCreate',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsSectionCreate)));
  BindCheck('BreadcrumbsIdeColors',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsIdeColors)));
  BindCheck('BreadcrumbsHideIdeToolbar',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsHideIdeToolbar)));
  BindKey('BreadcrumbsKey', AddKey(TAtlasStrings.Text(TAtlasTextId.BreadcrumbsCommand)));
  BindKey('SectionAppendKey', AddKey(TAtlasStrings.Text(TAtlasTextId.SectionAppendCommand)));
  // Rechtsklick-Menü an den Gliedern (#1786).
  BindCheck('BreadcrumbsContextMenu',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsContextMenu)));
  // Überladungen mit Zähler und Parametern (#1784).
  BindCheck('BreadcrumbsOverloads',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsOverloads)));
  BindCheck('BreadcrumbsInterfaces',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsInterfaces)));
  BindCheck('BreadcrumbsMetrics',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBreadcrumbsMetrics)));
end;

/// <summary>Änderungsmarken und Zeilenhistorie (#507) mit der Vergleichsbasis (#898).</summary>
procedure TAtlasSettingsEditorViewPart.BuildChanges;
begin
  FGitGutter := BindCheck('GitGutter', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGitGutter)));
  FGitGutterBase := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGitGutterBase), []);
  ShowBases;
  BindKey('NextChangeKey', AddKey(TAtlasStrings.Text(TAtlasTextId.NextChangeCommand)));
  BindKey('PreviousChangeKey', AddKey(TAtlasStrings.Text(TAtlasTextId.PreviousChangeCommand)));
  BindCheck('GitInlineDiff', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGitInlineDiff)));
  BindCheck('GitStageHunks', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGitStageHunks)));
  BindCheck('ShelveHunks', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsShelveHunks)));
  BindCheck('GitBlame', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGitBlame)));
end;

procedure TAtlasSettingsEditorViewPart.Build;
begin
  AddSheet(TAtlasSettingsTextId.SettingsTabEditor);
  BuildBreadcrumbs;
  BindCheck('MouseNavButtons', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsMouseNavButtons)));
  // Atlas-Statusleiste unten im Editorfenster (#1155).
  BindCheck('EditorStatusBar', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsEditorStatusBar)));
  FEditorStatusBarItems := AddTextLine(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsEditorStatusBarItems));
  // Teststand in der Statusleiste (#1777).
  BindCheck('EditorStatusBarTests',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsEditorStatusBarTests)));
  // Aufrufdiagramm (#1122).
  BindCheck('CallHierarchyDiagram',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsCallHierarchyDiagram)));
  BuildChanges;
end;

end.
