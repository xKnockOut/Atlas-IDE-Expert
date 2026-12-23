/// <summary>Vertrag des Features Diagnostics: Funktionen, denen die Absturzsicherheit Fehler anrechnet.</summary>
/// <remarks>
/// Contract des Plugin-Features Diagnostics: die Funktionen, denen die Absturzsicherheit (#493) Fehler anrechnet.
/// Verträge zwischen Modulen (Atlas.IDE.Base.Foundation.EditorKeys) nennen damit die Funktion einer Taste; die
/// Root-Unit Atlas.Plugin.Diagnostics.Guard führt die Typen als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Diagnostics.Contract;

interface

type
{$SCOPEDENUMS ON}
  TAtlasFeature = (Completion, Signature, Hover, Pairs, Problems, Reloader, Palette, CheckOnSave, Watchdog, Server,
    Settings, Menu, Files, InlayHints, Results, EditorCommands, Forms, Build, Status, WelcomePage, ShortcutTips,
    Notes, Bookmarks, Notifications, Breadcrumbs, Outline, StickyScroll, Minimap, LineChanges, GutterColumn,
    RecursionMarkers, OverviewRuler, SelectionMatches, MultiCursor, LinkedEditing, CodeLens, NavHistory, Peek,
    SmartPaste, WrapSelection, Unwrap, Hide, Search, UnitSearch, Generate, ContinueLines, SlashCommands,
    GoToDefinition, EditorToolbar, QuickBookmarks, StatusBar, Architecture, UnitRelations, SymbolPath, Tasks, Debugger,
    ExitPoints, Reassigned, ExpressionType, MethodPlacement, IssueLinks,
    BlameIssues, Query, Hotspots, DesignerBar, Tracker, WelcomeUpdates, RegionFolds, SmartIndent,
    LearnedSuggestions, MouseWheel, TextUndo, ActivityBar, DocBrowser, CodeTemplates, UnitProfile, UnitSplit,
    GeneratedFiles, Branches, CommitMessage, CommitSplit, Conflicts, IssueMentions, UnitCompare, FormStructure,
    EventMap, IssueCounts, ChangesCheck, LocalHistory);
{$SCOPEDENUMS OFF}

  TAtlasFeatures = set of TAtlasFeature;

implementation

end.
