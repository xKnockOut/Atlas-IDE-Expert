/// <summary>Wirksame Einstellungen des IDE-Plugins: alle Bereiche in einem Record, mit Vorgaben, Grenzen, Laden und
/// Speichern.</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins (#227, Teil Vervollständigung), ohne VCL und
/// ohne Registry: Vorgaben, Grenzen, Lesen und Schreiben über eine Ablage (TAtlasSettingsIo).
/// Die IDE-Schicht speichert in HKCU\Software\Atlas\IdePlugin, Tests im
/// Arbeitsspeicher. Breiten in logischen Pixeln (96 dpi, #412).
/// Die Server-Einstellungen unter den Feldern (Index, Speicher, XMLDoc,
/// Inlay-Hints, Schnellbefehle, Kompilieren nach dem Speichern) liegen in
/// %APPDATA%\Atlas\settings.json; TAtlasRoutedSettingsStore leitet sie dorthin
/// (Atlas.Plugin.Settings.Scopes).
/// Die Felder liegen je Bereich in Atlas.Plugin.Settings.Values.&lt;Bereich&gt; (Records je Bereich nach x-area des
/// Plugin-Schemas); TAtlasPluginSettings reicht sie als Eigenschaften durch, die Zugriffe bleiben gleich.
/// Platform (#2929), damit Module die Werte ohne Fachcode von Base lesen; Laden und Speichern über
/// IAtlasSettingsStore bietet Atlas.Plugin.Settings.StoreIo.
/// </remarks>
unit Atlas.Plugin.Settings.Values;

interface

uses
  Atlas.Plugin.Settings.Values.Assistants,
  Atlas.Plugin.Settings.Values.Bookmarks,
  Atlas.Plugin.Settings.Values.Build,
  Atlas.Plugin.Settings.Values.CodeActions,
  Atlas.Plugin.Settings.Values.Completion,
  Atlas.Plugin.Settings.Values.Debug,
  Atlas.Plugin.Settings.Values.Editor,
  Atlas.Plugin.Settings.Values.Editor.StickyScroll,
  Atlas.Plugin.Settings.Values.Editor.UnitSearch,
  Atlas.Plugin.Settings.Values.General,
  Atlas.Plugin.Settings.Values.Highlighting,
  Atlas.Plugin.Settings.Values.Issues,
  Atlas.Plugin.Settings.Values.Keys,
  Atlas.Plugin.Settings.Values.Rules,
  Atlas.Plugin.Settings.Values.Snippets,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.Values.VersionControl,
  Atlas.Plugin.Settings.Values.Welcome;

type
  /// <summary>Wirksame Werte ohne Kopie, für häufige Abfragen beim Zeichnen.</summary>
  PAtlasPluginSettings = ^TAtlasPluginSettings;

  TAtlasPluginSettings = record
  public const
    /// <summary>Wie TAtlasPluginRecorder.cMinThresholdMs/cMaxThresholdMs (Diagnose-Fenster).</summary>
    cMinSlowThreshold = 1;
    cMaxSlowThreshold = 1000;
  private
    FCompletion: TAtlasPluginCompletionSettings;
    FEditingKeys: TAtlasPluginEditingKeysSettings;
    FKeyPriorities: TAtlasPluginKeyPrioritiesSettings;
    FEditorTyping: TAtlasPluginEditorTypingSettings;
    FGeneralServer: TAtlasPluginGeneralServerSettings;
    FHighlighting: TAtlasPluginHighlightingSettings;
    FEditorInsight: TAtlasPluginEditorInsightSettings;
    FBookmarks: TAtlasPluginBookmarksSettings;
    FNavigationKeys: TAtlasPluginNavigationKeysSettings;
    FEditorNavigation: TAtlasPluginEditorNavigationSettings;
    FRules: TAtlasPluginRulesSettings;
    FBuild: TAtlasPluginBuildSettings;
    FCodeActions: TAtlasPluginCodeActionsSettings;
    FDebug: TAtlasPluginDebugSettings;
    FSnippets: TAtlasPluginSnippetsSettings;
    FGeneral: TAtlasPluginGeneralSettings;
    FUnitSearch: TAtlasPluginUnitSearchSettings;
    FStickyScroll: TAtlasPluginStickyScrollSettings;
    FEditorView: TAtlasPluginEditorViewSettings;
    FIssues: TAtlasPluginIssuesSettings;
    FWelcome: TAtlasPluginWelcomeSettings;
    FWelcomeTiles: TAtlasPluginWelcomeTilesSettings;
    FIssueWork: TAtlasPluginIssueWorkSettings;
    FVcs: TAtlasPluginVcsSettings;
    FAssistants: TAtlasPluginAssistantsSettings;
    /// <summary>Alle Bereiche lesen oder schreiben, je nach Richtung von AIo.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  public const
    cMinVisibleRows = Atlas.Plugin.Settings.Values.Completion.cMinVisibleRows;
    cMaxVisibleRows = Atlas.Plugin.Settings.Values.Completion.cMaxVisibleRows;
    cMinListWidth = Atlas.Plugin.Settings.Values.Completion.cMinListWidth;
    cMaxPanelWidth = Atlas.Plugin.Settings.Values.Completion.cMaxPanelWidth;
    cMinProviderTimeLimit = Atlas.Plugin.Settings.Values.General.cMinProviderTimeLimit;
    cMaxXmlDocLines = Atlas.Plugin.Settings.Values.Editor.cMaxXmlDocLines;
    cMaxHoverMembersLines = Atlas.Plugin.Settings.Values.Editor.cMaxHoverMembersLines;
    cMinPeekLines = Atlas.Plugin.Settings.Values.Editor.cMinPeekLines;
    cMaxPeekLines = Atlas.Plugin.Settings.Values.Editor.cMaxPeekLines;
    cMinImpactDepth = Atlas.Plugin.Settings.Values.Editor.cMinImpactDepth;
    cMaxImpactDepth = Atlas.Plugin.Settings.Values.Editor.cMaxImpactDepth;
    cMinTestsAffectedDepth = Atlas.Plugin.Settings.Values.Build.cMinTestsAffectedDepth;
    cMaxTestsAffectedDepth = Atlas.Plugin.Settings.Values.Build.cMaxTestsAffectedDepth;
    cMinTestsCoveredByDepth = Atlas.Plugin.Settings.Values.Build.cMinTestsCoveredByDepth;
    cMaxTestsCoveredByDepth = Atlas.Plugin.Settings.Values.Build.cMaxTestsCoveredByDepth;
    cMinTestsFromDebugStopMaxArray = Atlas.Plugin.Settings.Values.Debug.cMinTestsFromDebugStopMaxArray;
    cMaxTestsFromDebugStopMaxArray = Atlas.Plugin.Settings.Values.Debug.cMaxTestsFromDebugStopMaxArray;
    cMinTestsUntestedWarnPercent = Atlas.Plugin.Settings.Values.Build.cMinTestsUntestedWarnPercent;
    cMaxTestsUntestedWarnPercent = Atlas.Plugin.Settings.Values.Build.cMaxTestsUntestedWarnPercent;
    cMinTestsOnSaveMax = Atlas.Plugin.Settings.Values.Build.cMinTestsOnSaveMax;
    cMaxTestsOnSaveMax = Atlas.Plugin.Settings.Values.Build.cMaxTestsOnSaveMax;
    cMinTestsSlowMs = Atlas.Plugin.Settings.Values.Build.cMinTestsSlowMs;
    cMaxTestsSlowMs = Atlas.Plugin.Settings.Values.Build.cMaxTestsSlowMs;
    cMinTestsTestTimeoutSec = Atlas.Plugin.Settings.Values.Build.cMinTestsTestTimeoutSec;
    cMaxTestsTestTimeoutSec = Atlas.Plugin.Settings.Values.Build.cMaxTestsTestTimeoutSec;
    cMinTestsRepeatCount = Atlas.Plugin.Settings.Values.Build.cMinTestsRepeatCount;
    cMaxTestsRepeatCount = Atlas.Plugin.Settings.Values.Build.cMaxTestsRepeatCount;
    cMinTestsFlakyRuns = Atlas.Plugin.Settings.Values.Build.cMinTestsFlakyRuns;
    cMaxTestsFlakyRuns = Atlas.Plugin.Settings.Values.Build.cMaxTestsFlakyRuns;
    cMinTestsBenchmarkRuns = Atlas.Plugin.Settings.Values.Build.cMinTestsBenchmarkRuns;
    cMaxTestsBenchmarkRuns = Atlas.Plugin.Settings.Values.Build.cMaxTestsBenchmarkRuns;
    cMinTestsSlowdownFactor = Atlas.Plugin.Settings.Values.Build.cMinTestsSlowdownFactor;
    cMaxTestsSlowdownFactor = Atlas.Plugin.Settings.Values.Build.cMaxTestsSlowdownFactor;
    cMinTestsSlowdownMinMs = Atlas.Plugin.Settings.Values.Build.cMinTestsSlowdownMinMs;
    cMaxTestsSlowdownMinMs = Atlas.Plugin.Settings.Values.Build.cMaxTestsSlowdownMinMs;
    cMinTestsBisectRepeats = Atlas.Plugin.Settings.Values.Build.cMinTestsBisectRepeats;
    cMaxTestsBisectRepeats = Atlas.Plugin.Settings.Values.Build.cMaxTestsBisectRepeats;
    cMinTestsMutationTimeoutSec = Atlas.Plugin.Settings.Values.Build.cMinTestsMutationTimeoutSec;
    cMaxTestsMutationTimeoutSec = Atlas.Plugin.Settings.Values.Build.cMaxTestsMutationTimeoutSec;
    cMinTestsProfileWideUnits = Atlas.Plugin.Settings.Values.Build.cMinTestsProfileWideUnits;
    cMaxTestsProfileWideUnits = Atlas.Plugin.Settings.Values.Build.cMaxTestsProfileWideUnits;
    cMinTestsBoundaryMax = Atlas.Plugin.Settings.Values.Build.cMinTestsBoundaryMax;
    cMaxTestsBoundaryMax = Atlas.Plugin.Settings.Values.Build.cMaxTestsBoundaryMax;
    cMinTestsLogMaxLines = Atlas.Plugin.Settings.Values.Build.cMinTestsLogMaxLines;
    cMaxTestsLogMaxLines = Atlas.Plugin.Settings.Values.Build.cMaxTestsLogMaxLines;
    cMinAssistantsContextSelectionMax = Atlas.Plugin.Settings.Values.Build.cMinAssistantsContextSelectionMax;
    cMaxAssistantsContextSelectionMax = Atlas.Plugin.Settings.Values.Build.cMaxAssistantsContextSelectionMax;
    cMinAssistantsLogMax = Atlas.Plugin.Settings.Values.Build.cMinAssistantsLogMax;
    cMaxAssistantsLogMax = Atlas.Plugin.Settings.Values.Build.cMaxAssistantsLogMax;
    cMinDataFlowDepth = Atlas.Plugin.Settings.Values.Editor.cMinDataFlowDepth;
    cMaxDataFlowDepth = Atlas.Plugin.Settings.Values.Editor.cMaxDataFlowDepth;
    cMinStickyLines = Atlas.Plugin.Settings.Values.Editor.StickyScroll.cMinStickyLines;
    cMaxStickyLines = Atlas.Plugin.Settings.Values.Editor.StickyScroll.cMaxStickyLines;
    cMinStickyBlockLines = Atlas.Plugin.Settings.Values.Editor.StickyScroll.cMinStickyBlockLines;
    cMinSelectionMatchLength = Atlas.Plugin.Settings.Values.Highlighting.cMinSelectionMatchLength;
    cMaxSelectionMatchLength = Atlas.Plugin.Settings.Values.Highlighting.cMaxSelectionMatchLength;
    cMinSelectionMatches = Atlas.Plugin.Settings.Values.Highlighting.cMinSelectionMatches;
    cMaxSelectionMatches = Atlas.Plugin.Settings.Values.Highlighting.cMaxSelectionMatches;
    cMinMinimapWidth = Atlas.Plugin.Settings.Values.Editor.cMinMinimapWidth;
    cMaxMinimapWidth = Atlas.Plugin.Settings.Values.Editor.cMaxMinimapWidth;
    cMinMinimapScale = Atlas.Plugin.Settings.Values.Editor.cMinMinimapScale;
    cMaxMinimapScale = Atlas.Plugin.Settings.Values.Editor.cMaxMinimapScale;
    cMinMinimapColumn = Atlas.Plugin.Settings.Values.Editor.cMinMinimapColumn;
    cMaxMinimapColumn = Atlas.Plugin.Settings.Values.Editor.cMaxMinimapColumn;
    cMinCounterpartWidth = Atlas.Plugin.Settings.Values.Editor.cMinCounterpartWidth;
    cMaxCounterpartWidth = Atlas.Plugin.Settings.Values.Editor.cMaxCounterpartWidth;
    cMinBlockEndLines = Atlas.Plugin.Settings.Values.Editor.cMinBlockEndLines;
    cMaxBlockEndLines = Atlas.Plugin.Settings.Values.Editor.cMaxBlockEndLines;
    cMinInlineValuesPerLine = Atlas.Plugin.Settings.Values.Debug.cMinInlineValuesPerLine;
    cMinMemoryTimelineIntervalMs = Atlas.Plugin.Settings.Values.Debug.cMinMemoryTimelineIntervalMs;
    cMaxMemoryTimelineIntervalMs = Atlas.Plugin.Settings.Values.Debug.cMaxMemoryTimelineIntervalMs;
    cMinProfilerIntervalMs = Atlas.Plugin.Settings.Values.Debug.cMinProfilerIntervalMs;
    cMaxProfilerIntervalMs = Atlas.Plugin.Settings.Values.Debug.cMaxProfilerIntervalMs;
    cMinWhyHereDepth = Atlas.Plugin.Settings.Values.Debug.cMinWhyHereDepth;
    cMaxWhyHereDepth = Atlas.Plugin.Settings.Values.Debug.cMaxWhyHereDepth;
    cMinVariablesSearchDepth = Atlas.Plugin.Settings.Values.Debug.cMinVariablesSearchDepth;
    cMaxVariablesSearchDepth = Atlas.Plugin.Settings.Values.Debug.cMaxVariablesSearchDepth;
    cMinVariablesSearchLimit = Atlas.Plugin.Settings.Values.Debug.cMinVariablesSearchLimit;
    cMaxVariablesSearchLimit = Atlas.Plugin.Settings.Values.Debug.cMaxVariablesSearchLimit;
    cMinPredictLines = Atlas.Plugin.Settings.Values.Debug.cMinPredictLines;
    cMaxPredictLines = Atlas.Plugin.Settings.Values.Debug.cMaxPredictLines;
    cMinHoverMaxChildren = Atlas.Plugin.Settings.Values.Debug.cMinHoverMaxChildren;
    cMaxHoverMaxChildren = Atlas.Plugin.Settings.Values.Debug.cMaxHoverMaxChildren;
    cMaxQuickChordWait = Atlas.Plugin.Settings.Values.Bookmarks.cMaxQuickChordWait;
    cMinRecursionDepth = Atlas.Plugin.Settings.Values.Editor.cMinRecursionDepth;
    cMaxRecursionDepth = Atlas.Plugin.Settings.Values.Editor.cMaxRecursionDepth;
    cMaxOpenDelay = Atlas.Plugin.Settings.Values.Completion.cMaxOpenDelay;
    cMaxMemoryBudgetMb = Atlas.Plugin.Settings.Values.General.cMaxMemoryBudgetMb;
    cMaxCheckThreads = Atlas.Plugin.Settings.Values.General.cMaxCheckThreads;
    cMinSafeStartupTimeout = Atlas.Plugin.Settings.Values.General.cMinSafeStartupTimeout;
    cMaxSafeSettingsHistory = Atlas.Plugin.Settings.Values.General.cMaxSafeSettingsHistory;
    cMinUndoDepth = Atlas.Plugin.Settings.Values.Editor.cMinUndoDepth;
    cMaxUndoDepth = Atlas.Plugin.Settings.Values.Editor.cMaxUndoDepth;
    cMinUndoMaxSizeMb = Atlas.Plugin.Settings.Values.Editor.cMinUndoMaxSizeMb;
    cMaxUndoMaxSizeMb = Atlas.Plugin.Settings.Values.Editor.cMaxUndoMaxSizeMb;
    cMinNewCodeDays = Atlas.Plugin.Settings.Values.Editor.cMinNewCodeDays;
    cMaxNewCodeDays = Atlas.Plugin.Settings.Values.Editor.cMaxNewCodeDays;
    cMaxSearchHistory = Atlas.Plugin.Settings.Values.Editor.cMaxSearchHistory;
    cMinContinueCount = Atlas.Plugin.Settings.Values.Welcome.cMinContinueCount;
    cMaxContinueCount = Atlas.Plugin.Settings.Values.Welcome.cMaxContinueCount;
    cMinContinueIssuesCount = Atlas.Plugin.Settings.Values.Welcome.cMinContinueIssuesCount;
    cMaxContinueIssuesCount = Atlas.Plugin.Settings.Values.Welcome.cMaxContinueIssuesCount;
    cMinTrendPoints = Atlas.Plugin.Settings.Values.Welcome.cMinTrendPoints;
    cMaxTrendPoints = Atlas.Plugin.Settings.Values.Welcome.cMaxTrendPoints;
    cMinTestFailures = Atlas.Plugin.Settings.Values.Welcome.cMinTestFailures;
    cMaxTestFailures = Atlas.Plugin.Settings.Values.Welcome.cMaxTestFailures;
    cMinCiIntervalMinutes = Atlas.Plugin.Settings.Values.Welcome.cMinCiIntervalMinutes;
    cMaxCiIntervalMinutes = Atlas.Plugin.Settings.Values.Welcome.cMaxCiIntervalMinutes;
    cDefaultCiProvider = Atlas.Plugin.Settings.Values.Welcome.cDefaultCiProvider;
    cIssuesStartBranch = Atlas.Plugin.Settings.Values.Issues.cIssuesStartBranch;
    cIssuesStartRemember = Atlas.Plugin.Settings.Values.Issues.cIssuesStartRemember;
    cDefaultIssuesEndComment = Atlas.Plugin.Settings.Values.Issues.cDefaultIssuesEndComment;
    cDefaultIssuesReviewComment = Atlas.Plugin.Settings.Values.Issues.cDefaultIssuesReviewComment;
    cDefaultIssuesCommentSnippets = Atlas.Plugin.Settings.Values.Issues.cDefaultIssuesCommentSnippets;
    cMaxIssuesTemplate = Atlas.Plugin.Settings.Values.Issues.cMaxIssuesTemplate;
    cMinIssuesIdleMinutes = Atlas.Plugin.Settings.Values.Issues.cMinIssuesIdleMinutes;
    cMaxIssuesTimeRounding = Atlas.Plugin.Settings.Values.Issues.cMaxIssuesTimeRounding;
    cMinIssuesNotifyMinutes = Atlas.Plugin.Settings.Values.Issues.cMinIssuesNotifyMinutes;
    cDefaultIssuesNotifyMinutes = Atlas.Plugin.Settings.Values.Issues.cDefaultIssuesNotifyMinutes;
    cMinIssuesFinishCheckSeconds = Atlas.Plugin.Settings.Values.Issues.cMinIssuesFinishCheckSeconds;
    cMaxIssuesFinishCheckSeconds = Atlas.Plugin.Settings.Values.Issues.cMaxIssuesFinishCheckSeconds;
    cDefaultIssuesFinishCheckSeconds = Atlas.Plugin.Settings.Values.Issues.cDefaultIssuesFinishCheckSeconds;
    cDefaultIssuesAiSummaryComments = Atlas.Plugin.Settings.Values.Issues.cDefaultIssuesAiSummaryComments;
    cIssuesSprintAsk = Atlas.Plugin.Settings.Values.Issues.cIssuesSprintAsk;
    cIssuesSprintAlways = Atlas.Plugin.Settings.Values.Issues.cIssuesSprintAlways;
    cIssuesSprintNever = Atlas.Plugin.Settings.Values.Issues.cIssuesSprintNever;
    cIssuesMentionUnit = Atlas.Plugin.Settings.Values.Issues.cIssuesMentionUnit;
    cIssuesMentionSymbol = Atlas.Plugin.Settings.Values.Issues.cIssuesMentionSymbol;
    cIssuesMentionLine = Atlas.Plugin.Settings.Values.Issues.cIssuesMentionLine;
    cIssuesGitHubStateProject = Atlas.Plugin.Settings.Values.Issues.cIssuesGitHubStateProject;
    cIssuesGitHubStateLabel = Atlas.Plugin.Settings.Values.Issues.cIssuesGitHubStateLabel;
    cBeginEndAlways = Atlas.Plugin.Settings.Values.Editor.cBeginEndAlways;
    cBeginEndMultiLine = Atlas.Plugin.Settings.Values.Editor.cBeginEndMultiLine;
    cBeginEndNever = Atlas.Plugin.Settings.Values.Editor.cBeginEndNever;
    cTryKindFinally = Atlas.Plugin.Settings.Values.Editor.cTryKindFinally;
    cTryKindExcept = Atlas.Plugin.Settings.Values.Editor.cTryKindExcept;
    cTryKindAsk = Atlas.Plugin.Settings.Values.Editor.cTryKindAsk;
    cPasteAsRecord = Atlas.Plugin.Settings.Values.Editor.cPasteAsRecord;
    cPasteAsClass = Atlas.Plugin.Settings.Values.Editor.cPasteAsClass;
    cMultiCursorModifierAlt = Atlas.Plugin.Settings.Values.Editor.cMultiCursorModifierAlt;
    cMultiCursorModifierCtrl = Atlas.Plugin.Settings.Values.Editor.cMultiCursorModifierCtrl;
    cMultiCursorBoxShortLinesEnd = Atlas.Plugin.Settings.Values.Editor.cMultiCursorBoxShortLinesEnd;
    cMultiCursorBoxShortLinesSkip = Atlas.Plugin.Settings.Values.Editor.cMultiCursorBoxShortLinesSkip;
    cDesignerSearchWindow = Atlas.Plugin.Settings.Values.Editor.cDesignerSearchWindow;
    cHelpSourceOnline = Atlas.Plugin.Settings.Values.General.cHelpSourceOnline;
    cHelpSourceLocal = Atlas.Plugin.Settings.Values.General.cHelpSourceLocal;
    cDocVisibilityPublished = Atlas.Plugin.Settings.Values.General.cDocVisibilityPublished;
    cDocVisibilityPublic = Atlas.Plugin.Settings.Values.General.cDocVisibilityPublic;
    cDocVisibilityProtected = Atlas.Plugin.Settings.Values.General.cDocVisibilityProtected;
    cDocVisibilityAll = Atlas.Plugin.Settings.Values.General.cDocVisibilityAll;
    cDesignerSearchPopup = Atlas.Plugin.Settings.Values.Editor.cDesignerSearchPopup;
    cDesignerScopeForm = Atlas.Plugin.Settings.Values.Editor.cDesignerScopeForm;
    cDesignerUsagesUnit = Atlas.Plugin.Settings.Values.Editor.cDesignerUsagesUnit;
    cDesignerUsagesProject = Atlas.Plugin.Settings.Values.Editor.cDesignerUsagesProject;
    cDesignerUsagesGroup = Atlas.Plugin.Settings.Values.Editor.cDesignerUsagesGroup;
    cDesignerLayoutPrevious = Atlas.Plugin.Settings.Values.Editor.cDesignerLayoutPrevious;
    cDesignerLayoutDefault = Atlas.Plugin.Settings.Values.Editor.cDesignerLayoutDefault;
    cDesignerScopeParent = Atlas.Plugin.Settings.Values.Editor.cDesignerScopeParent;
    cDesignerSetsLocal = Atlas.Plugin.Settings.Values.Editor.cDesignerSetsLocal;
    cDesignerSetsShared = Atlas.Plugin.Settings.Values.Editor.cDesignerSetsShared;
    cDesignerGroupsAltClick = Atlas.Plugin.Settings.Values.Editor.cDesignerGroupsAltClick;
    cDesignerGroupsDoubleClick = Atlas.Plugin.Settings.Values.Editor.cDesignerGroupsDoubleClick;
    cFitSourceCaption = Atlas.Plugin.Settings.Values.Editor.cFitSourceCaption;
    cGapAnchorCenter = Atlas.Plugin.Settings.Values.Editor.cGapAnchorCenter;
    cGapAnchorFirst = Atlas.Plugin.Settings.Values.Editor.cGapAnchorFirst;
    cGapAnchorLast = Atlas.Plugin.Settings.Values.Editor.cGapAnchorLast;
    cResizeModeDelta = Atlas.Plugin.Settings.Values.Editor.cResizeModeDelta;
    cResizeModeAlign = Atlas.Plugin.Settings.Values.Editor.cResizeModeAlign;
    cSelectionBarAuto = Atlas.Plugin.Settings.Values.Editor.cSelectionBarAuto;
    cSelectionBarShortcut = Atlas.Plugin.Settings.Values.Editor.cSelectionBarShortcut;
    cFitSourceText = Atlas.Plugin.Settings.Values.Editor.cFitSourceText;
    cFitSourceItems = Atlas.Plugin.Settings.Values.Editor.cFitSourceItems;
    cButtonBarBottomRight = Atlas.Plugin.Settings.Values.Editor.cButtonBarBottomRight;
    cButtonBarBottomLeft = Atlas.Plugin.Settings.Values.Editor.cButtonBarBottomLeft;
    cButtonBarRightTop = Atlas.Plugin.Settings.Values.Editor.cButtonBarRightTop;
    cButtonBarRightBottom = Atlas.Plugin.Settings.Values.Editor.cButtonBarRightBottom;
    cLabelLeft = Atlas.Plugin.Settings.Values.Editor.cLabelLeft;
    cLabelAbove = Atlas.Plugin.Settings.Values.Editor.cLabelAbove;
    cGridLabelLeft = Atlas.Plugin.Settings.Values.Editor.cGridLabelLeft;
    cGridLabelRight = Atlas.Plugin.Settings.Values.Editor.cGridLabelRight;
    cGridLabelAbove = Atlas.Plugin.Settings.Values.Editor.cGridLabelAbove;
    cMinNotificationEntries = Atlas.Plugin.Settings.Values.General.cMinNotificationEntries;
    cMaxNotificationEntries = Atlas.Plugin.Settings.Values.General.cMaxNotificationEntries;
    cDefaultTrendSeries = Atlas.Plugin.Settings.Values.Welcome.cDefaultTrendSeries;
    cMaxPairGuideWidth = Atlas.Plugin.Settings.Values.Highlighting.cMaxPairGuideWidth;
    cMinPairGuideOpacity = Atlas.Plugin.Settings.Values.Highlighting.cMinPairGuideOpacity;
    cDefaultHelpReportUrl = Atlas.Plugin.Settings.Values.Welcome.cDefaultHelpReportUrl;
  public
    /// <summary>Vorgaben aller Bereiche.</summary>
    class function Defaults: TAtlasPluginSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Vorgaben, dann die Werte aus AStore, in ihre Grenzen gebracht.</summary>
    procedure LoadFrom(const AStore: TAtlasSettingsIo);
    /// <summary>Werte in ihre Grenzen bringen und nach AStore schreiben.</summary>
    procedure SaveTo(const AStore: TAtlasSettingsIo);
    /// <summary>Rechtsklick auf das Statusfeld öffnet die Schnellschalter (StatusFieldToggles).</summary>
    function StatusTogglesOnRightClick: Boolean;
    /// <summary>Doppelklick auf das Statusfeld öffnet die Schnellschalter (StatusFieldToggles).</summary>
    function StatusTogglesOnDoubleClick: Boolean;
    /// <summary>Statusfeld zeigt den Fortschritt des Symbol-Index (IndexProgressPlace).</summary>
    function IndexProgressInField: Boolean;
    /// <summary>Titel des Menüs Atlas zeigt den Fortschritt (IndexProgressPlace, Statusfeld aus).</summary>
    function IndexProgressInMenu: Boolean;
    /// <summary>Plugin eingeschaltet und Problem-Markierungen an.</summary>
    function ProblemMarksOn: Boolean;
    /// <summary>Plugin eingeschaltet und Marken folgen ihrer Zeile sofort (#1818, editor.trackLines).</summary>
    function TrackLinesOn: Boolean;
    /// <summary>Hauptschalter (#407): aus = eingebaute Code Insight der IDE.</summary>
    property Enabled: Boolean read FCompletion.Enabled write FCompletion.Enabled;
    /// <summary>Sichtbare Zeilen der Liste (#413).</summary>
    property VisibleRows: Integer read FCompletion.VisibleRows write FCompletion.VisibleRows;
    /// <summary>Von Hand gezogene Breite der Liste, 0 = automatisch (#416).</summary>
    property ListWidth: Integer read FCompletion.ListWidth write FCompletion.ListWidth;
    /// <summary>Breite des Detailpanels (#416).</summary>
    property PanelWidth: Integer read FCompletion.PanelWidth write FCompletion.PanelWidth;
    /// <summary>Detailpanel eingeklappt (#428).</summary>
    property PanelCollapsed: Boolean read FCompletion.PanelCollapsed write FCompletion.PanelCollapsed;
    /// <summary>Gewählter Eintrag mit Rahmen und Marke statt nur farbig (#447).</summary>
    property SelectionMarker: Boolean read FCompletion.SelectionMarker write FCompletion.SelectionMarker;
    /// <summary>Klammern beim Übernehmen von Methoden (#430).</summary>
    property AutoParentheses: Boolean read FCompletion.AutoParentheses write FCompletion.AutoParentheses;
    /// <summary>Schreibweise des getippten Worts beim Übernehmen korrigieren (#433).</summary>
    property FixCase: Boolean read FCompletion.FixCase write FCompletion.FixCase;
    /// <summary>Übernehmen über "(", ";" und "." (#429).</summary>
    property CommitCharacters: Boolean read FCompletion.CommitCharacters write FCompletion.CommitCharacters;
    /// <summary>Unit beim Übernehmen automatisch in uses eintragen (#180).</summary>
    property AutoUses: Boolean read FCompletion.AutoUses write FCompletion.AutoUses;
    /// <summary>Parameter-Hint bei "(" und "," (#436).</summary>
    property ParameterHints: Boolean read FCompletion.ParameterHints write FCompletion.ParameterHints;
    /// <summary>Platzhalter von Format im Parameter-Hint zuordnen und im Editor einfärben (#451).</summary>
    property FormatPlaceholders: Boolean read FCompletion.FormatPlaceholders write FCompletion.FormatPlaceholders;
    /// <summary>Erlaubte Werte im Parameter-Hint (#2584).</summary>
    property ParameterValues: Boolean read FCompletion.ParameterValues write FCompletion.ParameterValues;
    /// <summary>Nach "%" im Formatstring Platzhalter vorschlagen (completion.formatSpecifiers, #2579).</summary>
    property FormatSpecifiers: Boolean read FCompletion.FormatSpecifiers write FCompletion.FormatSpecifiers;
    /// <summary>Millisekunden zwischen automatischem Auslösen (".") und dem Öffnen der Liste (ARG-046).</summary>
    property OpenDelayMs: Integer read FCompletion.OpenDelayMs write FCompletion.OpenDelayMs;
    /// <summary>Tastenkürzel der Befehlspalette und der Syntaxprüfung (TShortCut, 0 = keins, #494).</summary>
    property PaletteKey: Integer read FEditingKeys.PaletteKey write FEditingKeys.PaletteKey;
    /// <summary>Tastenkürzel der Befehlspalette und der Syntaxprüfung (TShortCut, 0 = keins, #494).</summary>
    property CheckKey: Integer read FEditingKeys.CheckKey write FEditingKeys.CheckKey;
    /// <summary>Kürzel auch belegen, wenn die IDE oder eine andere Erweiterung es schon nutzt.</summary>
    property PaletteKeyPriority: Boolean read FKeyPriorities.PaletteKeyPriority write FKeyPriorities.PaletteKeyPriority;
    /// <summary>Kürzel auch belegen, wenn die IDE oder eine andere Erweiterung es schon nutzt.</summary>
    property CheckKeyPriority: Boolean read FKeyPriorities.CheckKeyPriority write FKeyPriorities.CheckKeyPriority;
    /// <summary>Eigene Tasten für Vervollständigung und Parameter-Hint (#494), 0 = die Taste der IDE
    /// (Strg+Leer bzw. Strg+Umschalt+Leer über Code Insight); sonst belegt Atlas sie zusätzlich.</summary>
    property CompletionKey: Integer read FEditingKeys.CompletionKey write FEditingKeys.CompletionKey;
    /// <summary>Eigene Tasten für Vervollständigung und Parameter-Hint (#494), 0 = die Taste der IDE
    /// (Strg+Leer bzw. Strg+Umschalt+Leer über Code Insight); sonst belegt Atlas sie zusätzlich.</summary>
    property SignatureKey: Integer read FEditingKeys.SignatureKey write FEditingKeys.SignatureKey;
    /// <summary>Kürzel auch belegen, wenn die IDE oder eine andere Erweiterung es schon nutzt.</summary>
    property CompletionKeyPriority: Boolean read FKeyPriorities.CompletionKeyPriority
      write FKeyPriorities.CompletionKeyPriority;
    /// <summary>Kürzel auch belegen, wenn die IDE oder eine andere Erweiterung es schon nutzt.</summary>
    property SignatureKeyPriority: Boolean read FKeyPriorities.SignatureKeyPriority
      write FKeyPriorities.SignatureKeyPriority;
    /// <summary>Filter-Chips über der Liste (#422).</summary>
    property FilterChips: Boolean read FCompletion.FilterChips write FCompletion.FilterChips;
    /// <summary>Lernende Gewichtung (#418).</summary>
    property Learning: Boolean read FCompletion.Learning write FCompletion.Learning;
    /// <summary>Favoriten anheften (#458): Strg+D bzw. Stern in der Liste, angeheftete Einträge stehen oben;
    /// gespeichert in %APPDATA%\Atlas\favorites.json.</summary>
    property Favorites: Boolean read FCompletion.Favorites write FCompletion.Favorites;
    /// <summary>Geerbte Member nachrangig und gruppiert (#419).</summary>
    property GroupInherited: Boolean read FCompletion.GroupInherited write FCompletion.GroupInherited;
    /// <summary>Marke „Zweig 0“ an Feldern varianter Records (#846, completion.variantBranch).</summary>
    property CompletionVariantBranch: Boolean read FCompletion.CompletionVariantBranch
      write FCompletion.CompletionVariantBranch;
    /// <summary>Gruppe „Enthält“, Abblenden unpassender Typen und Reihenfolge nach dem Verlauf der Routine
    /// (completion.expectedTypeGroups, #3233, #3248).</summary>
    property CompletionExpectedTypeGroups: Boolean read FCompletion.CompletionExpectedTypeGroups
      write FCompletion.CompletionExpectedTypeGroups;
    /// <summary>Beim Tippen nur Treffer (filter), alle Einträge mit Treffern oben (all) oder Treffer und darunter
    /// gedämpft der Rest (rest) (completion.listMode, #497).</summary>
    property CompletionListMode: string read FCompletion.CompletionListMode write FCompletion.CompletionListMode;
    /// <summary>Wo der Listenmodus gilt: Mitgliederlisten nach "." (members) oder überall (everywhere)
    /// (completion.listMode.scope, #497).</summary>
    property CompletionListScope: string read FCompletion.CompletionListScope write FCompletion.CompletionListScope;
    /// <summary>Gelernte Vorschläge als Schattentext nach einem Auslöser (#1890, suggestions.learned).</summary>
    property SuggestionsLearned: Boolean read FCompletion.SuggestionsLearned write FCompletion.SuggestionsLearned;
    /// <summary>Absicherung nach .Create als Schattentext nach Enter (suggestions.guard, #3254).</summary>
    property SuggestionsGuard: Boolean read FCompletion.SuggestionsGuard write FCompletion.SuggestionsGuard;
    /// <summary>Tipp-Pause bis zum Vorschlag in ms (suggestions.delayMs).</summary>
    property SuggestionsDelayMs: Integer read FCompletion.SuggestionsDelayMs write FCompletion.SuggestionsDelayMs;
    /// <summary>Mindestanteil der Folge an allen Folgen des Auslösers in % (suggestions.minShare).</summary>
    property SuggestionsMinShare: Integer read FCompletion.SuggestionsMinShare write FCompletion.SuggestionsMinShare;
    /// <summary>Mindestzahl der Stellen im Projekt (suggestions.minCount).</summary>
    property SuggestionsMinCount: Integer read FCompletion.SuggestionsMinCount write FCompletion.SuggestionsMinCount;
    /// <summary>Annehmen und Verwerfen je Muster zählen und die Reihenfolge danach richten
    /// (suggestions.learnFromUsage).</summary>
    property SuggestionsLearnFromUsage: Boolean read FCompletion.SuggestionsLearnFromUsage
      write FCompletion.SuggestionsLearnFromUsage;
    /// <summary>Vorschau des gewählten Eintrags im Editor (#434).</summary>
    property Preview: Boolean read FCompletion.Preview write FCompletion.Preview;
    /// <summary>Eigener Hover-Tooltip (#442).</summary>
    property HoverTooltip: Boolean read FEditorTyping.HoverTooltip write FEditorTyping.HoverTooltip;
    /// <summary>Ab so vielen Millisekunden ohne Antwort gilt die IDE als hängend (#501).</summary>
    property HangThresholdMs: Integer read FGeneralServer.HangThresholdMs write FGeneralServer.HangThresholdMs;
    /// <summary>Zeitlimit für Aufrufe von Datenquellen aus dem Hauptthread (#493); länger gilt als Fehler.</summary>
    property ProviderTimeLimitMs: Integer read FGeneralServer.ProviderTimeLimitMs
      write FGeneralServer.ProviderTimeLimitMs;
    /// <summary>Hinweis im Meldungsfenster nach langen Hängern (ab 2 s, #501).</summary>
    property HangHint: Boolean read FGeneralServer.HangHint write FGeneralServer.HangHint;
    /// <summary>Extern geänderte Dateien ohne eigene Änderungen still neu laden (#536).</summary>
    property ReloadExternal: Boolean read FEditorTyping.ReloadExternal write FEditorTyping.ReloadExternal;
    /// <summary>Klammer- und Blockpaare nach Tiefe färben (#514).</summary>
    property PairColors: Boolean read FHighlighting.PairColors write FHighlighting.PairColors;
    /// <summary>Inaktive {$IFDEF}-Zweige im Editor ausgrauen (#615).</summary>
    property InactiveDim: Boolean read FHighlighting.InactiveDim write FHighlighting.InactiveDim;
    /// <summary>Änderungen des Servers an nicht geöffneten Dateien: im Editor öffnen (an) oder
    /// direkt auf die Platte schreiben (aus, #397).</summary>
    property OpenForEdits: Boolean read FEditorTyping.OpenForEdits write FEditorTyping.OpenForEdits;
    /// <summary>Parameternamen vor Literal-Argumenten als Inlay-Hints (#401); standardmäßig aus.</summary>
    property InlayHints: Boolean read FEditorInsight.InlayHints write FEditorInsight.InlayHints;
    /// <summary>Abgeleiteter Typ von var X := …, const X = … und for var X in … als Marke (#453,
    /// inlayHints.inferredTypes); unabhängig von InlayHints.</summary>
    property InlayTypeHints: Boolean read FEditorInsight.InlayTypeHints write FEditorInsight.InlayTypeHints;
    /// <summary>Symbole aus Include-Dateien hinter {$I} („definiert COMPLIB_VCL“, #860,
    /// inlayHints.includeDefines); unabhängig von InlayHints.</summary>
    property InlayDefineHints: Boolean read FEditorInsight.InlayDefineHints write FEditorInsight.InlayDefineHints;
    /// <summary>Code hinter Steuerzeichen wie ^C in Konstanten („#3“, #862, inlayHints.controlChars).</summary>
    property InlayCharHints: Boolean read FEditorInsight.InlayCharHints write FEditorInsight.InlayCharHints;
    /// <summary>Marke „braucht kein Self“ hinter Methoden, die Self nicht brauchen (#686,
    /// refactoring.methodKindMarker).</summary>
    property InlayMethodHints: Boolean read FEditorInsight.InlayMethodHints write FEditorInsight.InlayMethodHints;
    /// <summary>Beschriftung hinter dem end langer Blöcke (#620, editor.blockEndLabels): „// TKunde.Speichern“ in
    /// grauer Pille; Quelle sind die Endmarken des Servers (inlayHints.endMarkers, Mindestlänge
    /// inlayHints.endMarkerMinLines in atlas.json); unabhängig von InlayHints.</summary>
    property BlockEndLabels: Boolean read FEditorTyping.BlockEndLabels write FEditorTyping.BlockEndLabels;
    /// <summary>Beschriftung erst ab so vielen Zeilen Blocklänge (#620, editor.blockEndLabels.minLines); geht mit
    /// der Anfrage an den Server und ersetzt dort inlayHints.endMarkerMinLines.</summary>
    property BlockEndLabelsMinLines: Integer read FEditorTyping.BlockEndLabelsMinLines
      write FEditorTyping.BlockEndLabelsMinLines;
    /// <summary>Ungenutzte uses-Einträge abblenden (#621, editor.dimUnusedUses); der Tooltip nennt den Grund und
    /// bietet Entfernen und Verschieben an. Aus: weder Abblenden noch Hinweise.</summary>
    property DimUnusedUses: Boolean read FEditorTyping.DimUnusedUses write FEditorTyping.DimUnusedUses;
    /// <summary>uses-Einträge im interface, die nur die implementation braucht, in Hinweisfarbe zeichnen (#2465,
    /// editor.highlightMovableUses); folgt der Regel uses-only-in-implementation.</summary>
    property HighlightMovableUses: Boolean read FEditorTyping.HighlightMovableUses
      write FEditorTyping.HighlightMovableUses;
    /// <summary>Rekursionssymbol (↻) in der Rinne neben Aufrufen, die zur Methode zurückführen (#623,
    /// editor.recursionMarkers); der Tooltip zeigt die Kette, jede Methode anklickbar.</summary>
    property RecursionMarkers: Boolean read FEditorTyping.RecursionMarkers write FEditorTyping.RecursionMarkers;
    /// <summary>Höchstens so viele Methoden auf einem Kreis (#623, editor.recursionMarkers.depth).</summary>
    property RecursionMarkersDepth: Integer read FEditorTyping.RecursionMarkersDepth
      write FEditorTyping.RecursionMarkersDepth;
    /// <summary>Persönliche Notizen an Codezeilen (#545): Symbol in der Rinne, Befehle und Liste; gespeichert in
    /// %LOCALAPPDATA%\Atlas\Notes\, nie im Quelltext.</summary>
    property Notes: Boolean read FEditorInsight.Notes write FEditorInsight.Notes;
    /// <summary>Benannte Lesezeichen (#622, bookmarks.named): Befehle, Seitenfenster „Lesezeichen“ und Symbol in der
    /// Rinne; aus = die Funktion ruht, die nummerierten Lesezeichen der IDE bleiben unberührt.</summary>
    property BookmarksNamed: Boolean read FBookmarks.BookmarksNamed write FBookmarks.BookmarksNamed;
    /// <summary>Lesezeichen im Repository für das Team speichern (#622, bookmarks.shared): atlas-bookmarks.json
    /// statt der lokalen .atlas-bookmarks.json neben der .dproj.</summary>
    property BookmarksShared: Boolean read FBookmarks.BookmarksShared write FBookmarks.BookmarksShared;
    /// <summary>„Lesezeichen setzen…“ (#622, TShortCut, 0 = keins; Vorgabe Strg+Alt+K).</summary>
    property BookmarkKey: Integer read FNavigationKeys.BookmarkKey write FNavigationKeys.BookmarkKey;
    /// <summary>„Element ausblenden …“ (#628, TShortCut, 0 = keins; Vorgabe Strg+.): Menü „Ausblenden“ für das von
    /// Atlas gezeichnete Element in der Cursorzeile; ohne Element geht die Taste an die IDE (IDE Insight).</summary>
    property HideElementKey: Integer read FNavigationKeys.HideElementKey write FNavigationKeys.HideElementKey;
    /// <summary>Atlas-Suche ersetzt die IDE-Suche (#878, search.replaceIdeSearch): Strg+F öffnet die Suchleiste
    /// unter dem Editor, F3/Umschalt+F3 springen in der zuletzt benutzten Atlas-Suche; aus = Suchen der IDE wie
    /// bisher. Vorgabe an.</summary>
    property SearchReplaceIde: Boolean read FEditorNavigation.SearchReplaceIde write FEditorNavigation.SearchReplaceIde;
    /// <summary>Treffer der Atlas-Suche im Reiter „Atlas-Suche“ des Fensters Meldungen auflisten (#878,
    /// search.resultsInMessages; Enter bzw. „In Meldungen“ in der Suchleiste). Vorgabe an.</summary>
    property SearchResultsInMessages: Boolean read FEditorNavigation.SearchResultsInMessages
      write FEditorNavigation.SearchResultsInMessages;
    /// <summary>Treffer in den Meldungen nach Routine gruppieren (#2286, search.resultsByRoutine); aus = flache
    /// Liste. Vorgabe an.</summary>
    property SearchResultsByRoutine: Boolean read FEditorNavigation.SearchResultsByRoutine
      write FEditorNavigation.SearchResultsByRoutine;
    /// <summary>Treffer in Formulardateien mit Komponente und Eigenschaft, Doppelklick in den Designer (#2291,
    /// search.formHitsInDesigner). Vorgabe an.</summary>
    property SearchFormHitsInDesigner: Boolean read FEditorNavigation.SearchFormHitsInDesigner
      write FEditorNavigation.SearchFormHitsInDesigner;
    /// <summary>Ersetzen-Zeile der Suchleiste und Strg+H (#893, search.replace); aus = keine Ersetzen-Zeile, Strg+H
    /// gehört der IDE. Vorgabe an.</summary>
    property SearchReplace: Boolean read FEditorNavigation.SearchReplace write FEditorNavigation.SearchReplace;
    /// <summary>Option „.*“ (regulärer Ausdruck) und Vorschau in der Suchleiste (#893, search.regex). Vorgabe an.
    /// </summary>
    property SearchRegex: Boolean read FEditorNavigation.SearchRegex write FEditorNavigation.SearchRegex;
    /// <summary>Länge des Such- und Ersetzen-Verlaufs (#893, search.history; 0 = kein Verlauf, Vorgabe 20).
    /// </summary>
    property SearchHistory: Integer read FEditorNavigation.SearchHistory write FEditorNavigation.SearchHistory;
    /// <summary>Höchstzahl festgehaltener Trefferlisten der Atlas-Suche (#2292, search.keptResults; 0 = Festhalten
    /// aus, Vorgabe 5); die älteste fällt weg.</summary>
    property SearchKeptResults: Integer read FEditorNavigation.SearchKeptResults
      write FEditorNavigation.SearchKeptResults;
    /// <summary>Bereiche „Offene Dateien“, „Projekt“, „Projektgruppe“ in der Suchleiste (#893, search.multiFile).
    /// Vorgabe an.</summary>
    property SearchMultiFile: Boolean read FEditorNavigation.SearchMultiFile write FEditorNavigation.SearchMultiFile;
    /// <summary>Feld „Dateien“ (Dateimasken) in der Suchleiste bei Suchen über Dateien (#2287, search.fileMasks).
    /// Vorgabe an.</summary>
    property SearchFileMasks: Boolean read FEditorNavigation.SearchFileMasks write FEditorNavigation.SearchFileMasks;
    /// <summary>Masken, die eine neue Suche im leeren Feld vorfindet (#2287, search.fileMasks.default). Vorgabe leer.
    /// </summary>
    property SearchFileMasksDefault: string read FEditorNavigation.SearchFileMasksDefault
      write FEditorNavigation.SearchFileMasksDefault;
    /// <summary>Schalter „AB“ (Schreibweise erhalten) in der Ersetzen-Zeile der Suchleiste (#2285,
    /// search.preserveCase). Vorgabe an.</summary>
    property SearchPreserveCase: Boolean read FEditorNavigation.SearchPreserveCase
      write FEditorNavigation.SearchPreserveCase;
    /// <summary>„Alle markieren“ in der Suchleiste (#2284, search.selectAll): jeder Treffer wird eine Mehrfachmarke.
    /// Vorgabe an.</summary>
    property SearchSelectAll: Boolean read FEditorNavigation.SearchSelectAll
      write FEditorNavigation.SearchSelectAll;
    /// <summary>Schalter „Wert“ in der Suchleiste (#2607, search.value): Zahlen und Farben in allen Schreibweisen.
    /// Vorgabe an.</summary>
    property SearchValue: Boolean read FEditorNavigation.SearchValue write FEditorNavigation.SearchValue;
    /// <summary>Mit „Wert“ auch Systemfarben gleichen Standardwerts (#2607, search.valueSystemColors). Vorgabe aus.
    /// </summary>
    property SearchValueSystemColors: Boolean read FEditorNavigation.SearchValueSystemColors
      write FEditorNavigation.SearchValueSystemColors;
    /// <summary>Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“ in der Suchleiste (#2289, search.history.vcs). Vorgabe
    /// an.</summary>
    property SearchHistoryVcs: Boolean read FEditorNavigation.SearchHistoryVcs
      write FEditorNavigation.SearchHistoryVcs;
    /// <summary>Suche nach Bedeutung in der Befehlspalette mit „?“ (#2294, search.meaning). Vorgabe an.</summary>
    property SearchMeaning: Boolean read FEditorNavigation.SearchMeaning write FEditorNavigation.SearchMeaning;
    /// <summary>Befehl „Herkunft einer Ausgabe“ (#2613, search.output). Vorgabe an.</summary>
    property SearchOutput: Boolean read FEditorNavigation.SearchOutput write FEditorNavigation.SearchOutput;
    /// <summary>Eigene Regex-Bausteine für das Menü am Schalter „.*“ (#2293, search.regexSnippets) als JSON-Text
    /// (Liste aus name und pattern). Vorgabe '[]'.</summary>
    property SearchRegexSnippets: string read FEditorNavigation.SearchRegexSnippets
      write FEditorNavigation.SearchRegexSnippets;
    /// <summary>Suchleiste mit Ersetzen-Zeile (#893, TShortCut, 0 = keine; Vorgabe Strg+H); nur mit
    /// search.replaceIdeSearch und search.replace.</summary>
    property SearchReplaceKey: Integer read FNavigationKeys.SearchReplaceKey write FNavigationKeys.SearchReplaceKey;
    /// <summary>Beim Tippen zum ersten Treffer der Unit bzw. des Bereichs springen statt zum nächsten ab der
    /// Cursorposition (#1242, search.fromFirstHit). Vorgabe aus.</summary>
    property SearchFromFirstHit: Boolean read FEditorNavigation.SearchFromFirstHit
      write FEditorNavigation.SearchFromFirstHit;
    /// <summary>Taste für die Atlas-Suchleiste (#878, TShortCut, 0 = keine; Vorgabe Strg+F).</summary>
    property SearchKey: Integer read FNavigationKeys.SearchKey write FNavigationKeys.SearchKey;
    /// <summary>Nächster Treffer der letzten Atlas-Suche (#878; Vorgabe F3).</summary>
    property SearchNextKey: Integer read FNavigationKeys.SearchNextKey write FNavigationKeys.SearchNextKey;
    /// <summary>Voriger Treffer der letzten Atlas-Suche (#878; Vorgabe Umschalt+F3).</summary>
    property SearchPreviousKey: Integer read FNavigationKeys.SearchPreviousKey write FNavigationKeys.SearchPreviousKey;
    /// <summary>„In Methode suchen“ (#877): Suchleiste mit Bereich Methode und dem Bezeichner am Cursor; gilt
    /// auch mit search.replaceIdeSearch aus (Vorgabe Strg+Umschalt+Alt+F).</summary>
    property SearchMethodKey: Integer read FNavigationKeys.SearchMethodKey write FNavigationKeys.SearchMethodKey;
    /// <summary>Aktuelle Trefferliste der Atlas-Suche festhalten (#2292, keys.searchKeepResults; in der Suchleiste
    /// und im Editor; Vorgabe Strg+Umschalt+Enter).</summary>
    property SearchKeepResultsKey: Integer read FNavigationKeys.SearchKeepResultsKey
      write FNavigationKeys.SearchKeepResultsKey;
    /// <summary>Alle Treffer der Atlas-Suche als Mehrfachmarken (#2284, keys.searchSelectAll; in der Suchleiste;
    /// Vorgabe Alt+Enter).</summary>
    property SearchSelectAllKey: Integer read FNavigationKeys.SearchSelectAllKey
      write FNavigationKeys.SearchSelectAllKey;
    /// <summary>Pfad zu AtlasServer.exe; leer: neben dem Plugin bzw. Output\Win64\Debug\Bin.</summary>
    property ServerPath: string read FGeneralServer.ServerPath write FGeneralServer.ServerPath;
    /// <summary>Blocklinien in den Paarfarben statt der Strukturhervorhebung der IDE (#514).</summary>
    property PairGuides: Boolean read FHighlighting.PairGuides write FHighlighting.PairGuides;
    /// <summary>Schlüsselwörter der Anweisung (if, then, else, for, do, procedure …) in der Farbe ihres
    /// Blocks; Blocklinien beginnen an der Anweisung (#653). Wirkt nur mit PairColors.</summary>
    property PairOwners: Boolean read FHighlighting.PairOwners write FHighlighting.PairOwners;
    /// <summary>Breite der Blocklinien in Pixeln bei 100 % (1–3, #653).</summary>
    property PairGuideWidth: Integer read FHighlighting.PairGuideWidth write FHighlighting.PairGuideWidth;
    /// <summary>Deckkraft der Blocklinien in Prozent; der Rest ist Hintergrund.</summary>
    property PairGuideOpacity: Integer read FHighlighting.PairGuideOpacity write FHighlighting.PairGuideOpacity;
    /// <summary>Eigene Paarfarben je Thema („#RRGGBB,…“, fünf Stück); leer = Standardpalette.</summary>
    property PairColorsLight: string read FHighlighting.PairColorsLight write FHighlighting.PairColorsLight;
    /// <summary>Eigene Paarfarben je Thema („#RRGGBB,…“, fünf Stück); leer = Standardpalette.</summary>
    property PairColorsDark: string read FHighlighting.PairColorsDark write FHighlighting.PairColorsDark;
    /// <summary>Lokale Routinen abheben (#1788).</summary>
    property NestedRoutines: string read FHighlighting.NestedRoutines write FHighlighting.NestedRoutines;
    /// <summary>Zeilen lokaler Routinen schwach in ihrer Farbe hinterlegen (#1788).</summary>
    property NestedRoutineBand: Boolean read FHighlighting.NestedRoutineBand write FHighlighting.NestedRoutineBand;
    /// <summary>Eigene Farbe lokaler Routinen je Thema („#RRGGBB“); leer = Palette (#1788).</summary>
    property NestedRoutineColorLight: string read FHighlighting.NestedRoutineColorLight
      write FHighlighting.NestedRoutineColorLight;
    /// <summary>Eigene Farbe lokaler Routinen je Thema („#RRGGBB“); leer = Palette (#1788).</summary>
    property NestedRoutineColorDark: string read FHighlighting.NestedRoutineColorDark
      write FHighlighting.NestedRoutineColorDark;
    /// <summary>Probleme im Editor unterstreichen und im Meldungsfenster auflisten (#398).</summary>
    property Problems: Boolean read FEditorInsight.Problems write FEditorInsight.Problems;
    /// <summary>Probleme zusätzlich im Meldungsfenster auflisten (Gruppe „Atlas-Probleme“); nur mit Problems. Seit
    /// Fenster „Atlas-Prüfung“ (#909) Vorgabe aus. Registry-Name ProblemsMessageList: Der frühere Name ProblemsList
    /// trug bei fast allen Installationen die alte Vorgabe „an“, weil Save alle Werte schreibt; er gilt bewusst nicht
    /// mehr (kein x-renamedFrom).
    /// </summary>
    property ProblemsMessageList: Boolean read FRules.ProblemsMessageList write FRules.ProblemsMessageList;
    /// <summary>Fenster „Atlas-Prüfung“ (#909): verfügbar (aus = kein Menüeintrag, kein Fenster); nur mit Problems.
    /// </summary>
    property ProblemsWindow: Boolean read FRules.ProblemsWindow write FRules.ProblemsWindow;
    /// <summary>Bereich des Fensters: 'file', 'project', 'group' (Vorgabe).</summary>
    property ProblemsWindowScope: string read FRules.ProblemsWindowScope write FRules.ProblemsWindowScope;
    /// <summary>Einzelne Projekte der Gruppe in der Bereichsliste des Fensters (#1843).</summary>
    property ProblemsWindowScopeProjects: Boolean read FRules.ProblemsWindowScopeProjects
      write FRules.ProblemsWindowScopeProjects;
    /// <summary>Gewähltes Einzelprojekt (Name ohne Endung) bei Bereich 'project' (#1843); '' = aktives Projekt.
    /// </summary>
    property ProblemsWindowScopeProject: string read FRules.ProblemsWindowScopeProject
      write FRules.ProblemsWindowScopeProject;
    /// <summary>Gruppierung: 'none', 'file' (Vorgabe), 'rule', 'category'.</summary>
    property ProblemsWindowGroupBy: string read FRules.ProblemsWindowGroupBy write FRules.ProblemsWindowGroupBy;
    /// <summary>Spalten mit Reihenfolge, Breite und Sichtbarkeit ("kind:70,-rule,…", TAtlasFindings.ParseColumns); '' =
    /// alle in der Vorgabe-Reihenfolge.</summary>
    property ProblemsWindowColumns: string read FRules.ProblemsWindowColumns write FRules.ProblemsWindowColumns;
    /// <summary>Ausgeblendete Elemente der Werkzeugleiste und Statuszeile (#3541, TAtlasProblemsBar); '' = alle
    /// sichtbar.</summary>
    property ProblemsWindowHiddenControls: string read FRules.ProblemsWindowHiddenControls
      write FRules.ProblemsWindowHiddenControls;
    /// <summary>Compilermeldungen (dcc) im Fenster mit anzeigen.</summary>
    property ProblemsWindowCompiler: Boolean read FRules.ProblemsWindowCompiler write FRules.ProblemsWindowCompiler;
    /// <summary>Eintrag zur Cursorzeile im Fenster markieren.</summary>
    property ProblemsWindowFollowCursor: Boolean read FRules.ProblemsWindowFollowCursor
      write FRules.ProblemsWindowFollowCursor;
    /// <summary>Offene Units zuerst (#1108): aktive Unit oben angepinnt, geöffnete darunter, nicht geöffnete danach;
    /// Hauptschalter von ProblemsWindowClosedUnits und ProblemsWindowShowCleanActive.</summary>
    property ProblemsWindowOpenFirst: Boolean read FRules.ProblemsWindowOpenFirst write FRules.ProblemsWindowOpenFirst;
    /// <summary>Nicht geöffnete Units: 'dimmed' (Vorgabe, ausgegraut), 'normal' (nur einsortiert), 'hidden'.</summary>
    property ProblemsWindowClosedUnits: string read FRules.ProblemsWindowClosedUnits
      write FRules.ProblemsWindowClosedUnits;
    /// <summary>Aktive Unit auch ohne Befunde oben zeigen („Keine Befunde“ bzw. „wird geprüft …“).</summary>
    property ProblemsWindowShowCleanActive: Boolean read FRules.ProblemsWindowShowCleanActive
      write FRules.ProblemsWindowShowCleanActive;
    /// <summary>Hinweise, die der Editor nur abblendet (ungenutzte uses, uses nur für die implementation), auch im
    /// Fenster „Atlas-Prüfung“ auflisten (problems.window.hints); Vorgabe an.</summary>
    property ProblemsWindowHints: Boolean read FRules.ProblemsWindowHints write FRules.ProblemsWindowHints;
    /// <summary>Schalter „Nur neu“ im Fenster „Atlas-Prüfung“ (#2374, problems.newCode).</summary>
    property ProblemsNewCode: Boolean read FRules.ProblemsNewCode write FRules.ProblemsNewCode;
    /// <summary>Bestätigt der Build einen Atlas-Befund (gleiche Zeile, gleicher Code, #1024): 'merge' (Vorgabe)
    /// zeigt nur den Atlas-Befund mit Marke „Atlas + dcc“, 'both' beide Meldungen.</summary>
    property ProblemsCompilerMerge: string read FRules.ProblemsCompilerMerge write FRules.ProblemsCompilerMerge;
    /// <summary>Compilercode (E2035 …) in Meldung, Spalte „Compiler“ und Hover zeigen (#1024).</summary>
    property ProblemsShowCompilerCode: Boolean read FRules.ProblemsShowCompilerCode
      write FRules.ProblemsShowCompilerCode;
    /// <summary>Weg eines Datenflussbefunds zeigen (#2574, problems.findingPath): Marken ①②③ und Leiste im Editor,
    /// Unterzeilen im Fenster, „Pfad zeigen“ im Hover.</summary>
    property ProblemsFindingPath: Boolean read FRules.ProblemsFindingPath write FRules.ProblemsFindingPath;
    /// <summary>Leiste mit den Befundzahlen je Unit oben im Editor (#2571, problems.unitSummary).</summary>
    property ProblemsUnitSummary: Boolean read FRules.ProblemsUnitSummary write FRules.ProblemsUnitSummary;
    /// <summary>Ab so vielen Befunden einer Unit (Hinweise zählen mit) erscheint die Leiste (#2571,
    /// problems.unitSummaryMin, 1 bis 9999).</summary>
    property ProblemsUnitSummaryMin: Integer read FRules.ProblemsUnitSummaryMin write FRules.ProblemsUnitSummaryMin;
    /// <summary>So lange (ms ohne Änderung) werden neue Hinweise und Warnungen in der getippten Routine
    /// zurückgehalten (#2573, problems.typingHoldMs, 0 = aus, bis 30000).</summary>
    property ProblemsTypingHoldMs: Integer read FRules.ProblemsTypingHoldMs write FRules.ProblemsTypingHoldMs;
    /// <summary>Was zurückgehalten wird (#2573, problems.typingHoldSeverity): hints oder hintsAndWarnings.</summary>
    property ProblemsTypingHoldSeverity: string read FRules.ProblemsTypingHoldSeverity
      write FRules.ProblemsTypingHoldSeverity;
    /// <summary>Fehler der IDE (Error Insight) nach jeder Prüfung abfragen und im Fenster „Atlas-Prüfung“ neben die
    /// Atlas-Befunde stellen (#1819, problems.ideErrors); Vorgabe aus.</summary>
    property ProblemsIdeErrors: Boolean read FRules.ProblemsIdeErrors write FRules.ProblemsIdeErrors;
    /// <summary>Delphi-Version (CompilerVersion), in der ein Abruf von Error Insight zu lange dauerte; dort fragt Atlas
    /// nicht mehr nach, bis problems.ideErrors wieder eingeschaltet wird ('' = nie zu lange).</summary>
    property ProblemsIdeErrorsSlowIn: string read FRules.ProblemsIdeErrorsSlowIn write FRules.ProblemsIdeErrorsSlowIn;
    /// <summary>Fenster öffnen (TShortCut, 0 = keins; Vorgabe Strg+Alt+P).</summary>
    property ProblemsWindowKey: Integer read FNavigationKeys.ProblemsWindowKey write FNavigationKeys.ProblemsWindowKey;
    /// <summary>„Datei jetzt prüfen“ (#1744, keys.checkFile): offene Datei sofort prüfen, in jedem Modus von
    /// problems.update (TShortCut, 0 = keins; Vorgabe Strg+Umschalt+Alt+P).</summary>
    property CheckFileKey: Integer read FNavigationKeys.CheckFileKey write FNavigationKeys.CheckFileKey;
    /// <summary>Taste für „Issue anlegen …“ (#1268, keys.createIssue); 0 = keine.</summary>
    property CreateIssueKey: Integer read FEditingKeys.CreateIssueKey write FEditingKeys.CreateIssueKey;
    /// <summary>Kürzel „Zum interface-Teil“ (#1101, keys.gotoInterface); 0 = keins.</summary>
    property GotoInterfaceKey: Integer read FNavigationKeys.GotoInterfaceKey write FNavigationKeys.GotoInterfaceKey;
    /// <summary>Kürzel „Zum implementation-Teil“ (#1101, keys.gotoImplementation); 0 = keins.</summary>
    property GotoImplementationKey: Integer read FNavigationKeys.GotoImplementationKey
      write FNavigationKeys.GotoImplementationKey;
    /// <summary>Wann die offene Datei geprüft wird (problems.update): 'live' (beim Tippen, Vorgabe), 'save' (beim
    /// Speichern), 'manual' (nur auf Anforderung). Ersetzt ProblemsLive (#909).</summary>
    property ProblemsUpdate: string read FRules.ProblemsUpdate write FRules.ProblemsUpdate;
    /// <summary>Verzögerung der Live-Prüfung nach der letzten Änderung in ms (problems.liveDelayMs, 100 bis
    /// 10000).</summary>
    property ProblemsLiveDelayMs: Integer read FRules.ProblemsLiveDelayMs write FRules.ProblemsLiveDelayMs;
    /// <summary>„Alle sicheren Treffer korrigieren …“ im Fenster Atlas-Prüfung (#1352, fix.bulk).</summary>
    property FixBulk: Boolean read FRules.FixBulk write FRules.FixBulk;
    /// <summary>„Folgen prüfen …“ im Regel-Editor (#2602, rules.preview): Probelauf einer Regel vor dem Einschalten.
    /// </summary>
    property RulesPreview: Boolean read FRules.RulesPreview write FRules.RulesPreview;
    /// <summary>„Fehlalarm melden …“ im Fenster Atlas-Prüfung und im Befund-Hover (#2604, problems.reportFalseAlarm).
    /// </summary>
    property ProblemsReportFalseAlarm: Boolean read FRules.ProblemsReportFalseAlarm
      write FRules.ProblemsReportFalseAlarm;
    /// <summary>„Muster erkennen …“ auf der Seite Prüfregeln (#2614, ruleChecks.suppressionPatterns).</summary>
    property RuleChecksSuppressionPatterns: Boolean read FRules.RuleChecksSuppressionPatterns
      write FRules.RuleChecksSuppressionPatterns;
    /// <summary>Glühbirne und sichere Korrekturen für Compilermeldungen im Fenster Atlas-Prüfung (#2631,
    /// fix.compilerBulk).</summary>
    property FixCompilerBulk: Boolean read FRules.FixCompilerBulk write FRules.FixCompilerBulk;
    /// <summary>Fenster „Atlas-Baseline“ mit Abbauplan und Verlauf (#2606, ruleChecks.baselineView).</summary>
    property RuleChecksBaselineView: Boolean read FRules.RuleChecksBaselineView
      write FRules.RuleChecksBaselineView;
    /// <summary>„Regel daraus …“ im Kontextmenü des Editors und in der Palette (#2609, rules.fromExample).</summary>
    property RulesFromExample: Boolean read FRules.RulesFromExample write FRules.RulesFromExample;
    /// <summary>Aktionszeile im Befund-Hover (#909): Schnellkorrektur, für diese Zeile unterdrücken, Regel einstellen.
    /// </summary>
    property HoverProblemActions: Boolean read FEditorInsight.HoverProblemActions
      write FEditorInsight.HoverProblemActions;
    /// <summary>Compilermeldungen im Hover erklären (#54, hover.explainMessages): typische Ursache, Links
    /// „Erklären“ und „DocWiki“.</summary>
    property HoverExplainMessages: Boolean read FEditorInsight.HoverExplainMessages
      write FEditorInsight.HoverExplainMessages;
    /// <summary>„Erklären“ liest die Stelle der Meldung (#2618, hover.explainAtLocation); aus = nur die Erklärung.
    /// </summary>
    property HoverExplainAtLocation: Boolean read FEditorInsight.HoverExplainAtLocation
      write FEditorInsight.HoverExplainAtLocation;
    /// <summary>Link „Beispiel zeigen“ in der Aktionszeile des Befund-Hovers (#145, hover.ruleExamples): klappt
    /// Beschreibung und Beispiel falsch/richtig aus dem Regelkatalog auf.</summary>
    property HoverRuleExamples: Boolean read FEditorInsight.HoverRuleExamples
      write FEditorInsight.HoverRuleExamples;
    /// <summary>Zeilen der published-Mitglieder im Hover ohne Scrollen (#1841, hover.membersMaxLines);
    /// 0 = bis zur Bildschirmhöhe.</summary>
    property HoverMembersMaxLines: Integer read FEditorInsight.HoverMembersMaxLines
      write FEditorInsight.HoverMembersMaxLines;
    /// <summary>Parameter und Rückgabe im Hover immer offen, auch ohne XMLDoc (#1919, hover.signatureParams).
    /// </summary>
    property HoverSignatureParams: Boolean read FEditorInsight.HoverSignatureParams
      write FEditorInsight.HoverSignatureParams;
    /// <summary>Fehlertext am Zeilenende (#509): 'off', 'errors' (Vorgabe), 'errorsAndWarnings', 'all'; nur mit
    /// Problems.</summary>
    property InlineDiagnostics: string read FEditorTyping.InlineDiagnostics write FEditorTyping.InlineDiagnostics;
    /// <summary>Marken folgen ihrer Zeile sofort bei Bearbeitungen (#1818, editor.trackLines).</summary>
    property TrackLines: Boolean read FEditorTyping.TrackLines write FEditorTyping.TrackLines;
    /// <summary>Zähler „Fehler/Warnungen/Hinweise“ in der Statusleiste (#509); Klick öffnet die Liste.</summary>
    property ProblemsStatusCounter: Boolean read FEditorInsight.ProblemsStatusCounter
      write FEditorInsight.ProblemsStatusCounter;
    /// <summary>Wellenlinien, Fehlertext am Zeilenende und Befunde im Hover ausblenden, solange ein Programm im
    /// Debugger läuft (#2962, problems.hideWhileDebugging).</summary>
    property ProblemsHideWhileDebugging: Boolean read FEditorInsight.ProblemsHideWhileDebugging
      write FEditorInsight.ProblemsHideWhileDebugging;
    /// <summary>Nächster bzw. vorheriger Befund in der Datei (#509, TShortCut, 0 = keins; Vorgabe Strg+Alt+F8
    /// und Strg+Alt+Umschalt+F8).</summary>
    property NextProblemKey: Integer read FNavigationKeys.NextProblemKey write FNavigationKeys.NextProblemKey;
    /// <summary>Nächster bzw. vorheriger Befund in der Datei (#509, TShortCut, 0 = keins; Vorgabe Strg+Alt+F8
    /// und Strg+Alt+Umschalt+F8).</summary>
    property PreviousProblemKey: Integer read FNavigationKeys.PreviousProblemKey
      write FNavigationKeys.PreviousProblemKey;
    /// <summary>Syntaxprüfung des Compilers nach dem Speichern (#548). Schließt CompileOnSave aus: Die
    /// Optionsseite bietet eine Auswahl „Nach dem Speichern“ (aus, Syntaxprüfung, Kompilieren).</summary>
    property CheckOnSave: Boolean read FBuild.CheckOnSave write FBuild.CheckOnSave;
    /// <summary>Der Server kompiliert nach dem Speichern im Hintergrund (compiler.onSave, #40).</summary>
    property CompileOnSave: Boolean read FBuild.CompileOnSave write FBuild.CompileOnSave;
    /// <summary>Wartezeit nach dem letzten Speichern.</summary>
    property CheckOnSaveDelayMs: Integer read FBuild.CheckOnSaveDelayMs write FBuild.CheckOnSaveDelayMs;
    /// <summary>Höchstdauer einer Prüfung; darüber nur noch von Hand (Strg+Alt+F9).</summary>
    property CheckOnSaveMaxMs: Integer read FBuild.CheckOnSaveMaxMs write FBuild.CheckOnSaveMaxMs;
    /// <summary>Ein KI-Assistent darf über das MCP-Werkzeug build_project offene Projekte in dieser IDE bauen (#261),
    /// z. B. in der Starter Edition ohne Kommandozeilen-Compiler.</summary>
    property McpBuild: Boolean read FBuild.McpBuild write FBuild.McpBuild;
    /// <summary>Modul-Schalter assistants.enabled (#1888): KI-Assistenten nehmen Aufträge in der IDE an (Builds,
    /// Schreiben in offene Dateien); aus = kein Eingang, der MCP-Server meldet „nicht angenommen“.</summary>
    property AssistantsEnabled: Boolean read FBuild.AssistantsEnabled write FBuild.AssistantsEnabled;
    /// <summary>assistants.edit (#1888, #397): KI-Assistenten schreiben in offene Dateien über den Eingang des
    /// Plugins; aus = der MCP-Server bekommt „nicht angenommen“ und fasst offene Dateien nicht an.</summary>
    property AssistantsEdit: Boolean read FBuild.AssistantsEdit write FBuild.AssistantsEdit;
    /// <summary>debug.mcp (#1874): KI-Assistenten debuggen über die MCP-Werkzeuge debug_* in dieser IDE; aus = der
    /// Eingang läuft nicht, die Werkzeuge melden „nicht angenommen“.</summary>
    property DebugMcp: Boolean read FBuild.DebugMcp write FBuild.DebugMcp;
    /// <summary>debug.mcp.sideEffects: debug_evaluate darf Aufrufe auswerten.</summary>
    property DebugMcpSideEffects: Boolean read FBuild.DebugMcpSideEffects write FBuild.DebugMcpSideEffects;
    /// <summary>debug.mcp.modify: debug_evaluate darf Werte ändern (Zuweisungen).</summary>
    property DebugMcpModify: Boolean read FBuild.DebugMcpModify write FBuild.DebugMcpModify;
    /// <summary>debug.mcp.attach: eine Sitzung übernehmen, die der Benutzer gestartet hat.</summary>
    property DebugMcpAttach: Boolean read FBuild.DebugMcpAttach write FBuild.DebugMcpAttach;
    /// <summary>debug.mcp.banner: Leiste, solange ein KI-Assistent den Debugger steuert.</summary>
    property DebugMcpBanner: Boolean read FBuild.DebugMcpBanner write FBuild.DebugMcpBanner;
    /// <summary>assistants.banner (#1906): Feld „KI-Assistent aktiv“ im Statusfeld mit „Pause für KI“.</summary>
    property AssistantsBanner: Boolean read FBuild.AssistantsBanner write FBuild.AssistantsBanner;
    /// <summary>assistants.context (#2050): Das Modul KI-Assistenten legt den Zustand der IDE (Datei, Cursor,
    /// Methode, Auswahl, Projekt, letzter Build, Reiter) für get_ide_context ab; aus = keine Datei.</summary>
    property AssistantsContext: Boolean read FBuild.AssistantsContext write FBuild.AssistantsContext;
    /// <summary>assistants.context.selection (#2050): markierten Text mitgeben; aus = nur der Bereich.</summary>
    property AssistantsContextSelection: Boolean read FBuild.AssistantsContextSelection
      write FBuild.AssistantsContextSelection;
    /// <summary>assistants.context.selectionMax (#2050): höchstens so viele Zeichen der Auswahl,
    /// cMinAssistantsContextSelectionMax bis cMaxAssistantsContextSelectionMax.</summary>
    property AssistantsContextSelectionMax: Integer read FBuild.AssistantsContextSelectionMax
      write FBuild.AssistantsContextSelectionMax;
    /// <summary>assistants.instructionsHint (#2615): Hinweis in der Meldungsansicht, wenn nach dem Speichern der
    /// atlas.json der Abschnitt in einer Anweisungsdatei für KI-Assistenten veraltet ist.</summary>
    property AssistantsInstructionsHint: Boolean read FBuild.AssistantsInstructionsHint
      write FBuild.AssistantsInstructionsHint;
    /// <summary>assistants.link (#2377): RAD Studio als verbundene IDE für Kommandozeilen-Assistenten (WebSocket
    /// nur auf 127.0.0.1, Lock-Datei, Werkzeuge der IDE); aus = kein Port, keine Lock-Datei.</summary>
    property AssistantsLink: Boolean read FBuild.AssistantsLink write FBuild.AssistantsLink;
    /// <summary>assistants.link.shareSelection (#2377): Auswahl im Editor laufend an den Assistenten melden.
    /// </summary>
    property AssistantsLinkShareSelection: Boolean read FBuild.AssistantsLinkShareSelection
      write FBuild.AssistantsLinkShareSelection;
    /// <summary>assistants.link.diffPreview (#2377): Vorschläge des Assistenten als Vergleich zeigen und erst nach
    /// der Entscheidung antworten; aus = openDiff wird nicht angeboten.</summary>
    property AssistantsLinkDiffPreview: Boolean read FBuild.AssistantsLinkDiffPreview
      write FBuild.AssistantsLinkDiffPreview;
    /// <summary>assistants.link.mentionKey (#2377): Taste „Auswahl an den Assistenten“ (TShortCut, 0 = keine;
    /// Vorgabe Strg+Umschalt+Alt+K).</summary>
    property AssistantsLinkMentionKey: Integer read FBuild.AssistantsLinkMentionKey
      write FBuild.AssistantsLinkMentionKey;
    /// <summary>assistants.editHoldModified (#2605): Änderungen von KI-Assistenten an ungespeichert geänderten
    /// Dateien zurückhalten, bis der Benutzer entscheidet; aus = ablehnen wie bisher.</summary>
    property AssistantsEditHoldModified: Boolean read FBuild.AssistantsEditHoldModified
      write FBuild.AssistantsEditHoldModified;
    /// <summary>assistants.editMarks (#2616): von KI-Assistenten geänderte Zeilen in der Rinne markieren, bis die
    /// Datei gespeichert ist.</summary>
    property AssistantsEditMarks: Boolean read FBuild.AssistantsEditMarks write FBuild.AssistantsEditMarks;
    /// <summary>assistants.questionsInIde (#2620): Rückfragen von KI-Assistenten (ask_user) als Fenster in der IDE;
    /// aus = das Werkzeug sagt, der Assistent soll im Client fragen.</summary>
    property AssistantsQuestionsInIde: Boolean read FBuild.AssistantsQuestionsInIde
      write FBuild.AssistantsQuestionsInIde;
    /// <summary>assistants.log (#2049): Aufträge von KI-Assistenten in dieser Sitzung im Fenster
    /// „Atlas-KI-Protokoll“ festhalten; aus = nichts festhalten.</summary>
    property AssistantsLog: Boolean read FBuild.AssistantsLog write FBuild.AssistantsLog;
    /// <summary>assistants.log.max (#2049): höchstens so viele Einträge, cMinAssistantsLogMax bis
    /// cMaxAssistantsLogMax.</summary>
    property AssistantsLogMax: Integer read FBuild.AssistantsLogMax write FBuild.AssistantsLogMax;
    /// <summary>Beim Öffnen eines Projekts oder einer Projektgruppe einmal bauen (build.onOpen): sobald die IDE
    /// ruhig ist, über den Compiler der IDE (mit eingeschalteter Hintergrundcompilierung der IDE ohne zu
    /// blockieren). Aus = kein Bau beim Öffnen.</summary>
    property BuildOnOpen: Boolean read FBuild.BuildOnOpen write FBuild.BuildOnOpen;
    /// <summary>Art des Baus beim Öffnen (build.onOpenKind): check (Syntaxprüfung), make (Compilieren) oder build
    /// (Erzeugen).</summary>
    property BuildOnOpenKind: string read FBuild.BuildOnOpenKind write FBuild.BuildOnOpenKind;
    /// <summary>Laufendes Programm vor dem Build beenden (build.stopRunningProgram, #551): ask (Rückfrage), always
    /// (ohne Rückfrage beenden) oder never (nichts tun). Programme im Debugger der IDE bleiben unberührt.</summary>
    property BuildStopRunningProgram: string read FBuild.BuildStopRunningProgram
      write FBuild.BuildStopRunningProgram;
    /// <summary>Neu bauen, wenn der Make der IDE nicht reicht (build.autoRebuild, #569): ask (einmal fragen, Grund
    /// nennen), always (ohne Rückfrage, Hinweis im Meldungsfenster) oder never.</summary>
    property BuildAutoRebuild: string read FBuild.BuildAutoRebuild write FBuild.BuildAutoRebuild;
    /// <summary>Fenster „Versionsinfo“ (dialogs.versionInfo, #790): alle Versionsoptionen der Konfigurationen und
    /// Plattformen in einer Tabelle, Befehl „Versionsinfo (Atlas)“; aus = der Befehl verschwindet und Atlas zählt
    /// die Buildnummer nicht.</summary>
    property DialogsVersionInfo: Boolean read FBuild.DialogsVersionInfo write FBuild.DialogsVersionInfo;
    /// <summary>Buildnummer durch Atlas erhöhen (dialogs.versionInfo.autoIncrement, #790): off, release (nach einem
    /// gelungenen Release-Build) oder always (nach jedem gelungenen Build). Zählt die IDE selbst
    /// (VerInfo_AutoGenVersion), erhöht Atlas nicht zusätzlich.</summary>
    property DialogsVersionInfoAutoIncrement: string read FBuild.DialogsVersionInfoAutoIncrement
      write FBuild.DialogsVersionInfoAutoIncrement;
    /// <summary>Bei einer Projektgruppe alle Projekte (all) oder nur das aktive (active) (build.onOpenScope).
    /// </summary>
    property BuildOnOpenScope: string read FBuild.BuildOnOpenScope write FBuild.BuildOnOpenScope;
    /// <summary>Wartezeit nach dem Öffnen und nach der letzten Eingabe (build.onOpenDelayMs).</summary>
    property BuildOnOpenDelayMs: Integer read FBuild.BuildOnOpenDelayMs write FBuild.BuildOnOpenDelayMs;
    /// <summary>Projekte, die beim Öffnen nicht gebaut werden (build.onOpenExclude), Namen ohne Endung, durch
    /// Komma getrennt, z. B. ein in der IDE installiertes Package.</summary>
    property BuildOnOpenExclude: string read FBuild.BuildOnOpenExclude write FBuild.BuildOnOpenExclude;
    /// <summary>Konfiguration für den Lauf beim Öffnen (build.onOpenConfig, #1293), z. B. Debug; '' = wie im
    /// Projekt. Kennt ein Projekt sie nicht, gilt dort die Einstellung des Projekts.</summary>
    property BuildOnOpenConfig: string read FBuild.BuildOnOpenConfig write FBuild.BuildOnOpenConfig;
    /// <summary>Zielplattform für den Lauf beim Öffnen (build.onOpenPlatform, #1293), z. B. Win64; '' = wie im
    /// Projekt. Ist sie in einem Projekt nicht aktiviert, gilt dort die Einstellung des Projekts.</summary>
    property BuildOnOpenPlatform: string read FBuild.BuildOnOpenPlatform write FBuild.BuildOnOpenPlatform;
    /// <summary>Tastenkürzel im Editor (#399, TShortCut, 0 = keins): Code-Aktionen, Auswahl erweitern und
    /// verkleinern, Gehe zu Implementierung und zu Typdefinition.</summary>
    property ActionsKey: Integer read FEditingKeys.ActionsKey write FEditingKeys.ActionsKey;
    /// <summary>Tastenkürzel im Editor (#399, TShortCut, 0 = keins): Code-Aktionen, Auswahl erweitern und
    /// verkleinern, Gehe zu Implementierung und zu Typdefinition.</summary>
    property ExpandKey: Integer read FEditingKeys.ExpandKey write FEditingKeys.ExpandKey;
    /// <summary>Tastenkürzel im Editor (#399, TShortCut, 0 = keins): Code-Aktionen, Auswahl erweitern und
    /// verkleinern, Gehe zu Implementierung und zu Typdefinition.</summary>
    property ShrinkKey: Integer read FEditingKeys.ShrinkKey write FEditingKeys.ShrinkKey;
    /// <summary>Nächster bzw. vorheriger Befund in der Datei (#509, TShortCut, 0 = keins; Vorgabe Strg+Alt+F8
    /// und Strg+Alt+Umschalt+F8).</summary>
    property ImplementationKey: Integer read FNavigationKeys.ImplementationKey write FNavigationKeys.ImplementationKey;
    /// <summary>Nächster bzw. vorheriger Befund in der Datei (#509, TShortCut, 0 = keins; Vorgabe Strg+Alt+F8
    /// und Strg+Alt+Umschalt+F8).</summary>
    property TypeDefinitionKey: Integer read FNavigationKeys.TypeDefinitionKey write FNavigationKeys.TypeDefinitionKey;
    /// <summary>Zwischen Deklaration und Implementierung wechseln (#775); aus: Atlas belegt die Tasten nicht,
    /// die Klassennavigation der IDE gilt.</summary>
    property MethodToggle: Boolean read FCodeActions.MethodToggle write FCodeActions.MethodToggle;
    /// <summary>Tasten für den Wechsel (#775, TShortCut, 0 = keine): Strg+Umschalt+↑ und Strg+Umschalt+↓.</summary>
    property MethodToggleUpKey: Integer read FNavigationKeys.MethodToggleUpKey write FNavigationKeys.MethodToggleUpKey;
    /// <summary>Tasten für den Wechsel (#775, TShortCut, 0 = keine): Strg+Umschalt+↑ und Strg+Umschalt+↓.</summary>
    property MethodToggleDownKey: Integer read FNavigationKeys.MethodToggleDownKey
      write FNavigationKeys.MethodToggleDownKey;
    /// <summary>Zwischen Unit und Testunit wechseln (#189, TShortCut, 0 = keins).</summary>
    property TestUnitKey: Integer read FEditingKeys.TestUnitKey write FEditingKeys.TestUnitKey;
    /// <summary>Code Lens „Testunit“ bzw. „Unit“ hinter der Zeile unit … (#189, codeLens.testUnit);
    /// der Befehl bleibt auch ohne sie verfügbar.</summary>
    property CodeLensTestUnit: Boolean read FEditorInsight.CodeLensTestUnit write FEditorInsight.CodeLensTestUnit;
    /// <summary>Code Lens mit den Kennzahlen jeder Methode (#66, codeLens.metrics; liegt in settings.json):
    /// Länge, Tiefe, zyklomatische und kognitive Komplexität, Parameter.</summary>
    property CodeLensMetrics: Boolean read FEditorInsight.CodeLensMetrics write FEditorInsight.CodeLensMetrics;
    /// <summary>Kennzahlen überhaupt ("metrics", settings.json): aus schaltet die Code Lens der Kennzahlen und
    /// die Regeln metric-* ab; ein Projekt übersteuert je Regel in atlas.json unter "rules".</summary>
    property Metrics: Boolean read FEditorInsight.Metrics write FEditorInsight.Metrics;
    /// <summary>Code Lens „Test ausführen“ an Fixtures und Tests von DUnitX (#69, codeLens.tests; gemeinsamer
    /// Schlüssel mit „Test debuggen“ #585).</summary>
    property CodeLensTests: Boolean read FEditorInsight.CodeLensTests write FEditorInsight.CodeLensTests;
    /// <summary>Marke „getestet von“ an den Methoden normaler Units (#1778, codeLens.coveredBy): Zahl und Stand der
    /// Tests, die die Methode aufrufen; Klick führt genau diese aus.</summary>
    property CodeLensCoveredBy: Boolean read FEditorInsight.CodeLensCoveredBy write FEditorInsight.CodeLensCoveredBy;
    /// <summary>Marke „n von m Methoden getestet“ an der unit-Zeile normaler Units mit Testunit (#1783,
    /// codeLens.untested); Klick listet die ungetesteten Methoden.</summary>
    property CodeLensUntested: Boolean read FEditorInsight.CodeLensUntested write FEditorInsight.CodeLensUntested;
    /// <summary>Testabdeckung aus einem Bericht von DelphiCodeCoverage in der Rinne (#275, tests.coverage): je
    /// Zeile mit Code ein Balken, grün durchlaufen, rot nicht; dazu die Befehle „Testabdeckung laden …“ und
    /// „Testabdeckung ausblenden“.</summary>
    property TestCoverage: Boolean read FEditorInsight.TestCoverage write FEditorInsight.TestCoverage;
    /// <summary>Zweigabdeckung neben dem Zeilenbalken (#2617, tests.coverage.branches): aus dem Zeilenbericht
    /// abgeleitet, welche Seite von if, case und while nie lief; halb gefüllte bzw. hohle Marke.</summary>
    property TestCoverageBranches: Boolean read FEditorInsight.TestCoverageBranches
      write FEditorInsight.TestCoverageBranches;
    /// <summary>Was als neuer Code gilt (#2405, problems.newCode.base): branch (Abzweig vom Hauptzweig, Vorgabe),
    /// uncommitted (nicht übertragen) oder days (letzte problems.newCode.days Tage). Gemeinsame Wahl für „Geänderter
    /// Code ohne Test“ und, mit #2374, für „Nur neuer Code“ in der Atlas-Prüfung.</summary>
    property ProblemsNewCodeBase: string read FEditorInsight.ProblemsNewCodeBase
      write FEditorInsight.ProblemsNewCodeBase;
    /// <summary>Was als neuer Code gilt (#2405, problems.newCode.base): branch (Abzweig vom Hauptzweig, Vorgabe),
    /// uncommitted (nicht übertragen) oder days (letzte problems.newCode.days Tage). Gemeinsame Wahl für „Geänderter
    /// Code ohne Test“ und, mit #2374, für „Nur neuer Code“ in der Atlas-Prüfung.</summary>
    property ProblemsNewCodeDays: Integer read FEditorInsight.ProblemsNewCodeDays
      write FEditorInsight.ProblemsNewCodeDays;
    /// <summary>Befehle „Tests ausführen“ und „Fehlgeschlagene Tests erneut ausführen“ (#69, Atlas.RunTests,
    /// Atlas.RunFailedTests); aus = Befehle, Code Lens und Lauf nach dem Build verschwinden.</summary>
    property TestRun: Boolean read FBuild.TestRun write FBuild.TestRun;
    /// <summary>Tests nach jedem erfolgreichen Build des Testprojekts automatisch ausführen (#69, über die
    /// Compile-Ereignisse #527).</summary>
    property TestsAfterBuild: Boolean read FBuild.TestsAfterBuild write FBuild.TestsAfterBuild;
    /// <summary>Vor „Tests ausführen“ das Testprojekt bauen (make); aus = die vorhandene Test-EXE läuft.</summary>
    property TestsBuildFirst: Boolean read FBuild.TestsBuildFirst write FBuild.TestsBuildFirst;
    /// <summary>Befehl „Betroffene Tests ausführen“ (#1353, Atlas.RunAffectedTests); tests.affected in settings.json,
    /// der Server liest denselben Wert (--affected-tests, get_affected_tests).</summary>
    property TestsAffected: Boolean read FBuild.TestsAffected write FBuild.TestsAffected;
    /// <summary>Befehl „Leckprüfung einrichten …“ (#1880, tests.leakSetup).</summary>
    property TestsLeakSetup: Boolean read FBuild.TestsLeakSetup write FBuild.TestsLeakSetup;
    /// <summary>Ebenen von der Änderung bis zum Test (#1353, tests.affectedDepth), MinTestsAffectedDepth bis
    /// MaxTestsAffectedDepth.</summary>
    property TestsAffectedDepth: Integer read FBuild.TestsAffectedDepth write FBuild.TestsAffectedDepth;
    /// <summary>Vor jedem git commit die betroffenen Tests anbieten (#1353): Atlas legt dafür einen
    /// pre-commit-Hook an (Atlas.IDE.Tests.Testing.AffectedHook).</summary>
    property TestsAffectedBeforeCommit: Boolean read FBuild.TestsAffectedBeforeCommit
      write FBuild.TestsAffectedBeforeCommit;
    /// <summary>Veraltete Testergebnisse (#1770, tests.stale): Wurde der Rumpf eines Tests seit dem Lauf geändert
    /// (ohne Leerraum und Kommentare), zeigt die Code Lens den alten Stand grau „(veraltet)“ und die Zählung nimmt ihn
    /// nicht als bestanden; dazu der Befehl „Veraltete Tests ausführen“. Aus = Stand wie nach dem Lauf.</summary>
    property TestsStale: Boolean read FBuild.TestsStale write FBuild.TestsStale;
    /// <summary>Auch Änderungen an den Units, die die Testunit verwendet und die im Testprojekt liegen, machen das
    /// Ergebnis veraltet (#1770, tests.stale.units).</summary>
    property TestsStaleUnits: Boolean read FBuild.TestsStaleUnits write FBuild.TestsStaleUnits;
    /// <summary>Ebenen vom Test bis zur Methode für die Marke „getestet von“ (#1778, tests.coveredBy.depth);
    /// 1 = nur Tests, die die Methode direkt aufrufen.</summary>
    property TestsCoveredByDepth: Integer read FBuild.TestsCoveredByDepth write FBuild.TestsCoveredByDepth;
    /// <summary>Marke „getestet von“ auch an privaten und geschützten Methoden (#1778, tests.coveredBy.private).
    /// </summary>
    property TestsCoveredByPrivate: Boolean read FBuild.TestsCoveredByPrivate write FBuild.TestsCoveredByPrivate;
    /// <summary>Unter diesem Anteil getesteter Methoden ist die Marke „n von m Methoden getestet“ gelb (#1783,
    /// tests.untested.warnPercent).</summary>
    property TestsUntestedWarnPercent: Integer read FBuild.TestsUntestedWarnPercent
      write FBuild.TestsUntestedWarnPercent;
    /// <summary>Betroffene Tests nach dem Speichern im Hintergrund ausführen (#1775, tests.onSave): kein Fenster,
    /// Fortschritt und Ergebnis im Atlas-Statusfeld.</summary>
    property TestsOnSave: Boolean read FBuild.TestsOnSave write FBuild.TestsOnSave;
    /// <summary>Mehr betroffene Tests als diese: kein Lauf im Hintergrund, nur ein Hinweis (#1775, tests.onSave.max),
    /// cMinTestsOnSaveMax bis cMaxTestsOnSaveMax.</summary>
    property TestsOnSaveMax: Integer read FBuild.TestsOnSaveMax write FBuild.TestsOnSaveMax;
    /// <summary>Fehlschlag an der Anweisung statt am Methodenkopf (#1771, tests.failureAtAssert): Zeile aus dem
    /// Stacktrace des Berichts, sonst der eine Assert, dessen erwarteter Wert passt.</summary>
    property TestsFailureAtAssert: Boolean read FBuild.TestsFailureAtAssert write FBuild.TestsFailureAtAssert;
    /// <summary>Hinter der Assert-Zeile kurz „erwartet 4, erhalten 3“ statt der ganzen Meldung (#1771,
    /// tests.failureInline).</summary>
    property TestsFailureInline: Boolean read FBuild.TestsFailureInline write FBuild.TestsFailureInline;
    /// <summary>„Test daraus anlegen …“ beim Debug-Halt (#1873, tests.fromDebugStop): Werte des Halts in einen
    /// DUnitX-Test übernehmen; aus = Eintrag und Knopf der Exception-Leiste fehlen.</summary>
    property TestsFromDebugStop: Boolean read FDebug.TestsFromDebugStop write FDebug.TestsFromDebugStop;
    /// <summary>Einfache Felder des Objekts anbieten (#1873, tests.fromDebugStop.fields).</summary>
    property TestsFromDebugStopFields: Boolean read FDebug.TestsFromDebugStopFields
      write FDebug.TestsFromDebugStopFields;
    /// <summary>Eigenschaften mit Getter auswerten (#1873, tests.fromDebugStop.properties); aus = nur Felder und
    /// Argumente ohne Nebenwirkungen.</summary>
    property TestsFromDebugStopProperties: Boolean read FDebug.TestsFromDebugStopProperties
      write FDebug.TestsFromDebugStopProperties;
    /// <summary>Elemente je Array höchstens (#1873, tests.fromDebugStop.maxArray); längere werden TODO.</summary>
    property TestsFromDebugStopMaxArray: Integer read FDebug.TestsFromDebugStopMaxArray
      write FDebug.TestsFromDebugStopMaxArray;
    /// <summary>Befehl „Erwartet und erhalten vergleichen“ (#1779, tests.compare): Fenster mit beiden Werten in zwei
    /// Spalten, Unterschiede zeichengenau.</summary>
    property TestsCompare: Boolean read FBuild.TestsCompare write FBuild.TestsCompare;
    /// <summary>JSON und XML vor dem Vergleich gleich einrücken (#1779, tests.compare.format).</summary>
    property TestsCompareFormat: Boolean read FBuild.TestsCompareFormat write FBuild.TestsCompareFormat;
    /// <summary>Meldungen der Hilfs-Unit Atlas.Testing.Approval erkennen: Abweichung an der Testmarke, übernehmen,
    /// aufräumen (#1881, tests.approvalFiles).</summary>
    property TestsApprovalFiles: Boolean read FBuild.TestsApprovalFiles write FBuild.TestsApprovalFiles;
    /// <summary>Dauer an den Marken der Testlinse, langsame Tests gelb, die langsamsten auf der Willkommensseite
    /// (#1772, tests.showDuration).</summary>
    property TestsShowDuration: Boolean read FBuild.TestsShowDuration write FBuild.TestsShowDuration;
    /// <summary>Andockbares Fenster „Atlas-Tests“ mit allen Tests des Testprojekts (#1776, tests.window).</summary>
    property TestsWindow: Boolean read FBuild.TestsWindow write FBuild.TestsWindow;
    /// <summary>Fenster „Atlas-Tests“ nach einem Lauf mit Fehlschlägen oder Abbruch zeigen (#2467,
    /// tests.window.openOnFailure).</summary>
    property TestsWindowOnFailure: Boolean read FBuild.TestsWindowOnFailure write FBuild.TestsWindowOnFailure;
    /// <summary>Zuletzt rote Tests zuerst ausführen, den Rest danach (#2401, tests.failedFirst).</summary>
    property TestsFailedFirst: Boolean read FBuild.TestsFailedFirst write FBuild.TestsFailedFirst;
    /// <summary>Testlisten im Fenster „Atlas-Tests“ (#2167, tests.lists).</summary>
    property TestsLists: Boolean read FBuild.TestsLists write FBuild.TestsLists;
    /// <summary>Taste für die zuletzt benutzte Testliste (#2167, tests.lists.runKey; TShortCut, 0 = keine).</summary>
    property TestsListsRunKey: Integer read FBuild.TestsListsRunKey write FBuild.TestsListsRunKey;
    /// <summary>Protokoll je Test im Fenster „Atlas-Tests“ (#2168, tests.log): Seitendatei für den Atlas-Logger.
    /// </summary>
    property TestsLog: Boolean read FBuild.TestsLog write FBuild.TestsLog;
    /// <summary>Höchstens so viele Zeilen je Test im Protokoll (#2168, tests.log.maxLines), cMinTestsLogMaxLines bis
    /// cMaxTestsLogMaxLines.</summary>
    property TestsLogMaxLines: Integer read FBuild.TestsLogMaxLines write FBuild.TestsLogMaxLines;
    /// <summary>Letzten Testlauf je Testprojekt für KI-Assistenten ablegen (#2409, tests.lastRun; MCP-Werkzeug
    /// get_last_tests).</summary>
    property TestsLastRun: Boolean read FBuild.TestsLastRun write FBuild.TestsLastRun;
    /// <summary>Ab dieser Dauer (Millisekunden) gilt ein Test als langsam (#1772, tests.slowMs), cMinTestsSlowMs bis
    /// cMaxTestsSlowMs.</summary>
    property TestsSlowMs: Integer read FBuild.TestsSlowMs write FBuild.TestsSlowMs;
    /// <summary>Zeitgrenze je Test in Sekunden (#2397, tests.testTimeoutSec): Läuft ein Test länger, gilt er als
    /// hängend, die Testanwendung wird beendet und der Rest des Laufs bleibt erhalten; 0 = aus,
    /// cMinTestsTestTimeoutSec bis cMaxTestsTestTimeoutSec.</summary>
    property TestsTestTimeoutSec: Integer read FBuild.TestsTestTimeoutSec write FBuild.TestsTestTimeoutSec;
    /// <summary>[TestCase]-Fälle als Tabelle: Marke an der Testmethode und Befehl (#1879, tests.testCaseTable).
    /// </summary>
    property TestsCaseTable: Boolean read FBuild.TestsCaseTable write FBuild.TestsCaseTable;
    /// <summary>Grenzfälle als Testfälle vorschlagen: Befehl im Kontextmenü und in der Palette (#2173,
    /// tests.boundaryCases).</summary>
    property TestsBoundaryCases: Boolean read FBuild.TestsBoundaryCases write FBuild.TestsBoundaryCases;
    /// <summary>Höchstens so viele Grenzfälle je Routine (#2173, tests.boundaryCases.maxCases),
    /// cMinTestsBoundaryMax bis cMaxTestsBoundaryMax.</summary>
    property TestsBoundaryMax: Integer read FBuild.TestsBoundaryMax write FBuild.TestsBoundaryMax;
    /// <summary>Lecks je Test (#1774, tests.leaks): Ein Test, den DUnitX nur wegen eines Lecks als fehlgeschlagen
    /// meldet, gilt als bestanden mit Leck (gelbe Marke, Warnung in Atlas-Probleme). Aus = wie im Bericht.</summary>
    property TestsLeaks: Boolean read FBuild.TestsLeaks write FBuild.TestsLeaks;
    /// <summary>Vorgabe für „N-mal ausführen …“ (#1782, tests.repeat.count), cMinTestsRepeatCount bis
    /// cMaxTestsRepeatCount.</summary>
    property TestsRepeatCount: Integer read FBuild.TestsRepeatCount write FBuild.TestsRepeatCount;
    /// <summary>Wackelnde Tests erkennen (#1773, tests.flaky): Verlauf der letzten Läufe je Test, Marke „wackelt“
    /// an der Testlinse und Filter im Fenster „Atlas-Tests“. Aus = kein Verlauf, keine Marke.</summary>
    property TestsFlaky: Boolean read FBuild.TestsFlaky write FBuild.TestsFlaky;
    /// <summary>So viele Läufe merkt sich der Verlauf je Test (#1773, tests.flaky.runs), cMinTestsFlakyRuns bis
    /// cMaxTestsFlakyRuns.</summary>
    property TestsFlakyRuns: Integer read FBuild.TestsFlakyRuns write FBuild.TestsFlakyRuns;
    /// <summary>Läufe je Benchmark-Messung nach dem Aufwärmlauf (#2622, tests.benchmark.runs),
    /// cMinTestsBenchmarkRuns bis cMaxTestsBenchmarkRuns.</summary>
    property TestsBenchmarkRuns: Integer read FBuild.TestsBenchmarkRuns write FBuild.TestsBenchmarkRuns;
    /// <summary>Vergleich zum letzten Lauf zeigen: neu rot, wieder grün, weiter rot (#2404, tests.runChanges).
    /// </summary>
    property TestsRunChanges: Boolean read FBuild.TestsRunChanges write FBuild.TestsRunChanges;
    /// <summary>Fehlschläge im Fenster „Atlas-Tests“ nach Ursache gruppieren (#2402, tests.groupByCause).</summary>
    property TestsGroupByCause: Boolean read FBuild.TestsGroupByCause write FBuild.TestsGroupByCause;
    /// <summary>Langsamer gewordene Tests erkennen (#2398, tests.slowdown): Dauer im Verlauf gegen den Median der Läufe
    /// davor, Marke „3,1× langsamer“, Spalte und Filter in „Langsamste Tests“.</summary>
    property TestsSlowdown: Boolean read FBuild.TestsSlowdown write FBuild.TestsSlowdown;
    /// <summary>Schwelle: so viel mal den Median (#2398, tests.slowdown.factor), cMinTestsSlowdownFactor bis
    /// cMaxTestsSlowdownFactor.</summary>
    property TestsSlowdownFactor: Integer read FBuild.TestsSlowdownFactor write FBuild.TestsSlowdownFactor;
    /// <summary>... und mindestens so viele Millisekunden länger (#2398, tests.slowdown.minMs), cMinTestsSlowdownMinMs
    /// bis cMaxTestsSlowdownMinMs.</summary>
    property TestsSlowdownMinMs: Integer read FBuild.TestsSlowdownMinMs write FBuild.TestsSlowdownMinMs;
    /// <summary>Verursacher eines reihenfolgeabhängigen Fehlschlags suchen (#2400, tests.bisect): Halbierung der Tests
    /// vor dem roten Test im Hintergrund.</summary>
    property TestsBisect: Boolean read FBuild.TestsBisect write FBuild.TestsBisect;
    /// <summary>Läufe je Schritt der Suche (#2400, tests.bisect.repeats), cMinTestsBisectRepeats bis
    /// cMaxTestsBisectRepeats.</summary>
    property TestsBisectRepeats: Integer read FBuild.TestsBisectRepeats write FBuild.TestsBisectRepeats;
    /// <summary>Befehl „Verursachenden Commit suchen“ (#3932, tests.breakingCommit).</summary>
    property TestsBreakingCommit: Boolean read FBuild.TestsBreakingCommit write FBuild.TestsBreakingCommit;
    /// <summary>Befehl „Ursache unter meinen Änderungen suchen“ (#4003, tests.breakingChange).</summary>
    property TestsBreakingChange: Boolean read FBuild.TestsBreakingChange write FBuild.TestsBreakingChange;
    /// <summary>Mutationslauf (#1460, tests.mutation, experimentell): Befehle „Mutationen der Methode/Unit/geänderter
    /// Methoden prüfen“ bauen je Mutant ein Schattenprojekt und führen die Tests aus; Ergebnis als Symbole in der
    /// Rinne.</summary>
    property TestsMutation: Boolean read FBuild.TestsMutation write FBuild.TestsMutation;
    /// <summary>Symbole des Mutationslaufs im Editor anzeigen (#1460, tests.mutation.marks); nur die Anzeige,
    /// der Lauf hängt an TestsMutation.</summary>
    property TestsMutationMarks: Boolean read FBuild.TestsMutationMarks write FBuild.TestsMutationMarks;
    /// <summary>Test für eine überlebende Mutante vorschlagen (#2406, tests.mutation.suggest): Befehl, der aus der
    /// Mutante Werte bestimmt, einen [TestCase] anlegt und die Routine danach erneut prüft.</summary>
    property TestsMutationSuggest: Boolean read FBuild.TestsMutationSuggest write FBuild.TestsMutationSuggest;
    /// <summary>Zeitlimit je Mutant für die Tests in Sekunden (#1460, tests.mutation.timeoutSec),
    /// cMinTestsMutationTimeoutSec bis cMaxTestsMutationTimeoutSec; überschritten zählt als erkannt.</summary>
    property TestsMutationTimeoutSec: Integer read FBuild.TestsMutationTimeoutSec
      write FBuild.TestsMutationTimeoutSec;
    /// <summary>Operatoren des Mutationslaufs (#1460, tests.mutation.operators), Kennungen wie "boundary,
    /// equality"; leer = alle.</summary>
    property TestsMutationOperators: string read FBuild.TestsMutationOperators write FBuild.TestsMutationOperators;
    /// <summary>Welche Tests der Mutationslauf je Mutant ausführt (#2399, tests.mutation.tests): "reaching" = nur
    /// die, die die mutierte Routine erreichen (Vorgabe), "all" = alle.</summary>
    property TestsMutationTests: string read FBuild.TestsMutationTests write FBuild.TestsMutationTests;
    /// <summary>Ab so vielen berührten Units gilt ein Test im Steckbrief als „breit“ (#2627, tests.profile.wideUnits),
    /// cMinTestsProfileWideUnits bis cMaxTestsProfileWideUnits.</summary>
    property TestsProfileWideUnits: Integer read FBuild.TestsProfileWideUnits write FBuild.TestsProfileWideUnits;
    /// <summary>Ein Build gilt nur ohne Warnungen und Hinweise als erfolgreich (build.zeroHints, #530); Meldungen
    /// in der Basislinie zählen nicht. Bewertung in Atlas.Plugin.Build.Verdict.</summary>
    property BuildZeroHints: Boolean read FBuild.BuildZeroHints write FBuild.BuildZeroHints;
    /// <summary>Kosten einer Änderung im interface-Teil in der Statusleiste (#554, build.showInterfaceCost):
    /// „interface-Änderung: N Units werden neu kompiliert“, solange die Einfügemarke im interface steht. Aus = kein
    /// Feld.</summary>
    property ShowInterfaceCost: Boolean read FBuild.ShowInterfaceCost write FBuild.ShowInterfaceCost;
    /// <summary>Zusammenfassung nach jedem Build in der Atlas-Gruppe des Meldungsfensters (build.summary, #530).
    /// Ein Build, den zeroHints oder warningsAsErrors scheitern lassen, wird auch ohne sie gemeldet.</summary>
    property BuildSummary: Boolean read FBuild.BuildSummary write FBuild.BuildSummary;
    /// <summary>Die Zusammenfassung vergleicht den Build mit dem letzten erfolgreichen derselben Konfiguration und
    /// Plattform: neue und weggefallene Meldungen, Dauer, Größe der Ausgabe (build.summary.compare, #2637).
    /// </summary>
    property BuildSummaryCompare: Boolean read FBuild.BuildSummaryCompare write FBuild.BuildSummaryCompare;
    /// <summary>Ab dieser Zunahme der Größe der Ausgabe in Prozent hebt die Zusammenfassung sie hervor
    /// (build.summary.sizePercent, #2637), cCompareMinPercent bis cCompareMaxPercent.</summary>
    property BuildSummarySizePercent: Integer read FBuild.BuildSummarySizePercent
      write FBuild.BuildSummarySizePercent;
    /// <summary>Ab dieser Zunahme der Dauer in Prozent hebt die Zusammenfassung sie hervor
    /// (build.summary.durationPercent, #2637).</summary>
    property BuildSummaryDurationPercent: Integer read FBuild.BuildSummaryDurationPercent
      write FBuild.BuildSummaryDurationPercent;
    /// <summary>Codes von Warnungen und Hinweisen, die als Fehler zählen (build.warningsAsErrors, #530), z. B.
    /// "W1035, H2164"; gespeichert in der Form von TAtlasBuildVerdicts.NormalizeCodes.</summary>
    property BuildWarningsAsErrors: string read FBuild.BuildWarningsAsErrors write FBuild.BuildWarningsAsErrors;
    /// <summary>Fenster „Compiler-Schalter“ (#558, build.compilerSwitches, Befehl Atlas.CompilerSwitches): wirksame
    /// Schalter R, Q, O, C, I, A, HINTS, WARNINGS, abgeschaltete Warnungen und aktive Symbole an der Cursorposition
    /// mit Herkunft (Projektoption, Include-Datei, Direktive mit Zeile); Abweichungen von der .dproj hervorgehoben.
    /// Aus = kein Fenster, kein Befehl, keine Anfrage.</summary>
    property BuildCompilerSwitches: Boolean read FBuild.BuildCompilerSwitches write FBuild.BuildCompilerSwitches;
    /// <summary>Nach einem erfolgreichen Release-Build des Benutzers eine Zeile in der Meldungsansicht, welche
    /// Laufzeitdateien fehlen oder nur in der Delphi-Installation liegen (#573, build.runtimeFilesAfterRelease). Der
    /// Befehl „Laufzeitdateien ermitteln“ wirkt davon unabhängig.</summary>
    property BuildRuntimeFilesAfterRelease: Boolean read FBuild.BuildRuntimeFilesAfterRelease
      write FBuild.BuildRuntimeFilesAfterRelease;
    /// <summary>Nach einem erfolgreichen Build des Benutzers eine Zeile in der Meldungsansicht mit der Größe der exe
    /// und der größten Zunahme je Unit (#559, build.analyzeExeSize). Der Befehl „Größe der exe“ wirkt davon
    /// unabhängig. Braucht die detaillierte Map-Datei in den Projektoptionen.</summary>
    property BuildAnalyzeExeSize: Boolean read FBuild.BuildAnalyzeExeSize write FBuild.BuildAnalyzeExeSize;
    /// <summary>Beim Bauen eines installierten Design-Packages dieses vorher aus der IDE entladen (offene Formulare
    /// mit Komponenten daraus nach Rückfrage schließen) und nach dem Build neu laden (#534,
    /// build.reloadPackages). Aus = die IDE verhält sich wie bisher.</summary>
    property BuildReloadPackages: Boolean read FBuild.BuildReloadPackages write FBuild.BuildReloadPackages;
    /// <summary>Suchfenster für Projektoptionen (#792, dialogs.projectOptionsSearch, Befehl Atlas.ProjectOptionSearch
    /// und Präfix „option:“ der Befehlspalette): Option nach Name, Compiler-Schalter oder Wert finden, mit Seite und
    /// Wert je Konfiguration. Aus = kein Befehl, kein Präfix, keine Anfrage.</summary>
    property DialogsProjectOptionsSearch: Boolean read FBuild.DialogsProjectOptionsSearch
      write FBuild.DialogsProjectOptionsSearch;
    /// <summary>Pfad-Editor für Such- und Bibliothekspfade (#781, dialogs.pathEditor, Befehle Atlas.PathEditorSearch
    /// und Atlas.PathEditorLibrary): Liste mit aufgelöstem Pfad, Zustand je Eintrag, Abgleich der Konfigurationen und
    /// Einfügen einer ;-Liste. Aus = keine Befehle, kein Fenster. Der IDE-Dialog bleibt unverändert.</summary>
    property DialogsPathEditor: Boolean read FBuild.DialogsPathEditor write FBuild.DialogsPathEditor;
    /// <summary>Suchpfad-Doktor (#2624, build.searchPathDoctor, Befehl Atlas.UnitSources): Units, die mehrfach auf den
    /// Such- und Bibliothekspfaden liegen, und veraltete .dcu des aktiven Projekts mit Aktionen. Aus = kein Befehl,
    /// kein Fenster, keine Anfrage.</summary>
    property BuildSearchPathDoctor: Boolean read FBuild.BuildSearchPathDoctor write FBuild.BuildSearchPathDoctor;
    /// <summary>Bedingte Symbole (#572, build.conditionalSymbols, Befehl Atlas.ConditionalSymbols): Abfragen von
    /// Symbolen, die nirgends gesetzt sind, und Symbole, die nie abgefragt werden, im aktiven Projekt. Aus = kein
    /// Befehl, kein Fenster, keine Anfrage. Die Regel undefined-conditional schaltet sich je Regel ab.</summary>
    property BuildConditionalSymbols: Boolean read FBuild.BuildConditionalSymbols
      write FBuild.BuildConditionalSymbols;
    /// <summary>Veraltete Versionszweige (#574, build.obsoleteBranches, Befehl Atlas.ObsoleteBranches): löst die
    /// Zweige, die für alle unterstützten Delphi-Versionen gleich ausfallen, im ganzen Projekt auf (Vorschau, ein
    /// Rückgängig-Schritt je Datei). Aus = kein Befehl, keine Anfrage. Die Regel obsolete-version-branch schaltet sich
    /// je Regel ab.</summary>
    property BuildObsoleteBranches: Boolean read FBuild.BuildObsoleteBranches write FBuild.BuildObsoleteBranches;
    /// <summary>Feld in der Statusleiste mit den Schaltern, die an der Cursorposition von der .dproj abweichen („R−
    /// Q− HINTS OFF“; #558, build.showSwitchesInStatusBar); ohne Abweichung kein Feld. Ein Klick öffnet das Fenster
    /// „Compiler-Schalter“.</summary>
    property BuildSwitchesInStatusBar: Boolean read FBuild.BuildSwitchesInStatusBar
      write FBuild.BuildSwitchesInStatusBar;
    /// <summary>Wahrscheinliche Folgefehler im Fenster „Compilermeldungen“ abgeschwächt zeigen
    /// (build.dimFollowUpErrors, #560); aus = alle Meldungen sehen gleich aus.</summary>
    property BuildDimFollowUpErrors: Boolean read FBuild.BuildDimFollowUpErrors write FBuild.BuildDimFollowUpErrors;
    /// <summary>Nach einem erfolgreichen Bauen die Fehler der Error Insight mit dem Compiler vergleichen und die
    /// unbestätigten im Statusfeld zählen (#567, build.errorInsightCheck).</summary>
    property BuildErrorInsightCheck: Boolean read FBuild.BuildErrorInsightCheck write FBuild.BuildErrorInsightCheck;
    /// <summary>Internes Merkmal: Das einmalige Angebot, die Error Insight abzuschalten, wurde schon gezeigt (#567,
    /// build.errorInsightOffered).</summary>
    property BuildErrorInsightOffered: Boolean read FBuild.BuildErrorInsightOffered
      write FBuild.BuildErrorInsightOffered;
    /// <summary>Nach jedem Bau die Compilermeldungen mit den Atlas-Befunden vergleichen und sammeln, was keine Regel
    /// meldet (#3933, build.ruleGaps).</summary>
    property BuildRuleGaps: Boolean read FBuild.BuildRuleGaps write FBuild.BuildRuleGaps;
    /// <summary>Internes Merkmal: zuletzt genutzte Größe des Dialogs „Atlas-Regellücken“, etwa „760x470“; leer =
    /// Vorgabe (#3933, build.ruleGapsSize).</summary>
    property BuildRuleGapsSize: string read FBuild.BuildRuleGapsSize write FBuild.BuildRuleGapsSize;
    /// <summary>Marken an den Editor-Reitern für Fehler und Warnungen (#563, build.tabMarkers): all = Compiler und
    /// Atlas, compiler = nur Compilermeldungen, off = keine.</summary>
    property BuildTabMarkers: string read FBuild.BuildTabMarkers write FBuild.BuildTabMarkers;
    /// <summary>Bei einem internen Compilerfehler (F2084, „Out of memory“ des Compilers) einen Dialog mit den
    /// Schritten zeigen, die meist helfen (#566, build.internalErrorHelp).</summary>
    property BuildInternalErrorHelp: Boolean read FBuild.BuildInternalErrorHelp write FBuild.BuildInternalErrorHelp;
    /// <summary>Nach dem Speichern einer Unit im Statusfeld zeigen, wie viele Units eine Änderung im interface neu
    /// übersetzen lässt und wie lange das etwa dauert (#2636, build.interfaceChangeCost).</summary>
    property BuildInterfaceChangeCost: Boolean read FBuild.BuildInterfaceChangeCost
      write FBuild.BuildInterfaceChangeCost;
    /// <summary>Release-Build-Wächter (#533, build.releaseGuard): vor make und build in einer Release-Konfiguration
    /// die Projektoptionen prüfen, dazu der Befehl „Release-Build prüfen“ (Atlas.CheckRelease) mit Tipp. Aus = keine
    /// Prüfung, Befehl und Tipp verschwinden.</summary>
    property ReleaseGuard: Boolean read FBuild.ReleaseGuard write FBuild.ReleaseGuard;
    /// <summary>Verhalten bei Verstößen (build.gate, #529): off, warn oder block (bricht den Build ab). Gilt für die
    /// Prüfung vor dem Kompilieren (off = keine Prüfung) und den Release-Wächter (#533, off und warn melden nur).
    /// </summary>
    property BuildGate: string read FBuild.BuildGate write FBuild.BuildGate;
    /// <summary>Projektaufgaben (#900, tasks.enabled): Aufgaben aus dem Abschnitt „tasks“ von atlas.json mit Befehlen,
    /// Menü Atlas › Aufgaben, Tasten je Aufgabe, Statusfeld und Schnellaktion. Aus = keine Befehle, kein Menü, keine
    /// Tasten und kein Lauf vor dem Build.</summary>
    property TasksEnabled: Boolean read FBuild.TasksEnabled write FBuild.TasksEnabled;
    /// <summary>Fundstellen der Ausgabe als Befunde in Problemliste und Editor (tasks.problemsFromOutput); aus = nur
    /// die Ausgabe im Register „Atlas-Aufgaben“.</summary>
    property TasksProblemsFromOutput: Boolean read FBuild.TasksProblemsFromOutput write FBuild.TasksProblemsFromOutput;
    /// <summary>Aufgaben der Gruppe „check“ vor jedem Compile/Build (tasks.beforeBuild): off, warn (Build läuft,
    /// Befunde erscheinen) oder block (Exit-Code ungleich 0 oder Fehler brechen den Build ab). „beforeBuild“ einer
    /// Aufgabe überschreibt den Wert.</summary>
    property TasksBeforeBuild: string read FBuild.TasksBeforeBuild write FBuild.TasksBeforeBuild;
    /// <summary>Geänderte Dateien vor dem Start einer Aufgabe speichern (tasks.saveBeforeRun).</summary>
    property TasksSaveBeforeRun: Boolean read FBuild.TasksSaveBeforeRun write FBuild.TasksSaveBeforeRun;
    /// <summary>„Alle Prüfungen ausführen“ und der Lauf vor dem Build starten die check-Aufgaben gleichzeitig
    /// (tasks.runChecksParallel); aus = nacheinander.</summary>
    property TasksRunChecksParallel: Boolean read FBuild.TasksRunChecksParallel write FBuild.TasksRunChecksParallel;
    /// <summary>Register „Atlas-Aufgaben“ zeigt nur die erkannten Fundstellen (tasks.onlyFindings); aus = die ganze
    /// Ausgabe. Umschaltbar über den Befehl „Aufgaben: nur Befunde / ganze Ausgabe“.</summary>
    property TasksOnlyFindings: Boolean read FBuild.TasksOnlyFindings write FBuild.TasksOnlyFindings;
    /// <summary>Die Schnellaktion „Aufgaben einrichten …“ der Willkommensseite schlägt vor, Projektaufgaben aus
    /// vorhandenen Skripten anzulegen, wenn das Projekt Kandidaten, aber keine Aufgaben hat
    /// (taskRunner.suggestSetup, #2298).</summary>
    property TasksSuggestSetup: Boolean read FBuild.TasksSuggestSetup write FBuild.TasksSuggestSetup;
    /// <summary>Aufgaben mit runOn "save" starten nach dem Speichern einer passenden Datei, 2 s entprellt
    /// (taskRunner.runOnSave, #2299). Hauptschalter; ohne ihn gelten nur die von Hand gestarteten.</summary>
    property TasksRunOnSave: Boolean read FBuild.TasksRunOnSave write FBuild.TasksRunOnSave;
    /// <summary>Startprofile führen ihre Aufgaben before (vor dem Start) und after (nach dem Ende des Programms) aus
    /// (taskRunner.startProfiles, #2300). Aus = „Start“ und „Ohne Debugger starten“ wie ohne Atlas.</summary>
    property TasksStartProfiles: Boolean read FBuild.TasksStartProfiles write FBuild.TasksStartProfiles;
    /// <summary>Zeitlimit der Prüfung vor dem Kompilieren in ms (build.gateTimeoutMs, #529); danach läuft der
    /// Compile ungeprüft.</summary>
    property BuildGateTimeoutMs: Integer read FBuild.BuildGateTimeoutMs write FBuild.BuildGateTimeoutMs;
    /// <summary>Ein Build des Benutzers, der länger dauert (Sekunden), meldet sein Ende außerhalb der IDE, wenn sie
    /// nicht im Vordergrund ist (build.notifyAfterSeconds, #535); 0 = aus.</summary>
    property BuildNotifyAfterSeconds: Integer read FBuild.BuildNotifyAfterSeconds
      write FBuild.BuildNotifyAfterSeconds;
    /// <summary>Kompilierreihenfolge der Projektgruppe vor jedem Gruppen-Build prüfen (build.checkGroupOrder, #557).
    /// </summary>
    property BuildCheckGroupOrder: Boolean read FBuild.BuildCheckGroupOrder write FBuild.BuildCheckGroupOrder;
    /// <summary>Ausgabeordner der Gruppe mitprüfen (build.checkOutputDirs, #562).</summary>
    property BuildCheckOutputDirs: Boolean read FBuild.BuildCheckOutputDirs write FBuild.BuildCheckOutputDirs;
    /// <summary>Nach den Compilerfehlern F2051, F2063 und F2084 die .dcu im Suchpfad auf veraltete, doppelte und
    /// fremde prüfen und melden (build.checkDcus, #552).</summary>
    property BuildCheckDcus: Boolean read FBuild.BuildCheckDcus write FBuild.BuildCheckDcus;
    /// <summary>Kombinationen für „Alle Kombinationen bauen“ (build.matrix, #553): „Konfiguration|Plattform“ durch
    /// Komma getrennt; leer = alle, die das Projekt kennt.</summary>
    property BuildMatrix: string read FBuild.BuildMatrix write FBuild.BuildMatrix;
    /// <summary>So viele erfolgreiche Builds merkt sich Atlas für „Was hat den Build kaputt gemacht?“
    /// (build.snapshots, #555); 0 = aus.</summary>
    property BuildSnapshots: Integer read FBuild.BuildSnapshots write FBuild.BuildSnapshots;
    /// <summary>Ab wie viel Prozent des Medians der letzten 20 vergleichbaren Builds ein Build als langsam gemeldet
    /// wird (build.slowBuildPercent, #570); 0 = aus.</summary>
    property BuildSlowBuildPercent: Integer read FBuild.BuildSlowBuildPercent write FBuild.BuildSlowBuildPercent;
    /// <summary>Bau-Zwilling anbieten (build.twin.enabled, #2303).</summary>
    property BuildTwinEnabled: Boolean read FBuild.BuildTwinEnabled write FBuild.BuildTwinEnabled;
    /// <summary>Pfad von Tools\Build-Ide.ps1 (build.twin.script); leer = im Projektordner oder darüber
    /// suchen.</summary>
    property BuildTwinScript: string read FBuild.BuildTwinScript write FBuild.BuildTwinScript;
    /// <summary>Ziele des Zwillings (build.twin.targets): „Plattform/Konfiguration“ durch Komma getrennt; leer = wie im
    /// Projekt eingestellt.</summary>
    property BuildTwinTargets: string read FBuild.BuildTwinTargets write FBuild.BuildTwinTargets;
    /// <summary>Weg des Zwillings (build.twin.way): auto (MSBuild mit dem Kommandozeilen-Compiler, wo Delphi ihn
    /// erlaubt, sonst die zweite IDE), compiler oder ide.</summary>
    property BuildTwinWay: string read FBuild.BuildTwinWay write FBuild.BuildTwinWay;
    /// <summary>Auslöser des Zwillings (build.twin.trigger): manual (nur der Befehl), commit (neuer Stand der
    /// Arbeitskopie) oder idle (gespeichert und Ruhe in der IDE).</summary>
    property BuildTwinTrigger: string read FBuild.BuildTwinTrigger write FBuild.BuildTwinTrigger;
    /// <summary>Der Zwilling baut eine Kopie des Arbeitsstands samt ungespeicherten Puffern (build.twin.snapshot);
    /// aus = den Stand auf der Platte im Arbeitsordner.</summary>
    property BuildTwinSnapshot: Boolean read FBuild.BuildTwinSnapshot write FBuild.BuildTwinSnapshot;
    /// <summary>Testprojekte, die nach ihrem Bau im Zwilling laufen (build.twin.tests): Namen ohne Endung, auch mit *,
    /// durch Komma getrennt; leer = keine.</summary>
    property BuildTwinTests: string read FBuild.BuildTwinTests write FBuild.BuildTwinTests;
    /// <summary>Stufe der Prüfung je Branch (build.gateByBranch, #2634): „Muster=Stufe“ durch Semikolon getrennt,
    /// z. B. "main=block; release/*=block; claude/*=off"; leer = es gilt build.gate. atlas.json des Projekts
    /// überdeckt sie.</summary>
    property BuildGateByBranch: string read FBuild.BuildGateByBranch write FBuild.BuildGateByBranch;
    /// <summary>Ein blockierter Build (build.gate = block) lässt sich einmal mit Grund übersteuern
    /// (build.gateOverride, #2639): Nach dem Abbruch erscheint der Dialog „Build blockiert“; aus = das Gate verhält
    /// sich wie bisher (stilles Übergehen binnen 10 s).</summary>
    property BuildGateOverride: Boolean read FBuild.BuildGateOverride write FBuild.BuildGateOverride;
    /// <summary>Fehlende Begleitänderungen (coChange der atlas.json) in der Prüfung vor dem Compile melden
    /// (build.gateCoChange, #3921): verglichen werden die nicht eingecheckten Änderungen; mit Schweregrad Fehler zählen
    /// sie wie jeder Fehler für build.gate.</summary>
    property BuildGateCoChange: Boolean read FBuild.BuildGateCoChange write FBuild.BuildGateCoChange;
    /// <summary>SDK der Zielplattform vor dem Bauen prüfen (buildPipeline.sdkCheck, #2659): Für Linux64, macOS,
    /// Android und iOS meldet die Pipeline ein fehlendes oder dem Profil nicht zugeordnetes SDK vor dem Bauen; mit
    /// build.gate = block bricht es den Lauf ab. Aus = kein Schritt.</summary>
    property BuildSdkCheck: Boolean read FBuild.BuildSdkCheck write FBuild.BuildSdkCheck;
    /// <summary>Befehl „Auslieferung prüfen“ (buildPipeline.delivery, #2661): fasst Release-Optionen, Version,
    /// Manifest, Symbol, Ressourcen und Bereitstellung des aktiven Projekts mit einer Ampel je Punkt zusammen.
    /// </summary>
    property BuildDelivery: Boolean read FBuild.BuildDelivery write FBuild.BuildDelivery;
    /// <summary>Punkte der Auslieferungsseite (buildPipeline.delivery.checks): Namen release, version, manifest, icon,
    /// resources, deployment durch Komma, "-Name" schaltet einen Punkt ab; leer = alle.</summary>
    property BuildDeliveryChecks: string read FBuild.BuildDeliveryChecks write FBuild.BuildDeliveryChecks;
    /// <summary>Befehl „Build-Ereignisse anzeigen“ (buildPipeline.buildEvents, #3950): zeigt Pre-Build-, Pre-Link-
    /// und Post-Build-Ereignis der aktiven Konfiguration und Plattform mit Befunden im Meldungsfenster.</summary>
    property BuildEventsView: Boolean read FBuild.BuildEventsView write FBuild.BuildEventsView;
    /// <summary>Geladene Bibliotheken und Pflichtdateien prüfen (buildPipeline.deploymentCheck, #2659): off, warn
    /// oder block. Fehlt eine Datei in der Bereitstellung der Plattform bzw. im Ausgabeordner, meldet die Pipeline
    /// es; nur mit block bricht sie den Lauf ab.</summary>
    property BuildDeploymentCheck: string read FBuild.BuildDeploymentCheck write FBuild.BuildDeploymentCheck;
    /// <summary>Quelltextstand vor dem Build in eine Include-Datei schreiben (build.sourceInfo, #2628, #532): Commit,
    /// Branch, geänderte Dateien, Datum, Konfiguration und Plattform als Konstanten für {$I Projekt.BuildInfo.inc}.
    /// </summary>
    property BuildSourceInfo: Boolean read FBuild.BuildSourceInfo write FBuild.BuildSourceInfo;
    /// <summary>Name der Include-Datei (build.sourceInfo.file), relativ zur .dproj; leer =
    /// &lt;Projekt&gt;.BuildInfo.inc.</summary>
    property BuildSourceInfoFile: string read FBuild.BuildSourceInfoFile write FBuild.BuildSourceInfoFile;
    /// <summary>Schlüssel der Versionsinformationen, der für den Build „Branch Commit“ trägt
    /// (build.sourceInfo.versionKey); leer = keiner.</summary>
    property BuildSourceInfoVersionKey: string read FBuild.BuildSourceInfoVersionKey
      write FBuild.BuildSourceInfoVersionKey;
    /// <summary>Build-Nummer der Versionsinformationen mit jedem Build um eins erhöhen
    /// (build.sourceInfo.incrementBuild, #532).</summary>
    property BuildSourceInfoIncrement: Boolean read FBuild.BuildSourceInfoIncrement
      write FBuild.BuildSourceInfoIncrement;
    /// <summary>Konfigurationen, die außer „Release“ als Release gelten (build.releaseConfigs), durch Komma
    /// getrennt.</summary>
    property ReleaseConfigs: string read FBuild.ReleaseConfigs write FBuild.ReleaseConfigs;
    /// <summary>Prüfungen des Release-Wächters mit an/aus und Sollwert (build.releaseChecks), Textform wie
    /// TAtlasReleaseChecks.ToText, z. B. "debugDefine,debugInfo=off,-assertions=off,…".</summary>
    property ReleaseChecks: string read FBuild.ReleaseChecks write FBuild.ReleaseChecks;
    /// <summary>Masken der Units nur zum Entwickeln, die in der uses der .dpr in {$IFDEF DEBUG} stehen sollen
    /// (build.releaseDebugUnits, #2301), durch Komma getrennt.</summary>
    property ReleaseDebugUnits: string read FBuild.ReleaseDebugUnits write FBuild.ReleaseDebugUnits;
    /// <summary>Woher der Release-Wächter die Version nimmt, die das Programm führt (build.releaseVersionSource,
    /// #2642): "tag" oder Unit.Typ.Konstante; '' = keine Prüfung.</summary>
    property ReleaseVersionSource: string read FBuild.ReleaseVersionSource write FBuild.ReleaseVersionSource;
    /// <summary>Stückliste (SBOM) schreiben (build.sbom, #3617): off oder afterRelease (nach jedem erfolgreichen
    /// Release-Build neben die Exe).</summary>
    property ReleaseSbom: string read FBuild.ReleaseSbom write FBuild.ReleaseSbom;
    /// <summary>Format der Stückliste (build.sbomFormat, #3617): cyclonedx (CycloneDX 1.6) oder spdx (SPDX 3.0.1).
    /// </summary>
    property ReleaseSbomFormat: string read FBuild.ReleaseSbomFormat write FBuild.ReleaseSbomFormat;
    /// <summary>Fenster „Atlas Components“ (build.componentsWindow, #3618): Stückliste des aktiven Projekts mit Befehl
    /// und Menüeintrag. Aus = weder Fenster noch Befehl.</summary>
    property BuildComponentsWindow: Boolean read FBuild.BuildComponentsWindow write FBuild.BuildComponentsWindow;
    /// <summary>Trennzeichen des CSV-Exports im Fenster „Atlas Components“ (build.componentsCsvSeparator, #3886): ein
    /// Zeichen oder \t; '' = Listentrennzeichen des Systems.</summary>
    property BuildComponentsCsvSeparator: string read FBuild.BuildComponentsCsvSeparator
      write FBuild.BuildComponentsCsvSeparator;
    /// <summary>Einzelnen Test im Debugger starten (#585, tests.debug): Befehl „Test am Cursor debuggen“
    /// (Atlas.DebugTest) mit Tipp, Eintrag im Kontextmenü und Marke „Debuggen“ der Code Lens; braucht TestRun. Aus
    /// = Befehl, Tipp und Marke verschwinden.</summary>
    property TestDebug: Boolean read FDebug.TestDebug write FDebug.TestDebug;
    /// <summary>Beim Test-Debuggen am Anfang der Methode anhalten (#585, debug.testBreakAtStart): einmaliger
    /// Haltepunkt an der ersten Anweisung, nach dem Halt entfernt.</summary>
    property TestBreakAtStart: Boolean read FDebug.TestBreakAtStart write FDebug.TestBreakAtStart;
    /// <summary>Variablenwerte im Hover beim Debuggen (#891, debug.hoverValues): Bei angehaltenem Prozess wertet
    /// Atlas den Ausdruck unter der Maus über den Debugger der IDE aus und zeigt den Wert oben im Tooltip (bzw.
    /// im Tooltip der IDE, wenn der eigene aus ist); aus = kein Wert.</summary>
    property DebugHoverValues: Boolean read FDebug.DebugHoverValues write FDebug.DebugHoverValues;
    /// <summary>Visualisierer für häufige Typen (#835, debug.visualizers): Ersatztexte für Listen, Dictionaries,
    /// Datenmengen, Bytes und Streams, JSON, Farben, TGUID, Geometrie und Grafiken im Hover, in Überwachten
    /// Ausdrücken und Lokalen Variablen, dazu das Ansichtsfenster über die Lupe; aus = die IDE zeigt ihre Texte.
    /// </summary>
    property DebugVisualizers: Boolean read FDebug.DebugVisualizers write FDebug.DebugVisualizers;
    /// <summary>Arten der Visualisierer (debug.visualizers.types), kommagetrennt, normalisiert.</summary>
    property DebugVisualizerTypes: string read FDebug.DebugVisualizerTypes write FDebug.DebugVisualizerTypes;
    /// <summary>Namensfelder für Objekte in Listen (debug.visualizers.nameFields).</summary>
    property DebugVisualizerNameFields: string read FDebug.DebugVisualizerNameFields
      write FDebug.DebugVisualizerNameFields;
    /// <summary>Höchstlänge des Ersatztexts (debug.visualizers.maxLength).</summary>
    property DebugVisualizerMaxLength: Integer read FDebug.DebugVisualizerMaxLength
      write FDebug.DebugVisualizerMaxLength;
    /// <summary>Zeitlimit je Auswertung in ms (debug.visualizers.timeoutMs).</summary>
    property DebugVisualizerTimeoutMs: Integer read FDebug.DebugVisualizerTimeoutMs
      write FDebug.DebugVisualizerTimeoutMs;
    /// <summary>Größtes gelesenes Bild in Pixeln (debug.visualizers.maxImagePixels).</summary>
    property DebugVisualizerMaxImagePixels: Integer read FDebug.DebugVisualizerMaxImagePixels
      write FDebug.DebugVisualizerMaxImagePixels;
    /// <summary>fields, properties oder calls (debug.visualizers.evaluation).</summary>
    property DebugVisualizerEvaluation: string read FDebug.DebugVisualizerEvaluation
      write FDebug.DebugVisualizerEvaluation;
    /// <summary>Eigene Wertdarstellungen (#854, debug.displayRules): Regeln aus // atlas-debug:,
    /// [AtlasDebugDisplay] und der Projektdatei .atlas im Hover, in Überwachten Ausdrücken und Lokalen Variablen;
    /// aus = die IDE zeigt ihre eigenen Werte.</summary>
    property DebugDisplayRules: Boolean read FDebug.DebugDisplayRules write FDebug.DebugDisplayRules;
    /// <summary>Getter und Funktionsaufrufe in Vorlagen auswerten (debug.displayRules.allowCalls); aus = nur Felder
    /// und Eigenschaften mit direktem Feldzugriff.</summary>
    property DebugDisplayRulesAllowCalls: Boolean read FDebug.DebugDisplayRulesAllowCalls
      write FDebug.DebugDisplayRulesAllowCalls;
    /// <summary>Gezielt hineinspringen (#836, debug.stepIntoTarget): Befehl mit Tastenkürzel, Kontextmenü und
    /// Befehlspalette, der im angehaltenen Zustand die Aufrufe der Anweisung zur Wahl stellt; aus = Kürzel frei, kein
    /// Menüeintrag.</summary>
    property DebugStepIntoTarget: Boolean read FDebug.DebugStepIntoTarget write FDebug.DebugStepIntoTarget;
    /// <summary>debug.stepFilters (#850): F7 überspringt eigene Routinen der Arten aus debug.stepFilters.kinds und
    /// Methoden nach debug.stepFilters.patterns und hält in der Routine, um die es geht; Umschalt+F7 springt ohne
    /// Filter hinein.</summary>
    property DebugStepFilters: Boolean read FDebug.DebugStepFilters write FDebug.DebugStepFilters;
    /// <summary>Gefilterte Arten (debug.stepFilters.kinds, kommagetrennt): getters, setters, trivial, operators,
    /// emptyConstructors; Vorgabe getters,trivial.</summary>
    property DebugStepFilterKinds: string read FDebug.DebugStepFilterKinds write FDebug.DebugStepFilterKinds;
    /// <summary>Gefilterte Methoden nach Muster (debug.stepFilters.patterns): Unit.Klasse.Methode mit * als
    /// Platzhalter, durch ; getrennt.</summary>
    property DebugStepFilterPatterns: string read FDebug.DebugStepFilterPatterns write FDebug.DebugStepFilterPatterns;
    /// <summary>Tastenkürzel „Gezielt hineinspringen“ (debug.stepIntoTarget.key, 0 = keins).</summary>
    property DebugStepIntoTargetKey: Integer read FDebug.DebugStepIntoTargetKey write FDebug.DebugStepIntoTargetKey;
    /// <summary>Beim nächsten Ereignis anhalten (#856, debug.breakOnNextEvent): Befehl im Menü Start und in der
    /// Befehlspalette, der vorübergehende Haltepunkte auf die Ereignis-Handler setzt; aus = kein Befehl, kein
    /// Menüeintrag.</summary>
    property DebugBreakOnNextEvent: Boolean read FDebug.DebugBreakOnNextEvent write FDebug.DebugBreakOnNextEvent;
    /// <summary>Häufige Ereignisse, die nur auf ausdrückliche Wahl beobachtet werden
    /// (debug.breakOnNextEvent.excluded, kommagetrennt).</summary>
    property DebugBreakOnNextEventExcluded: string read FDebug.DebugBreakOnNextEventExcluded
      write FDebug.DebugBreakOnNextEventExcluded;
    /// <summary>Anhalten bei Datenzugriff (#870, debug.dataBreaks): Befehl im Menü Start und in der Befehlspalette,
    /// der vorübergehende Haltepunkte auf eigene SQL- und HTTP-Aufrufe setzt und nur bei passendem Text anhält;
    /// aus = kein Befehl, kein Menüeintrag.</summary>
    property DebugDataBreaks: Boolean read FDebug.DebugDataBreaks write FDebug.DebugDataBreaks;
    /// <summary>Beobachtete Klassen (debug.dataBreaks.classes, kommagetrennt, unbekannte mit =sql bzw. =http).
    /// </summary>
    property DebugDataBreaksClasses: string read FDebug.DebugDataBreaksClasses write FDebug.DebugDataBreaksClasses;
    /// <summary>Haltepunkte, die nicht greifen werden (#577, debug.checkBreakpoints): Vor dem Start einer
    /// Debug-Sitzung meldet Atlas Haltepunkte auf Zeilen ohne Code, in inaktiven Zweigen, unter {$D-} und in Units
    /// anderer Projekte der Gruppe, mit Verschieben auf die nächste Codezeile; dazu der Befehl „Haltepunkte prüfen“.
    /// Aus = keine Prüfung, kein Befehl.</summary>
    property DebugCheckBreakpoints: Boolean read FDebug.DebugCheckBreakpoints write FDebug.DebugCheckBreakpoints;
    /// <summary>Haltepunkte auf Methoden nach Name oder Muster (#855, debug.methodBreakpoints): Befehle
    /// „Haltepunkt auf Methoden …“ und „Haltepunktgruppen der Methoden …“, Gruppen mit „Mitwachsen“ beim Debug-Start.
    /// Aus = keine Befehle, kein Mitwachsen.</summary>
    property DebugMethodBreakpoints: Boolean read FDebug.DebugMethodBreakpoints
      write FDebug.DebugMethodBreakpoints;
    /// <summary>Haltepunkt nur für ein Objekt (#857, debug.instanceBreakpoints): Befehle „Haltepunkt nur für dieses
    /// Objekt“ (Bedingung auf die Adresse von Self) und „Haltepunkt nur wenn …“ (Feldwert von Self) im Kontextmenü
    /// des Editors; vor dem nächsten Start die Frage zu Adressbedingungen der letzten Sitzung. Aus = keine Befehle,
    /// keine Frage.</summary>
    property DebugInstanceBreakpoints: Boolean read FDebug.DebugInstanceBreakpoints
      write FDebug.DebugInstanceBreakpoints;
    /// <summary>Anhalten, wenn sich ein Feld ändert (#584, debug.dataBreakpoints): Befehl „Anhalten, wenn sich …
    /// ändert“ im Kontextmenü des Editors setzt im angehaltenen Programm einen Datenhaltepunkt auf das Feld unter der
    /// Schreibmarke; Atlas zeigt beim Halt alten und neuen Wert und entfernt seine Datenhaltepunkte am Ende der
    /// Sitzung. Aus = kein Befehl.</summary>
    property DebugDataBreakpoints: Boolean read FDebug.DebugDataBreakpoints write FDebug.DebugDataBreakpoints;
    /// <summary>Haltepunkt-Sätze (#586, debug.breakpointSetPerBranch): Ein Satz mit Branch wird beim Wechsel der
    /// Arbeitskopie auf diesen Branch aktiv. Aus = Sätze nur über die Befehle.</summary>
    property DebugBreakpointSetPerBranch: Boolean read FDebug.DebugBreakpointSetPerBranch
      write FDebug.DebugBreakpointSetPerBranch;
    /// <summary>Bis hier ausführen per Klick (#851, debug.runToClick): Im angehaltenen Zustand zeigt eine schmale
    /// Spalte im Rand an ausführbaren Zeilen unter der Maus ▶; Klick führt bis dorthin aus, Strg+Klick ohne Halt an
    /// anderen Haltepunkten; dazu die Befehle „Bis hier“ und „Einmaliger Haltepunkt“. Aus = nichts davon.</summary>
    property DebugRunToClick: Boolean read FDebug.DebugRunToClick write FDebug.DebugRunToClick;
    /// <summary>Ausführungspfeil ziehen (#871, debug.dragNextStatement, experimentell): Im angehaltenen Zustand
    /// lässt sich der Pfeil in einer Spalte im Rand auf eine andere ausführbare Zeile derselben Routine ziehen; dazu
    /// der Befehl „Nächste Anweisung hier“. Setzt nur den Befehlszähler. Aus = nichts davon.</summary>
    property DebugDragNextStatement: Boolean read FDebug.DebugDragNextStatement write FDebug.DebugDragNextStatement;
    /// <summary>Hinweis auf die Folgen beim ersten Setzen der nächsten Anweisung bestätigt (#871, Zustand).
    /// </summary>
    property DebugNextStatementNoticeShown: Boolean read FDebug.DebugNextStatementNoticeShown
      write FDebug.DebugNextStatementNoticeShown;
    /// <summary>Haltepunktfenster (#863, debug.breakpointsWindow): eigenes andockbares Fenster mit Suche,
    /// Filterchips, Etiketten, Trefferzahlen dieser Sitzung und Gruppen. Aus = kein Fenster, kein Befehl.</summary>
    property DebugBreakpointsWindow: Boolean read FDebug.DebugBreakpointsWindow write FDebug.DebugBreakpointsWindow;
    /// <summary>Haltepunkte wandern mit dem Code (#841, debug.breakpointAnchors): Nach Änderungen von außen
    /// (neu geladen, Branchwechsel, viele Zeilen auf einmal) setzt Atlas die Haltepunkte über ihren Anker auf die
    /// passende Zeile; nicht zuordenbare kommen in die Liste „Verwaist“. Aus = die IDE lässt sie, wo sie sind.
    /// </summary>
    property DebugBreakpointAnchors: Boolean read FDebug.DebugBreakpointAnchors write FDebug.DebugBreakpointAnchors;
    /// <summary>Abhängige Haltepunkte und Trefferbedingungen (#864, debug.breakpointRules): erst aktiv nach einem
    /// anderen Haltepunkt, Trefferbedingung und Thread-Filter je Haltepunkt. Aus = wie in der IDE.</summary>
    property DebugBreakpointRules: Boolean read FDebug.DebugBreakpointRules write FDebug.DebugBreakpointRules;
    /// <summary>„kein Zugriff auf Wert“ erklären (#840, debug.explainUnavailable): Scheitert die Auswertung im Hover
    /// oder in den Werten im Editor mit einem bekannten Text der IDE, zeigt Atlas „‹kein Zugriff›“ mit Ursache
    /// (Release-Start, $D-/$L-, $O+, Lebensdauer, inline, Bibliothek ohne Debug-DCUs), Herkunft des Schalters und
    /// Korrekturen. Aus = Fehler wie bisher ausgeblendet, keine Anfrage.</summary>
    property DebugExplainUnavailable: Boolean read FDebug.DebugExplainUnavailable write FDebug.DebugExplainUnavailable;
    /// <summary>Vervollständigung in Debugger-Dialogen (#538, debug.completionInDialogs): In „Auswerten/Ändern“, im
    /// Überwachungsausdruck und in Bedingung und Log-Ausdruck eines Haltepunkts bietet Atlas Bezeichner aus dem
    /// Gültigkeitsbereich des Ausführungspunkts bzw. der Haltepunktzeile an; Pfeil nach unten im leeren Feld zeigt
    /// die letzten 20 Ausdrücke des Projekts. Aus = kein Zeitgeber, keine Anfrage, kein Verlauf.</summary>
    property DebugCompletionInDialogs: Boolean read FDebug.DebugCompletionInDialogs
      write FDebug.DebugCompletionInDialogs;
    /// <summary>Fenster „Auswerten“ (#784, debug.evaluateWindow): andockbares Fenster mit mehreren Ausdrücken, die
    /// bei jedem Halt neu ausgewertet werden; Objekte, Records und Arrays klappen auf (Felder aus dem Atlas-Index),
    /// geänderte Werte sind markiert, Ansichten Text, Zeilen, JSON und Hex, Ändern, Festheften, Verlauf mit 50
    /// Ausdrücken je Projekt. Aus = kein Fenster, kein Befehl, Strg+F7 bleibt bei der IDE.</summary>
    property DebugEvaluateWindow: Boolean read FDebug.DebugEvaluateWindow write FDebug.DebugEvaluateWindow;
    /// <summary>Strg+F7 öffnet das Fenster „Auswerten“ (#784, debug.evaluateWindow.replaceCtrlF7) mit dem Ausdruck
    /// unter dem Cursor statt des Dialogs „Auswerten/Ändern“; mit Umschalttaste bzw. Befehl
    /// Atlas.DebugEvaluateIdeDialog kommt der Dialog der IDE. Aus = Strg+F7 gehört der IDE.</summary>
    property DebugEvaluateReplaceCtrlF7: Boolean read FDebug.DebugEvaluateReplaceCtrlF7
      write FDebug.DebugEvaluateReplaceCtrlF7;
    /// <summary>with-Variable ergänzen (#3491, debug.evaluateWindow.qualifyWith): Strg+F7 im Rumpf einer
    /// with-Anweisung stellt dem Ausdruck das with-Element voran, zu dem sein erster Name gehört (Namensauflösung
    /// des Servers). Aus = der Ausdruck bleibt, wie er im Editor steht.</summary>
    property DebugEvaluateQualifyWith: Boolean read FDebug.DebugEvaluateQualifyWith
      write FDebug.DebugEvaluateQualifyWith;
    /// <summary>Datenmenge als Tabelle (#3024, debug.evaluateWindow.dataSetTable): Knopf „Tabelle …“ im Fenster
    /// „Auswerten“ öffnet ein Fenster mit den Datensätzen eines TDataSet. Aus = kein Knopf.</summary>
    property DebugEvaluateDataSetTable: Boolean read FDebug.DebugEvaluateDataSetTable
      write FDebug.DebugEvaluateDataSetTable;
    /// <summary>Zeilen je Seite der Tabelle (#3024, debug.evaluateWindow.dataSetTable.pageSize).</summary>
    property DebugEvaluateDataSetTablePageSize: Integer read FDebug.DebugEvaluateDataSetTablePageSize
      write FDebug.DebugEvaluateDataSetTablePageSize;
    /// <summary>Cursor zum Lesen bewegen (#3024, debug.evaluateWindow.dataSetTable.moveCursor): never, ask, always.
    /// </summary>
    property DebugEvaluateDataSetTableMoveCursor: string read FDebug.DebugEvaluateDataSetTableMoveCursor
      write FDebug.DebugEvaluateDataSetTableMoveCursor;
    /// <summary>debug.explainAccessViolation (#865): Beim Halt wegen einer Zugriffsverletzung in eigenem Code die
    /// Zugriffsketten der Zeile auswerten und das nil-Glied, ein freigegebenes Objekt oder einen Index außerhalb in
    /// der Exception-Leiste bzw. in den Meldungen nennen.</summary>
    property DebugExplainAccessViolation: Boolean read FDebug.DebugExplainAccessViolation
      write FDebug.DebugExplainAccessViolation;
    /// <summary>debug.explainAccessViolation.allowCalls (#865): Glieder mit Getter oder Funktionsaufruf auswerten;
    /// aus bleiben sie „nicht ausgewertet“.</summary>
    property DebugExplainAccessViolationAllowCalls: Boolean read FDebug.DebugExplainAccessViolationAllowCalls
      write FDebug.DebugExplainAccessViolationAllowCalls;
    /// <summary>debug.moduleOfAddress (#1820): Modul der Fehleradresse (Programm, RTL/VCL, Windows, Fremdmodul) in
    /// der Erklärung einer Zugriffsverletzung nennen, bei Fremdmodulen mit der letzten eigenen Stelle.</summary>
    property DebugModuleOfAddress: Boolean read FDebug.DebugModuleOfAddress write FDebug.DebugModuleOfAddress;
    /// <summary>debug.deadlocks (#587): Befehl „Was wartet worauf?“: Wartepunkte aller Threads eines
    /// angehaltenen Programms und bekannte Muster von Verklemmungen im Ergebnisfenster.</summary>
    property DebugDeadlocks: Boolean read FDebug.DebugDeadlocks write FDebug.DebugDeadlocks;
    /// <summary>debug.leakReport (#1875): Leckbericht am Ende einer Debug-Sitzung einsammeln (Meldungsfenster von
    /// ReportMemoryLeaksOnShutdown, FastMM-Logdatei) und im Fenster „Atlas-Lecks“ zeigen.</summary>
    property DebugLeakReport: Boolean read FDebug.DebugLeakReport write FDebug.DebugLeakReport;
    /// <summary>debug.leakReport.compare (#1875): mit dem letzten Lauf je Projekt und Konfiguration vergleichen.
    /// </summary>
    property DebugLeakReportCompare: Boolean read FDebug.DebugLeakReportCompare write FDebug.DebugLeakReportCompare;
    /// <summary>debug.leakReport.window (#1875): Fenster „Atlas-Lecks“ bei Lecks öffnen.</summary>
    property DebugLeakReportWindow: Boolean read FDebug.DebugLeakReportWindow write FDebug.DebugLeakReportWindow;
    /// <summary>debug.parallelStacks (#837): Fenster „Parallele Aufrufstapel“: die Stapel aller Threads beim Halt als
    /// Baum, gemeinsame Rahmen einmal mit der Zahl der Threads, wartende hervorgehoben.</summary>
    property DebugParallelStacks: Boolean read FDebug.DebugParallelStacks write FDebug.DebugParallelStacks;
    /// <summary>debug.callStackWindow (#843): Fenster „Aufrufstapel“ des aktuellen Threads mit lesbaren Parametern,
    /// zugeklappten Bibliotheksrahmen, Suche, Kopieren und Vergleich mit dem letzten Halt.</summary>
    property DebugCallStackWindow: Boolean read FDebug.DebugCallStackWindow write FDebug.DebugCallStackWindow;
    /// <summary>debug.callStackWindow.evaluateParams (#843): Parameter einzeln auswerten statt nur den Rahmentext
    /// der IDE zu zeigen.</summary>
    property DebugCallStackWindowEvaluateParams: Boolean read FDebug.DebugCallStackWindowEvaluateParams
      write FDebug.DebugCallStackWindowEvaluateParams;
    /// <summary>debug.threadsInSource (#852): beim Halt im Rand jeder Zeile, an der andere Threads stehen, ein
    /// Zeichen mit Anzahl; Threads markieren.</summary>
    property DebugThreadsInSource: Boolean read FDebug.DebugThreadsInSource write FDebug.DebugThreadsInSource;
    /// <summary>debug.threadFreeze (#852, experimentell): Threads einfrieren und auftauen
    /// (SuspendThread/ResumeThread).</summary>
    property DebugThreadFreeze: Boolean read FDebug.DebugThreadFreeze write FDebug.DebugThreadFreeze;
    /// <summary>debug.asyncOrigin (#859, experimentell): Herkunft von TThread.Queue, Synchronize und TTask merken und
    /// beim Halt in der eingereihten Methode zeigen.</summary>
    property DebugAsyncOrigin: Boolean read FDebug.DebugAsyncOrigin write FDebug.DebugAsyncOrigin;
    /// <summary>debug.asyncOrigin.maxPerSite (#859): gemerkte Einreihungen je Aufrufstelle.</summary>
    property DebugAsyncOriginMaxPerSite: Integer read FDebug.DebugAsyncOriginMaxPerSite
      write FDebug.DebugAsyncOriginMaxPerSite;
    /// <summary>debug.parallelStacks.waitRoutines (#837): Warte-Routinen, durch ; getrennt; '' = Vorgabe.</summary>
    property DebugParallelStacksWaitRoutines: string read FDebug.DebugParallelStacksWaitRoutines
      write FDebug.DebugParallelStacksWaitRoutines;
    /// <summary>debug.parallelStacks.maxThreads (#837): ab so vielen Threads abschnittsweise lesen.</summary>
    property DebugParallelStacksMaxThreads: Integer read FDebug.DebugParallelStacksMaxThreads
      write FDebug.DebugParallelStacksMaxThreads;

    /// <summary>Exception-Verlauf beim Debuggen (#517, debug.exceptionHistory): Jeder Halt wegen einer Exception
    /// landet mit Klasse, Meldung, Ort, Thread und Anzahl im Fenster „Atlas: Exceptions“ (Befehl
    /// Atlas.DebugExceptions); Klassen lassen sich dort ignorieren, Atlas setzt dann still fort. Aus = kein Verlauf,
    /// kein Beobachter.</summary>
    property DebugExceptionHistory: Boolean read FDebug.DebugExceptionHistory write FDebug.DebugExceptionHistory;
    /// <summary>Nur eigener Code beim Debuggen (#578, debug.justMyCode): Nach einer Exception in Bibliothekscode
    /// springt Atlas zur ersten eigenen Zeile des Aufrufstapels und markiert sie; landet F7 in Code ohne Quelltext,
    /// setzt Atlas „Bis zur Rückkehr“ fort; der Exception-Verlauf nennt den ersten eigenen Rahmen als Ort und fasst
    /// Bibliotheksrahmen zusammen. Eigener Code: Projektordner der Gruppe und debug.ownCodeFolders. Aus = IDE wie
    /// bisher.</summary>
    property DebugJustMyCode: Boolean read FDebug.DebugJustMyCode write FDebug.DebugJustMyCode;
    /// <summary>Exception-Leiste beim Debuggen (#783, debug.exceptionBanner): Hält der Debugger wegen einer
    /// Exception, zeigt Atlas oben im Editor eine Leiste mit Klasse, Meldung, Thread, Anzahl an dieser Stelle und
    /// der ersten eigenen Zeile; in Delphi 12 und 13 schließt Atlas den Dialog der IDE dafür über „Anhalten“, sonst
    /// bleibt er und die Leiste kommt danach. Baut auf debug.exceptionHistory auf. Vorgabe aus, bis die
    /// Studie zu #783 positiv ist.</summary>
    property DebugExceptionBanner: Boolean read FDebug.DebugExceptionBanner write FDebug.DebugExceptionBanner;
    /// <summary>Knopf „Nur an dieser Stelle ignorieren“ der Exception-Leiste (#783,
    /// debug.exceptionBanner.ignoreAtLocation): merkt Klasse, Datei und Zeile je Projekt; trifft dieselbe
    /// Kombination erneut ein, setzt Atlas still fort und zählt nur im Verlauf. Aus = kein Knopf, gemerkte Orte
    /// wirken nicht.</summary>
    property DebugExceptionBannerIgnoreAtLocation: Boolean read FDebug.DebugExceptionBannerIgnoreAtLocation
      write FDebug.DebugExceptionBannerIgnoreAtLocation;
    /// <summary>Exception-Regeln mit Muster für die Meldung anwenden (#2549, debug.exceptionMessageRules).</summary>
    property DebugExceptionMessageRules: Boolean read FDebug.DebugExceptionMessageRules
      write FDebug.DebugExceptionMessageRules;
    /// <summary>Exception-Regeln nach Klasse und Ort anwenden (#838, debug.exceptionRules).</summary>
    property DebugExceptionRules: Boolean read FDebug.DebugExceptionRules write FDebug.DebugExceptionRules;
    /// <summary>Werte im Editor beim Debuggen (#508, debug.inlineValues): Steht der Prozess, zeigt Atlas am Ende der
    /// Zeilen der Routine mit dem Ausführungspunkt gedimmt die Werte der lokalen Variablen, Parameter und Felder von
    /// Self (Count = 3, Name = 'Meier'); seit dem letzten Halt geänderte Werte hervorgehoben. Aus = keine Anfrage,
    /// keine Auswertung, nichts gezeichnet.</summary>
    property DebugInlineValues: Boolean read FDebug.DebugInlineValues write FDebug.DebugInlineValues;
    /// <summary>Höchstens so viele Werte je Zeile (#508, debug.inlineValuesPerLine, 1 bis 20).</summary>
    property DebugInlineValuesPerLine: Integer read FDebug.DebugInlineValuesPerLine
      write FDebug.DebugInlineValuesPerLine;
    /// <summary>Speicherverlauf beim Debuggen (#858, debug.memoryTimeline): Fenster „Atlas: Speicher“ mit privatem
    /// Speicher, Arbeitssatz, Handles, GDI- und USER-Objekten des Programms, Marken bei Halt, Exception und per
    /// Knopf, Zuwachs im gewählten Bereich, CSV. Aus = nichts wird gemessen.</summary>
    property DebugMemoryTimeline: Boolean read FDebug.DebugMemoryTimeline write FDebug.DebugMemoryTimeline;
    /// <summary>Abstand der Messungen in Millisekunden (#858, debug.memoryTimeline.intervalMs).</summary>
    property DebugMemoryTimelineIntervalMs: Integer read FDebug.DebugMemoryTimelineIntervalMs
      write FDebug.DebugMemoryTimelineIntervalMs;
    /// <summary>Stichproben-Profiler (#2057, debug.profiler, experimentell): Befehle „Mit Profil ausführen“ und
    /// „Profil starten/beenden“, Fenster „Atlas: Profil“. Gemessen wird im Server. Aus = keine Befehle, kein
    /// Fenster.</summary>
    property DebugProfiler: Boolean read FDebug.DebugProfiler write FDebug.DebugProfiler;
    /// <summary>Abstand der Proben in Millisekunden (#2057, debug.profiler.intervalMs).</summary>
    property DebugProfilerIntervalMs: Integer read FDebug.DebugProfilerIntervalMs
      write FDebug.DebugProfilerIntervalMs;
    /// <summary>Objekte je Klasse zählen und vergleichen (#858, debug.memoryTimeline.objectCount, experimentell):
    /// Bereich „Objekte zählen“ im Fenster „Atlas: Speicher“. Aus = kein Bereich, nichts wird gelesen.</summary>
    property DebugMemoryTimelineObjectCount: Boolean read FDebug.DebugMemoryTimelineObjectCount
      write FDebug.DebugMemoryTimelineObjectCount;
    /// <summary>„Debug-Zustand festhalten“ (#582, debug.note): Befehl, der im angehaltenen Programm Ort, Aufrufstapel,
    /// lokale Variablen, überwachte Ausdrücke, letzte Exception und das Ende des Ereignisprotokolls als
    /// Markdown-Notiz in die Zwischenablage legt. Aus = kein Befehl.</summary>
    property DebugNote: Boolean read FDebug.DebugNote write FDebug.DebugNote;
    /// <summary>Notiz auch als Datei im Ordner „debug-notizen“ neben dem Projekt (#582, debug.note.saveFile).
    /// </summary>
    property DebugNoteSaveFile: Boolean read FDebug.DebugNoteSaveFile write FDebug.DebugNoteSaveFile;
    /// <summary>Vom Debugger geöffnete Dateien nach der Sitzung schließen (#842, debug.closeOpenedFiles): off = nichts,
    /// ask = Hinweis mit „Schließen“, „Offen lassen“, „Immer automatisch“, auto = selbst schließen mit „Wieder
    /// öffnen“.</summary>
    property DebugCloseOpenedFiles: string read FDebug.DebugCloseOpenedFiles write FDebug.DebugCloseOpenedFiles;
    /// <summary>Vom Debugger geöffnete Dateien teilen sich einen Reiter (#842, debug.previewTab): Beim Halt in einer
    /// weiteren schließt Atlas die vorige, wenn sie unberührt ist.</summary>
    property DebugPreviewTab: Boolean read FDebug.DebugPreviewTab write FDebug.DebugPreviewTab;
    /// <summary>Weitere Ordner mit eigenem Code (#578, debug.ownCodeFolders), durch „;“ getrennt; die Projektordner
    /// der Gruppe gelten immer.</summary>
    property DebugOwnCodeFolders: string read FDebug.DebugOwnCodeFolders write FDebug.DebugOwnCodeFolders;
    /// <summary>„Warum bin ich hier?“ (#1878, debug.whyHere): Beim Halt zeigt Atlas am Ende der Kopfzeilen der
    /// umgebenden if, while, repeat, for und case die Werte ihrer Bedingungen („True and (1200 > 1000) → True“,
    /// „I = 3 von 7“); Aufrufe nur auf Klick. Aus = keine Anfrage, keine Werte.</summary>
    property DebugWhyHere: Boolean read FDebug.DebugWhyHere write FDebug.DebugWhyHere;
    /// <summary>So viele umgebende Blöcke (#1878, debug.whyHere.depth, 1 bis 10).</summary>
    property DebugWhyHereDepth: Integer read FDebug.DebugWhyHereDepth write FDebug.DebugWhyHereDepth;
    /// <summary>Laufzeit zwischen Haltepunkten (#579, debug.showElapsed): Beim Halt steht am Ende der Zeile des
    /// Ausführungspunkts gedimmt die Zeit seit dem letzten Halt („+124 ms“, ohne angehaltene Zeit); Klick zeigt die
    /// letzten 20 Messungen. Aus = nichts gezeichnet.</summary>
    property DebugShowElapsed: Boolean read FDebug.DebugShowElapsed write FDebug.DebugShowElapsed;
    /// <summary>Rückgabewerte (#844, debug.returnValues, experimentell): Nach F8 über eine Zeile mit Aufrufen eigener
    /// Funktionen bzw. Umschalt+F8 in einer eigenen Funktion steht am Ende der Aufrufzeile gedimmt
    /// „→ Name = Wert“; Klick zeigt die letzten 20. Setzt dafür vorübergehende Haltepunkte auf die end-Zeilen.
    /// Aus = keine Haltepunkte, keine Anzeige.</summary>
    property DebugReturnValues: Boolean read FDebug.DebugReturnValues write FDebug.DebugReturnValues;
    /// <summary>Fenster „Variablen“ (#853, debug.variablesWindow): andockbares Fenster mit den Reitern Autos
    /// (Ausdrücke der aktuellen und der vorigen Anweisung, ohne Aufrufe), Lokal und Überwachung, Suche nach Name
    /// oder Wert. Aus = kein Fenster, kein Befehl, keine Anfrage.</summary>
    property DebugVariablesWindow: Boolean read FDebug.DebugVariablesWindow write FDebug.DebugVariablesWindow;
    /// <summary>Suchtiefe in Unterelementen (#853, debug.variablesWindow.searchDepth, 1 bis 10).</summary>
    property DebugVariablesSearchDepth: Integer read FDebug.DebugVariablesSearchDepth
      write FDebug.DebugVariablesSearchDepth;
    /// <summary>Höchstzahl der Auswertungen je Suche (#853, debug.variablesWindow.searchLimit, 10 bis 10000).
    /// </summary>
    property DebugVariablesSearchLimit: Integer read FDebug.DebugVariablesSearchLimit
      write FDebug.DebugVariablesSearchLimit;
    /// <summary>Überwachte Ausdrücke an Klasse oder Unit binden (#2550, debug.variablesWindow.scopedWatches): beim
    /// Halt nur die Ausdrücke der Klasse bzw. Unit des Halts und die überall geltenden. Aus = alle überall.</summary>
    property DebugVariablesScopedWatches: Boolean read FDebug.DebugVariablesScopedWatches
      write FDebug.DebugVariablesScopedWatches;
    /// <summary>Objekte beim Debuggen markieren (#839, debug.objectMarks): Etiketten an Werten, Fenster „Markierte
    /// Objekte“. Aus = kein Menüpunkt, keine Etiketten.</summary>
    property DebugObjectMarks: Boolean read FDebug.DebugObjectMarks write FDebug.DebugObjectMarks;
    /// <summary>Ausdrücke in allen Threads auswerten (#866, debug.parallelWatch): Fenster „Parallel auswerten“.
    /// Aus = kein Fenster, kein Menüpunkt.</summary>
    property DebugParallelWatch: Boolean read FDebug.DebugParallelWatch write FDebug.DebugParallelWatch;
    /// <summary>Bedingungen vorausschauen (#2169, debug.predictConditions): Beim Halt zeigt Atlas an den kommenden
    /// if, while und case derselben Routine das vorhergesagte Ergebnis („= False · FOnline“, „→ smManual“), wenn
    /// dazwischen nichts die Bedingung ändern kann; Aufrufe werden nie ausgewertet. Aus = keine Anfrage.</summary>
    property DebugPredictConditions: Boolean read FDebug.DebugPredictConditions write FDebug.DebugPredictConditions;
    /// <summary>Übersprungene Zweige blass zeichnen (#2169, debug.predictConditions.dimSkipped).</summary>
    property DebugPredictDimSkipped: Boolean read FDebug.DebugPredictDimSkipped write FDebug.DebugPredictDimSkipped;
    /// <summary>So viele Zeilen voraus (#2169, debug.predictConditions.lines, 1 bis 200).</summary>
    property DebugPredictLines: Integer read FDebug.DebugPredictLines write FDebug.DebugPredictLines;
    /// <summary>Bedingung beim Halt zerlegen (#3927, debug.conditionBreakdown): Hält der Debugger auf if, while,
    /// until, case oder Assert, zeigt ein Fenster unter der Zeile das Ergebnis jedes Teils. Aus = keine Anfrage.
    /// </summary>
    property DebugConditionBreakdown: Boolean read FDebug.DebugConditionBreakdown
      write FDebug.DebugConditionBreakdown;
    /// <summary>Werte ändern (#868, debug.editValues): „Ändern …“ und Umschalten im Debug-Hover, F2 auf einem Wert im
    /// Editor; Eingabe nach Typ geprüft, „Rückgängig“ bis zum nächsten Schritt. Aus = Werte nur lesbar.</summary>
    property DebugEditValues: Boolean read FDebug.DebugEditValues write FDebug.DebugEditValues;
    /// <summary>Debug-Hover aufklappen (#895, debug.hoverExpand): Objekte, Records und Arrays im Debug-Hover als
    /// Baum, Getter erst auf Klick. Aus = Wert wie bisher in einer Zeile.</summary>
    property DebugHoverExpand: Boolean read FDebug.DebugHoverExpand write FDebug.DebugHoverExpand;
    /// <summary>Geänderte Werte markieren (#895, debug.hoverChanges): seit dem vorigen Halt geänderte Werte im
    /// Debug-Hover hinterlegt, alter Wert gedimmt dahinter.</summary>
    property DebugHoverChanges: Boolean read FDebug.DebugHoverChanges write FDebug.DebugHoverChanges;
    /// <summary>Höchstzahl Kinder je Ebene vor „weitere …“ (#895, debug.hoverMaxChildren, 10 bis 1000).</summary>
    property DebugHoverMaxChildren: Integer read FDebug.DebugHoverMaxChildren write FDebug.DebugHoverMaxChildren;
    /// <summary>Ereignisprotokoll beim Debuggen (#580, debug.eventLog): Fenster „Atlas: Ereignisprotokoll“ (Befehl
    /// Atlas.DebugEventLog) mit Ausgaben, Modulen, Threads und Logpunkten der Sitzung, Filter nach Text, Ausdruck und
    /// Art, Farben und Sprung zum Quelltext. Aus = kein Fenster, kein Mitlesen.</summary>
    property DebugEventLog: Boolean read FDebug.DebugEventLog write FDebug.DebugEventLog;
    /// <summary>Farben im Ereignisprotokoll (#580, debug.eventLogColors): „Muster=Farbe“, durch „;“ getrennt; Farbe
    /// als #RRGGBB oder Name (rot, gelb, grün, blau, orange, grau). Erstes passendes Muster gewinnt.</summary>
    property DebugEventLogColors: string read FDebug.DebugEventLogColors write FDebug.DebugEventLogColors;
    /// <summary>Spalte „Stelle“ im Ereignisprotokoll (#4002, debug.eventLog.findOutputSite): Zu Ausgaben ohne eigenes
    /// Sprungziel sucht der Server den Aufruf, der den Text schreibt; Doppelklick springt. Aus = keine Spalte, keine
    /// Anfragen.</summary>
    property DebugEventLogFindOutputSite: Boolean read FDebug.DebugEventLogFindOutputSite
      write FDebug.DebugEventLogFindOutputSite;
    /// <summary>Eigene Ausgabe-Routinen (#4002, debug.eventLog.outputRoutines), durch „;“ getrennt, z. B.
    /// „TLogger.Warn; Log“; OutputDebugString gilt immer.</summary>
    property DebugEventLogOutputRoutines: string read FDebug.DebugEventLogOutputRoutines
      write FDebug.DebugEventLogOutputRoutines;
    /// <summary>Logpunkte (#583, debug.logpoints): Befehl „Logpunkt setzen“ (Umschalt+F5, Kontextmenü am Rand) legt
    /// einen Haltepunkt ohne Anhalten an, der einen Text mit Werten ins Ereignisprotokoll schreibt; Raute in der
    /// Rinne; Befehle für alle Logpunkte. Aus = keine Befehle, keine Raute.</summary>
    property DebugLogpoints: Boolean read FDebug.DebugLogpoints write FDebug.DebugLogpoints;
    /// <summary>Präfix vor jeder Logpunkt-Ausgabe (#583, debug.logpointPrefix).</summary>
    property DebugLogpointPrefix: string read FDebug.DebugLogpointPrefix write FDebug.DebugLogpointPrefix;
    /// <summary>Logpunkt-Verlauf (#2552, debug.logpoints.recordValues): Im Dialog des Logpunkts „Zahl aufzeichnen“;
    /// die Werte stehen als Linie im Fenster „Logpunkt-Verlauf“. Aus = kein Ankreuzfeld, keine Aufzeichnung.</summary>
    property DebugLogpointsRecordValues: Boolean read FDebug.DebugLogpointsRecordValues
      write FDebug.DebugLogpointsRecordValues;
    /// <summary>Höchstzahl Treffer je Reihe (#2552, debug.logpoints.recordLimit); die ältesten fallen heraus.</summary>
    property DebugLogpointsRecordLimit: Integer read FDebug.DebugLogpointsRecordLimit
      write FDebug.DebugLogpointsRecordLimit;
    /// <summary>Fenster „Kein Quelltext“ (#869, debug.noSourcePage): Hält der Debugger in Code ohne Quelltext, nennt
    /// ein kleines Fenster Routine, Modul, Adresse, Grund und Auswege. Aus = nur das CPU-Fenster der IDE.</summary>
    property DebugNoSourcePage: Boolean read FDebug.DebugNoSourcePage write FDebug.DebugNoSourcePage;
    /// <summary>Units ohne Fenster „Kein Quelltext“ (#869, debug.noSourcePage.ignoredUnits), durch „;“ getrennt.
    /// </summary>
    property DebugNoSourceIgnoredUnits: string read FDebug.DebugNoSourceIgnoredUnits
      write FDebug.DebugNoSourceIgnoredUnits;
    /// <summary>Neu starten (#872, debug.restart): Befehl „Neu starten“ (Strg+Umschalt+F2) beendet das Programm, baut
    /// nur nach Änderungen, startet und kehrt an die Stelle im Editor zurück. Aus = kein Befehl, keine Taste.</summary>
    property DebugRestart: Boolean read FDebug.DebugRestart write FDebug.DebugRestart;
    /// <summary>Beim Neustart Haltepunkte wieder einschalten, die in der Sitzung abgeschaltet wurden (#872,
    /// debug.restart.reenableBreakpoints).</summary>
    property DebugRestartReenableBreakpoints: Boolean read FDebug.DebugRestartReenableBreakpoints
      write FDebug.DebugRestartReenableBreakpoints;
    /// <summary>Erneut anhängen (#2171, debug.reattach): Atlas merkt den Pfad angehängter Prozesse je
    /// Projektgruppe; Befehle „Erneut an … anhängen“ und „Anhängen, sobald gestartet …“ im Menü Start. Aus = keine
    /// Einträge, kein Merken, kein Warten.</summary>
    property DebugReattach: Boolean read FDebug.DebugReattach write FDebug.DebugReattach;
    /// <summary>Tastenkürzel „Erneut anhängen“ (#2171, debug.reattach.key; 0 = keins).</summary>
    property DebugReattachKey: Integer read FDebug.DebugReattachKey write FDebug.DebugReattachKey;
    /// <summary>Abstand der Abfragen der Prozessliste beim Warten in ms (#2171, debug.reattach.waitIntervalMs).
    /// </summary>
    property DebugReattachWaitIntervalMs: Integer read FDebug.DebugReattachWaitIntervalMs
      write FDebug.DebugReattachWaitIntervalMs;
    /// <summary>Startverbünde (#867, debug.launchGroups): Verbünde aus der Projektdatei .atlas ("launchGroups"),
    /// Fenster „Startverbünde“; F9 startet den aktiven Verbund, Strg+F2 beendet alle seine Programme. Aus = F9
    /// startet nur das aktive Projekt.</summary>
    property DebugLaunchGroups: Boolean read FDebug.DebugLaunchGroups write FDebug.DebugLaunchGroups;
    /// <summary>Ausgabe von Konsolenprogrammen andocken (#581, debug.captureConsole): Atlas startet
    /// Konsolenprogramme selbst mit Pipes, hängt den Debugger an und zeigt die Ausgabe im Fenster
    /// „Konsolenausgabe“ mit Eingabefeld. Aus = die IDE startet sie in einem eigenen Konsolenfenster.</summary>
    property DebugCaptureConsole: Boolean read FDebug.DebugCaptureConsole write FDebug.DebugCaptureConsole;
    /// <summary>Angeheftete Werte (#526, debug.pinnedValues): „Anheften“ im Debug-Hover; angeheftete Ausdrücke
    /// stehen beim Halt am Ende ihrer Zeile. Aus = keine Aktion im Hover, keine Felder im Editor.</summary>
    property DebugPinnedValues: Boolean read FDebug.DebugPinnedValues write FDebug.DebugPinnedValues;
    /// <summary>Startprofile (#575, startProfiles.enabled): Befehl „Startprofil: …“ (Atlas.StartProfile) mit Tipp,
    /// Feld in der Statusleiste und Setzen der Startoptionen des Projekts; aus = Befehl, Tipp und Feld
    /// verschwinden, die Startoptionen der IDE bleiben, wie sie sind.</summary>
    property StartProfiles: Boolean read FDebug.StartProfiles write FDebug.StartProfiles;
    /// <summary>Aktives Startprofil als Feld in der Statusleiste des Editors (#575, startProfiles.statusField);
    /// Klick öffnet die Auswahl.</summary>
    property StartProfilesStatusField: Boolean read FDebug.StartProfilesStatusField
      write FDebug.StartProfilesStatusField;
    /// <summary>Befehl „TODOs des Projekts“ (#68, Atlas.TodoList); aus = der Befehl verschwindet.</summary>
    property TodoList: Boolean read FEditorInsight.TodoList write FEditorInsight.TodoList;
    /// <summary>Befehl „Baseline des Projekts aktualisieren“ (#97, Atlas.UpdateBaseline) in der Befehlspalette;
    /// aus = der Befehl und sein Tipp verschwinden. Die Baseline selbst wirkt weiter.</summary>
    property BaselineUpdate: Boolean read FEditorInsight.BaselineUpdate write FEditorInsight.BaselineUpdate;
    /// <summary>Befehl „Metrikbericht des Projekts“ (#66, Atlas.MetricsReport) in der Befehlspalette; aus = der
    /// Befehl verschwindet. Die Zusammenfassung nach dem Build hängt an der Willkommensseite.</summary>
    property MetricsReport: Boolean read FEditorInsight.MetricsReport write FEditorInsight.MetricsReport;
    /// <summary>Befehle „Eigenschaftsregeln anwenden“ (#309) für Formular, Projekt und Projektgruppe in der
    /// Befehlspalette; aus = die Befehle verschwinden. Regel dfm-property und Schnellkorrektur bleiben.</summary>
    property DfmPropertyRules: Boolean read FEditorInsight.DfmPropertyRules write FEditorInsight.DfmPropertyRules;
    /// <summary>Marke „Wer gibt das frei?“ am Zeilenende jeder Erzeugung T.Create(…) (#1877,
    /// editor.ownershipHints); Vorgabe aus, aus = keine Anfrage an den Server.</summary>
    property OwnershipHints: Boolean read FEditorInsight.OwnershipHints write FEditorInsight.OwnershipHints;
    /// <summary>Nur gelbe und rote Marken „Wer gibt das frei?“ (#1877, editor.ownershipHints.onlyProblems).</summary>
    property OwnershipHintsOnlyProblems: Boolean read FEditorInsight.OwnershipHintsOnlyProblems
      write FEditorInsight.OwnershipHintsOnlyProblems;
    /// <summary>Projektdatei .atlas lesen (#486): Einstellungen für alle im Team aus dem Repository, Vorrang vor
    /// den persönlichen; dazu der Befehl „Projektdatei .atlas öffnen“ (Atlas.TeamFile) mit Tipp. Aus = nur die
    /// persönlichen Einstellungen gelten, Befehl und Tipp verschwinden.</summary>
    property TeamFile: Boolean read FGeneralServer.TeamFile write FGeneralServer.TeamFile;
    /// <summary>Die Editor-Kürzel auch belegen, wenn die IDE oder eine andere Erweiterung sie nutzt.</summary>
    property EditorKeysPriority: Boolean read FKeyPriorities.EditorKeysPriority write FKeyPriorities.EditorKeysPriority;
    /// <summary>Schnellbefehle mit „/“ nach Enter und „///“-Gerüste beim Server auslösen (#399).</summary>
    property SlashCommands: Boolean read FCodeActions.SlashCommands write FCodeActions.SlashCommands;
    /// <summary>Erzeugen-Menü (#719, keys.generateMenu): Alt+Einfg, Kontextmenü und Befehlspalette; aus = die Funktion
    /// ruht und das Kürzel bleibt frei.</summary>
    property GenerateMenu: Boolean read FCodeActions.GenerateMenu write FCodeActions.GenerateMenu;
    /// <summary>Untermenü „Atlas“ im Kontextmenü der Projektverwaltung (#1817, commands.projectContextMenu).</summary>
    property ProjectContextMenu: Boolean read FCodeActions.ProjectContextMenu write FCodeActions.ProjectContextMenu;
    /// <summary>Kategorie „Atlas“ in Datei › Neu › Weitere (#1821, generate.galleryWizards).</summary>
    property GalleryWizards: Boolean read FCodeActions.GalleryWizards write FCodeActions.GalleryWizards;
    /// <summary>Kontextmenü Atlas im Editor: nur Einträge, die zur Lage passen
    /// (commands.editorContextMenu.contextual).</summary>
    property EditorContextMenuContextual: Boolean read FCodeActions.EditorContextMenuContextual
      write FCodeActions.EditorContextMenuContextual;
    /// <summary>Gezeigte Untermenüs im Kontextmenü Atlas des Editors (commands.editorContextMenu.groups),
    /// kommagetrennt: navigation, edit, analysis, findings, debug, tests, notes.</summary>
    property EditorContextMenuGroups: string read FCodeActions.EditorContextMenuGroups
      write FCodeActions.EditorContextMenuGroups;
    /// <summary>Hauptmenü Atlas: Einträge mit Bedingung nur, wenn sie passen, etwa Debuggen und Haltepunkte nur mit
    /// offenem Projekt (commands.atlasMenu.contextual).</summary>
    property AtlasMenuContextual: Boolean read FCodeActions.AtlasMenuContextual
      write FCodeActions.AtlasMenuContextual;
    /// <summary>Untermenü Atlas unter Ansicht mit den andockbaren Atlas-Fenstern (commands.viewMenu.windows).
    /// </summary>
    property AtlasViewMenu: Boolean read FCodeActions.AtlasViewMenu write FCodeActions.AtlasViewMenu;
    /// <summary>Tastenkürzel des Erzeugen-Menüs (#719, keys.generateMenu.key; TShortCut, 0 = keins; Vorgabe Alt+Einfg).
    /// </summary>
    property GenerateMenuKey: Integer read FEditingKeys.GenerateMenuKey write FEditingKeys.GenerateMenuKey;
    /// <summary>Gruppen in ihrer Reihenfolge (#719, keys.generateMenu.groups): generate, surround, templates,
    /// kommagetrennt; fehlt eine, fehlt sie im Menü.</summary>
    property GenerateMenuGroups: string read FCodeActions.GenerateMenuGroups write FCodeActions.GenerateMenuGroups;
    /// <summary>Ausgeblendete Einträge (#719, keys.generateMenu.hidden): Kennungen wie slash:json oder Namen wie /json,
    /// tryf; kommagetrennt.</summary>
    property GenerateMenuHidden: string read FCodeActions.GenerateMenuHidden write FCodeActions.GenerateMenuHidden;
    /// <summary>Zuletzt gewählte Einträge oben (#719, keys.generateMenu.recentFirst).</summary>
    property GenerateMenuRecentFirst: Boolean read FCodeActions.GenerateMenuRecentFirst
      write FCodeActions.GenerateMenuRecentFirst;
    /// <summary>Befehlsnamen (/name) rechts in der Zeile (#719, keys.generateMenu.showCommandNames).</summary>
    property GenerateMenuShowCommandNames: Boolean read FCodeActions.GenerateMenuShowCommandNames
      write FCodeActions.GenerateMenuShowCommandNames;
    /// <summary>Code-Vorlagen in der Vervollständigung (#51, completion.snippets).</summary>
    property Snippets: Boolean read FSnippets.Snippets write FSnippets.Snippets;
    /// <summary>Live Templates der IDE als Code-Vorlagen einlesen (#51, completion.importIdeTemplates).</summary>
    property ImportIdeTemplates: Boolean read FSnippets.ImportIdeTemplates write FSnippets.ImportIdeTemplates;
    /// <summary>Umfang des Symbolindex für alle Projekte (#652, index.* in settings.json).</summary>
    property IndexProjectGroup: Boolean read FGeneralServer.IndexProjectGroup write FGeneralServer.IndexProjectGroup;
    /// <summary>Umfang des Symbolindex für alle Projekte (#652, index.* in settings.json).</summary>
    property IndexSearchPaths: Boolean read FGeneralServer.IndexSearchPaths write FGeneralServer.IndexSearchPaths;
    /// <summary>Umfang des Symbolindex für alle Projekte (#652, index.* in settings.json).</summary>
    property IndexLibraryPaths: Boolean read FGeneralServer.IndexLibraryPaths write FGeneralServer.IndexLibraryPaths;
    /// <summary>Verwendungen der Bezeichner mit indizieren (#492, index.usages).</summary>
    property IndexUsages: Boolean read FGeneralServer.IndexUsages write FGeneralServer.IndexUsages;
    /// <summary>Speichergrenze des Symbolindex in MB (#492, memoryBudgetMb); darüber lagert der Server
    /// zuerst die Verwendungen aus. 0 = unbegrenzt.</summary>
    property MemoryBudgetMb: Integer read FGeneralServer.MemoryBudgetMb write FGeneralServer.MemoryBudgetMb;
    /// <summary>Arbeitsthreads für Prüfläufe über mehrere Dateien (#2952, checkThreads): --check und die
    /// Projektprüfung in der IDE. 1 = ein Thread wie bisher, 0 = automatisch (Kerne minus 1).</summary>
    property CheckThreads: Integer read FGeneralServer.CheckThreads write FGeneralServer.CheckThreads;
    /// <summary>Port der Statusseite aller Atlas-Server an 127.0.0.1 (#1902, server.statusPort in settings.json);
    /// 0 (Vorgabe) = aus.</summary>
    property ServerStatusPort: Integer read FGeneralServer.ServerStatusPort write FGeneralServer.ServerStatusPort;
    /// <summary>XMLDoc in Tooltip und Detailpanel beim Öffnen (#770, hints.xmlDocExpand in settings.json):
    /// collapsed, last (wie zuletzt), expanded. Ersetzt XmlDocFull (1 = expanded, 0 = collapsed).</summary>
    property XmlDocExpand: string read FEditorInsight.XmlDocExpand write FEditorInsight.XmlDocExpand;
    /// <summary>Höchstens so viele Zeilen Doku ohne Scrollen, 0 = bis zur Bildschirmhöhe (#654).</summary>
    property XmlDocMaxLines: Integer read FEditorInsight.XmlDocMaxLines write FEditorInsight.XmlDocMaxLines;
    /// <summary>Atlas-Feld in der Statusleiste (#591, statusField.enabled).</summary>
    property StatusField: Boolean read FGeneral.StatusField write FGeneral.StatusField;
    /// <summary>Kennungen der Zeilen, die im Fenster des Felds nicht erscheinen, durch Komma getrennt
    /// (#591, statusField.hidden).</summary>
    property StatusFieldHidden: string read FGeneral.StatusFieldHidden write FGeneral.StatusFieldHidden;
    /// <summary>Kurztext neben „Atlas“ (#591, statusField.showSummary).</summary>
    property StatusFieldSummary: Boolean read FGeneral.StatusFieldSummary write FGeneral.StatusFieldSummary;
    /// <summary>Womit das Feld die Schnellschalter öffnet: 'both' (Rechts- und Doppelklick, Vorgabe),
    /// 'rightClick' oder 'doubleClick' (statusField.openToggles).</summary>
    property StatusFieldToggles: string read FGeneral.StatusFieldToggles write FGeneral.StatusFieldToggles;
    /// <summary>Wo der Fortschritt beim Aufbau des Symbol-Index steht: 'statusField' (Vorgabe; mit
    /// abgeschaltetem Statusfeld im Menütitel), 'menu' (Titel des Menüs Atlas) oder 'off'
    /// (statusField.indexProgress).</summary>
    property IndexProgressPlace: string read FGeneral.IndexProgressPlace write FGeneral.IndexProgressPlace;
    /// <summary>Tastenkürzel für das Fenster der Schnellschalter (#604, TShortCut, 0 = keins) und Vorrang wie
    /// bei den anderen Atlas-Tasten (#494).</summary>
    property QuickToggleKey: Integer read FEditingKeys.QuickToggleKey write FEditingKeys.QuickToggleKey;
    /// <summary>Die Editor-Kürzel auch belegen, wenn die IDE oder eine andere Erweiterung sie nutzt.</summary>
    property QuickToggleKeyPriority: Boolean read FKeyPriorities.QuickToggleKeyPriority
      write FKeyPriorities.QuickToggleKeyPriority;
    /// <summary>Diagnosemodus (#479, diagnosticMode.enabled): Diagnosefenster mit Zeitmessung je Abfrage der
    /// Vervollständigung; Vorgabe aus. Aus heißt: keine Messung, kein Fenster, keine Statuszeile.</summary>
    property DiagnosticMode: Boolean read FGeneralServer.DiagnosticMode write FGeneralServer.DiagnosticMode;
    /// <summary>Zeiten des Plugins im Diagnosefenster (diagnosticMode.pluginTimings): Hauptthread je
    /// Funktion, Server-Anfragen, Quellen im Hintergrund, Hänger; Vorgabe an, wirkt nur im Diagnosemodus.</summary>
    property DiagnosticPluginTimings: Boolean read FGeneralServer.DiagnosticPluginTimings
      write FGeneralServer.DiagnosticPluginTimings;
    /// <summary>Ab so vielen ms eigener Zeit gilt ein Aufruf als langsam (diagnosticMode.slowThresholdMs,
    /// 1 bis 1000); Vorgabe 16, ein Bild bei 60 Hz.</summary>
    property DiagnosticSlowMs: Integer read FGeneralServer.DiagnosticSlowMs write FGeneralServer.DiagnosticSlowMs;
    /// <summary>Tastenkürzel, das den Diagnosemodus umschaltet (#479, TShortCut, 0 = keins); Vorgabe
    /// Strg+Alt+Umschalt+D, weil Strg+Alt+Umschalt+A den Schnellschaltern (#604) gehört. Vorrang wie bei den
    /// anderen Atlas-Tasten (#494).</summary>
    property DiagnosticModeKey: Integer read FEditingKeys.DiagnosticModeKey write FEditingKeys.DiagnosticModeKey;
    /// <summary>Die Editor-Kürzel auch belegen, wenn die IDE oder eine andere Erweiterung sie nutzt.</summary>
    property DiagnosticModeKeyPriority: Boolean read FKeyPriorities.DiagnosticModeKeyPriority
      write FKeyPriorities.DiagnosticModeKeyPriority;
    /// <summary>Menüeintrag „Prozesse am Projekt…“ (#62, diagnostics.processes): Index-Cache, Sperre und
    /// angemeldete LSP- und MCP-Prozesse; Vorgabe an.</summary>
    property DiagnosticsProcesses: Boolean read FGeneralServer.DiagnosticsProcesses
      write FGeneralServer.DiagnosticsProcesses;
    /// <summary>Knopf „Auswerten“ für die Hänger des Diagnosepakets (#3636, diagnostics.hangAnalysis): im Dialog
    /// „Problem melden“ und im Fenster „Atlas-Diagnose“; Vorgabe an.</summary>
    property DiagnosticsHangAnalysis: Boolean read FGeneralServer.DiagnosticsHangAnalysis
      write FGeneralServer.DiagnosticsHangAnalysis;
    /// <summary>Ladezeit je Package beim Start der IDE messen (#516, diagnostics.packageLoadTimes); die Ansicht
    /// „Ladezeit der Packages…“ bleibt auf Abruf; Vorgabe an.</summary>
    property DiagnosticsPackageLoadTimes: Boolean read FGeneralServer.DiagnosticsPackageLoadTimes
      write FGeneralServer.DiagnosticsPackageLoadTimes;
    /// <summary>Hauptthread-Zeit je Modul messen (#3925, diagnostics.mainThreadByModule): Reiter im Fenster
    /// „Atlas-Diagnose“ und Abschnitt im Diagnosepaket; Vorgabe an.</summary>
    property DiagnosticsMainThreadByModule: Boolean read FGeneralServer.DiagnosticsMainThreadByModule
      write FGeneralServer.DiagnosticsMainThreadByModule;
    /// <summary>Stabilitätsbuch führen (#4016, diagnostics.stabilityLog): Abstürze, Hänger, Abschaltungen,
    /// Server-Abstürze und interne Compilerfehler über Wochen; Vorgabe an.</summary>
    property DiagnosticsStabilityLog: Boolean read FGeneralServer.DiagnosticsStabilityLog
      write FGeneralServer.DiagnosticsStabilityLog;
    /// <summary>Aufbewahrung des Stabilitätsbuchs in Tagen (#4016, diagnostics.stabilityDays, 1 bis 365); Vorgabe 90.
    /// </summary>
    property DiagnosticsStabilityDays: Integer read FGeneralServer.DiagnosticsStabilityDays
      write FGeneralServer.DiagnosticsStabilityDays;
    /// <summary>Hänger-Sicherung je Funktion (#4009, diagnostics.hangGuard): wiederholte Hänger bremsen den Takt
    /// der Funktion erst und schalten sie danach ab; Vorgabe an.</summary>
    property DiagnosticsHangGuard: Boolean read FGeneralServer.DiagnosticsHangGuard
      write FGeneralServer.DiagnosticsHangGuard;
    /// <summary>Ab so vielen Millisekunden zählt ein Hänger für die Hänger-Sicherung (#4009,
    /// diagnostics.hangGuardThresholdMs, 100 bis 10000); Vorgabe 1000.</summary>
    property DiagnosticsHangGuardThresholdMs: Integer read FGeneralServer.DiagnosticsHangGuardThresholdMs
      write FGeneralServer.DiagnosticsHangGuardThresholdMs;
    /// <summary>Hinweis ab diesem Anteil der Grenze für GDI- und USER-Handles in Prozent (#4010,
    /// diagnostics.handleWarnPercent, 0 bis 100, 0 = kein Hinweis); Vorgabe 80.</summary>
    property DiagnosticsHandleWarnPercent: Integer read FGeneralServer.DiagnosticsHandleWarnPercent
      write FGeneralServer.DiagnosticsHandleWarnPercent;
    /// <summary>Fenster „Atlas-Server“ (#1356, server.statusWindow): Speicher, langsamste Units, Regeln und
    /// Anfragen, Diagnosepaket; Befehl Atlas.ServerStatus und Klick in Statusfenster und Statusleiste; Vorgabe an.
    /// </summary>
    property ServerStatusWindow: Boolean read FGeneralServer.ServerStatusWindow write FGeneralServer.ServerStatusWindow;
    /// <summary>Architekturübersicht (#1118, architecture.enabled in settings.json): Fenster „Atlas-Architektur“,
    /// Bericht und get_architecture; Vorgabe an.</summary>
    property ArchitectureEnabled: Boolean read FGeneralServer.ArchitectureEnabled
      write FGeneralServer.ArchitectureEnabled;
    /// <summary>Code-Abfragen (#1351, query.enabled in settings.json): Fenster „Atlas-Abfrage“, Befehl und
    /// query_code; Vorgabe an.</summary>
    property QueryEnabled: Boolean read FGeneralServer.QueryEnabled write FGeneralServer.QueryEnabled;
    /// <summary>Umfang der Übersicht (architecture.scope): 'project' oder 'projectGroup' (Vorgabe).</summary>
    property ArchitectureScope: string read FGeneralServer.ArchitectureScope write FGeneralServer.ArchitectureScope;
    /// <summary>Bibliotheks-Units (RTL, VCL, Fremdbibliotheken) mitzählen (architecture.includeLibraryUnits).
    /// </summary>
    property ArchitectureIncludeLibraryUnits: Boolean read FGeneralServer.ArchitectureIncludeLibraryUnits
      write FGeneralServer.ArchitectureIncludeLibraryUnits;
    /// <summary>So viele zentrale Units (architecture.centralUnits, 5–100, Vorgabe 15).</summary>
    property ArchitectureCentralUnits: Integer read FGeneralServer.ArchitectureCentralUnits
      write FGeneralServer.ArchitectureCentralUnits;
    /// <summary>Zustand: Das Fenster „Atlas-Architektur“ wurde einmal rechts neben die Projektverwaltung
    /// gelegt (ui.architectureWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    property ArchitectureWindowPlaced: Boolean read FGeneral.ArchitectureWindowPlaced
      write FGeneral.ArchitectureWindowPlaced;
    /// <summary>Zustand: Das Fenster „Unit-Beziehungen“ (#593) wurde einmal rechts neben die Projektverwaltung
    /// gelegt (ui.unitRelationsWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    property UnitRelationsWindowPlaced: Boolean read FGeneral.UnitRelationsWindowPlaced
      write FGeneral.UnitRelationsWindowPlaced;
    /// <summary>Hotspots (#1354, hotspots.enabled in settings.json): Fenster „Atlas-Hotspots“, Bericht
    /// (--hotspots) und get_hotspots; Vorgabe an.</summary>
    property HotspotsEnabled: Boolean read FGeneralServer.HotspotsEnabled write FGeneralServer.HotspotsEnabled;
    /// <summary>Ausgewerteter Zeitraum in Monaten (hotspots.months, 1–60, Vorgabe 12).</summary>
    property HotspotsMonths: Integer read FGeneralServer.HotspotsMonths write FGeneralServer.HotspotsMonths;
    /// <summary>Mindestzahl gemeinsamer Commits der Änderungskopplung (hotspots.coupling.minCommits, 2–1000,
    /// Vorgabe 5).</summary>
    property HotspotsCouplingMinCommits: Integer read FGeneralServer.HotspotsCouplingMinCommits
      write FGeneralServer.HotspotsCouplingMinCommits;
    /// <summary>Zustand: Das Fenster „Atlas-Hotspots“ wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.hotspotsWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    property HotspotsWindowPlaced: Boolean read FGeneral.HotspotsWindowPlaced write FGeneral.HotspotsWindowPlaced;
    /// <summary>Zustand: Das Fenster „Atlas-Branches“ (#2586) wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.branchesWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    property BranchesWindowPlaced: Boolean read FGeneral.BranchesWindowPlaced write FGeneral.BranchesWindowPlaced;
    /// <summary>Befehl „Weg zwischen Symbolen…“ mit Menü- und Kontextmenüeintrag (#1117, navigation.symbolPath in
    /// settings.json); Vorgabe an.</summary>
    property SymbolPath: Boolean read FEditorNavigation.SymbolPath write FEditorNavigation.SymbolPath;
    /// <summary>Hauptschalter der experimentellen Funktionen (#834, experimental.enabled, liegt in settings.json):
    /// aus = keine Einstellung mit x-experimental wirkt, auch wenn sie an ist; Vorgabe aus.</summary>
    property ExperimentalEnabled: Boolean read FGeneralServer.ExperimentalEnabled
      write FGeneralServer.ExperimentalEnabled;
    /// <summary>Prüfliste „Atlas-Einrichtung“ beim IDE-Start zeigen, solange nicht alles grün ist (#625,
    /// ui.setupChecklist); aus: nur auf Abruf (Menü Atlas, Befehlspalette, Statusfeld).</summary>
    property SetupChecklist: Boolean read FGeneral.SetupChecklist write FGeneral.SetupChecklist;
    /// <summary>Die Prüfliste war schon einmal offen (#625); vorher öffnet sie beim Start in jedem Fall. Kein
    /// Schlüssel in atlas.json, nur Zustand des Plugins.</summary>
    property SetupChecklistSeen: Boolean read FGeneral.SetupChecklistSeen write FGeneral.SetupChecklistSeen;
    /// <summary>Aktivitätsleisten links und rechts am IDE-Hauptfenster (#3055, ui.activityBar.enabled); Vorgabe aus.
    /// </summary>
    property ActivityBar: Boolean read FGeneral.ActivityBar write FGeneral.ActivityBar;
    /// <summary>Klickverhalten der Aktivitätsleisten: toggle (Vorgabe) oder switch (ui.activityBar.mode).</summary>
    property ActivityBarMode: string read FGeneral.ActivityBarMode write FGeneral.ActivityBarMode;
    /// <summary>Lage der Einträge (ui.activityBar.items), Form in TAtlasActivityLayout; '' = Vorgabe.</summary>
    property ActivityBarItems: string read FGeneral.ActivityBarItems write FGeneral.ActivityBarItems;
    /// <summary>Zähler an den Symbolen der Aktivitätsleisten (ui.activityBar.badges).</summary>
    property ActivityBarBadges: Boolean read FGeneral.ActivityBarBadges write FGeneral.ActivityBarBadges;
    /// <summary>Ausgeblendete Elemente der Leisten der Andockfenster (ui.windowBars.hiddenControls), Form in
    /// TAtlasWindowBars; '' = alles sichtbar.</summary>
    property WindowBarsHidden: string read FGeneral.WindowBarsHidden write FGeneral.WindowBarsHidden;
    /// <summary>Tastenkürzel-Übersicht (#520): Menüeintrag *Atlas › Tastenkürzel-Übersicht…* und Befehl der
    /// Palette; aus: beide ausgeblendet.</summary>
    property KeyOverview: Boolean read FNavigationKeys.KeyOverview write FNavigationKeys.KeyOverview;
    /// <summary>Beim Start die Tasten von Atlas gegen alle Belegungen prüfen und jeden Konflikt einmal in der
    /// Meldungsansicht melden (#520).</summary>
    property KeyStartupCheck: Boolean read FEditingKeys.KeyStartupCheck write FEditingKeys.KeyStartupCheck;
    /// <summary>Tastenkürzel-Tipps (#600, shortcutTips.enabled): nach einem Aufruf per Maus kurz das Kürzel
    /// zeigen; aus: Atlas beobachtet keine Aufrufe und zählt nichts.</summary>
    property ShortcutTips: Boolean read FGeneral.ShortcutTips write FGeneral.ShortcutTips;
    /// <summary>atlas (nur Befehle von Atlas) oder all (auch die der IDE und anderer Erweiterungen,
    /// shortcutTips.scope).</summary>
    property ShortcutTipsScope: string read FGeneral.ShortcutTipsScope write FGeneral.ShortcutTipsScope;
    /// <summary>Abgesicherter Start (#722): nach einem Absturz fragen (safeMode.askAfterCrash).</summary>
    property SafeAskAfterCrash: Boolean read FGeneralServer.SafeAskAfterCrash write FGeneralServer.SafeAskAfterCrash;
    /// <summary>Nach zwei Abstürzen kurz hintereinander ohne Rückfrage abgesichert
    /// (safeMode.autoAfterRepeatedCrash).</summary>
    property SafeAutoAfterRepeatedCrash: Boolean read FGeneralServer.SafeAutoAfterRepeatedCrash
      write FGeneralServer.SafeAutoAfterRepeatedCrash;
    /// <summary>Taste beim Laden für den abgesicherten Start: shift, ctrl, none (safeMode.startupKey).</summary>
    property SafeStartupKey: string read FGeneralServer.SafeStartupKey write FGeneralServer.SafeStartupKey;
    /// <summary>Langsamer Start ab dieser Zeit bis zur freien Nachrichtenschleife: Atlas nennt seine Startanteile
    /// im Meldungsfenster; kein Absturz, abgesichert startet Atlas deshalb nicht
    /// (safeMode.startupTimeoutMs).</summary>
    property SafeStartupTimeoutMs: Integer read FGeneralServer.SafeStartupTimeoutMs
      write FGeneralServer.SafeStartupTimeoutMs;
    /// <summary>Gemerkte Einstellungsstände zum Zurücksetzen (safeMode.keepSettingsHistory).</summary>
    property SafeKeepSettingsHistory: Integer read FGeneralServer.SafeKeepSettingsHistory
      write FGeneralServer.SafeKeepSettingsHistory;
    /// <summary>Dateiübergreifendes Zurücknehmen von Atlas-Änderungen (#721, undo.multiFile).</summary>
    property UndoMultiFile: Boolean read FEditorInsight.UndoMultiFile write FEditorInsight.UndoMultiFile;
    /// <summary>Anzahl gemerkter Änderungssätze (undo.multiFile.depth).</summary>
    property UndoMultiFileDepth: Integer read FEditorInsight.UndoMultiFileDepth write FEditorInsight.UndoMultiFileDepth;
    /// <summary>Protokoll über einen IDE-Neustart hinweg sichern (undo.multiFile.persist).</summary>
    property UndoMultiFilePersist: Boolean read FEditorInsight.UndoMultiFilePersist
      write FEditorInsight.UndoMultiFilePersist;
    /// <summary>Größte Größe des gesicherten Protokolls in MB (undo.multiFile.maxSizeMb).</summary>
    property UndoMultiFileMaxSizeMb: Integer read FEditorInsight.UndoMultiFileMaxSizeMb
      write FEditorInsight.UndoMultiFileMaxSizeMb;
    /// <summary>partial oder abort (undo.multiFile.onConflict).</summary>
    property UndoMultiFileOnConflict: string read FEditorInsight.UndoMultiFileOnConflict
      write FEditorInsight.UndoMultiFileOnConflict;
    /// <summary>recycleBin, delete oder keep (undo.multiFile.newFiles).</summary>
    property UndoMultiFileNewFiles: string read FEditorInsight.UndoMultiFileNewFiles
      write FEditorInsight.UndoMultiFileNewFiles;
    /// <summary>Tastenkürzel „Letzte Atlas-Änderung zurücknehmen“ und „… wiederherstellen“ (#721, wie die
    /// Editor-Kürzel aus #399 änderbar, TShortCut, 0 = keins).</summary>
    property UndoKey: Integer read FEditingKeys.UndoKey write FEditingKeys.UndoKey;
    /// <summary>Tastenkürzel „Letzte Atlas-Änderung zurücknehmen“ und „… wiederherstellen“ (#721, wie die
    /// Editor-Kürzel aus #399 änderbar, TShortCut, 0 = keins).</summary>
    property RedoKey: Integer read FEditingKeys.RedoKey write FEditingKeys.RedoKey;
    /// <summary>Einmal täglich nach einer neuen Version sehen (#495, updates.check); Vorgabe aus, beim ersten
    /// Start wird gefragt.</summary>
    property UpdatesCheck: Boolean read FGeneral.UpdatesCheck write FGeneral.UpdatesCheck;
    /// <summary>Updates installieren (#1519, updates.install): off (nur Hinweis wie #495), ask (Vorgabe: auf Klick
    /// laden und beim Beenden installieren) oder auto (gleich laden, beim Beenden installieren). Wirkt nur mit
    /// UpdatesCheck.</summary>
    property UpdatesInstall: string read FGeneral.UpdatesInstall write FGeneral.UpdatesInstall;
    /// <summary>stable (Vorgabe) oder prerelease (auch Vorabversionen, #1519, updates.channel).</summary>
    property UpdatesChannel: string read FGeneral.UpdatesChannel write FGeneral.UpdatesChannel;
    /// <summary>Neue Module eines Updates (#1519, updates.newModules): ask (Vorgabe, Auswahl zeigen), install oder
    /// skip.</summary>
    property UpdatesNewModules: string read FGeneral.UpdatesNewModules write FGeneral.UpdatesNewModules;
    /// <summary>Fehlerbericht anonymisieren (#108, diagnostics.bugReport.anonymize): Pfade, Benutzername und
    /// Bezeichner ersetzen; Vorgabe an.</summary>
    property BugReportAnonymize: Boolean read FGeneralServer.BugReportAnonymize write FGeneralServer.BugReportAnonymize;
    /// <summary>Protokoll atlas.log mit Klarnamen (#1478, diagnostics.log.names); Vorgabe aus: Namen, Pfade und
    /// Meldungen stehen als name#N, datei#N, text#N.</summary>
    property LogNames: Boolean read FGeneralServer.LogNames write FGeneralServer.LogNames;
    /// <summary>Hauptschalter für das Fenster „Units suchen“ (#777, unitSearch.enabled); Vorgabe an.</summary>
    property UnitSearchEnabled: Boolean read FUnitSearch.UnitSearchEnabled write FUnitSearch.UnitSearchEnabled;
    /// <summary>Strg+F12 und Ansicht › Units öffnen das Atlas-Fenster statt des IDE-Dialogs (#777,
    /// unitSearch.replaceIdeDialog); Vorgabe an.</summary>
    property UnitSearchReplaceIdeDialog: Boolean read FUnitSearch.UnitSearchReplaceIdeDialog
      write FUnitSearch.UnitSearchReplaceIdeDialog;
    /// <summary>Alt+F11 und Datei › Unit verwenden öffnen das Atlas-Fenster im Modus „Unit verwenden“ (#786,
    /// unitSearch.replaceUseUnitDialog); Vorgabe an.</summary>
    property UnitSearchReplaceUseUnitDialog: Boolean read FUnitSearch.UnitSearchReplaceUseUnitDialog
      write FUnitSearch.UnitSearchReplaceUseUnitDialog;
    /// <summary>Umschalt+F12 und Ansicht › Formulare öffnen das Atlas-Fenster mit Filter Formulare (#786,
    /// unitSearch.replaceFormsDialog); Vorgabe an.</summary>
    property UnitSearchReplaceFormsDialog: Boolean read FUnitSearch.UnitSearchReplaceFormsDialog
      write FUnitSearch.UnitSearchReplaceFormsDialog;
    /// <summary>Eingeklappte Gruppen je Projektgruppe merken (#777, unitSearch.rememberCollapsed); Vorgabe
    /// an.</summary>
    property UnitSearchRememberCollapsed: Boolean read FUnitSearch.UnitSearchRememberCollapsed
      write FUnitSearch.UnitSearchRememberCollapsed;
    /// <summary>Chipzeile mit Herkunft und Art (#777, unitSearch.filters); Vorgabe an.</summary>
    property UnitSearchFilters: Boolean read FUnitSearch.UnitSearchFilters write FUnitSearch.UnitSearchFilters;
    /// <summary>Tippsyntax p:/t: im Suchfeld (#777, unitSearch.filterSyntax); Vorgabe an.</summary>
    property UnitSearchFilterSyntax: Boolean read FUnitSearch.UnitSearchFilterSyntax
      write FUnitSearch.UnitSearchFilterSyntax;
    /// <summary>Formulare auch über ihre Caption finden (#1310, unitSearch.formCaptions); Vorgabe an.</summary>
    property UnitSearchFormCaptions: Boolean read FUnitSearch.UnitSearchFormCaptions
      write FUnitSearch.UnitSearchFormCaptions;
    /// <summary>Vorschaubereich (#777, unitSearch.preview); Vorgabe an.</summary>
    property UnitSearchPreview: Boolean read FUnitSearch.UnitSearchPreview write FUnitSearch.UnitSearchPreview;
    /// <summary>Formularskizze in der Vorschau (#777, unitSearch.preview.form); Vorgabe an.</summary>
    property UnitSearchPreviewForm: Boolean read FUnitSearch.UnitSearchPreviewForm
      write FUnitSearch.UnitSearchPreviewForm;
    /// <summary>„Verwendet von“ in der Vorschau (#777, unitSearch.preview.usedBy); Vorgabe an.</summary>
    property UnitSearchPreviewUsedBy: Boolean read FUnitSearch.UnitSearchPreviewUsedBy
      write FUnitSearch.UnitSearchPreviewUsedBy;
    /// <summary>Abschnitte der Vorschau einklappen, wenn sie nicht passen (#876,
    /// unitSearch.preview.autoCollapse); Vorgabe an.</summary>
    property UnitSearchPreviewAutoCollapse: Boolean read FUnitSearch.UnitSearchPreviewAutoCollapse
      write FUnitSearch.UnitSearchPreviewAutoCollapse;
    /// <summary>Häkchen und Mehrfachauswahl (#777, unitSearch.multiSelect); Vorgabe an.</summary>
    property UnitSearchMultiSelect: Boolean read FUnitSearch.UnitSearchMultiSelect
      write FUnitSearch.UnitSearchMultiSelect;
    /// <summary>Aktionsleiste (#777, unitSearch.actions); Vorgabe an.</summary>
    property UnitSearchActions: Boolean read FUnitSearch.UnitSearchActions write FUnitSearch.UnitSearchActions;
    /// <summary>Aktion „In uses aufnehmen“ (#777, unitSearch.actions.addUses); Vorgabe an.</summary>
    property UnitSearchActionsAddUses: Boolean read FUnitSearch.UnitSearchActionsAddUses
      write FUnitSearch.UnitSearchActionsAddUses;
    /// <summary>Pfadanzeige in der zweiten Zeile (#777, unitSearch.pathStyle): relative, compact, absolute.</summary>
    property UnitSearchPathStyle: string read FUnitSearch.UnitSearchPathStyle write FUnitSearch.UnitSearchPathStyle;
    /// <summary>Gruppierung (#777, unitSearch.groupBy): none, project, folder.</summary>
    property UnitSearchGroupBy: string read FUnitSearch.UnitSearchGroupBy write FUnitSearch.UnitSearchGroupBy;
    /// <summary>Vorgewählte Herkunft (#777, unitSearch.defaultScope): project, group, searchPath, library.</summary>
    property UnitSearchDefaultScope: string read FUnitSearch.UnitSearchDefaultScope
      write FUnitSearch.UnitSearchDefaultScope;
    /// <summary>Höchstzahl der Einträge in der Gruppe „Zuletzt“ (#2288, unitSearch.recent), 0 bis 50; 0 = aus;
    /// Vorgabe 10.</summary>
    property UnitSearchRecent: Integer read FUnitSearch.UnitSearchRecent write FUnitSearch.UnitSearchRecent;
    /// <summary>Eigenes Kürzel für das Atlas-Fenster (#777, TShortCut, 0 = keins); Strg+F12 über
    /// replaceIdeDialog.</summary>
    property UnitSearchKey: Integer read FNavigationKeys.UnitSearchKey write FNavigationKeys.UnitSearchKey;
    /// <summary>Datei und Symbol schnell öffnen (#503, quickOpen.enabled): Fenster mit Präfixen @, #, :.</summary>
    property QuickOpen: Boolean read FEditorNavigation.QuickOpen write FEditorNavigation.QuickOpen;
    /// <summary>Auch die Quellen von RTL/VCL ($(BDS)\source) auflisten (#503, quickOpen.librarySources).</summary>
    property QuickOpenLibrary: Boolean read FEditorNavigation.QuickOpenLibrary write FEditorNavigation.QuickOpenLibrary;
    /// <summary>Präfix fn( sucht nach Signatur (#2610, quickOpen.signatureSearch); aus ist fn( Suchtext.</summary>
    property QuickOpenSignatures: Boolean read FEditorNavigation.QuickOpenSignatures
      write FEditorNavigation.QuickOpenSignatures;
    /// <summary>Kürzel für „Schnell öffnen“ (#503, keys.quickOpen, TShortCut, 0 = keins); Vorgabe Strg+P.</summary>
    property QuickOpenKey: Integer read FNavigationKeys.QuickOpenKey write FNavigationKeys.QuickOpenKey;
    /// <summary>Navigationsverlauf über Dateien (#504, navHistory.enabled): Sprünge und Bearbeitungsstellen
    /// merken, Zurück/Vor, letzte Bearbeitungsstelle, Liste.</summary>
    property NavHistory: Boolean read FEditorNavigation.NavHistory write FEditorNavigation.NavHistory;
    /// <summary>Zurück-/Vor-Taste der Maus blättern im Navigationsverlauf (#1889, navigation.mouseButtons).</summary>
    property MouseNavButtons: Boolean read FEditorNavigation.MouseNavButtons
      write FEditorNavigation.MouseNavButtons;
    /// <summary>Kürzel „Zurück“ (#504, keys.navBack, TShortCut, 0 = keins); Vorgabe Alt+Links.</summary>
    property NavBackKey: Integer read FNavigationKeys.NavBackKey write FNavigationKeys.NavBackKey;
    /// <summary>Kürzel „Vor“ (#504, keys.navForward); Vorgabe Alt+Rechts.</summary>
    property NavForwardKey: Integer read FNavigationKeys.NavForwardKey write FNavigationKeys.NavForwardKey;
    /// <summary>Kürzel „Letzte Bearbeitungsstelle“ (#504, keys.lastEdit); Vorgabe Strg+Alt+Q.</summary>
    property LastEditKey: Integer read FNavigationKeys.LastEditKey write FNavigationKeys.LastEditKey;
    /// <summary>Definition und Referenzen einblenden (#505, peek.enabled).</summary>
    property Peek: Boolean read FEditorNavigation.Peek write FEditorNavigation.Peek;
    /// <summary>Höhe des Peek-Fensters in Editorzeilen (#505, peek.heightLines), MinPeekLines bis
    /// MaxPeekLines.</summary>
    property PeekHeightLines: Integer read FEditorNavigation.PeekHeightLines write FEditorNavigation.PeekHeightLines;
    /// <summary>Bei Routinen auch die Implementierung zeigen (#505, peek.showImplementation).</summary>
    property PeekShowImplementation: Boolean read FEditorNavigation.PeekShowImplementation
      write FEditorNavigation.PeekShowImplementation;
    /// <summary>Erschlossene Verwendungen zeigen (#1119, references.inferred in settings.json).</summary>
    property ReferencesInferred: Boolean read FEditorNavigation.ReferencesInferred
      write FEditorNavigation.ReferencesInferred;
    /// <summary>Zugriffsart der Verwendungen (#2994, references.access): Kennzeichen je Zeile und Umschalter
    /// Lesen/Schreiben/Aufrufe im Ergebnisfenster.</summary>
    property ReferencesAccess: Boolean read FEditorNavigation.ReferencesAccess
      write FEditorNavigation.ReferencesAccess;
    /// <summary>Namen in String-Literalen als erschlossene Verwendung (#1119, references.textMatches).</summary>
    property ReferencesTextMatches: Boolean read FEditorNavigation.ReferencesTextMatches
      write FEditorNavigation.ReferencesTextMatches;
    /// <summary>Aufrufhierarchie auch als Diagramm (#1122, callHierarchy.diagram).</summary>
    property CallHierarchyDiagram: Boolean read FEditorNavigation.CallHierarchyDiagram
      write FEditorNavigation.CallHierarchyDiagram;
    /// <summary>Befehl „Auswirkungen anzeigen“ mit Menüeinträgen (#1120, navigation.impact in settings.json).</summary>
    property Impact: Boolean read FEditorNavigation.Impact write FEditorNavigation.Impact;
    /// <summary>Vorgabe der Tiefe der Auswirkungsanalyse (#1120, navigation.impactDepth), MinImpactDepth bis
    /// MaxImpactDepth.</summary>
    property ImpactDepth: Integer read FEditorNavigation.ImpactDepth write FEditorNavigation.ImpactDepth;
    /// <summary>„Woher kommt der Wert?“ und „Wohin geht der Wert?“ im Ergebnisfenster (#690,
    /// navigation.dataFlow).</summary>
    property DataFlow: Boolean read FEditorNavigation.DataFlow write FEditorNavigation.DataFlow;
    /// <summary>Größte Tiefe beim Aufklappen (#690, navigation.dataFlow.maxDepth), MinDataFlowDepth bis
    /// MaxDataFlowDepth.</summary>
    property DataFlowMaxDepth: Integer read FEditorNavigation.DataFlowMaxDepth write FEditorNavigation.DataFlowMaxDepth;
    /// <summary>Filter „Tests ausblenden“ zu Beginn an (#690, navigation.dataFlow.excludeTests).</summary>
    property DataFlowExcludeTests: Boolean read FEditorNavigation.DataFlowExcludeTests
      write FEditorNavigation.DataFlowExcludeTests;
    /// <summary>Kürzel „Definition einblenden“ (#505, keys.peekDefinition); Vorgabe Alt+F12.</summary>
    property PeekDefinitionKey: Integer read FNavigationKeys.PeekDefinitionKey write FNavigationKeys.PeekDefinitionKey;
    /// <summary>Kürzel „Referenzen einblenden“ (#505, keys.peekReferences); Vorgabe Umschalt+Alt+F12.</summary>
    property PeekReferencesKey: Integer read FNavigationKeys.PeekReferencesKey write FNavigationKeys.PeekReferencesKey;
    /// <summary>Kürzel „Gegenstück zeigen“ (#2564, keys.counterpartView); Vorgabe 0 = keins.</summary>
    property CounterpartViewKey: Integer read FNavigationKeys.CounterpartViewKey
      write FNavigationKeys.CounterpartViewKey;
    /// <summary>Fenster „Gliederung“ (#537, outline.enabled).</summary>
    property Outline: Boolean read FEditorNavigation.Outline write FEditorNavigation.Outline;
    /// <summary>Ordnung der Gliederung (#2580, outline.sort): 'source', 'alphabetical' oder 'calls'; ersetzt
    /// outline.alphabetical (#537).</summary>
    property OutlineSort: string read FEditorNavigation.OutlineSort write FEditorNavigation.OutlineSort;
    /// <summary>Eintrag am Cursor hervorheben (#537, outline.followCursor).</summary>
    property OutlineFollowCursor: Boolean read FEditorNavigation.OutlineFollowCursor
      write FEditorNavigation.OutlineFollowCursor;
    /// <summary>Bedingung des aktiven {$IFDEF}-Zweigs hinter dem Eintrag (#845, outline.conditions).</summary>
    property OutlineConditions: Boolean read FEditorNavigation.OutlineConditions
      write FEditorNavigation.OutlineConditions;
    /// <summary>Geerbte Mitglieder je Vorfahr unter den Typen (#2581, outline.inherited).</summary>
    property OutlineInherited: Boolean read FEditorNavigation.OutlineInherited
      write FEditorNavigation.OutlineInherited;
    /// <summary>Mitglieder in der Gliederung durch Ziehen und Strg+Alt+↑/↓ umordnen (#2373, outline.dragMembers).
    /// </summary>
    property OutlineDragMembers: Boolean read FEditorNavigation.OutlineDragMembers
      write FEditorNavigation.OutlineDragMembers;
    /// <summary>Punkt vor neuen und geänderten Einträgen und Filter „Nur geänderte“ (#2576, outline.changeMarks).
    /// </summary>
    property OutlineChangeMarks: Boolean read FEditorNavigation.OutlineChangeMarks
      write FEditorNavigation.OutlineChangeMarks;
    /// <summary>Atlas-Gliederung in der Strukturansicht der IDE (#2655, outline.structureView): 'replace',
    /// 'fallback' oder 'off'.</summary>
    property OutlineStructureView: string read FEditorNavigation.OutlineStructureView
      write FEditorNavigation.OutlineStructureView;
    /// <summary>Befundzahlen an Routinen in der Strukturansicht (#2655, outline.structureView.findings).</summary>
    property OutlineStructureViewFindings: Boolean read FEditorNavigation.OutlineStructureViewFindings
      write FEditorNavigation.OutlineStructureViewFindings;
    /// <summary>Brotkrumenleiste über dem Editor (#590, editor.breadcrumbs).</summary>
    property Breadcrumbs: Boolean read FStickyScroll.Breadcrumbs write FStickyScroll.Breadcrumbs;
    /// <summary>Unit-Namen als erstes Glied (#590, editor.breadcrumbsShowUnit).</summary>
    property BreadcrumbsShowUnit: Boolean read FStickyScroll.BreadcrumbsShowUnit
      write FStickyScroll.BreadcrumbsShowUnit;
    /// <summary>Sichtbarkeitsabschnitt als Glied hinter dem Typ (#1759, editor.breadcrumbsVisibility).</summary>
    property BreadcrumbsVisibility: Boolean read FStickyScroll.BreadcrumbsVisibility
      write FStickyScroll.BreadcrumbsVisibility;
    /// <summary>Unterblock (const, type, class var) als Glied (#1767, editor.breadcrumbsMemberBlocks).</summary>
    property BreadcrumbsMemberBlocks: Boolean read FStickyScroll.BreadcrumbsMemberBlocks
      write FStickyScroll.BreadcrumbsMemberBlocks;
    /// <summary>Sichtbarkeitsmarke am Methodenglied im implementation-Teil (#1765,
    /// editor.breadcrumbsVisibilityMark).</summary>
    property BreadcrumbsVisibilityMark: Boolean read FStickyScroll.BreadcrumbsVisibilityMark
      write FStickyScroll.BreadcrumbsVisibilityMark;
    /// <summary>Deklarationsblock der Unit als Glied (#1766, editor.breadcrumbsDeclarationBlocks).</summary>
    property BreadcrumbsDeclarationBlocks: Boolean read FStickyScroll.BreadcrumbsDeclarationBlocks
      write FStickyScroll.BreadcrumbsDeclarationBlocks;
    /// <summary>Bedingungszweig ({$IFDEF …}) als Glied (#1763, editor.breadcrumbsConditionals).</summary>
    property BreadcrumbsConditionals: Boolean read FStickyScroll.BreadcrumbsConditionals
      write FStickyScroll.BreadcrumbsConditionals;
    /// <summary>Region ({$REGION}) als Glied (#1764, editor.breadcrumbsRegions).</summary>
    property BreadcrumbsRegions: Boolean read FStickyScroll.BreadcrumbsRegions write FStickyScroll.BreadcrumbsRegions;
    /// <summary>try/except/finally und case-Zweig als Glied (#1769, editor.breadcrumbsStatements).</summary>
    property BreadcrumbsStatements: Boolean read FStickyScroll.BreadcrumbsStatements
      write FStickyScroll.BreadcrumbsStatements;
    /// <summary>Mitgliederzahl je Abschnitt im Menü des Sichtbarkeitsglieds (#1768,
    /// editor.breadcrumbsSectionCounts).</summary>
    property BreadcrumbsSectionCounts: Boolean read FStickyScroll.BreadcrumbsSectionCounts
      write FStickyScroll.BreadcrumbsSectionCounts;
    /// <summary>Einträge „Neue Zeile am Ende von …“ im Menü des Sichtbarkeitsglieds (#1768,
    /// editor.breadcrumbsSectionAppend); auch Befehl und Taste keys.sectionAppend.</summary>
    property BreadcrumbsSectionAppend: Boolean read FStickyScroll.BreadcrumbsSectionAppend
      write FStickyScroll.BreadcrumbsSectionAppend;
    /// <summary>Einträge „Abschnitt anlegen: …“ für fehlende Abschnitte (#1768,
    /// editor.breadcrumbsSectionCreate).</summary>
    property BreadcrumbsSectionCreate: Boolean read FStickyScroll.BreadcrumbsSectionCreate
      write FStickyScroll.BreadcrumbsSectionCreate;
    /// <summary>Rechtsklick-Menü an den Gliedern der Leiste (#1786, editor.breadcrumbsContextMenu).</summary>
    property BreadcrumbsContextMenu: Boolean read FStickyScroll.BreadcrumbsContextMenu
      write FStickyScroll.BreadcrumbsContextMenu;
    /// <summary>Zähler und Parameter bei Überladungen (#1784, editor.breadcrumbsOverloads).</summary>
    property BreadcrumbsOverloads: Boolean read FStickyScroll.BreadcrumbsOverloads
      write FStickyScroll.BreadcrumbsOverloads;
    /// <summary>Interface-Marke an Methodengliedern (#1785, editor.breadcrumbsInterfaces).</summary>
    property BreadcrumbsInterfaces: Boolean read FStickyScroll.BreadcrumbsInterfaces
      write FStickyScroll.BreadcrumbsInterfaces;
    /// <summary>Kennzahlen-Karte an Methoden- und Typgliedern (#1787, editor.breadcrumbsMetrics).</summary>
    property BreadcrumbsMetrics: Boolean read FStickyScroll.BreadcrumbsMetrics
      write FStickyScroll.BreadcrumbsMetrics;
    /// <summary>Brotkrumenleiste in den Farben der IDE-Werkzeugleisten statt der Atlas-Palette
    /// (editor.breadcrumbsIdeColors).</summary>
    property BreadcrumbsIdeColors: Boolean read FStickyScroll.BreadcrumbsIdeColors
      write FStickyScroll.BreadcrumbsIdeColors;
    /// <summary>Navigationsleiste der IDE („Typ suchen“/„Methode suchen“) ausblenden, solange die
    /// Brotkrumenleiste an ist (editor.breadcrumbsHideIdeToolbar).</summary>
    property BreadcrumbsHideIdeToolbar: Boolean read FStickyScroll.BreadcrumbsHideIdeToolbar
      write FStickyScroll.BreadcrumbsHideIdeToolbar;
    /// <summary>Atlas-Editorleiste mit Symbolen über dem Editor (#1101, editor.toolbar); Hauptschalter.</summary>
    property EditorToolbar: Boolean read FEditorView.EditorToolbar write FEditorView.EditorToolbar;
    /// <summary>Lage zur Brotkrumenleiste: belowBreadcrumbs, aboveBreadcrumbs oder inBreadcrumbs (#1101,
    /// editor.toolbar.position).</summary>
    property EditorToolbarPosition: string read FEditorView.EditorToolbarPosition
      write FEditorView.EditorToolbarPosition;
    /// <summary>Knöpfe in Reihenfolge: Befehlskennungen, durch Komma getrennt, „|“ = Trennstrich (#1101,
    /// editor.toolbar.items); leer = keine Knöpfe.</summary>
    property EditorToolbarItems: string read FEditorView.EditorToolbarItems write FEditorView.EditorToolbarItems;
    /// <summary>Knopf „Zurück zu Zeile …“ nach Abschnittssprüngen (#1101, editor.toolbar.returnButton).</summary>
    property EditorToolbarReturnButton: Boolean read FEditorView.EditorToolbarReturnButton
      write FEditorView.EditorToolbarReturnButton;
    /// <summary>Text neben den Symbolen (#1101, editor.toolbar.labels).</summary>
    property EditorToolbarLabels: Boolean read FEditorView.EditorToolbarLabels write FEditorView.EditorToolbarLabels;
    /// <summary>Atlas-Statusleiste unten am Editor (#1155, editor.statusBar); Hauptschalter. Mit dem Element status
    /// zieht das Atlas-Feld aus der Statuszeile der IDE in die Leiste.</summary>
    property EditorStatusBar: Boolean read FEditorView.EditorStatusBar write FEditorView.EditorStatusBar;
    /// <summary>Sichtbare Elemente in Reihenfolge: status, findings, liveCheck, method, durch Komma getrennt (#1155,
    /// editor.statusBar.items); leer = keine.</summary>
    property EditorStatusBarItems: string read FEditorView.EditorStatusBarItems write FEditorView.EditorStatusBarItems;
    /// <summary>Feld „Tests 41/42“ mit Ampelpunkt für das Testprojekt der aktuellen Datei (#1777,
    /// editor.statusBar.tests).</summary>
    property EditorStatusBarTests: Boolean read FEditorView.EditorStatusBarTests write FEditorView.EditorStatusBarTests;
    /// <summary>Designer-Leiste im Formular-Designer statt Brotkrumen und Editorleiste (#1442,
    /// editor.designerBar): Komponenten suchen, Nichtvisuelle (Strg+H der IDE), Elternelement, Tab-Reihenfolge,
    /// Ausrichten.</summary>
    property EditorDesignerBar: Boolean read FEditorView.EditorDesignerBar write FEditorView.EditorDesignerBar;
    /// <summary>Taste für „Komponenten suchen“ im Designer (TShortCut, editor.designerBar.searchKey); 0 = keine.
    /// </summary>
    property DesignerSearchKey: Integer read FEditorView.DesignerSearchKey write FEditorView.DesignerSearchKey;
    /// <summary>Fenster „Komponenten suchen“: DesignerSearchWindow (groß mit Vorschau) oder DesignerSearchPopup
    /// (klein wie Strg+P), editor.designerBar.searchStyle.</summary>
    property DesignerSearchStyle: string read FEditorView.DesignerSearchStyle write FEditorView.DesignerSearchStyle;
    /// <summary>„Komponenten suchen“ auch unscharf: Zeichen in ihrer Reihenfolge (#539, designer.fuzzySearch).
    /// </summary>
    property DesignerFuzzySearch: Boolean read FEditorView.DesignerFuzzySearch write FEditorView.DesignerFuzzySearch;
    /// <summary>Tab-Reihenfolge neu vergeben: Reihenfolge klicken, nach Lesereihenfolge sortieren (#603,
    /// editor.designerBar.tabOrderClick).</summary>
    property DesignerTabOrderClick: Boolean read FEditorView.DesignerTabOrderClick
      write FEditorView.DesignerTabOrderClick;
    /// <summary>Tab-Reihenfolge beim ersten Zeigen eines Formulars einblenden (#603, designer.tabOrderOverlay).
    /// </summary>
    property DesignerTabOrderOverlay: Boolean read FEditorView.DesignerTabOrderOverlay
      write FEditorView.DesignerTabOrderOverlay;
    /// <summary>Verschachtelte Tab-Reihenfolge als Pfad „2.1“ (#603, designer.tabOrderPaths).</summary>
    property DesignerTabOrderPaths: Boolean read FEditorView.DesignerTabOrderPaths
      write FEditorView.DesignerTabOrderPaths;
    /// <summary>Tab-Reihenfolge je Container farbig mit Rahmen statt langer Pfade (designer.tabOrderColors).
    /// </summary>
    property DesignerTabOrderColors: Boolean read FEditorView.DesignerTabOrderColors
      write FEditorView.DesignerTabOrderColors;
    /// <summary>Knopf „Ausrichten“ mit Menü (experimentell, editor.designerBar.align).</summary>
    property DesignerAlign: Boolean read FEditorView.DesignerAlign write FEditorView.DesignerAlign;
    /// <summary>Menü „Gleiche auswählen“ in der Designer-Leiste (#738, designer.selectSimilar).</summary>
    property DesignerSelectSimilar: Boolean read FEditorView.DesignerSelectSimilar
      write FEditorView.DesignerSelectSimilar;
    /// <summary>Eintrag „Gleiche Klasse und Nachfahren“ (#738, designer.selectSimilar.includeDescendants).</summary>
    property DesignerSelectDescendants: Boolean read FEditorView.DesignerSelectDescendants
      write FEditorView.DesignerSelectDescendants;
    /// <summary>Bereich: cDesignerScopeForm oder cDesignerScopeParent (#738, designer.selectSimilar.scope).
    /// </summary>
    property DesignerSelectScope: string read FEditorView.DesignerSelectScope write FEditorView.DesignerSelectScope;
    /// <summary>Auswahlsätze im Designer (#739, designer.selectionSets).</summary>
    property DesignerSelectionSets: Boolean read FEditorView.DesignerSelectionSets
      write FEditorView.DesignerSelectionSets;
    /// <summary>Strg+Umschalt+1…9 für die ersten neun Sätze (#739, designer.selectionSets.shortcuts).</summary>
    property DesignerSelectionSetsShortcuts: Boolean read FEditorView.DesignerSelectionSetsShortcuts
      write FEditorView.DesignerSelectionSetsShortcuts;
    /// <summary>Ablage: cDesignerSetsLocal oder cDesignerSetsShared (#739, designer.selectionSets.storage).</summary>
    property DesignerSelectionSetsStorage: string read FEditorView.DesignerSelectionSetsStorage
      write FEditorView.DesignerSelectionSetsStorage;
    /// <summary>Taste „Auswahl speichern …“ als TShortCut, 0 = keine (#739, designer.selectionSets.saveKey).</summary>
    property DesignerSelectionSetsSaveKey: Integer read FEditorView.DesignerSelectionSetsSaveKey
      write FEditorView.DesignerSelectionSetsSaveKey;
    /// <summary>Befehl „Im Designer zeigen“ im Code-Editor (#511, designer.showInDesigner).</summary>
    property DesignerShowInDesigner: Boolean read FEditorView.DesignerShowInDesigner
      write FEditorView.DesignerShowInDesigner;
    /// <summary>Taste für „Im Designer zeigen“ als TShortCut, 0 = keine (#511, designer.showInDesigner.key).</summary>
    property DesignerShowInDesignerKey: Integer read FEditorView.DesignerShowInDesignerKey
      write FEditorView.DesignerShowInDesignerKey;
    /// <summary>Eigenschaften in Formularen suchen (#524, designer.propertySearch).</summary>
    property DesignerPropertySearch: Boolean read FEditorView.DesignerPropertySearch
      write FEditorView.DesignerPropertySearch;
    /// <summary>„Verwendungen im Code“ aus dem Designer (#750, designer.usages).</summary>
    property DesignerUsages: Boolean read FEditorView.DesignerUsages write FEditorView.DesignerUsages;
    /// <summary>Zähler der Verwendungen im Atlas-Statusfeld (#750, designer.usages.statusCount).</summary>
    property DesignerUsagesStatusCount: Boolean read FEditorView.DesignerUsagesStatusCount
      write FEditorView.DesignerUsagesStatusCount;
    /// <summary>Suchbereich: cDesignerUsagesUnit, …Project, …Group (#750, designer.usages.scope).</summary>
    property DesignerUsagesScope: string read FEditorView.DesignerUsagesScope write FEditorView.DesignerUsagesScope;
    /// <summary>Taste im Designer als TShortCut, 0 = keine (#750, designer.usages.key).</summary>
    property DesignerUsagesKey: Integer read FEditorView.DesignerUsagesKey write FEditorView.DesignerUsagesKey;
    /// <summary>Räumliche Navigation mit Alt+Pfeil (#745, designer.spatialNavigation).</summary>
    property DesignerSpatialNavigation: Boolean read FEditorView.DesignerSpatialNavigation
      write FEditorView.DesignerSpatialNavigation;
    /// <summary>Am Rand in benachbarte Container weiter (#745, designer.spatialNavigation.crossContainers).
    /// </summary>
    property DesignerSpatialCrossContainers: Boolean read FEditorView.DesignerSpatialCrossContainers
      write FEditorView.DesignerSpatialCrossContainers;
    /// <summary>Maßlinien beim Verschieben und bei Größenänderung (#605, designer.measureDistances).</summary>
    property DesignerMeasureDistances: Boolean read FEditorView.DesignerMeasureDistances
      write FEditorView.DesignerMeasureDistances;
    /// <summary>Maße mit Alt zur Komponente unter der Maus (#605, designer.measureAltKey).</summary>
    property DesignerMeasureAltKey: Boolean read FEditorView.DesignerMeasureAltKey
      write FEditorView.DesignerMeasureAltKey;
    /// <summary>Knopf „Größe ausprobieren“ (#606, designer.resizePreview).</summary>
    property DesignerResizePreview: Boolean read FEditorView.DesignerResizePreview
      write FEditorView.DesignerResizePreview;
    /// <summary>Schnellwerte „1366x768, 1920x1080“ (#606, designer.resizePreviewSizes).</summary>
    property DesignerResizePreviewSizes: string read FEditorView.DesignerResizePreviewSizes
      write FEditorView.DesignerResizePreviewSizes;
    /// <summary>Nadeln für Anchors, Flächen für Align (#606, designer.resizePreviewShowAnchors).</summary>
    property DesignerResizePreviewShowAnchors: Boolean read FEditorView.DesignerResizePreviewShowAnchors
      write FEditorView.DesignerResizePreviewShowAnchors;
    /// <summary>Knopf „Skalierung und Texte“ (#607, designer.scalePreview).</summary>
    property DesignerScalePreview: Boolean read FEditorView.DesignerScalePreview
      write FEditorView.DesignerScalePreview;
    /// <summary>Angebotene Skalierungen „100, 125, 150, 175, 200“ (#607, designer.scalePreviewLevels).</summary>
    property DesignerScalePreviewLevels: string read FEditorView.DesignerScalePreviewLevels
      write FEditorView.DesignerScalePreviewLevels;
    /// <summary>Angebotene Bildschirme „1366x768, 1920x1080“ (#607, designer.scalePreviewScreens).</summary>
    property DesignerScalePreviewScreens: string read FEditorView.DesignerScalePreviewScreens
      write FEditorView.DesignerScalePreviewScreens;
    /// <summary>Verlängerung bei „Lange Texte“ in Prozent (#607, designer.longTextFactor).</summary>
    property DesignerLongTextFactor: Integer read FEditorView.DesignerLongTextFactor
      write FEditorView.DesignerLongTextFactor;
    /// <summary>Knopf „Sprechende Namen“ (#608, designer.nameSuggest).</summary>
    property DesignerNameSuggest: Boolean read FEditorView.DesignerNameSuggest write FEditorView.DesignerNameSuggest;
    /// <summary>Quellen und Reihenfolge „caption, label, handler, dataField“ (#608, designer.nameSuggestSources).
    /// </summary>
    property DesignerNameSuggestSources: string read FEditorView.DesignerNameSuggestSources
      write FEditorView.DesignerNameSuggestSources;
    /// <summary>Umlaute „replace“ oder „remove“ (#608, designer.nameSuggestUmlauts).</summary>
    property DesignerNameSuggestUmlauts: string read FEditorView.DesignerNameSuggestUmlauts
      write FEditorView.DesignerNameSuggestUmlauts;
    /// <summary>Handler mit Standardnamen mit umbenennen (#608, designer.nameSuggestRenameHandlers).</summary>
    property DesignerNameSuggestRenameHandlers: Boolean read FEditorView.DesignerNameSuggestRenameHandlers
      write FEditorView.DesignerNameSuggestRenameHandlers;
    /// <summary>Eigene Präfixe „TKlasse=präfix“ vor der eingebauten Tabelle (#608, designer.nameSuggestPrefixes).
    /// </summary>
    property DesignerNameSuggestPrefixes: string read FEditorView.DesignerNameSuggestPrefixes
      write FEditorView.DesignerNameSuggestPrefixes;
    /// <summary>Knopf „Atlas-Struktur“ mit andockbarem Fenster (#609, designer.structure).</summary>
    property DesignerStructure: Boolean read FEditorView.DesignerStructure write FEditorView.DesignerStructure;
    /// <summary>Symbole nichtvisueller Komponenten auf der Formularfläche ausblenden, solange das Fenster offen ist
    /// (#609, designer.structureHideOnForm).</summary>
    property DesignerStructureHideOnForm: Boolean read FEditorView.DesignerStructureHideOnForm
      write FEditorView.DesignerStructureHideOnForm;
    /// <summary>Symbole nichtvisueller Komponenten auf der Formularfläche ausblenden, solange das Fenster offen ist
    /// (#609, designer.structureHideOnForm).</summary>
    property DesignerStructureReparent: Boolean read FEditorView.DesignerStructureReparent
      write FEditorView.DesignerStructureReparent;
    /// <summary>Knopf „Datenbindung“ mit der Brotkrumenleiste unter dem Designer (#610, designer.dataBindings).
    /// </summary>
    property DesignerDataBindings: Boolean read FEditorView.DesignerDataBindings
      write FEditorView.DesignerDataBindings;
    /// <summary>Knopf „In Frame auslagern“ (#611, designer.extractFrame).</summary>
    property DesignerExtractFrame: Boolean read FEditorView.DesignerExtractFrame
      write FEditorView.DesignerExtractFrame;
    /// <summary>Knopf „Ereignis-Karte“ (#612, designer.eventMap).</summary>
    property DesignerEventMap: Boolean read FEditorView.DesignerEventMap write FEditorView.DesignerEventMap;
    /// <summary>Zustand der Umschaltknöpfe der Designer-Leiste merken (#2546, designer.rememberButtons).</summary>
    property DesignerRememberButtons: Boolean read FEditorView.DesignerRememberButtons
      write FEditorView.DesignerRememberButtons;
    /// <summary>Gemerkter Zustand der Umschaltknöpfe, „dataBindings=1, measure=0“ (#2546, designer.barButtons,
    /// Zustand).</summary>
    property DesignerBarButtons: string read FEditorView.DesignerBarButtons write FEditorView.DesignerBarButtons;
    /// <summary>Im Formular-Designer eigenes Desktop-Layout laden (#2079, designer.layout).</summary>
    property DesignerLayout: Boolean read FEditorView.DesignerLayout write FEditorView.DesignerLayout;
    /// <summary>Name des Layouts für den Designer, wie im Desktop-Auswahlfeld der IDE (#2079,
    /// designer.layout.name).</summary>
    property DesignerLayoutName: string read FEditorView.DesignerLayoutName write FEditorView.DesignerLayoutName;
    /// <summary>Zurück im Code: cDesignerLayoutPrevious oder cDesignerLayoutDefault (#2079,
    /// designer.layout.returnTo).</summary>
    property DesignerLayoutReturnTo: string read FEditorView.DesignerLayoutReturnTo
      write FEditorView.DesignerLayoutReturnTo;
    /// <summary>Während einer Debug-Sitzung nicht umschalten (#2079, designer.layout.skipWhileDebugging).</summary>
    property DesignerLayoutSkipWhileDebugging: Boolean read FEditorView.DesignerLayoutSkipWhileDebugging
      write FEditorView.DesignerLayoutSkipWhileDebugging;
    /// <summary>Befehl „Breite nach Text“ (#730, designer.fitToText).</summary>
    property DesignerFitToText:Boolean read FEditorView.DesignerFitToText write FEditorView.DesignerFitToText;
    /// <summary>Mindestbreite bei 96 dpi (#730, designer.fitToText.minWidth).</summary>
    property DesignerFitToTextMinWidth: Integer read FEditorView.DesignerFitToTextMinWidth
      write FEditorView.DesignerFitToTextMinWidth;
    /// <summary>Innenabstand links und rechts zusammen (#730, designer.fitToText.padding).</summary>
    property DesignerFitToTextPadding: Integer read FEditorView.DesignerFitToTextPadding
      write FEditorView.DesignerFitToTextPadding;
    /// <summary>Textquellen caption, text, items durch Komma (#730, designer.fitToText.sources).</summary>
    property DesignerFitToTextSources: string read FEditorView.DesignerFitToTextSources
      write FEditorView.DesignerFitToTextSources;
    /// <summary>Befehl „Knopfleiste anordnen“ (#732, designer.buttonBar).</summary>
    property DesignerButtonBar: Boolean read FEditorView.DesignerButtonBar write FEditorView.DesignerButtonBar;
    /// <summary>Reihenfolge der Rollen (#732, designer.buttonBar.order).</summary>
    property DesignerButtonBarOrder: string read FEditorView.DesignerButtonBarOrder
      write FEditorView.DesignerButtonBarOrder;
    /// <summary>Lage: cButtonBarBottomRight … (#732, designer.buttonBar.position).</summary>
    property DesignerButtonBarPosition: string read FEditorView.DesignerButtonBarPosition
      write FEditorView.DesignerButtonBarPosition;
    /// <summary>Abstand zwischen den Knöpfen (#732, designer.buttonBar.gap).</summary>
    property DesignerButtonBarGap: Integer read FEditorView.DesignerButtonBarGap write FEditorView.DesignerButtonBarGap;
    /// <summary>Abstand zum Rand (#732, designer.buttonBar.margin).</summary>
    property DesignerButtonBarMargin: Integer read FEditorView.DesignerButtonBarMargin
      write FEditorView.DesignerButtonBarMargin;
    /// <summary>Default, Cancel und ModalResult setzen (#732, designer.buttonBar.setModalResult).</summary>
    property DesignerButtonBarSetModalResult: Boolean read FEditorView.DesignerButtonBarSetModalResult
      write FEditorView.DesignerButtonBarSetModalResult;
    /// <summary>Eigene Begriffe „ok=Weiter|Los; cancel=Zurück“ (#732, designer.buttonBar.roles).</summary>
    property DesignerButtonBarRoles: string read FEditorView.DesignerButtonBarRoles
      write FEditorView.DesignerButtonBarRoles;
    /// <summary>Befehl „In Reihe duplizieren“ (#736, designer.duplicateRow).</summary>
    property DesignerDuplicateRow: Boolean read FEditorView.DesignerDuplicateRow
      write FEditorView.DesignerDuplicateRow;
    /// <summary>Ereignis-Handler der Kopien teilen (#736, designer.duplicateRow.shareEvents).</summary>
    property DesignerDuplicateRowShareEvents: Boolean read FEditorView.DesignerDuplicateRowShareEvents
      write FEditorView.DesignerDuplicateRowShareEvents;
    /// <summary>Abstand ohne erkannten Nachbarn (#736, designer.duplicateRow.defaultGap).</summary>
    property DesignerDuplicateRowDefaultGap: Integer read FEditorView.DesignerDuplicateRowDefaultGap
      write FEditorView.DesignerDuplicateRowDefaultGap;
    /// <summary>Befehle „Platz einfügen/entfernen“ (#740, designer.insertSpace).</summary>
    property DesignerInsertSpace: Boolean read FEditorView.DesignerInsertSpace
      write FEditorView.DesignerInsertSpace;
    /// <summary>Parent und Formular mitwachsen lassen (#740, designer.insertSpace.growParent).</summary>
    property DesignerInsertSpaceGrowParent: Boolean read FEditorView.DesignerInsertSpaceGrowParent
      write FEditorView.DesignerInsertSpaceGrowParent;
    /// <summary>Befehl „An Inhalt anpassen“ (#742, designer.fitContainer).</summary>
    property DesignerFitContainer: Boolean read FEditorView.DesignerFitContainer
      write FEditorView.DesignerFitContainer;
    /// <summary>Innenrand rechts und unten (#742, designer.fitContainer.padding).</summary>
    property DesignerFitContainerPadding: Integer read FEditorView.DesignerFitContainerPadding
      write FEditorView.DesignerFitContainerPadding;
    /// <summary>Kinder nach links oben rücken (#742, designer.fitContainer.alignTopLeft).</summary>
    property DesignerFitContainerAlignTopLeft: Boolean read FEditorView.DesignerFitContainerAlignTopLeft
      write FEditorView.DesignerFitContainerAlignTopLeft;
    /// <summary>Fast bündige Kanten (#746, designer.nearAlignment).</summary>
    property DesignerNearAlignment: Boolean read FEditorView.DesignerNearAlignment
      write FEditorView.DesignerNearAlignment;
    /// <summary>Höchster Versatz in Pixeln, der als fast bündig gilt (#746,
    /// designer.nearAlignment.tolerance).</summary>
    property DesignerNearAlignmentTolerance: Integer read FEditorView.DesignerNearAlignmentTolerance
      write FEditorView.DesignerNearAlignmentTolerance;
    /// <summary>Auch Textgrundlinien vergleichen (#746, designer.nearAlignment.baseline).</summary>
    property DesignerNearAlignmentBaseline: Boolean read FEditorView.DesignerNearAlignmentBaseline
      write FEditorView.DesignerNearAlignmentBaseline;
    /// <summary>Klassen, die nicht verglichen werden (#746, designer.nearAlignment.ignoreClasses).</summary>
    property DesignerNearAlignmentIgnoreClasses: string read FEditorView.DesignerNearAlignmentIgnoreClasses
      write FEditorView.DesignerNearAlignmentIgnoreClasses;
    /// <summary>Standardgrößen je Klasse (#747, designer.defaultSizes).</summary>
    property DesignerDefaultSizes: Boolean read FEditorView.DesignerDefaultSizes
      write FEditorView.DesignerDefaultSizes;
    /// <summary>Tabelle „Klasse=Breite,Höhe; …“ (#747, designer.defaultSizes.table).</summary>
    property DesignerDefaultSizesTable: string read FEditorView.DesignerDefaultSizesTable
      write FEditorView.DesignerDefaultSizesTable;
    /// <summary>Beim Ablegen neuer Komponenten anwenden (#747, designer.defaultSizes.applyOnInsert).</summary>
    property DesignerDefaultSizesApplyOnInsert: Boolean read FEditorView.DesignerDefaultSizesApplyOnInsert
      write FEditorView.DesignerDefaultSizesApplyOnInsert;
    /// <summary>Befehl „Abweichungen anzeigen“ (#747, designer.defaultSizes.markDeviations).</summary>
    property DesignerDefaultSizesMarkDeviations: Boolean read FEditorView.DesignerDefaultSizesMarkDeviations
      write FEditorView.DesignerDefaultSizesMarkDeviations;
    /// <summary>Ebenen schrittweise ordnen (#749, designer.zOrder).</summary>
    property DesignerZOrder: Boolean read FEditorView.DesignerZOrder write FEditorView.DesignerZOrder;
    /// <summary>Strg+Bild auf/ab im Designer (#749, designer.zOrder.shortcuts).</summary>
    property DesignerZOrderShortcuts: Boolean read FEditorView.DesignerZOrderShortcuts
      write FEditorView.DesignerZOrderShortcuts;
    /// <summary>Container-Vorfahren im Stapel (#749, designer.zOrder.includeParents).</summary>
    property DesignerZOrderIncludeParents: Boolean read FEditorView.DesignerZOrderIncludeParents
      write FEditorView.DesignerZOrderIncludeParents;
    /// <summary>Format-Pinsel (#726, designer.propertyPainter).</summary>
    property DesignerPropertyPainter: Boolean read FEditorView.DesignerPropertyPainter
      write FEditorView.DesignerPropertyPainter;
    /// <summary>Vorausgewählte Gruppen (#726, designer.propertyPainter.defaultGroups).</summary>
    property DesignerPropertyPainterDefaultGroups: string read FEditorView.DesignerPropertyPainterDefaultGroups
      write FEditorView.DesignerPropertyPainterDefaultGroups;
    /// <summary>Häkchen je Quellklasse merken (#726, designer.propertyPainter.rememberPerClass).</summary>
    property DesignerPropertyPainterRememberPerClass: Boolean read FEditorView.DesignerPropertyPainterRememberPerClass
      write FEditorView.DesignerPropertyPainterRememberPerClass;
    /// <summary>Anchors vorschlagen (#727, designer.suggestAnchors).</summary>
    property DesignerSuggestAnchors: Boolean read FEditorView.DesignerSuggestAnchors
      write FEditorView.DesignerSuggestAnchors;
    /// <summary>Abstand, bis zu dem eine Komponente am Rand liegt (#727,
    /// designer.suggestAnchors.edgeDistance).</summary>
    property DesignerSuggestAnchorsEdgeDistance: Integer read FEditorView.DesignerSuggestAnchorsEdgeDistance
      write FEditorView.DesignerSuggestAnchorsEdgeDistance;
    /// <summary>Gesetzte Anchors nicht überschreiben (#727, designer.suggestAnchors.keepExisting).</summary>
    property DesignerSuggestAnchorsKeepExisting: Boolean read FEditorView.DesignerSuggestAnchorsKeepExisting
      write FEditorView.DesignerSuggestAnchorsKeepExisting;
    /// <summary>Füllende Klassen mit allen vier Anchors (#727, designer.suggestAnchors.fillClasses).</summary>
    property DesignerSuggestAnchorsFillClasses: string read FEditorView.DesignerSuggestAnchorsFillClasses
      write FEditorView.DesignerSuggestAnchorsFillClasses;
    /// <summary>Texte des Formulars als Tabelle (#728, designer.textTable).</summary>
    property DesignerTextTable: Boolean read FEditorView.DesignerTextTable write FEditorView.DesignerTextTable;
    /// <summary>Aktive Hinweise der Texttabelle (#728, designer.textTable.checks).</summary>
    property DesignerTextTableChecks: string read FEditorView.DesignerTextTableChecks
      write FEditorView.DesignerTextTableChecks;
    /// <summary>Eigene Synonymgruppen (#728, designer.textTable.synonyms).</summary>
    property DesignerTextTableSynonyms: string read FEditorView.DesignerTextTableSynonyms
      write FEditorView.DesignerTextTableSynonyms;
    /// <summary>Nicht erfasste Eigenschaften (#728, designer.textTable.excludeProperties).</summary>
    property DesignerTextTableExcludeProperties: string read FEditorView.DesignerTextTableExcludeProperties
      write FEditorView.DesignerTextTableExcludeProperties;
    /// <summary>Label und Eingabefeld als Paar (#729, designer.labelPairs).</summary>
    property DesignerLabelPairs: Boolean read FEditorView.DesignerLabelPairs write FEditorView.DesignerLabelPairs;
    /// <summary>Label auf die Textgrundlinie des Felds rücken (#729, designer.labelPairs.baseline).</summary>
    property DesignerLabelPairsBaseline: Boolean read FEditorView.DesignerLabelPairsBaseline
      write FEditorView.DesignerLabelPairsBaseline;
    /// <summary>Leeres FocusControl auf das Feld setzen (#729, designer.labelPairs.focusControl).</summary>
    property DesignerLabelPairsFocusControl: Boolean read FEditorView.DesignerLabelPairsFocusControl
      write FEditorView.DesignerLabelPairsFocusControl;
    /// <summary>Label mit dem Feld verschieben (#729, designer.labelPairs.moveTogether).</summary>
    property DesignerLabelPairsMoveTogether: Boolean read FEditorView.DesignerLabelPairsMoveTogether
      write FEditorView.DesignerLabelPairsMoveTogether;
    /// <summary>Größter Abstand für ein Paar (#729, designer.labelPairs.pairDistance).</summary>
    property DesignerLabelPairsPairDistance: Integer read FEditorView.DesignerLabelPairsPairDistance
      write FEditorView.DesignerLabelPairsPairDistance;
    /// <summary>Lage neuer Labels: cLabelLeft oder cLabelAbove (#729, designer.labelPairs.newLabelPosition).</summary>
    property DesignerLabelPairsNewLabelPosition: string read FEditorView.DesignerLabelPairsNewLabelPosition
      write FEditorView.DesignerLabelPairsNewLabelPosition;
    /// <summary>Abkürzungen in eigener Schreibweise (#729, designer.labelPairs.abbreviations).</summary>
    property DesignerLabelPairsAbbreviations: string read FEditorView.DesignerLabelPairsAbbreviations
      write FEditorView.DesignerLabelPairsAbbreviations;
    /// <summary>Als Formularraster anordnen (#731, designer.arrangeForm).</summary>
    property DesignerArrangeForm: Boolean read FEditorView.DesignerArrangeForm write FEditorView.DesignerArrangeForm;
    /// <summary>Abstand zwischen den Zeilen (#731, designer.arrangeForm.rowGap).</summary>
    property DesignerArrangeFormRowGap: Integer read FEditorView.DesignerArrangeFormRowGap
      write FEditorView.DesignerArrangeFormRowGap;
    /// <summary>Abstand zwischen Label und Feld (#731, designer.arrangeForm.labelGap).</summary>
    property DesignerArrangeFormLabelGap: Integer read FEditorView.DesignerArrangeFormLabelGap
      write FEditorView.DesignerArrangeFormLabelGap;
    /// <summary>Lage der Labels: cGridLabelLeft … (#731, designer.arrangeForm.labelAlign).</summary>
    property DesignerArrangeFormLabelAlign: string read FEditorView.DesignerArrangeFormLabelAlign
      write FEditorView.DesignerArrangeFormLabelAlign;
    /// <summary>Einzelne Felder gleich breit (#731, designer.arrangeForm.equalFieldWidth).</summary>
    property DesignerArrangeFormEqualFieldWidth: Boolean read FEditorView.DesignerArrangeFormEqualFieldWidth
      write FEditorView.DesignerArrangeFormEqualFieldWidth;
    /// <summary>Zwei Paare je Zeile (#731, designer.arrangeForm.twoPerRow).</summary>
    property DesignerArrangeFormTwoPerRow: Boolean read FEditorView.DesignerArrangeFormTwoPerRow
      write FEditorView.DesignerArrangeFormTwoPerRow;
    /// <summary>TabOrder nach dem Anordnen setzen (#731, designer.arrangeForm.setTabOrder).</summary>
    property DesignerArrangeFormSetTabOrder: Boolean read FEditorView.DesignerArrangeFormSetTabOrder
      write FEditorView.DesignerArrangeFormSetTabOrder;
    /// <summary>Einpacken in Container und Container auflösen (#733, designer.wrapInContainer).</summary>
    property DesignerWrapInContainer: Boolean read FEditorView.DesignerWrapInContainer
      write FEditorView.DesignerWrapInContainer;
    /// <summary>Innenrand des neuen Containers (#733, designer.wrapInContainer.padding).</summary>
    property DesignerWrapInContainerPadding: Integer read FEditorView.DesignerWrapInContainerPadding
      write FEditorView.DesignerWrapInContainerPadding;
    /// <summary>Vorgabeklasse im Menü (#733, designer.wrapInContainer.defaultClass).</summary>
    property DesignerWrapInContainerDefaultClass: string read FEditorView.DesignerWrapInContainerDefaultClass
      write FEditorView.DesignerWrapInContainerDefaultClass;
    /// <summary>Eigene Containerklassen, Komma-Liste (#733, designer.wrapInContainer.classes).</summary>
    property DesignerWrapInContainerClasses: string read FEditorView.DesignerWrapInContainerClasses
      write FEditorView.DesignerWrapInContainerClasses;
    /// <summary>Schriften und Farben vereinheitlichen (#741, designer.fontsColors).</summary>
    property DesignerFontsColors: Boolean read FEditorView.DesignerFontsColors write FEditorView.DesignerFontsColors;
    /// <summary>Beim Ersetzen wieder ParentFont/ParentColor setzen (#741,
    /// designer.fontsColors.restoreParent).</summary>
    property DesignerFontsColorsRestoreParent: Boolean read FEditorView.DesignerFontsColorsRestoreParent
      write FEditorView.DesignerFontsColorsRestoreParent;
    /// <summary>Nicht aufgeführte Farben, Komma-Liste (#741, designer.fontsColors.ignoreColors).</summary>
    property DesignerFontsColorsIgnoreColors: string read FEditorView.DesignerFontsColorsIgnoreColors
      write FEditorView.DesignerFontsColorsIgnoreColors;
    /// <summary>Gruppen ohne Container (#744, designer.groups).</summary>
    property DesignerGroups: Boolean read FEditorView.DesignerGroups write FEditorView.DesignerGroups;
    /// <summary>Einzelnes Mitglied: cDesignerGroupsAltClick oder ...DoubleClick (#744,
    /// designer.groups.memberClick).</summary>
    property DesignerGroupsMemberClick: string read FEditorView.DesignerGroupsMemberClick
      write FEditorView.DesignerGroupsMemberClick;
    /// <summary>Ablage: cDesignerSetsLocal oder cDesignerSetsShared (#744, designer.groups.storage).</summary>
    property DesignerGroupsStorage: string read FEditorView.DesignerGroupsStorage
      write FEditorView.DesignerGroupsStorage;
    /// <summary>Beschriftung direkt im Designer bearbeiten (#748, designer.inlineCaption).</summary>
    property DesignerInlineCaption: Boolean read FEditorView.DesignerInlineCaption
      write FEditorView.DesignerInlineCaption;
    /// <summary>Langsamer Doppelklick öffnet die Bearbeitung (#748, designer.inlineCaption.slowDoubleClick).</summary>
    property DesignerInlineCaptionSlowDoubleClick: Boolean read FEditorView.DesignerInlineCaptionSlowDoubleClick
      write FEditorView.DesignerInlineCaptionSlowDoubleClick;
    /// <summary>Breite nach dem Übernehmen anpassen (#748, designer.inlineCaption.autoWidth).</summary>
    property DesignerInlineCaptionAutoWidth: Boolean read FEditorView.DesignerInlineCaptionAutoWidth
      write FEditorView.DesignerInlineCaptionAutoWidth;
    /// <summary>Taste als TShortCut, 0 = keine (#748, designer.inlineCaption.key).</summary>
    property DesignerInlineCaptionKey: Integer read FEditorView.DesignerInlineCaptionKey
      write FEditorView.DesignerInlineCaptionKey;
    /// <summary>Eigene Zuordnung Klasse=Eigenschaft (#748, designer.inlineCaption.properties).</summary>
    property DesignerInlineCaptionProperties: string read FEditorView.DesignerInlineCaptionProperties
      write FEditorView.DesignerInlineCaptionProperties;
    /// <summary>Abstandsgriffe bei Mehrfachauswahl (#734, designer.gapHandles).</summary>
    property DesignerGapHandles: Boolean read FEditorView.DesignerGapHandles write FEditorView.DesignerGapHandles;
    /// <summary>Rastwerte beim Ziehen, durch Komma getrennt (#734, designer.gapHandles.snapValues).</summary>
    property DesignerGapHandlesSnapValues: string read FEditorView.DesignerGapHandlesSnapValues
      write FEditorView.DesignerGapHandlesSnapValues;
    /// <summary>Fester Punkt: cGapAnchorCenter, cGapAnchorFirst oder cGapAnchorLast (#734,
    /// designer.gapHandles.anchor).</summary>
    property DesignerGapHandlesAnchor: string read FEditorView.DesignerGapHandlesAnchor
      write FEditorView.DesignerGapHandlesAnchor;
    /// <summary>Gemeinsame Größengriffe bei Mehrfachauswahl (#737, designer.multiResize).</summary>
    property DesignerMultiResize: Boolean read FEditorView.DesignerMultiResize write FEditorView.DesignerMultiResize;
    /// <summary>cResizeModeDelta oder cResizeModeAlign (#737, designer.multiResize.mode).</summary>
    property DesignerMultiResizeMode: string read FEditorView.DesignerMultiResizeMode
      write FEditorView.DesignerMultiResizeMode;
    /// <summary>Eigene Griffe auch links und oben (#737, designer.multiResize.leftTopHandles).</summary>
    property DesignerMultiResizeLeftTopHandles: Boolean read FEditorView.DesignerMultiResizeLeftTopHandles
      write FEditorView.DesignerMultiResizeLeftTopHandles;
    /// <summary>Schnellleiste über einer Mehrfachauswahl (#735, designer.selectionBar).</summary>
    property DesignerSelectionBar: Boolean read FEditorView.DesignerSelectionBar write FEditorView.DesignerSelectionBar;
    /// <summary>cSelectionBarAuto oder cSelectionBarShortcut (#735, designer.selectionBar.mode).</summary>
    property DesignerSelectionBarMode: string read FEditorView.DesignerSelectionBarMode
      write FEditorView.DesignerSelectionBarMode;
    /// <summary>Verzögerung bis zum Einblenden in ms (#735, designer.selectionBar.delayMs).</summary>
    property DesignerSelectionBarDelayMs: Integer read FEditorView.DesignerSelectionBarDelayMs
      write FEditorView.DesignerSelectionBarDelayMs;
    /// <summary>Knöpfe und Reihenfolge (#735, designer.selectionBar.items).</summary>
    property DesignerSelectionBarItems: string read FEditorView.DesignerSelectionBarItems
      write FEditorView.DesignerSelectionBarItems;
    /// <summary>Taste zum Einblenden im Modus shortcut (#735, designer.selectionBar.key).</summary>
    property DesignerSelectionBarKey: Integer read FEditorView.DesignerSelectionBarKey
      write FEditorView.DesignerSelectionBarKey;
    /// <summary>Lupe für den Designer (#743, designer.magnifier).</summary>
    property DesignerMagnifier: Boolean read FEditorView.DesignerMagnifier write FEditorView.DesignerMagnifier;
    /// <summary>Vergrößerung beim Öffnen: 2, 4 oder 8 (#743, designer.magnifier.zoom).</summary>
    property DesignerMagnifierZoom: Integer read FEditorView.DesignerMagnifierZoom
      write FEditorView.DesignerMagnifierZoom;
    /// <summary>Pixelraster ab 4× (#743, designer.magnifier.grid).</summary>
    property DesignerMagnifierGrid: Boolean read FEditorView.DesignerMagnifierGrid
      write FEditorView.DesignerMagnifierGrid;
    /// <summary>Kanten der Auswahl und Nachbarn einzeichnen (#743, designer.magnifier.edges).</summary>
    property DesignerMagnifierEdges: Boolean read FEditorView.DesignerMagnifierEdges
      write FEditorView.DesignerMagnifierEdges;
    /// <summary>Taste zum Öffnen und Einfrieren (#743, designer.magnifier.key).</summary>
    property DesignerMagnifierKey: Integer read FEditorView.DesignerMagnifierKey
      write FEditorView.DesignerMagnifierKey;
    /// <summary>Rückgängig im Designer über Formular-Stände (#1887, designer.undo, experimentell).</summary>
    property DesignerUndo: Boolean read FEditorView.DesignerUndo write FEditorView.DesignerUndo;
    /// <summary>Höchstzahl der Schritte je Formular (#1887, designer.undoSteps).</summary>
    property DesignerUndoSteps: Integer read FEditorView.DesignerUndoSteps write FEditorView.DesignerUndoSteps;
    /// <summary>Schnelle Lesezeichen, nummeriert und unnummeriert (#1104, bookmarks.quick); Hauptschalter.</summary>
    property QuickBookmarks: Boolean read FBookmarks.QuickBookmarks write FBookmarks.QuickBookmarks;
    /// <summary>Spalte links der Zeilennummern mit den Markern (#1104, bookmarks.quick.gutter).</summary>
    property QuickBookmarksGutter: Boolean read FBookmarks.QuickBookmarksGutter write FBookmarks.QuickBookmarksGutter;
    /// <summary>Linksklick in die Spalte setzt und entfernt Lesezeichen (#1104, bookmarks.quick.gutterClick).
    /// </summary>
    property QuickBookmarksGutterClick: Boolean read FBookmarks.QuickBookmarksGutterClick
      write FBookmarks.QuickBookmarksGutterClick;
    /// <summary>Tasten für Nummern 1–9 von der IDE übernehmen (#1104, bookmarks.quick.numberedKeys).</summary>
    property QuickBookmarksNumberedKeys: Boolean read FBookmarks.QuickBookmarksNumberedKeys
      write FBookmarks.QuickBookmarksNumberedKeys;
    /// <summary>Taste für unnummerierte Lesezeichen (#1104, bookmarks.quick.key); 0 = keine.</summary>
    property QuickBookmarkKey: Integer read FBookmarks.QuickBookmarkKey write FBookmarks.QuickBookmarkKey;
    /// <summary>Vorrang für QuickBookmarkKey vor der Faltung der IDE (#1104, bookmarks.quick.keyPriority).</summary>
    property QuickBookmarkKeyPriority: Boolean read FKeyPriorities.QuickBookmarkKeyPriority
      write FKeyPriorities.QuickBookmarkKeyPriority;
    /// <summary>Wartezeit in ms auf den zweiten Faltungsakkordteil, 0 bis MaxQuickChordWait; 0 = die Taste bleibt
    /// bei der IDE (#1104, bookmarks.quick.chordWait).</summary>
    property QuickBookmarkChordWait: Integer read FBookmarks.QuickBookmarkChordWait
      write FBookmarks.QuickBookmarkChordWait;
    /// <summary>Taste für „Lesezeichen 1 setzen“; 2–9 mit denselben Umschalttasten (#1104,
    /// bookmarks.quick.setKey); 0 = keine.</summary>
    property QuickBookmarkSetKey: Integer read FNavigationKeys.QuickBookmarkSetKey
      write FNavigationKeys.QuickBookmarkSetKey;
    /// <summary>Vorrang vor „Lesezeichen umschalten“ der IDE (#1104, bookmarks.quick.setKeyPriority).</summary>
    property QuickBookmarkSetKeyPriority: Boolean read FKeyPriorities.QuickBookmarkSetKeyPriority
      write FKeyPriorities.QuickBookmarkSetKeyPriority;
    /// <summary>Taste für „Zu Lesezeichen 1 springen“; 2–9 mit denselben Umschalttasten (#1104,
    /// bookmarks.quick.jumpKey); 0 = keine.</summary>
    property QuickBookmarkJumpKey: Integer read FNavigationKeys.QuickBookmarkJumpKey
      write FNavigationKeys.QuickBookmarkJumpKey;
    /// <summary>Vorrang vor „Zu Lesezeichen springen“ der IDE (#1104, bookmarks.quick.jumpKeyPriority).</summary>
    property QuickBookmarkJumpKeyPriority: Boolean read FKeyPriorities.QuickBookmarkJumpKeyPriority
      write FKeyPriorities.QuickBookmarkJumpKeyPriority;
    /// <summary>Sprungbereich von Strg+1…9: project oder file (#1104, bookmarks.quick.scope).</summary>
    property QuickBookmarksScope: string read FBookmarks.QuickBookmarksScope write FBookmarks.QuickBookmarksScope;
    /// <summary>Vorhandene IDE-Lesezeichen 1–9 übernehmen und dort entfernen (#1104, bookmarks.quick.importIde).
    /// </summary>
    property QuickBookmarksImportIde: Boolean read FBookmarks.QuickBookmarksImportIde
      write FBookmarks.QuickBookmarksImportIde;
    /// <summary>Taste „Nächstes Lesezeichen“ (#1104, keys.nextBookmark); 0 = keine.</summary>
    property NextBookmarkKey: Integer read FNavigationKeys.NextBookmarkKey write FNavigationKeys.NextBookmarkKey;
    /// <summary>Taste „Voriges Lesezeichen“ (#1104, keys.previousBookmark); 0 = keine.</summary>
    property PreviousBookmarkKey: Integer read FNavigationKeys.PreviousBookmarkKey
      write FNavigationKeys.PreviousBookmarkKey;
    /// <summary>Stellen einer Lesezeichengruppe abhaken, an denen der Suchtext nicht mehr steht (#2557,
    /// bookmarks.groups.autoDone).</summary>
    property BookmarkGroupsAutoDone: Boolean read FBookmarks.BookmarkGroupsAutoDone
      write FBookmarks.BookmarkGroupsAutoDone;
    /// <summary>Taste „Nächstes offenes Lesezeichen der Gruppe“ (#2557, keys.bookmarks.nextOpen); 0 = keine.</summary>
    property BookmarkNextOpenKey: Integer read FNavigationKeys.BookmarkNextOpenKey
      write FNavigationKeys.BookmarkNextOpenKey;
    /// <summary>Ortsstapel: Stellen merken und gezielt zurückkehren (#2563, navHistory.placeStack).</summary>
    property PlaceStack: Boolean read FBookmarks.PlaceStack write FBookmarks.PlaceStack;
    /// <summary>Erinnerungen an Notizen zu einem Datum oder einer Bedingung (#2553, notes.reminders).</summary>
    property NoteReminders: Boolean read FBookmarks.NoteReminders write FBookmarks.NoteReminders;
    /// <summary>Notiz nach dem Weitergeben als TODO, Issue oder Kommentar behalten (#3336, notes.keepAfterHandoff).
    /// </summary>
    property NotesKeepAfterHandoff: Boolean read FBookmarks.NotesKeepAfterHandoff
      write FBookmarks.NotesKeepAfterHandoff;
    /// <summary>Codevorschau beim Überfahren von Lesezeichen und Notizen (#2560, bookmarks.hoverPreview).</summary>
    property BookmarksHoverPreview: Boolean read FBookmarks.BookmarksHoverPreview
      write FBookmarks.BookmarksHoverPreview;
    /// <summary>Code-Rundgänge (#2551, bookmarks.tours).</summary>
    property BookmarksTours: Boolean read FBookmarks.BookmarksTours write FBookmarks.BookmarksTours;
    /// <summary>Tasten des Ortsstapels „Stelle merken“ und „Zur gemerkten Stelle zurück“ (#2563,
    /// keys.placeStack.push/pop); 0 = keine.</summary>
    property PlaceStackPushKey: Integer read FNavigationKeys.PlaceStackPushKey
      write FNavigationKeys.PlaceStackPushKey;
    /// <summary>Tasten des Ortsstapels „Stelle merken“ und „Zur gemerkten Stelle zurück“ (#2563,
    /// keys.placeStack.push/pop); 0 = keine.</summary>
    property PlaceStackPopKey: Integer read FNavigationKeys.PlaceStackPopKey write FNavigationKeys.PlaceStackPopKey;
    /// <summary>Mitlaufender Kopf (#506, editor.stickyScroll, experimentell).</summary>
    property StickyScroll: Boolean read FStickyScroll.StickyScroll write FStickyScroll.StickyScroll;
    /// <summary>Höchstzahl seiner Zeilen, MinStickyLines bis MaxStickyLines (#506,
    /// editor.stickyScrollMaxLines).</summary>
    property StickyScrollMaxLines: Integer read FStickyScroll.StickyScrollMaxLines
      write FStickyScroll.StickyScrollMaxLines;
    /// <summary>Was der Kopf zeigt (editor.stickyScrollTypes, …Routines): Klassen/Records und Routinen der
    /// Gliederung.</summary>
    property StickyScrollTypes: Boolean read FStickyScroll.StickyScrollTypes write FStickyScroll.StickyScrollTypes;
    /// <summary>Was der Kopf zeigt (editor.stickyScrollTypes, …Routines): Klassen/Records und Routinen der
    /// Gliederung.</summary>
    property StickyScrollRoutines: Boolean read FStickyScroll.StickyScrollRoutines
      write FStickyScroll.StickyScrollRoutines;
    /// <summary>Große if/else-Blöcke im Kopf (#1230, editor.stickyScrollBlocks).</summary>
    property StickyScrollBlocks: Boolean read FStickyScroll.StickyScrollBlocks write FStickyScroll.StickyScrollBlocks;
    /// <summary>Weitere große Anweisungsblöcke im Kopf: for/while/repeat, try, case, with
    /// (editor.stickyScrollLoops, …Try, …Case, …With).</summary>
    property StickyScrollLoops: Boolean read FStickyScroll.StickyScrollLoops write FStickyScroll.StickyScrollLoops;
    /// <summary>Weitere große Anweisungsblöcke im Kopf: for/while/repeat, try, case, with
    /// (editor.stickyScrollLoops, …Try, …Case, …With).</summary>
    property StickyScrollTry: Boolean read FStickyScroll.StickyScrollTry write FStickyScroll.StickyScrollTry;
    /// <summary>Weitere große Anweisungsblöcke im Kopf: for/while/repeat, try, case, with
    /// (editor.stickyScrollLoops, …Try, …Case, …With).</summary>
    property StickyScrollCase: Boolean read FStickyScroll.StickyScrollCase write FStickyScroll.StickyScrollCase;
    /// <summary>Weitere große Anweisungsblöcke im Kopf: for/while/repeat, try, case, with
    /// (editor.stickyScrollLoops, …Try, …Case, …With).</summary>
    property StickyScrollWith: Boolean read FStickyScroll.StickyScrollWith write FStickyScroll.StickyScrollWith;
    /// <summary>Mindestlänge solcher Blöcke in Zeilen, MinStickyBlockLines bis MaxStickyBlockLines (#1230,
    /// editor.stickyScrollBlockMinLines).</summary>
    property StickyScrollBlockMinLines: Integer read FStickyScroll.StickyScrollBlockMinLines
      write FStickyScroll.StickyScrollBlockMinLines;
    /// <summary>Minimap neben der Scrollleiste (#873, editor.minimap, experimentell).</summary>
    property Minimap: Boolean read FEditorView.Minimap write FEditorView.Minimap;
    /// <summary>Darstellung: blocks oder characters (#873, editor.minimap.render).</summary>
    property MinimapRender: string read FEditorView.MinimapRender write FEditorView.MinimapRender;
    /// <summary>Breite in Pixeln bei 96 DPI, MinMinimapWidth bis MaxMinimapWidth (#873).</summary>
    property MinimapWidth: Integer read FEditorView.MinimapWidth write FEditorView.MinimapWidth;
    /// <summary>Maßstab 1 bis 3, Pixel je Zeile = 2 × Maßstab (#873).</summary>
    property MinimapScale: Integer read FEditorView.MinimapScale write FEditorView.MinimapScale;
    /// <summary>Höchste gezeigte Spalte (#873).</summary>
    property MinimapMaxColumn: Integer read FEditorView.MinimapMaxColumn write FEditorView.MinimapMaxColumn;
    /// <summary>Seite: right oder left (#873).</summary>
    property MinimapSide: string read FEditorView.MinimapSide write FEditorView.MinimapSide;
    /// <summary>Schieber: always oder mouseover (#873).</summary>
    property MinimapShowSlider: string read FEditorView.MinimapShowSlider write FEditorView.MinimapShowSlider;
    /// <summary>Überschriften für Klassen und Methoden (#873).</summary>
    property MinimapSectionHeaders: Boolean read FEditorView.MinimapSectionHeaders
      write FEditorView.MinimapSectionHeaders;
    /// <summary>Aktuelle Methode hinterlegen (#873).</summary>
    property MinimapHighlightMethod: Boolean read FEditorView.MinimapHighlightMethod
      write FEditorView.MinimapHighlightMethod;
    /// <summary>Marken zeigen: Fehler, Suchtreffer, Git-Änderungen (#873).</summary>
    property MinimapMarkers: Boolean read FEditorView.MinimapMarkers write FEditorView.MinimapMarkers;
    /// <summary>Klick springt an die Stelle; sonst scrollt er nur (#873).</summary>
    property MinimapClickJumps: Boolean read FEditorView.MinimapClickJumps write FEditorView.MinimapClickJumps;
    /// <summary>Gegenstück rechts neben (right) oder unter (bottom) dem Editor (#2564,
    /// editor.counterpartView.position).</summary>
    property CounterpartPosition: string read FEditorView.CounterpartPosition write FEditorView.CounterpartPosition;
    /// <summary>Breite bzw. Höhe des Gegenstücks in Prozent des Editors (#2564, editor.counterpartView.width).
    /// </summary>
    property CounterpartWidth: Integer read FEditorView.CounterpartWidth write FEditorView.CounterpartWidth;
    /// <summary>Hinweis „IDE-Minimap ist auch sichtbar“ schon gezeigt (#873, interner Zustand).</summary>
    property MinimapNoticeShown: Boolean read FEditorView.MinimapNoticeShown write FEditorView.MinimapNoticeShown;
    /// <summary>Kürzel „Brotkrumenleiste“ (#590, keys.breadcrumbs); Vorgabe Strg+Umschalt+Punkt.</summary>
    property BreadcrumbsKey: Integer read FNavigationKeys.BreadcrumbsKey write FNavigationKeys.BreadcrumbsKey;
    /// <summary>„Neue Zeile am Ende des Abschnitts“ (#1768, keys.sectionAppend): leere Zeile hinter dem letzten
    /// Mitglied des Sichtbarkeitsabschnitts am Cursor; 0 = keine (Vorgabe).</summary>
    property SectionAppendKey: Integer read FNavigationKeys.SectionAppendKey write FNavigationKeys.SectionAppendKey;
    /// <summary>Änderungsmarken in der Rinne (#507, editor.gitGutter).</summary>
    property GitGutter: Boolean read FEditorTyping.GitGutter write FEditorTyping.GitGutter;
    /// <summary>Vergleichsbasis der Änderungsmarken (#898, editor.gitGutter.base).</summary>
    property GitGutterBase: string read FEditorTyping.GitGutterBase write FEditorTyping.GitGutterBase;
    /// <summary>Blöcke der Änderungsmarken beiseitelegen (#898, editor.shelveHunks).</summary>
    property ShelveHunks: Boolean read FEditorTyping.ShelveHunks write FEditorTyping.ShelveHunks;
    /// <summary>Alter Stand einer Änderung über dem Code (#898, editor.gitInlineDiff).</summary>
    property GitInlineDiff: Boolean read FEditorTyping.GitInlineDiff write FEditorTyping.GitInlineDiff;
    /// <summary>Einzelne Blöcke stagen (#898, editor.gitStageHunks).</summary>
    property GitStageHunks: Boolean read FEditorTyping.GitStageHunks write FEditorTyping.GitStageHunks;
    /// <summary>Zeilenhistorie am Ende der Cursorzeile (#507, editor.gitBlame).</summary>
    property GitBlame: Boolean read FEditorTyping.GitBlame write FEditorTyping.GitBlame;
    /// <summary>Atlas-Spalte in der Zeilenleiste (#768, editor.gutterColumn).</summary>
    property GutterColumn: Boolean read FEditorView.GutterColumn write FEditorView.GutterColumn;
    /// <summary>Problemsymbole in der Spalte (#768, editor.gutterColumn.problems).</summary>
    property GutterColumnProblems: Boolean read FEditorView.GutterColumnProblems write FEditorView.GutterColumnProblems;
    /// <summary>Glühbirne für Code-Aktionen der Cursorzeile (#768, editor.gutterColumn.codeActions).</summary>
    property GutterColumnCodeActions: Boolean read FEditorView.GutterColumnCodeActions
      write FEditorView.GutterColumnCodeActions;
    /// <summary>„überschreibt“/„wird überschrieben“ an Methoden (#768, editor.gutterColumn.overrides).</summary>
    property GutterColumnOverrides: Boolean read FEditorView.GutterColumnOverrides
      write FEditorView.GutterColumnOverrides;
    /// <summary>Gleichen Text wie die Markierung hervorheben (#709, highlight.selectionMatches).</summary>
    property SelectionMatches: Boolean read FHighlighting.SelectionMatches write FHighlighting.SelectionMatches;
    /// <summary>Mindestlänge der Markierung, MinMinLength bis MaxMinLength von TAtlasSelectionMatches (#709).
    /// </summary>
    property SelectionMatchesMinLength: Integer read FHighlighting.SelectionMatchesMinLength
      write FHighlighting.SelectionMatchesMinLength;
    /// <summary>Groß-/Kleinschreibung beachten (#709).</summary>
    property SelectionMatchesCaseSensitive: Boolean read FHighlighting.SelectionMatchesCaseSensitive
      write FHighlighting.SelectionMatchesCaseSensitive;
    /// <summary>Nur ganze Wörter (#709).</summary>
    property SelectionMatchesWholeWord: Boolean read FHighlighting.SelectionMatchesWholeWord
      write FHighlighting.SelectionMatchesWholeWord;
    /// <summary>F3/Umschalt+F3 springt zwischen den Treffern, solange die Markierung steht (#709).</summary>
    property SelectionMatchesNavigateF3: Boolean read FHighlighting.SelectionMatchesNavigateF3
      write FHighlighting.SelectionMatchesNavigateF3;
    /// <summary>Höchstzahl der Treffer (#709).</summary>
    property SelectionMatchesMaxMatches: Integer read FHighlighting.SelectionMatchesMaxMatches
      write FHighlighting.SelectionMatchesMaxMatches;
    /// <summary>Austrittspunkte hervorheben (#698, editor.exitPoints).</summary>
    property ExitPoints: Boolean read FHighlighting.ExitPoints write FHighlighting.ExitPoints;
    /// <summary>Auf except bzw. on die auslösenden Aufrufe zeigen (#698).</summary>
    property ExitPointsExceptions: Boolean read FHighlighting.ExitPointsExceptions
      write FHighlighting.ExitPointsExceptions;
    /// <summary>Auf Break bzw. Continue die Schleife zeigen (#698).</summary>
    property ExitPointsLoops: Boolean read FHighlighting.ExitPointsLoops write FHighlighting.ExitPointsLoops;
    /// <summary>Marke mit der Anzahl am Routinenkopf (#698).</summary>
    property ExitPointsBadge: Boolean read FHighlighting.ExitPointsBadge write FHighlighting.ExitPointsBadge;
    /// <summary>Neu zugewiesene Variablen unterstreichen (#712, highlight.reassigned).</summary>
    property Reassigned: Boolean read FHighlighting.Reassigned write FHighlighting.Reassigned;
    /// <summary>Arten, kommagetrennt: locals, loopVars, valueParams, varParams, fields (#712), siehe
    /// TAtlasReassignedNames.</summary>
    property ReassignedTargets: string read FHighlighting.ReassignedTargets write FHighlighting.ReassignedTargets;
    /// <summary>Linie: dotted, solid oder wavy (#712).</summary>
    property ReassignedStyle: string read FHighlighting.ReassignedStyle write FHighlighting.ReassignedStyle;
    /// <summary>Farbe: theme oder #RRGGBB (#712).</summary>
    property ReassignedColor: string read FHighlighting.ReassignedColor write FHighlighting.ReassignedColor;
    /// <summary>Blockkommentar umschalten (#703, keys.toggleBlockComment); aus = Kürzel frei.</summary>
    property ToggleBlockComment: Boolean read FEditingKeys.ToggleBlockComment write FEditingKeys.ToggleBlockComment;
    /// <summary>Kürzel „Blockkommentar umschalten“ (#703); Vorgabe Umschalt+Alt+A.</summary>
    property ToggleBlockCommentKey: Integer read FEditingKeys.ToggleBlockCommentKey
      write FEditingKeys.ToggleBlockCommentKey;
    /// <summary>Bevorzugte Form: "braces" ({ }) oder "parens" ((* *)) (#703).</summary>
    property ToggleBlockCommentStyle: string read FEditingKeys.ToggleBlockCommentStyle
      write FEditingKeys.ToggleBlockCommentStyle;
    /// <summary>Wenn } und *) vorkommen: "lineComments" (// je Zeile) oder "refuse" (#703).</summary>
    property ToggleBlockCommentFallback: string read FEditingKeys.ToggleBlockCommentFallback
      write FEditingKeys.ToggleBlockCommentFallback;
    /// <summary>Mehrzeilig: Kommentarzeichen in eigene Zeilen (#703).</summary>
    property ToggleBlockCommentOwnLines: Boolean read FEditingKeys.ToggleBlockCommentOwnLines
      write FEditingKeys.ToggleBlockCommentOwnLines;
    /// <summary>Ohne Markierung: "statement" (Anweisung) oder "line" (Zeile) (#703).</summary>
    property ToggleBlockCommentWithoutSelection: string read FEditingKeys.ToggleBlockCommentWithoutSelection
      write FEditingKeys.ToggleBlockCommentWithoutSelection;
    /// <summary>Neue Zeile ober- oder unterhalb (#700, keys.newLineAround); aus = Tasten frei.</summary>
    property NewLineAround: Boolean read FEditingKeys.NewLineAround write FEditingKeys.NewLineAround;
    /// <summary>Kürzel „Neue Zeile darunter“ (#700); Vorgabe Umschalt+Enter.</summary>
    property NewLineBelowKey: Integer read FEditingKeys.NewLineBelowKey write FEditingKeys.NewLineBelowKey;
    /// <summary>Kürzel „Neue Zeile darüber“ (#700); Vorgabe Strg+Alt+Enter.</summary>
    property NewLineAboveKey: Integer read FEditingKeys.NewLineAboveKey write FEditingKeys.NewLineAboveKey;
    /// <summary>Mehrzeilige Anweisungen als Ganzes: Bezug ist ihr Ende bzw. Anfang (#700).</summary>
    property NewLineAroundStatementAware: Boolean read FEditingKeys.NewLineAroundStatementAware
      write FEditingKeys.NewLineAroundStatementAware;
    /// <summary>Umschließung entfernen (#657, keys.unwrap): Kürzel und Liste; aus = Kürzel frei, kein
    /// Menüeintrag.</summary>
    property Unwrap: Boolean read FEditingKeys.Unwrap write FEditingKeys.Unwrap;
    /// <summary>Kürzel „Umschließung entfernen“ (#657); Vorgabe Strg+Umschalt+Entf.</summary>
    property UnwrapKey: Integer read FEditingKeys.UnwrapKey write FEditingKeys.UnwrapKey;
    /// <summary>Typ des markierten Ausdrucks (#689, hints.expressionType): Kürzel und Tooltip; aus = Kürzel frei,
    /// kein Menüeintrag.</summary>
    property ExpressionType: Boolean read FEditorInsight.ExpressionType write FEditorInsight.ExpressionType;
    /// <summary>Implizite Umwandlungen im Tooltip nennen (#689).</summary>
    property ExpressionTypeConversions: Boolean read FEditorInsight.ExpressionTypeConversions
      write FEditorInsight.ExpressionTypeConversions;
    /// <summary>Wert konstanter Ausdrücke im Tooltip zeigen (#689).</summary>
    property ExpressionTypeConstValue: Boolean read FEditorInsight.ExpressionTypeConstValue
      write FEditorInsight.ExpressionTypeConstValue;
    /// <summary>Ganzzahlige Werte auch hexadezimal und binär (#2561).</summary>
    property ExpressionTypeRadix: Boolean read FEditorInsight.ExpressionTypeRadix
      write FEditorInsight.ExpressionTypeRadix;
    /// <summary>Kürzel „Typ des Ausdrucks“ (#689, keys.expressionType); Vorgabe Strg+Umschalt+T.</summary>
    property ExpressionTypeKey: Integer read FEditingKeys.ExpressionTypeKey write FEditingKeys.ExpressionTypeKey;
    /// <summary>Reihenfolge der Methodenrümpfe (#660, editor.methodPlacement): grouped (Lebenszyklus, Get/Set-Paare,
    /// Überschreibungen, Rest; #1834), declaration oder alphabetical; off schaltet Verschieben und Befehl ab.
    /// </summary>
    property MethodPlacement: string read FEditorTyping.MethodPlacement write FEditorTyping.MethodPlacement;
    /// <summary>Regionen beim Öffnen (#1814, editor.regionFolds): keep, collapse, expand oder off; off schaltet auch
    /// die Befehle „Alle Regionen zu-/aufklappen“ ab.</summary>
    property RegionFolds: string read FEditorTyping.RegionFolds write FEditorTyping.RegionFolds;
    /// <summary>Große Anweisungsblöcke einklappen (#2795, editor.blockFolds): Befehle „Block einklappen“, „Große
    /// Blöcke einklappen“ und „Blöcke aufklappen“.</summary>
    property BlockFolds: Boolean read FEditorTyping.BlockFolds write FEditorTyping.BlockFolds;
    /// <summary>Mindestlänge eines Blocks in Zeilen (#2795, editor.blockFolds.minLines).</summary>
    property BlockFoldsMinLines: Integer read FEditorTyping.BlockFoldsMinLines write FEditorTyping.BlockFoldsMinLines;
    /// <summary>Sicher löschen (#716, keys.safeDelete): Kürzel im Editor; aus = Kürzel frei, kein Menüeintrag
    /// (die Code-Aktion schaltet refactoring.safeDelete).</summary>
    property SafeDelete: Boolean read FEditingKeys.SafeDelete write FEditingKeys.SafeDelete;
    /// <summary>Kürzel „Sicher löschen“ (#716); Vorgabe Alt+Entf.</summary>
    property SafeDeleteKey: Integer read FEditingKeys.SafeDeleteKey write FEditingKeys.SafeDeleteKey;
    /// <summary>Kürzel „Nächste Änderung“ (#507, keys.nextChange); Vorgabe Strg+Alt+Bild↓.</summary>
    property NextChangeKey: Integer read FNavigationKeys.NextChangeKey write FNavigationKeys.NextChangeKey;
    /// <summary>Kürzel „Vorherige Änderung“ (#507, keys.previousChange); Vorgabe Strg+Alt+Bild↑.</summary>
    property PreviousChangeKey: Integer read FNavigationKeys.PreviousChangeKey write FNavigationKeys.PreviousChangeKey;
    /// <summary>Übersichtsleiste an der Scrollleiste (#519, editor.overviewRuler).</summary>
    property OverviewRuler: Boolean read FEditorView.OverviewRuler write FEditorView.OverviewRuler;
    /// <summary>Arten der Übersichtsleiste, kommagetrennt (#519, editor.overviewRulerKinds); siehe
    /// TAtlasOverviewKindNames.</summary>
    property OverviewRulerKinds: string read FEditorView.OverviewRulerKinds write FEditorView.OverviewRulerKinds;
    /// <summary>Sprung zum Gegenstück (#635, keys.jumpToMatch).</summary>
    property JumpToMatch: Boolean read FNavigationKeys.JumpToMatch write FNavigationKeys.JumpToMatch;
    /// <summary>Kürzel „Zum Gegenstück springen“ (#635, keys.jumpToMatchShortcut); Vorgabe Strg+Ü.</summary>
    property JumpToMatchKey: Integer read FNavigationKeys.JumpToMatchKey write FNavigationKeys.JumpToMatchKey;
    /// <summary>Kürzel „Bis zum Gegenstück markieren“ (#635, keys.jumpToMatchSelect); Vorgabe
    /// Strg+Umschalt+Ü.</summary>
    property JumpToMatchSelectKey: Integer read FNavigationKeys.JumpToMatchSelectKey
      write FNavigationKeys.JumpToMatchSelectKey;
    /// <summary>Zeilen und Methoden verschieben und duplizieren (#634, keys.moveLines).</summary>
    property MoveLines: Boolean read FEditingKeys.MoveLines write FEditingKeys.MoveLines;
    /// <summary>Kürzel „Zeilen nach oben verschieben“ (#634, keys.moveLinesUp); Vorgabe Alt+↑.</summary>
    property MoveLinesUpKey: Integer read FEditingKeys.MoveLinesUpKey write FEditingKeys.MoveLinesUpKey;
    /// <summary>Kürzel „Zeilen nach unten verschieben“ (#634, keys.moveLinesDown); Vorgabe Alt+↓.</summary>
    property MoveLinesDownKey: Integer read FEditingKeys.MoveLinesDownKey write FEditingKeys.MoveLinesDownKey;
    /// <summary>Kürzel „Zeilen darüber duplizieren“ (#634, keys.duplicateLinesUp); Vorgabe Umschalt+Alt+↑.</summary>
    property DuplicateLinesUpKey: Integer read FEditingKeys.DuplicateLinesUpKey write FEditingKeys.DuplicateLinesUpKey;
    /// <summary>Kürzel „Zeilen darunter duplizieren“ (#634, keys.duplicateLinesDown); Vorgabe Umschalt+Alt+↓.
    /// </summary>
    property DuplicateLinesDownKey: Integer read FEditingKeys.DuplicateLinesDownKey
      write FEditingKeys.DuplicateLinesDownKey;
    /// <summary>Kommentar beim Enter fortsetzen (#696, editor.continueComments).</summary>
    property ContinueComments: Boolean read FEditorTyping.ContinueComments write FEditorTyping.ContinueComments;
    /// <summary>Auch //-Zeilen fortsetzen, nicht nur /// (#696, editor.continueComments.lineComments).</summary>
    property ContinueCommentsLineComments: Boolean read FEditorTyping.ContinueCommentsLineComments
      write FEditorTyping.ContinueCommentsLineComments;
    /// <summary>Aufzählungen fortsetzen und hochzählen (#696, editor.continueComments.lists).</summary>
    property ContinueCommentsLists: Boolean read FEditorTyping.ContinueCommentsLists
      write FEditorTyping.ContinueCommentsLists;
    /// <summary>Präfix in Blockkommentaren, etwa ' * '; leer = nur einrücken (#696,
    /// editor.continueComments.blockPrefix).</summary>
    property ContinueCommentsBlockPrefix: string read FEditorTyping.ContinueCommentsBlockPrefix
      write FEditorTyping.ContinueCommentsBlockPrefix;
    /// <summary>Markierung beim Tippen eines öffnenden Zeichens umschließen (#672, editor.wrapSelection).</summary>
    property WrapSelection: Boolean read FEditorTyping.WrapSelection write FEditorTyping.WrapSelection;
    /// <summary>Zeichen, die umschließen, aus ([{'&lt; (#672, editor.wrapSelection.chars).</summary>
    property WrapSelectionChars: string read FEditorTyping.WrapSelectionChars write FEditorTyping.WrapSelectionChars;
    /// <summary>Anweisung vervollständigen (#697, editor.completeStatement).</summary>
    property CompleteStatement: Boolean read FEditorTyping.CompleteStatement write FEditorTyping.CompleteStatement;
    /// <summary>Kürzel „Anweisung vervollständigen“ (#697, keys.completeStatement); Vorgabe Strg+Umschalt+Enter.
    /// </summary>
    property CompleteStatementKey: Integer read FEditingKeys.CompleteStatementKey
      write FEditingKeys.CompleteStatementKey;
    /// <summary>begin/end ergänzen: BeginEndAlways, BeginEndMultiLine, BeginEndNever (#697,
    /// editor.completeStatement.beginEnd).</summary>
    property CompleteStatementBeginEnd: string read FEditorTyping.CompleteStatementBeginEnd
      write FEditorTyping.CompleteStatementBeginEnd;
    /// <summary>Gerüst nach try: TryKindFinally, TryKindExcept, TryKindAsk (#697, editor.completeStatement.tryKind).
    /// </summary>
    property CompleteStatementTryKind: string read FEditorTyping.CompleteStatementTryKind
      write FEditorTyping.CompleteStatementTryKind;
    /// <summary>Methodenrumpf anlegen (#697, editor.completeStatement.methodBody).</summary>
    property CompleteStatementMethodBody: Boolean read FEditorTyping.CompleteStatementMethodBody
      write FEditorTyping.CompleteStatementMethodBody;
    /// <summary>JSON-Objekte beim Einfügen als Delphi-Typen: PasteAsRecord, PasteAsClass (#2558,
    /// editor.pasteAs.objectKind).</summary>
    property PasteAsObjectKind: string read FEditorTyping.PasteAsObjectKind write FEditorTyping.PasteAsObjectKind;
    /// <summary>Kürzel „Einfügen als Delphi-Typen“ (#2558, keys.pasteAs); Vorgabe Strg+Umschalt+Alt+V.</summary>
    property PasteAsKey: Integer read FEditingKeys.PasteAsKey write FEditingKeys.PasteAsKey;
    /// <summary>Befehl „Formatieren“ für Datei oder Auswahl (#43, editor.format).</summary>
    property FormatCode: Boolean read FEditorTyping.FormatCode write FEditorTyping.FormatCode;
    /// <summary>Kürzel „Formatieren“ (#43, keys.format); Vorgabe Strg+Umschalt+Alt+L, weil Strg+D „Methode suchen“
    /// hat (#2938) und RAD Studio 13 keinen eigenen Formatierer mehr hat.</summary>
    property FormatCodeKey: Integer read FEditingKeys.FormatCodeKey write FEditingKeys.FormatCodeKey;
    /// <summary>Nächste Zeile eines erkannten Musters als Schattentext vorschlagen (#671, editor.continuePattern).
    /// </summary>
    property ContinuePattern: Boolean read FEditorTyping.ContinuePattern write FEditorTyping.ContinuePattern;
    /// <summary>Mindestzahl gleichförmiger Zeilen, MinPatternLines bis MaxPatternLines (#671,
    /// editor.continuePattern.minLines).</summary>
    property ContinuePatternMinLines: Integer read FEditorTyping.ContinuePatternMinLines
      write FEditorTyping.ContinuePatternMinLines;
    /// <summary>Mehrere Einfügemarken (#589, editor.multiCursor, experimentell).</summary>
    property MultiCursor: Boolean read FEditorTyping.MultiCursor write FEditorTyping.MultiCursor;
    /// <summary>Lokale Bezeichner beim Tippen mitziehen (#658, editor.linkedEditing, experimentell).</summary>
    property LinkedEditing: Boolean read FEditorTyping.LinkedEditing write FEditorTyping.LinkedEditing;
    /// <summary>Einfügen mit uses-Ergänzung (#515, editor.smartPaste, experimentell): off, uses, indent, both.
    /// </summary>
    property SmartPaste: string read FEditorTyping.SmartPaste write FEditorTyping.SmartPaste;
    /// <summary>MultiCursorModifierAlt oder MultiCursorModifierCtrl (#589, editor.multiCursorModifier).</summary>
    property MultiCursorModifier: string read FEditorTyping.MultiCursorModifier write FEditorTyping.MultiCursorModifier;
    /// <summary>Rahmen der Mehrfachmarken (#2290).</summary>
    property MultiCursorBox: Boolean read FEditorTyping.MultiCursorBox write FEditorTyping.MultiCursorBox;
    /// <summary>cMultiCursorBoxShortLinesEnd oder ...Skip (#2290, editor.multiCursor.boxShortLines).</summary>
    property MultiCursorBoxShortLines: string read FEditorTyping.MultiCursorBoxShortLines
      write FEditorTyping.MultiCursorBoxShortLines;
    /// <summary>Umschalt+Mausrad scrollt waagerecht (#3412).</summary>
    property ShiftWheelHScroll: Boolean read FEditorTyping.ShiftWheelHScroll write FEditorTyping.ShiftWheelHScroll;
    /// <summary>Strg+Z nur für Textänderungen (#3412).</summary>
    property UndoSingleStep: Boolean read FEditorTyping.UndoSingleStep write FEditorTyping.UndoSingleStep;
    /// <summary>Markierung wächst beim Mausrad mit (#3412).</summary>
    property SelectWhileWheel: Boolean read FEditorTyping.SelectWhileWheel write FEditorTyping.SelectWhileWheel;
    /// <summary>Skript-Engine „atlas“ für die Code-Vorlagen der IDE (#2656).</summary>
    property TemplateScripts: Boolean read FEditorTyping.TemplateScripts write FEditorTyping.TemplateScripts;
    /// <summary>Mitgelieferte Atlas-Vorlagen (#2656).</summary>
    property TemplateBuiltins: Boolean read FEditorTyping.TemplateBuiltins write FEditorTyping.TemplateBuiltins;
    /// <summary>Reiter „Atlas“ unter dem Editor (#2654).</summary>
    property UnitTab: Boolean read FEditorTyping.UnitTab write FEditorTyping.UnitTab;
    /// <summary>Abschnitte des Reiters „Atlas“, kommagetrennt (#2654).</summary>
    property UnitTabSections: string read FEditorTyping.UnitTabSections write FEditorTyping.UnitTabSections;
    /// <summary>Kürzel der Mehrfachmarken (#589, keys.multiCursor.*): nächstes Vorkommen (Strg+Alt+D; bis #2938
    /// Strg+D), Überspringen
    /// (zweite Taste nach Strg+K, Vorgabe Strg+D), Marken an den Zeilenenden (Alt+Umschalt+I), Marke darüber
    /// bzw. darunter (Strg+Alt+↑/↓).</summary>
    property MultiCursorNextKey: Integer read FEditingKeys.MultiCursorNextKey write FEditingKeys.MultiCursorNextKey;
    /// <summary>Kürzel der Mehrfachmarken (#589, keys.multiCursor.*): nächstes Vorkommen (Strg+Alt+D; bis #2938
    /// Strg+D), Überspringen
    /// (zweite Taste nach Strg+K, Vorgabe Strg+D), Marken an den Zeilenenden (Alt+Umschalt+I), Marke darüber
    /// bzw. darunter (Strg+Alt+↑/↓).</summary>
    property MultiCursorSkipKey: Integer read FEditingKeys.MultiCursorSkipKey write FEditingKeys.MultiCursorSkipKey;
    /// <summary>Kürzel der Mehrfachmarken (#589, keys.multiCursor.*): nächstes Vorkommen (Strg+Alt+D; bis #2938
    /// Strg+D), Überspringen
    /// (zweite Taste nach Strg+K, Vorgabe Strg+D), Marken an den Zeilenenden (Alt+Umschalt+I), Marke darüber
    /// bzw. darunter (Strg+Alt+↑/↓).</summary>
    property MultiCursorLineEndsKey: Integer read FEditingKeys.MultiCursorLineEndsKey
      write FEditingKeys.MultiCursorLineEndsKey;
    /// <summary>Kürzel der Mehrfachmarken (#589, keys.multiCursor.*): nächstes Vorkommen (Strg+Alt+D; bis #2938
    /// Strg+D), Überspringen
    /// (zweite Taste nach Strg+K, Vorgabe Strg+D), Marken an den Zeilenenden (Alt+Umschalt+I), Marke darüber
    /// bzw. darunter (Strg+Alt+↑/↓).</summary>
    property MultiCursorAboveKey: Integer read FEditingKeys.MultiCursorAboveKey write FEditingKeys.MultiCursorAboveKey;
    /// <summary>Kürzel der Mehrfachmarken (#589, keys.multiCursor.*): nächstes Vorkommen (Strg+Alt+D; bis #2938
    /// Strg+D), Überspringen
    /// (zweite Taste nach Strg+K, Vorgabe Strg+D), Marken an den Zeilenenden (Alt+Umschalt+I), Marke darüber
    /// bzw. darunter (Strg+Alt+↑/↓).</summary>
    property MultiCursorBelowKey: Integer read FEditingKeys.MultiCursorBelowKey write FEditingKeys.MultiCursorBelowKey;
    /// <summary>Rahmen der Mehrfachmarken mit der Tastatur erweitern bzw. verkleinern (#2290,
    /// keys.multiCursor.boxUp/Down/Left/Right; Vorgabe Strg+Umschalt+Alt+Pfeile).</summary>
    property MultiCursorBoxUpKey: Integer read FEditingKeys.MultiCursorBoxUpKey write FEditingKeys.MultiCursorBoxUpKey;
    /// <summary>Rahmen der Mehrfachmarken mit der Tastatur erweitern bzw. verkleinern (#2290,
    /// keys.multiCursor.boxUp/Down/Left/Right; Vorgabe Strg+Umschalt+Alt+Pfeile).</summary>
    property MultiCursorBoxDownKey: Integer read FEditingKeys.MultiCursorBoxDownKey
      write FEditingKeys.MultiCursorBoxDownKey;
    /// <summary>Rahmen der Mehrfachmarken mit der Tastatur erweitern bzw. verkleinern (#2290,
    /// keys.multiCursor.boxUp/Down/Left/Right; Vorgabe Strg+Umschalt+Alt+Pfeile).</summary>
    property MultiCursorBoxLeftKey: Integer read FEditingKeys.MultiCursorBoxLeftKey
      write FEditingKeys.MultiCursorBoxLeftKey;
    /// <summary>Rahmen der Mehrfachmarken mit der Tastatur erweitern bzw. verkleinern (#2290,
    /// keys.multiCursor.boxUp/Down/Left/Right; Vorgabe Strg+Umschalt+Alt+Pfeile).</summary>
    property MultiCursorBoxRightKey: Integer read FEditingKeys.MultiCursorBoxRightKey
      write FEditingKeys.MultiCursorBoxRightKey;
    /// <summary>Leiste „Fortlaufende Werte“ an allen Marken (#2559).</summary>
    property MultiCursorSequenceKey: Integer read FEditingKeys.MultiCursorSequenceKey
      write FEditingKeys.MultiCursorSequenceKey;
    /// <summary>Frei zugewiesene Tasten der Palettenbefehle (#2938, keys.commands; TAtlasCommandKeys).</summary>
    property CommandKeys: string read FEditingKeys.CommandKeys write FEditingKeys.CommandKeys;
    /// <summary>Im Fenster „Atlas – Tastenkürzel“ auch Befehlen der IDE Tasten geben (#3759,
    /// keys.assignIdeCommands); aus = Atlas nimmt sie zurück, IdeCommandKeys bleibt gespeichert.</summary>
    property AssignIdeCommands: Boolean read FEditingKeys.AssignIdeCommands write FEditingKeys.AssignIdeCommands;
    /// <summary>Zusätzliche Tasten der IDE-Befehle (#3759, keys.ideCommands): „Aktionsname=Taste“ durch „;“
    /// getrennt (TAtlasCommandKeys).</summary>
    property IdeCommandKeys: string read FEditingKeys.IdeCommandKeys write FEditingKeys.IdeCommandKeys;
    /// <summary>Modul-Schalter debug.enabled (#1454): Debugger; aus = die wirksamen Werte aller Einstellungen des
    /// Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property DebugEnabled: Boolean read FDebug.DebugEnabled write FDebug.DebugEnabled;
    /// <summary>Modul-Schalter issues.enabled (#1454): Issue-Tracker und Build-Server; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property IssuesEnabled: Boolean read FIssues.IssuesEnabled write FIssues.IssuesEnabled;
    /// <summary>Modul-Schalter analysis.enabled (#1454): Analysefenster (Architektur, Unit-Beziehungen, Symbolpfad,
    /// Hotspots); aus = die wirksamen Werte aller Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property AnalysisEnabled: Boolean read FGeneralServer.AnalysisEnabled write FGeneralServer.AnalysisEnabled;
    /// <summary>Modul-Schalter tests.enabled (#1454): DUnitX-Tests; aus = die wirksamen Werte aller Einstellungen des
    /// Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property TestsEnabled: Boolean read FBuild.TestsEnabled write FBuild.TestsEnabled;
    /// <summary>Modul-Schalter buildTools.enabled (#1454): Build-Werkzeuge; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property BuildToolsEnabled: Boolean read FBuild.BuildToolsEnabled write FBuild.BuildToolsEnabled;
    /// <summary>Modul-Schalter buildPipeline.enabled (#1455): Build-Pipeline; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property BuildPipelineEnabled: Boolean read FBuild.BuildPipelineEnabled write FBuild.BuildPipelineEnabled;
    /// <summary>Modul-Schalter bookmarks.enabled (#1454): Lesezeichen und Notizen; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property BookmarksEnabled: Boolean read FBookmarks.BookmarksEnabled write FBookmarks.BookmarksEnabled;
    /// <summary>Modul-Schalter designer.enabled (#1454): Designer-Werkzeuge; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property DesignerEnabled: Boolean read FEditorInsight.DesignerEnabled write FEditorInsight.DesignerEnabled;
    /// <summary>Modul-Schalter ruleChecks.enabled (#1454): Prüfregeln; aus = die wirksamen Werte aller Einstellungen
    /// des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property RuleChecksEnabled: Boolean read FRules.RuleChecksEnabled write FRules.RuleChecksEnabled;
    /// <summary>Modul-Schalter search.enabled (#1454): Suche (Atlas-Suche, Unitsuche, Abfragen); aus = die wirksamen
    /// Werte aller Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    property SearchEnabled: Boolean read FEditorNavigation.SearchEnabled write FEditorNavigation.SearchEnabled;
    /// <summary>Hauptschalter der Atlas-Willkommensseite (#753, welcomePage.enabled): Atlas-Bereiche auf der
    /// Willkommensseite der IDE und Fenster „Atlas-Start“.</summary>
    property WelcomePage: Boolean read FWelcome.WelcomePage write FWelcome.WelcomePage;
    /// <summary>Atlas-Bereiche auf der Willkommensseite der IDE (welcomePage.ideWelcomePage, #761); unabhängig
    /// vom Fenster „Atlas-Start“. Ohne Schnittstelle der IDE wirkungslos.</summary>
    property WelcomePageIdePage: Boolean read FWelcome.WelcomePageIdePage write FWelcome.WelcomePageIdePage;
    /// <summary>off oder atlas (welcomePage.layout); setzt der Befehl „Atlas-Layout anwenden“. Gilt nur auf
    /// der Willkommensseite der IDE.</summary>
    property WelcomePageLayout: string read FWelcome.WelcomePageLayout write FWelcome.WelcomePageLayout;
    /// <summary>Fenster „Atlas-Start“ beim Start der IDE öffnen (welcomePage.openOnStart, #1114); sonst nur
    /// über Menü, Palette und Desktop.</summary>
    property WelcomePageOpenOnStart: Boolean read FWelcome.WelcomePageOpenOnStart write FWelcome.WelcomePageOpenOnStart;
    /// <summary>Fenster „Atlas-Start“ öffnen, sobald das letzte Projekt geschlossen ist
    /// (welcomePage.openWhenNoProject, #1114).</summary>
    property WelcomePageOpenWhenNoProject: Boolean read FWelcome.WelcomePageOpenWhenNoProject
      write FWelcome.WelcomePageOpenWhenNoProject;
    /// <summary>Kopf mit Symbol und Version (welcomePage.header) und Grußzeile darin (welcomePage.greeting).</summary>
    property WelcomePageHeader: Boolean read FWelcome.WelcomePageHeader write FWelcome.WelcomePageHeader;
    /// <summary>Kopf mit Symbol und Version (welcomePage.header) und Grußzeile darin (welcomePage.greeting).</summary>
    property WelcomePageGreeting: Boolean read FWelcome.WelcomePageGreeting write FWelcome.WelcomePageGreeting;
    /// <summary>Suchfeld im Kopf (#760, welcomePage.search) und dessen Gruppe „Symbole“ (welcomePage.search.symbols,
    /// braucht laufenden Server).</summary>
    property WelcomePageSearch: Boolean read FWelcomeTiles.WelcomePageSearch write FWelcomeTiles.WelcomePageSearch;
    /// <summary>Suchfeld im Kopf (#760, welcomePage.search) und dessen Gruppe „Symbole“ (welcomePage.search.symbols,
    /// braucht laufenden Server).</summary>
    property WelcomePageSearchSymbols: Boolean read FWelcomeTiles.WelcomePageSearchSymbols
      write FWelcomeTiles.WelcomePageSearchSymbols;
    /// <summary>Taste für den Fokus ins Suchfeld, solange die Willkommensseite aktiv ist (TShortCut; 0 =
    /// keine).</summary>
    property WelcomePageSearchKey: Integer read FNavigationKeys.WelcomePageSearchKey
      write FNavigationKeys.WelcomePageSearchKey;
    /// <summary>Karte „Neu in Atlas“ (#756, welcomePage.whatsNew): off, afterUpdate (einmalig nach einem
    /// Versionswechsel) oder always.</summary>
    property WelcomePageWhatsNew: string read FWelcome.WelcomePageWhatsNew write FWelcome.WelcomePageWhatsNew;
    /// <summary>Zuletzt gesehene Version der Karte „Neu in Atlas“ (#756); kein Schlüssel in atlas.json, nur
    /// Zustand des Plugins. '' vor dem ersten Start.</summary>
    property WhatsNewSeen: string read FWelcome.WhatsNewSeen write FWelcome.WhatsNewSeen;
    /// <summary>Bereich „Projekte“ mit Zustand je Projekt (#592, welcomePage.projectStatus).</summary>
    property WelcomePageProjectStatus: Boolean read FWelcomeTiles.WelcomePageProjectStatus
      write FWelcomeTiles.WelcomePageProjectStatus;
    /// <summary>Anzahl der gezeigten Projekte (#592, welcomePage.maxProjects, 1–30).</summary>
    property WelcomePageMaxProjects: Integer read FWelcomeTiles.WelcomePageMaxProjects
      write FWelcomeTiles.WelcomePageMaxProjects;
    /// <summary>Branch und Änderungen beim Anzeigen frisch abfragen (#592, welcomePage.refreshVcs); sonst gilt
    /// der gespeicherte Stand.</summary>
    property WelcomePageRefreshVcs: Boolean read FWelcomeTiles.WelcomePageRefreshVcs
      write FWelcomeTiles.WelcomePageRefreshVcs;
    /// <summary>Bereich „Nicht gesichert“ (#762, welcomePage.unsaved).</summary>
    property WelcomePageUnsaved: Boolean read FWelcomeTiles.WelcomePageUnsaved write FWelcomeTiles.WelcomePageUnsaved;
    /// <summary>Nicht Gesichertes erst ab diesem Alter zeigen (#762, welcomePage.unsaved.minAgeHours,
    /// 0–8760).</summary>
    property WelcomePageUnsavedMinAgeHours: Integer read FWelcomeTiles.WelcomePageUnsavedMinAgeHours
      write FWelcomeTiles.WelcomePageUnsavedMinAgeHours;
    /// <summary>Ab diesem Alter gelb (#762, welcomePage.unsaved.warnHours, 0–8760).</summary>
    property WelcomePageUnsavedWarnHours: Integer read FWelcomeTiles.WelcomePageUnsavedWarnHours
      write FWelcomeTiles.WelcomePageUnsavedWarnHours;
    /// <summary>Ab diesem Alter rot (#762, welcomePage.unsaved.alertHours, 0–8760, nie unter warnHours).</summary>
    property WelcomePageUnsavedAlertHours: Integer read FWelcomeTiles.WelcomePageUnsavedAlertHours
      write FWelcomeTiles.WelcomePageUnsavedAlertHours;
    /// <summary>Bereich ausblenden, wenn nichts zu zeigen ist (#762, welcomePage.unsaved.hideWhenClean).</summary>
    property WelcomePageUnsavedHideWhenClean: Boolean read FWelcomeTiles.WelcomePageUnsavedHideWhenClean
      write FWelcomeTiles.WelcomePageUnsavedHideWhenClean;
    /// <summary>Zustandskachel „Atlas“ (#754, welcomePage.statusTile).</summary>
    property WelcomePageStatusTile: Boolean read FWelcomeTiles.WelcomePageStatusTile
      write FWelcomeTiles.WelcomePageStatusTile;
    /// <summary>Zustandskachel nur zeigen, wenn eine Zeile gelb oder rot ist (#754,
    /// welcomePage.statusTile.onlyProblems).</summary>
    property WelcomePageStatusTileOnlyProblems: Boolean read FWelcomeTiles.WelcomePageStatusTileOnlyProblems
      write FWelcomeTiles.WelcomePageStatusTileOnlyProblems;
    /// <summary>Karte „Atlas entdecken“ (#757, welcomePage.discover).</summary>
    property WelcomePageDiscover: Boolean read FWelcomeTiles.WelcomePageDiscover
      write FWelcomeTiles.WelcomePageDiscover;
    /// <summary>Nutzung je Befehl lokal zählen (#757, tips.usageTracking; %LOCALAPPDATA%\Atlas\usage.json); aus =
    /// Tipps der Reihe nach ohne Bezug zur Nutzung, auch für die Tastenkürzel-Tipps (#600).</summary>
    property TipsUsageTracking: Boolean read FWelcome.TipsUsageTracking write FWelcome.TipsUsageTracking;
    /// <summary>Bereich „Hilfe und Rückmeldung“ (#766, welcomePage.help): Atlas-Doku, Tastenkürzel, Problem
    /// melden.</summary>
    property WelcomePageHelp: Boolean read FWelcomeTiles.WelcomePageHelp write FWelcomeTiles.WelcomePageHelp;
    /// <summary>Ziel für „Issue-Seite öffnen“ (#766, welcomePage.help.reportUrl); nur http:// und https://, sonst
    /// die Vorgabe.</summary>
    property WelcomePageHelpReportUrl: string read FWelcomeTiles.WelcomePageHelpReportUrl
      write FWelcomeTiles.WelcomePageHelpReportUrl;
    /// <summary>Ordner für das Diagnosepaket (#766, welcomePage.help.reportFolder); '' = Desktop.</summary>
    property WelcomePageHelpReportFolder: string read FWelcomeTiles.WelcomePageHelpReportFolder
      write FWelcomeTiles.WelcomePageHelpReportFolder;
    /// <summary>Karte „Projekt für Atlas einrichten“ und Befehl Atlas.ProjectSetup (#759,
    /// welcomePage.projectSetup); aus = kein Bereich, auch keine Knöpfe „Neu mit Atlas“.</summary>
    property WelcomePageProjectSetup: Boolean read FWelcomeTiles.WelcomePageProjectSetup
      write FWelcomeTiles.WelcomePageProjectSetup;
    /// <summary>Knöpfe „Neu mit Atlas“ (Unit, Formular, Testklasse) unter der Karte (#759,
    /// welcomePage.newFromTemplate).</summary>
    property WelcomePageNewFromTemplate: Boolean read FWelcomeTiles.WelcomePageNewFromTemplate
      write FWelcomeTiles.WelcomePageNewFromTemplate;
    /// <summary>Bereich „Weiterarbeiten“ (#755, welcomePage.continue): Arbeitsstände merken und fortsetzen.
    /// </summary>
    property WelcomePageContinue: Boolean read FWelcomeTiles.WelcomePageContinue
      write FWelcomeTiles.WelcomePageContinue;
    /// <summary>Anzahl der Arbeitsstände (#755, welcomePage.continue.count, 1–20).</summary>
    property WelcomePageContinueCount: Integer read FWelcomeTiles.WelcomePageContinueCount
      write FWelcomeTiles.WelcomePageContinueCount;
    /// <summary>„Neu seit deinem letzten Öffnen“: eingehende Commits (#755, welcomePage.continue.incoming).</summary>
    property WelcomePageContinueIncoming: Boolean read FWelcomeTiles.WelcomePageContinueIncoming
      write FWelcomeTiles.WelcomePageContinueIncoming;
    /// <summary>Vor dem Anzeigen im Hintergrund fetch ausführen (#755, welcomePage.continue.fetch).</summary>
    property WelcomePageContinueFetch: Boolean read FWelcomeTiles.WelcomePageContinueFetch
      write FWelcomeTiles.WelcomePageContinueFetch;
    /// <summary>Reiter „Issues“ in „Weiterarbeiten“: Arbeitsstand je aktivem Issue (#2052,
    /// welcomePage.continue.issues).</summary>
    property WelcomePageContinueIssues: Boolean read FWelcomeTiles.WelcomePageContinueIssues
      write FWelcomeTiles.WelcomePageContinueIssues;
    /// <summary>Anzahl der Arbeitsstände je Issue (#2052, welcomePage.continue.issues.count, 1–30).</summary>
    property WelcomePageContinueIssuesCount: Integer read FWelcomeTiles.WelcomePageContinueIssuesCount
      write FWelcomeTiles.WelcomePageContinueIssuesCount;
    /// <summary>Reiter „Gemerkt“ mit Notizen, Lesezeichen und Favoriten (#755, welcomePage.saved).</summary>
    property WelcomePageSaved: Boolean read FWelcomeTiles.WelcomePageSaved write FWelcomeTiles.WelcomePageSaved;
    /// <summary>Bereich „Projektverlauf“ (#758, welcomePage.trends): Messpunkte je Build mitschreiben und als
    /// Linien zeigen; aus = kein Bereich, nichts wird mitgeschrieben.</summary>
    property WelcomePageTrends: Boolean read FWelcomeTiles.WelcomePageTrends write FWelcomeTiles.WelcomePageTrends;
    /// <summary>Gespeicherte Builds je Projekt (#758, welcomePage.trends.points, 2–100).</summary>
    property WelcomePageTrendsPoints: Integer read FWelcomeTiles.WelcomePageTrendsPoints
      write FWelcomeTiles.WelcomePageTrendsPoints;
    /// <summary>Gezeigte Reihen (#758, welcomePage.trends.series): Namen durch Komma getrennt, in der Reihenfolge
    /// warnings, ruleHits, todos, duration, methodLength; '' = keine.</summary>
    property WelcomePageTrendsSeries: string read FWelcomeTiles.WelcomePageTrendsSeries
      write FWelcomeTiles.WelcomePageTrendsSeries;
    /// <summary>Bereich „Testergebnisse“ (#763, welcomePage.tests): letzter Testlauf je Projekt mit den
    /// fehlgeschlagenen Tests; aus = kein Bereich.</summary>
    property WelcomePageTests: Boolean read FWelcomeTiles.WelcomePageTests write FWelcomeTiles.WelcomePageTests;
    /// <summary>Höchstens so viele fehlgeschlagene Tests in der Liste (#763, welcomePage.tests.maxFailures, 1–50).
    /// </summary>
    property WelcomePageTestsMaxFailures: Integer read FWelcomeTiles.WelcomePageTestsMaxFailures
      write FWelcomeTiles.WelcomePageTestsMaxFailures;
    /// <summary>Build-Server abfragen (#763, welcomePage.tests.ci); aus = kein Netzzugriff. Server und Job stehen
    /// in .atlas (ci.url, ci.job).</summary>
    property WelcomePageTestsCi: Boolean read FWelcomeTiles.WelcomePageTestsCi write FWelcomeTiles.WelcomePageTestsCi;
    /// <summary>Anbieter, wenn .atlas keinen nennt (#763, welcomePage.tests.ci.provider): einer aus
    /// TAtlasCiJob.cProviders.</summary>
    property WelcomePageTestsCiProvider: string read FWelcomeTiles.WelcomePageTestsCiProvider
      write FWelcomeTiles.WelcomePageTestsCiProvider;
    /// <summary>Höchstens alle so viele Minuten fragen (#763, welcomePage.tests.ci.intervalMinutes, 1–1440).
    /// </summary>
    property WelcomePageTestsCiIntervalMinutes: Integer read FWelcomeTiles.WelcomePageTestsCiIntervalMinutes
      write FWelcomeTiles.WelcomePageTestsCiIntervalMinutes;
    /// <summary>Hinweis in der Benachrichtigungszentrale, wenn der Build auf dem Server rot wird (#763,
    /// welcomePage.tests.ci.notify).</summary>
    property WelcomePageTestsCiNotify: Boolean read FWelcomeTiles.WelcomePageTestsCiNotify
      write FWelcomeTiles.WelcomePageTestsCiNotify;
    /// <summary>Schnellaktionen je Projekt in „Projekte“ und „Weiterarbeiten“ (#764, welcomePage.quickActions):
    /// Knöpfe in der Zeile unter der Maus bzw. mit dem Fokus; aus = keine Knöpfe, keine Tasten.</summary>
    property WelcomePageQuickActions: Boolean read FWelcomeTiles.WelcomePageQuickActions
      write FWelcomeTiles.WelcomePageQuickActions;
    /// <summary>Gezeigte Knöpfe (#764, welcomePage.quickActions.items): Namen durch Komma getrennt, in der
    /// Reihenfolge build, tests, run, pull, folder, console, tasks (#900); '' = keiner.</summary>
    property WelcomePageQuickActionsItems: string read FWelcomeTiles.WelcomePageQuickActionsItems
      write FWelcomeTiles.WelcomePageQuickActionsItems;
    /// <summary>Programm für „Konsole“ (#764, welcomePage.quickActions.console): wt.exe (Vorgabe), cmd.exe,
    /// powershell.exe, pwsh.exe oder ein anderes; ohne Windows-Terminal nimmt Atlas cmd.exe.</summary>
    property WelcomePageQuickActionsConsole: string read FWelcomeTiles.WelcomePageQuickActionsConsole
      write FWelcomeTiles.WelcomePageQuickActionsConsole;
    /// <summary>Taste für „Öffnen und bauen“ bzw. „Tests“ in der Zeile mit dem Fokus (#764, TShortCut; 0 = keine).
    /// </summary>
    property WelcomePageQuickActionsBuildKey: Integer read FNavigationKeys.WelcomePageQuickActionsBuildKey
      write FNavigationKeys.WelcomePageQuickActionsBuildKey;
    /// <summary>Taste für „Öffnen und bauen“ bzw. „Tests“ in der Zeile mit dem Fokus (#764, TShortCut; 0 = keine).
    /// </summary>
    property WelcomePageQuickActionsTestKey: Integer read FNavigationKeys.WelcomePageQuickActionsTestKey
      write FNavigationKeys.WelcomePageQuickActionsTestKey;
    /// <summary>Befehl „Zugang zum Build-Server hinterlegen …“ (#763, Atlas.CiLogin) in der Befehlspalette und im
    /// Kontextmenü des Bereichs; aus = der Befehl und sein Tipp verschwinden.</summary>
    property CiLogin: Boolean read FWelcomeTiles.CiLogin write FWelcomeTiles.CiLogin;
    /// <summary>Bereich „Meine Issues“ (#765, welcomePage.issues): offene Issues aus dem Tracker der .atlas
    /// (Abschnitt tracker) mit „Beginnen“; aus = kein Bereich, keine Abfrage, kein Netzzugriff.</summary>
    property WelcomePageIssues: Boolean read FWelcomeTiles.WelcomePageIssues write FWelcomeTiles.WelcomePageIssues;
    /// <summary>Bereich „Sprint“ (#1277, welcomePage.sprint): aktueller Sprint des Boards (#1272) mit Resttagen,
    /// eigenen Zahlen und Burndown; aus = kein Bereich, keine Abfrage.</summary>
    property WelcomePageSprint: Boolean read FWelcomeTiles.WelcomePageSprint write FWelcomeTiles.WelcomePageSprint;
    /// <summary>Kachel „Versionen“ (welcomePage.versions): unveröffentlichte Versionen bzw. Meilensteine des Trackers
    /// mit Datum und Zahlen; aus = keine Kachel, keine Abfrage für sie.</summary>
    property WelcomePageVersions: Boolean read FWelcomeTiles.WelcomePageVersions
      write FWelcomeTiles.WelcomePageVersions;
    /// <summary>Eigene Kacheln (#3807, welcomePage.widgets.enabled) der Willkommensseite; aus = keine eigene Kachel,
    /// kein Netzzugriff.</summary>
    property WelcomePageWidgets: Boolean read FWelcomeTiles.WelcomePageWidgets write FWelcomeTiles.WelcomePageWidgets;
    /// <summary>Persönliche eigene Kacheln (#3807, welcomePage.widgets.items) als JSON-Text eines Arrays; Format in
    /// Atlas.Plugin.OwnTiles.Store.</summary>
    property WelcomePageWidgetsItems: string read FWelcomeTiles.WelcomePageWidgetsItems
      write FWelcomeTiles.WelcomePageWidgetsItems;
    /// <summary>Persönlich ausgeblendete Kacheln der .atlas (#3807, welcomePage.widgets.hidden), durch Komma
    /// getrennt.</summary>
    property WelcomePageWidgetsHidden: string read FWelcomeTiles.WelcomePageWidgetsHidden
      write FWelcomeTiles.WelcomePageWidgetsHidden;
    /// <summary>Tracker (#765, issues.tracker): '' = aus der .atlas, "github" oder "youtrack".</summary>
    property IssuesTracker: string read FIssues.IssuesTracker write FIssues.IssuesTracker;
    /// <summary>„Beginnen“ (#765, issues.start): "branch" legt einen Branch an und checkt ihn aus,
    /// "remember" merkt nur das Issue.</summary>
    property IssuesStart: string read FIssues.IssuesStart write FIssues.IssuesStart;
    /// <summary>Muster für den Branch (#765, issues.branchPattern) mit {kennung}, {nummer},
    /// {kurztitel}; '' = Git feature/{kennung}-{kurztitel}, SVN {kennung}-{kurztitel} unter ^/branches/.</summary>
    property IssuesBranchPattern: string read FIssues.IssuesBranchPattern write FIssues.IssuesBranchPattern;
    /// <summary>Basis des Branchs (#765, issues.branchBase); '' = Git main (sonst master), SVN trunk.
    /// </summary>
    property IssuesBranchBase: string read FIssues.IssuesBranchBase write FIssues.IssuesBranchBase;
    /// <summary>Anfang der Commit-Nachricht, solange ein Issue aktiv ist (#765, issues.commitPattern);
    /// '' = aus. Nicht gekürzt: das Leerzeichen der Vorgabe "{kennung} " bleibt.</summary>
    property IssuesCommitPattern: string read FIssues.IssuesCommitPattern write FIssues.IssuesCommitPattern;
    /// <summary>Befehl „Zugang zum Issue-Tracker hinterlegen …“ (#765, issues.login, Atlas.TrackerLogin) in der
    /// Befehlspalette und im Kontextmenü des Bereichs; aus = der Befehl und sein Tipp verschwinden.</summary>
    property TrackerLogin: Boolean read FIssues.TrackerLogin write FIssues.TrackerLogin;
    /// <summary>Persönliche Tracker-Verbindungen (#1260, issues.connections) als JSON-Liste mit name, provider und
    /// url; liegt in settings.json (TAtlasRoutedSettingsStore), gelesen mit TAtlasTrackerConnections. '[]' = keine.
    /// Nie ein Token.</summary>
    property IssuesConnections: string read FIssues.IssuesConnections write FIssues.IssuesConnections;
    /// <summary>Issue-Vorschau (#1264, issues.preview): Klick auf ein Issue öffnet das Fenster „Atlas-Issue“ statt
    /// des Browsers, dazu der Befehl „Issue anzeigen …“; aus = Browser wie bisher.</summary>
    property IssuesPreview: Boolean read FIssueWork.IssuesPreview write FIssueWork.IssuesPreview;
    /// <summary>issues.rights (#2437): Rechte im Tracker vorab lesen und Bedienelemente ohne Recht sperren; aus =
    /// keine Abfrage, keine Sperre.</summary>
    property IssuesRights: Boolean read FIssueWork.IssuesRights write FIssueWork.IssuesRights;
    /// <summary>issues.preview.issueLinks (#2645): Issue-Kennungen im Fenster „Atlas-Issue“ verlinken.</summary>
    property IssuesPreviewIssueLinks: Boolean read FIssueWork.IssuesPreviewIssueLinks
      write FIssueWork.IssuesPreviewIssueLinks;
    /// <summary>Kommentare in der Vorschau laden und zeigen (#1264, issues.preview.comments); aus = nicht abgefragt.
    /// </summary>
    property IssuesPreviewComments: Boolean read FIssueWork.IssuesPreviewComments
      write FIssueWork.IssuesPreviewComments;
    /// <summary>Issue-Kennungen im Code (#1265, issues.codeLinks): Kennungen wie ATL-123 oder #42 in Kommentaren
    /// unterstreichen, Hover mit Kurzvorschau, Strg+Klick und Kontextmenü; aus = keine Erkennung, keine Abfrage.
    /// </summary>
    property IssuesCodeLinks: Boolean read FIssueWork.IssuesCodeLinks write FIssueWork.IssuesCodeLinks;
    /// <summary>Issues in der Zeilenhistorie (#1275, issues.blameLinks): Kennungen aus der Commit-Nachricht am
    /// Rand, Hover mit Titel und Zustand, Strg+Klick und Befehl „Issues zu dieser Methode“; aus = Zeilenhistorie
    /// wie bisher, kein Befehl.</summary>
    property IssuesBlameLinks: Boolean read FIssueWork.IssuesBlameLinks write FIssueWork.IssuesBlameLinks;
    /// <summary>Pull Request zum Commit in der Zeilenhistorie (#2588, issues.blame.pullRequests): Titel, Zustand,
    /// Begründung und Issues im Hover; aus = keine Abfrage bei GitHub. Nur mit IssuesBlameLinks.</summary>
    property IssuesBlamePullRequests: Boolean read FIssueWork.IssuesBlamePullRequests
      write FIssueWork.IssuesBlamePullRequests;
    /// <summary>Höchstzahl durchsuchter Revisionen für „Issues zu dieser Methode“ (#1275,
    /// issues.blameLinks.maxRevisions).</summary>
    property IssuesBlameMaxRevisions: Integer read FIssueWork.IssuesBlameMaxRevisions
      write FIssueWork.IssuesBlameMaxRevisions;
    /// <summary>Persönliche Zuordnung Delphi-Projekt → Tracker-Projekt (#1261, issues.projects) als JSON-Liste mit
    /// match, connection und project; liegt in settings.json, gelesen mit TAtlasTrackerProjects. '[]' = keine.
    /// </summary>
    property IssuesProjects: string read FIssues.IssuesProjects write FIssues.IssuesProjects;
    /// <summary>Benannte Abfragen für „Meine Issues“ (#1262, issues.queries) als JSON-Liste mit name, query und
    /// optional connection und project; liegt in settings.json, gelesen mit TAtlasTrackerQueries. '[]' = keine,
    /// dann gilt je Anbieter „Mir zugewiesen“. Ersetzt issues.query (wird einmal zur Abfrage „Standard“).
    /// </summary>
    property IssuesQueries: string read FIssues.IssuesQueries write FIssues.IssuesQueries;
    /// <summary>Klappliste der Abfragen im Bereich „Meine Issues“ (#1262, issues.queryPicker); aus = keine
    /// Klappliste, es gilt die erste passende Abfrage.</summary>
    property IssuesQueryPicker: Boolean read FIssues.IssuesQueryPicker write FIssues.IssuesQueryPicker;
    /// <summary>issues.savedQueries (#2439): gespeicherte Suchen aus YouTrack in der Klappliste.</summary>
    property IssuesSavedQueries: Boolean read FIssues.IssuesSavedQueries write FIssues.IssuesSavedQueries;
    /// <summary>issues.counts.queries (#2440): Trefferzahl hinter jeder Abfrage, vom Tracker gezählt.</summary>
    property IssuesCountsQueries: Boolean read FIssues.IssuesCountsQueries write FIssues.IssuesCountsQueries;
    /// <summary>issues.counts.editor (#2440): Hinweis auf offene Issues hinter der unit-Zeile.</summary>
    property IssuesCountsEditor: Boolean read FIssues.IssuesCountsEditor write FIssues.IssuesCountsEditor;
    /// <summary>issues.queryAssist (#2438): Vorschläge und Fehlerstellen beim Tippen von Abfragen.</summary>
    property IssuesQueryAssist: Boolean read FIssues.IssuesQueryAssist write FIssues.IssuesQueryAssist;
    /// <summary>issues.tags (#3803): Tags bzw. Labels als Chips zeigen, setzen und danach filtern.</summary>
    property IssuesTags: Boolean read FIssues.IssuesTags write FIssues.IssuesTags;
    /// <summary>issues.bulkCommands (#3804): mehrere Issues auswählen und einen Befehl auf alle anwenden.</summary>
    property IssuesBulkCommands: Boolean read FIssues.IssuesBulkCommands write FIssues.IssuesBulkCommands;
    /// <summary>Klappliste „Tracker-Projekt“ im Bereich „Meine Issues“ (#1927, issues.projectPicker); aus = keine
    /// Klappliste, das Tracker-Projekt folgt dem Delphi-Projekt wie vorher.</summary>
    property IssuesProjectPicker: Boolean read FIssues.IssuesProjectPicker write FIssues.IssuesProjectPicker;
    /// <summary>In „Meine Issues“ gewähltes Tracker-Projekt (#1927, issues.welcomeProject): '' = automatisch nach
    /// dem Delphi-Projekt, „projekt@verbindung“ = fest, "*" = alle (#1928).</summary>
    property IssuesWelcomeProject: string read FIssues.IssuesWelcomeProject write FIssues.IssuesWelcomeProject;
    /// <summary>Eintrag „Alle Tracker-Projekte“ in der Klappliste (#1928, issues.allProjects).</summary>
    property IssuesAllProjects: Boolean read FIssues.IssuesAllProjects write FIssues.IssuesAllProjects;
    /// <summary>issues.allTogether (#2645): Eintrag „Alle zusammen“ in „Meine Issues“.</summary>
    property IssuesAllTogether: Boolean read FIssues.IssuesAllTogether write FIssues.IssuesAllTogether;
    /// <summary>Zeilen je Gruppe in „Alle Tracker-Projekte“ (#1928, issues.allProjects.perGroup, 1–20).</summary>
    property IssuesAllProjectsPerGroup: Integer read FIssues.IssuesAllProjectsPerGroup
      write FIssues.IssuesAllProjectsPerGroup;
    /// <summary>Knopf „Vorschlagen …“ bei den Arbeitskopien eines Tracker-Projekts (#1929, issues.suggestPaths).
    /// </summary>
    property IssuesSuggestPaths: Boolean read FIssues.IssuesSuggestPaths write FIssues.IssuesSuggestPaths;
    /// <summary>„Issue anlegen …“ im Editor und bei Befunden (#1268, issues.create).</summary>
    property IssuesCreate: Boolean read FIssueWork.IssuesCreate write FIssueWork.IssuesCreate;
    /// <summary>Codeausschnitt in der Beschreibung vorschlagen (#1268, issues.create.includeCode).</summary>
    property IssuesCreateIncludeCode: Boolean read FIssueWork.IssuesCreateIncludeCode
      write FIssueWork.IssuesCreateIncludeCode;
    /// <summary>Issue-Vorlagen des Repositorys im Dialog anbieten (#2137, issues.create.templates).</summary>
    property IssuesCreateTemplates: Boolean read FIssueWork.IssuesCreateTemplates
      write FIssueWork.IssuesCreateTemplates;
    /// <summary>„Issue anlegen …“ aus Exceptions, Absturz- und Leckberichten (#2643, issues.create.fromCrash).
    /// </summary>
    property IssuesCreateFromCrash: Boolean read FIssueWork.IssuesCreateFromCrash
      write FIssueWork.IssuesCreateFromCrash;
    /// <summary>Fehlerberichte vor dem Anlegen prüfen (#2646, issues.create.bugCheck).</summary>
    property IssuesCreateBugCheck: Boolean read FIssueWork.IssuesCreateBugCheck write FIssueWork.IssuesCreateBugCheck;
    /// <summary>Ähnliche Issues beim Anlegen zeigen (#3805, issues.create.duplicates); aus = keine Suche.</summary>
    property IssuesCreateDuplicates: Boolean read FIssueWork.IssuesCreateDuplicates
      write FIssueWork.IssuesCreateDuplicates;
    /// <summary>Art der Versionsverwaltung (#571, vcs.provider, seit #1285 auf der Seite Versionsverwaltung):
    /// auto, git, svn oder off; liegt in settings.json, damit Plugin und Server denselben Wert lesen.</summary>
    property VcsProvider: string read FVcs.VcsProvider write FVcs.VcsProvider;
    /// <summary>Eigener Pfad zu git.exe bzw. svn.exe (#1285, vcs.git.path, vcs.svn.path); '' = in PATH und den
    /// üblichen Ordnern suchen. Liegen in settings.json, damit auch atlas --changed dasselbe Programm verwendet.
    /// </summary>
    property VcsGitPath: string read FVcs.VcsGitPath write FVcs.VcsGitPath;
    /// <summary>Eigener Pfad zu git.exe bzw. svn.exe (#1285, vcs.git.path, vcs.svn.path); '' = in PATH und den
    /// üblichen Ordnern suchen. Liegen in settings.json, damit auch atlas --changed dasselbe Programm verwendet.
    /// </summary>
    property VcsSvnPath: string read FVcs.VcsSvnPath write FVcs.VcsSvnPath;
    /// <summary>Zeitlimit je Aufruf von git bzw. svn in Sekunden (#1285, vcs.timeoutSeconds, 1–300).</summary>
    property VcsTimeoutSeconds: Integer read FVcs.VcsTimeoutSeconds write FVcs.VcsTimeoutSeconds;
    /// <summary>Betrachter „Atlas (Struktur)“ im Verlauf der IDE (#3954, vcs.structureView). Persönlich (Registry).
    /// </summary>
    property VcsStructureView: Boolean read FVcs.VcsStructureView write FVcs.VcsStructureView;
    /// <summary>Offene Dateien je Branch merken (#513, vcs.sessionPerBranch): off, ask (nach einem Branch-Wechsel
    /// fragen) oder auto (ohne Frage wiederherstellen). Persönlich (Registry).</summary>
    property VcsSessionPerBranch: string read FVcs.VcsSessionPerBranch write FVcs.VcsSessionPerBranch;
    /// <summary>Persönliche Art und Hauptbranch je Delphi-Projekt (#1286, vcs.projects) als JSON-Liste mit match,
    /// provider und mainBranch; liegt in settings.json, gelesen mit TAtlasVcsProjects. '[]' = keine.</summary>
    property VcsProjects: string read FVcs.VcsProjects write FVcs.VcsProjects;
    /// <summary>SVN-Branches (#1290, vcs.branch.svn.*): Ort im Repository (Muster mit {projektwurzel} oder ^/,
    /// {name}, {kennung}), Quelle ("head", "workingCopy"), danach ("switch", "checkout", "none"), Ordner beim
    /// Auschecken (relativ zur Arbeitskopie, {projekt}, {name}, {kennung}) und Commit-Nachricht der Kopie
    /// ({kennung}, {titel}, {name}). Vorgaben in den Feldern des Dialogs „Branch anlegen“. Persönlich (Registry).
    /// </summary>
    property VcsBranchSvnLocation: string read FVcs.VcsBranchSvnLocation write FVcs.VcsBranchSvnLocation;
    /// <summary>SVN-Branches (#1290, vcs.branch.svn.*): Ort im Repository (Muster mit {projektwurzel} oder ^/,
    /// {name}, {kennung}), Quelle ("head", "workingCopy"), danach ("switch", "checkout", "none"), Ordner beim
    /// Auschecken (relativ zur Arbeitskopie, {projekt}, {name}, {kennung}) und Commit-Nachricht der Kopie
    /// ({kennung}, {titel}, {name}). Vorgaben in den Feldern des Dialogs „Branch anlegen“. Persönlich (Registry).
    /// </summary>
    property VcsBranchSvnSource: string read FVcs.VcsBranchSvnSource write FVcs.VcsBranchSvnSource;
    /// <summary>SVN-Branches (#1290, vcs.branch.svn.*): Ort im Repository (Muster mit {projektwurzel} oder ^/,
    /// {name}, {kennung}), Quelle ("head", "workingCopy"), danach ("switch", "checkout", "none"), Ordner beim
    /// Auschecken (relativ zur Arbeitskopie, {projekt}, {name}, {kennung}) und Commit-Nachricht der Kopie
    /// ({kennung}, {titel}, {name}). Vorgaben in den Feldern des Dialogs „Branch anlegen“. Persönlich (Registry).
    /// </summary>
    property VcsBranchSvnAfter: string read FVcs.VcsBranchSvnAfter write FVcs.VcsBranchSvnAfter;
    /// <summary>SVN-Branches (#1290, vcs.branch.svn.*): Ort im Repository (Muster mit {projektwurzel} oder ^/,
    /// {name}, {kennung}), Quelle ("head", "workingCopy"), danach ("switch", "checkout", "none"), Ordner beim
    /// Auschecken (relativ zur Arbeitskopie, {projekt}, {name}, {kennung}) und Commit-Nachricht der Kopie
    /// ({kennung}, {titel}, {name}). Vorgaben in den Feldern des Dialogs „Branch anlegen“. Persönlich (Registry).
    /// </summary>
    property VcsBranchSvnCheckoutFolder: string read FVcs.VcsBranchSvnCheckoutFolder
      write FVcs.VcsBranchSvnCheckoutFolder;
    /// <summary>SVN-Branches (#1290, vcs.branch.svn.*): Ort im Repository (Muster mit {projektwurzel} oder ^/,
    /// {name}, {kennung}), Quelle ("head", "workingCopy"), danach ("switch", "checkout", "none"), Ordner beim
    /// Auschecken (relativ zur Arbeitskopie, {projekt}, {name}, {kennung}) und Commit-Nachricht der Kopie
    /// ({kennung}, {titel}, {name}). Vorgaben in den Feldern des Dialogs „Branch anlegen“. Persönlich (Registry).
    /// </summary>
    property VcsBranchSvnMessage: string read FVcs.VcsBranchSvnMessage write FVcs.VcsBranchSvnMessage;
    /// <summary>SVN-Externals beim Anlegen eines Branchs (#1291, vcs.externals.*): Externals ohne Revision
    /// ("pin" festschreiben, "keep" lassen, "ask" ohne Vorauswahl), wann „mitverzweigen“ vorgeschlagen wird
    /// ("modified", "never", "always") und feste Behandlung je Quelle als JSON-Liste mit source und onBranch
    /// (gelesen mit TAtlasVcsExternalRules.RulesOf; '[]' = keine). Persönlich (Registry).</summary>
    property VcsExternalsOnBranch: string read FVcs.VcsExternalsOnBranch write FVcs.VcsExternalsOnBranch;
    /// <summary>SVN-Externals beim Anlegen eines Branchs (#1291, vcs.externals.*): Externals ohne Revision
    /// ("pin" festschreiben, "keep" lassen, "ask" ohne Vorauswahl), wann „mitverzweigen“ vorgeschlagen wird
    /// ("modified", "never", "always") und feste Behandlung je Quelle als JSON-Liste mit source und onBranch
    /// (gelesen mit TAtlasVcsExternalRules.RulesOf; '[]' = keine). Persönlich (Registry).</summary>
    property VcsExternalsSuggestBranch: string read FVcs.VcsExternalsSuggestBranch write FVcs.VcsExternalsSuggestBranch;
    /// <summary>SVN-Externals beim Anlegen eines Branchs (#1291, vcs.externals.*): Externals ohne Revision
    /// ("pin" festschreiben, "keep" lassen, "ask" ohne Vorauswahl), wann „mitverzweigen“ vorgeschlagen wird
    /// ("modified", "never", "always") und feste Behandlung je Quelle als JSON-Liste mit source und onBranch
    /// (gelesen mit TAtlasVcsExternalRules.RulesOf; '[]' = keine). Persönlich (Registry).</summary>
    property VcsExternalsRules: string read FVcs.VcsExternalsRules write FVcs.VcsExternalsRules;
    /// <summary>Arbeitskopien einer Gruppe (#1292, vcs.externals.show): Tabelle „Arbeitskopien“ mit Wurzel,
    /// svn:externals und Git-Submodulen samt Aufschlüsselung in „Nicht gesicherte Arbeit“; aus = Projektstand wie
    /// vor #1292. Persönlich (Registry).</summary>
    property VcsExternalsShow: Boolean read FVcs.VcsExternalsShow write FVcs.VcsExternalsShow;
    /// <summary>Aktualisieren unter SVN (#1292, vcs.externals.update): "with" svn update samt Externals,
    /// "without" mit --ignore-externals, "ask" fragt (Untermenü „mit Externals“/„ohne Externals“). Persönlich
    /// (Registry).</summary>
    property VcsExternalsUpdate: string read FVcs.VcsExternalsUpdate write FVcs.VcsExternalsUpdate;
    /// <summary>Merge-Konflikte im Editor (#1892, vcs.conflicts.enabled): Farben je Fassung, Knöpfe über den
    /// Blöcken, Zahl der Konflikte in der Statusleiste, Formulare mit Konflikt als Text. Persönlich (Registry).
    /// </summary>
    property VcsConflictsEnabled: Boolean read FVcs.VcsConflictsEnabled write FVcs.VcsConflictsEnabled;
    /// <summary>Build anhalten, solange im Projekt Merge-Konflikte stehen (#1892, vcs.conflicts.blockBuild); nur mit
    /// VcsConflictsEnabled. Persönlich (Registry).</summary>
    property VcsConflictsBlockBuild: Boolean read FVcs.VcsConflictsBlockBuild write FVcs.VcsConflictsBlockBuild;
    /// <summary>Nach dem letzten Konflikt einer Datei (#1892, vcs.conflicts.markResolved): "ask" fragt, ob sie als
    /// gelöst markiert werden soll, "never" tut nichts, "always" markiert ohne Frage. Persönlich (Registry).
    /// </summary>
    property VcsConflictsMarkResolved: string read FVcs.VcsConflictsMarkResolved write FVcs.VcsConflictsMarkResolved;
    /// <summary>Modul-Schalter vcs.enabled (#1891): Versionsverwaltung; aus = keine Arbeitskopie, kein
    /// Branch beim Beginnen, keine Zeilenhistorie. Die Einzelschalter behalten ihre Werte.</summary>
    property VcsEnabled: Boolean read FVcs.VcsEnabled write FVcs.VcsEnabled;
    /// <summary>Leiste im Editor über erzeugten Dateien (#3855, vcs.generatedFiles). Persönlich (Registry).</summary>
    property VcsGeneratedFiles: Boolean read FVcs.VcsGeneratedFiles write FVcs.VcsGeneratedFiles;
    /// <summary>Dialog „Branch anlegen“ vor dem Anlegen bei „Beginnen“ zeigen (#1288, vcs.branch.confirm); aus =
    /// mit den Vorgaben ohne Dialog. Der Befehl „Branch anlegen …“ zeigt ihn immer. Persönlich (Registry).
    /// </summary>
    property VcsBranchConfirm: Boolean read FVcs.VcsBranchConfirm write FVcs.VcsBranchConfirm;
    /// <summary>Fenster „Atlas-Branches“ anbieten (#2586, vcs.branches.show): Stand je Branch, Umschalten und
    /// Aufräumen. Aus = kein Befehl, kein Menüeintrag, kein Fenster. Persönlich (Registry).</summary>
    property VcsBranchesShow: Boolean read FVcs.VcsBranchesShow write FVcs.VcsBranchesShow;
    /// <summary>Commit-Dialog der IDE beim Öffnen mit dem Vorschlag der Commit-Nachricht füllen (#2587,
    /// vcs.commitMessage.fillDialog), solange sein Feld leer ist oder nur das Präfix des Issues enthält. Persönlich
    /// (Registry).</summary>
    property VcsCommitMessageFillDialog: Boolean read FVcs.VcsCommitMessageFillDialog
      write FVcs.VcsCommitMessageFillDialog;
    /// <summary>Änderungen prüfen, sobald der Commit-Dialog der IDE aufgeht (#2585, vcs.checkChanges.beforeCommit); der
    /// Commit wartet nicht darauf. Persönlich (Registry).</summary>
    property VcsCheckChangesBeforeCommit: Boolean read FVcs.VcsCheckChangesBeforeCommit
      write FVcs.VcsCheckChangesBeforeCommit;
    /// <summary>„Änderungen prüfen“ meldet nur Befunde in geänderten Zeilen (#2585,
    /// vcs.checkChanges.changedLinesOnly). Persönlich (Registry).</summary>
    property VcsCheckChangesChangedLinesOnly: Boolean read FVcs.VcsCheckChangesChangedLinesOnly
      write FVcs.VcsCheckChangesChangedLinesOnly;
    /// <summary>Fenster „Atlas-Commits aufteilen“ (#2589, vcs.commitSplit, experimentell): nicht übertragene
    /// Änderungen auf mehrere Commits bzw. Änderungslisten verteilen. Persönlich (Registry).</summary>
    property VcsCommitSplit: Boolean read FVcs.VcsCommitSplit write FVcs.VcsCommitSplit;
    /// <summary>Fenster „Atlas-Vergleich“ (#2055, vcs.structuredDiff): zwei Stände einer Unit nach Klassen und Methoden
    /// vergleichen. Aus = kein Befehl, kein Menüeintrag, kein Fenster. Persönlich (Registry).</summary>
    property VcsStructuredDiff: Boolean read FVcs.VcsStructuredDiff write FVcs.VcsStructuredDiff;
    /// <summary>„Verschobene ausblenden“ im Fenster „Atlas-Vergleich“ ab Werk an (#2055,
    /// vcs.structuredDiff.hideMoved). Persönlich (Registry).</summary>
    property VcsStructuredDiffHideMoved: Boolean read FVcs.VcsStructuredDiffHideMoved
      write FVcs.VcsStructuredDiffHideMoved;
    /// <summary>Git: wovon der Branch abzweigt (#1289, vcs.branch.git.base): remote (vorher fetch, dann
    /// &lt;Remote&gt;/&lt;Hauptbranch&gt;), local (lokaler Hauptbranch, sonst origin; Verhalten vor #1289) oder
    /// current (aktueller Branch). Persönlich (Registry).</summary>
    property VcsBranchGitBase: string read FVcs.VcsBranchGitBase write FVcs.VcsBranchGitBase;
    /// <summary>Git: later (Upstream setzt der erste Push) oder now (gleich push --set-upstream) (#1289,
    /// vcs.branch.git.push).</summary>
    property VcsBranchGitPush: string read FVcs.VcsBranchGitPush write FVcs.VcsBranchGitPush;
    /// <summary>Git: offene Änderungen carry (mitnehmen), stash (vorher beiseitelegen) oder ask (nachfragen)
    /// (#1289, vcs.branch.git.uncommitted).</summary>
    property VcsBranchGitUncommitted: string read FVcs.VcsBranchGitUncommitted write FVcs.VcsBranchGitUncommitted;
    /// <summary>Git: Branch in eigenem Ordner über git worktree (#1289, vcs.branch.git.worktree).</summary>
    property VcsBranchGitWorktree: Boolean read FVcs.VcsBranchGitWorktree write FVcs.VcsBranchGitWorktree;
    /// <summary>Ordner für den worktree mit {repo}, {name}, {kennung}, relativ zur Wurzel der Arbeitskopie
    /// (#1289, vcs.branch.git.worktreeFolder).</summary>
    property VcsBranchGitWorktreeFolder: string read FVcs.VcsBranchGitWorktreeFolder
      write FVcs.VcsBranchGitWorktreeFolder;
    /// <summary>Git: Fehler suchen, die erst beim Zusammenführen mit dem Hauptbranch entstehen (#3637,
    /// vcs.mergeRisks): vor „Hauptbranch zusammenführen“ und nach dem Beenden eines Issues; aus = zusammenführen
    /// ohne Prüfung. Persönlich (Registry).</summary>
    property VcsMergeRisks: Boolean read FVcs.VcsMergeRisks write FVcs.VcsMergeRisks;
    /// <summary>Lokaler Verlauf (#4005, vcs.localHistory): gespeicherte Stände und Marken bei Build, Tests, Umbau und
    /// Befehlen von Git und SVN, nur auf diesem Rechner. Aus = nichts wird festgehalten; der bisherige Verlauf bleibt
    /// liegen. Persönlich (Registry).</summary>
    property VcsLocalHistory: Boolean read FVcs.VcsLocalHistory write FVcs.VcsLocalHistory;
    /// <summary>So viele Tage bleibt der lokale Verlauf (#4005, vcs.localHistory.days, 1–365).</summary>
    property VcsLocalHistoryDays: Integer read FVcs.VcsLocalHistoryDays write FVcs.VcsLocalHistoryDays;
    /// <summary>So viele Megabyte belegt der Verlauf eines Ordners höchstens (#4005, vcs.localHistory.maxMB,
    /// 10–100000).</summary>
    property VcsLocalHistoryMaxMB: Integer read FVcs.VcsLocalHistoryMaxMB write FVcs.VcsLocalHistoryMaxMB;
    /// <summary>Dateien und Ordner außerhalb des Verlaufs (#4005, vcs.localHistory.exclude): Masken mit * und ?, durch
    /// Semikolon getrennt; '' = keine.</summary>
    property VcsLocalHistoryExclude: string read FVcs.VcsLocalHistoryExclude write FVcs.VcsLocalHistoryExclude;
    /// <summary>Tracker beim Beginnen und Beenden nachführen (#1266, issues.syncState): Zustand, Zuweisung und
    /// Kommentar beim Beginnen, Dialog „… beenden“ mit Zielzustand und Kommentar, Kommentarfeld in der Vorschau;
    /// aus = „Beginnen“ und „Beenden“ ändern im Tracker nichts.</summary>
    property IssuesSyncState: Boolean read FIssues.IssuesSyncState write FIssues.IssuesSyncState;
    /// <summary>Name des Zustandsfeldes im YouTrack-Projekt (#1266, issues.stateField); '' = "State".</summary>
    property IssuesStateField: string read FIssues.IssuesStateField write FIssues.IssuesStateField;
    /// <summary>Name des Benutzerfeldes für die Zuständigkeit (#1266, issues.assigneeField); '' = "Assignee".
    /// </summary>
    property IssuesAssigneeField: string read FIssues.IssuesAssigneeField write FIssues.IssuesAssigneeField;
    /// <summary>Zustand beim Beginnen (#1266, issues.startState); '' = nicht ändern. GitHub: Label.</summary>
    property IssuesStartState: string read FIssues.IssuesStartState write FIssues.IssuesStartState;
    /// <summary>Beim Beginnen mir zuweisen (#1266, issues.assignOnStart).</summary>
    property IssuesAssignOnStart: Boolean read FIssues.IssuesAssignOnStart write FIssues.IssuesAssignOnStart;
    /// <summary>Kommentarvorlage beim Beginnen (#1266, issues.startComment); '' = kein Kommentar.</summary>
    property IssuesStartComment: string read FIssues.IssuesStartComment write FIssues.IssuesStartComment;
    /// <summary>Zielzustände im Beenden-Dialog (#1266, issues.endStates), mit Komma getrennt; '' = nur „Zustand
    /// nicht ändern“.</summary>
    property IssuesEndStates: string read FIssues.IssuesEndStates write FIssues.IssuesEndStates;
    /// <summary>Prüfzustände (#2126, #2127, issues.reviewStates), mit Komma getrennt: Ein Issue darin wartet auf
    /// die Prüfung; zurück in einen offenen Zustand gilt es als wieder offen. '' = keine.</summary>
    property IssuesReviewStates: string read FIssues.IssuesReviewStates write FIssues.IssuesReviewStates;
    /// <summary>Kommentarvorlage beim Beenden (#1266, issues.endComment) mit {branch}, {commits}, {pr}, {time};
    /// "\n" = neue Zeile.</summary>
    property IssuesEndComment: string read FIssues.IssuesEndComment write FIssues.IssuesEndComment;
    /// <summary>Kommentarvorlage beim Prüfen (#2126, issues.reviewComment) mit {build}, {tests}, {branch} und
    /// {kennung}; "\n" = neue Zeile.</summary>
    property IssuesReviewComment: string read FIssues.IssuesReviewComment write FIssues.IssuesReviewComment;
    /// <summary>Felder im Beenden-Dialog (#2123, issues.endFields), mit Komma getrennt; '' = keine.</summary>
    property IssuesEndFields: string read FIssues.IssuesEndFields write FIssues.IssuesEndFields;
    /// <summary>Erfasste Zeit im Beenden-Dialog buchen (#2123, issues.endTime) statt im Zeitdialog danach.
    /// </summary>
    property IssuesEndTime: Boolean read FIssues.IssuesEndTime write FIssues.IssuesEndTime;
    /// <summary>Wo GitHub den Zustand führt (#2134, issues.github.stateTarget): IssuesGitHubStateProject oder
    /// IssuesGitHubStateLabel.</summary>
    property IssuesGitHubStateTarget: string read FIssues.IssuesGitHubStateTarget
      write FIssues.IssuesGitHubStateTarget;
    /// <summary>GitHub-Projekt „owner/nummer“ für Zustand und Aufnahme (#2134, issues.github.project); '' =
    /// erstes Projekt des Issues.</summary>
    property IssuesGitHubProject: string read FIssues.IssuesGitHubProject write FIssues.IssuesGitHubProject;
    /// <summary>Issues ohne Projekt beim Beginnen aufnehmen (#2134, issues.github.addToProject).</summary>
    property IssuesGitHubAddToProject: Boolean read FIssues.IssuesGitHubAddToProject
      write FIssues.IssuesGitHubAddToProject;
    /// <summary>„Beginnen“ legt den Branch auf GitHub an und verknüpft ihn mit dem Issue (#2138,
    /// issues.github.linkBranch).</summary>
    property IssuesGitHubLinkBranch: Boolean read FIssues.IssuesGitHubLinkBranch
      write FIssues.IssuesGitHubLinkBranch;
    /// <summary>Vorbelegung der Felder einer Issue-Vorlage (#2137, issues.github.templateFields): "id=Text mit
    /// {version}, {ide}, {code}, {finding}, {stack}, {log}; …"; .atlas tracker.templateFields geht vor.</summary>
    property IssuesGitHubTemplateFields: string read FIssues.IssuesGitHubTemplateFields
      write FIssues.IssuesGitHubTemplateFields;
    /// <summary>Beenden-Dialog: Abschnitt „Pull Request anlegen“ vorab angehakt (#2136, issues.github.createPr).
    /// </summary>
    property IssuesGitHubCreatePr: Boolean read FIssues.IssuesGitHubCreatePr write FIssues.IssuesGitHubCreatePr;
    /// <summary>Ziel-Branch des Pull Requests (#2136, issues.github.prBase); '' = Standard-Branch.</summary>
    property IssuesGitHubPrBase: string read FIssues.IssuesGitHubPrBase write FIssues.IssuesGitHubPrBase;
    /// <summary>Textvorlage des Pull Requests (#2136, issues.github.prBody).</summary>
    property IssuesGitHubPrBody: string read FIssues.IssuesGitHubPrBody write FIssues.IssuesGitHubPrBody;
    /// <summary>Pull Request als Entwurf vorbelegen (#2136, issues.github.prDraft).</summary>
    property IssuesGitHubPrDraft: Boolean read FIssues.IssuesGitHubPrDraft write FIssues.IssuesGitHubPrDraft;
    /// <summary>Zeit für das aktuelle Issue erfassen und Buchen anbieten (#1267, issues.timeTracking); aus = weder
    /// Anzeige noch Datei noch Dialog.</summary>
    property IssuesTimeTracking: Boolean read FIssueWork.IssuesTimeTracking write FIssueWork.IssuesTimeTracking;
    /// <summary>Minuten ohne Eingabe, nach denen die Uhr anhält (#1267, issues.idleMinutes, 1–120).</summary>
    property IssuesIdleMinutes: Integer read FIssueWork.IssuesIdleMinutes write FIssueWork.IssuesIdleMinutes;
    /// <summary>Rundung der vorgeschlagenen Dauer in Minuten (#1267, issues.timeRounding, 1–60).</summary>
    property IssuesTimeRounding: Integer read FIssueWork.IssuesTimeRounding write FIssueWork.IssuesTimeRounding;
    /// <summary>Reiter „Diese Woche“ mit den eigenen Buchungen aus dem Tracker im Dialog „Offene Zeitbuchungen“
    /// (#2441, issues.timeWeek); aus = kein Reiter, keine Anfrage.</summary>
    property IssuesTimeWeek: Boolean read FIssueWork.IssuesTimeWeek write FIssueWork.IssuesTimeWeek;
    /// <summary>Checklisten in der Vorschau als Häkchen, Abhaken schreibt die Beschreibung zurück (#1273,
    /// issues.preview.checklists); aus = Liste als Text, nichts wird geschrieben.</summary>
    property IssuesPreviewChecklists: Boolean read FIssueWork.IssuesPreviewChecklists
      write FIssueWork.IssuesPreviewChecklists;
    /// <summary>issues.checklistTests: Punkte der Checkliste mit Tests verknüpfen (#2644).</summary>
    property IssuesChecklistTests: Boolean read FIssueWork.IssuesChecklistTests write FIssueWork.IssuesChecklistTests;
    /// <summary>issues.checklistTests.autoCheck: Belegte Punkte nach einem Testlauf abhaken (#2644).</summary>
    property IssuesChecklistTestsAutoCheck: Boolean read FIssueWork.IssuesChecklistTestsAutoCheck
      write FIssueWork.IssuesChecklistTestsAutoCheck;
    /// <summary>issues.finishCheck: Prüfung vor dem Beenden eines Issues (#2053).</summary>
    property IssuesFinishCheck: Boolean read FIssueWork.IssuesFinishCheck write FIssueWork.IssuesFinishCheck;
    /// <summary>issues.finishCheck.tests: Ergebnisse der betroffenen Tests (#2053).</summary>
    property IssuesFinishCheckTests: Boolean read FIssueWork.IssuesFinishCheckTests
      write FIssueWork.IssuesFinishCheckTests;
    /// <summary>issues.finishCheck.findings: neue Befunde in geänderten Zeilen (#2053).</summary>
    property IssuesFinishCheckFindings: Boolean read FIssueWork.IssuesFinishCheckFindings
      write FIssueWork.IssuesFinishCheckFindings;
    /// <summary>issues.finishCheck.timeoutSeconds: Zeitlimit der Prüfung (#2053, 5–120).</summary>
    property IssuesFinishCheckTimeoutSeconds: Integer read FIssueWork.IssuesFinishCheckTimeoutSeconds
      write FIssueWork.IssuesFinishCheckTimeoutSeconds;
    /// <summary>Fortschritt der Checkliste des aktuellen Issues im Statusfeld (#1273, issues.checklistStatus); aus =
    /// keine Zeile.</summary>
    property IssuesChecklistStatus: Boolean read FIssueWork.IssuesChecklistStatus
      write FIssueWork.IssuesChecklistStatus;
    /// <summary>Begonnenes Issue für KI-Assistenten in &lt;gitdir&gt;/atlas-current-issue.json bereitstellen (#2051,
    /// issues.shareWithAssistants); aus = keine Datei.</summary>
    property IssuesShareWithAssistants: Boolean read FIssueWork.IssuesShareWithAssistants
      write FIssueWork.IssuesShareWithAssistants;
    /// <summary>Beim Exception-Halt bekannte Fehler aus dem Tracker in der Exception-Leiste zeigen (#2460,
    /// issues.debugKnownErrors); aus = keine Suche.</summary>
    property IssuesDebugKnownErrors: Boolean read FIssueWork.IssuesDebugKnownErrors
      write FIssueWork.IssuesDebugKnownErrors;
    /// <summary>Zustand des aktuellen Issues im Statusfeld mit Menü der erlaubten Übergänge und Einträgen in der
    /// Befehlspalette (#2124, issues.statusState); aus = nur die Zeit.</summary>
    property IssuesStatusState: Boolean read FIssueWork.IssuesStatusState write FIssueWork.IssuesStatusState;
    /// <summary>Beim Beginnen in den laufenden Sprint des Boards aufnehmen (#2128, issues.sprintOnStart):
    /// IssuesSprintAsk (Vorgabe), IssuesSprintAlways oder IssuesSprintNever.</summary>
    property IssuesSprintOnStart: string read FIssueWork.IssuesSprintOnStart write FIssueWork.IssuesSprintOnStart;
    /// <summary>Offene Issues, die eine Unit nennen (#2139, issues.mentions): Leiste und Marken im Editor, Befehl
    /// „Offene Issues zu dieser Unit“; aus = keine Abfrage, kein Befehl.</summary>
    property IssuesMentions: Boolean read FIssueWork.IssuesMentions write FIssueWork.IssuesMentions;
    /// <summary>Auch Kommentare nach Nennungen durchsuchen (#2139, issues.mentions.comments).</summary>
    property IssuesMentionsComments: Boolean read FIssueWork.IssuesMentionsComments
      write FIssueWork.IssuesMentionsComments;
    /// <summary>Genauigkeit, ab der eine Zeile eine Marke bekommt (#2139, issues.mentions.minimumKind):
    /// cIssuesMentionUnit, cIssuesMentionSymbol (Vorgabe) oder cIssuesMentionLine.</summary>
    property IssuesMentionsMinimumKind: string read FIssueWork.IssuesMentionsMinimumKind
      write FIssueWork.IssuesMentionsMinimumKind;
    /// <summary>Verknüpfungen der Vorschau als Baum (#1279, issues.preview.links): hängt ab von, blockiert,
    /// Unteraufgaben mit Fortschritt, eingeklappt Duplikate und „bezieht sich auf“; dazu „Unteraufgabe anlegen …“
    /// und „Verknüpfen …“. Aus = flache Liste wie in #1264.</summary>
    property IssuesPreviewLinks: Boolean read FIssueWork.IssuesPreviewLinks write FIssueWork.IssuesPreviewLinks;
    /// <summary>Warnung beim Beginnen (#1279, issues.warnBlocked), wenn ein „hängt ab von“-Issue noch offen ist.
    /// </summary>
    property IssuesWarnBlocked: Boolean read FIssueWork.IssuesWarnBlocked write FIssueWork.IssuesWarnBlocked;
    /// <summary>Dockfenster „Atlas-Board“ mit Spalten und Karten (#1272, issues.board): Menü Ansicht › Atlas ›
    /// Board und Befehl Atlas.Board; aus = kein Menüeintrag, kein Befehl, keine Abfrage.</summary>
    property IssuesBoard: Boolean read FIssueWork.IssuesBoard write FIssueWork.IssuesBoard;
    /// <summary>Beim Ziehen einer Karte nachfragen (#1272, issues.board.confirmMove); aus = sofort verschieben.
    /// „Nicht mehr fragen“ im Dialog schaltet es ab.</summary>
    property IssuesBoardConfirmMove: Boolean read FIssueWork.IssuesBoardConfirmMove
      write FIssueWork.IssuesBoardConfirmMove;
    /// <summary>Board öffnet mit dem Filter „Nur meine“ (#1272, issues.board.onlyMine); aus = alle Karten.</summary>
    property IssuesBoardOnlyMine: Boolean read FIssueWork.IssuesBoardOnlyMine write FIssueWork.IssuesBoardOnlyMine;
    /// <summary>Issue-Fenster und Board in den Farben des IDE-Themas (#2131, issues.ideColors); aus = feste
    /// Atlas-Palette.</summary>
    property IssuesIdeColors: Boolean read FIssueWork.IssuesIdeColors write FIssueWork.IssuesIdeColors;
    /// <summary>Dockfenster „Atlas-Ablauf“ (#2125, issues.flowMap): Ablauf-Karte aus der Historie von YouTrack,
    /// Menü Ansicht › Atlas › Ablauf und Befehl Atlas.FlowMap; aus = kein Menüeintrag, kein Befehl, kein Abruf.
    /// </summary>
    property IssuesFlowMap: Boolean read FIssueWork.IssuesFlowMap write FIssueWork.IssuesFlowMap;
    /// <summary>Zeitraum der Ablauf-Karte in Tagen (#2125, issues.flowMap.days), cMinIssuesFlowMapDays bis
    /// cMaxIssuesFlowMapDays.</summary>
    property IssuesFlowMapDays: Integer read FIssueWork.IssuesFlowMapDays write FIssueWork.IssuesFlowMapDays;
    /// <summary>Ab so vielen Tagen im selben Zustand „liegt lange“ (#2125, issues.flowMap.stuckDays).</summary>
    property IssuesFlowMapStuckDays: Integer read FIssueWork.IssuesFlowMapStuckDays
      write FIssueWork.IssuesFlowMapStuckDays;
    /// <summary>Burndown-Linie in der Sprint-Kachel (#1277, issues.sprint.burndown); aus = nur Kopf und Zahlen.
    /// </summary>
    property IssuesSprintBurndown: Boolean read FIssueWork.IssuesSprintBurndown write FIssueWork.IssuesSprintBurndown;
    /// <summary>Burndown aus dem Bericht des Trackers zum Sprint, wo es einen gibt (#2441, issues.sprint.report); aus =
    /// immer eigene Rechnung, keine Anfrage nach dem Bericht.</summary>
    property IssuesSprintReport: Boolean read FIssueWork.IssuesSprintReport write FIssueWork.IssuesSprintReport;
    /// <summary>Vergleich mit dem vorherigen Sprint und Velocity der letzten drei (#1277, issues.sprint.compare);
    /// aus = kein früherer Sprint wird gefragt.</summary>
    property IssuesSprintCompare: Boolean read FIssueWork.IssuesSprintCompare write FIssueWork.IssuesSprintCompare;
    /// <summary>Issues in der Befehlspalette suchen (#1270, issues.paletteSearch): „#“ bzw. Projektkürzel mit „-“
    /// sucht im Tracker; aus = nur Befehle, ohne Netzzugriff.</summary>
    property IssuesPaletteSearch: Boolean read FIssueWork.IssuesPaletteSearch write FIssueWork.IssuesPaletteSearch;
    /// <summary>Kommentar-Editor (#1278, issues.commentEditor): Vorschläge für @ und #, Textbausteine, Vorschau und
    /// Entwürfe; aus = einfaches Textfeld, Strg+Enter sendet.</summary>
    property IssuesCommentEditor: Boolean read FIssueWork.IssuesCommentEditor write FIssueWork.IssuesCommentEditor;
    /// <summary>Textbausteine für Kommentare (#1278, issues.commentSnippets) als JSON-Liste [{"name",
    /// "text"}].</summary>
    property IssuesCommentSnippets: string read FIssueWork.IssuesCommentSnippets write FIssueWork.IssuesCommentSnippets;
    /// <summary>Reiter „Entwicklung“ in der Vorschau (#1269, issues.preview.development): Branches, Commits, Pull
    /// Requests und geänderte Units zum Issue; aus = Reiter fehlt, kein Log wird abgefragt.</summary>
    property IssuesPreviewDevelopment: Boolean read FIssueWork.IssuesPreviewDevelopment
      write FIssueWork.IssuesPreviewDevelopment;
    /// <summary>Feldleiste in der Vorschau (#2434, issues.preview.fields): alle Felder des Issues, jeder Wert per
    /// Klick änderbar; aus = Leiste fehlt, die Felder werden nicht abgefragt.</summary>
    property IssuesPreviewFields: Boolean read FIssueWork.IssuesPreviewFields write FIssueWork.IssuesPreviewFields;
    /// <summary>Felder, die in der Feldleiste fehlen (#2434, issues.preview.hiddenFields): Namen, mit Komma
    /// getrennt, ohne Groß-/Kleinschreibung verglichen; '' = alle zeigen.</summary>
    property IssuesPreviewHiddenFields: string read FIssueWork.IssuesPreviewHiddenFields
      write FIssueWork.IssuesPreviewHiddenFields;
    /// <summary>Reiter „Verlauf“ in der Vorschau (#2451, issues.preview.history): wer wann welches Feld geändert
    /// hat; aus = Reiter fehlt, der Verlauf wird nicht abgefragt.</summary>
    property IssuesPreviewHistory: Boolean read FIssueWork.IssuesPreviewHistory write FIssueWork.IssuesPreviewHistory;
    /// <summary>Textfelder des Issues (#3640, issues.preview.textFields) als eigene Abschnitte unter der
    /// Beschreibung; aus = nur die Beschreibung, auch ohne Akzeptanzkriterien.</summary>
    property IssuesPreviewTextFields: Boolean read FIssueWork.IssuesPreviewTextFields
      write FIssueWork.IssuesPreviewTextFields;
    /// <summary>Textfelder, die in der Vorschau fehlen (#3640, issues.preview.hiddenTextFields): Namen, mit Komma
    /// getrennt, ohne Groß-/Kleinschreibung verglichen; '' = alle zeigen.</summary>
    property IssuesPreviewHiddenTextFields: string read FIssueWork.IssuesPreviewHiddenTextFields
      write FIssueWork.IssuesPreviewHiddenTextFields;
    /// <summary>Textfelder mit Akzeptanzkriterien (#3640, issues.acceptanceFields): Namen, mit Komma getrennt, ohne
    /// Groß-/Kleinschreibung verglichen; '' = keines.</summary>
    property IssuesAcceptanceFields: string read FIssueWork.IssuesAcceptanceFields
      write FIssueWork.IssuesAcceptanceFields;
    /// <summary>Bilder der Personen (#2455, issues.avatars) in Vorschau, Board, „Meine Issues“, Personensuche und
    /// Meldungen, ohne Bild ein Kreis mit Initialen; aus = nur Namen, kein Bild wird geladen.</summary>
    property IssuesAvatars: Boolean read FIssueWork.IssuesAvatars write FIssueWork.IssuesAvatars;
    /// <summary>Stimmen und Reaktionen in der Vorschau (#2457, issues.reactions) zeigen und per Klick setzen; aus =
    /// weder Abzeichen noch Reaktionen.</summary>
    property IssuesReactions: Boolean read FIssueWork.IssuesReactions write FIssueWork.IssuesReactions;
    /// <summary>„Zusammenfassen“ im Fenster „Atlas-Issue“ (#2462, issues.aiSummary) über den KI-Anbieter des
    /// Moduls KI-Assistenten; aus = kein Knopf, nichts geht an den Anbieter.</summary>
    property IssuesAiSummary: Boolean read FIssueWork.IssuesAiSummary write FIssueWork.IssuesAiSummary;
    /// <summary>Knopf „Zusammenfassen“ in der Werkzeugleiste ab so vielen Kommentaren (#2462,
    /// issues.aiSummary.minComments); im Kontextmenü immer.</summary>
    property IssuesAiSummaryMinComments: Integer read FIssueWork.IssuesAiSummaryMinComments
      write FIssueWork.IssuesAiSummaryMinComments;
    /// <summary>Änderungen an meinen Issues melden (#1271, issues.notify): Atlas fragt jede Tracker-Verbindung alle
    /// IssuesNotifyIntervalMinutes und meldet neue Kommentare, Zuweisungen und Zustandswechsel in der
    /// Benachrichtigungszentrale; aus (Vorgabe) = keine Abfrage.</summary>
    property IssuesNotify: Boolean read FIssueWork.IssuesNotify write FIssueWork.IssuesNotify;
    /// <summary>Abstand der Abfrage in Minuten (#1271, issues.notify.intervalMinutes), MinIssuesNotifyMinutes bis
    /// MaxIssuesNotifyMinutes.</summary>
    property IssuesNotifyIntervalMinutes: Integer read FIssueWork.IssuesNotifyIntervalMinutes
      write FIssueWork.IssuesNotifyIntervalMinutes;
    /// <summary>So viele Tage bleiben Meldungen in der Benachrichtigungszentrale, auch nach einem Neustart (#3743,
    /// issues.notify.historyDays); 0 = nur für diese Sitzung.</summary>
    property IssuesNotifyHistoryDays: Integer read FIssueWork.IssuesNotifyHistoryDays
      write FIssueWork.IssuesNotifyHistoryDays;
    /// <summary>Beobachtete Issues (#1271, issues.notify.scope): IssuesNotifyAssigned, IssuesNotifyAssignedOrCreated
    /// (Vorgabe) oder IssuesNotifyWatched.</summary>
    property IssuesNotifyScope: string read FIssueWork.IssuesNotifyScope write FIssueWork.IssuesNotifyScope;
    /// <summary>Wieder geöffnete Issues hervorheben (#2127, issues.reopened): Marke „wieder offen“ in „Meine
    /// Issues“ mit dem neuesten Kommentar und „Weiterarbeiten“ auf dem alten Branch, Grund in der Meldung; aus =
    /// wie bisher.</summary>
    property IssuesReopened: Boolean read FIssueWork.IssuesReopened write FIssueWork.IssuesReopened;
    /// <summary>Beim Prüfen bauen und die betroffenen Tests laufen lassen (#2126, issues.reviewBuild); aus = nur
    /// Branch wechseln und entscheiden.</summary>
    property IssuesReviewBuild: Boolean read FIssueWork.IssuesReviewBuild write FIssueWork.IssuesReviewBuild;
    /// <summary>„An Issue anhängen …“ (#1276, issues.attach): Bildschirmfoto, Formular, Log, Debug-Notiz und
    /// Exception-Verlauf an ein Issue hängen; aus = der Befehl fehlt überall.</summary>
    property IssuesAttach: Boolean read FIssueWork.IssuesAttach write FIssueWork.IssuesAttach;
    /// <summary>Vorgeschlagene Logdateien (#1276, issues.attach.logFiles), getrennt durch „;“, mit $(ProjectDir)
    /// und * (TAtlasAttachLog.Candidates); '' = keine.</summary>
    property IssuesAttachLogFiles: string read FIssueWork.IssuesAttachLogFiles write FIssueWork.IssuesAttachLogFiles;
    /// <summary>Bilder höchstens so breit (#1276, issues.attach.maxImageWidth, MinAttachImageWidth bis
    /// MaxAttachImageWidth).</summary>
    property IssuesAttachMaxImageWidth: Integer read FIssueWork.IssuesAttachMaxImageWidth
      write FIssueWork.IssuesAttachMaxImageWidth;
    /// <summary>„Per Klick wählen“ holt das debuggte Programm nach vorn (issues.attach.raiseProgram).</summary>
    property IssuesAttachRaiseProgram: Boolean read FIssueWork.IssuesAttachRaiseProgram
      write FIssueWork.IssuesAttachRaiseProgram;
    /// <summary>Willkommensseite frei anordnen (#767, welcomePage.customLayout): Bearbeitungsleiste „Seite
    /// anpassen“, Rechtsklick „Ausblenden“ und Befehl Atlas.WelcomeCustomize; aus = festes Atlas-Layout.</summary>
    property WelcomePageCustomLayout: Boolean read FWelcome.WelcomePageCustomLayout
      write FWelcome.WelcomePageCustomLayout;
    /// <summary>Spalten des aktiven Layouts (#767, welcomePage.columns, 1–3).</summary>
    property WelcomePageColumns: Integer read FWelcome.WelcomePageColumns write FWelcome.WelcomePageColumns;
    /// <summary>Gespeicherte Layouts als JSON-Liste (#767, welcomePage.layouts); '' = nur das Layout „Standard“
    /// mit den Plätzen von Atlas.</summary>
    property WelcomePageLayouts: string read FWelcome.WelcomePageLayouts write FWelcome.WelcomePageLayouts;
    /// <summary>Name des aktiven Layouts (#767, welcomePage.activeLayout); unbekannt = das erste Layout.</summary>
    property WelcomePageActiveLayout: string read FWelcome.WelcomePageActiveLayout
      write FWelcome.WelcomePageActiveLayout;
    /// <summary>Benachrichtigungszentrale (#601, notifications.enabled): Hinweise sammeln, Zähler im
    /// Atlas-Statusfeld, Liste und Befehl Atlas.Notifications; aus = jede Funktion zeigt ihre Einblendung wie
    /// vor #601, nichts wird gesammelt.</summary>
    property Notifications: Boolean read FGeneral.Notifications write FGeneral.Notifications;
    /// <summary>Verhalten je Quelle (#601, notifications.sources): "quelle=verhalten" mit Komma getrennt,
    /// verhalten show, collect oder off; nicht genannte Quellen zeigen (show).</summary>
    property NotificationsSources: string read FGeneral.NotificationsSources write FGeneral.NotificationsSources;
    /// <summary>Höchstens so viele Einträge in der Liste (#601, notifications.maxEntries, 10–1000).</summary>
    property NotificationsMaxEntries: Integer read FGeneral.NotificationsMaxEntries
      write FGeneral.NotificationsMaxEntries;
    /// <summary>Tastenkürzel für die Liste der Benachrichtigungen (#601, TShortCut, 0 = keins); Vorrang wie die
    /// Editorbefehle (EditorKeysPriority, #399).</summary>
    property NotificationsKey: Integer read FNavigationKeys.NotificationsKey write FNavigationKeys.NotificationsKey;
    /// <summary>Einstellungen exportieren, importieren und zurücksetzen (#723, settings.exportImport): Befehle der
    /// Befehlspalette, Knöpfe der Optionsseite und Kontextmenü „Auf Standard zurücksetzen“; aus = alles davon
    /// verschwindet samt Tipps.</summary>
    property SettingsExportImport: Boolean read FGeneral.SettingsExportImport write FGeneral.SettingsExportImport;
    /// <summary>Geänderte Werte auf der Optionsseite mit einem Punkt vor der Beschriftung markieren (#723,
    /// settings.markModified).</summary>
    property SettingsMarkModified: Boolean read FGeneral.SettingsMarkModified write FGeneral.SettingsMarkModified;
    /// <summary>Suchfeld über dem Baum der Optionsseite und Suche auf der Übersicht „Atlas“ (#1884,
    /// settings.search).</summary>
    property SettingsSearch: Boolean read FGeneral.SettingsSearch write FGeneral.SettingsSearch;
    /// <summary>Präfix @ in der Befehlspalette listet Einstellungen (#1884, palette.settingsPrefix).</summary>
    property PaletteSettingsPrefix: Boolean read FGeneral.PaletteSettingsPrefix write FGeneral.PaletteSettingsPrefix;
    /// <summary>Modul Hilfe (#1886, help.enabled): F1 auf Befund, Einstellung und Atlas-Fenster.</summary>
    property HelpEnabled: Boolean read FGeneral.HelpEnabled write FGeneral.HelpEnabled;
    /// <summary>Quelle der Hilfe (#1886, help.source): cHelpSourceOnline oder cHelpSourceLocal.</summary>
    property HelpSource: string read FGeneral.HelpSource write FGeneral.HelpSource;
    /// <summary>Fenster „Atlas-Doku“ anbieten (#2430, help.docBrowser).</summary>
    property HelpDocBrowser: Boolean read FGeneral.HelpDocBrowser write FGeneral.HelpDocBrowser;
    /// <summary>Auswahl im Fenster „Atlas-Doku“ folgt dem Cursor (#2430, help.docBrowser.linkWithEditor).</summary>
    property HelpDocBrowserLinkWithEditor: Boolean read FGeneral.HelpDocBrowserLinkWithEditor
      write FGeneral.HelpDocBrowserLinkWithEditor;
    /// <summary>Kleinste gezeigte Sichtbarkeit (#2430, help.docBrowser.visibility): cDocVisibility…, Vorgabe alle.
    /// Name in der Ablage HelpDocBrowserMembers: Unter dem früheren Namen HelpDocBrowserVisibility steht bei fast allen
    /// Installationen die alte Vorgabe „public“, weil Save alle Werte schreibt; er gilt bewusst nicht mehr.</summary>
    property HelpDocBrowserVisibility: string read FGeneral.HelpDocBrowserVisibility
      write FGeneral.HelpDocBrowserVisibility;
    /// <summary>Zustand: Das Fenster „Atlas-Doku“ wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.docBrowserWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    property DocBrowserWindowPlaced: Boolean read FGeneral.DocBrowserWindowPlaced
      write FGeneral.DocBrowserWindowPlaced;
    /// <summary>Zustand: Das Fenster „Atlas-Doku“ zeigt den Baum nach Ordnern statt flach nach Projekt (#3885,
    /// ui.docBrowserByFolder).</summary>
    property DocBrowserByFolder: Boolean read FGeneral.DocBrowserByFolder write FGeneral.DocBrowserByFolder;
    /// <summary>Kommandozeilen-Compiler prüfen (#1822, diagnostics.editionCheck): ohne dcc32/dcc64 Hinweis und
    /// Projektaufgaben mit dcc oder MSBuild abgeschaltet.</summary>
    property DiagnosticsEditionCheck: Boolean read FGeneral.DiagnosticsEditionCheck
      write FGeneral.DiagnosticsEditionCheck;
    /// <summary>Hinweis „kein Kommandozeilen-Compiler“ wurde gezeigt (#1822, Zustand).</summary>
    property EditionNoticeShown: Boolean read FGeneral.EditionNoticeShown write FGeneral.EditionNoticeShown;
    /// <summary>Vor jedem Import und vor „Alles zurücksetzen“ den aktuellen Stand als Datei sichern (#723,
    /// settings.backupBeforeImport; %APPDATA%\Atlas\Backups).</summary>
    property SettingsBackupBeforeImport: Boolean read FGeneral.SettingsBackupBeforeImport
      write FGeneral.SettingsBackupBeforeImport;
    /// <summary>Zugangsdaten beim Export (#723, settings.exportSecrets): "omit" lässt sie aus, "placeholder"
    /// schreibt den Platzhalter.</summary>
    property SettingsExportSecrets: string read FGeneral.SettingsExportSecrets write FGeneral.SettingsExportSecrets;
    /// <summary>Schattentext-Vorschläge über einen KI-Anbieter (assistants.inlineSuggestions); aus = kein
    /// Netzverkehr.</summary>
    property AssistantsInlineSuggestions: Boolean read FAssistants.AssistantsInlineSuggestions
      write FAssistants.AssistantsInlineSuggestions;
    /// <summary>Anbieter (assistants.provider), einer aus cAssistantsProviderNames.</summary>
    property AssistantsProvider: string read FAssistants.AssistantsProvider write FAssistants.AssistantsProvider;
    /// <summary>Modell des Anbieters (assistants.model).</summary>
    property AssistantsModel: string read FAssistants.AssistantsModel write FAssistants.AssistantsModel;
    /// <summary>Zeilen um die Schreibmarke, die an den Anbieter gehen (assistants.contextLines).</summary>
    property AssistantsContextLines: Integer read FAssistants.AssistantsContextLines
      write FAssistants.AssistantsContextLines;
    /// <summary>Muster für Dateien, aus denen nichts gesendet wird (assistants.exclude), durch Semikolon getrennt.
    /// </summary>
    property AssistantsExclude: string read FAssistants.AssistantsExclude write FAssistants.AssistantsExclude;
    /// <summary>Höchstzahl der Anfragen je Tag (assistants.dailyLimit).</summary>
    property AssistantsDailyLimit: Integer read FAssistants.AssistantsDailyLimit write FAssistants.AssistantsDailyLimit;
    /// <summary>Adresse des OpenAI-kompatiblen Servers (assistants.openaiCompatible.url, #2056).</summary>
    property AssistantsOpenAiUrl: string read FAssistants.AssistantsOpenAiUrl write FAssistants.AssistantsOpenAiUrl;
    /// <summary>Modell beim OpenAI-kompatiblen Server (assistants.openaiCompatible.model); leer = keine Anfrage.
    /// </summary>
    property AssistantsOpenAiModel: string read FAssistants.AssistantsOpenAiModel
      write FAssistants.AssistantsOpenAiModel;
    /// <summary>Zeitlimit je Anfrage an den OpenAI-kompatiblen Server (assistants.openaiCompatible.timeoutMs).
    /// </summary>
    property AssistantsOpenAiTimeoutMs: Integer read FAssistants.AssistantsOpenAiTimeoutMs
      write FAssistants.AssistantsOpenAiTimeoutMs;
    /// <summary>Wer einfache Aufgaben übernimmt (assistants.textSource, #2744), einer aus cAssistantsTextSources.
    /// </summary>
    property AssistantsTextSource: string read FAssistants.AssistantsTextSource write FAssistants.AssistantsTextSource;
    /// <summary>Anbieter der IDE (Smart CodeInsight) für einfache Aufgaben nutzen (assistants.ideProvider, #2744).
    /// </summary>
    property AssistantsIdeProvider: Boolean read FAssistants.AssistantsIdeProvider
      write FAssistants.AssistantsIdeProvider;
    /// <summary>Name des Anbieters der IDE (assistants.ideProvider.name); leer = erster aktive.</summary>
    property AssistantsIdeProviderName: string read FAssistants.AssistantsIdeProviderName
      write FAssistants.AssistantsIdeProviderName;
    /// <summary>Eigenen Anbieter bei Smart CodeInsight der IDE anmelden (assistants.registerInIde, #2745).</summary>
    property AssistantsRegisterInIde: Boolean read FAssistants.AssistantsRegisterInIde
      write FAssistants.AssistantsRegisterInIde;
    /// <summary>Checkliste beim Beenden eines Issues vom KI-Anbieter einschätzen lassen (assistants.finishCheck,
    /// #2053).</summary>
    property AssistantsFinishCheck: Boolean read FAssistants.AssistantsFinishCheck
      write FAssistants.AssistantsFinishCheck;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasPluginSettings }

procedure TAtlasPluginSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  FCompletion.Exchange(AIo);
  FEditingKeys.Exchange(AIo);
  FKeyPriorities.Exchange(AIo);
  FEditorTyping.Exchange(AIo);
  FGeneralServer.Exchange(AIo);
  FHighlighting.Exchange(AIo);
  FEditorInsight.Exchange(AIo);
  FBookmarks.Exchange(AIo);
  FNavigationKeys.Exchange(AIo);
  FEditorNavigation.Exchange(AIo);
  FRules.Exchange(AIo);
  FBuild.Exchange(AIo);
  FCodeActions.Exchange(AIo);
  FDebug.Exchange(AIo);
  FSnippets.Exchange(AIo);
  FGeneral.Exchange(AIo);
  FUnitSearch.Exchange(AIo);
  FStickyScroll.Exchange(AIo);
  FEditorView.Exchange(AIo);
  FIssues.Exchange(AIo);
  FWelcome.Exchange(AIo);
  FWelcomeTiles.Exchange(AIo);
  FIssueWork.Exchange(AIo);
  FVcs.Exchange(AIo);
  FAssistants.Exchange(AIo);
end;

class function TAtlasPluginSettings.Defaults: TAtlasPluginSettings;
begin
  Result.FCompletion := TAtlasPluginCompletionSettings.Defaults;
  Result.FEditingKeys := TAtlasPluginEditingKeysSettings.Defaults;
  Result.FKeyPriorities := TAtlasPluginKeyPrioritiesSettings.Defaults;
  Result.FEditorTyping := TAtlasPluginEditorTypingSettings.Defaults;
  Result.FGeneralServer := TAtlasPluginGeneralServerSettings.Defaults;
  Result.FHighlighting := TAtlasPluginHighlightingSettings.Defaults;
  Result.FEditorInsight := TAtlasPluginEditorInsightSettings.Defaults;
  Result.FBookmarks := TAtlasPluginBookmarksSettings.Defaults;
  Result.FNavigationKeys := TAtlasPluginNavigationKeysSettings.Defaults;
  Result.FEditorNavigation := TAtlasPluginEditorNavigationSettings.Defaults;
  Result.FRules := TAtlasPluginRulesSettings.Defaults;
  Result.FBuild := TAtlasPluginBuildSettings.Defaults;
  Result.FCodeActions := TAtlasPluginCodeActionsSettings.Defaults;
  Result.FDebug := TAtlasPluginDebugSettings.Defaults;
  Result.FSnippets := TAtlasPluginSnippetsSettings.Defaults;
  Result.FGeneral := TAtlasPluginGeneralSettings.Defaults;
  Result.FUnitSearch := TAtlasPluginUnitSearchSettings.Defaults;
  Result.FStickyScroll := TAtlasPluginStickyScrollSettings.Defaults;
  Result.FEditorView := TAtlasPluginEditorViewSettings.Defaults;
  Result.FIssues := TAtlasPluginIssuesSettings.Defaults;
  Result.FWelcome := TAtlasPluginWelcomeSettings.Defaults;
  Result.FWelcomeTiles := TAtlasPluginWelcomeTilesSettings.Defaults;
  Result.FIssueWork := TAtlasPluginIssueWorkSettings.Defaults;
  Result.FVcs := TAtlasPluginVcsSettings.Defaults;
  Result.FAssistants := TAtlasPluginAssistantsSettings.Defaults;
end;

procedure TAtlasPluginSettings.Normalize;
begin
  FCompletion.Normalize;
  FEditingKeys.Normalize;
  FEditorTyping.Normalize;
  FGeneralServer.Normalize;
  FHighlighting.Normalize;
  FEditorInsight.Normalize;
  FBookmarks.Normalize;
  FNavigationKeys.Normalize;
  FEditorNavigation.Normalize;
  FRules.Normalize;
  FBuild.Normalize;
  FCodeActions.Normalize;
  FDebug.Normalize;
  FGeneral.Normalize;
  FUnitSearch.Normalize;
  FStickyScroll.Normalize;
  FEditorView.Normalize;
  FIssues.Normalize;
  FWelcome.Normalize;
  FWelcomeTiles.Normalize;
  FIssueWork.Normalize;
  FVcs.Normalize;
  FAssistants.Normalize;
end;

procedure TAtlasPluginSettings.LoadFrom(const AStore: TAtlasSettingsIo);
begin
  Self := Defaults;
  Exchange(TAtlasSettingsExchange.Reader(AStore));
  Normalize;
end;

procedure TAtlasPluginSettings.SaveTo(const AStore: TAtlasSettingsIo);
begin
  Normalize;
  Exchange(TAtlasSettingsExchange.Writer(AStore));
end;

function TAtlasPluginSettings.StatusTogglesOnRightClick: Boolean;
begin
  Result := not SameText(Trim(StatusFieldToggles), 'doubleClick');
end;

function TAtlasPluginSettings.StatusTogglesOnDoubleClick: Boolean;
begin
  Result := not SameText(Trim(StatusFieldToggles), 'rightClick');
end;

function TAtlasPluginSettings.IndexProgressInField: Boolean;
begin
  Result := StatusField and SameText(Trim(IndexProgressPlace), 'statusField');
end;

function TAtlasPluginSettings.IndexProgressInMenu: Boolean;
begin
  Result := SameText(Trim(IndexProgressPlace), 'menu') or
    (not StatusField and SameText(Trim(IndexProgressPlace), 'statusField'));
end;

function TAtlasPluginSettings.ProblemMarksOn: Boolean;
begin
  Result := Enabled and Problems;
end;

function TAtlasPluginSettings.TrackLinesOn: Boolean;
begin
  Result := Enabled and TrackLines;
end;

end.
