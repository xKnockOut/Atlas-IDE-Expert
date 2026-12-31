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
/// Framework (#2929), damit Module die Werte ohne Fachcode von Base lesen; Laden und Speichern über
/// IAtlasSettingsStore bietet Atlas.Plugin.Settings.StoreIo.
/// </remarks>
unit Atlas.Plugin.Settings.Values;

interface

uses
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
  Atlas.Plugin.Settings.Values.Welcome,
  Atlas.Plugin.Settings.ModuleValues;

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
    FIssueWork: TAtlasPluginIssueWorkSettings;
    FVcs: TAtlasPluginVcsSettings;
    FModuleValues: TAtlasModuleValues;
    /// <summary>Vorgaben der eigenen Bereiche, ohne die Werte der Module.</summary>
    class function BuiltInDefaults: TAtlasPluginSettings; static;
    /// <summary>Werte der eigenen Bereiche über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeBuiltIn(const AIo: TAtlasSettingsExchange);
    /// <summary>Alle Bereiche und die Werte der Module lesen oder schreiben, je nach Richtung von AIo.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  public const
    cMinVisibleRows = Atlas.Plugin.Settings.Values.Completion.cMinVisibleRows;
    cMaxVisibleRows = Atlas.Plugin.Settings.Values.Completion.cMaxVisibleRows;
    cMinProviderTimeLimit = Atlas.Plugin.Settings.Values.General.cMinProviderTimeLimit;
    cMaxXmlDocLines = Atlas.Plugin.Settings.Values.Editor.cMaxXmlDocLines;
    cMinPeekLines = Atlas.Plugin.Settings.Values.Editor.cMinPeekLines;
    cMaxPeekLines = Atlas.Plugin.Settings.Values.Editor.cMaxPeekLines;
    cMinImpactDepth = Atlas.Plugin.Settings.Values.Editor.cMinImpactDepth;
    cMaxImpactDepth = Atlas.Plugin.Settings.Values.Editor.cMaxImpactDepth;
    cMinTestsAffectedDepth = Atlas.Plugin.Settings.Values.Build.cMinTestsAffectedDepth;
    cMaxTestsAffectedDepth = Atlas.Plugin.Settings.Values.Build.cMaxTestsAffectedDepth;
    cMinDataFlowDepth = Atlas.Plugin.Settings.Values.Editor.cMinDataFlowDepth;
    cMaxDataFlowDepth = Atlas.Plugin.Settings.Values.Editor.cMaxDataFlowDepth;
    cMinSelectionMatchLength = Atlas.Plugin.Settings.Values.Highlighting.cMinSelectionMatchLength;
    cMaxSelectionMatchLength = Atlas.Plugin.Settings.Values.Highlighting.cMaxSelectionMatchLength;
    cMinSelectionMatches = Atlas.Plugin.Settings.Values.Highlighting.cMinSelectionMatches;
    cMaxSelectionMatches = Atlas.Plugin.Settings.Values.Highlighting.cMaxSelectionMatches;
    cMinCounterpartWidth = Atlas.Plugin.Settings.Values.Editor.cMinCounterpartWidth;
    cMaxCounterpartWidth = Atlas.Plugin.Settings.Values.Editor.cMaxCounterpartWidth;
    cMinBlockEndLines = Atlas.Plugin.Settings.Values.Editor.cMinBlockEndLines;
    cMaxBlockEndLines = Atlas.Plugin.Settings.Values.Editor.cMaxBlockEndLines;
    cMaxQuickChordWait = Atlas.Plugin.Settings.Values.Bookmarks.cMaxQuickChordWait;
    cMinRecursionDepth = Atlas.Plugin.Settings.Values.Editor.cMinRecursionDepth;
    cMaxRecursionDepth = Atlas.Plugin.Settings.Values.Editor.cMaxRecursionDepth;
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
    cMinTrendPoints = Atlas.Plugin.Settings.Values.Welcome.cMinTrendPoints;
    cMaxTrendPoints = Atlas.Plugin.Settings.Values.Welcome.cMaxTrendPoints;
    cMinNotificationEntries = Atlas.Plugin.Settings.Values.General.cMinNotificationEntries;
    cMaxNotificationEntries = Atlas.Plugin.Settings.Values.General.cMaxNotificationEntries;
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
    /// <summary>Werte der Einstellungen, die Modulen gehören; Felder dafür gibt es nur in der Unit des Moduls.
    /// </summary>
    property ModuleValues: TAtlasModuleValues read FModuleValues write FModuleValues;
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
    /// <summary>Nach "%" im Formatstring Platzhalter vorschlagen (completion.formatSpecifiers, #2579).</summary>
    property FormatSpecifiers: Boolean read FCompletion.FormatSpecifiers write FCompletion.FormatSpecifiers;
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
    /// <summary>Favoriten anheften (#458): Strg+D bzw. Stern in der Liste, angeheftete Einträge stehen oben;
    /// gespeichert in %APPDATA%\Atlas\favorites.json.</summary>
    property Favorites: Boolean read FCompletion.Favorites write FCompletion.Favorites;
    /// <summary>Geerbte Member nachrangig und gruppiert (#419).</summary>
    property GroupInherited: Boolean read FCompletion.GroupInherited write FCompletion.GroupInherited;
    /// <summary>Tipp-Pause bis zum Vorschlag in ms (suggestions.delayMs).</summary>
    property SuggestionsDelayMs: Integer read FCompletion.SuggestionsDelayMs write FCompletion.SuggestionsDelayMs;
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
    /// <summary>Ersetzen-Zeile der Suchleiste und Strg+H (#893, search.replace); aus = keine Ersetzen-Zeile, Strg+H
    /// gehört der IDE. Vorgabe an.</summary>
    property SearchReplace: Boolean read FEditorNavigation.SearchReplace write FEditorNavigation.SearchReplace;
    /// <summary>Höchstzahl festgehaltener Trefferlisten der Atlas-Suche (#2292, search.keptResults; 0 = Festhalten
    /// aus, Vorgabe 5); die älteste fällt weg.</summary>
    property SearchKeptResults: Integer read FEditorNavigation.SearchKeptResults
      write FEditorNavigation.SearchKeptResults;
    /// <summary>„Alle markieren“ in der Suchleiste (#2284, search.selectAll): jeder Treffer wird eine Mehrfachmarke.
    /// Vorgabe an.</summary>
    property SearchSelectAll: Boolean read FEditorNavigation.SearchSelectAll
      write FEditorNavigation.SearchSelectAll;
    /// <summary>Suchleiste mit Ersetzen-Zeile (#893, TShortCut, 0 = keine; Vorgabe Strg+H); nur mit
    /// search.replaceIdeSearch und search.replace.</summary>
    property SearchReplaceKey: Integer read FNavigationKeys.SearchReplaceKey write FNavigationKeys.SearchReplaceKey;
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
    /// <summary>„Erklären“ liest die Stelle der Meldung (#2618, hover.explainAtLocation); aus = nur die Erklärung.
    /// </summary>
    property HoverExplainAtLocation: Boolean read FEditorInsight.HoverExplainAtLocation
      write FEditorInsight.HoverExplainAtLocation;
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
    /// <summary>Modul-Schalter assistants.enabled (#1888): KI-Assistenten nehmen Aufträge in der IDE an (Builds,
    /// Schreiben in offene Dateien); aus = kein Eingang, der MCP-Server meldet „nicht angenommen“.</summary>
    property AssistantsEnabled: Boolean read FBuild.AssistantsEnabled write FBuild.AssistantsEnabled;
    /// <summary>assistants.link (#2377): RAD Studio als verbundene IDE für Kommandozeilen-Assistenten (WebSocket
    /// nur auf 127.0.0.1, Lock-Datei, Werkzeuge der IDE); aus = kein Port, keine Lock-Datei.</summary>
    property AssistantsLink: Boolean read FBuild.AssistantsLink write FBuild.AssistantsLink;
    /// <summary>assistants.link.mentionKey (#2377): Taste „Auswahl an den Assistenten“ (TShortCut, 0 = keine;
    /// Vorgabe Strg+Umschalt+Alt+K).</summary>
    property AssistantsLinkMentionKey: Integer read FBuild.AssistantsLinkMentionKey
      write FBuild.AssistantsLinkMentionKey;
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
    /// <summary>Code Lens mit den Kennzahlen jeder Methode (#66, codeLens.metrics; liegt in settings.json):
    /// Länge, Tiefe, zyklomatische und kognitive Komplexität, Parameter.</summary>
    property CodeLensMetrics: Boolean read FEditorInsight.CodeLensMetrics write FEditorInsight.CodeLensMetrics;
    /// <summary>Kennzahlen überhaupt ("metrics", settings.json): aus schaltet die Code Lens der Kennzahlen und
    /// die Regeln metric-* ab; ein Projekt übersteuert je Regel in atlas.json unter "rules".</summary>
    property Metrics: Boolean read FEditorInsight.Metrics write FEditorInsight.Metrics;
    /// <summary>Testabdeckung aus einem Bericht von DelphiCodeCoverage in der Rinne (#275, tests.coverage): je
    /// Zeile mit Code ein Balken, grün durchlaufen, rot nicht; dazu die Befehle „Testabdeckung laden …“ und
    /// „Testabdeckung ausblenden“.</summary>
    property TestCoverage: Boolean read FEditorInsight.TestCoverage write FEditorInsight.TestCoverage;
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
    /// <summary>Ebenen von der Änderung bis zum Test (#1353, tests.affectedDepth), MinTestsAffectedDepth bis
    /// MaxTestsAffectedDepth.</summary>
    property TestsAffectedDepth: Integer read FBuild.TestsAffectedDepth write FBuild.TestsAffectedDepth;
    /// <summary>Dauer an den Marken der Testlinse, langsame Tests gelb, die langsamsten auf der Willkommensseite
    /// (#1772, tests.showDuration).</summary>
    property TestsShowDuration: Boolean read FBuild.TestsShowDuration write FBuild.TestsShowDuration;
    /// <summary>Testlisten im Fenster „Atlas-Tests“ (#2167, tests.lists).</summary>
    property TestsLists: Boolean read FBuild.TestsLists write FBuild.TestsLists;
    /// <summary>Taste für die zuletzt benutzte Testliste (#2167, tests.lists.runKey; TShortCut, 0 = keine).</summary>
    property TestsListsRunKey: Integer read FBuild.TestsListsRunKey write FBuild.TestsListsRunKey;
    /// <summary>Release-Build-Wächter (#533, build.releaseGuard): vor make und build in einer Release-Konfiguration
    /// die Projektoptionen prüfen, dazu der Befehl „Release-Build prüfen“ (Atlas.CheckRelease) mit Tipp. Aus = keine
    /// Prüfung, Befehl und Tipp verschwinden.</summary>
    property ReleaseGuard: Boolean read FBuild.ReleaseGuard write FBuild.ReleaseGuard;
    /// <summary>Projektaufgaben (#900, tasks.enabled): Aufgaben aus dem Abschnitt „tasks“ von atlas.json mit Befehlen,
    /// Menü Atlas › Aufgaben, Tasten je Aufgabe, Statusfeld und Schnellaktion. Aus = keine Befehle, kein Menü, keine
    /// Tasten und kein Lauf vor dem Build.</summary>
    property TasksEnabled: Boolean read FBuild.TasksEnabled write FBuild.TasksEnabled;
    /// <summary>Die Schnellaktion „Aufgaben einrichten …“ der Willkommensseite schlägt vor, Projektaufgaben aus
    /// vorhandenen Skripten anzulegen, wenn das Projekt Kandidaten, aber keine Aufgaben hat
    /// (taskRunner.suggestSetup, #2298).</summary>
    property TasksSuggestSetup: Boolean read FBuild.TasksSuggestSetup write FBuild.TasksSuggestSetup;
    /// <summary>Ein Build des Benutzers, der länger dauert (Sekunden), meldet sein Ende außerhalb der IDE, wenn sie
    /// nicht im Vordergrund ist (build.notifyAfterSeconds, #535); 0 = aus.</summary>
    property BuildNotifyAfterSeconds: Integer read FBuild.BuildNotifyAfterSeconds
      write FBuild.BuildNotifyAfterSeconds;
    /// <summary>So viele erfolgreiche Builds merkt sich Atlas für „Was hat den Build kaputt gemacht?“
    /// (build.snapshots, #555); 0 = aus.</summary>
    property BuildSnapshots: Integer read FBuild.BuildSnapshots write FBuild.BuildSnapshots;
    /// <summary>Stufe der Prüfung je Branch (build.gateByBranch, #2634): „Muster=Stufe“ durch Semikolon getrennt,
    /// z. B. "main=block; release/*=block; claude/*=off"; leer = es gilt build.gate. atlas.json des Projekts
    /// überdeckt sie.</summary>
    property BuildGateByBranch: string read FBuild.BuildGateByBranch write FBuild.BuildGateByBranch;
    /// <summary>Quelltextstand vor dem Build in eine Include-Datei schreiben (build.sourceInfo, #2628, #532): Commit,
    /// Branch, geänderte Dateien, Datum, Konfiguration und Plattform als Konstanten für {$I Projekt.BuildInfo.inc}.
    /// </summary>
    property BuildSourceInfo: Boolean read FBuild.BuildSourceInfo write FBuild.BuildSourceInfo;
    /// <summary>Name der Include-Datei (build.sourceInfo.file), relativ zur .dproj; leer =
    /// &lt;Projekt&gt;.BuildInfo.inc.</summary>
    property BuildSourceInfoFile: string read FBuild.BuildSourceInfoFile write FBuild.BuildSourceInfoFile;
    /// <summary>Format der Stückliste (build.sbomFormat, #3617): cyclonedx (CycloneDX 1.6) oder spdx (SPDX 3.0.1).
    /// </summary>
    property ReleaseSbomFormat: string read FBuild.ReleaseSbomFormat write FBuild.ReleaseSbomFormat;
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
    /// <summary>Höchstlänge des Ersatztexts (debug.visualizers.maxLength).</summary>
    property DebugVisualizerMaxLength: Integer read FDebug.DebugVisualizerMaxLength
      write FDebug.DebugVisualizerMaxLength;
    /// <summary>Gezielt hineinspringen (#836, debug.stepIntoTarget): Befehl mit Tastenkürzel, Kontextmenü und
    /// Befehlspalette, der im angehaltenen Zustand die Aufrufe der Anweisung zur Wahl stellt; aus = Kürzel frei, kein
    /// Menüeintrag.</summary>
    property DebugStepIntoTarget: Boolean read FDebug.DebugStepIntoTarget write FDebug.DebugStepIntoTarget;
    /// <summary>Tastenkürzel „Gezielt hineinspringen“ (debug.stepIntoTarget.key, 0 = keins).</summary>
    property DebugStepIntoTargetKey: Integer read FDebug.DebugStepIntoTargetKey write FDebug.DebugStepIntoTargetKey;

    /// <summary>„Debug-Zustand festhalten“ (#582, debug.note): Befehl, der im angehaltenen Programm Ort, Aufrufstapel,
    /// lokale Variablen, überwachte Ausdrücke, letzte Exception und das Ende des Ereignisprotokolls als
    /// Markdown-Notiz in die Zwischenablage legt. Aus = kein Befehl.</summary>
    property DebugNote: Boolean read FDebug.DebugNote write FDebug.DebugNote;
    /// <summary>Erneut anhängen (#2171, debug.reattach): Atlas merkt den Pfad angehängter Prozesse je
    /// Projektgruppe; Befehle „Erneut an … anhängen“ und „Anhängen, sobald gestartet …“ im Menü Start. Aus = keine
    /// Einträge, kein Merken, kein Warten.</summary>
    property DebugReattach: Boolean read FDebug.DebugReattach write FDebug.DebugReattach;
    /// <summary>Tastenkürzel „Erneut anhängen“ (#2171, debug.reattach.key; 0 = keins).</summary>
    property DebugReattachKey: Integer read FDebug.DebugReattachKey write FDebug.DebugReattachKey;
    /// <summary>Startprofile (#575, startProfiles.enabled): Befehl „Startprofil: …“ (Atlas.StartProfile) mit Tipp,
    /// Feld in der Statusleiste und Setzen der Startoptionen des Projekts; aus = Befehl, Tipp und Feld
    /// verschwinden, die Startoptionen der IDE bleiben, wie sie sind.</summary>
    property StartProfiles: Boolean read FDebug.StartProfiles write FDebug.StartProfiles;
    /// <summary>Befehl „Metrikbericht des Projekts“ (#66, Atlas.MetricsReport) in der Befehlspalette; aus = der
    /// Befehl verschwindet. Die Zusammenfassung nach dem Build hängt an der Willkommensseite.</summary>
    property MetricsReport: Boolean read FEditorInsight.MetricsReport write FEditorInsight.MetricsReport;
    /// <summary>Befehle „Eigenschaftsregeln anwenden“ (#309) für Formular, Projekt und Projektgruppe in der
    /// Befehlspalette; aus = die Befehle verschwinden. Regel dfm-property und Schnellkorrektur bleiben.</summary>
    property DfmPropertyRules: Boolean read FEditorInsight.DfmPropertyRules write FEditorInsight.DfmPropertyRules;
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
    /// <summary>Hotspots (#1354, hotspots.enabled in settings.json): Fenster „Atlas-Hotspots“, Bericht
    /// (--hotspots) und get_hotspots; Vorgabe an.</summary>
    property HotspotsEnabled: Boolean read FGeneralServer.HotspotsEnabled write FGeneralServer.HotspotsEnabled;
    /// <summary>Ausgewerteter Zeitraum in Monaten (hotspots.months, 1–60, Vorgabe 12).</summary>
    property HotspotsMonths: Integer read FGeneralServer.HotspotsMonths write FGeneralServer.HotspotsMonths;
    /// <summary>Mindestzahl gemeinsamer Commits der Änderungskopplung (hotspots.coupling.minCommits, 2–1000,
    /// Vorgabe 5).</summary>
    property HotspotsCouplingMinCommits: Integer read FGeneralServer.HotspotsCouplingMinCommits
      write FGeneralServer.HotspotsCouplingMinCommits;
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
    /// <summary>Atlas-Gliederung in der Strukturansicht der IDE (#2655, outline.structureView): 'replace',
    /// 'fallback' oder 'off'.</summary>
    property OutlineStructureView: string read FEditorNavigation.OutlineStructureView
      write FEditorNavigation.OutlineStructureView;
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
    /// <summary>Atlas-Statusleiste unten am Editor (#1155, editor.statusBar); Hauptschalter. Mit dem Element status
    /// zieht das Atlas-Feld aus der Statuszeile der IDE in die Leiste.</summary>
    property EditorStatusBar: Boolean read FEditorView.EditorStatusBar write FEditorView.EditorStatusBar;
    /// <summary>Sichtbare Elemente in Reihenfolge: status, findings, liveCheck, method, durch Komma getrennt (#1155,
    /// editor.statusBar.items); leer = keine.</summary>
    property EditorStatusBarItems: string read FEditorView.EditorStatusBarItems write FEditorView.EditorStatusBarItems;
    /// <summary>Designer-Leiste im Formular-Designer statt Brotkrumen und Editorleiste (#1442,
    /// editor.designerBar): Komponenten suchen, Nichtvisuelle (Strg+H der IDE), Elternelement, Tab-Reihenfolge,
    /// Ausrichten.</summary>
    property EditorDesignerBar: Boolean read FEditorView.EditorDesignerBar write FEditorView.EditorDesignerBar;
    /// <summary>Taste für „Komponenten suchen“ im Designer (TShortCut, editor.designerBar.searchKey); 0 = keine.
    /// </summary>
    property DesignerSearchKey: Integer read FEditorView.DesignerSearchKey write FEditorView.DesignerSearchKey;
    /// <summary>Auswahlsätze im Designer (#739, designer.selectionSets).</summary>
    property DesignerSelectionSets: Boolean read FEditorView.DesignerSelectionSets
      write FEditorView.DesignerSelectionSets;
    /// <summary>Taste „Auswahl speichern …“ als TShortCut, 0 = keine (#739, designer.selectionSets.saveKey).</summary>
    property DesignerSelectionSetsSaveKey: Integer read FEditorView.DesignerSelectionSetsSaveKey
      write FEditorView.DesignerSelectionSetsSaveKey;
    /// <summary>Befehl „Im Designer zeigen“ im Code-Editor (#511, designer.showInDesigner).</summary>
    property DesignerShowInDesigner: Boolean read FEditorView.DesignerShowInDesigner
      write FEditorView.DesignerShowInDesigner;
    /// <summary>Taste für „Im Designer zeigen“ als TShortCut, 0 = keine (#511, designer.showInDesigner.key).</summary>
    property DesignerShowInDesignerKey: Integer read FEditorView.DesignerShowInDesignerKey
      write FEditorView.DesignerShowInDesignerKey;
    /// <summary>„Verwendungen im Code“ aus dem Designer (#750, designer.usages).</summary>
    property DesignerUsages: Boolean read FEditorView.DesignerUsages write FEditorView.DesignerUsages;
    /// <summary>Taste im Designer als TShortCut, 0 = keine (#750, designer.usages.key).</summary>
    property DesignerUsagesKey: Integer read FEditorView.DesignerUsagesKey write FEditorView.DesignerUsagesKey;
    /// <summary>Beschriftung direkt im Designer bearbeiten (#748, designer.inlineCaption).</summary>
    property DesignerInlineCaption: Boolean read FEditorView.DesignerInlineCaption
      write FEditorView.DesignerInlineCaption;
    /// <summary>Taste als TShortCut, 0 = keine (#748, designer.inlineCaption.key).</summary>
    property DesignerInlineCaptionKey: Integer read FEditorView.DesignerInlineCaptionKey
      write FEditorView.DesignerInlineCaptionKey;
    /// <summary>Schnellleiste über einer Mehrfachauswahl (#735, designer.selectionBar).</summary>
    property DesignerSelectionBar: Boolean read FEditorView.DesignerSelectionBar write FEditorView.DesignerSelectionBar;
    /// <summary>Taste zum Einblenden im Modus shortcut (#735, designer.selectionBar.key).</summary>
    property DesignerSelectionBarKey: Integer read FEditorView.DesignerSelectionBarKey
      write FEditorView.DesignerSelectionBarKey;
    /// <summary>Lupe für den Designer (#743, designer.magnifier).</summary>
    property DesignerMagnifier: Boolean read FEditorView.DesignerMagnifier write FEditorView.DesignerMagnifier;
    /// <summary>Taste zum Öffnen und Einfrieren (#743, designer.magnifier.key).</summary>
    property DesignerMagnifierKey: Integer read FEditorView.DesignerMagnifierKey
      write FEditorView.DesignerMagnifierKey;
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
    /// <summary>Taste „Nächstes Lesezeichen“ (#1104, keys.nextBookmark); 0 = keine.</summary>
    property NextBookmarkKey: Integer read FNavigationKeys.NextBookmarkKey write FNavigationKeys.NextBookmarkKey;
    /// <summary>Taste „Voriges Lesezeichen“ (#1104, keys.previousBookmark); 0 = keine.</summary>
    property PreviousBookmarkKey: Integer read FNavigationKeys.PreviousBookmarkKey
      write FNavigationKeys.PreviousBookmarkKey;
    /// <summary>Taste „Nächstes offenes Lesezeichen der Gruppe“ (#2557, keys.bookmarks.nextOpen); 0 = keine.</summary>
    property BookmarkNextOpenKey: Integer read FNavigationKeys.BookmarkNextOpenKey
      write FNavigationKeys.BookmarkNextOpenKey;
    /// <summary>Ortsstapel: Stellen merken und gezielt zurückkehren (#2563, navHistory.placeStack).</summary>
    property PlaceStack: Boolean read FBookmarks.PlaceStack write FBookmarks.PlaceStack;
    /// <summary>Tasten des Ortsstapels „Stelle merken“ und „Zur gemerkten Stelle zurück“ (#2563,
    /// keys.placeStack.push/pop); 0 = keine.</summary>
    property PlaceStackPushKey: Integer read FNavigationKeys.PlaceStackPushKey
      write FNavigationKeys.PlaceStackPushKey;
    /// <summary>Tasten des Ortsstapels „Stelle merken“ und „Zur gemerkten Stelle zurück“ (#2563,
    /// keys.placeStack.push/pop); 0 = keine.</summary>
    property PlaceStackPopKey: Integer read FNavigationKeys.PlaceStackPopKey write FNavigationKeys.PlaceStackPopKey;
    /// <summary>Gegenstück rechts neben (right) oder unter (bottom) dem Editor (#2564,
    /// editor.counterpartView.position).</summary>
    property CounterpartPosition: string read FEditorView.CounterpartPosition write FEditorView.CounterpartPosition;
    /// <summary>Breite bzw. Höhe des Gegenstücks in Prozent des Editors (#2564, editor.counterpartView.width).
    /// </summary>
    property CounterpartWidth: Integer read FEditorView.CounterpartWidth write FEditorView.CounterpartWidth;
    /// <summary>Kürzel „Brotkrumenleiste“ (#590, keys.breadcrumbs); Vorgabe Strg+Umschalt+Punkt.</summary>
    property BreadcrumbsKey: Integer read FNavigationKeys.BreadcrumbsKey write FNavigationKeys.BreadcrumbsKey;
    /// <summary>„Neue Zeile am Ende des Abschnitts“ (#1768, keys.sectionAppend): leere Zeile hinter dem letzten
    /// Mitglied des Sichtbarkeitsabschnitts am Cursor; 0 = keine (Vorgabe).</summary>
    property SectionAppendKey: Integer read FNavigationKeys.SectionAppendKey write FNavigationKeys.SectionAppendKey;
    /// <summary>Änderungsmarken in der Rinne (#507, editor.gitGutter).</summary>
    property GitGutter: Boolean read FEditorTyping.GitGutter write FEditorTyping.GitGutter;
    /// <summary>Vergleichsbasis der Änderungsmarken (#898, editor.gitGutter.base).</summary>
    property GitGutterBase: string read FEditorTyping.GitGutterBase write FEditorTyping.GitGutterBase;
    /// <summary>Atlas-Spalte in der Zeilenleiste (#768, editor.gutterColumn).</summary>
    property GutterColumn: Boolean read FEditorView.GutterColumn write FEditorView.GutterColumn;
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
    /// <summary>Ohne Markierung: "statement" (Anweisung) oder "line" (Zeile) (#703).</summary>
    property ToggleBlockCommentWithoutSelection: string read FEditingKeys.ToggleBlockCommentWithoutSelection
      write FEditingKeys.ToggleBlockCommentWithoutSelection;
    /// <summary>Neue Zeile ober- oder unterhalb (#700, keys.newLineAround); aus = Tasten frei.</summary>
    property NewLineAround: Boolean read FEditingKeys.NewLineAround write FEditingKeys.NewLineAround;
    /// <summary>Kürzel „Neue Zeile darunter“ (#700); Vorgabe Umschalt+Enter.</summary>
    property NewLineBelowKey: Integer read FEditingKeys.NewLineBelowKey write FEditingKeys.NewLineBelowKey;
    /// <summary>Kürzel „Neue Zeile darüber“ (#700); Vorgabe Strg+Alt+Enter.</summary>
    property NewLineAboveKey: Integer read FEditingKeys.NewLineAboveKey write FEditingKeys.NewLineAboveKey;
    /// <summary>Umschließung entfernen (#657, keys.unwrap): Kürzel und Liste; aus = Kürzel frei, kein
    /// Menüeintrag.</summary>
    property Unwrap: Boolean read FEditingKeys.Unwrap write FEditingKeys.Unwrap;
    /// <summary>Kürzel „Umschließung entfernen“ (#657); Vorgabe Strg+Umschalt+Entf.</summary>
    property UnwrapKey: Integer read FEditingKeys.UnwrapKey write FEditingKeys.UnwrapKey;
    /// <summary>Typ des markierten Ausdrucks (#689, hints.expressionType): Kürzel und Tooltip; aus = Kürzel frei,
    /// kein Menüeintrag.</summary>
    property ExpressionType: Boolean read FEditorInsight.ExpressionType write FEditorInsight.ExpressionType;
    /// <summary>Kürzel „Typ des Ausdrucks“ (#689, keys.expressionType); Vorgabe Strg+Umschalt+T.</summary>
    property ExpressionTypeKey: Integer read FEditingKeys.ExpressionTypeKey write FEditingKeys.ExpressionTypeKey;
    /// <summary>Reihenfolge der Methodenrümpfe (#660, editor.methodPlacement): grouped (Lebenszyklus, Get/Set-Paare,
    /// Überschreibungen, Rest; #1834), declaration oder alphabetical; off schaltet Verschieben und Befehl ab.
    /// </summary>
    property MethodPlacement: string read FEditorTyping.MethodPlacement write FEditorTyping.MethodPlacement;
    /// <summary>Sicher löschen (#716, keys.safeDelete): Kürzel im Editor; aus = Kürzel frei, kein Menüeintrag
    /// (die Code-Aktion schaltet refactoring.safeDelete).</summary>
    property SafeDelete: Boolean read FEditingKeys.SafeDelete write FEditingKeys.SafeDelete;
    /// <summary>Kürzel „Sicher löschen“ (#716); Vorgabe Alt+Entf.</summary>
    property SafeDeleteKey: Integer read FEditingKeys.SafeDeleteKey write FEditingKeys.SafeDeleteKey;
    /// <summary>Kürzel „Nächste Änderung“ (#507, keys.nextChange); Vorgabe Strg+Alt+Bild↓.</summary>
    property NextChangeKey: Integer read FNavigationKeys.NextChangeKey write FNavigationKeys.NextChangeKey;
    /// <summary>Kürzel „Vorherige Änderung“ (#507, keys.previousChange); Vorgabe Strg+Alt+Bild↑.</summary>
    property PreviousChangeKey: Integer read FNavigationKeys.PreviousChangeKey write FNavigationKeys.PreviousChangeKey;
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
    /// <summary>Anweisung vervollständigen (#697, editor.completeStatement).</summary>
    property CompleteStatement: Boolean read FEditorTyping.CompleteStatement write FEditorTyping.CompleteStatement;
    /// <summary>Kürzel „Anweisung vervollständigen“ (#697, keys.completeStatement); Vorgabe Strg+Umschalt+Enter.
    /// </summary>
    property CompleteStatementKey: Integer read FEditingKeys.CompleteStatementKey
      write FEditingKeys.CompleteStatementKey;
    /// <summary>Kürzel „Einfügen als Delphi-Typen“ (#2558, keys.pasteAs); Vorgabe Strg+Umschalt+Alt+V.</summary>
    property PasteAsKey: Integer read FEditingKeys.PasteAsKey write FEditingKeys.PasteAsKey;
    /// <summary>Befehl „Formatieren“ für Datei oder Auswahl (#43, editor.format).</summary>
    property FormatCode: Boolean read FEditorTyping.FormatCode write FEditorTyping.FormatCode;
    /// <summary>Kürzel „Formatieren“ (#43, keys.format); Vorgabe Strg+Umschalt+Alt+L, weil Strg+D „Methode suchen“
    /// hat (#2938) und RAD Studio 13 keinen eigenen Formatierer mehr hat.</summary>
    property FormatCodeKey: Integer read FEditingKeys.FormatCodeKey write FEditingKeys.FormatCodeKey;
    /// <summary>Mehrere Einfügemarken (#589, editor.multiCursor, experimentell).</summary>
    property MultiCursor: Boolean read FEditorTyping.MultiCursor write FEditorTyping.MultiCursor;
    /// <summary>Lokale Bezeichner beim Tippen mitziehen (#658, editor.linkedEditing, experimentell).</summary>
    property LinkedEditing: Boolean read FEditorTyping.LinkedEditing write FEditorTyping.LinkedEditing;
    /// <summary>Einfügen mit uses-Ergänzung (#515, editor.smartPaste, experimentell): off, uses, indent, both.
    /// </summary>
    property SmartPaste: string read FEditorTyping.SmartPaste write FEditorTyping.SmartPaste;
    /// <summary>Rahmen der Mehrfachmarken (#2290).</summary>
    property MultiCursorBox: Boolean read FEditorTyping.MultiCursorBox write FEditorTyping.MultiCursorBox;
    /// <summary>Strg+Z nur für Textänderungen (#3412).</summary>
    property UndoSingleStep: Boolean read FEditorTyping.UndoSingleStep write FEditorTyping.UndoSingleStep;
    /// <summary>Skript-Engine „atlas“ für die Code-Vorlagen der IDE (#2656).</summary>
    property TemplateScripts: Boolean read FEditorTyping.TemplateScripts write FEditorTyping.TemplateScripts;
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
    /// <summary>Suchfeld im Kopf (#760, welcomePage.search).</summary>
    property WelcomePageSearch: Boolean read FWelcome.WelcomePageSearch write FWelcome.WelcomePageSearch;
    /// <summary>Taste für den Fokus ins Suchfeld, solange die Willkommensseite aktiv ist (TShortCut; 0 =
    /// keine).</summary>
    property WelcomePageSearchKey: Integer read FNavigationKeys.WelcomePageSearchKey
      write FNavigationKeys.WelcomePageSearchKey;
    /// <summary>Branch und Änderungen beim Anzeigen frisch abfragen (#592, welcomePage.refreshVcs); sonst gilt
    /// der gespeicherte Stand.</summary>
    property WelcomePageRefreshVcs: Boolean read FWelcome.WelcomePageRefreshVcs
      write FWelcome.WelcomePageRefreshVcs;
    /// <summary>Karte „Atlas entdecken“ (#757, welcomePage.discover).</summary>
    property WelcomePageDiscover: Boolean read FWelcome.WelcomePageDiscover
      write FWelcome.WelcomePageDiscover;
    /// <summary>Nutzung je Befehl lokal zählen (#757, tips.usageTracking; %LOCALAPPDATA%\Atlas\usage.json); aus =
    /// Tipps der Reihe nach ohne Bezug zur Nutzung, auch für die Tastenkürzel-Tipps (#600).</summary>
    property TipsUsageTracking: Boolean read FWelcome.TipsUsageTracking write FWelcome.TipsUsageTracking;
    /// <summary>Ziel für „Issue-Seite öffnen“ (#766, welcomePage.help.reportUrl); nur http:// und https://, sonst
    /// die Vorgabe.</summary>
    property WelcomePageHelpReportUrl: string read FWelcome.WelcomePageHelpReportUrl
      write FWelcome.WelcomePageHelpReportUrl;
    /// <summary>Bereich „Projektverlauf“ (#758, welcomePage.trends): Messpunkte je Build mitschreiben und als
    /// Linien zeigen; aus = kein Bereich, nichts wird mitgeschrieben.</summary>
    property WelcomePageTrends: Boolean read FWelcome.WelcomePageTrends write FWelcome.WelcomePageTrends;
    /// <summary>Gespeicherte Builds je Projekt (#758, welcomePage.trends.points, 2–100).</summary>
    property WelcomePageTrendsPoints: Integer read FWelcome.WelcomePageTrendsPoints
      write FWelcome.WelcomePageTrendsPoints;
    /// <summary>Schnellaktionen je Projekt in „Projekte“ und „Weiterarbeiten“ (#764, welcomePage.quickActions):
    /// Knöpfe in der Zeile unter der Maus bzw. mit dem Fokus; aus = keine Knöpfe, keine Tasten.</summary>
    property WelcomePageQuickActions: Boolean read FWelcome.WelcomePageQuickActions
      write FWelcome.WelcomePageQuickActions;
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
    property CiLogin: Boolean read FWelcome.CiLogin write FWelcome.CiLogin;
    /// <summary>Bereich „Meine Issues“ (#765, welcomePage.issues): offene Issues aus dem Tracker der .atlas
    /// (Abschnitt tracker) mit „Beginnen“; aus = kein Bereich, keine Abfrage, kein Netzzugriff.</summary>
    property WelcomePageIssues: Boolean read FWelcome.WelcomePageIssues write FWelcome.WelcomePageIssues;
    /// <summary>Basis des Branchs (#765, issues.branchBase); '' = Git main (sonst master), SVN trunk.
    /// </summary>
    property IssuesBranchBase: string read FIssues.IssuesBranchBase write FIssues.IssuesBranchBase;
    /// <summary>issues.tags (#3803): Tags bzw. Labels als Chips zeigen, setzen und danach filtern.</summary>
    property IssuesTags: Boolean read FIssues.IssuesTags write FIssues.IssuesTags;
    /// <summary>„Issue anlegen …“ im Editor und bei Befunden (#1268, issues.create).</summary>
    property IssuesCreate: Boolean read FIssueWork.IssuesCreate write FIssueWork.IssuesCreate;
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
    /// <summary>Offene Dateien je Branch merken (#513, vcs.sessionPerBranch): off, ask (nach einem Branch-Wechsel
    /// fragen) oder auto (ohne Frage wiederherstellen). Persönlich (Registry).</summary>
    property VcsSessionPerBranch: string read FVcs.VcsSessionPerBranch write FVcs.VcsSessionPerBranch;
    /// <summary>Persönliche Art und Hauptbranch je Delphi-Projekt (#1286, vcs.projects) als JSON-Liste mit match,
    /// provider und mainBranch; liegt in settings.json, gelesen mit TAtlasVcsProjects. '[]' = keine.</summary>
    property VcsProjects: string read FVcs.VcsProjects write FVcs.VcsProjects;
    /// <summary>Arbeitskopien einer Gruppe (#1292, vcs.externals.show): Tabelle „Arbeitskopien“ mit Wurzel,
    /// svn:externals und Git-Submodulen samt Aufschlüsselung in „Nicht gesicherte Arbeit“; aus = Projektstand wie
    /// vor #1292. Persönlich (Registry).</summary>
    property VcsExternalsShow: Boolean read FVcs.VcsExternalsShow write FVcs.VcsExternalsShow;
    /// <summary>Aktualisieren unter SVN (#1292, vcs.externals.update): "with" svn update samt Externals,
    /// "without" mit --ignore-externals, "ask" fragt (Untermenü „mit Externals“/„ohne Externals“). Persönlich
    /// (Registry).</summary>
    property VcsExternalsUpdate: string read FVcs.VcsExternalsUpdate write FVcs.VcsExternalsUpdate;
    /// <summary>Modul-Schalter vcs.enabled (#1891): Versionsverwaltung; aus = keine Arbeitskopie, kein
    /// Branch beim Beginnen, keine Zeilenhistorie. Die Einzelschalter behalten ihre Werte.</summary>
    property VcsEnabled: Boolean read FVcs.VcsEnabled write FVcs.VcsEnabled;
    /// <summary>Dialog „Branch anlegen“ vor dem Anlegen bei „Beginnen“ zeigen (#1288, vcs.branch.confirm); aus =
    /// mit den Vorgaben ohne Dialog. Der Befehl „Branch anlegen …“ zeigt ihn immer. Persönlich (Registry).
    /// </summary>
    property VcsBranchConfirm: Boolean read FVcs.VcsBranchConfirm write FVcs.VcsBranchConfirm;
    /// <summary>Git: wovon der Branch abzweigt (#1289, vcs.branch.git.base): remote (vorher fetch, dann
    /// &lt;Remote&gt;/&lt;Hauptbranch&gt;), local (lokaler Hauptbranch, sonst origin; Verhalten vor #1289) oder
    /// current (aktueller Branch). Persönlich (Registry).</summary>
    property VcsBranchGitBase: string read FVcs.VcsBranchGitBase write FVcs.VcsBranchGitBase;
    /// <summary>Issue-Fenster und Board in den Farben des IDE-Themas (#2131, issues.ideColors); aus = feste
    /// Atlas-Palette.</summary>
    property IssuesIdeColors: Boolean read FIssueWork.IssuesIdeColors write FIssueWork.IssuesIdeColors;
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
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

/// <summary>Registry-Namen, die die Bereiche von TAtlasPluginSettings selbst lesen und schreiben.</summary>
function BuiltInNames: TArray<string>;
var
  mNames: TList<string>;
  mIo: TAtlasSettingsIo;
  mSettings: TAtlasPluginSettings;
begin
  mNames := TList<string>.Create;
  try
    mIo := Default(TAtlasSettingsIo);
    mIo.WriteInteger :=
      procedure(const AName: string; AValue: Integer)
      begin
        mNames.Add(AName);
      end;
    mIo.WriteString :=
      procedure(const AName, AValue: string)
      begin
        mNames.Add(AName);
      end;
    mSettings := TAtlasPluginSettings.BuiltInDefaults;
    mSettings.ExchangeBuiltIn(TAtlasSettingsExchange.Writer(mIo));
    Result := mNames.ToArray;
  finally
    mNames.Free;
  end;
end;

{ TAtlasPluginSettings }

procedure TAtlasPluginSettings.ExchangeBuiltIn(const AIo: TAtlasSettingsExchange);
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
  FIssueWork.Exchange(AIo);
  FVcs.Exchange(AIo);
end;

procedure TAtlasPluginSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  ExchangeBuiltIn(AIo);
  FModuleValues.Exchange(AIo);
end;

class function TAtlasPluginSettings.Defaults: TAtlasPluginSettings;
begin
  Result := BuiltInDefaults;
  Result.FModuleValues := TAtlasModuleValues.Defaults;
end;

class function TAtlasPluginSettings.BuiltInDefaults: TAtlasPluginSettings;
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
  Result.FIssueWork := TAtlasPluginIssueWorkSettings.Defaults;
  Result.FVcs := TAtlasPluginVcsSettings.Defaults;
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
  FEditorView.Normalize;
  FIssues.Normalize;
  FWelcome.Normalize;
  FVcs.Normalize;
  TAtlasModuleValueRules.Apply(FModuleValues);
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

initialization
  TAtlasModuleValues.UseBuiltIn(BuiltInNames);

end.
