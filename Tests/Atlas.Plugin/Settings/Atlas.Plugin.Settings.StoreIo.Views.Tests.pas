unit Atlas.Plugin.Settings.StoreIo.Views.Tests;

// Tests der Einstellungen für Fenster, Leisten und Ansichten im Editor.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.ModuleRules.TestSupport;

type
  /// <summary>Einstellungen der Fenster, Leisten und Ansichten im Editor.</summary>
  [TestFixture]
  TAtlasViewSettingsTests = class
  private
    /// <summary>Grenzen aller Module, wie im Plugin.</summary>
    FRules: TAllModuleRules;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>#1101: Atlas-Editorleiste, Lage, Belegung, Rücksprung, Text, Tasten der Abschnittssprünge.</summary>
    [Test]
    procedure EditorToolbarOptions;
    /// <summary>#1155: Atlas-Statusleiste an, alle Elemente in Vorgabe-Reihenfolge; Bereinigen, Speichern, Laden.
    /// </summary>
    [Test]
    procedure EditorStatusBarOptions;
    /// <summary>#1122: Aufrufdiagramm standardmäßig an, abschaltbar, übersteht Speichern und Laden.</summary>
    [Test]
    procedure CallHierarchyDiagramOption;
    /// <summary>#1442: Designer-Leiste Vorgabe an; Speichern und Laden.</summary>
    [Test]
    procedure EditorDesignerBarOptions;
    [Test]
    procedure DesignerLayoutOptions;
    /// <summary>Schnelle Lesezeichen (#1104): Vorgaben laut Issue, Grenzen, Speichern und Laden.</summary>
    [Test]
    procedure QuickBookmarkOptions;
    [Test]
    procedure UnitSearchOptions;
    [Test]
    procedure QuickOpenOptions;
    [Test]
    procedure NavHistoryOptions;
    [Test]
    procedure PeekOptions;
    /// <summary>Gegenstück neben dem Editor (#2564): rechts, 40 %, ohne Taste; Grenzen, Speichern und Laden.
    /// </summary>
    [Test]
    procedure CounterpartOptions;
    [Test]
    procedure DataFlowOptions;
    /// <summary>Gliederungsfenster (#537): an, Quelltextreihenfolge, Cursor folgen; Speichern und Laden.</summary>
    [Test]
    procedure OutlineOptions;
    [Test]
    procedure BreadcrumbsOptions;
    [Test]
    procedure JumpToMatchOptions;
    [Test]
    procedure StickyScrollOptions;
    [Test]
    procedure MinimapOptions;
    /// <summary>Änderungsmarken und Zeilenhistorie (#507): Vorgaben, Tasten, Speichern und Laden.</summary>
    [Test]
    procedure GitChangeOptions;
    /// <summary>Atlas-Spalte in der Zeilenleiste (#768): Vorgaben, Unterschalter, Speichern und Laden.</summary>
    [Test]
    procedure GutterColumnOptions;
    /// <summary>Gleichen Text hervorheben (#709): Vorgaben, Grenzen, Speichern und Laden.</summary>
    [Test]
    procedure SelectionMatchesOptions;
    [Test]
    procedure ExpressionTypeOptions;
    /// <summary>Übersichtsleiste (#519): Vorgaben, Arten normalisiert, Speichern und Laden.</summary>
    [Test]
    procedure OverviewRulerOptions;
    /// <summary>Ausblenden am Element (#628): Blockende-Beschriftung und Taste, Vorgaben, Speichern und Laden.
    /// </summary>
    [Test]
    procedure HideElementOptions;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.Plugin.Settings.StatusBarItems,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Settings,
  Atlas.IDE.Editor.Structure.Hosting.Settings;

/// <summary>Ausblenden am Element: Werte von der Vorgabe abweichend setzen.</summary>
procedure SetHideElementOptions(var ASettings: TAtlasPluginSettings);
begin
  ASettings.BlockEndLabels := False;
  ASettings.BlockEndLabelsMinLines := 40;
  ASettings.DimUnusedUses := False;
  ASettings.HighlightMovableUses := False;
  ASettings.RecursionMarkers := False;
  ASettings.RecursionMarkersDepth := 7;
  ASettings.ExitPoints := False;
  ASettings.ExitPointsExceptions := False;
  ASettings.ExitPointsLoops := False;
  ASettings.ExitPointsBadge := False;
  ASettings.Reassigned := False;
  ASettings.ReassignedTargets := 'fields,locals';
  ASettings.ReassignedStyle := 'wavy';
  ASettings.ReassignedColor := '#00ff80';
  ASettings.ExpressionType := False;
  PutSetting(ASettings, 'ExpressionTypeConversions', False);
  PutSetting(ASettings, 'ExpressionTypeConstValue', False);
  PutSetting(ASettings, 'ExpressionTypeRadix', False);
  ASettings.ExpressionTypeKey := $4054;
  ASettings.InlineDiagnostics := 'off';
  ASettings.ProblemsStatusCounter := False;
  ASettings.NextProblemKey := 0;
  ASettings.PreviousProblemKey := $6077;
  ASettings.HideElementKey := 0;
end;
/// <summary>Ausblenden am Element: gespeicherte Werte gelesen.</summary>
procedure AssertHideElementLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsFalse(ALoaded.BlockEndLabels, 'abschaltbar');
  Assert.AreEqual(40, ALoaded.BlockEndLabelsMinLines);
  Assert.IsFalse(ALoaded.DimUnusedUses, 'uses-Abblenden abschaltbar');
  Assert.IsFalse(ALoaded.HighlightMovableUses, 'verschiebbare uses abschaltbar (#2465)');
  Assert.IsFalse(ALoaded.RecursionMarkers, 'Rekursionssymbole abschaltbar (#623)');
  Assert.AreEqual(7, ALoaded.RecursionMarkersDepth);
  Assert.IsFalse(ALoaded.ExitPoints, 'Austrittspunkte abschaltbar (#698)');
  Assert.IsFalse(ALoaded.ExitPointsExceptions);
  Assert.IsFalse(ALoaded.ExitPointsLoops);
  Assert.IsFalse(ALoaded.ExitPointsBadge);
  Assert.IsFalse(ALoaded.Reassigned, 'Unterstreichung abschaltbar (#712)');
  Assert.AreEqual('locals,fields', ALoaded.ReassignedTargets, 'feste Reihenfolge');
  Assert.AreEqual('wavy', ALoaded.ReassignedStyle);
  Assert.AreEqual('#00FF80', ALoaded.ReassignedColor);
  Assert.IsFalse(ALoaded.ExpressionType, 'Typ des Ausdrucks abschaltbar (#689)');
  Assert.IsFalse(FlagSetting(ALoaded, 'ExpressionTypeConversions'));
  Assert.IsFalse(FlagSetting(ALoaded, 'ExpressionTypeConstValue'));
  Assert.IsFalse(FlagSetting(ALoaded, 'ExpressionTypeRadix'));
  Assert.AreEqual($4054, ALoaded.ExpressionTypeKey);
  Assert.AreEqual('off', ALoaded.InlineDiagnostics, 'Fehlertext abschaltbar');
  Assert.IsFalse(ALoaded.ProblemsStatusCounter, 'Zähler abschaltbar');
  Assert.AreEqual(0, ALoaded.NextProblemKey);
  Assert.AreEqual($6077, ALoaded.PreviousProblemKey);
  Assert.AreEqual(0, ALoaded.HideElementKey, '0 = keine Taste');
end;
/// <summary>Normalize begrenzt die Debug-Werte (Inline-Werte, Warum hier, Variablen, Vorhersage, Hover, Zeitachse,
/// Profiler).</summary>
procedure CheckDebugClamps(var ASettings: TAtlasPluginSettings);
begin
  PutSetting(ASettings, 'DebugInlineValuesPerLine', 0);
  PutSetting(ASettings, 'DebugWhyHereDepth', 99);
  PutSetting(ASettings, 'DebugVariablesSearchDepth', 0);
  PutSetting(ASettings, 'DebugVariablesSearchLimit', 1000000);
  PutSetting(ASettings, 'DebugPredictLines', 0);
  PutSetting(ASettings, 'DebugHoverMaxChildren', 5000);
  ASettings.Normalize;
  Assert.AreEqual(TAtlasDebuggerSettings.cMinInlineValuesPerLine, NumberSetting(ASettings, 'DebugInlineValuesPerLine'),
    'debug.inlineValuesPerLine unten begrenzt (#508)');
  Assert.AreEqual(TAtlasDebuggerSettings.cMaxWhyHereDepth, NumberSetting(ASettings, 'DebugWhyHereDepth'),
    'debug.whyHere.depth oben begrenzt (#1878)');
  Assert.AreEqual(TAtlasDebuggerSettings.cMinVariablesSearchDepth,
    NumberSetting(ASettings, 'DebugVariablesSearchDepth'),
    'debug.variablesWindow.searchDepth unten begrenzt (#853)');
  Assert.AreEqual(TAtlasDebuggerSettings.cMaxVariablesSearchLimit,
    NumberSetting(ASettings, 'DebugVariablesSearchLimit'),
    'debug.variablesWindow.searchLimit oben begrenzt (#853)');
  Assert.AreEqual(TAtlasDebuggerSettings.cMinPredictLines, NumberSetting(ASettings, 'DebugPredictLines'),
    'debug.predictConditions.lines unten begrenzt (#2169)');
  Assert.AreEqual(TAtlasDebuggerSettings.cMaxHoverMaxChildren, NumberSetting(ASettings, 'DebugHoverMaxChildren'),
    'debug.hoverMaxChildren oben begrenzt (#895)');
  PutSetting(ASettings, 'DebugMemoryTimelineIntervalMs', 60000);
  ASettings.Normalize;
  Assert.AreEqual(TAtlasDebuggerSettings.cMaxMemoryTimelineIntervalMs,
    NumberSetting(ASettings, 'DebugMemoryTimelineIntervalMs'),
    'debug.memoryTimeline.intervalMs oben begrenzt (#858)');
  PutSetting(ASettings, 'DebugProfilerIntervalMs', 0);
  ASettings.Normalize;
  Assert.AreEqual(TAtlasDebuggerSettings.cMinProfilerIntervalMs, NumberSetting(ASettings, 'DebugProfilerIntervalMs'),
    'debug.profiler.intervalMs unten begrenzt (#2057)');
end;

/// <summary>Units suchen (#777): Werte von der Vorgabe abweichend setzen.</summary>
procedure SetUnitSearchOptions(var ASettings: TAtlasPluginSettings);
begin
  // Speichern und Laden.
  ASettings.UnitSearchEnabled := False;
  ASettings.UnitSearchReplaceIdeDialog := False;
  PutSetting(ASettings, 'UnitSearchReplaceUseUnitDialog', False);
  PutSetting(ASettings, 'UnitSearchReplaceFormsDialog', False);
  PutSetting(ASettings, 'UnitSearchRememberCollapsed', False);
  PutSetting(ASettings, 'UnitSearchFilters', False);
  PutSetting(ASettings, 'UnitSearchFilterSyntax', False);
  PutSetting(ASettings, 'UnitSearchFormCaptions', False);
  PutSetting(ASettings, 'UnitSearchPreview', False);
  PutSetting(ASettings, 'UnitSearchPreviewForm', False);
  PutSetting(ASettings, 'UnitSearchPreviewUsedBy', False);
  PutSetting(ASettings, 'UnitSearchPreviewAutoCollapse', False);
  PutSetting(ASettings, 'UnitSearchMultiSelect', False);
  PutSetting(ASettings, 'UnitSearchActions', False);
  PutSetting(ASettings, 'UnitSearchActionsAddUses', False);
  PutSetting(ASettings, 'UnitSearchPathStyle', 'compact');
  PutSetting(ASettings, 'UnitSearchDefaultScope', 'library');
  ASettings.UnitSearchKey := $6055;
  // Suchleiste (#878): Liste in den Meldungen abschaltbar.
  ASettings.SearchResultsInMessages := False;
  PutSetting(ASettings, 'SearchResultsByRoutine', False);
end;
/// <summary>Units suchen (#777): gespeicherte Werte gelesen.</summary>
procedure AssertUnitSearchLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsFalse(ALoaded.UnitSearchEnabled);
  Assert.IsFalse(ALoaded.UnitSearchReplaceIdeDialog);
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchReplaceUseUnitDialog'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchReplaceFormsDialog'));
  Assert.IsFalse(ALoaded.SearchResultsInMessages);
  Assert.IsFalse(FlagSetting(ALoaded, 'SearchResultsByRoutine'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchRememberCollapsed'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchFilters'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchFilterSyntax'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchFormCaptions'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchPreview'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchPreviewForm'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchPreviewUsedBy'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchPreviewAutoCollapse'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchMultiSelect'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchActions'));
  Assert.IsFalse(FlagSetting(ALoaded, 'UnitSearchActionsAddUses'));
  Assert.AreEqual('compact', TextSetting(ALoaded, 'UnitSearchPathStyle'));
  Assert.AreEqual('folder', TextSetting(ALoaded, 'UnitSearchGroupBy'));
  Assert.AreEqual('library', TextSetting(ALoaded, 'UnitSearchDefaultScope'));
  Assert.AreEqual($6055, ALoaded.UnitSearchKey);
end;
/// <summary>Setzt alle Breadcrumbs-Einstellungen auf das Gegenteil der Vorgabe.</summary>
procedure SetBreadcrumbsOptions(var ASettings: TAtlasPluginSettings);
begin
  ASettings.Breadcrumbs := False;
  ASettings.BreadcrumbsShowUnit := True;
  ASettings.BreadcrumbsVisibility := False;
  ASettings.BreadcrumbsMemberBlocks := False;
  ASettings.BreadcrumbsVisibilityMark := False;
  ASettings.BreadcrumbsDeclarationBlocks := False;
  ASettings.BreadcrumbsConditionals := False;
  ASettings.BreadcrumbsRegions := False;
  ASettings.BreadcrumbsStatements := True;
  ASettings.BreadcrumbsSectionCounts := False;
  ASettings.BreadcrumbsSectionAppend := False;
  ASettings.BreadcrumbsSectionCreate := False;
  ASettings.SectionAppendKey := $C04E;
  ASettings.BreadcrumbsContextMenu := False;
  ASettings.BreadcrumbsOverloads := False;
  ASettings.BreadcrumbsInterfaces := False;
  ASettings.BreadcrumbsMetrics := False;
  ASettings.MouseNavButtons := False;
  ASettings.BreadcrumbsIdeColors := False;
  ASettings.BreadcrumbsHideIdeToolbar := False;
  ASettings.BreadcrumbsKey := 0;
end;

/// <summary>Prüft die von SetBreadcrumbsOptions gesetzten Werte nach Speichern und Laden.</summary>
procedure AssertBreadcrumbsLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsFalse(ALoaded.Breadcrumbs);
  Assert.IsTrue(ALoaded.BreadcrumbsShowUnit);
  Assert.IsFalse(ALoaded.BreadcrumbsVisibility);
  Assert.IsFalse(ALoaded.BreadcrumbsMemberBlocks);
  Assert.IsFalse(ALoaded.BreadcrumbsVisibilityMark);
  Assert.IsFalse(ALoaded.BreadcrumbsDeclarationBlocks);
  Assert.IsFalse(ALoaded.BreadcrumbsConditionals);
  Assert.IsFalse(ALoaded.BreadcrumbsRegions);
  Assert.IsTrue(ALoaded.BreadcrumbsStatements);
  Assert.IsFalse(ALoaded.BreadcrumbsSectionCounts);
  Assert.IsFalse(ALoaded.BreadcrumbsSectionAppend);
  Assert.IsFalse(ALoaded.BreadcrumbsSectionCreate);
  Assert.AreEqual($C04E, ALoaded.SectionAppendKey, 'Strg+Alt+N');
  Assert.IsFalse(ALoaded.BreadcrumbsContextMenu);
  Assert.IsFalse(ALoaded.BreadcrumbsOverloads);
  Assert.IsFalse(ALoaded.BreadcrumbsInterfaces);
  Assert.IsFalse(ALoaded.BreadcrumbsMetrics);
  Assert.IsFalse(ALoaded.MouseNavButtons);
  Assert.IsFalse(ALoaded.BreadcrumbsIdeColors);
  Assert.IsFalse(ALoaded.BreadcrumbsHideIdeToolbar);
  Assert.AreEqual(0, ALoaded.BreadcrumbsKey);
end;

/// <summary>Schnelle Lesezeichen (#1104): Werte von der Vorgabe abweichend setzen.</summary>
procedure SetQuickBookmarkOptions(var ASettings: TAtlasPluginSettings);
begin
  ASettings.QuickBookmarks := False;
  ASettings.QuickBookmarksGutter := False;
  ASettings.QuickBookmarksGutterClick := False;
  ASettings.QuickBookmarksNumberedKeys := False;
  ASettings.QuickBookmarkKey := $604C;
  ASettings.QuickBookmarkKeyPriority := False;
  ASettings.QuickBookmarkChordWait := 500;
  ASettings.QuickBookmarkSetKey := $C031;
  ASettings.QuickBookmarkSetKeyPriority := False;
  ASettings.QuickBookmarkJumpKey := $8031;
  ASettings.QuickBookmarkJumpKeyPriority := False;
  PutSetting(ASettings, 'QuickBookmarksScope', 'file');
  PutSetting(ASettings, 'QuickBookmarksImportIde', False);
  ASettings.NextBookmarkKey := $4071;
  ASettings.PreviousBookmarkKey := $6071;
end;
/// <summary>Schnelle Lesezeichen (#1104): gespeicherte Werte gelesen.</summary>
procedure AssertQuickBookmarkLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsFalse(ALoaded.QuickBookmarks);
  Assert.IsFalse(ALoaded.QuickBookmarksGutter);
  Assert.IsFalse(ALoaded.QuickBookmarksGutterClick);
  Assert.IsFalse(ALoaded.QuickBookmarksNumberedKeys);
  Assert.AreEqual($604C, ALoaded.QuickBookmarkKey);
  Assert.IsFalse(ALoaded.QuickBookmarkKeyPriority);
  Assert.AreEqual(500, ALoaded.QuickBookmarkChordWait);
  Assert.AreEqual($C031, ALoaded.QuickBookmarkSetKey);
  Assert.IsFalse(ALoaded.QuickBookmarkSetKeyPriority);
  Assert.AreEqual($8031, ALoaded.QuickBookmarkJumpKey);
  Assert.IsFalse(ALoaded.QuickBookmarkJumpKeyPriority);
  Assert.AreEqual('file', TextSetting(ALoaded, 'QuickBookmarksScope'));
  Assert.IsFalse(FlagSetting(ALoaded, 'QuickBookmarksImportIde'));
  Assert.AreEqual($4071, ALoaded.NextBookmarkKey);
  Assert.AreEqual($6071, ALoaded.PreviousBookmarkKey);
end;

{ TAtlasViewSettingsTests }

procedure TAtlasViewSettingsTests.Setup;
begin
  FRules := TAllModuleRules.Create;
end;

procedure TAtlasViewSettingsTests.TearDown;
begin
  FreeAndNil(FRules);
end;

procedure TAtlasViewSettingsTests.EditorToolbarOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'EditorToolbar'));
  Assert.AreEqual('belowBreadcrumbs', TextSetting(mSettings, 'EditorToolbarPosition'));
  Assert.AreEqual(TAtlasToolbarItems.DefaultText, TextSetting(mSettings, 'EditorToolbarItems'));
  Assert.IsTrue(FlagSetting(mSettings, 'EditorToolbarReturnButton'));
  Assert.IsFalse(FlagSetting(mSettings, 'EditorToolbarLabels'));
  Assert.AreEqual(0, mSettings.GotoInterfaceKey, 'keine Taste');
  Assert.AreEqual(0, mSettings.GotoImplementationKey, 'keine Taste');
  PutSetting(mSettings, 'EditorToolbarPosition', 'INBREADCRUMBS');
  PutSetting(mSettings, 'EditorToolbarItems', '|, Atlas.GotoInterface ,|,|,Atlas.NavBack,Atlas.navback,|');
  mSettings.GotoInterfaceKey := $1FFFF;
  mSettings.GotoImplementationKey := -3;
  mSettings.Normalize;
  Assert.AreEqual('inBreadcrumbs', TextSetting(mSettings, 'EditorToolbarPosition'));
  Assert.AreEqual('Atlas.GotoInterface,|,Atlas.NavBack', TextSetting(mSettings, 'EditorToolbarItems'));
  Assert.AreEqual($FFFF, mSettings.GotoInterfaceKey);
  Assert.AreEqual(0, mSettings.GotoImplementationKey);
  PutSetting(mSettings, 'EditorToolbarPosition', 'oben');
  mSettings.Normalize;
  Assert.AreEqual('belowBreadcrumbs', TextSetting(mSettings, 'EditorToolbarPosition'), 'Unbekanntes = Vorgabe');
  PutSetting(mSettings, 'EditorToolbar', False);
  PutSetting(mSettings, 'EditorToolbarPosition', 'aboveBreadcrumbs');
  PutSetting(mSettings, 'EditorToolbarItems', '');
  PutSetting(mSettings, 'EditorToolbarReturnButton', False);
  PutSetting(mSettings, 'EditorToolbarLabels', True);
  mSettings.GotoInterfaceKey := $6049;
  mSettings.GotoImplementationKey := $604D;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'EditorToolbar'));
  Assert.AreEqual('aboveBreadcrumbs', TextSetting(mLoaded, 'EditorToolbarPosition'));
  Assert.AreEqual('', TextSetting(mLoaded, 'EditorToolbarItems'), 'alle Knöpfe entfernt bleibt leer');
  Assert.IsFalse(FlagSetting(mLoaded, 'EditorToolbarReturnButton'));
  Assert.IsTrue(FlagSetting(mLoaded, 'EditorToolbarLabels'));
  Assert.AreEqual($6049, mLoaded.GotoInterfaceKey);
  Assert.AreEqual($604D, mLoaded.GotoImplementationKey);
end;
procedure TAtlasViewSettingsTests.EditorStatusBarOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.EditorStatusBar);
  Assert.AreEqual('status,findings,liveCheck,method', mSettings.EditorStatusBarItems);
  Assert.AreEqual(TAtlasStatusBarItems.DefaultText, mSettings.EditorStatusBarItems);
  mSettings.EditorStatusBarItems := ' METHOD, zahnrad ,status,method';
  mSettings.Normalize;
  Assert.AreEqual('method,status', mSettings.EditorStatusBarItems, 'nur bekannte, jedes einmal');
  mSettings.EditorStatusBar := False;
  mSettings.EditorStatusBarItems := '';
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.EditorStatusBar);
  Assert.AreEqual('', mLoaded.EditorStatusBarItems, 'alle Elemente aus bleibt leer');
end;
procedure TAtlasViewSettingsTests.CallHierarchyDiagramOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.CallHierarchyDiagram, 'Aufrufdiagramm standardmäßig an');
  mSettings.CallHierarchyDiagram := False;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  Assert.AreEqual(0, mStore.ReadInteger('CallHierarchyDiagram', 1));
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.CallHierarchyDiagram);
end;
procedure TAtlasViewSettingsTests.EditorDesignerBarOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.EditorDesignerBar);
  Assert.AreEqual(32988, mSettings.DesignerSearchKey, 'Alt+^');
  Assert.AreEqual(TAtlasDesignerSettings.cDesignerSearchWindow, TextSetting(mSettings, 'DesignerSearchStyle'),
    'großes Fenster');
  Assert.IsTrue(FlagSetting(mSettings, 'DesignerTabOrderClick'), 'Neuvergeben an (#603)');
  Assert.IsFalse(FlagSetting(mSettings, 'DesignerTabOrderOverlay'), 'Marken nur auf Knopfdruck');
  Assert.IsFalse(FlagSetting(mSettings, 'DesignerTabOrderPaths'));
  Assert.IsTrue(FlagSetting(mSettings, 'DesignerTabOrderColors'), 'Farben je Container an');
  Assert.IsFalse(FlagSetting(mSettings, 'DesignerAlign'), 'experimentell: aus');
  mSettings.EditorDesignerBar := False;
  mSettings.DesignerSearchKey := 0;
  PutSetting(mSettings, 'DesignerSearchStyle', TAtlasDesignerSettings.cDesignerSearchPopup);
  PutSetting(mSettings, 'DesignerTabOrderClick', False);
  PutSetting(mSettings, 'DesignerTabOrderOverlay', True);
  PutSetting(mSettings, 'DesignerTabOrderPaths', True);
  PutSetting(mSettings, 'DesignerTabOrderColors', False);
  PutSetting(mSettings, 'DesignerAlign', True);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.EditorDesignerBar);
  Assert.AreEqual(0, mLoaded.DesignerSearchKey, 'keine Taste');
  Assert.AreEqual(TAtlasDesignerSettings.cDesignerSearchPopup, TextSetting(mLoaded, 'DesignerSearchStyle'));
  Assert.IsFalse(FlagSetting(mLoaded, 'DesignerTabOrderClick'));
  Assert.IsTrue(FlagSetting(mLoaded, 'DesignerTabOrderOverlay'));
  Assert.IsTrue(FlagSetting(mLoaded, 'DesignerTabOrderPaths'));
  Assert.IsFalse(FlagSetting(mLoaded, 'DesignerTabOrderColors'));
  Assert.IsTrue(FlagSetting(mLoaded, 'DesignerAlign'));
end;
/// <summary>Eigenes Desktop-Layout im Designer (#2079): Vorgaben, Speichern und Laden, unbekannter Rückweg.
/// </summary>
procedure TAtlasViewSettingsTests.DesignerLayoutOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(FlagSetting(mSettings, 'DesignerLayout'), 'Vorgabe aus');
  Assert.AreEqual('', TextSetting(mSettings, 'DesignerLayoutName'));
  Assert.AreEqual(TAtlasDesignerSettings.cDesignerLayoutPrevious, TextSetting(mSettings, 'DesignerLayoutReturnTo'));
  Assert.IsTrue(FlagSetting(mSettings, 'DesignerLayoutSkipWhileDebugging'));
  PutSetting(mSettings, 'DesignerLayout', True);
  PutSetting(mSettings, 'DesignerLayoutName', 'Designer');
  PutSetting(mSettings, 'DesignerLayoutReturnTo', TAtlasDesignerSettings.cDesignerLayoutDefault);
  PutSetting(mSettings, 'DesignerLayoutSkipWhileDebugging', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'DesignerLayout'));
  Assert.AreEqual('Designer', TextSetting(mLoaded, 'DesignerLayoutName'));
  Assert.AreEqual(TAtlasDesignerSettings.cDesignerLayoutDefault, TextSetting(mLoaded, 'DesignerLayoutReturnTo'));
  Assert.IsFalse(FlagSetting(mLoaded, 'DesignerLayoutSkipWhileDebugging'));
end;
procedure TAtlasViewSettingsTests.QuickBookmarkOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.QuickBookmarks);
  Assert.IsTrue(mSettings.QuickBookmarksGutter);
  Assert.IsTrue(mSettings.QuickBookmarksGutterClick);
  Assert.IsTrue(mSettings.QuickBookmarksNumberedKeys);
  Assert.AreEqual($604B, mSettings.QuickBookmarkKey, 'Strg+Umschalt+K');
  Assert.IsTrue(mSettings.QuickBookmarkKeyPriority);
  Assert.AreEqual(800, mSettings.QuickBookmarkChordWait);
  Assert.AreEqual($6031, mSettings.QuickBookmarkSetKey, 'Strg+Umschalt+1');
  Assert.AreEqual($4031, mSettings.QuickBookmarkJumpKey, 'Strg+1');
  Assert.AreEqual('project', TextSetting(mSettings, 'QuickBookmarksScope'));
  Assert.IsTrue(FlagSetting(mSettings, 'QuickBookmarksImportIde'));
  Assert.AreEqual(0, mSettings.NextBookmarkKey, 'ohne voreingestellte Taste');
  Assert.AreEqual(0, mSettings.PreviousBookmarkKey);
  mSettings.QuickBookmarkChordWait := 99999;
  PutSetting(mSettings, 'QuickBookmarksScope', 'FILE');
  mSettings.QuickBookmarkKey := -1;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMaxQuickChordWait, mSettings.QuickBookmarkChordWait);
  Assert.AreEqual('file', TextSetting(mSettings, 'QuickBookmarksScope'));
  Assert.AreEqual(0, mSettings.QuickBookmarkKey);
  PutSetting(mSettings, 'QuickBookmarksScope', 'irgendwo');
  mSettings.QuickBookmarkChordWait := -5;
  mSettings.Normalize;
  Assert.AreEqual('project', TextSetting(mSettings, 'QuickBookmarksScope'));
  Assert.AreEqual(0, mSettings.QuickBookmarkChordWait);
  SetQuickBookmarkOptions(mSettings);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  AssertQuickBookmarkLoaded(mLoaded);
end;
procedure TAtlasViewSettingsTests.UnitSearchOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // Units suchen (#777): alles an, Strg+F12 übernommen, Gruppen nach Projekt, Herkunft Projektgruppe.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.UnitSearchEnabled);
  Assert.IsTrue(mSettings.UnitSearchReplaceIdeDialog, 'überschreibt Strg+F12 standardmäßig');
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchReplaceUseUnitDialog'), 'überschreibt Alt+F11 standardmäßig (#786)');
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchReplaceFormsDialog'),
    'überschreibt Umschalt+F12 standardmäßig (#786)');
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchRememberCollapsed'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchFilters'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchFilterSyntax'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchFormCaptions'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchPreview'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchPreviewForm'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchPreviewUsedBy'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchPreviewAutoCollapse'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchMultiSelect'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchActions'));
  Assert.IsTrue(FlagSetting(mSettings, 'UnitSearchActionsAddUses'));
  Assert.AreEqual('relative', TextSetting(mSettings, 'UnitSearchPathStyle'));
  Assert.AreEqual('project', TextSetting(mSettings, 'UnitSearchGroupBy'));
  Assert.AreEqual('group', TextSetting(mSettings, 'UnitSearchDefaultScope'));
  Assert.AreEqual(0, mSettings.UnitSearchKey);
  // Unbekannte Werte fallen auf die Vorgabe zurück, Groß-/Kleinschrift wird vereinheitlicht.
  PutSetting(mSettings, 'UnitSearchPathStyle', 'irgendwie');
  PutSetting(mSettings, 'UnitSearchGroupBy', 'FOLDER');
  PutSetting(mSettings, 'UnitSearchDefaultScope', 'searchpath');
  mSettings.Normalize;
  Assert.AreEqual('relative', TextSetting(mSettings, 'UnitSearchPathStyle'));
  Assert.AreEqual('folder', TextSetting(mSettings, 'UnitSearchGroupBy'));
  Assert.AreEqual('searchPath', TextSetting(mSettings, 'UnitSearchDefaultScope'));
  SetUnitSearchOptions(mSettings);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  AssertUnitSearchLoaded(mLoaded);
end;
procedure TAtlasViewSettingsTests.QuickOpenOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // Schnell öffnen (#503): an, ohne RTL/VCL-Quellen, Strg+P.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.QuickOpen);
  Assert.IsFalse(mSettings.QuickOpenLibrary);
  // Suche nach Signatur mit fn( (#2610): an.
  Assert.IsTrue(mSettings.QuickOpenSignatures);
  Assert.AreEqual($4050, mSettings.QuickOpenKey);
  mSettings.QuickOpenKey := $1FFFF;
  mSettings.Normalize;
  Assert.AreEqual($FFFF, mSettings.QuickOpenKey);
  mSettings.QuickOpen := False;
  mSettings.QuickOpenLibrary := True;
  mSettings.QuickOpenSignatures := False;
  mSettings.QuickOpenKey := $6050;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.QuickOpen);
  Assert.IsTrue(mLoaded.QuickOpenLibrary);
  Assert.IsFalse(mLoaded.QuickOpenSignatures);
  Assert.AreEqual($6050, mLoaded.QuickOpenKey);
end;
procedure TAtlasViewSettingsTests.NavHistoryOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // Navigationsverlauf (#504): an, Alt+Links, Alt+Rechts, Strg+Alt+Q.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.NavHistory);
  Assert.AreEqual($8025, mSettings.NavBackKey);
  Assert.AreEqual($8027, mSettings.NavForwardKey);
  Assert.AreEqual($C051, mSettings.LastEditKey);
  mSettings.NavHistory := False;
  mSettings.NavBackKey := 0;
  mSettings.NavForwardKey := $C027;
  mSettings.LastEditKey := -5;
  mSettings.Normalize;
  Assert.AreEqual(0, mSettings.LastEditKey);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.NavHistory);
  Assert.AreEqual(0, mLoaded.NavBackKey);
  Assert.AreEqual($C027, mLoaded.NavForwardKey);
  Assert.AreEqual(0, mLoaded.LastEditKey);
end;
procedure TAtlasViewSettingsTests.PeekOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // Definition einblenden (#505): an, 15 Zeilen, mit Implementierung, Alt+F12 und Umschalt+Alt+F12.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.Peek);
  Assert.AreEqual(15, mSettings.PeekHeightLines);
  Assert.IsTrue(mSettings.PeekShowImplementation);
  Assert.AreEqual($807B, mSettings.PeekDefinitionKey);
  Assert.AreEqual($A07B, mSettings.PeekReferencesKey);
  mSettings.PeekHeightLines := 2;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMinPeekLines, mSettings.PeekHeightLines);
  mSettings.PeekHeightLines := 1000;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMaxPeekLines, mSettings.PeekHeightLines);
  mSettings.Peek := False;
  mSettings.PeekHeightLines := 20;
  mSettings.PeekShowImplementation := False;
  mSettings.PeekDefinitionKey := 0;
  mSettings.PeekReferencesKey := $C07B;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.Peek);
  Assert.AreEqual(20, mLoaded.PeekHeightLines);
  Assert.IsFalse(mLoaded.PeekShowImplementation);
  Assert.AreEqual(0, mLoaded.PeekDefinitionKey);
  Assert.AreEqual($C07B, mLoaded.PeekReferencesKey);
end;

procedure TAtlasViewSettingsTests.CounterpartOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('right', mSettings.CounterpartPosition);
  Assert.AreEqual(40, mSettings.CounterpartWidth);
  Assert.AreEqual(0, mSettings.CounterpartViewKey);
  mSettings.CounterpartWidth := 5;
  mSettings.CounterpartPosition := 'links';
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMinCounterpartWidth, mSettings.CounterpartWidth);
  Assert.AreEqual('right', mSettings.CounterpartPosition);
  mSettings.CounterpartWidth := 100;
  mSettings.CounterpartPosition := 'BOTTOM';
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMaxCounterpartWidth, mSettings.CounterpartWidth);
  Assert.AreEqual('bottom', mSettings.CounterpartPosition);
  mSettings.CounterpartWidth := 30;
  mSettings.CounterpartViewKey := $C047;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.AreEqual('bottom', mLoaded.CounterpartPosition);
  Assert.AreEqual(30, mLoaded.CounterpartWidth);
  Assert.AreEqual($C047, mLoaded.CounterpartViewKey);
end;
procedure TAtlasViewSettingsTests.DataFlowOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // Datenfluss (#690): an, Tiefe 6, Tests sichtbar.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.DataFlow, 'navigation.dataFlow (#690)');
  Assert.AreEqual(6, mSettings.DataFlowMaxDepth);
  Assert.IsFalse(mSettings.DataFlowExcludeTests);
  mSettings.DataFlowMaxDepth := 0;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMinDataFlowDepth, mSettings.DataFlowMaxDepth);
  mSettings.DataFlowMaxDepth := 99;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMaxDataFlowDepth, mSettings.DataFlowMaxDepth);
  mSettings.DataFlow := False;
  mSettings.DataFlowMaxDepth := 3;
  mSettings.DataFlowExcludeTests := True;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.DataFlow);
  Assert.AreEqual(3, mLoaded.DataFlowMaxDepth);
  Assert.IsTrue(mLoaded.DataFlowExcludeTests);
end;
procedure TAtlasViewSettingsTests.OutlineOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.Outline);
  Assert.AreEqual('source', mSettings.OutlineSort);
  Assert.IsTrue(FlagSetting(mSettings, 'OutlineFollowCursor'));
  Assert.IsTrue(FlagSetting(mSettings, 'OutlineConditions'));
  Assert.IsFalse(FlagSetting(mSettings, 'OutlineInherited'));
  Assert.IsTrue(FlagSetting(mSettings, 'OutlineDragMembers'));
  Assert.IsTrue(FlagSetting(mSettings, 'OutlineChangeMarks'));
  Assert.AreEqual('fallback', mSettings.OutlineStructureView);
  Assert.IsTrue(FlagSetting(mSettings, 'OutlineStructureViewFindings'));
  mSettings.Outline := False;
  mSettings.OutlineSort := 'calls';
  PutSetting(mSettings, 'OutlineFollowCursor', False);
  PutSetting(mSettings, 'OutlineConditions', False);
  PutSetting(mSettings, 'OutlineInherited', True);
  PutSetting(mSettings, 'OutlineDragMembers', False);
  PutSetting(mSettings, 'OutlineChangeMarks', False);
  mSettings.OutlineStructureView := 'replace';
  PutSetting(mSettings, 'OutlineStructureViewFindings', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.Outline);
  Assert.AreEqual('calls', mLoaded.OutlineSort);
  Assert.IsFalse(FlagSetting(mLoaded, 'OutlineFollowCursor'));
  Assert.IsFalse(FlagSetting(mLoaded, 'OutlineConditions'));
  Assert.IsTrue(FlagSetting(mLoaded, 'OutlineInherited'));
  Assert.IsFalse(FlagSetting(mLoaded, 'OutlineDragMembers'));
  Assert.IsFalse(FlagSetting(mLoaded, 'OutlineChangeMarks'));
  Assert.AreEqual('replace', mLoaded.OutlineStructureView);
  Assert.IsFalse(FlagSetting(mLoaded, 'OutlineStructureViewFindings'));
  // Ältere Einstellung outline.alphabetical (#537) wird zu outline.sort (#2580); Unbekanntes zu source.
  mStore := TMemoryStore.Create;
  mStore.WriteInteger('OutlineAlphabetical', 1);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('alphabetical', mLoaded.OutlineSort);
  mStore.WriteString('OutlineSort', 'quer');
  mStore.WriteString('OutlineStructureView', 'quer');
  mLoaded.Load(mStore);
  Assert.AreEqual('source', mLoaded.OutlineSort);
  Assert.AreEqual('fallback', mLoaded.OutlineStructureView);
end;
procedure TAtlasViewSettingsTests.BreadcrumbsOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.Breadcrumbs);
  Assert.IsFalse(mSettings.BreadcrumbsShowUnit);
  Assert.IsTrue(mSettings.BreadcrumbsVisibility, 'Sichtbarkeitsabschnitt');
  Assert.IsTrue(mSettings.BreadcrumbsMemberBlocks, 'Unterblock');
  Assert.IsTrue(mSettings.BreadcrumbsVisibilityMark, 'Sichtbarkeitsmarke');
  Assert.IsTrue(mSettings.BreadcrumbsDeclarationBlocks, 'Deklarationsblock');
  Assert.IsTrue(mSettings.BreadcrumbsConditionals, 'Bedingungszweig');
  Assert.IsTrue(mSettings.BreadcrumbsRegions, 'Region');
  Assert.IsFalse(mSettings.BreadcrumbsStatements, 'Rahmen im Rumpf: Vorgabe aus');
  Assert.IsTrue(mSettings.BreadcrumbsSectionCounts, 'Mitgliederzahl');
  Assert.IsTrue(mSettings.BreadcrumbsSectionAppend, 'Neue Zeile am Ende von');
  Assert.IsTrue(mSettings.BreadcrumbsSectionCreate, 'Abschnitt anlegen');
  Assert.AreEqual(0, mSettings.SectionAppendKey, 'ohne Taste');
  Assert.IsTrue(mSettings.BreadcrumbsContextMenu, 'Rechtsklick-Menü');
  Assert.IsTrue(mSettings.BreadcrumbsOverloads, 'Überladungen');
  Assert.IsTrue(mSettings.BreadcrumbsInterfaces, 'Interface-Marke');
  Assert.IsTrue(mSettings.BreadcrumbsMetrics, 'Kennzahlen-Karte');
  Assert.IsTrue(mSettings.MouseNavButtons, 'Maustasten');
  Assert.IsTrue(mSettings.BreadcrumbsIdeColors, 'Farben der IDE');
  Assert.IsTrue(mSettings.BreadcrumbsHideIdeToolbar, 'Navigationsleiste der IDE aus');
  Assert.AreEqual($60BE, mSettings.BreadcrumbsKey, 'Strg+Umschalt+.');
  SetBreadcrumbsOptions(mSettings);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  AssertBreadcrumbsLoaded(mLoaded);
  mLoaded.BreadcrumbsKey := -5;
  mLoaded.Normalize;
  Assert.AreEqual(0, mLoaded.BreadcrumbsKey);
end;
procedure TAtlasViewSettingsTests.JumpToMatchOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.JumpToMatch);
  Assert.AreEqual($40BA, mSettings.JumpToMatchKey, 'Strg+Ü');
  Assert.AreEqual($60BA, mSettings.JumpToMatchSelectKey, 'Strg+Umschalt+Ü');
  mSettings.JumpToMatch := False;
  mSettings.JumpToMatchKey := $4042;
  mSettings.JumpToMatchSelectKey := 0;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.JumpToMatch);
  Assert.AreEqual($4042, mLoaded.JumpToMatchKey);
  Assert.AreEqual(0, mLoaded.JumpToMatchSelectKey);
  mLoaded.JumpToMatchKey := $1FFFF;
  mLoaded.Normalize;
  Assert.AreEqual($FFFF, mLoaded.JumpToMatchKey);
end;
procedure TAtlasViewSettingsTests.StickyScrollOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #506: nicht mehr experimentell, also an; drei Zeilen; Grenzen 1 bis 10.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'StickyScroll'));
  Assert.AreEqual(3, NumberSetting(mSettings, 'StickyScrollMaxLines'));
  PutSetting(mSettings, 'StickyScroll', True);
  PutSetting(mSettings, 'StickyScrollMaxLines', 5);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'StickyScroll'));
  Assert.AreEqual(5, NumberSetting(mLoaded, 'StickyScrollMaxLines'));
  PutSetting(mLoaded, 'StickyScrollMaxLines', 0);
  mLoaded.Normalize;
  Assert.AreEqual(TAtlasStructureSettings.cMinStickyLines, NumberSetting(mLoaded, 'StickyScrollMaxLines'));
  PutSetting(mLoaded, 'StickyScrollMaxLines', 99);
  mLoaded.Normalize;
  Assert.AreEqual(TAtlasStructureSettings.cMaxStickyLines, NumberSetting(mLoaded, 'StickyScrollMaxLines'));
  // #1230: if/else-Blöcke an, ab 25 Zeilen; Grenzen 5 bis 1000.
  Assert.IsTrue(FlagSetting(mSettings, 'StickyScrollBlocks'));
  Assert.AreEqual(25, NumberSetting(mSettings, 'StickyScrollBlockMinLines'));
  PutSetting(mSettings, 'StickyScrollBlocks', False);
  PutSetting(mSettings, 'StickyScrollBlockMinLines', 40);
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'StickyScrollBlocks'));
  Assert.AreEqual(40, NumberSetting(mLoaded, 'StickyScrollBlockMinLines'));
  PutSetting(mLoaded, 'StickyScrollBlockMinLines', 1);
  mLoaded.Normalize;
  Assert.AreEqual(TAtlasStructureSettings.cMinStickyBlockLines, NumberSetting(mLoaded, 'StickyScrollBlockMinLines'));
  // Was der Kopf zeigt: Typen und Routinen an, weitere Anweisungsblöcke aus; jede Art einzeln gespeichert.
  Assert.IsTrue(FlagSetting(mSettings, 'StickyScrollTypes') and FlagSetting(mSettings, 'StickyScrollRoutines'));
  Assert.IsFalse(FlagSetting(mSettings, 'StickyScrollLoops') or FlagSetting(mSettings, 'StickyScrollTry') or
    FlagSetting(mSettings, 'StickyScrollCase') or
    FlagSetting(mSettings, 'StickyScrollWith'));
  PutSetting(mSettings, 'StickyScrollTypes', False);
  PutSetting(mSettings, 'StickyScrollLoops', True);
  PutSetting(mSettings, 'StickyScrollCase', True);
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'StickyScrollTypes'));
  Assert.IsTrue(FlagSetting(mLoaded, 'StickyScrollRoutines'));
  Assert.IsTrue(FlagSetting(mLoaded, 'StickyScrollLoops'));
  Assert.IsFalse(FlagSetting(mLoaded, 'StickyScrollTry'));
  Assert.IsTrue(FlagSetting(mLoaded, 'StickyScrollCase'));
  Assert.IsFalse(FlagSetting(mLoaded, 'StickyScrollWith'));
end;
procedure TAtlasViewSettingsTests.MinimapOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #873: experimentell, also aus; Vorgaben laut Issue; Speichern, Laden, Klemmen.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(FlagSetting(mSettings, 'Minimap'));
  Assert.AreEqual('characters', TextSetting(mSettings, 'MinimapRender'));
  Assert.AreEqual(120, NumberSetting(mSettings, 'MinimapWidth'));
  Assert.AreEqual(2, NumberSetting(mSettings, 'MinimapScale'));
  Assert.AreEqual(120, NumberSetting(mSettings, 'MinimapMaxColumn'));
  Assert.AreEqual('right', TextSetting(mSettings, 'MinimapSide'));
  Assert.AreEqual('always', TextSetting(mSettings, 'MinimapShowSlider'));
  Assert.IsTrue(FlagSetting(mSettings, 'MinimapSectionHeaders') and
    FlagSetting(mSettings, 'MinimapHighlightMethod') and FlagSetting(mSettings, 'MinimapMarkers') and
    FlagSetting(mSettings, 'MinimapClickJumps'));
  Assert.IsFalse(FlagSetting(mSettings, 'MinimapNoticeShown'));
  PutSetting(mSettings, 'Minimap', True);
  PutSetting(mSettings, 'MinimapRender', 'blocks');
  PutSetting(mSettings, 'MinimapWidth', 90);
  PutSetting(mSettings, 'MinimapScale', 3);
  PutSetting(mSettings, 'MinimapMaxColumn', 80);
  PutSetting(mSettings, 'MinimapSide', 'left');
  PutSetting(mSettings, 'MinimapShowSlider', 'mouseover');
  PutSetting(mSettings, 'MinimapSectionHeaders', False);
  PutSetting(mSettings, 'MinimapHighlightMethod', False);
  PutSetting(mSettings, 'MinimapMarkers', False);
  PutSetting(mSettings, 'MinimapClickJumps', False);
  PutSetting(mSettings, 'MinimapNoticeShown', True);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'Minimap'));
  Assert.AreEqual('blocks', TextSetting(mLoaded, 'MinimapRender'));
  Assert.AreEqual(90, NumberSetting(mLoaded, 'MinimapWidth'));
  Assert.AreEqual(3, NumberSetting(mLoaded, 'MinimapScale'));
  Assert.AreEqual(80, NumberSetting(mLoaded, 'MinimapMaxColumn'));
  Assert.AreEqual('left', TextSetting(mLoaded, 'MinimapSide'));
  Assert.AreEqual('mouseover', TextSetting(mLoaded, 'MinimapShowSlider'));
  Assert.IsFalse(FlagSetting(mLoaded, 'MinimapSectionHeaders') or FlagSetting(mLoaded, 'MinimapHighlightMethod') or
    FlagSetting(mLoaded, 'MinimapMarkers') or
    FlagSetting(mLoaded, 'MinimapClickJumps'));
  Assert.IsTrue(FlagSetting(mLoaded, 'MinimapNoticeShown'));
  PutSetting(mLoaded, 'MinimapRender', 'pixel');
  PutSetting(mLoaded, 'MinimapSide', 'oben');
  PutSetting(mLoaded, 'MinimapShowSlider', '');
  PutSetting(mLoaded, 'MinimapWidth', 1);
  PutSetting(mLoaded, 'MinimapScale', 9);
  PutSetting(mLoaded, 'MinimapMaxColumn', 100000);
  mLoaded.Normalize;
  Assert.AreEqual('characters', TextSetting(mLoaded, 'MinimapRender'));
  Assert.AreEqual('right', TextSetting(mLoaded, 'MinimapSide'));
  Assert.AreEqual('always', TextSetting(mLoaded, 'MinimapShowSlider'));
  Assert.AreEqual(TAtlasOverviewSettings.cMinMinimapWidth, NumberSetting(mLoaded, 'MinimapWidth'));
  Assert.AreEqual(TAtlasOverviewSettings.cMaxMinimapScale, NumberSetting(mLoaded, 'MinimapScale'));
  Assert.AreEqual(TAtlasOverviewSettings.cMaxMinimapColumn, NumberSetting(mLoaded, 'MinimapMaxColumn'));
end;
procedure TAtlasViewSettingsTests.GitChangeOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.GitGutter);
  Assert.AreEqual('workingCopy', mSettings.GitGutterBase, 'wie vor #898');
  Assert.IsTrue(FlagSetting(mSettings, 'ShelveHunks'));
  Assert.IsTrue(FlagSetting(mSettings, 'GitInlineDiff'));
  Assert.IsTrue(FlagSetting(mSettings, 'GitStageHunks'));
  Assert.IsFalse(FlagSetting(mSettings, 'GitBlame'), 'blame nur auf Wunsch');
  Assert.AreEqual($C022, mSettings.NextChangeKey, 'Strg+Alt+Bild↓');
  Assert.AreEqual($C021, mSettings.PreviousChangeKey, 'Strg+Alt+Bild↑');
  mSettings.GitGutter := False;
  mSettings.GitGutterBase := 'branch:develop';
  PutSetting(mSettings, 'ShelveHunks', False);
  PutSetting(mSettings, 'GitInlineDiff', False);
  PutSetting(mSettings, 'GitStageHunks', False);
  PutSetting(mSettings, 'GitBlame', True);
  mSettings.NextChangeKey := 0;
  mSettings.PreviousChangeKey := $4074;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.GitGutter);
  Assert.AreEqual('branch:develop', mLoaded.GitGutterBase);
  Assert.IsFalse(FlagSetting(mLoaded, 'ShelveHunks'));
  Assert.IsFalse(FlagSetting(mLoaded, 'GitInlineDiff'));
  Assert.IsFalse(FlagSetting(mLoaded, 'GitStageHunks'));
  Assert.IsTrue(FlagSetting(mLoaded, 'GitBlame'));
  Assert.AreEqual(0, mLoaded.NextChangeKey);
  Assert.AreEqual($4074, mLoaded.PreviousChangeKey);
  mLoaded.NextChangeKey := -1;
  mLoaded.PreviousChangeKey := $20000;
  mLoaded.Normalize;
  Assert.AreEqual(0, mLoaded.NextChangeKey);
  Assert.AreEqual($FFFF, mLoaded.PreviousChangeKey);
end;
procedure TAtlasViewSettingsTests.GutterColumnOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // Atlas-Spalte in der Zeilenleiste (#768): Hauptschalter und Unterschalter standardmäßig an, je einzeln aus.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.GutterColumn);
  Assert.IsTrue(FlagSetting(mSettings, 'GutterColumnProblems'));
  Assert.IsTrue(FlagSetting(mSettings, 'GutterColumnCodeActions'));
  Assert.IsTrue(FlagSetting(mSettings, 'GutterColumnOverrides'));
  mSettings.GutterColumn := False;
  PutSetting(mSettings, 'GutterColumnCodeActions', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.GutterColumn);
  Assert.IsTrue(FlagSetting(mLoaded, 'GutterColumnProblems'));
  Assert.IsFalse(FlagSetting(mLoaded, 'GutterColumnCodeActions'));
  Assert.IsTrue(FlagSetting(mLoaded, 'GutterColumnOverrides'));
  PutSetting(mLoaded, 'GutterColumnOverrides', False);
  mLoaded.Save(mStore);
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Load(mStore);
  Assert.IsFalse(FlagSetting(mSettings, 'GutterColumnOverrides'));
end;
procedure TAtlasViewSettingsTests.SelectionMatchesOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.SelectionMatches);
  Assert.AreEqual(3, mSettings.SelectionMatchesMinLength);
  Assert.IsFalse(mSettings.SelectionMatchesCaseSensitive);
  Assert.IsFalse(mSettings.SelectionMatchesWholeWord);
  Assert.IsTrue(mSettings.SelectionMatchesNavigateF3);
  Assert.AreEqual(1000, mSettings.SelectionMatchesMaxMatches);
  mSettings.SelectionMatches := False;
  mSettings.SelectionMatchesMinLength := 5;
  mSettings.SelectionMatchesCaseSensitive := True;
  mSettings.SelectionMatchesWholeWord := True;
  mSettings.SelectionMatchesNavigateF3 := False;
  mSettings.SelectionMatchesMaxMatches := 250;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.SelectionMatches);
  Assert.AreEqual(5, mLoaded.SelectionMatchesMinLength);
  Assert.IsTrue(mLoaded.SelectionMatchesCaseSensitive);
  Assert.IsTrue(mLoaded.SelectionMatchesWholeWord);
  Assert.IsFalse(mLoaded.SelectionMatchesNavigateF3);
  Assert.AreEqual(250, mLoaded.SelectionMatchesMaxMatches);
  // Grenzen: Mindestlänge 1 bis 100, Treffer 1 bis 100000.
  mLoaded.SelectionMatchesMinLength := 0;
  mLoaded.SelectionMatchesMaxMatches := 0;
  mLoaded.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMinSelectionMatchLength, mLoaded.SelectionMatchesMinLength);
  Assert.AreEqual(TAtlasPluginSettings.cMinSelectionMatches, mLoaded.SelectionMatchesMaxMatches);
  mLoaded.SelectionMatchesMinLength := 500;
  mLoaded.SelectionMatchesMaxMatches := 5000000;
  mLoaded.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMaxSelectionMatchLength, mLoaded.SelectionMatchesMinLength);
  Assert.AreEqual(TAtlasPluginSettings.cMaxSelectionMatches, mLoaded.SelectionMatchesMaxMatches);
end;
procedure TAtlasViewSettingsTests.ExpressionTypeOptions;
var
  mSettings: TAtlasPluginSettings;
begin
  // Typ des markierten Ausdrucks (#689): an, mit Umwandlungen und Wert, Strg+Umschalt+T.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.ExpressionType);
  Assert.IsTrue(FlagSetting(mSettings, 'ExpressionTypeConversions'));
  Assert.IsTrue(FlagSetting(mSettings, 'ExpressionTypeConstValue'));
  Assert.IsTrue(FlagSetting(mSettings, 'ExpressionTypeRadix'));
  Assert.AreEqual($6054, mSettings.ExpressionTypeKey, 'Strg+Umschalt+T');
  mSettings.ExpressionTypeKey := $1FFFF;
  mSettings.Normalize;
  Assert.AreEqual($FFFF, mSettings.ExpressionTypeKey);
  mSettings.ExpressionTypeKey := -3;
  mSettings.Normalize;
  Assert.AreEqual(0, mSettings.ExpressionTypeKey);
end;
procedure TAtlasViewSettingsTests.OverviewRulerOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'OverviewRuler'));
  Assert.AreEqual('diagnostics,search,changes,breakpoints,bookmarks,cursor',
    TextSetting(mSettings, 'OverviewRulerKinds'));
  PutSetting(mSettings, 'OverviewRuler', False);
  PutSetting(mSettings, 'OverviewRulerKinds', 'changes,diagnostics');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'OverviewRuler'));
  mLoaded.Normalize;
  Assert.AreEqual('diagnostics,changes', TextSetting(mLoaded, 'OverviewRulerKinds'), 'feste Reihenfolge');
  PutSetting(mLoaded, 'OverviewRulerKinds', 'gibtsnicht, cursor');
  mLoaded.Normalize;
  Assert.AreEqual('cursor', TextSetting(mLoaded, 'OverviewRulerKinds'));
  PutSetting(mLoaded, 'OverviewRulerKinds', '');
  mLoaded.Normalize;
  Assert.AreEqual('', TextSetting(mLoaded, 'OverviewRulerKinds'), 'leer = keine Marken');
end;
procedure TAtlasViewSettingsTests.HideElementOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.BlockEndLabels, 'Blockende-Beschriftung standardmäßig an');
  Assert.AreEqual($40BE, mSettings.HideElementKey, 'Strg+.');
  mSettings.HideElementKey := -5;
  mSettings.Normalize;
  Assert.AreEqual(0, mSettings.HideElementKey, 'negativ = keine Taste');
  Assert.AreEqual(25, TAtlasPluginSettings.Defaults.BlockEndLabelsMinLines, 'Mindestlänge (#620)');
  Assert.IsTrue(mSettings.DimUnusedUses, 'ungenutzte uses standardmäßig abgeblendet (#621)');
  Assert.IsTrue(mSettings.HighlightMovableUses, 'verschiebbare uses standardmäßig hervorgehoben (#2465)');
  // Fehlertext am Zeilenende, Zähler und Sprungtasten (#509).
  Assert.AreEqual('errors', mSettings.InlineDiagnostics);
  Assert.IsTrue(mSettings.ProblemsStatusCounter);
  Assert.AreEqual($C077, mSettings.NextProblemKey);
  Assert.AreEqual($E077, mSettings.PreviousProblemKey);
  mSettings.InlineDiagnostics := 'ALL';
  mSettings.Normalize;
  Assert.AreEqual('all', mSettings.InlineDiagnostics, 'Schreibweise des Schemas');
  mSettings.InlineDiagnostics := 'unsinn';
  mSettings.Normalize;
  Assert.AreEqual('errors', mSettings.InlineDiagnostics, 'Unbekanntes = Vorgabe');
  mSettings.BlockEndLabelsMinLines := 0;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMinBlockEndLines, mSettings.BlockEndLabelsMinLines, 'unten begrenzt');
  mSettings.BlockEndLabelsMinLines := 5000;
  CheckDebugClamps(mSettings);
  Assert.AreEqual(TAtlasPluginSettings.cMaxBlockEndLines, mSettings.BlockEndLabelsMinLines, 'oben begrenzt');
  SetHideElementOptions(mSettings);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  AssertHideElementLoaded(mLoaded);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasViewSettingsTests);

end.
