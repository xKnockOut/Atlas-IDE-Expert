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
    cDefaultIssuesAiSummaryComments = Atlas.Plugin.Settings.Values.Issues.cDefaultIssuesAiSummaryComments;
    cIssuesNotifyAssigned = Atlas.Plugin.Settings.Values.Issues.cIssuesNotifyAssigned;
    cIssuesNotifyAssignedOrCreated = Atlas.Plugin.Settings.Values.Issues.cIssuesNotifyAssignedOrCreated;
    cIssuesNotifyWatched = Atlas.Plugin.Settings.Values.Issues.cIssuesNotifyWatched;
    cIssuesSprintAsk = Atlas.Plugin.Settings.Values.Issues.cIssuesSprintAsk;
    cIssuesSprintAlways = Atlas.Plugin.Settings.Values.Issues.cIssuesSprintAlways;
    cIssuesSprintNever = Atlas.Plugin.Settings.Values.Issues.cIssuesSprintNever;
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
    property Enabled: Boolean read FCompletion.Enabled write FCompletion.Enabled;
    property VisibleRows: Integer read FCompletion.VisibleRows write FCompletion.VisibleRows;
    property ListWidth: Integer read FCompletion.ListWidth write FCompletion.ListWidth;
    property PanelWidth: Integer read FCompletion.PanelWidth write FCompletion.PanelWidth;
    property PanelCollapsed: Boolean read FCompletion.PanelCollapsed write FCompletion.PanelCollapsed;
    property SelectionMarker: Boolean read FCompletion.SelectionMarker write FCompletion.SelectionMarker;
    property AutoParentheses: Boolean read FCompletion.AutoParentheses write FCompletion.AutoParentheses;
    property FixCase: Boolean read FCompletion.FixCase write FCompletion.FixCase;
    property CommitCharacters: Boolean read FCompletion.CommitCharacters write FCompletion.CommitCharacters;
    property AutoUses: Boolean read FCompletion.AutoUses write FCompletion.AutoUses;
    property ParameterHints: Boolean read FCompletion.ParameterHints write FCompletion.ParameterHints;
    property FormatPlaceholders: Boolean read FCompletion.FormatPlaceholders write FCompletion.FormatPlaceholders;
    /// <summary>Erlaubte Werte im Parameter-Hint (#2584).</summary>
    property ParameterValues: Boolean read FCompletion.ParameterValues write FCompletion.ParameterValues;
    property FormatSpecifiers: Boolean read FCompletion.FormatSpecifiers write FCompletion.FormatSpecifiers;
    property OpenDelayMs: Integer read FCompletion.OpenDelayMs write FCompletion.OpenDelayMs;
    property PaletteKey: Integer read FEditingKeys.PaletteKey write FEditingKeys.PaletteKey;
    property CheckKey: Integer read FEditingKeys.CheckKey write FEditingKeys.CheckKey;
    property PaletteKeyPriority: Boolean read FKeyPriorities.PaletteKeyPriority write FKeyPriorities.PaletteKeyPriority;
    property CheckKeyPriority: Boolean read FKeyPriorities.CheckKeyPriority write FKeyPriorities.CheckKeyPriority;
    property CompletionKey: Integer read FEditingKeys.CompletionKey write FEditingKeys.CompletionKey;
    property SignatureKey: Integer read FEditingKeys.SignatureKey write FEditingKeys.SignatureKey;
    property CompletionKeyPriority: Boolean read FKeyPriorities.CompletionKeyPriority
      write FKeyPriorities.CompletionKeyPriority;
    property SignatureKeyPriority: Boolean read FKeyPriorities.SignatureKeyPriority
      write FKeyPriorities.SignatureKeyPriority;
    property FilterChips: Boolean read FCompletion.FilterChips write FCompletion.FilterChips;
    property Learning: Boolean read FCompletion.Learning write FCompletion.Learning;
    property Favorites: Boolean read FCompletion.Favorites write FCompletion.Favorites;
    property GroupInherited: Boolean read FCompletion.GroupInherited write FCompletion.GroupInherited;
    property CompletionVariantBranch: Boolean read FCompletion.CompletionVariantBranch
      write FCompletion.CompletionVariantBranch;
    property CompletionExpectedTypeGroups: Boolean read FCompletion.CompletionExpectedTypeGroups
      write FCompletion.CompletionExpectedTypeGroups;
    property CompletionListMode: string read FCompletion.CompletionListMode write FCompletion.CompletionListMode;
    property CompletionListScope: string read FCompletion.CompletionListScope write FCompletion.CompletionListScope;
    property SuggestionsLearned: Boolean read FCompletion.SuggestionsLearned write FCompletion.SuggestionsLearned;
    property SuggestionsGuard: Boolean read FCompletion.SuggestionsGuard write FCompletion.SuggestionsGuard;
    property SuggestionsDelayMs: Integer read FCompletion.SuggestionsDelayMs write FCompletion.SuggestionsDelayMs;
    property SuggestionsMinShare: Integer read FCompletion.SuggestionsMinShare write FCompletion.SuggestionsMinShare;
    property SuggestionsMinCount: Integer read FCompletion.SuggestionsMinCount write FCompletion.SuggestionsMinCount;
    property SuggestionsLearnFromUsage: Boolean read FCompletion.SuggestionsLearnFromUsage
      write FCompletion.SuggestionsLearnFromUsage;
    property Preview: Boolean read FCompletion.Preview write FCompletion.Preview;
    property HoverTooltip: Boolean read FEditorTyping.HoverTooltip write FEditorTyping.HoverTooltip;
    property HangThresholdMs: Integer read FGeneralServer.HangThresholdMs write FGeneralServer.HangThresholdMs;
    property ProviderTimeLimitMs: Integer read FGeneralServer.ProviderTimeLimitMs
      write FGeneralServer.ProviderTimeLimitMs;
    property HangHint: Boolean read FGeneralServer.HangHint write FGeneralServer.HangHint;
    property ReloadExternal: Boolean read FEditorTyping.ReloadExternal write FEditorTyping.ReloadExternal;
    property PairColors: Boolean read FHighlighting.PairColors write FHighlighting.PairColors;
    property InactiveDim: Boolean read FHighlighting.InactiveDim write FHighlighting.InactiveDim;
    property OpenForEdits: Boolean read FEditorTyping.OpenForEdits write FEditorTyping.OpenForEdits;
    property InlayHints: Boolean read FEditorInsight.InlayHints write FEditorInsight.InlayHints;
    property InlayTypeHints: Boolean read FEditorInsight.InlayTypeHints write FEditorInsight.InlayTypeHints;
    property InlayDefineHints: Boolean read FEditorInsight.InlayDefineHints write FEditorInsight.InlayDefineHints;
    property InlayCharHints: Boolean read FEditorInsight.InlayCharHints write FEditorInsight.InlayCharHints;
    property InlayMethodHints: Boolean read FEditorInsight.InlayMethodHints write FEditorInsight.InlayMethodHints;
    property BlockEndLabels: Boolean read FEditorTyping.BlockEndLabels write FEditorTyping.BlockEndLabels;
    property BlockEndLabelsMinLines: Integer read FEditorTyping.BlockEndLabelsMinLines
      write FEditorTyping.BlockEndLabelsMinLines;
    property DimUnusedUses: Boolean read FEditorTyping.DimUnusedUses write FEditorTyping.DimUnusedUses;
    property HighlightMovableUses: Boolean read FEditorTyping.HighlightMovableUses
      write FEditorTyping.HighlightMovableUses;
    property RecursionMarkers: Boolean read FEditorTyping.RecursionMarkers write FEditorTyping.RecursionMarkers;
    property RecursionMarkersDepth: Integer read FEditorTyping.RecursionMarkersDepth
      write FEditorTyping.RecursionMarkersDepth;
    property Notes: Boolean read FEditorInsight.Notes write FEditorInsight.Notes;
    property BookmarksNamed: Boolean read FBookmarks.BookmarksNamed write FBookmarks.BookmarksNamed;
    property BookmarksShared: Boolean read FBookmarks.BookmarksShared write FBookmarks.BookmarksShared;
    property BookmarkKey: Integer read FNavigationKeys.BookmarkKey write FNavigationKeys.BookmarkKey;
    property HideElementKey: Integer read FNavigationKeys.HideElementKey write FNavigationKeys.HideElementKey;
    property SearchReplaceIde: Boolean read FEditorNavigation.SearchReplaceIde write FEditorNavigation.SearchReplaceIde;
    property SearchResultsInMessages: Boolean read FEditorNavigation.SearchResultsInMessages
      write FEditorNavigation.SearchResultsInMessages;
    property SearchResultsByRoutine: Boolean read FEditorNavigation.SearchResultsByRoutine
      write FEditorNavigation.SearchResultsByRoutine;
    property SearchFormHitsInDesigner: Boolean read FEditorNavigation.SearchFormHitsInDesigner
      write FEditorNavigation.SearchFormHitsInDesigner;
    property SearchReplace: Boolean read FEditorNavigation.SearchReplace write FEditorNavigation.SearchReplace;
    property SearchRegex: Boolean read FEditorNavigation.SearchRegex write FEditorNavigation.SearchRegex;
    property SearchHistory: Integer read FEditorNavigation.SearchHistory write FEditorNavigation.SearchHistory;
    property SearchKeptResults: Integer read FEditorNavigation.SearchKeptResults
      write FEditorNavigation.SearchKeptResults;
    property SearchMultiFile: Boolean read FEditorNavigation.SearchMultiFile write FEditorNavigation.SearchMultiFile;
    property SearchFileMasks: Boolean read FEditorNavigation.SearchFileMasks write FEditorNavigation.SearchFileMasks;
    property SearchFileMasksDefault: string read FEditorNavigation.SearchFileMasksDefault
      write FEditorNavigation.SearchFileMasksDefault;
    property SearchPreserveCase: Boolean read FEditorNavigation.SearchPreserveCase
      write FEditorNavigation.SearchPreserveCase;
    property SearchSelectAll: Boolean read FEditorNavigation.SearchSelectAll
      write FEditorNavigation.SearchSelectAll;
    property SearchValue: Boolean read FEditorNavigation.SearchValue write FEditorNavigation.SearchValue;
    property SearchValueSystemColors: Boolean read FEditorNavigation.SearchValueSystemColors
      write FEditorNavigation.SearchValueSystemColors;
    property SearchMeaning: Boolean read FEditorNavigation.SearchMeaning write FEditorNavigation.SearchMeaning;
    property SearchOutput: Boolean read FEditorNavigation.SearchOutput write FEditorNavigation.SearchOutput;
    property SearchRegexSnippets: string read FEditorNavigation.SearchRegexSnippets
      write FEditorNavigation.SearchRegexSnippets;
    property SearchReplaceKey: Integer read FNavigationKeys.SearchReplaceKey write FNavigationKeys.SearchReplaceKey;
    property SearchFromFirstHit: Boolean read FEditorNavigation.SearchFromFirstHit
      write FEditorNavigation.SearchFromFirstHit;
    property SearchKey: Integer read FNavigationKeys.SearchKey write FNavigationKeys.SearchKey;
    property SearchNextKey: Integer read FNavigationKeys.SearchNextKey write FNavigationKeys.SearchNextKey;
    property SearchPreviousKey: Integer read FNavigationKeys.SearchPreviousKey write FNavigationKeys.SearchPreviousKey;
    property SearchMethodKey: Integer read FNavigationKeys.SearchMethodKey write FNavigationKeys.SearchMethodKey;
    property SearchKeepResultsKey: Integer read FNavigationKeys.SearchKeepResultsKey
      write FNavigationKeys.SearchKeepResultsKey;
    property SearchSelectAllKey: Integer read FNavigationKeys.SearchSelectAllKey
      write FNavigationKeys.SearchSelectAllKey;
    property ServerPath: string read FGeneralServer.ServerPath write FGeneralServer.ServerPath;
    property PairGuides: Boolean read FHighlighting.PairGuides write FHighlighting.PairGuides;
    property PairOwners: Boolean read FHighlighting.PairOwners write FHighlighting.PairOwners;
    property PairGuideWidth: Integer read FHighlighting.PairGuideWidth write FHighlighting.PairGuideWidth;
    property PairGuideOpacity: Integer read FHighlighting.PairGuideOpacity write FHighlighting.PairGuideOpacity;
    property PairColorsLight: string read FHighlighting.PairColorsLight write FHighlighting.PairColorsLight;
    property PairColorsDark: string read FHighlighting.PairColorsDark write FHighlighting.PairColorsDark;
    /// <summary>Lokale Routinen abheben (#1788).</summary>
    property NestedRoutines: string read FHighlighting.NestedRoutines write FHighlighting.NestedRoutines;
    property NestedRoutineBand: Boolean read FHighlighting.NestedRoutineBand write FHighlighting.NestedRoutineBand;
    property NestedRoutineColorLight: string read FHighlighting.NestedRoutineColorLight
      write FHighlighting.NestedRoutineColorLight;
    property NestedRoutineColorDark: string read FHighlighting.NestedRoutineColorDark
      write FHighlighting.NestedRoutineColorDark;
    property Problems: Boolean read FEditorInsight.Problems write FEditorInsight.Problems;
    property ProblemsMessageList: Boolean read FRules.ProblemsMessageList write FRules.ProblemsMessageList;
    property ProblemsWindow: Boolean read FRules.ProblemsWindow write FRules.ProblemsWindow;
    property ProblemsWindowScope: string read FRules.ProblemsWindowScope write FRules.ProblemsWindowScope;
    property ProblemsWindowScopeProjects: Boolean read FRules.ProblemsWindowScopeProjects
      write FRules.ProblemsWindowScopeProjects;
    property ProblemsWindowScopeProject: string read FRules.ProblemsWindowScopeProject
      write FRules.ProblemsWindowScopeProject;
    property ProblemsWindowGroupBy: string read FRules.ProblemsWindowGroupBy write FRules.ProblemsWindowGroupBy;
    property ProblemsWindowColumns: string read FRules.ProblemsWindowColumns write FRules.ProblemsWindowColumns;
    property ProblemsWindowHiddenControls: string read FRules.ProblemsWindowHiddenControls
      write FRules.ProblemsWindowHiddenControls;
    property ProblemsWindowCompiler: Boolean read FRules.ProblemsWindowCompiler write FRules.ProblemsWindowCompiler;
    property ProblemsWindowFollowCursor: Boolean read FRules.ProblemsWindowFollowCursor
      write FRules.ProblemsWindowFollowCursor;
    property ProblemsWindowOpenFirst: Boolean read FRules.ProblemsWindowOpenFirst write FRules.ProblemsWindowOpenFirst;
    property ProblemsWindowClosedUnits: string read FRules.ProblemsWindowClosedUnits
      write FRules.ProblemsWindowClosedUnits;
    property ProblemsWindowShowCleanActive: Boolean read FRules.ProblemsWindowShowCleanActive
      write FRules.ProblemsWindowShowCleanActive;
    property ProblemsWindowHints: Boolean read FRules.ProblemsWindowHints write FRules.ProblemsWindowHints;
    /// <summary>Schalter „Nur neu“ im Fenster „Atlas-Prüfung“ (#2374, problems.newCode).</summary>
    property ProblemsNewCode: Boolean read FRules.ProblemsNewCode write FRules.ProblemsNewCode;
    property ProblemsCompilerMerge: string read FRules.ProblemsCompilerMerge write FRules.ProblemsCompilerMerge;
    property ProblemsShowCompilerCode: Boolean read FRules.ProblemsShowCompilerCode
      write FRules.ProblemsShowCompilerCode;
    property ProblemsFindingPath: Boolean read FRules.ProblemsFindingPath write FRules.ProblemsFindingPath;
    property ProblemsUnitSummary: Boolean read FRules.ProblemsUnitSummary write FRules.ProblemsUnitSummary;
    property ProblemsUnitSummaryMin: Integer read FRules.ProblemsUnitSummaryMin write FRules.ProblemsUnitSummaryMin;
    property ProblemsTypingHoldMs: Integer read FRules.ProblemsTypingHoldMs write FRules.ProblemsTypingHoldMs;
    property ProblemsTypingHoldSeverity: string read FRules.ProblemsTypingHoldSeverity
      write FRules.ProblemsTypingHoldSeverity;
    property ProblemsIdeErrors: Boolean read FRules.ProblemsIdeErrors write FRules.ProblemsIdeErrors;
    property ProblemsIdeErrorsSlowIn: string read FRules.ProblemsIdeErrorsSlowIn write FRules.ProblemsIdeErrorsSlowIn;
    property ProblemsWindowKey: Integer read FNavigationKeys.ProblemsWindowKey write FNavigationKeys.ProblemsWindowKey;
    property CheckFileKey: Integer read FNavigationKeys.CheckFileKey write FNavigationKeys.CheckFileKey;
    property CreateIssueKey: Integer read FEditingKeys.CreateIssueKey write FEditingKeys.CreateIssueKey;
    property GotoInterfaceKey: Integer read FNavigationKeys.GotoInterfaceKey write FNavigationKeys.GotoInterfaceKey;
    property GotoImplementationKey: Integer read FNavigationKeys.GotoImplementationKey
      write FNavigationKeys.GotoImplementationKey;
    property ProblemsUpdate: string read FRules.ProblemsUpdate write FRules.ProblemsUpdate;
    property ProblemsLiveDelayMs: Integer read FRules.ProblemsLiveDelayMs write FRules.ProblemsLiveDelayMs;
    property FixBulk: Boolean read FRules.FixBulk write FRules.FixBulk;
    property RulesPreview: Boolean read FRules.RulesPreview write FRules.RulesPreview;
    property ProblemsReportFalseAlarm: Boolean read FRules.ProblemsReportFalseAlarm
      write FRules.ProblemsReportFalseAlarm;
    property RuleChecksSuppressionPatterns: Boolean read FRules.RuleChecksSuppressionPatterns
      write FRules.RuleChecksSuppressionPatterns;
    property FixCompilerBulk: Boolean read FRules.FixCompilerBulk write FRules.FixCompilerBulk;
    property RuleChecksBaselineView: Boolean read FRules.RuleChecksBaselineView
      write FRules.RuleChecksBaselineView;
    property RulesFromExample: Boolean read FRules.RulesFromExample write FRules.RulesFromExample;
    property HoverProblemActions: Boolean read FEditorInsight.HoverProblemActions
      write FEditorInsight.HoverProblemActions;
    property HoverExplainMessages: Boolean read FEditorInsight.HoverExplainMessages
      write FEditorInsight.HoverExplainMessages;
    property HoverExplainAtLocation: Boolean read FEditorInsight.HoverExplainAtLocation
      write FEditorInsight.HoverExplainAtLocation;
    property HoverRuleExamples: Boolean read FEditorInsight.HoverRuleExamples
      write FEditorInsight.HoverRuleExamples;
    property HoverMembersMaxLines: Integer read FEditorInsight.HoverMembersMaxLines
      write FEditorInsight.HoverMembersMaxLines;
    property HoverSignatureParams: Boolean read FEditorInsight.HoverSignatureParams
      write FEditorInsight.HoverSignatureParams;
    property InlineDiagnostics: string read FEditorTyping.InlineDiagnostics write FEditorTyping.InlineDiagnostics;
    property TrackLines: Boolean read FEditorTyping.TrackLines write FEditorTyping.TrackLines;
    property ProblemsStatusCounter: Boolean read FEditorInsight.ProblemsStatusCounter
      write FEditorInsight.ProblemsStatusCounter;
    property ProblemsHideWhileDebugging: Boolean read FEditorInsight.ProblemsHideWhileDebugging
      write FEditorInsight.ProblemsHideWhileDebugging;
    property NextProblemKey: Integer read FNavigationKeys.NextProblemKey write FNavigationKeys.NextProblemKey;
    property PreviousProblemKey: Integer read FNavigationKeys.PreviousProblemKey
      write FNavigationKeys.PreviousProblemKey;
    property CheckOnSave: Boolean read FBuild.CheckOnSave write FBuild.CheckOnSave;
    property CompileOnSave: Boolean read FBuild.CompileOnSave write FBuild.CompileOnSave;
    property CheckOnSaveDelayMs: Integer read FBuild.CheckOnSaveDelayMs write FBuild.CheckOnSaveDelayMs;
    property CheckOnSaveMaxMs: Integer read FBuild.CheckOnSaveMaxMs write FBuild.CheckOnSaveMaxMs;
    property McpBuild: Boolean read FBuild.McpBuild write FBuild.McpBuild;
    property AssistantsEnabled: Boolean read FBuild.AssistantsEnabled write FBuild.AssistantsEnabled;
    property AssistantsEdit: Boolean read FBuild.AssistantsEdit write FBuild.AssistantsEdit;
    property DebugMcp: Boolean read FBuild.DebugMcp write FBuild.DebugMcp;
    property DebugMcpSideEffects: Boolean read FBuild.DebugMcpSideEffects write FBuild.DebugMcpSideEffects;
    property DebugMcpModify: Boolean read FBuild.DebugMcpModify write FBuild.DebugMcpModify;
    property DebugMcpAttach: Boolean read FBuild.DebugMcpAttach write FBuild.DebugMcpAttach;
    property DebugMcpBanner: Boolean read FBuild.DebugMcpBanner write FBuild.DebugMcpBanner;
    property AssistantsBanner: Boolean read FBuild.AssistantsBanner write FBuild.AssistantsBanner;
    property AssistantsContext: Boolean read FBuild.AssistantsContext write FBuild.AssistantsContext;
    property AssistantsContextSelection: Boolean read FBuild.AssistantsContextSelection
      write FBuild.AssistantsContextSelection;
    property AssistantsContextSelectionMax: Integer read FBuild.AssistantsContextSelectionMax
      write FBuild.AssistantsContextSelectionMax;
    property AssistantsInstructionsHint: Boolean read FBuild.AssistantsInstructionsHint
      write FBuild.AssistantsInstructionsHint;
    property AssistantsLink: Boolean read FBuild.AssistantsLink write FBuild.AssistantsLink;
    property AssistantsLinkShareSelection: Boolean read FBuild.AssistantsLinkShareSelection
      write FBuild.AssistantsLinkShareSelection;
    property AssistantsLinkDiffPreview: Boolean read FBuild.AssistantsLinkDiffPreview
      write FBuild.AssistantsLinkDiffPreview;
    property AssistantsLinkMentionKey: Integer read FBuild.AssistantsLinkMentionKey
      write FBuild.AssistantsLinkMentionKey;
    property AssistantsEditHoldModified: Boolean read FBuild.AssistantsEditHoldModified
      write FBuild.AssistantsEditHoldModified;
    property AssistantsEditMarks: Boolean read FBuild.AssistantsEditMarks write FBuild.AssistantsEditMarks;
    property AssistantsQuestionsInIde: Boolean read FBuild.AssistantsQuestionsInIde
      write FBuild.AssistantsQuestionsInIde;
    property AssistantsLog: Boolean read FBuild.AssistantsLog write FBuild.AssistantsLog;
    property AssistantsLogMax: Integer read FBuild.AssistantsLogMax write FBuild.AssistantsLogMax;
    property BuildOnOpen: Boolean read FBuild.BuildOnOpen write FBuild.BuildOnOpen;
    property BuildOnOpenKind: string read FBuild.BuildOnOpenKind write FBuild.BuildOnOpenKind;
    property BuildStopRunningProgram: string read FBuild.BuildStopRunningProgram
      write FBuild.BuildStopRunningProgram;
    property BuildAutoRebuild: string read FBuild.BuildAutoRebuild write FBuild.BuildAutoRebuild;
    property DialogsVersionInfo: Boolean read FBuild.DialogsVersionInfo write FBuild.DialogsVersionInfo;
    property DialogsVersionInfoAutoIncrement: string read FBuild.DialogsVersionInfoAutoIncrement
      write FBuild.DialogsVersionInfoAutoIncrement;
    property BuildOnOpenScope: string read FBuild.BuildOnOpenScope write FBuild.BuildOnOpenScope;
    property BuildOnOpenDelayMs: Integer read FBuild.BuildOnOpenDelayMs write FBuild.BuildOnOpenDelayMs;
    property BuildOnOpenExclude: string read FBuild.BuildOnOpenExclude write FBuild.BuildOnOpenExclude;
    property BuildOnOpenConfig: string read FBuild.BuildOnOpenConfig write FBuild.BuildOnOpenConfig;
    property BuildOnOpenPlatform: string read FBuild.BuildOnOpenPlatform write FBuild.BuildOnOpenPlatform;
    property ActionsKey: Integer read FEditingKeys.ActionsKey write FEditingKeys.ActionsKey;
    property ExpandKey: Integer read FEditingKeys.ExpandKey write FEditingKeys.ExpandKey;
    property ShrinkKey: Integer read FEditingKeys.ShrinkKey write FEditingKeys.ShrinkKey;
    property ImplementationKey: Integer read FNavigationKeys.ImplementationKey write FNavigationKeys.ImplementationKey;
    property TypeDefinitionKey: Integer read FNavigationKeys.TypeDefinitionKey write FNavigationKeys.TypeDefinitionKey;
    property MethodToggle: Boolean read FCodeActions.MethodToggle write FCodeActions.MethodToggle;
    property MethodToggleUpKey: Integer read FNavigationKeys.MethodToggleUpKey write FNavigationKeys.MethodToggleUpKey;
    property MethodToggleDownKey: Integer read FNavigationKeys.MethodToggleDownKey
      write FNavigationKeys.MethodToggleDownKey;
    property TestUnitKey: Integer read FEditingKeys.TestUnitKey write FEditingKeys.TestUnitKey;
    property CodeLensTestUnit: Boolean read FEditorInsight.CodeLensTestUnit write FEditorInsight.CodeLensTestUnit;
    property CodeLensMetrics: Boolean read FEditorInsight.CodeLensMetrics write FEditorInsight.CodeLensMetrics;
    property Metrics: Boolean read FEditorInsight.Metrics write FEditorInsight.Metrics;
    property CodeLensTests: Boolean read FEditorInsight.CodeLensTests write FEditorInsight.CodeLensTests;
    property CodeLensCoveredBy: Boolean read FEditorInsight.CodeLensCoveredBy write FEditorInsight.CodeLensCoveredBy;
    property CodeLensUntested: Boolean read FEditorInsight.CodeLensUntested write FEditorInsight.CodeLensUntested;
    property TestCoverage: Boolean read FEditorInsight.TestCoverage write FEditorInsight.TestCoverage;
    property TestCoverageBranches: Boolean read FEditorInsight.TestCoverageBranches
      write FEditorInsight.TestCoverageBranches;
    property ProblemsNewCodeBase: string read FEditorInsight.ProblemsNewCodeBase
      write FEditorInsight.ProblemsNewCodeBase;
    property ProblemsNewCodeDays: Integer read FEditorInsight.ProblemsNewCodeDays
      write FEditorInsight.ProblemsNewCodeDays;
    property TestRun: Boolean read FBuild.TestRun write FBuild.TestRun;
    property TestsAfterBuild: Boolean read FBuild.TestsAfterBuild write FBuild.TestsAfterBuild;
    property TestsBuildFirst: Boolean read FBuild.TestsBuildFirst write FBuild.TestsBuildFirst;
    property TestsAffected: Boolean read FBuild.TestsAffected write FBuild.TestsAffected;
    property TestsLeakSetup: Boolean read FBuild.TestsLeakSetup write FBuild.TestsLeakSetup;
    property TestsAffectedDepth: Integer read FBuild.TestsAffectedDepth write FBuild.TestsAffectedDepth;
    property TestsAffectedBeforeCommit: Boolean read FBuild.TestsAffectedBeforeCommit
      write FBuild.TestsAffectedBeforeCommit;
    property TestsStale: Boolean read FBuild.TestsStale write FBuild.TestsStale;
    property TestsStaleUnits: Boolean read FBuild.TestsStaleUnits write FBuild.TestsStaleUnits;
    property TestsCoveredByDepth: Integer read FBuild.TestsCoveredByDepth write FBuild.TestsCoveredByDepth;
    property TestsCoveredByPrivate: Boolean read FBuild.TestsCoveredByPrivate write FBuild.TestsCoveredByPrivate;
    property TestsUntestedWarnPercent: Integer read FBuild.TestsUntestedWarnPercent
      write FBuild.TestsUntestedWarnPercent;
    property TestsOnSave: Boolean read FBuild.TestsOnSave write FBuild.TestsOnSave;
    property TestsOnSaveMax: Integer read FBuild.TestsOnSaveMax write FBuild.TestsOnSaveMax;
    property TestsFailureAtAssert: Boolean read FBuild.TestsFailureAtAssert write FBuild.TestsFailureAtAssert;
    property TestsFailureInline: Boolean read FBuild.TestsFailureInline write FBuild.TestsFailureInline;
    property TestsFromDebugStop: Boolean read FDebug.TestsFromDebugStop write FDebug.TestsFromDebugStop;
    property TestsFromDebugStopFields: Boolean read FDebug.TestsFromDebugStopFields
      write FDebug.TestsFromDebugStopFields;
    property TestsFromDebugStopProperties: Boolean read FDebug.TestsFromDebugStopProperties
      write FDebug.TestsFromDebugStopProperties;
    property TestsFromDebugStopMaxArray: Integer read FDebug.TestsFromDebugStopMaxArray
      write FDebug.TestsFromDebugStopMaxArray;
    property TestsCompare: Boolean read FBuild.TestsCompare write FBuild.TestsCompare;
    property TestsCompareFormat: Boolean read FBuild.TestsCompareFormat write FBuild.TestsCompareFormat;
    property TestsApprovalFiles: Boolean read FBuild.TestsApprovalFiles write FBuild.TestsApprovalFiles;
    property TestsShowDuration: Boolean read FBuild.TestsShowDuration write FBuild.TestsShowDuration;
    property TestsWindow: Boolean read FBuild.TestsWindow write FBuild.TestsWindow;
    property TestsWindowOnFailure: Boolean read FBuild.TestsWindowOnFailure write FBuild.TestsWindowOnFailure;
    property TestsFailedFirst: Boolean read FBuild.TestsFailedFirst write FBuild.TestsFailedFirst;
    property TestsLists: Boolean read FBuild.TestsLists write FBuild.TestsLists;
    property TestsListsRunKey: Integer read FBuild.TestsListsRunKey write FBuild.TestsListsRunKey;
    property TestsLog: Boolean read FBuild.TestsLog write FBuild.TestsLog;
    property TestsLogMaxLines: Integer read FBuild.TestsLogMaxLines write FBuild.TestsLogMaxLines;
    property TestsLastRun: Boolean read FBuild.TestsLastRun write FBuild.TestsLastRun;
    property TestsSlowMs: Integer read FBuild.TestsSlowMs write FBuild.TestsSlowMs;
    property TestsTestTimeoutSec: Integer read FBuild.TestsTestTimeoutSec write FBuild.TestsTestTimeoutSec;
    property TestsCaseTable: Boolean read FBuild.TestsCaseTable write FBuild.TestsCaseTable;
    property TestsBoundaryCases: Boolean read FBuild.TestsBoundaryCases write FBuild.TestsBoundaryCases;
    property TestsBoundaryMax: Integer read FBuild.TestsBoundaryMax write FBuild.TestsBoundaryMax;
    property TestsLeaks: Boolean read FBuild.TestsLeaks write FBuild.TestsLeaks;
    property TestsRepeatCount: Integer read FBuild.TestsRepeatCount write FBuild.TestsRepeatCount;
    property TestsFlaky: Boolean read FBuild.TestsFlaky write FBuild.TestsFlaky;
    property TestsFlakyRuns: Integer read FBuild.TestsFlakyRuns write FBuild.TestsFlakyRuns;
    property TestsBenchmarkRuns: Integer read FBuild.TestsBenchmarkRuns write FBuild.TestsBenchmarkRuns;
    property TestsRunChanges: Boolean read FBuild.TestsRunChanges write FBuild.TestsRunChanges;
    property TestsGroupByCause: Boolean read FBuild.TestsGroupByCause write FBuild.TestsGroupByCause;
    property TestsSlowdown: Boolean read FBuild.TestsSlowdown write FBuild.TestsSlowdown;
    property TestsSlowdownFactor: Integer read FBuild.TestsSlowdownFactor write FBuild.TestsSlowdownFactor;
    property TestsSlowdownMinMs: Integer read FBuild.TestsSlowdownMinMs write FBuild.TestsSlowdownMinMs;
    property TestsBisect: Boolean read FBuild.TestsBisect write FBuild.TestsBisect;
    property TestsBisectRepeats: Integer read FBuild.TestsBisectRepeats write FBuild.TestsBisectRepeats;
    property TestsMutation: Boolean read FBuild.TestsMutation write FBuild.TestsMutation;
    property TestsMutationMarks: Boolean read FBuild.TestsMutationMarks write FBuild.TestsMutationMarks;
    property TestsMutationSuggest: Boolean read FBuild.TestsMutationSuggest write FBuild.TestsMutationSuggest;
    property TestsMutationTimeoutSec: Integer read FBuild.TestsMutationTimeoutSec
      write FBuild.TestsMutationTimeoutSec;
    property TestsMutationOperators: string read FBuild.TestsMutationOperators write FBuild.TestsMutationOperators;
    property TestsMutationTests: string read FBuild.TestsMutationTests write FBuild.TestsMutationTests;
    property TestsProfileWideUnits: Integer read FBuild.TestsProfileWideUnits write FBuild.TestsProfileWideUnits;
    property BuildZeroHints: Boolean read FBuild.BuildZeroHints write FBuild.BuildZeroHints;
    property ShowInterfaceCost: Boolean read FBuild.ShowInterfaceCost write FBuild.ShowInterfaceCost;
    property BuildSummary: Boolean read FBuild.BuildSummary write FBuild.BuildSummary;
    property BuildSummaryCompare: Boolean read FBuild.BuildSummaryCompare write FBuild.BuildSummaryCompare;
    property BuildSummarySizePercent: Integer read FBuild.BuildSummarySizePercent
      write FBuild.BuildSummarySizePercent;
    property BuildSummaryDurationPercent: Integer read FBuild.BuildSummaryDurationPercent
      write FBuild.BuildSummaryDurationPercent;
    property BuildWarningsAsErrors: string read FBuild.BuildWarningsAsErrors write FBuild.BuildWarningsAsErrors;
    property BuildCompilerSwitches: Boolean read FBuild.BuildCompilerSwitches write FBuild.BuildCompilerSwitches;
    property BuildRuntimeFilesAfterRelease: Boolean read FBuild.BuildRuntimeFilesAfterRelease
      write FBuild.BuildRuntimeFilesAfterRelease;
    property BuildAnalyzeExeSize: Boolean read FBuild.BuildAnalyzeExeSize write FBuild.BuildAnalyzeExeSize;
    property BuildReloadPackages: Boolean read FBuild.BuildReloadPackages write FBuild.BuildReloadPackages;
    property DialogsProjectOptionsSearch: Boolean read FBuild.DialogsProjectOptionsSearch
      write FBuild.DialogsProjectOptionsSearch;
    property DialogsPathEditor: Boolean read FBuild.DialogsPathEditor write FBuild.DialogsPathEditor;
    property BuildSearchPathDoctor: Boolean read FBuild.BuildSearchPathDoctor write FBuild.BuildSearchPathDoctor;
    property BuildConditionalSymbols: Boolean read FBuild.BuildConditionalSymbols
      write FBuild.BuildConditionalSymbols;
    property BuildObsoleteBranches: Boolean read FBuild.BuildObsoleteBranches write FBuild.BuildObsoleteBranches;
    property BuildSwitchesInStatusBar: Boolean read FBuild.BuildSwitchesInStatusBar
      write FBuild.BuildSwitchesInStatusBar;
    property BuildDimFollowUpErrors: Boolean read FBuild.BuildDimFollowUpErrors write FBuild.BuildDimFollowUpErrors;
    property BuildErrorInsightCheck: Boolean read FBuild.BuildErrorInsightCheck write FBuild.BuildErrorInsightCheck;
    property BuildErrorInsightOffered: Boolean read FBuild.BuildErrorInsightOffered
      write FBuild.BuildErrorInsightOffered;
    property BuildTabMarkers: string read FBuild.BuildTabMarkers write FBuild.BuildTabMarkers;
    property BuildInternalErrorHelp: Boolean read FBuild.BuildInternalErrorHelp write FBuild.BuildInternalErrorHelp;
    property BuildInterfaceChangeCost: Boolean read FBuild.BuildInterfaceChangeCost
      write FBuild.BuildInterfaceChangeCost;
    property ReleaseGuard: Boolean read FBuild.ReleaseGuard write FBuild.ReleaseGuard;
    property BuildGate: string read FBuild.BuildGate write FBuild.BuildGate;
    property TasksEnabled: Boolean read FBuild.TasksEnabled write FBuild.TasksEnabled;
    property TasksProblemsFromOutput: Boolean read FBuild.TasksProblemsFromOutput write FBuild.TasksProblemsFromOutput;
    property TasksBeforeBuild: string read FBuild.TasksBeforeBuild write FBuild.TasksBeforeBuild;
    property TasksSaveBeforeRun: Boolean read FBuild.TasksSaveBeforeRun write FBuild.TasksSaveBeforeRun;
    property TasksRunChecksParallel: Boolean read FBuild.TasksRunChecksParallel write FBuild.TasksRunChecksParallel;
    property TasksOnlyFindings: Boolean read FBuild.TasksOnlyFindings write FBuild.TasksOnlyFindings;
    property TasksSuggestSetup: Boolean read FBuild.TasksSuggestSetup write FBuild.TasksSuggestSetup;
    property TasksRunOnSave: Boolean read FBuild.TasksRunOnSave write FBuild.TasksRunOnSave;
    property TasksStartProfiles: Boolean read FBuild.TasksStartProfiles write FBuild.TasksStartProfiles;
    property BuildGateTimeoutMs: Integer read FBuild.BuildGateTimeoutMs write FBuild.BuildGateTimeoutMs;
    property BuildNotifyAfterSeconds: Integer read FBuild.BuildNotifyAfterSeconds
      write FBuild.BuildNotifyAfterSeconds;
    property BuildCheckGroupOrder: Boolean read FBuild.BuildCheckGroupOrder write FBuild.BuildCheckGroupOrder;
    property BuildCheckOutputDirs: Boolean read FBuild.BuildCheckOutputDirs write FBuild.BuildCheckOutputDirs;
    property BuildCheckDcus: Boolean read FBuild.BuildCheckDcus write FBuild.BuildCheckDcus;
    property BuildMatrix: string read FBuild.BuildMatrix write FBuild.BuildMatrix;
    property BuildSnapshots: Integer read FBuild.BuildSnapshots write FBuild.BuildSnapshots;
    property BuildSlowBuildPercent: Integer read FBuild.BuildSlowBuildPercent write FBuild.BuildSlowBuildPercent;
    property BuildTwinEnabled: Boolean read FBuild.BuildTwinEnabled write FBuild.BuildTwinEnabled;
    property BuildTwinScript: string read FBuild.BuildTwinScript write FBuild.BuildTwinScript;
    property BuildTwinTargets: string read FBuild.BuildTwinTargets write FBuild.BuildTwinTargets;
    property BuildTwinTrigger: string read FBuild.BuildTwinTrigger write FBuild.BuildTwinTrigger;
    property BuildGateByBranch: string read FBuild.BuildGateByBranch write FBuild.BuildGateByBranch;
    property BuildGateOverride: Boolean read FBuild.BuildGateOverride write FBuild.BuildGateOverride;
    property BuildSdkCheck: Boolean read FBuild.BuildSdkCheck write FBuild.BuildSdkCheck;
    property BuildDelivery: Boolean read FBuild.BuildDelivery write FBuild.BuildDelivery;
    property BuildDeliveryChecks: string read FBuild.BuildDeliveryChecks write FBuild.BuildDeliveryChecks;
    property BuildDeploymentCheck: string read FBuild.BuildDeploymentCheck write FBuild.BuildDeploymentCheck;
    property BuildSourceInfo: Boolean read FBuild.BuildSourceInfo write FBuild.BuildSourceInfo;
    property BuildSourceInfoFile: string read FBuild.BuildSourceInfoFile write FBuild.BuildSourceInfoFile;
    property BuildSourceInfoVersionKey: string read FBuild.BuildSourceInfoVersionKey
      write FBuild.BuildSourceInfoVersionKey;
    property BuildSourceInfoIncrement: Boolean read FBuild.BuildSourceInfoIncrement
      write FBuild.BuildSourceInfoIncrement;
    property ReleaseConfigs: string read FBuild.ReleaseConfigs write FBuild.ReleaseConfigs;
    property ReleaseChecks: string read FBuild.ReleaseChecks write FBuild.ReleaseChecks;
    property ReleaseDebugUnits: string read FBuild.ReleaseDebugUnits write FBuild.ReleaseDebugUnits;
    property ReleaseVersionSource: string read FBuild.ReleaseVersionSource write FBuild.ReleaseVersionSource;
    property ReleaseSbom: string read FBuild.ReleaseSbom write FBuild.ReleaseSbom;
    property ReleaseSbomFormat: string read FBuild.ReleaseSbomFormat write FBuild.ReleaseSbomFormat;
    property BuildComponentsWindow: Boolean read FBuild.BuildComponentsWindow write FBuild.BuildComponentsWindow;
    property BuildComponentsCsvSeparator: string read FBuild.BuildComponentsCsvSeparator
      write FBuild.BuildComponentsCsvSeparator;
    property TestDebug: Boolean read FDebug.TestDebug write FDebug.TestDebug;
    property TestBreakAtStart: Boolean read FDebug.TestBreakAtStart write FDebug.TestBreakAtStart;
    property DebugHoverValues: Boolean read FDebug.DebugHoverValues write FDebug.DebugHoverValues;
    property DebugVisualizers: Boolean read FDebug.DebugVisualizers write FDebug.DebugVisualizers;
    property DebugVisualizerTypes: string read FDebug.DebugVisualizerTypes write FDebug.DebugVisualizerTypes;
    property DebugVisualizerNameFields: string read FDebug.DebugVisualizerNameFields
      write FDebug.DebugVisualizerNameFields;
    property DebugVisualizerMaxLength: Integer read FDebug.DebugVisualizerMaxLength
      write FDebug.DebugVisualizerMaxLength;
    property DebugVisualizerTimeoutMs: Integer read FDebug.DebugVisualizerTimeoutMs
      write FDebug.DebugVisualizerTimeoutMs;
    property DebugVisualizerMaxImagePixels: Integer read FDebug.DebugVisualizerMaxImagePixels
      write FDebug.DebugVisualizerMaxImagePixels;
    property DebugVisualizerEvaluation: string read FDebug.DebugVisualizerEvaluation
      write FDebug.DebugVisualizerEvaluation;
    property DebugDisplayRules: Boolean read FDebug.DebugDisplayRules write FDebug.DebugDisplayRules;
    property DebugDisplayRulesAllowCalls: Boolean read FDebug.DebugDisplayRulesAllowCalls
      write FDebug.DebugDisplayRulesAllowCalls;
    property DebugStepIntoTarget: Boolean read FDebug.DebugStepIntoTarget write FDebug.DebugStepIntoTarget;
    property DebugStepFilters: Boolean read FDebug.DebugStepFilters write FDebug.DebugStepFilters;
    property DebugStepFilterKinds: string read FDebug.DebugStepFilterKinds write FDebug.DebugStepFilterKinds;
    property DebugStepFilterPatterns: string read FDebug.DebugStepFilterPatterns write FDebug.DebugStepFilterPatterns;
    property DebugStepIntoTargetKey: Integer read FDebug.DebugStepIntoTargetKey write FDebug.DebugStepIntoTargetKey;
    property DebugBreakOnNextEvent: Boolean read FDebug.DebugBreakOnNextEvent write FDebug.DebugBreakOnNextEvent;
    property DebugBreakOnNextEventExcluded: string read FDebug.DebugBreakOnNextEventExcluded
      write FDebug.DebugBreakOnNextEventExcluded;
    property DebugDataBreaks: Boolean read FDebug.DebugDataBreaks write FDebug.DebugDataBreaks;
    property DebugDataBreaksClasses: string read FDebug.DebugDataBreaksClasses write FDebug.DebugDataBreaksClasses;
    property DebugCheckBreakpoints: Boolean read FDebug.DebugCheckBreakpoints write FDebug.DebugCheckBreakpoints;
    property DebugMethodBreakpoints: Boolean read FDebug.DebugMethodBreakpoints
      write FDebug.DebugMethodBreakpoints;
    property DebugInstanceBreakpoints: Boolean read FDebug.DebugInstanceBreakpoints
      write FDebug.DebugInstanceBreakpoints;
    property DebugDataBreakpoints: Boolean read FDebug.DebugDataBreakpoints write FDebug.DebugDataBreakpoints;
    property DebugBreakpointSetPerBranch: Boolean read FDebug.DebugBreakpointSetPerBranch
      write FDebug.DebugBreakpointSetPerBranch;
    property DebugRunToClick: Boolean read FDebug.DebugRunToClick write FDebug.DebugRunToClick;
    property DebugDragNextStatement: Boolean read FDebug.DebugDragNextStatement write FDebug.DebugDragNextStatement;
    property DebugNextStatementNoticeShown: Boolean read FDebug.DebugNextStatementNoticeShown
      write FDebug.DebugNextStatementNoticeShown;
    property DebugBreakpointsWindow: Boolean read FDebug.DebugBreakpointsWindow write FDebug.DebugBreakpointsWindow;
    property DebugBreakpointAnchors: Boolean read FDebug.DebugBreakpointAnchors write FDebug.DebugBreakpointAnchors;
    property DebugBreakpointRules: Boolean read FDebug.DebugBreakpointRules write FDebug.DebugBreakpointRules;
    property DebugExplainUnavailable: Boolean read FDebug.DebugExplainUnavailable write FDebug.DebugExplainUnavailable;
    property DebugCompletionInDialogs: Boolean read FDebug.DebugCompletionInDialogs
      write FDebug.DebugCompletionInDialogs;
    property DebugEvaluateWindow: Boolean read FDebug.DebugEvaluateWindow write FDebug.DebugEvaluateWindow;
    property DebugEvaluateReplaceCtrlF7: Boolean read FDebug.DebugEvaluateReplaceCtrlF7
      write FDebug.DebugEvaluateReplaceCtrlF7;
    property DebugEvaluateQualifyWith: Boolean read FDebug.DebugEvaluateQualifyWith
      write FDebug.DebugEvaluateQualifyWith;
    property DebugEvaluateDataSetTable: Boolean read FDebug.DebugEvaluateDataSetTable
      write FDebug.DebugEvaluateDataSetTable;
    property DebugEvaluateDataSetTablePageSize: Integer read FDebug.DebugEvaluateDataSetTablePageSize
      write FDebug.DebugEvaluateDataSetTablePageSize;
    property DebugEvaluateDataSetTableMoveCursor: string read FDebug.DebugEvaluateDataSetTableMoveCursor
      write FDebug.DebugEvaluateDataSetTableMoveCursor;
    property DebugExplainAccessViolation: Boolean read FDebug.DebugExplainAccessViolation
      write FDebug.DebugExplainAccessViolation;
    property DebugExplainAccessViolationAllowCalls: Boolean read FDebug.DebugExplainAccessViolationAllowCalls
      write FDebug.DebugExplainAccessViolationAllowCalls;
    property DebugModuleOfAddress: Boolean read FDebug.DebugModuleOfAddress write FDebug.DebugModuleOfAddress;
    property DebugDeadlocks: Boolean read FDebug.DebugDeadlocks write FDebug.DebugDeadlocks;
    property DebugLeakReport: Boolean read FDebug.DebugLeakReport write FDebug.DebugLeakReport;
    property DebugLeakReportCompare: Boolean read FDebug.DebugLeakReportCompare write FDebug.DebugLeakReportCompare;
    property DebugLeakReportWindow: Boolean read FDebug.DebugLeakReportWindow write FDebug.DebugLeakReportWindow;
    property DebugParallelStacks: Boolean read FDebug.DebugParallelStacks write FDebug.DebugParallelStacks;
    property DebugCallStackWindow: Boolean read FDebug.DebugCallStackWindow write FDebug.DebugCallStackWindow;
    property DebugCallStackWindowEvaluateParams: Boolean read FDebug.DebugCallStackWindowEvaluateParams
      write FDebug.DebugCallStackWindowEvaluateParams;
    property DebugThreadsInSource: Boolean read FDebug.DebugThreadsInSource write FDebug.DebugThreadsInSource;
    property DebugThreadFreeze: Boolean read FDebug.DebugThreadFreeze write FDebug.DebugThreadFreeze;
    property DebugAsyncOrigin: Boolean read FDebug.DebugAsyncOrigin write FDebug.DebugAsyncOrigin;
    property DebugAsyncOriginMaxPerSite: Integer read FDebug.DebugAsyncOriginMaxPerSite
      write FDebug.DebugAsyncOriginMaxPerSite;
    property DebugParallelStacksWaitRoutines: string read FDebug.DebugParallelStacksWaitRoutines
      write FDebug.DebugParallelStacksWaitRoutines;
    property DebugParallelStacksMaxThreads: Integer read FDebug.DebugParallelStacksMaxThreads
      write FDebug.DebugParallelStacksMaxThreads;

    property DebugExceptionHistory: Boolean read FDebug.DebugExceptionHistory write FDebug.DebugExceptionHistory;
    property DebugJustMyCode: Boolean read FDebug.DebugJustMyCode write FDebug.DebugJustMyCode;
    property DebugExceptionBanner: Boolean read FDebug.DebugExceptionBanner write FDebug.DebugExceptionBanner;
    property DebugExceptionBannerIgnoreAtLocation: Boolean read FDebug.DebugExceptionBannerIgnoreAtLocation
      write FDebug.DebugExceptionBannerIgnoreAtLocation;
    property DebugExceptionMessageRules: Boolean read FDebug.DebugExceptionMessageRules
      write FDebug.DebugExceptionMessageRules;
    property DebugExceptionRules: Boolean read FDebug.DebugExceptionRules write FDebug.DebugExceptionRules;
    property DebugInlineValues: Boolean read FDebug.DebugInlineValues write FDebug.DebugInlineValues;
    property DebugInlineValuesPerLine: Integer read FDebug.DebugInlineValuesPerLine
      write FDebug.DebugInlineValuesPerLine;
    property DebugMemoryTimeline: Boolean read FDebug.DebugMemoryTimeline write FDebug.DebugMemoryTimeline;
    property DebugMemoryTimelineIntervalMs: Integer read FDebug.DebugMemoryTimelineIntervalMs
      write FDebug.DebugMemoryTimelineIntervalMs;
    property DebugProfiler: Boolean read FDebug.DebugProfiler write FDebug.DebugProfiler;
    property DebugProfilerIntervalMs: Integer read FDebug.DebugProfilerIntervalMs
      write FDebug.DebugProfilerIntervalMs;
    property DebugMemoryTimelineObjectCount: Boolean read FDebug.DebugMemoryTimelineObjectCount
      write FDebug.DebugMemoryTimelineObjectCount;
    property DebugNote: Boolean read FDebug.DebugNote write FDebug.DebugNote;
    property DebugNoteSaveFile: Boolean read FDebug.DebugNoteSaveFile write FDebug.DebugNoteSaveFile;
    property DebugCloseOpenedFiles: string read FDebug.DebugCloseOpenedFiles write FDebug.DebugCloseOpenedFiles;
    property DebugPreviewTab: Boolean read FDebug.DebugPreviewTab write FDebug.DebugPreviewTab;
    property DebugOwnCodeFolders: string read FDebug.DebugOwnCodeFolders write FDebug.DebugOwnCodeFolders;
    property DebugWhyHere: Boolean read FDebug.DebugWhyHere write FDebug.DebugWhyHere;
    property DebugWhyHereDepth: Integer read FDebug.DebugWhyHereDepth write FDebug.DebugWhyHereDepth;
    property DebugShowElapsed: Boolean read FDebug.DebugShowElapsed write FDebug.DebugShowElapsed;
    property DebugReturnValues: Boolean read FDebug.DebugReturnValues write FDebug.DebugReturnValues;
    property DebugVariablesWindow: Boolean read FDebug.DebugVariablesWindow write FDebug.DebugVariablesWindow;
    property DebugVariablesSearchDepth: Integer read FDebug.DebugVariablesSearchDepth
      write FDebug.DebugVariablesSearchDepth;
    property DebugVariablesSearchLimit: Integer read FDebug.DebugVariablesSearchLimit
      write FDebug.DebugVariablesSearchLimit;
    property DebugVariablesScopedWatches: Boolean read FDebug.DebugVariablesScopedWatches
      write FDebug.DebugVariablesScopedWatches;
    property DebugObjectMarks: Boolean read FDebug.DebugObjectMarks write FDebug.DebugObjectMarks;
    property DebugParallelWatch: Boolean read FDebug.DebugParallelWatch write FDebug.DebugParallelWatch;
    property DebugPredictConditions: Boolean read FDebug.DebugPredictConditions write FDebug.DebugPredictConditions;
    property DebugPredictDimSkipped: Boolean read FDebug.DebugPredictDimSkipped write FDebug.DebugPredictDimSkipped;
    property DebugPredictLines: Integer read FDebug.DebugPredictLines write FDebug.DebugPredictLines;
    property DebugEditValues: Boolean read FDebug.DebugEditValues write FDebug.DebugEditValues;
    property DebugHoverExpand: Boolean read FDebug.DebugHoverExpand write FDebug.DebugHoverExpand;
    property DebugHoverChanges: Boolean read FDebug.DebugHoverChanges write FDebug.DebugHoverChanges;
    property DebugHoverMaxChildren: Integer read FDebug.DebugHoverMaxChildren write FDebug.DebugHoverMaxChildren;
    property DebugEventLog: Boolean read FDebug.DebugEventLog write FDebug.DebugEventLog;
    property DebugEventLogColors: string read FDebug.DebugEventLogColors write FDebug.DebugEventLogColors;
    property DebugLogpoints: Boolean read FDebug.DebugLogpoints write FDebug.DebugLogpoints;
    property DebugLogpointPrefix: string read FDebug.DebugLogpointPrefix write FDebug.DebugLogpointPrefix;
    property DebugLogpointsRecordValues: Boolean read FDebug.DebugLogpointsRecordValues
      write FDebug.DebugLogpointsRecordValues;
    property DebugLogpointsRecordLimit: Integer read FDebug.DebugLogpointsRecordLimit
      write FDebug.DebugLogpointsRecordLimit;
    property DebugNoSourcePage: Boolean read FDebug.DebugNoSourcePage write FDebug.DebugNoSourcePage;
    property DebugNoSourceIgnoredUnits: string read FDebug.DebugNoSourceIgnoredUnits
      write FDebug.DebugNoSourceIgnoredUnits;
    property DebugRestart: Boolean read FDebug.DebugRestart write FDebug.DebugRestart;
    property DebugRestartReenableBreakpoints: Boolean read FDebug.DebugRestartReenableBreakpoints
      write FDebug.DebugRestartReenableBreakpoints;
    property DebugReattach: Boolean read FDebug.DebugReattach write FDebug.DebugReattach;
    property DebugReattachKey: Integer read FDebug.DebugReattachKey write FDebug.DebugReattachKey;
    property DebugReattachWaitIntervalMs: Integer read FDebug.DebugReattachWaitIntervalMs
      write FDebug.DebugReattachWaitIntervalMs;
    property DebugLaunchGroups: Boolean read FDebug.DebugLaunchGroups write FDebug.DebugLaunchGroups;
    property DebugCaptureConsole: Boolean read FDebug.DebugCaptureConsole write FDebug.DebugCaptureConsole;
    property DebugPinnedValues: Boolean read FDebug.DebugPinnedValues write FDebug.DebugPinnedValues;
    property StartProfiles: Boolean read FDebug.StartProfiles write FDebug.StartProfiles;
    property StartProfilesStatusField: Boolean read FDebug.StartProfilesStatusField
      write FDebug.StartProfilesStatusField;
    property TodoList: Boolean read FEditorInsight.TodoList write FEditorInsight.TodoList;
    property BaselineUpdate: Boolean read FEditorInsight.BaselineUpdate write FEditorInsight.BaselineUpdate;
    property MetricsReport: Boolean read FEditorInsight.MetricsReport write FEditorInsight.MetricsReport;
    property DfmPropertyRules: Boolean read FEditorInsight.DfmPropertyRules write FEditorInsight.DfmPropertyRules;
    property OwnershipHints: Boolean read FEditorInsight.OwnershipHints write FEditorInsight.OwnershipHints;
    property OwnershipHintsOnlyProblems: Boolean read FEditorInsight.OwnershipHintsOnlyProblems
      write FEditorInsight.OwnershipHintsOnlyProblems;
    property TeamFile: Boolean read FGeneralServer.TeamFile write FGeneralServer.TeamFile;
    property EditorKeysPriority: Boolean read FKeyPriorities.EditorKeysPriority write FKeyPriorities.EditorKeysPriority;
    property SlashCommands: Boolean read FCodeActions.SlashCommands write FCodeActions.SlashCommands;
    property GenerateMenu: Boolean read FCodeActions.GenerateMenu write FCodeActions.GenerateMenu;
    property ProjectContextMenu: Boolean read FCodeActions.ProjectContextMenu write FCodeActions.ProjectContextMenu;
    property GalleryWizards: Boolean read FCodeActions.GalleryWizards write FCodeActions.GalleryWizards;
    property EditorContextMenuContextual: Boolean read FCodeActions.EditorContextMenuContextual
      write FCodeActions.EditorContextMenuContextual;
    property EditorContextMenuGroups: string read FCodeActions.EditorContextMenuGroups
      write FCodeActions.EditorContextMenuGroups;
    property AtlasMenuContextual: Boolean read FCodeActions.AtlasMenuContextual
      write FCodeActions.AtlasMenuContextual;
    property AtlasViewMenu: Boolean read FCodeActions.AtlasViewMenu write FCodeActions.AtlasViewMenu;
    property GenerateMenuKey: Integer read FEditingKeys.GenerateMenuKey write FEditingKeys.GenerateMenuKey;
    property GenerateMenuGroups: string read FCodeActions.GenerateMenuGroups write FCodeActions.GenerateMenuGroups;
    property GenerateMenuHidden: string read FCodeActions.GenerateMenuHidden write FCodeActions.GenerateMenuHidden;
    property GenerateMenuRecentFirst: Boolean read FCodeActions.GenerateMenuRecentFirst
      write FCodeActions.GenerateMenuRecentFirst;
    property GenerateMenuShowCommandNames: Boolean read FCodeActions.GenerateMenuShowCommandNames
      write FCodeActions.GenerateMenuShowCommandNames;
    property Snippets: Boolean read FSnippets.Snippets write FSnippets.Snippets;
    property ImportIdeTemplates: Boolean read FSnippets.ImportIdeTemplates write FSnippets.ImportIdeTemplates;
    property IndexProjectGroup: Boolean read FGeneralServer.IndexProjectGroup write FGeneralServer.IndexProjectGroup;
    property IndexSearchPaths: Boolean read FGeneralServer.IndexSearchPaths write FGeneralServer.IndexSearchPaths;
    property IndexLibraryPaths: Boolean read FGeneralServer.IndexLibraryPaths write FGeneralServer.IndexLibraryPaths;
    property IndexUsages: Boolean read FGeneralServer.IndexUsages write FGeneralServer.IndexUsages;
    property MemoryBudgetMb: Integer read FGeneralServer.MemoryBudgetMb write FGeneralServer.MemoryBudgetMb;
    property CheckThreads: Integer read FGeneralServer.CheckThreads write FGeneralServer.CheckThreads;
    property XmlDocExpand: string read FEditorInsight.XmlDocExpand write FEditorInsight.XmlDocExpand;
    property XmlDocMaxLines: Integer read FEditorInsight.XmlDocMaxLines write FEditorInsight.XmlDocMaxLines;
    property StatusField: Boolean read FGeneral.StatusField write FGeneral.StatusField;
    property StatusFieldHidden: string read FGeneral.StatusFieldHidden write FGeneral.StatusFieldHidden;
    property StatusFieldSummary: Boolean read FGeneral.StatusFieldSummary write FGeneral.StatusFieldSummary;
    property StatusFieldToggles: string read FGeneral.StatusFieldToggles write FGeneral.StatusFieldToggles;
    property IndexProgressPlace: string read FGeneral.IndexProgressPlace write FGeneral.IndexProgressPlace;
    property QuickToggleKey: Integer read FEditingKeys.QuickToggleKey write FEditingKeys.QuickToggleKey;
    property QuickToggleKeyPriority: Boolean read FKeyPriorities.QuickToggleKeyPriority
      write FKeyPriorities.QuickToggleKeyPriority;
    property DiagnosticMode: Boolean read FGeneralServer.DiagnosticMode write FGeneralServer.DiagnosticMode;
    property DiagnosticPluginTimings: Boolean read FGeneralServer.DiagnosticPluginTimings
      write FGeneralServer.DiagnosticPluginTimings;
    property DiagnosticSlowMs: Integer read FGeneralServer.DiagnosticSlowMs write FGeneralServer.DiagnosticSlowMs;
    property DiagnosticModeKey: Integer read FEditingKeys.DiagnosticModeKey write FEditingKeys.DiagnosticModeKey;
    property DiagnosticModeKeyPriority: Boolean read FKeyPriorities.DiagnosticModeKeyPriority
      write FKeyPriorities.DiagnosticModeKeyPriority;
    property DiagnosticsProcesses: Boolean read FGeneralServer.DiagnosticsProcesses
      write FGeneralServer.DiagnosticsProcesses;
    property DiagnosticsHangAnalysis: Boolean read FGeneralServer.DiagnosticsHangAnalysis
      write FGeneralServer.DiagnosticsHangAnalysis;
    property DiagnosticsPackageLoadTimes: Boolean read FGeneralServer.DiagnosticsPackageLoadTimes
      write FGeneralServer.DiagnosticsPackageLoadTimes;
    property DiagnosticsMainThreadByModule: Boolean read FGeneralServer.DiagnosticsMainThreadByModule
      write FGeneralServer.DiagnosticsMainThreadByModule;
    property ServerStatusWindow: Boolean read FGeneralServer.ServerStatusWindow write FGeneralServer.ServerStatusWindow;
    property ArchitectureEnabled: Boolean read FGeneralServer.ArchitectureEnabled
      write FGeneralServer.ArchitectureEnabled;
    property QueryEnabled: Boolean read FGeneralServer.QueryEnabled write FGeneralServer.QueryEnabled;
    property ArchitectureScope: string read FGeneralServer.ArchitectureScope write FGeneralServer.ArchitectureScope;
    property ArchitectureIncludeLibraryUnits: Boolean read FGeneralServer.ArchitectureIncludeLibraryUnits
      write FGeneralServer.ArchitectureIncludeLibraryUnits;
    property ArchitectureCentralUnits: Integer read FGeneralServer.ArchitectureCentralUnits
      write FGeneralServer.ArchitectureCentralUnits;
    property ArchitectureWindowPlaced: Boolean read FGeneral.ArchitectureWindowPlaced
      write FGeneral.ArchitectureWindowPlaced;
    property UnitRelationsWindowPlaced: Boolean read FGeneral.UnitRelationsWindowPlaced
      write FGeneral.UnitRelationsWindowPlaced;
    property HotspotsEnabled: Boolean read FGeneralServer.HotspotsEnabled write FGeneralServer.HotspotsEnabled;
    property HotspotsMonths: Integer read FGeneralServer.HotspotsMonths write FGeneralServer.HotspotsMonths;
    property HotspotsCouplingMinCommits: Integer read FGeneralServer.HotspotsCouplingMinCommits
      write FGeneralServer.HotspotsCouplingMinCommits;
    property HotspotsWindowPlaced: Boolean read FGeneral.HotspotsWindowPlaced write FGeneral.HotspotsWindowPlaced;
    property SymbolPath: Boolean read FEditorNavigation.SymbolPath write FEditorNavigation.SymbolPath;
    property ExperimentalEnabled: Boolean read FGeneralServer.ExperimentalEnabled
      write FGeneralServer.ExperimentalEnabled;
    property SetupChecklist: Boolean read FGeneral.SetupChecklist write FGeneral.SetupChecklist;
    property SetupChecklistSeen: Boolean read FGeneral.SetupChecklistSeen write FGeneral.SetupChecklistSeen;
    property ActivityBar: Boolean read FGeneral.ActivityBar write FGeneral.ActivityBar;
    property ActivityBarMode: string read FGeneral.ActivityBarMode write FGeneral.ActivityBarMode;
    property ActivityBarItems: string read FGeneral.ActivityBarItems write FGeneral.ActivityBarItems;
    property ActivityBarBadges: Boolean read FGeneral.ActivityBarBadges write FGeneral.ActivityBarBadges;
    property WindowBarsHidden: string read FGeneral.WindowBarsHidden write FGeneral.WindowBarsHidden;
    property KeyOverview: Boolean read FNavigationKeys.KeyOverview write FNavigationKeys.KeyOverview;
    property KeyStartupCheck: Boolean read FEditingKeys.KeyStartupCheck write FEditingKeys.KeyStartupCheck;
    property ShortcutTips: Boolean read FGeneral.ShortcutTips write FGeneral.ShortcutTips;
    property ShortcutTipsScope: string read FGeneral.ShortcutTipsScope write FGeneral.ShortcutTipsScope;
    property SafeAskAfterCrash: Boolean read FGeneralServer.SafeAskAfterCrash write FGeneralServer.SafeAskAfterCrash;
    property SafeAutoAfterRepeatedCrash: Boolean read FGeneralServer.SafeAutoAfterRepeatedCrash
      write FGeneralServer.SafeAutoAfterRepeatedCrash;
    property SafeStartupKey: string read FGeneralServer.SafeStartupKey write FGeneralServer.SafeStartupKey;
    property SafeStartupTimeoutMs: Integer read FGeneralServer.SafeStartupTimeoutMs
      write FGeneralServer.SafeStartupTimeoutMs;
    property SafeKeepSettingsHistory: Integer read FGeneralServer.SafeKeepSettingsHistory
      write FGeneralServer.SafeKeepSettingsHistory;
    property UndoMultiFile: Boolean read FEditorInsight.UndoMultiFile write FEditorInsight.UndoMultiFile;
    property UndoMultiFileDepth: Integer read FEditorInsight.UndoMultiFileDepth write FEditorInsight.UndoMultiFileDepth;
    property UndoMultiFilePersist: Boolean read FEditorInsight.UndoMultiFilePersist
      write FEditorInsight.UndoMultiFilePersist;
    property UndoMultiFileMaxSizeMb: Integer read FEditorInsight.UndoMultiFileMaxSizeMb
      write FEditorInsight.UndoMultiFileMaxSizeMb;
    property UndoMultiFileOnConflict: string read FEditorInsight.UndoMultiFileOnConflict
      write FEditorInsight.UndoMultiFileOnConflict;
    property UndoMultiFileNewFiles: string read FEditorInsight.UndoMultiFileNewFiles
      write FEditorInsight.UndoMultiFileNewFiles;
    property UndoKey: Integer read FEditingKeys.UndoKey write FEditingKeys.UndoKey;
    property RedoKey: Integer read FEditingKeys.RedoKey write FEditingKeys.RedoKey;
    property UpdatesCheck: Boolean read FGeneral.UpdatesCheck write FGeneral.UpdatesCheck;
    property UpdatesInstall: string read FGeneral.UpdatesInstall write FGeneral.UpdatesInstall;
    property UpdatesChannel: string read FGeneral.UpdatesChannel write FGeneral.UpdatesChannel;
    property UpdatesNewModules: string read FGeneral.UpdatesNewModules write FGeneral.UpdatesNewModules;
    property BugReportAnonymize: Boolean read FGeneralServer.BugReportAnonymize write FGeneralServer.BugReportAnonymize;
    property LogNames: Boolean read FGeneralServer.LogNames write FGeneralServer.LogNames;
    property UnitSearchEnabled: Boolean read FUnitSearch.UnitSearchEnabled write FUnitSearch.UnitSearchEnabled;
    property UnitSearchReplaceIdeDialog: Boolean read FUnitSearch.UnitSearchReplaceIdeDialog
      write FUnitSearch.UnitSearchReplaceIdeDialog;
    property UnitSearchReplaceUseUnitDialog: Boolean read FUnitSearch.UnitSearchReplaceUseUnitDialog
      write FUnitSearch.UnitSearchReplaceUseUnitDialog;
    property UnitSearchReplaceFormsDialog: Boolean read FUnitSearch.UnitSearchReplaceFormsDialog
      write FUnitSearch.UnitSearchReplaceFormsDialog;
    property UnitSearchRememberCollapsed: Boolean read FUnitSearch.UnitSearchRememberCollapsed
      write FUnitSearch.UnitSearchRememberCollapsed;
    property UnitSearchFilters: Boolean read FUnitSearch.UnitSearchFilters write FUnitSearch.UnitSearchFilters;
    property UnitSearchFilterSyntax: Boolean read FUnitSearch.UnitSearchFilterSyntax
      write FUnitSearch.UnitSearchFilterSyntax;
    property UnitSearchFormCaptions: Boolean read FUnitSearch.UnitSearchFormCaptions
      write FUnitSearch.UnitSearchFormCaptions;
    property UnitSearchPreview: Boolean read FUnitSearch.UnitSearchPreview write FUnitSearch.UnitSearchPreview;
    property UnitSearchPreviewForm: Boolean read FUnitSearch.UnitSearchPreviewForm
      write FUnitSearch.UnitSearchPreviewForm;
    property UnitSearchPreviewUsedBy: Boolean read FUnitSearch.UnitSearchPreviewUsedBy
      write FUnitSearch.UnitSearchPreviewUsedBy;
    property UnitSearchPreviewAutoCollapse: Boolean read FUnitSearch.UnitSearchPreviewAutoCollapse
      write FUnitSearch.UnitSearchPreviewAutoCollapse;
    property UnitSearchMultiSelect: Boolean read FUnitSearch.UnitSearchMultiSelect
      write FUnitSearch.UnitSearchMultiSelect;
    property UnitSearchActions: Boolean read FUnitSearch.UnitSearchActions write FUnitSearch.UnitSearchActions;
    property UnitSearchActionsAddUses: Boolean read FUnitSearch.UnitSearchActionsAddUses
      write FUnitSearch.UnitSearchActionsAddUses;
    property UnitSearchPathStyle: string read FUnitSearch.UnitSearchPathStyle write FUnitSearch.UnitSearchPathStyle;
    property UnitSearchGroupBy: string read FUnitSearch.UnitSearchGroupBy write FUnitSearch.UnitSearchGroupBy;
    property UnitSearchDefaultScope: string read FUnitSearch.UnitSearchDefaultScope
      write FUnitSearch.UnitSearchDefaultScope;
    property UnitSearchRecent: Integer read FUnitSearch.UnitSearchRecent write FUnitSearch.UnitSearchRecent;
    property UnitSearchKey: Integer read FNavigationKeys.UnitSearchKey write FNavigationKeys.UnitSearchKey;
    property QuickOpen: Boolean read FEditorNavigation.QuickOpen write FEditorNavigation.QuickOpen;
    property QuickOpenLibrary: Boolean read FEditorNavigation.QuickOpenLibrary write FEditorNavigation.QuickOpenLibrary;
    property QuickOpenSignatures: Boolean read FEditorNavigation.QuickOpenSignatures
      write FEditorNavigation.QuickOpenSignatures;
    property QuickOpenKey: Integer read FNavigationKeys.QuickOpenKey write FNavigationKeys.QuickOpenKey;
    property NavHistory: Boolean read FEditorNavigation.NavHistory write FEditorNavigation.NavHistory;
    property MouseNavButtons: Boolean read FEditorNavigation.MouseNavButtons
      write FEditorNavigation.MouseNavButtons;
    property NavBackKey: Integer read FNavigationKeys.NavBackKey write FNavigationKeys.NavBackKey;
    property NavForwardKey: Integer read FNavigationKeys.NavForwardKey write FNavigationKeys.NavForwardKey;
    property LastEditKey: Integer read FNavigationKeys.LastEditKey write FNavigationKeys.LastEditKey;
    property Peek: Boolean read FEditorNavigation.Peek write FEditorNavigation.Peek;
    property PeekHeightLines: Integer read FEditorNavigation.PeekHeightLines write FEditorNavigation.PeekHeightLines;
    property PeekShowImplementation: Boolean read FEditorNavigation.PeekShowImplementation
      write FEditorNavigation.PeekShowImplementation;
    property ReferencesInferred: Boolean read FEditorNavigation.ReferencesInferred
      write FEditorNavigation.ReferencesInferred;
    property ReferencesAccess: Boolean read FEditorNavigation.ReferencesAccess
      write FEditorNavigation.ReferencesAccess;
    property ReferencesTextMatches: Boolean read FEditorNavigation.ReferencesTextMatches
      write FEditorNavigation.ReferencesTextMatches;
    property CallHierarchyDiagram: Boolean read FEditorNavigation.CallHierarchyDiagram
      write FEditorNavigation.CallHierarchyDiagram;
    property Impact: Boolean read FEditorNavigation.Impact write FEditorNavigation.Impact;
    property ImpactDepth: Integer read FEditorNavigation.ImpactDepth write FEditorNavigation.ImpactDepth;
    property DataFlow: Boolean read FEditorNavigation.DataFlow write FEditorNavigation.DataFlow;
    property DataFlowMaxDepth: Integer read FEditorNavigation.DataFlowMaxDepth write FEditorNavigation.DataFlowMaxDepth;
    property DataFlowExcludeTests: Boolean read FEditorNavigation.DataFlowExcludeTests
      write FEditorNavigation.DataFlowExcludeTests;
    property PeekDefinitionKey: Integer read FNavigationKeys.PeekDefinitionKey write FNavigationKeys.PeekDefinitionKey;
    property PeekReferencesKey: Integer read FNavigationKeys.PeekReferencesKey write FNavigationKeys.PeekReferencesKey;
    property CounterpartViewKey: Integer read FNavigationKeys.CounterpartViewKey
      write FNavigationKeys.CounterpartViewKey;
    property Outline: Boolean read FEditorNavigation.Outline write FEditorNavigation.Outline;
    property OutlineSort: string read FEditorNavigation.OutlineSort write FEditorNavigation.OutlineSort;
    property OutlineFollowCursor: Boolean read FEditorNavigation.OutlineFollowCursor
      write FEditorNavigation.OutlineFollowCursor;
    property OutlineConditions: Boolean read FEditorNavigation.OutlineConditions
      write FEditorNavigation.OutlineConditions;
    property OutlineInherited: Boolean read FEditorNavigation.OutlineInherited
      write FEditorNavigation.OutlineInherited;
    property OutlineDragMembers: Boolean read FEditorNavigation.OutlineDragMembers
      write FEditorNavigation.OutlineDragMembers;
    property OutlineStructureView: string read FEditorNavigation.OutlineStructureView
      write FEditorNavigation.OutlineStructureView;
    property OutlineStructureViewFindings: Boolean read FEditorNavigation.OutlineStructureViewFindings
      write FEditorNavigation.OutlineStructureViewFindings;
    property Breadcrumbs: Boolean read FStickyScroll.Breadcrumbs write FStickyScroll.Breadcrumbs;
    property BreadcrumbsShowUnit: Boolean read FStickyScroll.BreadcrumbsShowUnit
      write FStickyScroll.BreadcrumbsShowUnit;
    property BreadcrumbsVisibility: Boolean read FStickyScroll.BreadcrumbsVisibility
      write FStickyScroll.BreadcrumbsVisibility;
    property BreadcrumbsMemberBlocks: Boolean read FStickyScroll.BreadcrumbsMemberBlocks
      write FStickyScroll.BreadcrumbsMemberBlocks;
    property BreadcrumbsVisibilityMark: Boolean read FStickyScroll.BreadcrumbsVisibilityMark
      write FStickyScroll.BreadcrumbsVisibilityMark;
    property BreadcrumbsDeclarationBlocks: Boolean read FStickyScroll.BreadcrumbsDeclarationBlocks
      write FStickyScroll.BreadcrumbsDeclarationBlocks;
    property BreadcrumbsConditionals: Boolean read FStickyScroll.BreadcrumbsConditionals
      write FStickyScroll.BreadcrumbsConditionals;
    property BreadcrumbsRegions: Boolean read FStickyScroll.BreadcrumbsRegions write FStickyScroll.BreadcrumbsRegions;
    property BreadcrumbsStatements: Boolean read FStickyScroll.BreadcrumbsStatements
      write FStickyScroll.BreadcrumbsStatements;
    property BreadcrumbsSectionCounts: Boolean read FStickyScroll.BreadcrumbsSectionCounts
      write FStickyScroll.BreadcrumbsSectionCounts;
    property BreadcrumbsSectionAppend: Boolean read FStickyScroll.BreadcrumbsSectionAppend
      write FStickyScroll.BreadcrumbsSectionAppend;
    property BreadcrumbsSectionCreate: Boolean read FStickyScroll.BreadcrumbsSectionCreate
      write FStickyScroll.BreadcrumbsSectionCreate;
    property BreadcrumbsContextMenu: Boolean read FStickyScroll.BreadcrumbsContextMenu
      write FStickyScroll.BreadcrumbsContextMenu;
    property BreadcrumbsOverloads: Boolean read FStickyScroll.BreadcrumbsOverloads
      write FStickyScroll.BreadcrumbsOverloads;
    property BreadcrumbsInterfaces: Boolean read FStickyScroll.BreadcrumbsInterfaces
      write FStickyScroll.BreadcrumbsInterfaces;
    property BreadcrumbsMetrics: Boolean read FStickyScroll.BreadcrumbsMetrics
      write FStickyScroll.BreadcrumbsMetrics;
    property BreadcrumbsIdeColors: Boolean read FStickyScroll.BreadcrumbsIdeColors
      write FStickyScroll.BreadcrumbsIdeColors;
    property BreadcrumbsHideIdeToolbar: Boolean read FStickyScroll.BreadcrumbsHideIdeToolbar
      write FStickyScroll.BreadcrumbsHideIdeToolbar;
    property EditorToolbar: Boolean read FEditorView.EditorToolbar write FEditorView.EditorToolbar;
    property EditorToolbarPosition: string read FEditorView.EditorToolbarPosition
      write FEditorView.EditorToolbarPosition;
    property EditorToolbarItems: string read FEditorView.EditorToolbarItems write FEditorView.EditorToolbarItems;
    property EditorToolbarReturnButton: Boolean read FEditorView.EditorToolbarReturnButton
      write FEditorView.EditorToolbarReturnButton;
    property EditorToolbarLabels: Boolean read FEditorView.EditorToolbarLabels write FEditorView.EditorToolbarLabels;
    property EditorStatusBar: Boolean read FEditorView.EditorStatusBar write FEditorView.EditorStatusBar;
    property EditorStatusBarItems: string read FEditorView.EditorStatusBarItems write FEditorView.EditorStatusBarItems;
    property EditorStatusBarTests: Boolean read FEditorView.EditorStatusBarTests write FEditorView.EditorStatusBarTests;
    property EditorDesignerBar: Boolean read FEditorView.EditorDesignerBar write FEditorView.EditorDesignerBar;
    property DesignerSearchKey: Integer read FEditorView.DesignerSearchKey write FEditorView.DesignerSearchKey;
    property DesignerSearchStyle: string read FEditorView.DesignerSearchStyle write FEditorView.DesignerSearchStyle;
    property DesignerFuzzySearch: Boolean read FEditorView.DesignerFuzzySearch write FEditorView.DesignerFuzzySearch;
    property DesignerTabOrderClick: Boolean read FEditorView.DesignerTabOrderClick
      write FEditorView.DesignerTabOrderClick;
    property DesignerTabOrderOverlay: Boolean read FEditorView.DesignerTabOrderOverlay
      write FEditorView.DesignerTabOrderOverlay;
    property DesignerTabOrderPaths: Boolean read FEditorView.DesignerTabOrderPaths
      write FEditorView.DesignerTabOrderPaths;
    property DesignerTabOrderColors: Boolean read FEditorView.DesignerTabOrderColors
      write FEditorView.DesignerTabOrderColors;
    property DesignerAlign: Boolean read FEditorView.DesignerAlign write FEditorView.DesignerAlign;
    property DesignerSelectSimilar: Boolean read FEditorView.DesignerSelectSimilar
      write FEditorView.DesignerSelectSimilar;
    property DesignerSelectDescendants: Boolean read FEditorView.DesignerSelectDescendants
      write FEditorView.DesignerSelectDescendants;
    property DesignerSelectScope: string read FEditorView.DesignerSelectScope write FEditorView.DesignerSelectScope;
    property DesignerSelectionSets: Boolean read FEditorView.DesignerSelectionSets
      write FEditorView.DesignerSelectionSets;
    property DesignerSelectionSetsShortcuts: Boolean read FEditorView.DesignerSelectionSetsShortcuts
      write FEditorView.DesignerSelectionSetsShortcuts;
    property DesignerSelectionSetsStorage: string read FEditorView.DesignerSelectionSetsStorage
      write FEditorView.DesignerSelectionSetsStorage;
    property DesignerSelectionSetsSaveKey: Integer read FEditorView.DesignerSelectionSetsSaveKey
      write FEditorView.DesignerSelectionSetsSaveKey;
    property DesignerShowInDesigner: Boolean read FEditorView.DesignerShowInDesigner
      write FEditorView.DesignerShowInDesigner;
    property DesignerShowInDesignerKey: Integer read FEditorView.DesignerShowInDesignerKey
      write FEditorView.DesignerShowInDesignerKey;
    property DesignerPropertySearch: Boolean read FEditorView.DesignerPropertySearch
      write FEditorView.DesignerPropertySearch;
    property DesignerUsages: Boolean read FEditorView.DesignerUsages write FEditorView.DesignerUsages;
    property DesignerUsagesStatusCount: Boolean read FEditorView.DesignerUsagesStatusCount
      write FEditorView.DesignerUsagesStatusCount;
    property DesignerUsagesScope: string read FEditorView.DesignerUsagesScope write FEditorView.DesignerUsagesScope;
    property DesignerUsagesKey: Integer read FEditorView.DesignerUsagesKey write FEditorView.DesignerUsagesKey;
    property DesignerSpatialNavigation: Boolean read FEditorView.DesignerSpatialNavigation
      write FEditorView.DesignerSpatialNavigation;
    property DesignerSpatialCrossContainers: Boolean read FEditorView.DesignerSpatialCrossContainers
      write FEditorView.DesignerSpatialCrossContainers;
    property DesignerMeasureDistances: Boolean read FEditorView.DesignerMeasureDistances
      write FEditorView.DesignerMeasureDistances;
    property DesignerMeasureAltKey: Boolean read FEditorView.DesignerMeasureAltKey
      write FEditorView.DesignerMeasureAltKey;
    property DesignerResizePreview: Boolean read FEditorView.DesignerResizePreview
      write FEditorView.DesignerResizePreview;
    property DesignerResizePreviewSizes: string read FEditorView.DesignerResizePreviewSizes
      write FEditorView.DesignerResizePreviewSizes;
    property DesignerResizePreviewShowAnchors: Boolean read FEditorView.DesignerResizePreviewShowAnchors
      write FEditorView.DesignerResizePreviewShowAnchors;
    property DesignerScalePreview: Boolean read FEditorView.DesignerScalePreview
      write FEditorView.DesignerScalePreview;
    property DesignerScalePreviewLevels: string read FEditorView.DesignerScalePreviewLevels
      write FEditorView.DesignerScalePreviewLevels;
    property DesignerScalePreviewScreens: string read FEditorView.DesignerScalePreviewScreens
      write FEditorView.DesignerScalePreviewScreens;
    property DesignerLongTextFactor: Integer read FEditorView.DesignerLongTextFactor
      write FEditorView.DesignerLongTextFactor;
    property DesignerNameSuggest: Boolean read FEditorView.DesignerNameSuggest write FEditorView.DesignerNameSuggest;
    property DesignerNameSuggestSources: string read FEditorView.DesignerNameSuggestSources
      write FEditorView.DesignerNameSuggestSources;
    property DesignerNameSuggestUmlauts: string read FEditorView.DesignerNameSuggestUmlauts
      write FEditorView.DesignerNameSuggestUmlauts;
    property DesignerNameSuggestRenameHandlers: Boolean read FEditorView.DesignerNameSuggestRenameHandlers
      write FEditorView.DesignerNameSuggestRenameHandlers;
    property DesignerNameSuggestPrefixes: string read FEditorView.DesignerNameSuggestPrefixes
      write FEditorView.DesignerNameSuggestPrefixes;
    property DesignerStructure: Boolean read FEditorView.DesignerStructure write FEditorView.DesignerStructure;
    property DesignerStructureHideOnForm: Boolean read FEditorView.DesignerStructureHideOnForm
      write FEditorView.DesignerStructureHideOnForm;
    property DesignerStructureReparent: Boolean read FEditorView.DesignerStructureReparent
      write FEditorView.DesignerStructureReparent;
    property DesignerDataBindings: Boolean read FEditorView.DesignerDataBindings
      write FEditorView.DesignerDataBindings;
    property DesignerExtractFrame: Boolean read FEditorView.DesignerExtractFrame
      write FEditorView.DesignerExtractFrame;
    property DesignerEventMap: Boolean read FEditorView.DesignerEventMap write FEditorView.DesignerEventMap;
    property DesignerRememberButtons: Boolean read FEditorView.DesignerRememberButtons
      write FEditorView.DesignerRememberButtons;
    property DesignerBarButtons: string read FEditorView.DesignerBarButtons write FEditorView.DesignerBarButtons;
    property DesignerLayout: Boolean read FEditorView.DesignerLayout write FEditorView.DesignerLayout;
    property DesignerLayoutName: string read FEditorView.DesignerLayoutName write FEditorView.DesignerLayoutName;
    property DesignerLayoutReturnTo: string read FEditorView.DesignerLayoutReturnTo
      write FEditorView.DesignerLayoutReturnTo;
    property DesignerLayoutSkipWhileDebugging: Boolean read FEditorView.DesignerLayoutSkipWhileDebugging
      write FEditorView.DesignerLayoutSkipWhileDebugging;
    property DesignerFitToText:Boolean read FEditorView.DesignerFitToText write FEditorView.DesignerFitToText;
    property DesignerFitToTextMinWidth: Integer read FEditorView.DesignerFitToTextMinWidth
      write FEditorView.DesignerFitToTextMinWidth;
    property DesignerFitToTextPadding: Integer read FEditorView.DesignerFitToTextPadding
      write FEditorView.DesignerFitToTextPadding;
    property DesignerFitToTextSources: string read FEditorView.DesignerFitToTextSources
      write FEditorView.DesignerFitToTextSources;
    property DesignerButtonBar: Boolean read FEditorView.DesignerButtonBar write FEditorView.DesignerButtonBar;
    property DesignerButtonBarOrder: string read FEditorView.DesignerButtonBarOrder
      write FEditorView.DesignerButtonBarOrder;
    property DesignerButtonBarPosition: string read FEditorView.DesignerButtonBarPosition
      write FEditorView.DesignerButtonBarPosition;
    property DesignerButtonBarGap: Integer read FEditorView.DesignerButtonBarGap write FEditorView.DesignerButtonBarGap;
    property DesignerButtonBarMargin: Integer read FEditorView.DesignerButtonBarMargin
      write FEditorView.DesignerButtonBarMargin;
    property DesignerButtonBarSetModalResult: Boolean read FEditorView.DesignerButtonBarSetModalResult
      write FEditorView.DesignerButtonBarSetModalResult;
    property DesignerButtonBarRoles: string read FEditorView.DesignerButtonBarRoles
      write FEditorView.DesignerButtonBarRoles;
    property DesignerDuplicateRow: Boolean read FEditorView.DesignerDuplicateRow
      write FEditorView.DesignerDuplicateRow;
    property DesignerDuplicateRowShareEvents: Boolean read FEditorView.DesignerDuplicateRowShareEvents
      write FEditorView.DesignerDuplicateRowShareEvents;
    property DesignerDuplicateRowDefaultGap: Integer read FEditorView.DesignerDuplicateRowDefaultGap
      write FEditorView.DesignerDuplicateRowDefaultGap;
    property DesignerInsertSpace: Boolean read FEditorView.DesignerInsertSpace
      write FEditorView.DesignerInsertSpace;
    property DesignerInsertSpaceGrowParent: Boolean read FEditorView.DesignerInsertSpaceGrowParent
      write FEditorView.DesignerInsertSpaceGrowParent;
    property DesignerFitContainer: Boolean read FEditorView.DesignerFitContainer
      write FEditorView.DesignerFitContainer;
    property DesignerFitContainerPadding: Integer read FEditorView.DesignerFitContainerPadding
      write FEditorView.DesignerFitContainerPadding;
    property DesignerFitContainerAlignTopLeft: Boolean read FEditorView.DesignerFitContainerAlignTopLeft
      write FEditorView.DesignerFitContainerAlignTopLeft;
    property DesignerNearAlignment: Boolean read FEditorView.DesignerNearAlignment
      write FEditorView.DesignerNearAlignment;
    property DesignerNearAlignmentTolerance: Integer read FEditorView.DesignerNearAlignmentTolerance
      write FEditorView.DesignerNearAlignmentTolerance;
    property DesignerNearAlignmentBaseline: Boolean read FEditorView.DesignerNearAlignmentBaseline
      write FEditorView.DesignerNearAlignmentBaseline;
    property DesignerNearAlignmentIgnoreClasses: string read FEditorView.DesignerNearAlignmentIgnoreClasses
      write FEditorView.DesignerNearAlignmentIgnoreClasses;
    property DesignerDefaultSizes: Boolean read FEditorView.DesignerDefaultSizes
      write FEditorView.DesignerDefaultSizes;
    property DesignerDefaultSizesTable: string read FEditorView.DesignerDefaultSizesTable
      write FEditorView.DesignerDefaultSizesTable;
    property DesignerDefaultSizesApplyOnInsert: Boolean read FEditorView.DesignerDefaultSizesApplyOnInsert
      write FEditorView.DesignerDefaultSizesApplyOnInsert;
    property DesignerDefaultSizesMarkDeviations: Boolean read FEditorView.DesignerDefaultSizesMarkDeviations
      write FEditorView.DesignerDefaultSizesMarkDeviations;
    property DesignerZOrder: Boolean read FEditorView.DesignerZOrder write FEditorView.DesignerZOrder;
    property DesignerZOrderShortcuts: Boolean read FEditorView.DesignerZOrderShortcuts
      write FEditorView.DesignerZOrderShortcuts;
    property DesignerZOrderIncludeParents: Boolean read FEditorView.DesignerZOrderIncludeParents
      write FEditorView.DesignerZOrderIncludeParents;
    property DesignerPropertyPainter: Boolean read FEditorView.DesignerPropertyPainter
      write FEditorView.DesignerPropertyPainter;
    property DesignerPropertyPainterDefaultGroups: string read FEditorView.DesignerPropertyPainterDefaultGroups
      write FEditorView.DesignerPropertyPainterDefaultGroups;
    property DesignerPropertyPainterRememberPerClass: Boolean read FEditorView.DesignerPropertyPainterRememberPerClass
      write FEditorView.DesignerPropertyPainterRememberPerClass;
    property DesignerSuggestAnchors: Boolean read FEditorView.DesignerSuggestAnchors
      write FEditorView.DesignerSuggestAnchors;
    property DesignerSuggestAnchorsEdgeDistance: Integer read FEditorView.DesignerSuggestAnchorsEdgeDistance
      write FEditorView.DesignerSuggestAnchorsEdgeDistance;
    property DesignerSuggestAnchorsKeepExisting: Boolean read FEditorView.DesignerSuggestAnchorsKeepExisting
      write FEditorView.DesignerSuggestAnchorsKeepExisting;
    property DesignerSuggestAnchorsFillClasses: string read FEditorView.DesignerSuggestAnchorsFillClasses
      write FEditorView.DesignerSuggestAnchorsFillClasses;
    property DesignerTextTable: Boolean read FEditorView.DesignerTextTable write FEditorView.DesignerTextTable;
    property DesignerTextTableChecks: string read FEditorView.DesignerTextTableChecks
      write FEditorView.DesignerTextTableChecks;
    property DesignerTextTableSynonyms: string read FEditorView.DesignerTextTableSynonyms
      write FEditorView.DesignerTextTableSynonyms;
    property DesignerTextTableExcludeProperties: string read FEditorView.DesignerTextTableExcludeProperties
      write FEditorView.DesignerTextTableExcludeProperties;
    property DesignerLabelPairs: Boolean read FEditorView.DesignerLabelPairs write FEditorView.DesignerLabelPairs;
    property DesignerLabelPairsBaseline: Boolean read FEditorView.DesignerLabelPairsBaseline
      write FEditorView.DesignerLabelPairsBaseline;
    property DesignerLabelPairsFocusControl: Boolean read FEditorView.DesignerLabelPairsFocusControl
      write FEditorView.DesignerLabelPairsFocusControl;
    property DesignerLabelPairsMoveTogether: Boolean read FEditorView.DesignerLabelPairsMoveTogether
      write FEditorView.DesignerLabelPairsMoveTogether;
    property DesignerLabelPairsPairDistance: Integer read FEditorView.DesignerLabelPairsPairDistance
      write FEditorView.DesignerLabelPairsPairDistance;
    property DesignerLabelPairsNewLabelPosition: string read FEditorView.DesignerLabelPairsNewLabelPosition
      write FEditorView.DesignerLabelPairsNewLabelPosition;
    property DesignerLabelPairsAbbreviations: string read FEditorView.DesignerLabelPairsAbbreviations
      write FEditorView.DesignerLabelPairsAbbreviations;
    property DesignerArrangeForm: Boolean read FEditorView.DesignerArrangeForm write FEditorView.DesignerArrangeForm;
    property DesignerArrangeFormRowGap: Integer read FEditorView.DesignerArrangeFormRowGap
      write FEditorView.DesignerArrangeFormRowGap;
    property DesignerArrangeFormLabelGap: Integer read FEditorView.DesignerArrangeFormLabelGap
      write FEditorView.DesignerArrangeFormLabelGap;
    property DesignerArrangeFormLabelAlign: string read FEditorView.DesignerArrangeFormLabelAlign
      write FEditorView.DesignerArrangeFormLabelAlign;
    property DesignerArrangeFormEqualFieldWidth: Boolean read FEditorView.DesignerArrangeFormEqualFieldWidth
      write FEditorView.DesignerArrangeFormEqualFieldWidth;
    property DesignerArrangeFormTwoPerRow: Boolean read FEditorView.DesignerArrangeFormTwoPerRow
      write FEditorView.DesignerArrangeFormTwoPerRow;
    property DesignerArrangeFormSetTabOrder: Boolean read FEditorView.DesignerArrangeFormSetTabOrder
      write FEditorView.DesignerArrangeFormSetTabOrder;
    property DesignerWrapInContainer: Boolean read FEditorView.DesignerWrapInContainer
      write FEditorView.DesignerWrapInContainer;
    property DesignerWrapInContainerPadding: Integer read FEditorView.DesignerWrapInContainerPadding
      write FEditorView.DesignerWrapInContainerPadding;
    property DesignerWrapInContainerDefaultClass: string read FEditorView.DesignerWrapInContainerDefaultClass
      write FEditorView.DesignerWrapInContainerDefaultClass;
    property DesignerWrapInContainerClasses: string read FEditorView.DesignerWrapInContainerClasses
      write FEditorView.DesignerWrapInContainerClasses;
    property DesignerFontsColors: Boolean read FEditorView.DesignerFontsColors write FEditorView.DesignerFontsColors;
    property DesignerFontsColorsRestoreParent: Boolean read FEditorView.DesignerFontsColorsRestoreParent
      write FEditorView.DesignerFontsColorsRestoreParent;
    property DesignerFontsColorsIgnoreColors: string read FEditorView.DesignerFontsColorsIgnoreColors
      write FEditorView.DesignerFontsColorsIgnoreColors;
    property DesignerGroups: Boolean read FEditorView.DesignerGroups write FEditorView.DesignerGroups;
    property DesignerGroupsMemberClick: string read FEditorView.DesignerGroupsMemberClick
      write FEditorView.DesignerGroupsMemberClick;
    property DesignerGroupsStorage: string read FEditorView.DesignerGroupsStorage
      write FEditorView.DesignerGroupsStorage;
    property DesignerInlineCaption: Boolean read FEditorView.DesignerInlineCaption
      write FEditorView.DesignerInlineCaption;
    property DesignerInlineCaptionSlowDoubleClick: Boolean read FEditorView.DesignerInlineCaptionSlowDoubleClick
      write FEditorView.DesignerInlineCaptionSlowDoubleClick;
    property DesignerInlineCaptionAutoWidth: Boolean read FEditorView.DesignerInlineCaptionAutoWidth
      write FEditorView.DesignerInlineCaptionAutoWidth;
    property DesignerInlineCaptionKey: Integer read FEditorView.DesignerInlineCaptionKey
      write FEditorView.DesignerInlineCaptionKey;
    property DesignerInlineCaptionProperties: string read FEditorView.DesignerInlineCaptionProperties
      write FEditorView.DesignerInlineCaptionProperties;
    property DesignerGapHandles: Boolean read FEditorView.DesignerGapHandles write FEditorView.DesignerGapHandles;
    property DesignerGapHandlesSnapValues: string read FEditorView.DesignerGapHandlesSnapValues
      write FEditorView.DesignerGapHandlesSnapValues;
    property DesignerGapHandlesAnchor: string read FEditorView.DesignerGapHandlesAnchor
      write FEditorView.DesignerGapHandlesAnchor;
    property DesignerMultiResize: Boolean read FEditorView.DesignerMultiResize write FEditorView.DesignerMultiResize;
    property DesignerMultiResizeMode: string read FEditorView.DesignerMultiResizeMode
      write FEditorView.DesignerMultiResizeMode;
    property DesignerMultiResizeLeftTopHandles: Boolean read FEditorView.DesignerMultiResizeLeftTopHandles
      write FEditorView.DesignerMultiResizeLeftTopHandles;
    property DesignerSelectionBar: Boolean read FEditorView.DesignerSelectionBar write FEditorView.DesignerSelectionBar;
    property DesignerSelectionBarMode: string read FEditorView.DesignerSelectionBarMode
      write FEditorView.DesignerSelectionBarMode;
    property DesignerSelectionBarDelayMs: Integer read FEditorView.DesignerSelectionBarDelayMs
      write FEditorView.DesignerSelectionBarDelayMs;
    property DesignerSelectionBarItems: string read FEditorView.DesignerSelectionBarItems
      write FEditorView.DesignerSelectionBarItems;
    property DesignerSelectionBarKey: Integer read FEditorView.DesignerSelectionBarKey
      write FEditorView.DesignerSelectionBarKey;
    property DesignerMagnifier: Boolean read FEditorView.DesignerMagnifier write FEditorView.DesignerMagnifier;
    property DesignerMagnifierZoom: Integer read FEditorView.DesignerMagnifierZoom
      write FEditorView.DesignerMagnifierZoom;
    property DesignerMagnifierGrid: Boolean read FEditorView.DesignerMagnifierGrid
      write FEditorView.DesignerMagnifierGrid;
    property DesignerMagnifierEdges: Boolean read FEditorView.DesignerMagnifierEdges
      write FEditorView.DesignerMagnifierEdges;
    property DesignerMagnifierKey: Integer read FEditorView.DesignerMagnifierKey
      write FEditorView.DesignerMagnifierKey;
    property DesignerUndo: Boolean read FEditorView.DesignerUndo write FEditorView.DesignerUndo;
    property DesignerUndoSteps: Integer read FEditorView.DesignerUndoSteps write FEditorView.DesignerUndoSteps;
    property QuickBookmarks: Boolean read FBookmarks.QuickBookmarks write FBookmarks.QuickBookmarks;
    property QuickBookmarksGutter: Boolean read FBookmarks.QuickBookmarksGutter write FBookmarks.QuickBookmarksGutter;
    property QuickBookmarksGutterClick: Boolean read FBookmarks.QuickBookmarksGutterClick
      write FBookmarks.QuickBookmarksGutterClick;
    property QuickBookmarksNumberedKeys: Boolean read FBookmarks.QuickBookmarksNumberedKeys
      write FBookmarks.QuickBookmarksNumberedKeys;
    property QuickBookmarkKey: Integer read FBookmarks.QuickBookmarkKey write FBookmarks.QuickBookmarkKey;
    property QuickBookmarkKeyPriority: Boolean read FKeyPriorities.QuickBookmarkKeyPriority
      write FKeyPriorities.QuickBookmarkKeyPriority;
    property QuickBookmarkChordWait: Integer read FBookmarks.QuickBookmarkChordWait
      write FBookmarks.QuickBookmarkChordWait;
    property QuickBookmarkSetKey: Integer read FNavigationKeys.QuickBookmarkSetKey
      write FNavigationKeys.QuickBookmarkSetKey;
    property QuickBookmarkSetKeyPriority: Boolean read FKeyPriorities.QuickBookmarkSetKeyPriority
      write FKeyPriorities.QuickBookmarkSetKeyPriority;
    property QuickBookmarkJumpKey: Integer read FNavigationKeys.QuickBookmarkJumpKey
      write FNavigationKeys.QuickBookmarkJumpKey;
    property QuickBookmarkJumpKeyPriority: Boolean read FKeyPriorities.QuickBookmarkJumpKeyPriority
      write FKeyPriorities.QuickBookmarkJumpKeyPriority;
    property QuickBookmarksScope: string read FBookmarks.QuickBookmarksScope write FBookmarks.QuickBookmarksScope;
    property QuickBookmarksImportIde: Boolean read FBookmarks.QuickBookmarksImportIde
      write FBookmarks.QuickBookmarksImportIde;
    property NextBookmarkKey: Integer read FNavigationKeys.NextBookmarkKey write FNavigationKeys.NextBookmarkKey;
    property PreviousBookmarkKey: Integer read FNavigationKeys.PreviousBookmarkKey
      write FNavigationKeys.PreviousBookmarkKey;
    property BookmarkGroupsAutoDone: Boolean read FBookmarks.BookmarkGroupsAutoDone
      write FBookmarks.BookmarkGroupsAutoDone;
    property BookmarkNextOpenKey: Integer read FNavigationKeys.BookmarkNextOpenKey
      write FNavigationKeys.BookmarkNextOpenKey;
    property PlaceStack: Boolean read FBookmarks.PlaceStack write FBookmarks.PlaceStack;
    property NoteReminders: Boolean read FBookmarks.NoteReminders write FBookmarks.NoteReminders;
    property BookmarksHoverPreview: Boolean read FBookmarks.BookmarksHoverPreview
      write FBookmarks.BookmarksHoverPreview;
    property BookmarksTours: Boolean read FBookmarks.BookmarksTours write FBookmarks.BookmarksTours;
    property PlaceStackPushKey: Integer read FNavigationKeys.PlaceStackPushKey
      write FNavigationKeys.PlaceStackPushKey;
    property PlaceStackPopKey: Integer read FNavigationKeys.PlaceStackPopKey write FNavigationKeys.PlaceStackPopKey;
    property StickyScroll: Boolean read FStickyScroll.StickyScroll write FStickyScroll.StickyScroll;
    property StickyScrollMaxLines: Integer read FStickyScroll.StickyScrollMaxLines
      write FStickyScroll.StickyScrollMaxLines;
    property StickyScrollTypes: Boolean read FStickyScroll.StickyScrollTypes write FStickyScroll.StickyScrollTypes;
    property StickyScrollRoutines: Boolean read FStickyScroll.StickyScrollRoutines
      write FStickyScroll.StickyScrollRoutines;
    property StickyScrollBlocks: Boolean read FStickyScroll.StickyScrollBlocks write FStickyScroll.StickyScrollBlocks;
    property StickyScrollLoops: Boolean read FStickyScroll.StickyScrollLoops write FStickyScroll.StickyScrollLoops;
    property StickyScrollTry: Boolean read FStickyScroll.StickyScrollTry write FStickyScroll.StickyScrollTry;
    property StickyScrollCase: Boolean read FStickyScroll.StickyScrollCase write FStickyScroll.StickyScrollCase;
    property StickyScrollWith: Boolean read FStickyScroll.StickyScrollWith write FStickyScroll.StickyScrollWith;
    property StickyScrollBlockMinLines: Integer read FStickyScroll.StickyScrollBlockMinLines
      write FStickyScroll.StickyScrollBlockMinLines;
    property Minimap: Boolean read FEditorView.Minimap write FEditorView.Minimap;
    property MinimapRender: string read FEditorView.MinimapRender write FEditorView.MinimapRender;
    property MinimapWidth: Integer read FEditorView.MinimapWidth write FEditorView.MinimapWidth;
    property MinimapScale: Integer read FEditorView.MinimapScale write FEditorView.MinimapScale;
    property MinimapMaxColumn: Integer read FEditorView.MinimapMaxColumn write FEditorView.MinimapMaxColumn;
    property MinimapSide: string read FEditorView.MinimapSide write FEditorView.MinimapSide;
    property MinimapShowSlider: string read FEditorView.MinimapShowSlider write FEditorView.MinimapShowSlider;
    property MinimapSectionHeaders: Boolean read FEditorView.MinimapSectionHeaders
      write FEditorView.MinimapSectionHeaders;
    property MinimapHighlightMethod: Boolean read FEditorView.MinimapHighlightMethod
      write FEditorView.MinimapHighlightMethod;
    property MinimapMarkers: Boolean read FEditorView.MinimapMarkers write FEditorView.MinimapMarkers;
    property MinimapClickJumps: Boolean read FEditorView.MinimapClickJumps write FEditorView.MinimapClickJumps;
    property CounterpartPosition: string read FEditorView.CounterpartPosition write FEditorView.CounterpartPosition;
    property CounterpartWidth: Integer read FEditorView.CounterpartWidth write FEditorView.CounterpartWidth;
    property MinimapNoticeShown: Boolean read FEditorView.MinimapNoticeShown write FEditorView.MinimapNoticeShown;
    property BreadcrumbsKey: Integer read FNavigationKeys.BreadcrumbsKey write FNavigationKeys.BreadcrumbsKey;
    property SectionAppendKey: Integer read FNavigationKeys.SectionAppendKey write FNavigationKeys.SectionAppendKey;
    property GitGutter: Boolean read FEditorTyping.GitGutter write FEditorTyping.GitGutter;
    property GitBlame: Boolean read FEditorTyping.GitBlame write FEditorTyping.GitBlame;
    property GutterColumn: Boolean read FEditorView.GutterColumn write FEditorView.GutterColumn;
    property GutterColumnProblems: Boolean read FEditorView.GutterColumnProblems write FEditorView.GutterColumnProblems;
    property GutterColumnCodeActions: Boolean read FEditorView.GutterColumnCodeActions
      write FEditorView.GutterColumnCodeActions;
    property GutterColumnOverrides: Boolean read FEditorView.GutterColumnOverrides
      write FEditorView.GutterColumnOverrides;
    property SelectionMatches: Boolean read FHighlighting.SelectionMatches write FHighlighting.SelectionMatches;
    property SelectionMatchesMinLength: Integer read FHighlighting.SelectionMatchesMinLength
      write FHighlighting.SelectionMatchesMinLength;
    property SelectionMatchesCaseSensitive: Boolean read FHighlighting.SelectionMatchesCaseSensitive
      write FHighlighting.SelectionMatchesCaseSensitive;
    property SelectionMatchesWholeWord: Boolean read FHighlighting.SelectionMatchesWholeWord
      write FHighlighting.SelectionMatchesWholeWord;
    property SelectionMatchesNavigateF3: Boolean read FHighlighting.SelectionMatchesNavigateF3
      write FHighlighting.SelectionMatchesNavigateF3;
    property SelectionMatchesMaxMatches: Integer read FHighlighting.SelectionMatchesMaxMatches
      write FHighlighting.SelectionMatchesMaxMatches;
    property ExitPoints: Boolean read FHighlighting.ExitPoints write FHighlighting.ExitPoints;
    property ExitPointsExceptions: Boolean read FHighlighting.ExitPointsExceptions
      write FHighlighting.ExitPointsExceptions;
    property ExitPointsLoops: Boolean read FHighlighting.ExitPointsLoops write FHighlighting.ExitPointsLoops;
    property ExitPointsBadge: Boolean read FHighlighting.ExitPointsBadge write FHighlighting.ExitPointsBadge;
    property Reassigned: Boolean read FHighlighting.Reassigned write FHighlighting.Reassigned;
    property ReassignedTargets: string read FHighlighting.ReassignedTargets write FHighlighting.ReassignedTargets;
    property ReassignedStyle: string read FHighlighting.ReassignedStyle write FHighlighting.ReassignedStyle;
    property ReassignedColor: string read FHighlighting.ReassignedColor write FHighlighting.ReassignedColor;
    property ToggleBlockComment: Boolean read FEditingKeys.ToggleBlockComment write FEditingKeys.ToggleBlockComment;
    property ToggleBlockCommentKey: Integer read FEditingKeys.ToggleBlockCommentKey
      write FEditingKeys.ToggleBlockCommentKey;
    property ToggleBlockCommentStyle: string read FEditingKeys.ToggleBlockCommentStyle
      write FEditingKeys.ToggleBlockCommentStyle;
    property ToggleBlockCommentFallback: string read FEditingKeys.ToggleBlockCommentFallback
      write FEditingKeys.ToggleBlockCommentFallback;
    property ToggleBlockCommentOwnLines: Boolean read FEditingKeys.ToggleBlockCommentOwnLines
      write FEditingKeys.ToggleBlockCommentOwnLines;
    property ToggleBlockCommentWithoutSelection: string read FEditingKeys.ToggleBlockCommentWithoutSelection
      write FEditingKeys.ToggleBlockCommentWithoutSelection;
    property NewLineAround: Boolean read FEditingKeys.NewLineAround write FEditingKeys.NewLineAround;
    property NewLineBelowKey: Integer read FEditingKeys.NewLineBelowKey write FEditingKeys.NewLineBelowKey;
    property NewLineAboveKey: Integer read FEditingKeys.NewLineAboveKey write FEditingKeys.NewLineAboveKey;
    property NewLineAroundStatementAware: Boolean read FEditingKeys.NewLineAroundStatementAware
      write FEditingKeys.NewLineAroundStatementAware;
    property Unwrap: Boolean read FEditingKeys.Unwrap write FEditingKeys.Unwrap;
    property UnwrapKey: Integer read FEditingKeys.UnwrapKey write FEditingKeys.UnwrapKey;
    property ExpressionType: Boolean read FEditorInsight.ExpressionType write FEditorInsight.ExpressionType;
    property ExpressionTypeConversions: Boolean read FEditorInsight.ExpressionTypeConversions
      write FEditorInsight.ExpressionTypeConversions;
    property ExpressionTypeConstValue: Boolean read FEditorInsight.ExpressionTypeConstValue
      write FEditorInsight.ExpressionTypeConstValue;
    /// <summary>Ganzzahlige Werte auch hexadezimal und binär (#2561).</summary>
    property ExpressionTypeRadix: Boolean read FEditorInsight.ExpressionTypeRadix
      write FEditorInsight.ExpressionTypeRadix;
    property ExpressionTypeKey: Integer read FEditingKeys.ExpressionTypeKey write FEditingKeys.ExpressionTypeKey;
    property MethodPlacement: string read FEditorTyping.MethodPlacement write FEditorTyping.MethodPlacement;
    property RegionFolds: string read FEditorTyping.RegionFolds write FEditorTyping.RegionFolds;
    property BlockFolds: Boolean read FEditorTyping.BlockFolds write FEditorTyping.BlockFolds;
    property BlockFoldsMinLines: Integer read FEditorTyping.BlockFoldsMinLines write FEditorTyping.BlockFoldsMinLines;
    property SafeDelete: Boolean read FEditingKeys.SafeDelete write FEditingKeys.SafeDelete;
    property SafeDeleteKey: Integer read FEditingKeys.SafeDeleteKey write FEditingKeys.SafeDeleteKey;
    property NextChangeKey: Integer read FNavigationKeys.NextChangeKey write FNavigationKeys.NextChangeKey;
    property PreviousChangeKey: Integer read FNavigationKeys.PreviousChangeKey write FNavigationKeys.PreviousChangeKey;
    property OverviewRuler: Boolean read FEditorView.OverviewRuler write FEditorView.OverviewRuler;
    property OverviewRulerKinds: string read FEditorView.OverviewRulerKinds write FEditorView.OverviewRulerKinds;
    property JumpToMatch: Boolean read FNavigationKeys.JumpToMatch write FNavigationKeys.JumpToMatch;
    property JumpToMatchKey: Integer read FNavigationKeys.JumpToMatchKey write FNavigationKeys.JumpToMatchKey;
    property JumpToMatchSelectKey: Integer read FNavigationKeys.JumpToMatchSelectKey
      write FNavigationKeys.JumpToMatchSelectKey;
    property MoveLines: Boolean read FEditingKeys.MoveLines write FEditingKeys.MoveLines;
    property MoveLinesUpKey: Integer read FEditingKeys.MoveLinesUpKey write FEditingKeys.MoveLinesUpKey;
    property MoveLinesDownKey: Integer read FEditingKeys.MoveLinesDownKey write FEditingKeys.MoveLinesDownKey;
    property DuplicateLinesUpKey: Integer read FEditingKeys.DuplicateLinesUpKey write FEditingKeys.DuplicateLinesUpKey;
    property DuplicateLinesDownKey: Integer read FEditingKeys.DuplicateLinesDownKey
      write FEditingKeys.DuplicateLinesDownKey;
    property ContinueComments: Boolean read FEditorTyping.ContinueComments write FEditorTyping.ContinueComments;
    property ContinueCommentsLineComments: Boolean read FEditorTyping.ContinueCommentsLineComments
      write FEditorTyping.ContinueCommentsLineComments;
    property ContinueCommentsLists: Boolean read FEditorTyping.ContinueCommentsLists
      write FEditorTyping.ContinueCommentsLists;
    property ContinueCommentsBlockPrefix: string read FEditorTyping.ContinueCommentsBlockPrefix
      write FEditorTyping.ContinueCommentsBlockPrefix;
    property WrapSelection: Boolean read FEditorTyping.WrapSelection write FEditorTyping.WrapSelection;
    property WrapSelectionChars: string read FEditorTyping.WrapSelectionChars write FEditorTyping.WrapSelectionChars;
    property CompleteStatement: Boolean read FEditorTyping.CompleteStatement write FEditorTyping.CompleteStatement;
    property CompleteStatementKey: Integer read FEditingKeys.CompleteStatementKey
      write FEditingKeys.CompleteStatementKey;
    property CompleteStatementBeginEnd: string read FEditorTyping.CompleteStatementBeginEnd
      write FEditorTyping.CompleteStatementBeginEnd;
    property CompleteStatementTryKind: string read FEditorTyping.CompleteStatementTryKind
      write FEditorTyping.CompleteStatementTryKind;
    property CompleteStatementMethodBody: Boolean read FEditorTyping.CompleteStatementMethodBody
      write FEditorTyping.CompleteStatementMethodBody;
    property PasteAsObjectKind: string read FEditorTyping.PasteAsObjectKind write FEditorTyping.PasteAsObjectKind;
    property PasteAsKey: Integer read FEditingKeys.PasteAsKey write FEditingKeys.PasteAsKey;
    property FormatCode: Boolean read FEditorTyping.FormatCode write FEditorTyping.FormatCode;
    property FormatCodeKey: Integer read FEditingKeys.FormatCodeKey write FEditingKeys.FormatCodeKey;
    property ContinuePattern: Boolean read FEditorTyping.ContinuePattern write FEditorTyping.ContinuePattern;
    property ContinuePatternMinLines: Integer read FEditorTyping.ContinuePatternMinLines
      write FEditorTyping.ContinuePatternMinLines;
    property MultiCursor: Boolean read FEditorTyping.MultiCursor write FEditorTyping.MultiCursor;
    property LinkedEditing: Boolean read FEditorTyping.LinkedEditing write FEditorTyping.LinkedEditing;
    property SmartPaste: string read FEditorTyping.SmartPaste write FEditorTyping.SmartPaste;
    property MultiCursorModifier: string read FEditorTyping.MultiCursorModifier write FEditorTyping.MultiCursorModifier;
    /// <summary>Rahmen der Mehrfachmarken (#2290).</summary>
    property MultiCursorBox: Boolean read FEditorTyping.MultiCursorBox write FEditorTyping.MultiCursorBox;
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
    property MultiCursorNextKey: Integer read FEditingKeys.MultiCursorNextKey write FEditingKeys.MultiCursorNextKey;
    property MultiCursorSkipKey: Integer read FEditingKeys.MultiCursorSkipKey write FEditingKeys.MultiCursorSkipKey;
    property MultiCursorLineEndsKey: Integer read FEditingKeys.MultiCursorLineEndsKey
      write FEditingKeys.MultiCursorLineEndsKey;
    property MultiCursorAboveKey: Integer read FEditingKeys.MultiCursorAboveKey write FEditingKeys.MultiCursorAboveKey;
    property MultiCursorBelowKey: Integer read FEditingKeys.MultiCursorBelowKey write FEditingKeys.MultiCursorBelowKey;
    property MultiCursorBoxUpKey: Integer read FEditingKeys.MultiCursorBoxUpKey write FEditingKeys.MultiCursorBoxUpKey;
    property MultiCursorBoxDownKey: Integer read FEditingKeys.MultiCursorBoxDownKey
      write FEditingKeys.MultiCursorBoxDownKey;
    property MultiCursorBoxLeftKey: Integer read FEditingKeys.MultiCursorBoxLeftKey
      write FEditingKeys.MultiCursorBoxLeftKey;
    property MultiCursorBoxRightKey: Integer read FEditingKeys.MultiCursorBoxRightKey
      write FEditingKeys.MultiCursorBoxRightKey;
    property MultiCursorSequenceKey: Integer read FEditingKeys.MultiCursorSequenceKey
      write FEditingKeys.MultiCursorSequenceKey;
    /// <summary>Frei zugewiesene Tasten der Palettenbefehle (#2938, keys.commands; TAtlasCommandKeys).</summary>
    property CommandKeys: string read FEditingKeys.CommandKeys write FEditingKeys.CommandKeys;
    property DebugEnabled: Boolean read FDebug.DebugEnabled write FDebug.DebugEnabled;
    property IssuesEnabled: Boolean read FIssues.IssuesEnabled write FIssues.IssuesEnabled;
    property AnalysisEnabled: Boolean read FGeneralServer.AnalysisEnabled write FGeneralServer.AnalysisEnabled;
    property TestsEnabled: Boolean read FBuild.TestsEnabled write FBuild.TestsEnabled;
    property BuildToolsEnabled: Boolean read FBuild.BuildToolsEnabled write FBuild.BuildToolsEnabled;
    property BuildPipelineEnabled: Boolean read FBuild.BuildPipelineEnabled write FBuild.BuildPipelineEnabled;
    property BookmarksEnabled: Boolean read FBookmarks.BookmarksEnabled write FBookmarks.BookmarksEnabled;
    property DesignerEnabled: Boolean read FEditorInsight.DesignerEnabled write FEditorInsight.DesignerEnabled;
    property RuleChecksEnabled: Boolean read FRules.RuleChecksEnabled write FRules.RuleChecksEnabled;
    property SearchEnabled: Boolean read FEditorNavigation.SearchEnabled write FEditorNavigation.SearchEnabled;
    property WelcomePage: Boolean read FWelcome.WelcomePage write FWelcome.WelcomePage;
    property WelcomePageIdePage: Boolean read FWelcome.WelcomePageIdePage write FWelcome.WelcomePageIdePage;
    property WelcomePageLayout: string read FWelcome.WelcomePageLayout write FWelcome.WelcomePageLayout;
    property WelcomePageOpenOnStart: Boolean read FWelcome.WelcomePageOpenOnStart write FWelcome.WelcomePageOpenOnStart;
    property WelcomePageOpenWhenNoProject: Boolean read FWelcome.WelcomePageOpenWhenNoProject
      write FWelcome.WelcomePageOpenWhenNoProject;
    property WelcomePageHeader: Boolean read FWelcome.WelcomePageHeader write FWelcome.WelcomePageHeader;
    property WelcomePageGreeting: Boolean read FWelcome.WelcomePageGreeting write FWelcome.WelcomePageGreeting;
    property WelcomePageSearch: Boolean read FWelcomeTiles.WelcomePageSearch write FWelcomeTiles.WelcomePageSearch;
    property WelcomePageSearchSymbols: Boolean read FWelcomeTiles.WelcomePageSearchSymbols
      write FWelcomeTiles.WelcomePageSearchSymbols;
    property WelcomePageSearchKey: Integer read FNavigationKeys.WelcomePageSearchKey
      write FNavigationKeys.WelcomePageSearchKey;
    property WelcomePageWhatsNew: string read FWelcome.WelcomePageWhatsNew write FWelcome.WelcomePageWhatsNew;
    property WhatsNewSeen: string read FWelcome.WhatsNewSeen write FWelcome.WhatsNewSeen;
    property WelcomePageProjectStatus: Boolean read FWelcomeTiles.WelcomePageProjectStatus
      write FWelcomeTiles.WelcomePageProjectStatus;
    property WelcomePageMaxProjects: Integer read FWelcomeTiles.WelcomePageMaxProjects
      write FWelcomeTiles.WelcomePageMaxProjects;
    property WelcomePageRefreshVcs: Boolean read FWelcomeTiles.WelcomePageRefreshVcs
      write FWelcomeTiles.WelcomePageRefreshVcs;
    property WelcomePageUnsaved: Boolean read FWelcomeTiles.WelcomePageUnsaved write FWelcomeTiles.WelcomePageUnsaved;
    property WelcomePageUnsavedMinAgeHours: Integer read FWelcomeTiles.WelcomePageUnsavedMinAgeHours
      write FWelcomeTiles.WelcomePageUnsavedMinAgeHours;
    property WelcomePageUnsavedWarnHours: Integer read FWelcomeTiles.WelcomePageUnsavedWarnHours
      write FWelcomeTiles.WelcomePageUnsavedWarnHours;
    property WelcomePageUnsavedAlertHours: Integer read FWelcomeTiles.WelcomePageUnsavedAlertHours
      write FWelcomeTiles.WelcomePageUnsavedAlertHours;
    property WelcomePageUnsavedHideWhenClean: Boolean read FWelcomeTiles.WelcomePageUnsavedHideWhenClean
      write FWelcomeTiles.WelcomePageUnsavedHideWhenClean;
    property WelcomePageStatusTile: Boolean read FWelcomeTiles.WelcomePageStatusTile
      write FWelcomeTiles.WelcomePageStatusTile;
    property WelcomePageStatusTileOnlyProblems: Boolean read FWelcomeTiles.WelcomePageStatusTileOnlyProblems
      write FWelcomeTiles.WelcomePageStatusTileOnlyProblems;
    property WelcomePageDiscover: Boolean read FWelcomeTiles.WelcomePageDiscover
      write FWelcomeTiles.WelcomePageDiscover;
    property TipsUsageTracking: Boolean read FWelcome.TipsUsageTracking write FWelcome.TipsUsageTracking;
    property WelcomePageHelp: Boolean read FWelcomeTiles.WelcomePageHelp write FWelcomeTiles.WelcomePageHelp;
    property WelcomePageHelpReportUrl: string read FWelcomeTiles.WelcomePageHelpReportUrl
      write FWelcomeTiles.WelcomePageHelpReportUrl;
    property WelcomePageHelpReportFolder: string read FWelcomeTiles.WelcomePageHelpReportFolder
      write FWelcomeTiles.WelcomePageHelpReportFolder;
    property WelcomePageProjectSetup: Boolean read FWelcomeTiles.WelcomePageProjectSetup
      write FWelcomeTiles.WelcomePageProjectSetup;
    property WelcomePageNewFromTemplate: Boolean read FWelcomeTiles.WelcomePageNewFromTemplate
      write FWelcomeTiles.WelcomePageNewFromTemplate;
    property WelcomePageContinue: Boolean read FWelcomeTiles.WelcomePageContinue
      write FWelcomeTiles.WelcomePageContinue;
    property WelcomePageContinueCount: Integer read FWelcomeTiles.WelcomePageContinueCount
      write FWelcomeTiles.WelcomePageContinueCount;
    property WelcomePageContinueIncoming: Boolean read FWelcomeTiles.WelcomePageContinueIncoming
      write FWelcomeTiles.WelcomePageContinueIncoming;
    property WelcomePageContinueFetch: Boolean read FWelcomeTiles.WelcomePageContinueFetch
      write FWelcomeTiles.WelcomePageContinueFetch;
    property WelcomePageContinueIssues: Boolean read FWelcomeTiles.WelcomePageContinueIssues
      write FWelcomeTiles.WelcomePageContinueIssues;
    property WelcomePageContinueIssuesCount: Integer read FWelcomeTiles.WelcomePageContinueIssuesCount
      write FWelcomeTiles.WelcomePageContinueIssuesCount;
    property WelcomePageSaved: Boolean read FWelcomeTiles.WelcomePageSaved write FWelcomeTiles.WelcomePageSaved;
    property WelcomePageTrends: Boolean read FWelcomeTiles.WelcomePageTrends write FWelcomeTiles.WelcomePageTrends;
    property WelcomePageTrendsPoints: Integer read FWelcomeTiles.WelcomePageTrendsPoints
      write FWelcomeTiles.WelcomePageTrendsPoints;
    property WelcomePageTrendsSeries: string read FWelcomeTiles.WelcomePageTrendsSeries
      write FWelcomeTiles.WelcomePageTrendsSeries;
    property WelcomePageTests: Boolean read FWelcomeTiles.WelcomePageTests write FWelcomeTiles.WelcomePageTests;
    property WelcomePageTestsMaxFailures: Integer read FWelcomeTiles.WelcomePageTestsMaxFailures
      write FWelcomeTiles.WelcomePageTestsMaxFailures;
    property WelcomePageTestsCi: Boolean read FWelcomeTiles.WelcomePageTestsCi write FWelcomeTiles.WelcomePageTestsCi;
    property WelcomePageTestsCiProvider: string read FWelcomeTiles.WelcomePageTestsCiProvider
      write FWelcomeTiles.WelcomePageTestsCiProvider;
    property WelcomePageTestsCiIntervalMinutes: Integer read FWelcomeTiles.WelcomePageTestsCiIntervalMinutes
      write FWelcomeTiles.WelcomePageTestsCiIntervalMinutes;
    property WelcomePageTestsCiNotify: Boolean read FWelcomeTiles.WelcomePageTestsCiNotify
      write FWelcomeTiles.WelcomePageTestsCiNotify;
    property WelcomePageQuickActions: Boolean read FWelcomeTiles.WelcomePageQuickActions
      write FWelcomeTiles.WelcomePageQuickActions;
    property WelcomePageQuickActionsItems: string read FWelcomeTiles.WelcomePageQuickActionsItems
      write FWelcomeTiles.WelcomePageQuickActionsItems;
    property WelcomePageQuickActionsConsole: string read FWelcomeTiles.WelcomePageQuickActionsConsole
      write FWelcomeTiles.WelcomePageQuickActionsConsole;
    property WelcomePageQuickActionsBuildKey: Integer read FNavigationKeys.WelcomePageQuickActionsBuildKey
      write FNavigationKeys.WelcomePageQuickActionsBuildKey;
    property WelcomePageQuickActionsTestKey: Integer read FNavigationKeys.WelcomePageQuickActionsTestKey
      write FNavigationKeys.WelcomePageQuickActionsTestKey;
    property CiLogin: Boolean read FWelcomeTiles.CiLogin write FWelcomeTiles.CiLogin;
    property WelcomePageIssues: Boolean read FWelcomeTiles.WelcomePageIssues write FWelcomeTiles.WelcomePageIssues;
    property WelcomePageSprint: Boolean read FWelcomeTiles.WelcomePageSprint write FWelcomeTiles.WelcomePageSprint;
    property IssuesTracker: string read FIssues.IssuesTracker write FIssues.IssuesTracker;
    property IssuesStart: string read FIssues.IssuesStart write FIssues.IssuesStart;
    property IssuesBranchPattern: string read FIssues.IssuesBranchPattern write FIssues.IssuesBranchPattern;
    property IssuesBranchBase: string read FIssues.IssuesBranchBase write FIssues.IssuesBranchBase;
    property IssuesCommitPattern: string read FIssues.IssuesCommitPattern write FIssues.IssuesCommitPattern;
    property TrackerLogin: Boolean read FIssues.TrackerLogin write FIssues.TrackerLogin;
    property IssuesConnections: string read FIssues.IssuesConnections write FIssues.IssuesConnections;
    property IssuesPreview: Boolean read FIssueWork.IssuesPreview write FIssueWork.IssuesPreview;
    property IssuesPreviewComments: Boolean read FIssueWork.IssuesPreviewComments
      write FIssueWork.IssuesPreviewComments;
    property IssuesCodeLinks: Boolean read FIssueWork.IssuesCodeLinks write FIssueWork.IssuesCodeLinks;
    property IssuesBlameLinks: Boolean read FIssueWork.IssuesBlameLinks write FIssueWork.IssuesBlameLinks;
    property IssuesBlameMaxRevisions: Integer read FIssueWork.IssuesBlameMaxRevisions
      write FIssueWork.IssuesBlameMaxRevisions;
    property IssuesProjects: string read FIssues.IssuesProjects write FIssues.IssuesProjects;
    property IssuesQueries: string read FIssues.IssuesQueries write FIssues.IssuesQueries;
    property IssuesQueryPicker: Boolean read FIssues.IssuesQueryPicker write FIssues.IssuesQueryPicker;
    property IssuesProjectPicker: Boolean read FIssues.IssuesProjectPicker write FIssues.IssuesProjectPicker;
    property IssuesWelcomeProject: string read FIssues.IssuesWelcomeProject write FIssues.IssuesWelcomeProject;
    property IssuesAllProjects: Boolean read FIssues.IssuesAllProjects write FIssues.IssuesAllProjects;
    property IssuesAllProjectsPerGroup: Integer read FIssues.IssuesAllProjectsPerGroup
      write FIssues.IssuesAllProjectsPerGroup;
    property IssuesSuggestPaths: Boolean read FIssues.IssuesSuggestPaths write FIssues.IssuesSuggestPaths;
    property IssuesCreate: Boolean read FIssueWork.IssuesCreate write FIssueWork.IssuesCreate;
    property IssuesCreateIncludeCode: Boolean read FIssueWork.IssuesCreateIncludeCode
      write FIssueWork.IssuesCreateIncludeCode;
    property IssuesCreateTemplates: Boolean read FIssueWork.IssuesCreateTemplates
      write FIssueWork.IssuesCreateTemplates;
    property VcsProvider: string read FVcs.VcsProvider write FVcs.VcsProvider;
    property VcsGitPath: string read FVcs.VcsGitPath write FVcs.VcsGitPath;
    property VcsSvnPath: string read FVcs.VcsSvnPath write FVcs.VcsSvnPath;
    property VcsTimeoutSeconds: Integer read FVcs.VcsTimeoutSeconds write FVcs.VcsTimeoutSeconds;
    property VcsProjects: string read FVcs.VcsProjects write FVcs.VcsProjects;
    property VcsBranchSvnLocation: string read FVcs.VcsBranchSvnLocation write FVcs.VcsBranchSvnLocation;
    property VcsBranchSvnSource: string read FVcs.VcsBranchSvnSource write FVcs.VcsBranchSvnSource;
    property VcsBranchSvnAfter: string read FVcs.VcsBranchSvnAfter write FVcs.VcsBranchSvnAfter;
    property VcsBranchSvnCheckoutFolder: string read FVcs.VcsBranchSvnCheckoutFolder
      write FVcs.VcsBranchSvnCheckoutFolder;
    property VcsBranchSvnMessage: string read FVcs.VcsBranchSvnMessage write FVcs.VcsBranchSvnMessage;
    property VcsExternalsOnBranch: string read FVcs.VcsExternalsOnBranch write FVcs.VcsExternalsOnBranch;
    property VcsExternalsSuggestBranch: string read FVcs.VcsExternalsSuggestBranch write FVcs.VcsExternalsSuggestBranch;
    property VcsExternalsRules: string read FVcs.VcsExternalsRules write FVcs.VcsExternalsRules;
    property VcsExternalsShow: Boolean read FVcs.VcsExternalsShow write FVcs.VcsExternalsShow;
    property VcsExternalsUpdate: string read FVcs.VcsExternalsUpdate write FVcs.VcsExternalsUpdate;
    property VcsEnabled: Boolean read FVcs.VcsEnabled write FVcs.VcsEnabled;
    property VcsBranchConfirm: Boolean read FVcs.VcsBranchConfirm write FVcs.VcsBranchConfirm;
    property VcsBranchGitBase: string read FVcs.VcsBranchGitBase write FVcs.VcsBranchGitBase;
    property VcsBranchGitPush: string read FVcs.VcsBranchGitPush write FVcs.VcsBranchGitPush;
    property VcsBranchGitUncommitted: string read FVcs.VcsBranchGitUncommitted write FVcs.VcsBranchGitUncommitted;
    property VcsBranchGitWorktree: Boolean read FVcs.VcsBranchGitWorktree write FVcs.VcsBranchGitWorktree;
    property VcsBranchGitWorktreeFolder: string read FVcs.VcsBranchGitWorktreeFolder
      write FVcs.VcsBranchGitWorktreeFolder;
    property IssuesSyncState: Boolean read FIssues.IssuesSyncState write FIssues.IssuesSyncState;
    property IssuesStateField: string read FIssues.IssuesStateField write FIssues.IssuesStateField;
    property IssuesAssigneeField: string read FIssues.IssuesAssigneeField write FIssues.IssuesAssigneeField;
    property IssuesStartState: string read FIssues.IssuesStartState write FIssues.IssuesStartState;
    property IssuesAssignOnStart: Boolean read FIssues.IssuesAssignOnStart write FIssues.IssuesAssignOnStart;
    property IssuesStartComment: string read FIssues.IssuesStartComment write FIssues.IssuesStartComment;
    property IssuesEndStates: string read FIssues.IssuesEndStates write FIssues.IssuesEndStates;
    property IssuesReviewStates: string read FIssues.IssuesReviewStates write FIssues.IssuesReviewStates;
    property IssuesEndComment: string read FIssues.IssuesEndComment write FIssues.IssuesEndComment;
    property IssuesReviewComment: string read FIssues.IssuesReviewComment write FIssues.IssuesReviewComment;
    property IssuesEndFields: string read FIssues.IssuesEndFields write FIssues.IssuesEndFields;
    property IssuesEndTime: Boolean read FIssues.IssuesEndTime write FIssues.IssuesEndTime;
    property IssuesGitHubStateTarget: string read FIssues.IssuesGitHubStateTarget
      write FIssues.IssuesGitHubStateTarget;
    property IssuesGitHubProject: string read FIssues.IssuesGitHubProject write FIssues.IssuesGitHubProject;
    property IssuesGitHubAddToProject: Boolean read FIssues.IssuesGitHubAddToProject
      write FIssues.IssuesGitHubAddToProject;
    property IssuesGitHubLinkBranch: Boolean read FIssues.IssuesGitHubLinkBranch
      write FIssues.IssuesGitHubLinkBranch;
    property IssuesGitHubTemplateFields: string read FIssues.IssuesGitHubTemplateFields
      write FIssues.IssuesGitHubTemplateFields;
    property IssuesGitHubCreatePr: Boolean read FIssues.IssuesGitHubCreatePr write FIssues.IssuesGitHubCreatePr;
    property IssuesGitHubPrBase: string read FIssues.IssuesGitHubPrBase write FIssues.IssuesGitHubPrBase;
    property IssuesGitHubPrBody: string read FIssues.IssuesGitHubPrBody write FIssues.IssuesGitHubPrBody;
    property IssuesGitHubPrDraft: Boolean read FIssues.IssuesGitHubPrDraft write FIssues.IssuesGitHubPrDraft;
    property IssuesTimeTracking: Boolean read FIssueWork.IssuesTimeTracking write FIssueWork.IssuesTimeTracking;
    property IssuesIdleMinutes: Integer read FIssueWork.IssuesIdleMinutes write FIssueWork.IssuesIdleMinutes;
    property IssuesTimeRounding: Integer read FIssueWork.IssuesTimeRounding write FIssueWork.IssuesTimeRounding;
    property IssuesPreviewChecklists: Boolean read FIssueWork.IssuesPreviewChecklists
      write FIssueWork.IssuesPreviewChecklists;
    property IssuesChecklistStatus: Boolean read FIssueWork.IssuesChecklistStatus
      write FIssueWork.IssuesChecklistStatus;
    property IssuesShareWithAssistants: Boolean read FIssueWork.IssuesShareWithAssistants
      write FIssueWork.IssuesShareWithAssistants;
    property IssuesDebugKnownErrors: Boolean read FIssueWork.IssuesDebugKnownErrors
      write FIssueWork.IssuesDebugKnownErrors;
    property IssuesStatusState: Boolean read FIssueWork.IssuesStatusState write FIssueWork.IssuesStatusState;
    property IssuesSprintOnStart: string read FIssueWork.IssuesSprintOnStart write FIssueWork.IssuesSprintOnStart;
    property IssuesPreviewLinks: Boolean read FIssueWork.IssuesPreviewLinks write FIssueWork.IssuesPreviewLinks;
    property IssuesWarnBlocked: Boolean read FIssueWork.IssuesWarnBlocked write FIssueWork.IssuesWarnBlocked;
    property IssuesBoard: Boolean read FIssueWork.IssuesBoard write FIssueWork.IssuesBoard;
    property IssuesBoardConfirmMove: Boolean read FIssueWork.IssuesBoardConfirmMove
      write FIssueWork.IssuesBoardConfirmMove;
    property IssuesBoardOnlyMine: Boolean read FIssueWork.IssuesBoardOnlyMine write FIssueWork.IssuesBoardOnlyMine;
    property IssuesIdeColors: Boolean read FIssueWork.IssuesIdeColors write FIssueWork.IssuesIdeColors;
    property IssuesFlowMap: Boolean read FIssueWork.IssuesFlowMap write FIssueWork.IssuesFlowMap;
    property IssuesFlowMapDays: Integer read FIssueWork.IssuesFlowMapDays write FIssueWork.IssuesFlowMapDays;
    property IssuesFlowMapStuckDays: Integer read FIssueWork.IssuesFlowMapStuckDays
      write FIssueWork.IssuesFlowMapStuckDays;
    property IssuesSprintBurndown: Boolean read FIssueWork.IssuesSprintBurndown write FIssueWork.IssuesSprintBurndown;
    property IssuesSprintCompare: Boolean read FIssueWork.IssuesSprintCompare write FIssueWork.IssuesSprintCompare;
    property IssuesPaletteSearch: Boolean read FIssueWork.IssuesPaletteSearch write FIssueWork.IssuesPaletteSearch;
    property IssuesCommentEditor: Boolean read FIssueWork.IssuesCommentEditor write FIssueWork.IssuesCommentEditor;
    property IssuesCommentSnippets: string read FIssueWork.IssuesCommentSnippets write FIssueWork.IssuesCommentSnippets;
    property IssuesPreviewDevelopment: Boolean read FIssueWork.IssuesPreviewDevelopment
      write FIssueWork.IssuesPreviewDevelopment;
    property IssuesAiSummary: Boolean read FIssueWork.IssuesAiSummary write FIssueWork.IssuesAiSummary;
    property IssuesAiSummaryMinComments: Integer read FIssueWork.IssuesAiSummaryMinComments
      write FIssueWork.IssuesAiSummaryMinComments;
    property IssuesNotify: Boolean read FIssueWork.IssuesNotify write FIssueWork.IssuesNotify;
    property IssuesNotifyIntervalMinutes: Integer read FIssueWork.IssuesNotifyIntervalMinutes
      write FIssueWork.IssuesNotifyIntervalMinutes;
    property IssuesNotifyScope: string read FIssueWork.IssuesNotifyScope write FIssueWork.IssuesNotifyScope;
    property IssuesReopened: Boolean read FIssueWork.IssuesReopened write FIssueWork.IssuesReopened;
    property IssuesReviewBuild: Boolean read FIssueWork.IssuesReviewBuild write FIssueWork.IssuesReviewBuild;
    property IssuesAttach: Boolean read FIssueWork.IssuesAttach write FIssueWork.IssuesAttach;
    property IssuesAttachLogFiles: string read FIssueWork.IssuesAttachLogFiles write FIssueWork.IssuesAttachLogFiles;
    property IssuesAttachMaxImageWidth: Integer read FIssueWork.IssuesAttachMaxImageWidth
      write FIssueWork.IssuesAttachMaxImageWidth;
    property IssuesAttachRaiseProgram: Boolean read FIssueWork.IssuesAttachRaiseProgram
      write FIssueWork.IssuesAttachRaiseProgram;
    property WelcomePageCustomLayout: Boolean read FWelcome.WelcomePageCustomLayout
      write FWelcome.WelcomePageCustomLayout;
    property WelcomePageColumns: Integer read FWelcome.WelcomePageColumns write FWelcome.WelcomePageColumns;
    property WelcomePageLayouts: string read FWelcome.WelcomePageLayouts write FWelcome.WelcomePageLayouts;
    property WelcomePageActiveLayout: string read FWelcome.WelcomePageActiveLayout
      write FWelcome.WelcomePageActiveLayout;
    property Notifications: Boolean read FGeneral.Notifications write FGeneral.Notifications;
    property NotificationsSources: string read FGeneral.NotificationsSources write FGeneral.NotificationsSources;
    property NotificationsMaxEntries: Integer read FGeneral.NotificationsMaxEntries
      write FGeneral.NotificationsMaxEntries;
    property NotificationsKey: Integer read FNavigationKeys.NotificationsKey write FNavigationKeys.NotificationsKey;
    property SettingsExportImport: Boolean read FGeneral.SettingsExportImport write FGeneral.SettingsExportImport;
    property SettingsMarkModified: Boolean read FGeneral.SettingsMarkModified write FGeneral.SettingsMarkModified;
    property SettingsSearch: Boolean read FGeneral.SettingsSearch write FGeneral.SettingsSearch;
    property PaletteSettingsPrefix: Boolean read FGeneral.PaletteSettingsPrefix write FGeneral.PaletteSettingsPrefix;
    property HelpEnabled: Boolean read FGeneral.HelpEnabled write FGeneral.HelpEnabled;
    property HelpSource: string read FGeneral.HelpSource write FGeneral.HelpSource;
    property HelpDocBrowser: Boolean read FGeneral.HelpDocBrowser write FGeneral.HelpDocBrowser;
    property HelpDocBrowserLinkWithEditor: Boolean read FGeneral.HelpDocBrowserLinkWithEditor
      write FGeneral.HelpDocBrowserLinkWithEditor;
    property HelpDocBrowserVisibility: string read FGeneral.HelpDocBrowserVisibility
      write FGeneral.HelpDocBrowserVisibility;
    property DocBrowserWindowPlaced: Boolean read FGeneral.DocBrowserWindowPlaced
      write FGeneral.DocBrowserWindowPlaced;
    property DocBrowserByFolder: Boolean read FGeneral.DocBrowserByFolder write FGeneral.DocBrowserByFolder;
    property DiagnosticsEditionCheck: Boolean read FGeneral.DiagnosticsEditionCheck
      write FGeneral.DiagnosticsEditionCheck;
    property EditionNoticeShown: Boolean read FGeneral.EditionNoticeShown write FGeneral.EditionNoticeShown;
    property SettingsBackupBeforeImport: Boolean read FGeneral.SettingsBackupBeforeImport
      write FGeneral.SettingsBackupBeforeImport;
    property SettingsExportSecrets: string read FGeneral.SettingsExportSecrets write FGeneral.SettingsExportSecrets;
    property AssistantsInlineSuggestions: Boolean read FAssistants.AssistantsInlineSuggestions
      write FAssistants.AssistantsInlineSuggestions;
    property AssistantsProvider: string read FAssistants.AssistantsProvider write FAssistants.AssistantsProvider;
    property AssistantsModel: string read FAssistants.AssistantsModel write FAssistants.AssistantsModel;
    property AssistantsContextLines: Integer read FAssistants.AssistantsContextLines
      write FAssistants.AssistantsContextLines;
    property AssistantsExclude: string read FAssistants.AssistantsExclude write FAssistants.AssistantsExclude;
    property AssistantsDailyLimit: Integer read FAssistants.AssistantsDailyLimit write FAssistants.AssistantsDailyLimit;
    property AssistantsOpenAiUrl: string read FAssistants.AssistantsOpenAiUrl write FAssistants.AssistantsOpenAiUrl;
    property AssistantsOpenAiModel: string read FAssistants.AssistantsOpenAiModel
      write FAssistants.AssistantsOpenAiModel;
    property AssistantsOpenAiTimeoutMs: Integer read FAssistants.AssistantsOpenAiTimeoutMs
      write FAssistants.AssistantsOpenAiTimeoutMs;
    property AssistantsTextSource: string read FAssistants.AssistantsTextSource write FAssistants.AssistantsTextSource;
    property AssistantsIdeProvider: Boolean read FAssistants.AssistantsIdeProvider
      write FAssistants.AssistantsIdeProvider;
    property AssistantsIdeProviderName: string read FAssistants.AssistantsIdeProviderName
      write FAssistants.AssistantsIdeProviderName;
    property AssistantsRegisterInIde: Boolean read FAssistants.AssistantsRegisterInIde
      write FAssistants.AssistantsRegisterInIde;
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
