/// <summary>Abschnitt „Editor“ des Moduls Designer im Optionsdialog (#1456).</summary>
/// <remarks>
/// Modulschalter und Designer-Leiste im Formular-Designer (#1442), Tab-Reihenfolge (#603), Gleiche auswählen (#738),
/// Befehle im Menü „Anordnen“ (#730 ff.), fast bündige Kanten (#746), Standardgrößen (#747), Ebenen (#749),
/// Format-Pinsel (#726), Anchors vorschlagen (#727), Texte des Formulars (#728), Label und Feld (#729), Formularraster
/// (#731), Einpacken in Container (#733), Schriften und Farben (#741), Gruppen (#744), Beschriftung (#748), Werkzeuge
/// mit eigenem Knopf (#734 ff.), Designer-Ansichten mit eigenem Knopf (#605 ff.), eigenes Desktop-Layout (#2079).
/// </remarks>
unit Atlas.IDE.Designer.Forms.Hosting.SettingsSection;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Designer.Forms.Contract.DesktopSwitch;

type
  TAtlasDesignerSettingsSection = class(TAtlasOptionsSection)
  public const
    cAreaId = 'Editor';
    cLayoutNameKey = 'designer.layout.name';
  private
    /// <summary>Findet den gespeicherten Namen in den Layouts der IDE.</summary>
    FDesktopLayouts: IAtlasDesktopLayouts;
    /// <summary>Layouts der IDE; reicht die Composition des Moduls herein, damit der Abschnitt die Open Tools API
    /// nicht braucht.</summary>
    FLayoutNames: TFunc<TArray<string>>;
    /// <summary>Layout für den Designer (#2079): Auswahl aus den Layouts der IDE, freie Eingabe möglich.</summary>
    FLayoutName: TAtlasChoiceBox;
    /// <summary>Layouts der IDE in der Reihenfolge der Auswahlliste.</summary>
    FLayouts: TArray<string>;
    /// <summary>Zeilen des eigenen Desktop-Layouts im Designer (#2079).</summary>
    procedure BuildLayoutRows;
    /// <summary>Zeilen der Befehle im Menü „Anordnen“ (#730 ff.).</summary>
    procedure BuildArrangeRows;
    /// <summary>Zeilen der eigenen Knöpfe der Designer-Leiste (#605 ff.).</summary>
    procedure BuildViewRows;
    /// <summary>Zeilen von Ebenen (#749), Format-Pinsel (#726), Anchors vorschlagen (#727), Texte des Formulars
    /// (#728) und Label und Feld (#729).</summary>
    procedure BuildToolRows;
    /// <summary>Zeilen von Label und Feld (#729), Formularraster (#731), Einpacken (#733) und Schriften und Farben
    /// (#741).</summary>
    procedure BuildPairRows;
    /// <summary>Zeilen der Werkzeuge mit eigenem Knopf in der Designer-Leiste (#734 ff.).</summary>
    procedure BuildButtonRows;
  protected
    procedure BuildRows; override;
  public
    /// <summary>Abschnitt mit ADesktopLayouts für die Suche des gespeicherten Layouts; ALayoutNames liefert die Layouts
    /// der IDE für die Auswahlliste, nil = leere Liste.</summary>
    constructor Create(const ADesktopLayouts: IAtlasDesktopLayouts; const ALayoutNames: TFunc<TArray<string>>);
      reintroduce;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
  end;

implementation

uses
  Vcl.StdCtrls,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.SettingsTexts;

/// <summary>Text der Optionsseite.</summary>
function TextOf(AId: TAtlasDesignerSettingsTextId): string;
begin
  Result := TAtlasDesignerSettingsTexts.Text(AId);
end;

{ TAtlasDesignerSettingsSection }

constructor TAtlasDesignerSettingsSection.Create(const ADesktopLayouts: IAtlasDesktopLayouts;
  const ALayoutNames: TFunc<TArray<string>>);
begin
  inherited Create;
  FDesktopLayouts := ADesktopLayouts;
  FLayoutNames := ALayoutNames;
end;

procedure TAtlasDesignerSettingsSection.BuildRows;
begin
  ModuleSwitch('designer.enabled');
  Switch('editor.designerBar', TextOf(TAtlasDesignerSettingsTextId.EditorDesignerBar));
  Key('editor.designerBar.searchKey', TextOf(TAtlasDesignerSettingsTextId.DesignerSearchKey));
  Choice('editor.designerBar.searchStyle', TextOf(TAtlasDesignerSettingsTextId.DesignerSearchStyle),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerSearchWindow),
    TextOf(TAtlasDesignerSettingsTextId.DesignerSearchPopup)],
    [TAtlasDesignerSettings.cDesignerSearchWindow, TAtlasDesignerSettings.cDesignerSearchPopup]);
  Switch('designer.fuzzySearch', TextOf(TAtlasDesignerSettingsTextId.DesignerFuzzySearch));
  Switch('editor.designerBar.tabOrderClick', TextOf(TAtlasDesignerSettingsTextId.DesignerTabOrderClick));
  Switch('designer.tabOrderOverlay', TextOf(TAtlasDesignerSettingsTextId.DesignerTabOrderOverlay));
  Switch('designer.tabOrderPaths', TextOf(TAtlasDesignerSettingsTextId.DesignerTabOrderPaths));
  Switch('designer.tabOrderColors', TextOf(TAtlasDesignerSettingsTextId.DesignerTabOrderColors));
  Switch('editor.designerBar.align', TextOf(TAtlasDesignerSettingsTextId.DesignerAlign));
  Switch('designer.selectSimilar', TextOf(TAtlasDesignerSettingsTextId.DesignerSelectSimilar));
  Switch('designer.selectSimilar.includeDescendants', TextOf(TAtlasDesignerSettingsTextId.DesignerSelectDescendants));
  Choice('designer.selectSimilar.scope', TextOf(TAtlasDesignerSettingsTextId.DesignerSelectScope),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerScopeForm),
    TextOf(TAtlasDesignerSettingsTextId.DesignerScopeParent)],
    [TAtlasDesignerSettings.cDesignerScopeForm, TAtlasDesignerSettings.cDesignerScopeParent]);
  Switch('designer.selectionSets', TextOf(TAtlasDesignerSettingsTextId.DesignerSelectionSets));
  Switch('designer.selectionSets.shortcuts', TextOf(TAtlasDesignerSettingsTextId.DesignerSelectionSetsShortcuts));
  Key('designer.selectionSets.saveKey', TextOf(TAtlasDesignerSettingsTextId.DesignerSelectionSetsSaveKey));
  Choice('designer.selectionSets.storage', TextOf(TAtlasDesignerSettingsTextId.DesignerSelectionSetsStorage),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerSetsLocal),
    TextOf(TAtlasDesignerSettingsTextId.DesignerSetsShared)],
    [TAtlasDesignerSettings.cDesignerSetsLocal, TAtlasDesignerSettings.cDesignerSetsShared]);
  Switch('designer.showInDesigner', TextOf(TAtlasDesignerSettingsTextId.DesignerShowInDesigner));
  Key('designer.showInDesigner.key', TextOf(TAtlasDesignerSettingsTextId.DesignerShowKey));
  Switch('designer.propertySearch', TextOf(TAtlasDesignerSettingsTextId.DesignerPropertySearch));
  Switch('designer.usages', TextOf(TAtlasDesignerSettingsTextId.DesignerUsages));
  Switch('designer.usages.statusCount', TextOf(TAtlasDesignerSettingsTextId.DesignerUsagesStatusCount));
  Choice('designer.usages.scope', TextOf(TAtlasDesignerSettingsTextId.DesignerUsagesScope),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerUsagesUnit),
    TextOf(TAtlasDesignerSettingsTextId.DesignerUsagesProject),
    TextOf(TAtlasDesignerSettingsTextId.DesignerUsagesGroup)],
    [TAtlasDesignerSettings.cDesignerUsagesUnit, TAtlasDesignerSettings.cDesignerUsagesProject,
    TAtlasDesignerSettings.cDesignerUsagesGroup]);
  Key('designer.usages.key', TextOf(TAtlasDesignerSettingsTextId.DesignerUsagesKey));
  Switch('designer.spatialNavigation', TextOf(TAtlasDesignerSettingsTextId.DesignerSpatialNavigation));
  Switch('designer.spatialNavigation.crossContainers', TextOf(TAtlasDesignerSettingsTextId.DesignerSpatialCross));
  BuildViewRows;
  BuildArrangeRows;
  BuildToolRows;
  BuildButtonRows;
end;

procedure TAtlasDesignerSettingsSection.Load(const AValues: IAtlasSettingsValues);
var
  mName: string;
  mIndex: Integer;
begin
  if Closed or (FLayoutName = nil) then
  begin
    Exit;
  end;
  mName := Trim(AValues.ReadString(cLayoutNameKey));
  mIndex := FDesktopLayouts.IndexOf(FLayouts, mName);
  FLayoutName.Choice := mIndex;
  // Text auch bei einem Eintrag setzen: Ohne Fenster liest Save sonst einen leeren Text.
  if mIndex >= 0 then
  begin
    mName := FLayouts[mIndex];
  end;
  FLayoutName.Text := mName;
end;

procedure TAtlasDesignerSettingsSection.Save(const AValues: IAtlasSettingsValues);
begin
  if Closed or (FLayoutName = nil) then
  begin
    Exit;
  end;
  AValues.WriteString(cLayoutNameKey, Trim(FLayoutName.Text));
end;

procedure TAtlasDesignerSettingsSection.Close;
begin
  FLayoutName := nil;
  FLayouts := nil;
  inherited Close;
end;

function TAtlasDesignerSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasDesignerSettingsSection.BuildArrangeRows;
begin
  Switch('designer.fitToText', TextOf(TAtlasDesignerSettingsTextId.DesignerFitToText));
  Number('designer.fitToText.minWidth', TextOf(TAtlasDesignerSettingsTextId.DesignerFitMinWidth));
  Number('designer.fitToText.padding', TextOf(TAtlasDesignerSettingsTextId.DesignerFitPadding));
  Line('designer.fitToText.sources', TextOf(TAtlasDesignerSettingsTextId.DesignerFitSources));
  Switch('designer.buttonBar', TextOf(TAtlasDesignerSettingsTextId.DesignerButtonBar));
  Line('designer.buttonBar.order', TextOf(TAtlasDesignerSettingsTextId.DesignerButtonBarOrder));
  Choice('designer.buttonBar.position', TextOf(TAtlasDesignerSettingsTextId.DesignerButtonBarPosition),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerBarBottomRight),
    TextOf(TAtlasDesignerSettingsTextId.DesignerBarBottomLeft),
    TextOf(TAtlasDesignerSettingsTextId.DesignerBarRightTop),
    TextOf(TAtlasDesignerSettingsTextId.DesignerBarRightBottom)],
    [TAtlasDesignerSettings.cButtonBarBottomRight, TAtlasDesignerSettings.cButtonBarBottomLeft,
    TAtlasDesignerSettings.cButtonBarRightTop, TAtlasDesignerSettings.cButtonBarRightBottom]);
  Number('designer.buttonBar.gap', TextOf(TAtlasDesignerSettingsTextId.DesignerButtonBarGap));
  Number('designer.buttonBar.margin', TextOf(TAtlasDesignerSettingsTextId.DesignerButtonBarMargin));
  Switch('designer.buttonBar.setModalResult', TextOf(TAtlasDesignerSettingsTextId.DesignerButtonBarModal));
  Line('designer.buttonBar.roles', TextOf(TAtlasDesignerSettingsTextId.DesignerButtonBarRoles));
  Switch('designer.duplicateRow', TextOf(TAtlasDesignerSettingsTextId.DesignerDuplicateRow));
  Switch('designer.duplicateRow.shareEvents', TextOf(TAtlasDesignerSettingsTextId.DesignerDuplicateShare));
  Number('designer.duplicateRow.defaultGap', TextOf(TAtlasDesignerSettingsTextId.DesignerDuplicateGap));
  Switch('designer.insertSpace', TextOf(TAtlasDesignerSettingsTextId.DesignerInsertSpace));
  Switch('designer.insertSpace.growParent', TextOf(TAtlasDesignerSettingsTextId.DesignerInsertSpaceGrow));
  Switch('designer.fitContainer', TextOf(TAtlasDesignerSettingsTextId.DesignerFitContainer));
  Number('designer.fitContainer.padding', TextOf(TAtlasDesignerSettingsTextId.DesignerFitContainerPadding));
  Switch('designer.fitContainer.alignTopLeft', TextOf(TAtlasDesignerSettingsTextId.DesignerFitContainerTopLeft));
  Switch('designer.nearAlignment', TextOf(TAtlasDesignerSettingsTextId.DesignerNearAlignment));
  Number('designer.nearAlignment.tolerance', TextOf(TAtlasDesignerSettingsTextId.DesignerNearTolerance));
  Switch('designer.nearAlignment.baseline', TextOf(TAtlasDesignerSettingsTextId.DesignerNearBaseline));
  Line('designer.nearAlignment.ignoreClasses', TextOf(TAtlasDesignerSettingsTextId.DesignerNearIgnore));
  Switch('designer.defaultSizes', TextOf(TAtlasDesignerSettingsTextId.DesignerDefaultSizes));
  Line('designer.defaultSizes.table', TextOf(TAtlasDesignerSettingsTextId.DesignerSizesTable));
  Switch('designer.defaultSizes.applyOnInsert', TextOf(TAtlasDesignerSettingsTextId.DesignerSizesOnInsert));
  Switch('designer.defaultSizes.markDeviations', TextOf(TAtlasDesignerSettingsTextId.DesignerSizesMark));
end;

procedure TAtlasDesignerSettingsSection.BuildViewRows;
begin
  Switch('designer.measureDistances', TextOf(TAtlasDesignerSettingsTextId.MeasureDistances));
  Switch('designer.measureAltKey', TextOf(TAtlasDesignerSettingsTextId.MeasureAltKey));
  Switch('designer.resizePreview', TextOf(TAtlasDesignerSettingsTextId.ResizePreview));
  Line('designer.resizePreviewSizes', TextOf(TAtlasDesignerSettingsTextId.ResizeSizes));
  Switch('designer.resizePreviewShowAnchors', TextOf(TAtlasDesignerSettingsTextId.ResizeAnchors));
  Switch('designer.scalePreview', TextOf(TAtlasDesignerSettingsTextId.ScalePreview));
  Line('designer.scalePreviewLevels', TextOf(TAtlasDesignerSettingsTextId.ScaleLevels));
  Line('designer.scalePreviewScreens', TextOf(TAtlasDesignerSettingsTextId.ScaleScreens));
  Number('designer.longTextFactor', TextOf(TAtlasDesignerSettingsTextId.LongTextFactor));
  Switch('designer.nameSuggest', TextOf(TAtlasDesignerSettingsTextId.NameSuggest));
  Line('designer.nameSuggestSources', TextOf(TAtlasDesignerSettingsTextId.NameSources));
  Choice('designer.nameSuggestUmlauts', TextOf(TAtlasDesignerSettingsTextId.NameUmlauts),
    [TextOf(TAtlasDesignerSettingsTextId.NameReplace),
    TextOf(TAtlasDesignerSettingsTextId.NameRemove)], ['replace', 'remove']);
  Switch('designer.nameSuggestRenameHandlers', TextOf(TAtlasDesignerSettingsTextId.NameHandlers));
  Line('designer.nameSuggestPrefixes', TextOf(TAtlasDesignerSettingsTextId.NamePrefixes));
  Switch('designer.structure', TextOf(TAtlasDesignerSettingsTextId.Structure));
  Switch('designer.structureHideOnForm', TextOf(TAtlasDesignerSettingsTextId.StHide));
  Switch('designer.structureReparent', TextOf(TAtlasDesignerSettingsTextId.StReparent));
  Switch('designer.dataBindings', TextOf(TAtlasDesignerSettingsTextId.DataBindings));
  Switch('designer.extractFrame', TextOf(TAtlasDesignerSettingsTextId.ExtractFrame));
  Switch('designer.eventMap', TextOf(TAtlasDesignerSettingsTextId.EventMap));
  Switch('designer.rememberButtons', TextOf(TAtlasDesignerSettingsTextId.RememberButtons));
  BuildLayoutRows;
end;

procedure TAtlasDesignerSettingsSection.BuildLayoutRows;
begin
  Switch('designer.layout', TextOf(TAtlasDesignerSettingsTextId.DesktopLayout));
  FLayouts := nil;
  if Assigned(FLayoutNames) then
  begin
    FLayouts := FLayoutNames();
  end;
  FLayoutName := OwnChoice(TextOf(TAtlasDesignerSettingsTextId.DesktopName), FLayouts,
    TArray<string>.Create(cLayoutNameKey));
  if FLayoutName <> nil then
  begin
    FLayoutName.Style := csDropDown;
  end;
  Choice('designer.layout.returnTo', TextOf(TAtlasDesignerSettingsTextId.DesktopReturn),
    [TextOf(TAtlasDesignerSettingsTextId.DesktopPrevious),
    TextOf(TAtlasDesignerSettingsTextId.DesktopDefault)],
    [TAtlasDesignerSettings.cDesignerLayoutPrevious, TAtlasDesignerSettings.cDesignerLayoutDefault]);
  Switch('designer.layout.skipWhileDebugging', TextOf(TAtlasDesignerSettingsTextId.DesktopSkipDebug));
end;

procedure TAtlasDesignerSettingsSection.BuildToolRows;
begin
  Switch('designer.zOrder', TextOf(TAtlasDesignerSettingsTextId.DesignerZOrder));
  Switch('designer.zOrder.shortcuts', TextOf(TAtlasDesignerSettingsTextId.DesignerZOrderShortcuts));
  Switch('designer.zOrder.includeParents', TextOf(TAtlasDesignerSettingsTextId.DesignerZOrderParents));
  Switch('designer.propertyPainter', TextOf(TAtlasDesignerSettingsTextId.DesignerPainter));
  Line('designer.propertyPainter.defaultGroups', TextOf(TAtlasDesignerSettingsTextId.DesignerPainterGroups));
  Switch('designer.propertyPainter.rememberPerClass', TextOf(TAtlasDesignerSettingsTextId.DesignerPainterRemember));
  Switch('designer.suggestAnchors', TextOf(TAtlasDesignerSettingsTextId.DesignerAnchors));
  Number('designer.suggestAnchors.edgeDistance', TextOf(TAtlasDesignerSettingsTextId.DesignerAnchorsEdge));
  Switch('designer.suggestAnchors.keepExisting', TextOf(TAtlasDesignerSettingsTextId.DesignerAnchorsKeep));
  Line('designer.suggestAnchors.fillClasses', TextOf(TAtlasDesignerSettingsTextId.DesignerAnchorsFill));
  Switch('designer.textTable', TextOf(TAtlasDesignerSettingsTextId.DesignerTexts));
  Line('designer.textTable.checks', TextOf(TAtlasDesignerSettingsTextId.DesignerTextsChecks));
  Line('designer.textTable.synonyms', TextOf(TAtlasDesignerSettingsTextId.DesignerTextsSynonyms));
  Line('designer.textTable.excludeProperties', TextOf(TAtlasDesignerSettingsTextId.DesignerTextsExclude));
  Switch('designer.undo', TextOf(TAtlasDesignerSettingsTextId.DesignerUndo));
  Number('designer.undoSteps', TextOf(TAtlasDesignerSettingsTextId.DesignerUndoSteps));
  BuildPairRows;
end;

procedure TAtlasDesignerSettingsSection.BuildPairRows;
begin
  Switch('designer.labelPairs', TextOf(TAtlasDesignerSettingsTextId.DesignerPairs));
  Switch('designer.labelPairs.baseline', TextOf(TAtlasDesignerSettingsTextId.DesignerPairsBaseline));
  Switch('designer.labelPairs.focusControl', TextOf(TAtlasDesignerSettingsTextId.DesignerPairsFocus));
  Switch('designer.labelPairs.moveTogether', TextOf(TAtlasDesignerSettingsTextId.DesignerPairsMove));
  Number('designer.labelPairs.pairDistance', TextOf(TAtlasDesignerSettingsTextId.DesignerPairsDistance));
  Choice('designer.labelPairs.newLabelPosition', TextOf(TAtlasDesignerSettingsTextId.DesignerPairsPosition),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerPairsLeft),
    TextOf(TAtlasDesignerSettingsTextId.DesignerPairsAbove)],
    [TAtlasDesignerSettings.cLabelLeft, TAtlasDesignerSettings.cLabelAbove]);
  Line('designer.labelPairs.abbreviations', TextOf(TAtlasDesignerSettingsTextId.DesignerPairsAbbreviations));
  Switch('designer.arrangeForm', TextOf(TAtlasDesignerSettingsTextId.DesignerGrid));
  Number('designer.arrangeForm.rowGap', TextOf(TAtlasDesignerSettingsTextId.DesignerGridRowGap));
  Number('designer.arrangeForm.labelGap', TextOf(TAtlasDesignerSettingsTextId.DesignerGridLabelGap));
  Choice('designer.arrangeForm.labelAlign', TextOf(TAtlasDesignerSettingsTextId.DesignerGridAlign),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerGridLeft),
    TextOf(TAtlasDesignerSettingsTextId.DesignerGridRight),
    TextOf(TAtlasDesignerSettingsTextId.DesignerPairsAbove)],
    [TAtlasDesignerSettings.cGridLabelLeft, TAtlasDesignerSettings.cGridLabelRight,
    TAtlasDesignerSettings.cGridLabelAbove]);
  Switch('designer.arrangeForm.equalFieldWidth', TextOf(TAtlasDesignerSettingsTextId.DesignerGridEqual));
  Switch('designer.arrangeForm.twoPerRow', TextOf(TAtlasDesignerSettingsTextId.DesignerGridTwo));
  Switch('designer.arrangeForm.setTabOrder', TextOf(TAtlasDesignerSettingsTextId.DesignerGridTabOrder));
  Switch('designer.wrapInContainer', TextOf(TAtlasDesignerSettingsTextId.DesignerWrap));
  Number('designer.wrapInContainer.padding', TextOf(TAtlasDesignerSettingsTextId.DesignerWrapPadding));
  Line('designer.wrapInContainer.defaultClass', TextOf(TAtlasDesignerSettingsTextId.DesignerWrapDefault));
  Line('designer.wrapInContainer.classes', TextOf(TAtlasDesignerSettingsTextId.DesignerWrapClasses));
  Switch('designer.fontsColors', TextOf(TAtlasDesignerSettingsTextId.DesignerFonts));
  Switch('designer.fontsColors.restoreParent', TextOf(TAtlasDesignerSettingsTextId.DesignerFontsRestore));
  Line('designer.fontsColors.ignoreColors', TextOf(TAtlasDesignerSettingsTextId.DesignerFontsIgnore));
  Switch('designer.groups', TextOf(TAtlasDesignerSettingsTextId.DesignerGroups));
  Choice('designer.groups.memberClick', TextOf(TAtlasDesignerSettingsTextId.DesignerGroupsClick),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerGroupsAlt),
    TextOf(TAtlasDesignerSettingsTextId.DesignerGroupsDouble)],
    [TAtlasDesignerSettings.cDesignerGroupsAltClick, TAtlasDesignerSettings.cDesignerGroupsDoubleClick]);
  Choice('designer.groups.storage', TextOf(TAtlasDesignerSettingsTextId.DesignerGroupsStorage),
    [TextOf(TAtlasDesignerSettingsTextId.DesignerSetsLocal),
    TextOf(TAtlasDesignerSettingsTextId.DesignerSetsShared)],
    [TAtlasDesignerSettings.cDesignerSetsLocal, TAtlasDesignerSettings.cDesignerSetsShared]);
  Switch('designer.inlineCaption', TextOf(TAtlasDesignerSettingsTextId.DesignerCaption));
  Switch('designer.inlineCaption.slowDoubleClick', TextOf(TAtlasDesignerSettingsTextId.DesignerCaptionSlow));
  Switch('designer.inlineCaption.autoWidth', TextOf(TAtlasDesignerSettingsTextId.DesignerCaptionWidth));
  Key('designer.inlineCaption.key', TextOf(TAtlasDesignerSettingsTextId.DesignerCaptionKey));
  Line('designer.inlineCaption.properties', TextOf(TAtlasDesignerSettingsTextId.DesignerCaptionMap));
end;

procedure TAtlasDesignerSettingsSection.BuildButtonRows;
begin
  Switch('designer.gapHandles', TextOf(TAtlasDesignerSettingsTextId.GapHandles));
  Line('designer.gapHandles.snapValues', TextOf(TAtlasDesignerSettingsTextId.GapSnap));
  Choice('designer.gapHandles.anchor', TextOf(TAtlasDesignerSettingsTextId.GapAnchor),
    [TextOf(TAtlasDesignerSettingsTextId.GapCenter),
    TextOf(TAtlasDesignerSettingsTextId.GapFirst),
    TextOf(TAtlasDesignerSettingsTextId.GapLast)],
    [TAtlasDesignerSettings.cGapAnchorCenter, TAtlasDesignerSettings.cGapAnchorFirst,
    TAtlasDesignerSettings.cGapAnchorLast]);
  Switch('designer.multiResize', TextOf(TAtlasDesignerSettingsTextId.Resize));
  Choice('designer.multiResize.mode', TextOf(TAtlasDesignerSettingsTextId.ResizeMode),
    [TextOf(TAtlasDesignerSettingsTextId.ResizeDelta),
    TextOf(TAtlasDesignerSettingsTextId.ResizeAlign)],
    [TAtlasDesignerSettings.cResizeModeDelta, TAtlasDesignerSettings.cResizeModeAlign]);
  Switch('designer.multiResize.leftTopHandles', TextOf(TAtlasDesignerSettingsTextId.ResizeLeftTop));
  Switch('designer.selectionBar', TextOf(TAtlasDesignerSettingsTextId.Bar));
  Choice('designer.selectionBar.mode', TextOf(TAtlasDesignerSettingsTextId.BarMode),
    [TextOf(TAtlasDesignerSettingsTextId.BarAuto),
    TextOf(TAtlasDesignerSettingsTextId.BarShortcut)],
    [TAtlasDesignerSettings.cSelectionBarAuto, TAtlasDesignerSettings.cSelectionBarShortcut]);
  Number('designer.selectionBar.delayMs', TextOf(TAtlasDesignerSettingsTextId.BarDelay));
  Line('designer.selectionBar.items', TextOf(TAtlasDesignerSettingsTextId.BarItems));
  Key('designer.selectionBar.key', TextOf(TAtlasDesignerSettingsTextId.BarKey));
  Switch('designer.magnifier', TextOf(TAtlasDesignerSettingsTextId.Mag));
  Number('designer.magnifier.zoom', TextOf(TAtlasDesignerSettingsTextId.MagZoom));
  Switch('designer.magnifier.grid', TextOf(TAtlasDesignerSettingsTextId.MagGrid));
  Switch('designer.magnifier.edges', TextOf(TAtlasDesignerSettingsTextId.MagEdges));
  Key('designer.magnifier.key', TextOf(TAtlasDesignerSettingsTextId.MagKey));
end;

end.
