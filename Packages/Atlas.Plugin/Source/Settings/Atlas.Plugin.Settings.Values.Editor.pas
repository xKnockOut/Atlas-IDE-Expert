/// <summary>Einstellungen des Plugins, Bereich Editor (Navigation, Suche, Hinweise).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Editor (editor.*, Navigation, Suche, Hinweise) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Editor;

interface

uses
  Atlas.Plugin.Settings.KeyCodes,
  Atlas.Plugin.Settings.Exchange;

const
  cMaxXmlDocLines = 50;
  /// <summary>Grenze für hover.membersMaxLines (#1841).</summary>
  cMinPeekLines = 5;
  cMaxPeekLines = 60;
  /// <summary>Grenzen für navigation.impactDepth (#1120).</summary>
  cMinImpactDepth = 1;
  cMaxImpactDepth = 5;
  /// <summary>Grenzen für navigation.dataFlow.maxDepth (#690).</summary>
  cMinDataFlowDepth = 1;
  cMaxDataFlowDepth = 20;
  /// <summary>Grenzen für editor.counterpartView.width in Prozent des Editors (#2564).</summary>
  cMinCounterpartWidth = 20;
  cMaxCounterpartWidth = 70;
  /// <summary>Grenzen für editor.blockEndLabels.minLines (#620).</summary>
  cMinBlockEndLines = 1;
  cMaxBlockEndLines = 1000;
  /// <summary>Grenzen für editor.recursionMarkers.depth (#623); wie TRecursionAnalysis im Server.</summary>
  cMinRecursionDepth = 1;
  cMaxRecursionDepth = 16;
  /// <summary>Grenzen für undo.multiFile.depth und undo.multiFile.maxSizeMb (#721).</summary>
  cMinUndoDepth = 1;
  cMaxUndoDepth = 200;
  cMinUndoMaxSizeMb = 1;
  cMaxUndoMaxSizeMb = 1024;
  /// <summary>problems.newCode.days (#2405): Tage für die Basis „letzte Tage“.</summary>
  cMinNewCodeDays = 1;
  cMaxNewCodeDays = 365;
  cDefaultNewCodeDays = 30;
  cDefaultSearchKeptResults = 5;
  cMaxSearchKeptResults = 20;
  /// <summary>Vorgabe für designer.showInDesigner.key (#511): Umschalt+F12 (cKeyShift + VK_F12).</summary>
  cDefaultShowInDesignerKey = cKeyShift + cKeyF12;
  /// <summary>Vorgabe für designer.usages.key (#750): Umschalt+Alt+F7 (cKeyShift + cKeyAlt + VK_F7).</summary>
  cDefaultUsagesKey = cKeyShift + cKeyAlt + cKeyF7;
  /// <summary>Vorgabe von designer.inlineCaption.key: F2 (#748).</summary>
  cInlineCaptionKey = 113;

type
  /// <summary>Plugin-Einstellungen: Verhalten beim Tippen und Bearbeiten im Editor.</summary>
  TAtlasPluginEditorTypingSettings = record
    /// <summary>Eigener Hover-Tooltip (#442).</summary>
    HoverTooltip: Boolean;
    /// <summary>Extern geänderte Dateien ohne eigene Änderungen still neu laden (#536).</summary>
    ReloadExternal: Boolean;
    /// <summary>Änderungen des Servers an nicht geöffneten Dateien: im Editor öffnen (an) oder
    /// direkt auf die Platte schreiben (aus, #397).</summary>
    OpenForEdits: Boolean;
    /// <summary>Beschriftung hinter dem end langer Blöcke (#620, editor.blockEndLabels): „// TKunde.Speichern“ in
    /// grauer Pille; Quelle sind die Endmarken des Servers (inlayHints.endMarkers, Mindestlänge
    /// inlayHints.endMarkerMinLines in atlas.json); unabhängig von InlayHints.</summary>
    BlockEndLabels: Boolean;
    /// <summary>Beschriftung erst ab so vielen Zeilen Blocklänge (#620, editor.blockEndLabels.minLines); geht mit
    /// der Anfrage an den Server und ersetzt dort inlayHints.endMarkerMinLines.</summary>
    BlockEndLabelsMinLines: Integer;
    /// <summary>Ungenutzte uses-Einträge abblenden (#621, editor.dimUnusedUses); der Tooltip nennt den Grund und
    /// bietet Entfernen und Verschieben an. Aus: weder Abblenden noch Hinweise.</summary>
    DimUnusedUses: Boolean;
    /// <summary>uses-Einträge im interface, die nur die implementation braucht, in Hinweisfarbe zeichnen (#2465,
    /// editor.highlightMovableUses); folgt der Regel uses-only-in-implementation.</summary>
    HighlightMovableUses: Boolean;
    /// <summary>Rekursionssymbol (↻) in der Rinne neben Aufrufen, die zur Methode zurückführen (#623,
    /// editor.recursionMarkers); der Tooltip zeigt die Kette, jede Methode anklickbar.</summary>
    RecursionMarkers: Boolean;
    /// <summary>Höchstens so viele Methoden auf einem Kreis (#623, editor.recursionMarkers.depth).</summary>
    RecursionMarkersDepth: Integer;
    /// <summary>Fehlertext am Zeilenende (#509): 'off', 'errors' (Vorgabe), 'errorsAndWarnings', 'all'; nur mit
    /// Problems.</summary>
    InlineDiagnostics: string;
    /// <summary>Marken folgen ihrer Zeile sofort bei Bearbeitungen (#1818, editor.trackLines).</summary>
    TrackLines: Boolean;
    /// <summary>Änderungsmarken in der Rinne (#507, editor.gitGutter).</summary>
    GitGutter: Boolean;
    /// <summary>Vergleichsbasis der Änderungsmarken ohne eigene Wahl der Projektgruppe (#898, editor.gitGutter.base):
    /// workingCopy, upstream, branchPoint oder branch:&lt;Name&gt;; siehe TAtlasCompareBases.</summary>
    GitGutterBase: string;
    /// <summary>Reihenfolge der Methodenrümpfe (#660, editor.methodPlacement): grouped (Lebenszyklus, Get/Set-Paare,
    /// Überschreibungen, Rest; #1834), declaration oder alphabetical; off schaltet Verschieben und Befehl ab.
    /// </summary>
    MethodPlacement: string;
    /// <summary>Anweisung vervollständigen (#697, editor.completeStatement).</summary>
    CompleteStatement: Boolean;
    /// <summary>Befehl „Formatieren“ für Datei oder Auswahl (#43, editor.format).</summary>
    FormatCode: Boolean;
    /// <summary>Mehrere Einfügemarken (#589, editor.multiCursor, experimentell).</summary>
    MultiCursor: Boolean;
    /// <summary>Lokale Bezeichner beim Tippen mitziehen (#658, editor.linkedEditing, experimentell).</summary>
    LinkedEditing: Boolean;
    /// <summary>Einfügen mit uses-Ergänzung (#515, editor.smartPaste, experimentell): off, uses, indent, both.
    /// </summary>
    SmartPaste: string;
    /// <summary>Rahmen mit Alt+Ziehen bzw. Alt+Umschalt+Pfeilen setzt Marken (#2290, editor.multiCursor.box).
    /// </summary>
    MultiCursorBox: Boolean;
    /// <summary>Strg+Z überspringt reine Cursorsprünge im Rückgängig-Puffer der IDE (#3412, editor.undoSingleStep).
    /// </summary>
    UndoSingleStep: Boolean;
    /// <summary>Skript-Engine „atlas“ für die Code-Vorlagen der IDE (#2656, editor.templateScripts).</summary>
    TemplateScripts: Boolean;
    /// <summary>Reiter „Atlas“ unter dem Editor (#2654, editor.unitTab).</summary>
    UnitTab: Boolean;
    /// <summary>Gezeigte Abschnitte des Reiters, kommagetrennt (#2654, editor.unitTab.sections): findings, metrics,
    /// tests, dependencies, docs; leer = nur der Kopf.</summary>
    UnitTabSections: string;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginEditorTypingSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

  /// <summary>Plugin-Einstellungen: Hinweise, Inlay-Hints, CodeLens, Probleme, Notizen und Rückgängig.</summary>
  TAtlasPluginEditorInsightSettings = record
    /// <summary>Parameternamen vor Literal-Argumenten als Inlay-Hints (#401); standardmäßig aus.</summary>
    InlayHints: Boolean;
    /// <summary>Abgeleiteter Typ von var X := …, const X = … und for var X in … als Marke (#453,
    /// inlayHints.inferredTypes); unabhängig von InlayHints.</summary>
    InlayTypeHints: Boolean;
    /// <summary>Symbole aus Include-Dateien hinter {$I} („definiert COMPLIB_VCL“, #860,
    /// inlayHints.includeDefines); unabhängig von InlayHints.</summary>
    InlayDefineHints: Boolean;
    /// <summary>Code hinter Steuerzeichen wie ^C in Konstanten („#3“, #862, inlayHints.controlChars).</summary>
    InlayCharHints: Boolean;
    /// <summary>Marke „braucht kein Self“ hinter Methoden, die Self nicht brauchen (#686,
    /// refactoring.methodKindMarker).</summary>
    InlayMethodHints: Boolean;
    /// <summary>Persönliche Notizen an Codezeilen (#545): Symbol in der Rinne, Befehle und Liste; gespeichert in
    /// %LOCALAPPDATA%\Atlas\Notes\, nie im Quelltext.</summary>
    Notes: Boolean;
    /// <summary>Probleme im Editor unterstreichen und im Meldungsfenster auflisten (#398).</summary>
    Problems: Boolean;
    /// <summary>„Erklären“ liest die Stelle der Meldung (#2618, hover.explainAtLocation); aus = nur die Erklärung.
    /// </summary>
    HoverExplainAtLocation: Boolean;
    /// <summary>Zähler „Fehler/Warnungen/Hinweise“ in der Statusleiste (#509); Klick öffnet die Liste.</summary>
    ProblemsStatusCounter: Boolean;
    /// <summary>Wellenlinien, Fehlertext am Zeilenende und Befunde im Hover ausblenden, solange ein Programm im
    /// Debugger läuft (#2962, problems.hideWhileDebugging).</summary>
    ProblemsHideWhileDebugging: Boolean;
    /// <summary>Code Lens mit den Kennzahlen jeder Methode (#66, codeLens.metrics; liegt in settings.json):
    /// Länge, Tiefe, zyklomatische und kognitive Komplexität, Parameter.</summary>
    CodeLensMetrics: Boolean;
    /// <summary>Kennzahlen überhaupt ("metrics", settings.json): aus schaltet die Code Lens der Kennzahlen und
    /// die Regeln metric-* ab; ein Projekt übersteuert je Regel in atlas.json unter "rules".</summary>
    Metrics: Boolean;
    /// <summary>Testabdeckung aus einem Bericht von DelphiCodeCoverage in der Rinne (#275, tests.coverage): je
    /// Zeile mit Code ein Balken, grün durchlaufen, rot nicht; dazu die Befehle „Testabdeckung laden …“ und
    /// „Testabdeckung ausblenden“.</summary>
    TestCoverage: Boolean;
    /// <summary>Was als neuer Code gilt (#2405, problems.newCode.base): branch (Abzweig vom Hauptzweig, Vorgabe),
    /// uncommitted (nicht übertragen) oder days (letzte problems.newCode.days Tage). Gemeinsame Wahl für „Geänderter
    /// Code ohne Test“ und, mit #2374, für „Nur neuer Code“ in der Atlas-Prüfung.</summary>
    ProblemsNewCodeBase: string;
    ProblemsNewCodeDays: Integer;
    /// <summary>Befehl „Metrikbericht des Projekts“ (#66, Atlas.MetricsReport) in der Befehlspalette; aus = der
    /// Befehl verschwindet. Die Zusammenfassung nach dem Build hängt an der Willkommensseite.</summary>
    MetricsReport: Boolean;
    /// <summary>Befehle „Eigenschaftsregeln anwenden“ (#309) für Formular, Projekt und Projektgruppe in der
    /// Befehlspalette; aus = die Befehle verschwinden. Regel dfm-property und Schnellkorrektur bleiben.</summary>
    DfmPropertyRules: Boolean;
    /// <summary>XMLDoc in Tooltip und Detailpanel beim Öffnen (#770, hints.xmlDocExpand in settings.json):
    /// collapsed, last (wie zuletzt), expanded. Ersetzt XmlDocFull (1 = expanded, 0 = collapsed).</summary>
    XmlDocExpand: string;
    /// <summary>Höchstens so viele Zeilen Doku ohne Scrollen, 0 = bis zur Bildschirmhöhe (#654).</summary>
    XmlDocMaxLines: Integer;
    /// <summary>Dateiübergreifendes Zurücknehmen von Atlas-Änderungen (#721, undo.multiFile).</summary>
    UndoMultiFile: Boolean;
    /// <summary>Anzahl gemerkter Änderungssätze (undo.multiFile.depth).</summary>
    UndoMultiFileDepth: Integer;
    /// <summary>Protokoll über einen IDE-Neustart hinweg sichern (undo.multiFile.persist).</summary>
    UndoMultiFilePersist: Boolean;
    /// <summary>Größte Größe des gesicherten Protokolls in MB (undo.multiFile.maxSizeMb).</summary>
    UndoMultiFileMaxSizeMb: Integer;
    /// <summary>partial oder abort (undo.multiFile.onConflict).</summary>
    UndoMultiFileOnConflict: string;
    /// <summary>recycleBin, delete oder keep (undo.multiFile.newFiles).</summary>
    UndoMultiFileNewFiles: string;
    /// <summary>Typ des markierten Ausdrucks (#689, hints.expressionType): Kürzel und Tooltip; aus = Kürzel frei,
    /// kein Menüeintrag.</summary>
    ExpressionType: Boolean;
    /// <summary>Modul-Schalter designer.enabled (#1454): Designer-Werkzeuge; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    DesignerEnabled: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginEditorInsightSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

  /// <summary>Plugin-Einstellungen: Navigation, Suche, Gliederung, Peek und Referenzen.</summary>
  TAtlasPluginEditorNavigationSettings = record
    /// <summary>Atlas-Suche ersetzt die IDE-Suche (#878, search.replaceIdeSearch): Strg+F öffnet die Suchleiste
    /// unter dem Editor, F3/Umschalt+F3 springen in der zuletzt benutzten Atlas-Suche; aus = Suchen der IDE wie
    /// bisher. Vorgabe an.</summary>
    SearchReplaceIde: Boolean;
    /// <summary>Treffer der Atlas-Suche im Reiter „Atlas-Suche“ des Fensters Meldungen auflisten (#878,
    /// search.resultsInMessages; Enter bzw. „In Meldungen“ in der Suchleiste). Vorgabe an.</summary>
    SearchResultsInMessages: Boolean;
    /// <summary>Ersetzen-Zeile der Suchleiste und Strg+H (#893, search.replace); aus = keine Ersetzen-Zeile, Strg+H
    /// gehört der IDE. Vorgabe an.</summary>
    SearchReplace: Boolean;
    /// <summary>Höchstzahl festgehaltener Trefferlisten der Atlas-Suche (#2292, search.keptResults; 0 = Festhalten
    /// aus, Vorgabe 5); die älteste fällt weg.</summary>
    SearchKeptResults: Integer;
    /// <summary>„Alle markieren“ in der Suchleiste (#2284, search.selectAll): jeder Treffer wird eine Mehrfachmarke.
    /// Vorgabe an.</summary>
    SearchSelectAll: Boolean;
    /// <summary>Befehl „Weg zwischen Symbolen…“ mit Menü- und Kontextmenüeintrag (#1117, navigation.symbolPath in
    /// settings.json); Vorgabe an.</summary>
    SymbolPath: Boolean;
    /// <summary>Datei und Symbol schnell öffnen (#503, quickOpen.enabled): Fenster mit Präfixen @, #, :.</summary>
    QuickOpen: Boolean;
    /// <summary>Auch die Quellen von RTL/VCL ($(BDS)\source) auflisten (#503, quickOpen.librarySources).</summary>
    QuickOpenLibrary: Boolean;
    /// <summary>Präfix fn( sucht nach Signatur (#2610, quickOpen.signatureSearch); aus ist fn( Suchtext.</summary>
    QuickOpenSignatures: Boolean;
    /// <summary>Navigationsverlauf über Dateien (#504, navHistory.enabled): Sprünge und Bearbeitungsstellen
    /// merken, Zurück/Vor, letzte Bearbeitungsstelle, Liste.</summary>
    NavHistory: Boolean;
    /// <summary>Zurück-/Vor-Taste der Maus blättern im Navigationsverlauf (#1889, navigation.mouseButtons).</summary>
    MouseNavButtons: Boolean;
    /// <summary>Definition und Referenzen einblenden (#505, peek.enabled).</summary>
    Peek: Boolean;
    /// <summary>Höhe des Peek-Fensters in Editorzeilen (#505, peek.heightLines), MinPeekLines bis
    /// MaxPeekLines.</summary>
    PeekHeightLines: Integer;
    /// <summary>Bei Routinen auch die Implementierung zeigen (#505, peek.showImplementation).</summary>
    PeekShowImplementation: Boolean;
    /// <summary>Erschlossene Verwendungen zeigen (#1119, references.inferred in settings.json).</summary>
    ReferencesInferred: Boolean;
    /// <summary>Zugriffsart der Verwendungen (#2994, references.access): Kennzeichen je Zeile und Umschalter
    /// Lesen/Schreiben/Aufrufe im Ergebnisfenster.</summary>
    ReferencesAccess: Boolean;
    /// <summary>Namen in String-Literalen als erschlossene Verwendung (#1119, references.textMatches).</summary>
    ReferencesTextMatches: Boolean;
    /// <summary>Aufrufhierarchie auch als Diagramm (#1122, callHierarchy.diagram).</summary>
    CallHierarchyDiagram: Boolean;
    /// <summary>Befehl „Auswirkungen anzeigen“ mit Menüeinträgen (#1120, navigation.impact in settings.json).</summary>
    Impact: Boolean;
    /// <summary>Vorgabe der Tiefe der Auswirkungsanalyse (#1120, navigation.impactDepth), MinImpactDepth bis
    /// MaxImpactDepth.</summary>
    ImpactDepth: Integer;
    /// <summary>„Woher kommt der Wert?“ und „Wohin geht der Wert?“ im Ergebnisfenster (#690,
    /// navigation.dataFlow).</summary>
    DataFlow: Boolean;
    /// <summary>Größte Tiefe beim Aufklappen (#690, navigation.dataFlow.maxDepth), MinDataFlowDepth bis
    /// MaxDataFlowDepth.</summary>
    DataFlowMaxDepth: Integer;
    /// <summary>Filter „Tests ausblenden“ zu Beginn an (#690, navigation.dataFlow.excludeTests).</summary>
    DataFlowExcludeTests: Boolean;
    /// <summary>Fenster „Gliederung“ (#537, outline.enabled).</summary>
    Outline: Boolean;
    /// <summary>Ordnung der Gliederung (#2580, outline.sort): 'source', 'alphabetical' oder 'calls'; ersetzt
    /// outline.alphabetical (#537).</summary>
    OutlineSort: string;
    /// <summary>Atlas-Gliederung in der Strukturansicht der IDE (#2655, outline.structureView): 'replace',
    /// 'fallback' oder 'off'.</summary>
    OutlineStructureView: string;
    /// <summary>Modul-Schalter search.enabled (#1454): Suche (Atlas-Suche, Unitsuche, Abfragen); aus = die wirksamen
    /// Werte aller Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    SearchEnabled: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginEditorNavigationSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Einstellungen der Gliederung (outline.*) lesen bzw. schreiben.</summary>
    procedure ExchangeOutline(const AIo: TAtlasSettingsExchange);
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

  /// <summary>Plugin-Einstellungen: Minimap, Werkzeugleisten, Statusleiste, Randspalte und Übersichtslineal.</summary>
  TAtlasPluginEditorViewSettings = record
    /// <summary>Atlas-Statusleiste unten am Editor (#1155, editor.statusBar); Hauptschalter. Mit dem Element status
    /// zieht das Atlas-Feld aus der Statuszeile der IDE in die Leiste.</summary>
    EditorStatusBar: Boolean;
    /// <summary>Sichtbare Elemente in Reihenfolge: status, findings, liveCheck, method, durch Komma getrennt (#1155,
    /// editor.statusBar.items); leer = keine.</summary>
    EditorStatusBarItems: string;
    /// <summary>Designer-Leiste im Formular-Designer statt Brotkrumen und Editorleiste (#1442,
    /// editor.designerBar): Komponenten suchen, Nichtvisuelle (Strg+H der IDE), Elternelement, Tab-Reihenfolge,
    /// Ausrichten.</summary>
    EditorDesignerBar: Boolean;
    /// <summary>Taste für „Komponenten suchen“ im Designer (TShortCut, editor.designerBar.searchKey); 0 = keine.
    /// </summary>
    DesignerSearchKey: Integer;
    /// <summary>Auswahlsätze im Designer (#739, designer.selectionSets).</summary>
    DesignerSelectionSets: Boolean;
    /// <summary>Taste „Auswahl speichern …“ als TShortCut, 0 = keine (#739, designer.selectionSets.saveKey).</summary>
    DesignerSelectionSetsSaveKey: Integer;
    /// <summary>Befehl „Im Designer zeigen“ im Code-Editor (#511, designer.showInDesigner).</summary>
    DesignerShowInDesigner: Boolean;
    /// <summary>Taste für „Im Designer zeigen“ als TShortCut, 0 = keine (#511, designer.showInDesigner.key).</summary>
    DesignerShowInDesignerKey: Integer;
    /// <summary>„Verwendungen im Code“ aus dem Designer (#750, designer.usages).</summary>
    DesignerUsages: Boolean;
    /// <summary>Taste im Designer als TShortCut, 0 = keine (#750, designer.usages.key).</summary>
    DesignerUsagesKey: Integer;
    /// <summary>Beschriftung direkt im Designer bearbeiten (#748, designer.inlineCaption).</summary>
    DesignerInlineCaption: Boolean;
    /// <summary>Taste als TShortCut, 0 = keine (#748, designer.inlineCaption.key).</summary>
    DesignerInlineCaptionKey: Integer;
    /// <summary>Schnellleiste über einer Mehrfachauswahl (#735, designer.selectionBar).</summary>
    DesignerSelectionBar: Boolean;
    /// <summary>Taste zum Einblenden im Modus shortcut (#735, designer.selectionBar.key).</summary>
    DesignerSelectionBarKey: Integer;
    /// <summary>Lupe für den Designer (#743, designer.magnifier).</summary>
    DesignerMagnifier: Boolean;
    /// <summary>Taste zum Öffnen und Einfrieren (#743, designer.magnifier.key).</summary>
    DesignerMagnifierKey: Integer;
    /// <summary>Gegenstück rechts neben (right) oder unter (bottom) dem Editor (#2564,
    /// editor.counterpartView.position).</summary>
    CounterpartPosition: string;
    /// <summary>Breite bzw. Höhe des Gegenstücks in Prozent des Editors (#2564, editor.counterpartView.width).
    /// </summary>
    CounterpartWidth: Integer;
    /// <summary>Atlas-Spalte in der Zeilenleiste (#768, editor.gutterColumn).</summary>
    GutterColumn: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginEditorViewSettings; static;
    /// <summary>Raster (#731), Einpacken (#733), Schriften (#741), Gruppen (#744), Beschriftung (#748).</summary>
    procedure SetFormToolDefaults;
    /// <summary>Einstellungen von Formularraster und Einpacken lesen bzw. schreiben.</summary>
    procedure ExchangeFormTools(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Werkzeuge mit eigenem Knopf in der Designer-Leiste (#734 ff.).</summary>
    procedure SetToolDefaults;
    /// <summary>Einstellungen der Werkzeuge mit eigenem Knopf lesen bzw. schreiben.</summary>
    procedure ExchangeTools(const AIo: TAtlasSettingsExchange);
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  System.StrUtils,
  Atlas.Plugin.Settings.OverviewKinds,
  Atlas.Plugin.Settings.StatusBarItems,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.Plugin.UnitProfile.Layout;

const
  /// <summary>Vorgabe von designer.selectionSets.saveKey: Strg+Umschalt+S.</summary>
  cDefaultSelectionSetsSaveKey = cKeyShift + cKeyCtrl + Ord('S');
  /// <summary>Vorgaben in Zeilen: Mindestlänge der Blöcke für Endmarken und Sticky Scroll, höchstens gezeigte
  /// Mitglieder im Hover, Höhe der Einblendung (Peek), Zeilen im Sticky Scroll.</summary>
  cDefaultBlockEndLines = 25;
  cDefaultPeekLines = 15;
  /// <summary>Vorgaben für editor.recursionMarkers.depth und navigation.dataFlow.maxDepth.</summary>
  cDefaultRecursionDepth = 4;
  cDefaultDataFlowDepth = 6;
  /// <summary>Vorgaben für undo.multiFile.depth und undo.multiFile.maxSizeMb.</summary>
  cDefaultUndoDepth = 20;
  cDefaultUndoMaxSizeMb = 50;
  cDefaultCounterpartWidth = 40;

/// <summary>XmlDocExpand lesen; fehlt der Wert, gilt XmlDocFull von vor #770, sonst ADefault.</summary>
function ReadXmlDocExpand(const AStore: TAtlasSettingsIo; const ADefault: string): string;
begin
  Result := AStore.ReadString('XmlDocExpand', '');
  // Vor #770: XmlDocFull übernehmen.
  if Result = '' then
  begin
    case AStore.ReadInteger('XmlDocFull', -1) of
      0:
        Result := 'collapsed';
      1:
        Result := 'expanded';
    else
      Result := ADefault;
    end;
  end;
end;

{ TAtlasPluginEditorTypingSettings }

class function TAtlasPluginEditorTypingSettings.Defaults: TAtlasPluginEditorTypingSettings;
begin
  Result.HoverTooltip := True;
  Result.ReloadExternal := True;
  Result.OpenForEdits := True;
  Result.BlockEndLabels := True;
  Result.BlockEndLabelsMinLines := cDefaultBlockEndLines;
  Result.DimUnusedUses := True;
  Result.HighlightMovableUses := True;
  Result.RecursionMarkers := True;
  Result.RecursionMarkersDepth := cDefaultRecursionDepth;
  Result.InlineDiagnostics := 'errors';
  Result.TrackLines := True;
  Result.GitGutter := True;
  Result.GitGutterBase := 'workingCopy';
  Result.MethodPlacement := 'grouped';
  Result.CompleteStatement := True;
  Result.FormatCode := True;
  Result.MultiCursor := False;
  Result.LinkedEditing := False;
  Result.SmartPaste := 'off';
  Result.MultiCursorBox := True;
  Result.UndoSingleStep := False;
  Result.TemplateScripts := True;
  Result.UnitTab := True;
  Result.UnitTabSections := TAtlasUnitProfileLayout.cAllSections;
end;

procedure TAtlasPluginEditorTypingSettings.Normalize;
begin
  BlockEndLabelsMinLines := EnsureRange(BlockEndLabelsMinLines, cMinBlockEndLines, cMaxBlockEndLines);
  RecursionMarkersDepth := EnsureRange(RecursionMarkersDepth, cMinRecursionDepth, cMaxRecursionDepth);
  MethodPlacement := Choice(MethodPlacement, cAtlasMethodPlacements);
  SmartPaste := Choice(SmartPaste, ['off', 'uses', 'indent', 'both']);
  InlineDiagnostics := Choice(InlineDiagnostics, ['errors', 'off', 'errorsAndWarnings', 'all']);
  UnitTabSections := TAtlasUnitProfileLayout.Normalize(UnitTabSections);
end;

procedure TAtlasPluginEditorTypingSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('HoverTooltip', HoverTooltip);
  AIo.Flag('ReloadExternal', ReloadExternal);
  AIo.Flag('OpenForEdits', OpenForEdits);
  AIo.Flag('BlockEndLabels', BlockEndLabels);
  AIo.Number('BlockEndLabelsMinLines', BlockEndLabelsMinLines);
  AIo.Flag('DimUnusedUses', DimUnusedUses);
  AIo.Flag('HighlightMovableUses', HighlightMovableUses);
  AIo.Flag('RecursionMarkers', RecursionMarkers);
  AIo.Number('RecursionMarkersDepth', RecursionMarkersDepth);
  AIo.Text('InlineDiagnostics', InlineDiagnostics);
  AIo.Flag('TrackLines', TrackLines);
  AIo.Flag('GitGutter', GitGutter);
  AIo.Text('GitGutterBase', GitGutterBase);
  AIo.Text('MethodPlacement', MethodPlacement);
  AIo.Flag('CompleteStatement', CompleteStatement);
  AIo.Flag('FormatCode', FormatCode);
  AIo.Flag('MultiCursor', MultiCursor);
  AIo.Flag('LinkedEditing', LinkedEditing);
  AIo.Text('SmartPaste', SmartPaste);
  AIo.Flag('MultiCursorBox', MultiCursorBox);
  AIo.Flag('UndoSingleStep', UndoSingleStep);
  AIo.Flag('TemplateScripts', TemplateScripts);
  AIo.Flag('UnitTab', UnitTab);
  AIo.Text('UnitTabSections', UnitTabSections);
end;

{ TAtlasPluginEditorInsightSettings }

class function TAtlasPluginEditorInsightSettings.Defaults: TAtlasPluginEditorInsightSettings;
begin
  Result.InlayHints := False;
  Result.InlayTypeHints := True;
  Result.InlayDefineHints := True;
  Result.InlayCharHints := True;
  Result.InlayMethodHints := True;
  Result.Notes := True;
  Result.Problems := True;
  Result.HoverExplainAtLocation := True;
  Result.ProblemsStatusCounter := True;
  Result.ProblemsHideWhileDebugging := True;
  Result.CodeLensMetrics := True;
  Result.Metrics := True;
  Result.TestCoverage := True;
  Result.ProblemsNewCodeBase := 'branch';
  Result.ProblemsNewCodeDays := cDefaultNewCodeDays;
  Result.MetricsReport := True;
  Result.DfmPropertyRules := True;
  Result.XmlDocExpand := 'last';
  Result.XmlDocMaxLines := 0;
  Result.UndoMultiFile := True;
  Result.UndoMultiFileDepth := cDefaultUndoDepth;
  Result.UndoMultiFilePersist := True;
  Result.UndoMultiFileMaxSizeMb := cDefaultUndoMaxSizeMb;
  Result.UndoMultiFileOnConflict := 'partial';
  Result.UndoMultiFileNewFiles := 'recycleBin';
  Result.ExpressionType := True;
  Result.DesignerEnabled := True;
end;

procedure TAtlasPluginEditorInsightSettings.Normalize;
begin
  XmlDocMaxLines := EnsureRange(XmlDocMaxLines, 0, cMaxXmlDocLines);
  XmlDocExpand := Choice(XmlDocExpand, ['last', 'collapsed', 'expanded']);
  ProblemsNewCodeBase := Choice(ProblemsNewCodeBase, ['branch', 'uncommitted', 'days']);
  ProblemsNewCodeDays := EnsureRange(ProblemsNewCodeDays, cMinNewCodeDays, cMaxNewCodeDays);
  UndoMultiFileDepth := EnsureRange(UndoMultiFileDepth, cMinUndoDepth, cMaxUndoDepth);
  UndoMultiFileMaxSizeMb := EnsureRange(UndoMultiFileMaxSizeMb, cMinUndoMaxSizeMb, cMaxUndoMaxSizeMb);
  if SameText(Trim(UndoMultiFileOnConflict), 'abort') then
  begin
    UndoMultiFileOnConflict := 'abort';
  end
  else
  begin
    UndoMultiFileOnConflict := 'partial';
  end;
  if SameText(Trim(UndoMultiFileNewFiles), 'delete') then
  begin
    UndoMultiFileNewFiles := 'delete';
  end
  else if SameText(Trim(UndoMultiFileNewFiles), 'keep') then
  begin
    UndoMultiFileNewFiles := 'keep';
  end
  else
  begin
    UndoMultiFileNewFiles := 'recycleBin';
  end;
end;

procedure TAtlasPluginEditorInsightSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('InlayHints', InlayHints);
  AIo.Flag('InlayTypeHints', InlayTypeHints);
  AIo.Flag('InlayDefineHints', InlayDefineHints);
  AIo.Flag('InlayCharHints', InlayCharHints);
  AIo.Flag('InlayMethodHints', InlayMethodHints);
  AIo.Flag('Notes', Notes);
  AIo.Flag('Problems', Problems);
  AIo.Flag('HoverExplainAtLocation', HoverExplainAtLocation);
  AIo.Flag('ProblemsStatusCounter', ProblemsStatusCounter);
  AIo.Flag('ProblemsHideWhileDebugging', ProblemsHideWhileDebugging);
  AIo.Flag('CodeLensMetrics', CodeLensMetrics);
  AIo.Flag('Metrics', Metrics);
  AIo.Flag('TestCoverage', TestCoverage);
  AIo.Text('ProblemsNewCodeBase', ProblemsNewCodeBase);
  AIo.Number('ProblemsNewCodeDays', ProblemsNewCodeDays);
  AIo.Flag('MetricsReport', MetricsReport);
  AIo.Flag('DfmPropertyRules', DfmPropertyRules);
  if AIo.Writing then
  begin
    AIo.Text('XmlDocExpand', XmlDocExpand);
  end
  else
  begin
    XmlDocExpand := ReadXmlDocExpand(AIo.Store, XmlDocExpand);
  end;
  AIo.Number('XmlDocMaxLines', XmlDocMaxLines);
  AIo.Flag('UndoMultiFile', UndoMultiFile);
  AIo.Number('UndoMultiFileDepth', UndoMultiFileDepth);
  AIo.Flag('UndoMultiFilePersist', UndoMultiFilePersist);
  AIo.Number('UndoMultiFileMaxSizeMb', UndoMultiFileMaxSizeMb);
  AIo.Text('UndoMultiFileOnConflict', UndoMultiFileOnConflict);
  AIo.Text('UndoMultiFileNewFiles', UndoMultiFileNewFiles);
  AIo.Flag('ExpressionType', ExpressionType);
  AIo.Flag('DesignerEnabled', DesignerEnabled);
end;

{ TAtlasPluginEditorNavigationSettings }

class function TAtlasPluginEditorNavigationSettings.Defaults: TAtlasPluginEditorNavigationSettings;
begin
  Result.SearchReplaceIde := True;
  Result.SearchResultsInMessages := True;
  Result.SearchReplace := True;
  Result.SearchKeptResults := cDefaultSearchKeptResults;
  Result.SearchSelectAll := True;
  Result.SymbolPath := True;
  Result.QuickOpen := True;
  Result.QuickOpenLibrary := False;
  Result.QuickOpenSignatures := True;
  Result.NavHistory := True;
  Result.MouseNavButtons := True;
  Result.Peek := True;
  Result.PeekHeightLines := cDefaultPeekLines;
  Result.PeekShowImplementation := True;
  Result.ReferencesInferred := True;
  Result.ReferencesAccess := True;
  Result.ReferencesTextMatches := False;
  Result.CallHierarchyDiagram := True;
  Result.Impact := True;
  Result.ImpactDepth := 2;
  Result.DataFlow := True;
  Result.DataFlowMaxDepth := cDefaultDataFlowDepth;
  Result.DataFlowExcludeTests := False;
  Result.Outline := True;
  Result.OutlineSort := 'source';
  Result.OutlineStructureView := 'fallback';
  Result.SearchEnabled := True;
end;

procedure TAtlasPluginEditorNavigationSettings.Normalize;
begin
  PeekHeightLines := EnsureRange(PeekHeightLines, cMinPeekLines, cMaxPeekLines);
  ImpactDepth := EnsureRange(ImpactDepth, cMinImpactDepth, cMaxImpactDepth);
  DataFlowMaxDepth := EnsureRange(DataFlowMaxDepth, cMinDataFlowDepth, cMaxDataFlowDepth);
  if not MatchText(OutlineSort, ['source', 'alphabetical', 'calls']) then
  begin
    OutlineSort := 'source';
  end;
  if not MatchText(OutlineStructureView, ['replace', 'fallback', 'off']) then
  begin
    OutlineStructureView := 'fallback';
  end;
  SearchKeptResults := EnsureRange(SearchKeptResults, 0, cMaxSearchKeptResults);
end;

procedure TAtlasPluginEditorNavigationSettings.ExchangeOutline(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('Outline', Outline);
  // Vor outline.sort: outline.alphabetical (#537) übernehmen, an = alphabetisch, aus = Quelltext.
  if not AIo.Writing and (AIo.Store.ReadString('OutlineSort', '') = '') then
  begin
    OutlineSort := 'source';
    if AIo.Store.ReadInteger('OutlineAlphabetical', 0) <> 0 then
    begin
      OutlineSort := 'alphabetical';
    end;
  end
  else
  begin
    AIo.Text('OutlineSort', OutlineSort);
  end;
  AIo.Text('OutlineStructureView', OutlineStructureView);
end;

procedure TAtlasPluginEditorNavigationSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('SearchReplaceIde', SearchReplaceIde);
  AIo.Flag('SearchResultsInMessages', SearchResultsInMessages);
  AIo.Flag('SearchReplace', SearchReplace);
  AIo.Number('SearchKeptResults', SearchKeptResults);
  AIo.Flag('SearchSelectAll', SearchSelectAll);
  AIo.Flag('SymbolPath', SymbolPath);
  AIo.Flag('QuickOpen', QuickOpen);
  AIo.Flag('QuickOpenLibrary', QuickOpenLibrary);
  AIo.Flag('QuickOpenSignatures', QuickOpenSignatures);
  AIo.Flag('NavHistory', NavHistory);
  AIo.Flag('MouseNavButtons', MouseNavButtons);
  AIo.Flag('Peek', Peek);
  AIo.Number('PeekHeightLines', PeekHeightLines);
  AIo.Flag('PeekShowImplementation', PeekShowImplementation);
  AIo.Flag('ReferencesInferred', ReferencesInferred);
  AIo.Flag('ReferencesAccess', ReferencesAccess);
  AIo.Flag('ReferencesTextMatches', ReferencesTextMatches);
  AIo.Flag('CallHierarchyDiagram', CallHierarchyDiagram);
  AIo.Flag('Impact', Impact);
  AIo.Number('ImpactDepth', ImpactDepth);
  AIo.Flag('DataFlow', DataFlow);
  AIo.Number('DataFlowMaxDepth', DataFlowMaxDepth);
  AIo.Flag('DataFlowExcludeTests', DataFlowExcludeTests);
  ExchangeOutline(AIo);
  AIo.Flag('SearchEnabled', SearchEnabled);
end;

{ TAtlasPluginEditorViewSettings }

class function TAtlasPluginEditorViewSettings.Defaults: TAtlasPluginEditorViewSettings;
begin
  Result.EditorStatusBar := True;
  Result.EditorStatusBarItems := TAtlasStatusBarItems.DefaultText;
  Result.EditorDesignerBar := True;
  // Alt+^ (VK_OEM_5 mit Alt).
  Result.DesignerSearchKey := cKeyAlt + cKeyOem5;
  Result.DesignerSelectionSets := True;
  // Strg+Umschalt+S.
  Result.DesignerSelectionSetsSaveKey := cDefaultSelectionSetsSaveKey;
  Result.DesignerShowInDesigner := True;
  // Umschalt+F12 (in der IDE „Formulare anzeigen“).
  Result.DesignerShowInDesignerKey := cDefaultShowInDesignerKey;
  Result.DesignerUsages := True;
  Result.DesignerUsagesKey := cDefaultUsagesKey;
  Result.SetFormToolDefaults;
  Result.SetToolDefaults;
  // 2: 4 Pixel je Zeile, Zeichen lesbar wie in VS Code (bei 1 kaum erkennbar).
  Result.CounterpartPosition := 'right';
  Result.CounterpartWidth := cDefaultCounterpartWidth;
  Result.GutterColumn := True;
end;

procedure TAtlasPluginEditorViewSettings.SetFormToolDefaults;
begin
  DesignerInlineCaption := True;
  DesignerInlineCaptionKey := cInlineCaptionKey;
end;

procedure TAtlasPluginEditorViewSettings.ExchangeFormTools(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DesignerInlineCaption', DesignerInlineCaption);
  AIo.Number('DesignerInlineCaptionKey', DesignerInlineCaptionKey);
end;

procedure TAtlasPluginEditorViewSettings.SetToolDefaults;
begin
  DesignerSelectionBar := True;
  // Strg+Umschalt+Leer.
  DesignerSelectionBarKey := cKeyShift + cKeyCtrl + cKeySpace;
  DesignerMagnifier := True;
  // Strg+Alt+L.
  DesignerMagnifierKey := cKeyCtrl + cKeyAlt + Ord('L');
end;

procedure TAtlasPluginEditorViewSettings.ExchangeTools(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DesignerSelectionBar', DesignerSelectionBar);
  AIo.Number('DesignerSelectionBarKey', DesignerSelectionBarKey);
  AIo.Flag('DesignerMagnifier', DesignerMagnifier);
  AIo.Number('DesignerMagnifierKey', DesignerMagnifierKey);
end;

procedure TAtlasPluginEditorViewSettings.Normalize;
begin
  CounterpartPosition := Choice(CounterpartPosition, ['right', 'bottom']);
  CounterpartWidth := EnsureRange(CounterpartWidth, cMinCounterpartWidth, cMaxCounterpartWidth);
  EditorStatusBarItems := TAtlasStatusBarItems.Normalize(EditorStatusBarItems);
  DesignerSearchKey := EnsureRange(DesignerSearchKey, 0, $FFFF);
  DesignerInlineCaptionKey := EnsureRange(DesignerInlineCaptionKey, 0, $FFFF);
  DesignerSelectionSetsSaveKey := EnsureRange(DesignerSelectionSetsSaveKey, 0, $FFFF);
  DesignerShowInDesignerKey := EnsureRange(DesignerShowInDesignerKey, 0, $FFFF);
  DesignerUsagesKey := EnsureRange(DesignerUsagesKey, 0, $FFFF);
  DesignerSelectionBarKey := EnsureRange(DesignerSelectionBarKey, 0, $FFFF);
  DesignerMagnifierKey := EnsureRange(DesignerMagnifierKey, 0, $FFFF);
end;

procedure TAtlasPluginEditorViewSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('EditorStatusBar', EditorStatusBar);
  AIo.Text('EditorStatusBarItems', EditorStatusBarItems);
  AIo.Flag('EditorDesignerBar', EditorDesignerBar);
  AIo.Number('DesignerSearchKey', DesignerSearchKey);
  AIo.Flag('DesignerSelectionSets', DesignerSelectionSets);
  AIo.Number('DesignerSelectionSetsSaveKey', DesignerSelectionSetsSaveKey);
  AIo.Flag('DesignerShowInDesigner', DesignerShowInDesigner);
  AIo.Number('DesignerShowInDesignerKey', DesignerShowInDesignerKey);
  AIo.Flag('DesignerUsages', DesignerUsages);
  AIo.Number('DesignerUsagesKey', DesignerUsagesKey);
  ExchangeFormTools(AIo);
  ExchangeTools(AIo);
  AIo.Text('CounterpartPosition', CounterpartPosition);
  AIo.Number('CounterpartWidth', CounterpartWidth);
  AIo.Flag('GutterColumn', GutterColumn);
end;

end.
