/// <summary>Einstellungen des Designers (designer.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema. Was auch Base liest
/// (Schnellschalter, Tasten), bleibt in Atlas.Plugin.Settings.Values.Editor.
/// </remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen des Designers.</summary>
  TAtlasDesignerValues = record
    /// <summary>Fenster „Komponenten suchen“: DesignerSearchWindow (groß mit Vorschau) oder DesignerSearchPopup
    /// (klein wie Strg+P), editor.designerBar.searchStyle.</summary>
    DesignerSearchStyle: string;
    /// <summary>„Komponenten suchen“ auch unscharf: Zeichen in ihrer Reihenfolge (#539, designer.fuzzySearch).
    /// </summary>
    DesignerFuzzySearch: Boolean;
    /// <summary>Tab-Reihenfolge neu vergeben: Reihenfolge klicken, nach Lesereihenfolge sortieren (#603,
    /// editor.designerBar.tabOrderClick).</summary>
    DesignerTabOrderClick: Boolean;
    /// <summary>Tab-Reihenfolge beim ersten Zeigen eines Formulars einblenden (#603, designer.tabOrderOverlay).
    /// </summary>
    DesignerTabOrderOverlay: Boolean;
    /// <summary>Verschachtelte Tab-Reihenfolge als Pfad „2.1“ (#603, designer.tabOrderPaths).</summary>
    DesignerTabOrderPaths: Boolean;
    /// <summary>Tab-Reihenfolge je Container farbig mit Rahmen statt langer Pfade (designer.tabOrderColors).
    /// </summary>
    DesignerTabOrderColors: Boolean;
    /// <summary>Knopf „Ausrichten“ mit Menü (experimentell, editor.designerBar.align).</summary>
    DesignerAlign: Boolean;
    /// <summary>Menü „Gleiche auswählen“ in der Designer-Leiste (#738, designer.selectSimilar).</summary>
    DesignerSelectSimilar: Boolean;
    /// <summary>Eintrag „Gleiche Klasse und Nachfahren“ (#738, designer.selectSimilar.includeDescendants).</summary>
    DesignerSelectDescendants: Boolean;
    /// <summary>Bereich: cDesignerScopeForm oder cDesignerScopeParent (#738, designer.selectSimilar.scope).
    /// </summary>
    DesignerSelectScope: string;
    /// <summary>Strg+Umschalt+1…9 für die ersten neun Sätze (#739, designer.selectionSets.shortcuts).</summary>
    DesignerSelectionSetsShortcuts: Boolean;
    /// <summary>Ablage: cDesignerSetsLocal oder cDesignerSetsShared (#739, designer.selectionSets.storage).</summary>
    DesignerSelectionSetsStorage: string;
    /// <summary>Eigenschaften in Formularen suchen (#524, designer.propertySearch).</summary>
    DesignerPropertySearch: Boolean;
    /// <summary>Zähler der Verwendungen im Atlas-Statusfeld (#750, designer.usages.statusCount).</summary>
    DesignerUsagesStatusCount: Boolean;
    /// <summary>Suchbereich: cDesignerUsagesUnit, …Project, …Group (#750, designer.usages.scope).</summary>
    DesignerUsagesScope: string;
    /// <summary>Räumliche Navigation mit Alt+Pfeil (#745, designer.spatialNavigation).</summary>
    DesignerSpatialNavigation: Boolean;
    /// <summary>Am Rand in benachbarte Container weiter (#745, designer.spatialNavigation.crossContainers).
    /// </summary>
    DesignerSpatialCrossContainers: Boolean;
    /// <summary>Maßlinien beim Verschieben und bei Größenänderung (#605, designer.measureDistances).</summary>
    DesignerMeasureDistances: Boolean;
    /// <summary>Maße mit Alt zur Komponente unter der Maus (#605, designer.measureAltKey).</summary>
    DesignerMeasureAltKey: Boolean;
    /// <summary>Knopf „Größe ausprobieren“ (#606, designer.resizePreview).</summary>
    DesignerResizePreview: Boolean;
    /// <summary>Schnellwerte „1366x768, 1920x1080“ (#606, designer.resizePreviewSizes).</summary>
    DesignerResizePreviewSizes: string;
    /// <summary>Nadeln für Anchors, Flächen für Align (#606, designer.resizePreviewShowAnchors).</summary>
    DesignerResizePreviewShowAnchors: Boolean;
    /// <summary>Knopf „Skalierung und Texte“ (#607, designer.scalePreview).</summary>
    DesignerScalePreview: Boolean;
    /// <summary>Angebotene Skalierungen „100, 125, 150, 175, 200“ (#607, designer.scalePreviewLevels).</summary>
    DesignerScalePreviewLevels: string;
    /// <summary>Angebotene Bildschirme „1366x768, 1920x1080“ (#607, designer.scalePreviewScreens).</summary>
    DesignerScalePreviewScreens: string;
    /// <summary>Verlängerung bei „Lange Texte“ in Prozent (#607, designer.longTextFactor).</summary>
    DesignerLongTextFactor: Integer;
    /// <summary>Knopf „Sprechende Namen“ (#608, designer.nameSuggest).</summary>
    DesignerNameSuggest: Boolean;
    /// <summary>Quellen und Reihenfolge „caption, label, handler, dataField“ (#608, designer.nameSuggestSources).
    /// </summary>
    DesignerNameSuggestSources: string;
    /// <summary>Umlaute „replace“ oder „remove“ (#608, designer.nameSuggestUmlauts).</summary>
    DesignerNameSuggestUmlauts: string;
    /// <summary>Handler mit Standardnamen mit umbenennen (#608, designer.nameSuggestRenameHandlers).</summary>
    DesignerNameSuggestRenameHandlers: Boolean;
    /// <summary>Eigene Präfixe „TKlasse=präfix“ vor der eingebauten Tabelle (#608, designer.nameSuggestPrefixes).
    /// </summary>
    DesignerNameSuggestPrefixes: string;
    /// <summary>Knopf „Atlas-Struktur“ mit andockbarem Fenster (#609, designer.structure).</summary>
    DesignerStructure: Boolean;
    /// <summary>Symbole nichtvisueller Komponenten auf der Formularfläche ausblenden, solange das Fenster offen ist
    /// (#609, designer.structureHideOnForm).</summary>
    DesignerStructureHideOnForm: Boolean;
    DesignerStructureReparent: Boolean;
    /// <summary>Knopf „Datenbindung“ mit der Brotkrumenleiste unter dem Designer (#610, designer.dataBindings).
    /// </summary>
    DesignerDataBindings: Boolean;
    /// <summary>Knopf „In Frame auslagern“ (#611, designer.extractFrame).</summary>
    DesignerExtractFrame: Boolean;
    /// <summary>Knopf „Ereignis-Karte“ (#612, designer.eventMap).</summary>
    DesignerEventMap: Boolean;
    /// <summary>Im Formular-Designer eigenes Desktop-Layout laden (#2079, designer.layout).</summary>
    DesignerLayout: Boolean;
    /// <summary>Name des Layouts für den Designer, wie im Desktop-Auswahlfeld der IDE (#2079,
    /// designer.layout.name).</summary>
    DesignerLayoutName: string;
    /// <summary>Zurück im Code: cDesignerLayoutPrevious oder cDesignerLayoutDefault (#2079,
    /// designer.layout.returnTo).</summary>
    DesignerLayoutReturnTo: string;
    /// <summary>Während einer Debug-Sitzung nicht umschalten (#2079, designer.layout.skipWhileDebugging).</summary>
    DesignerLayoutSkipWhileDebugging: Boolean;
    /// <summary>Befehl „Breite nach Text“ (#730, designer.fitToText).</summary>
    DesignerFitToText: Boolean;
    /// <summary>Mindestbreite bei 96 dpi (#730, designer.fitToText.minWidth).</summary>
    DesignerFitToTextMinWidth: Integer;
    /// <summary>Innenabstand links und rechts zusammen (#730, designer.fitToText.padding).</summary>
    DesignerFitToTextPadding: Integer;
    /// <summary>Textquellen caption, text, items durch Komma (#730, designer.fitToText.sources).</summary>
    DesignerFitToTextSources: string;
    /// <summary>Befehl „Knopfleiste anordnen“ (#732, designer.buttonBar).</summary>
    DesignerButtonBar: Boolean;
    /// <summary>Reihenfolge der Rollen (#732, designer.buttonBar.order).</summary>
    DesignerButtonBarOrder: string;
    /// <summary>Lage: cButtonBarBottomRight … (#732, designer.buttonBar.position).</summary>
    DesignerButtonBarPosition: string;
    /// <summary>Abstand zwischen den Knöpfen (#732, designer.buttonBar.gap).</summary>
    DesignerButtonBarGap: Integer;
    /// <summary>Abstand zum Rand (#732, designer.buttonBar.margin).</summary>
    DesignerButtonBarMargin: Integer;
    /// <summary>Default, Cancel und ModalResult setzen (#732, designer.buttonBar.setModalResult).</summary>
    DesignerButtonBarSetModalResult: Boolean;
    /// <summary>Eigene Begriffe „ok=Weiter|Los; cancel=Zurück“ (#732, designer.buttonBar.roles).</summary>
    DesignerButtonBarRoles: string;
    /// <summary>Befehl „In Reihe duplizieren“ (#736, designer.duplicateRow).</summary>
    DesignerDuplicateRow: Boolean;
    /// <summary>Ereignis-Handler der Kopien teilen (#736, designer.duplicateRow.shareEvents).</summary>
    DesignerDuplicateRowShareEvents: Boolean;
    /// <summary>Abstand ohne erkannten Nachbarn (#736, designer.duplicateRow.defaultGap).</summary>
    DesignerDuplicateRowDefaultGap: Integer;
    /// <summary>Befehle „Platz einfügen/entfernen“ (#740, designer.insertSpace).</summary>
    DesignerInsertSpace: Boolean;
    /// <summary>Parent und Formular mitwachsen lassen (#740, designer.insertSpace.growParent).</summary>
    DesignerInsertSpaceGrowParent: Boolean;
    /// <summary>Befehl „An Inhalt anpassen“ (#742, designer.fitContainer).</summary>
    DesignerFitContainer: Boolean;
    /// <summary>Innenrand rechts und unten (#742, designer.fitContainer.padding).</summary>
    DesignerFitContainerPadding: Integer;
    /// <summary>Kinder nach links oben rücken (#742, designer.fitContainer.alignTopLeft).</summary>
    DesignerFitContainerAlignTopLeft: Boolean;
    /// <summary>Fast bündige Kanten (#746, designer.nearAlignment).</summary>
    DesignerNearAlignment: Boolean;
    /// <summary>Höchster Versatz in Pixeln, der als fast bündig gilt (#746,
    /// designer.nearAlignment.tolerance).</summary>
    DesignerNearAlignmentTolerance: Integer;
    /// <summary>Auch Textgrundlinien vergleichen (#746, designer.nearAlignment.baseline).</summary>
    DesignerNearAlignmentBaseline: Boolean;
    /// <summary>Klassen, die nicht verglichen werden (#746, designer.nearAlignment.ignoreClasses).</summary>
    DesignerNearAlignmentIgnoreClasses: string;
    /// <summary>Standardgrößen je Klasse (#747, designer.defaultSizes).</summary>
    DesignerDefaultSizes: Boolean;
    /// <summary>Tabelle „Klasse=Breite,Höhe; …“ (#747, designer.defaultSizes.table).</summary>
    DesignerDefaultSizesTable: string;
    /// <summary>Beim Ablegen neuer Komponenten anwenden (#747, designer.defaultSizes.applyOnInsert).</summary>
    DesignerDefaultSizesApplyOnInsert: Boolean;
    /// <summary>Befehl „Abweichungen anzeigen“ (#747, designer.defaultSizes.markDeviations).</summary>
    DesignerDefaultSizesMarkDeviations: Boolean;
    /// <summary>Ebenen schrittweise ordnen (#749, designer.zOrder).</summary>
    DesignerZOrder: Boolean;
    /// <summary>Strg+Bild auf/ab im Designer (#749, designer.zOrder.shortcuts).</summary>
    DesignerZOrderShortcuts: Boolean;
    /// <summary>Container-Vorfahren im Stapel (#749, designer.zOrder.includeParents).</summary>
    DesignerZOrderIncludeParents: Boolean;
    /// <summary>Format-Pinsel (#726, designer.propertyPainter).</summary>
    DesignerPropertyPainter: Boolean;
    /// <summary>Vorausgewählte Gruppen (#726, designer.propertyPainter.defaultGroups).</summary>
    DesignerPropertyPainterDefaultGroups: string;
    /// <summary>Häkchen je Quellklasse merken (#726, designer.propertyPainter.rememberPerClass).</summary>
    DesignerPropertyPainterRememberPerClass: Boolean;
    /// <summary>Anchors vorschlagen (#727, designer.suggestAnchors).</summary>
    DesignerSuggestAnchors: Boolean;
    /// <summary>Abstand, bis zu dem eine Komponente am Rand liegt (#727,
    /// designer.suggestAnchors.edgeDistance).</summary>
    DesignerSuggestAnchorsEdgeDistance: Integer;
    /// <summary>Gesetzte Anchors nicht überschreiben (#727, designer.suggestAnchors.keepExisting).</summary>
    DesignerSuggestAnchorsKeepExisting: Boolean;
    /// <summary>Füllende Klassen mit allen vier Anchors (#727, designer.suggestAnchors.fillClasses).</summary>
    DesignerSuggestAnchorsFillClasses: string;
    /// <summary>Texte des Formulars als Tabelle (#728, designer.textTable).</summary>
    DesignerTextTable: Boolean;
    /// <summary>Aktive Hinweise der Texttabelle (#728, designer.textTable.checks).</summary>
    DesignerTextTableChecks: string;
    /// <summary>Eigene Synonymgruppen (#728, designer.textTable.synonyms).</summary>
    DesignerTextTableSynonyms: string;
    /// <summary>Nicht erfasste Eigenschaften (#728, designer.textTable.excludeProperties).</summary>
    DesignerTextTableExcludeProperties: string;
    /// <summary>Label und Eingabefeld als Paar (#729, designer.labelPairs).</summary>
    DesignerLabelPairs: Boolean;
    /// <summary>Label auf die Textgrundlinie des Felds rücken (#729, designer.labelPairs.baseline).</summary>
    DesignerLabelPairsBaseline: Boolean;
    /// <summary>Leeres FocusControl auf das Feld setzen (#729, designer.labelPairs.focusControl).</summary>
    DesignerLabelPairsFocusControl: Boolean;
    /// <summary>Label mit dem Feld verschieben (#729, designer.labelPairs.moveTogether).</summary>
    DesignerLabelPairsMoveTogether: Boolean;
    /// <summary>Größter Abstand für ein Paar (#729, designer.labelPairs.pairDistance).</summary>
    DesignerLabelPairsPairDistance: Integer;
    /// <summary>Lage neuer Labels: cLabelLeft oder cLabelAbove (#729, designer.labelPairs.newLabelPosition).</summary>
    DesignerLabelPairsNewLabelPosition: string;
    /// <summary>Abkürzungen in eigener Schreibweise (#729, designer.labelPairs.abbreviations).</summary>
    DesignerLabelPairsAbbreviations: string;
    /// <summary>Als Formularraster anordnen (#731, designer.arrangeForm).</summary>
    DesignerArrangeForm: Boolean;
    /// <summary>Abstand zwischen den Zeilen (#731, designer.arrangeForm.rowGap).</summary>
    DesignerArrangeFormRowGap: Integer;
    /// <summary>Abstand zwischen Label und Feld (#731, designer.arrangeForm.labelGap).</summary>
    DesignerArrangeFormLabelGap: Integer;
    /// <summary>Lage der Labels: cGridLabelLeft … (#731, designer.arrangeForm.labelAlign).</summary>
    DesignerArrangeFormLabelAlign: string;
    /// <summary>Einzelne Felder gleich breit (#731, designer.arrangeForm.equalFieldWidth).</summary>
    DesignerArrangeFormEqualFieldWidth: Boolean;
    /// <summary>Zwei Paare je Zeile (#731, designer.arrangeForm.twoPerRow).</summary>
    DesignerArrangeFormTwoPerRow: Boolean;
    /// <summary>TabOrder nach dem Anordnen setzen (#731, designer.arrangeForm.setTabOrder).</summary>
    DesignerArrangeFormSetTabOrder: Boolean;
    /// <summary>Einpacken in Container und Container auflösen (#733, designer.wrapInContainer).</summary>
    DesignerWrapInContainer: Boolean;
    /// <summary>Innenrand des neuen Containers (#733, designer.wrapInContainer.padding).</summary>
    DesignerWrapInContainerPadding: Integer;
    /// <summary>Vorgabeklasse im Menü (#733, designer.wrapInContainer.defaultClass).</summary>
    DesignerWrapInContainerDefaultClass: string;
    /// <summary>Eigene Containerklassen, Komma-Liste (#733, designer.wrapInContainer.classes).</summary>
    DesignerWrapInContainerClasses: string;
    /// <summary>Schriften und Farben vereinheitlichen (#741, designer.fontsColors).</summary>
    DesignerFontsColors: Boolean;
    /// <summary>Beim Ersetzen wieder ParentFont/ParentColor setzen (#741,
    /// designer.fontsColors.restoreParent).</summary>
    DesignerFontsColorsRestoreParent: Boolean;
    /// <summary>Nicht aufgeführte Farben, Komma-Liste (#741, designer.fontsColors.ignoreColors).</summary>
    DesignerFontsColorsIgnoreColors: string;
    /// <summary>Gruppen ohne Container (#744, designer.groups).</summary>
    DesignerGroups: Boolean;
    /// <summary>Einzelnes Mitglied: cDesignerGroupsAltClick oder ...DoubleClick (#744,
    /// designer.groups.memberClick).</summary>
    DesignerGroupsMemberClick: string;
    /// <summary>Ablage: cDesignerSetsLocal oder cDesignerSetsShared (#744, designer.groups.storage).</summary>
    DesignerGroupsStorage: string;
    /// <summary>Langsamer Doppelklick öffnet die Bearbeitung (#748, designer.inlineCaption.slowDoubleClick).</summary>
    DesignerInlineCaptionSlowDoubleClick: Boolean;
    /// <summary>Breite nach dem Übernehmen anpassen (#748, designer.inlineCaption.autoWidth).</summary>
    DesignerInlineCaptionAutoWidth: Boolean;
    /// <summary>Eigene Zuordnung Klasse=Eigenschaft (#748, designer.inlineCaption.properties).</summary>
    DesignerInlineCaptionProperties: string;
    /// <summary>Abstandsgriffe bei Mehrfachauswahl (#734, designer.gapHandles).</summary>
    DesignerGapHandles: Boolean;
    /// <summary>Rastwerte beim Ziehen, durch Komma getrennt (#734, designer.gapHandles.snapValues).</summary>
    DesignerGapHandlesSnapValues: string;
    /// <summary>Fester Punkt: cGapAnchorCenter, cGapAnchorFirst oder cGapAnchorLast (#734,
    /// designer.gapHandles.anchor).</summary>
    DesignerGapHandlesAnchor: string;
    /// <summary>Gemeinsame Größengriffe bei Mehrfachauswahl (#737, designer.multiResize).</summary>
    DesignerMultiResize: Boolean;
    /// <summary>cResizeModeDelta oder cResizeModeAlign (#737, designer.multiResize.mode).</summary>
    DesignerMultiResizeMode: string;
    /// <summary>Eigene Griffe auch links und oben (#737, designer.multiResize.leftTopHandles).</summary>
    DesignerMultiResizeLeftTopHandles: Boolean;
    /// <summary>cSelectionBarAuto oder cSelectionBarShortcut (#735, designer.selectionBar.mode).</summary>
    DesignerSelectionBarMode: string;
    /// <summary>Verzögerung bis zum Einblenden in ms (#735, designer.selectionBar.delayMs).</summary>
    DesignerSelectionBarDelayMs: Integer;
    /// <summary>Knöpfe und Reihenfolge (#735, designer.selectionBar.items).</summary>
    DesignerSelectionBarItems: string;
    /// <summary>Vergrößerung beim Öffnen: 2, 4 oder 8 (#743, designer.magnifier.zoom).</summary>
    DesignerMagnifierZoom: Integer;
    /// <summary>Pixelraster ab 4× (#743, designer.magnifier.grid).</summary>
    DesignerMagnifierGrid: Boolean;
    /// <summary>Kanten der Auswahl und Nachbarn einzeichnen (#743, designer.magnifier.edges).</summary>
    DesignerMagnifierEdges: Boolean;
    /// <summary>Rückgängig im Designer über Formular-Stände (#1887, designer.undo, experimentell).</summary>
    DesignerUndo: Boolean;
    /// <summary>Höchstzahl der Schritte je Formular (#1887, designer.undoSteps).</summary>
    DesignerUndoSteps: Integer;
  end;

  /// <summary>Zugang zu TAtlasDesignerValues.</summary>
  TAtlasDesignerSettings = class(TAtlasModuleSettings<TAtlasDesignerValues>)
  private
    /// <summary>Suche, Auswahl, Vorschauen, Struktur und IDE-Layout.</summary>
    class procedure ExchangeViews(var AValues: TAtlasDesignerValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Größen, Abstände, Anker und Reihenfolge.</summary>
    class procedure ExchangeArrange(var AValues: TAtlasDesignerValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Texte, Beschriftungen, Gruppen, Griffe, Schnellleiste, Lupe und Rückgängig.</summary>
    class procedure ExchangeTools(var AValues: TAtlasDesignerValues; const AIo: TAtlasSettingsExchange); static;
  public const
    /// <summary>Werte von designer.usages.scope (#750).</summary>
    cDesignerUsagesUnit = 'unit';
    cDesignerUsagesProject = 'project';
    cDesignerUsagesGroup = 'projectGroup';
    /// <summary>Werte von designer.layout.returnTo (#2079): vorheriges Layout bzw. Standard-Layout der IDE.</summary>
    cDesignerLayoutPrevious = 'previous';
    cDesignerLayoutDefault = 'default';
    /// <summary>Werte von editor.designerBar.searchStyle (#1442).</summary>
    cDesignerSearchWindow = 'window';
    cDesignerSearchPopup = 'popup';
    /// <summary>Werte von designer.selectSimilar.scope (#738).</summary>
    cDesignerScopeForm = 'form';
    cDesignerScopeParent = 'parent';
    /// <summary>Werte von designer.selectionSets.storage (#739).</summary>
    cDesignerSetsLocal = 'local';
    cDesignerSetsShared = 'shared';
    /// <summary>Werte von designer.groups.memberClick (#744).</summary>
    cDesignerGroupsAltClick = 'altClick';
    cDesignerGroupsDoubleClick = 'doubleClick';
    /// <summary>Quellen von designer.fitToText.sources (#730).</summary>
    cFitSourceCaption = 'caption';
    cFitSourceText = 'text';
    cFitSourceItems = 'items';
    /// <summary>Werte von designer.gapHandles.anchor (#734).</summary>
    cGapAnchorCenter = 'center';
    cGapAnchorFirst = 'first';
    cGapAnchorLast = 'last';
    /// <summary>Werte von designer.multiResize.mode (#737).</summary>
    cResizeModeDelta = 'delta';
    cResizeModeAlign = 'align';
    /// <summary>Werte von designer.selectionBar.mode (#735).</summary>
    cSelectionBarAuto = 'auto';
    cSelectionBarShortcut = 'shortcut';
    /// <summary>Werte von designer.buttonBar.position (#732).</summary>
    cButtonBarBottomRight = 'bottomRight';
    cButtonBarBottomLeft = 'bottomLeft';
    cButtonBarRightTop = 'rightTop';
    cButtonBarRightBottom = 'rightBottom';
    /// <summary>Werte von designer.labelPairs.newLabelPosition (#729).</summary>
    cLabelLeft = 'left';
    cLabelAbove = 'above';
    /// <summary>Werte von designer.arrangeForm.labelAlign (#731).</summary>
    cGridLabelLeft = 'left';
    cGridLabelRight = 'right';
    cGridLabelAbove = 'above';
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasDesignerValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasDesignerValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

const
  /// <summary>Höchstwerte von designer.fitToText.minWidth und .padding in Pixel.</summary>
  cMaxFitMinWidth = 2000;
  /// <summary>Höchstwert für designer.fitToText.padding.</summary>
  cMaxFitPadding = 200;
  /// <summary>Grenzen und Vorgabe von designer.undoSteps (#1887).</summary>
  cMinUndoSteps = 5;
  cMaxUndoSteps = 200;
  /// <summary>Höchste Wartezeit der Schnellleiste in ms (designer.selectionBar.delayMs).</summary>
  cMaxSelectionBarDelay = 5000;
  /// <summary>Höchster Abstand der Designer-Werkzeuge in Pixel.</summary>
  cMaxButtonBarSpace = 100;
  /// <summary>Höchste Toleranz von designer.nearAlignment in Pixel.</summary>
  cMaxNearTolerance = 10;
  /// <summary>Stufen der Designer-Lupe (wie TAtlasMagnifier.NormalizeZoom im Designer-Modul); ab
  /// cMagnifierZoomHighFrom gilt die höchste Stufe.</summary>
  cMagnifierZoomLow = 2;
  cMagnifierZoomMiddle = 4;
  cMagnifierZoomHigh = 8;
  cMagnifierZoomHighFrom = 6;

{ TAtlasDesignerSettings }

class procedure TAtlasDesignerSettings.Exchange(var AValues: TAtlasDesignerValues; const AIo: TAtlasSettingsExchange);
begin
  ExchangeViews(AValues, AIo);
  ExchangeArrange(AValues, AIo);
  ExchangeTools(AValues, AIo);
end;

class procedure TAtlasDesignerSettings.ExchangeViews(var AValues: TAtlasDesignerValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('DesignerSearchStyle', AValues.DesignerSearchStyle);
  AIo.Flag('DesignerFuzzySearch', AValues.DesignerFuzzySearch);
  AIo.Flag('DesignerTabOrderClick', AValues.DesignerTabOrderClick);
  AIo.Flag('DesignerTabOrderOverlay', AValues.DesignerTabOrderOverlay);
  AIo.Flag('DesignerTabOrderPaths', AValues.DesignerTabOrderPaths);
  AIo.Flag('DesignerTabOrderColors', AValues.DesignerTabOrderColors);
  AIo.Flag('DesignerAlign', AValues.DesignerAlign);
  AIo.Flag('DesignerSelectSimilar', AValues.DesignerSelectSimilar);
  AIo.Flag('DesignerSelectDescendants', AValues.DesignerSelectDescendants);
  AIo.Text('DesignerSelectScope', AValues.DesignerSelectScope);
  AIo.Flag('DesignerSelectionSetsShortcuts', AValues.DesignerSelectionSetsShortcuts);
  AIo.Text('DesignerSelectionSetsStorage', AValues.DesignerSelectionSetsStorage);
  AIo.Flag('DesignerPropertySearch', AValues.DesignerPropertySearch);
  AIo.Flag('DesignerUsagesStatusCount', AValues.DesignerUsagesStatusCount);
  AIo.Text('DesignerUsagesScope', AValues.DesignerUsagesScope);
  AIo.Flag('DesignerSpatialNavigation', AValues.DesignerSpatialNavigation);
  AIo.Flag('DesignerSpatialCrossContainers', AValues.DesignerSpatialCrossContainers);
  AIo.Flag('DesignerMeasureDistances', AValues.DesignerMeasureDistances);
  AIo.Flag('DesignerMeasureAltKey', AValues.DesignerMeasureAltKey);
  AIo.Flag('DesignerResizePreview', AValues.DesignerResizePreview);
  AIo.Text('DesignerResizePreviewSizes', AValues.DesignerResizePreviewSizes);
  AIo.Flag('DesignerResizePreviewShowAnchors', AValues.DesignerResizePreviewShowAnchors);
  AIo.Flag('DesignerScalePreview', AValues.DesignerScalePreview);
  AIo.Text('DesignerScalePreviewLevels', AValues.DesignerScalePreviewLevels);
  AIo.Text('DesignerScalePreviewScreens', AValues.DesignerScalePreviewScreens);
  AIo.Number('DesignerLongTextFactor', AValues.DesignerLongTextFactor);
  AIo.Flag('DesignerNameSuggest', AValues.DesignerNameSuggest);
  AIo.Text('DesignerNameSuggestSources', AValues.DesignerNameSuggestSources);
  AIo.Text('DesignerNameSuggestUmlauts', AValues.DesignerNameSuggestUmlauts);
  AIo.Flag('DesignerNameSuggestRenameHandlers', AValues.DesignerNameSuggestRenameHandlers);
  AIo.Text('DesignerNameSuggestPrefixes', AValues.DesignerNameSuggestPrefixes);
  AIo.Flag('DesignerStructure', AValues.DesignerStructure);
  AIo.Flag('DesignerStructureHideOnForm', AValues.DesignerStructureHideOnForm);
  AIo.Flag('DesignerStructureReparent', AValues.DesignerStructureReparent);
  AIo.Flag('DesignerDataBindings', AValues.DesignerDataBindings);
  AIo.Flag('DesignerExtractFrame', AValues.DesignerExtractFrame);
  AIo.Flag('DesignerEventMap', AValues.DesignerEventMap);
  AIo.Flag('DesignerLayout', AValues.DesignerLayout);
  AIo.Text('DesignerLayoutName', AValues.DesignerLayoutName);
  AIo.Text('DesignerLayoutReturnTo', AValues.DesignerLayoutReturnTo);
  AIo.Flag('DesignerLayoutSkipWhileDebugging', AValues.DesignerLayoutSkipWhileDebugging);
end;

class procedure TAtlasDesignerSettings.ExchangeArrange(var AValues: TAtlasDesignerValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DesignerFitToText', AValues.DesignerFitToText);
  AIo.Number('DesignerFitToTextMinWidth', AValues.DesignerFitToTextMinWidth);
  AIo.Number('DesignerFitToTextPadding', AValues.DesignerFitToTextPadding);
  AIo.Text('DesignerFitToTextSources', AValues.DesignerFitToTextSources);
  AIo.Flag('DesignerButtonBar', AValues.DesignerButtonBar);
  AIo.Text('DesignerButtonBarOrder', AValues.DesignerButtonBarOrder);
  AIo.Text('DesignerButtonBarPosition', AValues.DesignerButtonBarPosition);
  AIo.Number('DesignerButtonBarGap', AValues.DesignerButtonBarGap);
  AIo.Number('DesignerButtonBarMargin', AValues.DesignerButtonBarMargin);
  AIo.Flag('DesignerButtonBarSetModalResult', AValues.DesignerButtonBarSetModalResult);
  AIo.Text('DesignerButtonBarRoles', AValues.DesignerButtonBarRoles);
  AIo.Flag('DesignerDuplicateRow', AValues.DesignerDuplicateRow);
  AIo.Flag('DesignerDuplicateRowShareEvents', AValues.DesignerDuplicateRowShareEvents);
  AIo.Number('DesignerDuplicateRowDefaultGap', AValues.DesignerDuplicateRowDefaultGap);
  AIo.Flag('DesignerInsertSpace', AValues.DesignerInsertSpace);
  AIo.Flag('DesignerInsertSpaceGrowParent', AValues.DesignerInsertSpaceGrowParent);
  AIo.Flag('DesignerFitContainer', AValues.DesignerFitContainer);
  AIo.Number('DesignerFitContainerPadding', AValues.DesignerFitContainerPadding);
  AIo.Flag('DesignerFitContainerAlignTopLeft', AValues.DesignerFitContainerAlignTopLeft);
  AIo.Flag('DesignerNearAlignment', AValues.DesignerNearAlignment);
  AIo.Number('DesignerNearAlignmentTolerance', AValues.DesignerNearAlignmentTolerance);
  AIo.Flag('DesignerNearAlignmentBaseline', AValues.DesignerNearAlignmentBaseline);
  AIo.Text('DesignerNearAlignmentIgnoreClasses', AValues.DesignerNearAlignmentIgnoreClasses);
  AIo.Flag('DesignerDefaultSizes', AValues.DesignerDefaultSizes);
  AIo.Text('DesignerDefaultSizesTable', AValues.DesignerDefaultSizesTable);
  AIo.Flag('DesignerDefaultSizesApplyOnInsert', AValues.DesignerDefaultSizesApplyOnInsert);
  AIo.Flag('DesignerDefaultSizesMarkDeviations', AValues.DesignerDefaultSizesMarkDeviations);
  AIo.Flag('DesignerZOrder', AValues.DesignerZOrder);
  AIo.Flag('DesignerZOrderShortcuts', AValues.DesignerZOrderShortcuts);
  AIo.Flag('DesignerZOrderIncludeParents', AValues.DesignerZOrderIncludeParents);
  AIo.Flag('DesignerPropertyPainter', AValues.DesignerPropertyPainter);
  AIo.Text('DesignerPropertyPainterDefaultGroups', AValues.DesignerPropertyPainterDefaultGroups);
  AIo.Flag('DesignerPropertyPainterRememberPerClass', AValues.DesignerPropertyPainterRememberPerClass);
  AIo.Flag('DesignerSuggestAnchors', AValues.DesignerSuggestAnchors);
  AIo.Number('DesignerSuggestAnchorsEdgeDistance', AValues.DesignerSuggestAnchorsEdgeDistance);
  AIo.Flag('DesignerSuggestAnchorsKeepExisting', AValues.DesignerSuggestAnchorsKeepExisting);
  AIo.Text('DesignerSuggestAnchorsFillClasses', AValues.DesignerSuggestAnchorsFillClasses);
end;

class procedure TAtlasDesignerSettings.ExchangeTools(var AValues: TAtlasDesignerValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DesignerTextTable', AValues.DesignerTextTable);
  AIo.Text('DesignerTextTableChecks', AValues.DesignerTextTableChecks);
  AIo.Text('DesignerTextTableSynonyms', AValues.DesignerTextTableSynonyms);
  AIo.Text('DesignerTextTableExcludeProperties', AValues.DesignerTextTableExcludeProperties);
  AIo.Flag('DesignerLabelPairs', AValues.DesignerLabelPairs);
  AIo.Flag('DesignerLabelPairsBaseline', AValues.DesignerLabelPairsBaseline);
  AIo.Flag('DesignerLabelPairsFocusControl', AValues.DesignerLabelPairsFocusControl);
  AIo.Flag('DesignerLabelPairsMoveTogether', AValues.DesignerLabelPairsMoveTogether);
  AIo.Number('DesignerLabelPairsPairDistance', AValues.DesignerLabelPairsPairDistance);
  AIo.Text('DesignerLabelPairsNewLabelPosition', AValues.DesignerLabelPairsNewLabelPosition);
  AIo.Text('DesignerLabelPairsAbbreviations', AValues.DesignerLabelPairsAbbreviations);
  AIo.Flag('DesignerArrangeForm', AValues.DesignerArrangeForm);
  AIo.Number('DesignerArrangeFormRowGap', AValues.DesignerArrangeFormRowGap);
  AIo.Number('DesignerArrangeFormLabelGap', AValues.DesignerArrangeFormLabelGap);
  AIo.Text('DesignerArrangeFormLabelAlign', AValues.DesignerArrangeFormLabelAlign);
  AIo.Flag('DesignerArrangeFormEqualFieldWidth', AValues.DesignerArrangeFormEqualFieldWidth);
  AIo.Flag('DesignerArrangeFormTwoPerRow', AValues.DesignerArrangeFormTwoPerRow);
  AIo.Flag('DesignerArrangeFormSetTabOrder', AValues.DesignerArrangeFormSetTabOrder);
  AIo.Flag('DesignerWrapInContainer', AValues.DesignerWrapInContainer);
  AIo.Number('DesignerWrapInContainerPadding', AValues.DesignerWrapInContainerPadding);
  AIo.Text('DesignerWrapInContainerDefaultClass', AValues.DesignerWrapInContainerDefaultClass);
  AIo.Text('DesignerWrapInContainerClasses', AValues.DesignerWrapInContainerClasses);
  AIo.Flag('DesignerFontsColors', AValues.DesignerFontsColors);
  AIo.Flag('DesignerFontsColorsRestoreParent', AValues.DesignerFontsColorsRestoreParent);
  AIo.Text('DesignerFontsColorsIgnoreColors', AValues.DesignerFontsColorsIgnoreColors);
  AIo.Flag('DesignerGroups', AValues.DesignerGroups);
  AIo.Text('DesignerGroupsMemberClick', AValues.DesignerGroupsMemberClick);
  AIo.Text('DesignerGroupsStorage', AValues.DesignerGroupsStorage);
  AIo.Flag('DesignerInlineCaptionSlowDoubleClick', AValues.DesignerInlineCaptionSlowDoubleClick);
  AIo.Flag('DesignerInlineCaptionAutoWidth', AValues.DesignerInlineCaptionAutoWidth);
  AIo.Text('DesignerInlineCaptionProperties', AValues.DesignerInlineCaptionProperties);
  AIo.Flag('DesignerGapHandles', AValues.DesignerGapHandles);
  AIo.Text('DesignerGapHandlesSnapValues', AValues.DesignerGapHandlesSnapValues);
  AIo.Text('DesignerGapHandlesAnchor', AValues.DesignerGapHandlesAnchor);
  AIo.Flag('DesignerMultiResize', AValues.DesignerMultiResize);
  AIo.Text('DesignerMultiResizeMode', AValues.DesignerMultiResizeMode);
  AIo.Flag('DesignerMultiResizeLeftTopHandles', AValues.DesignerMultiResizeLeftTopHandles);
  AIo.Text('DesignerSelectionBarMode', AValues.DesignerSelectionBarMode);
  AIo.Number('DesignerSelectionBarDelayMs', AValues.DesignerSelectionBarDelayMs);
  AIo.Text('DesignerSelectionBarItems', AValues.DesignerSelectionBarItems);
  AIo.Number('DesignerMagnifierZoom', AValues.DesignerMagnifierZoom);
  AIo.Flag('DesignerMagnifierGrid', AValues.DesignerMagnifierGrid);
  AIo.Flag('DesignerMagnifierEdges', AValues.DesignerMagnifierEdges);
  AIo.Flag('DesignerUndo', AValues.DesignerUndo);
  AIo.Number('DesignerUndoSteps', AValues.DesignerUndoSteps);
end;

class procedure TAtlasDesignerSettings.Normalize(var AValues: TAtlasDesignerValues);
begin
  AValues.DesignerSearchStyle := Choice(AValues.DesignerSearchStyle, [cDesignerSearchWindow, cDesignerSearchPopup]);
  AValues.DesignerSelectScope := Choice(AValues.DesignerSelectScope, [cDesignerScopeForm, cDesignerScopeParent]);
  AValues.DesignerSelectionSetsStorage := Choice(AValues.DesignerSelectionSetsStorage, [cDesignerSetsLocal,
    cDesignerSetsShared]);
  AValues.DesignerGroupsStorage := Choice(AValues.DesignerGroupsStorage, [cDesignerSetsLocal, cDesignerSetsShared]);
  AValues.DesignerGroupsMemberClick := Choice(AValues.DesignerGroupsMemberClick, [cDesignerGroupsAltClick,
    cDesignerGroupsDoubleClick]);
  AValues.DesignerUsagesScope := Choice(AValues.DesignerUsagesScope, [cDesignerUsagesProject, cDesignerUsagesUnit,
    cDesignerUsagesGroup]);
  AValues.DesignerLayoutReturnTo := Choice(AValues.DesignerLayoutReturnTo, [cDesignerLayoutPrevious,
    cDesignerLayoutDefault]);
  AValues.DesignerLayoutName := Trim(AValues.DesignerLayoutName);
  AValues.DesignerFitToTextMinWidth := EnsureRange(AValues.DesignerFitToTextMinWidth, 0, cMaxFitMinWidth);
  AValues.DesignerFitToTextPadding := EnsureRange(AValues.DesignerFitToTextPadding, 0, cMaxFitPadding);
  AValues.DesignerButtonBarPosition := Choice(AValues.DesignerButtonBarPosition, [cButtonBarBottomRight,
    cButtonBarBottomLeft, cButtonBarRightTop, cButtonBarRightBottom]);
  AValues.DesignerButtonBarGap := EnsureRange(AValues.DesignerButtonBarGap, 0, cMaxButtonBarSpace);
  AValues.DesignerButtonBarMargin := EnsureRange(AValues.DesignerButtonBarMargin, 0, cMaxButtonBarSpace);
  AValues.DesignerDuplicateRowDefaultGap := EnsureRange(AValues.DesignerDuplicateRowDefaultGap, 0, cMaxButtonBarSpace);
  AValues.DesignerFitContainerPadding := EnsureRange(AValues.DesignerFitContainerPadding, 0, cMaxButtonBarSpace);
  AValues.DesignerSuggestAnchorsEdgeDistance := EnsureRange(AValues.DesignerSuggestAnchorsEdgeDistance, 0,
    cMaxButtonBarSpace);
  AValues.DesignerLabelPairsPairDistance := EnsureRange(AValues.DesignerLabelPairsPairDistance, 0, cMaxButtonBarSpace);
  AValues.DesignerArrangeFormRowGap := EnsureRange(AValues.DesignerArrangeFormRowGap, 0, cMaxButtonBarSpace);
  AValues.DesignerArrangeFormLabelGap := EnsureRange(AValues.DesignerArrangeFormLabelGap, 0, cMaxButtonBarSpace);
  AValues.DesignerWrapInContainerPadding := EnsureRange(AValues.DesignerWrapInContainerPadding, 0, cMaxButtonBarSpace);
  AValues.DesignerUndoSteps := EnsureRange(AValues.DesignerUndoSteps, cMinUndoSteps, cMaxUndoSteps);
  AValues.DesignerLabelPairsNewLabelPosition := Choice(AValues.DesignerLabelPairsNewLabelPosition, [cLabelLeft,
    cLabelAbove]);
  AValues.DesignerArrangeFormLabelAlign := Choice(AValues.DesignerArrangeFormLabelAlign, [cGridLabelLeft,
    cGridLabelRight, cGridLabelAbove]);
  if Trim(AValues.DesignerWrapInContainerDefaultClass) = '' then
  begin
    AValues.DesignerWrapInContainerDefaultClass := 'TPanel';
  end;
  AValues.DesignerNearAlignmentTolerance := EnsureRange(AValues.DesignerNearAlignmentTolerance, 1, cMaxNearTolerance);
  AValues.DesignerGapHandlesAnchor := Choice(AValues.DesignerGapHandlesAnchor, [cGapAnchorCenter, cGapAnchorFirst,
    cGapAnchorLast]);
  AValues.DesignerMultiResizeMode := Choice(AValues.DesignerMultiResizeMode, [cResizeModeDelta, cResizeModeAlign]);
  AValues.DesignerSelectionBarMode := Choice(AValues.DesignerSelectionBarMode, [cSelectionBarAuto,
    cSelectionBarShortcut]);
  AValues.DesignerSelectionBarDelayMs := EnsureRange(AValues.DesignerSelectionBarDelayMs, 0, cMaxSelectionBarDelay);
  // Auf die Stufen der Lupe bringen.
  if AValues.DesignerMagnifierZoom <= cMagnifierZoomLow then
  begin
    AValues.DesignerMagnifierZoom := cMagnifierZoomLow;
  end
  else if AValues.DesignerMagnifierZoom < cMagnifierZoomHighFrom then
  begin
    AValues.DesignerMagnifierZoom := cMagnifierZoomMiddle;
  end
  else
  begin
    AValues.DesignerMagnifierZoom := cMagnifierZoomHigh;
  end;
end;

end.
