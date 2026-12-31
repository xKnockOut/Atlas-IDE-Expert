/// <summary>Abschnitt „Editor“ des Moduls Designer im Optionsdialog (#1456).</summary>
/// <remarks>
/// Modulschalter und Designer-Leiste im Formular-Designer (#1442), Tab-Reihenfolge (#603), Gleiche auswählen (#738),
/// Befehle im Menü „Anordnen“ (#730 ff.), fast bündige Kanten (#746), Standardgrößen (#747), Ebenen (#749),
/// Format-Pinsel (#726), Anchors vorschlagen (#727), Texte des Formulars (#728), Label und Feld (#729), Formularraster
/// (#731), Einpacken in Container (#733), Schriften und Farben (#741), Gruppen (#744), Beschriftung (#748), Werkzeuge
/// mit eigenem Knopf (#734 ff.), Designer-Ansichten mit eigenem Knopf (#605 ff.), eigenes Desktop-Layout (#2079).
/// </remarks>
unit Atlas.IDE.Designer.Shell.SettingsSection;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasDesignerSettingsSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.designer';
    cAreaId = 'Editor';
    cLayoutNameKey = 'designer.layout.name';
  private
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
    /// <summary>ALayoutNames liefert die Layouts der IDE für die Auswahlliste; nil = leere Liste.</summary>
    constructor CreateWith(const ALayoutNames: TFunc<TArray<string>>);
    /// <summary>Meldet den Abschnitt über AScope an; jede Optionsseite bekommt ihren eigenen mit ALayoutNames.
    /// </summary>
    class procedure ProvideWith(const AScope: IAtlasModuleScope; const ALayoutNames: TFunc<TArray<string>>); static;
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
  end;

implementation

uses
  Vcl.StdCtrls,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Designer.Forms.Contract.StateLogic,
  Atlas.IDE.Designer.Forms.Providers.StateLogic,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Shell.Texts;

/// <summary>Text der Optionsseite.</summary>
function TextOf(AId: TAtlasDesignerShellTextId): string;
begin
  Result := TAtlasDesignerShellTexts.Text(AId);
end;

{ TAtlasDesignerSettingsSection }

constructor TAtlasDesignerSettingsSection.CreateWith(const ALayoutNames: TFunc<TArray<string>>);
begin
  inherited Create;
  FLayoutNames := ALayoutNames;
end;

class procedure TAtlasDesignerSettingsSection.ProvideWith(const AScope: IAtlasModuleScope;
  const ALayoutNames: TFunc<TArray<string>>);
var
  mLayoutNames: TFunc<TArray<string>>;
begin
  mLayoutNames := ALayoutNames;
  AScope.Provide(IAtlasSettingsSectionProvider, TAtlasSettingsSectionSource.Create(
    function: IAtlasSettingsSection
    begin
      Result := TAtlasDesignerSettingsSection.CreateWith(mLayoutNames);
    end) as IAtlasSettingsSectionProvider);
end;

procedure TAtlasDesignerSettingsSection.BuildRows;
begin
  ModuleSwitch('designer.enabled');
  Switch('editor.designerBar', TextOf(TAtlasDesignerShellTextId.SettingsEditorDesignerBar));
  Key('editor.designerBar.searchKey', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSearchKey));
  Choice('editor.designerBar.searchStyle', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSearchStyle),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerSearchWindow),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerSearchPopup)],
    [TAtlasDesignerSettings.cDesignerSearchWindow, TAtlasDesignerSettings.cDesignerSearchPopup]);
  Switch('designer.fuzzySearch', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFuzzySearch));
  Switch('editor.designerBar.tabOrderClick', TextOf(TAtlasDesignerShellTextId.SettingsDesignerTabOrderClick));
  Switch('designer.tabOrderOverlay', TextOf(TAtlasDesignerShellTextId.SettingsDesignerTabOrderOverlay));
  Switch('designer.tabOrderPaths', TextOf(TAtlasDesignerShellTextId.SettingsDesignerTabOrderPaths));
  Switch('designer.tabOrderColors', TextOf(TAtlasDesignerShellTextId.SettingsDesignerTabOrderColors));
  Switch('editor.designerBar.align', TextOf(TAtlasDesignerShellTextId.SettingsDesignerAlign));
  Switch('designer.selectSimilar', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSelectSimilar));
  Switch('designer.selectSimilar.includeDescendants',
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerSelectDescendants));
  Choice('designer.selectSimilar.scope', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSelectScope),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerScopeForm),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerScopeParent)],
    [TAtlasDesignerSettings.cDesignerScopeForm, TAtlasDesignerSettings.cDesignerScopeParent]);
  Switch('designer.selectionSets', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSelectionSets));
  Switch('designer.selectionSets.shortcuts', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSelectionSetsShortcuts));
  Key('designer.selectionSets.saveKey', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSelectionSetsSaveKey));
  Choice('designer.selectionSets.storage', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSelectionSetsStorage),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerSetsLocal),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerSetsShared)],
    [TAtlasDesignerSettings.cDesignerSetsLocal, TAtlasDesignerSettings.cDesignerSetsShared]);
  Switch('designer.showInDesigner', TextOf(TAtlasDesignerShellTextId.SettingsDesignerShowInDesigner));
  Key('designer.showInDesigner.key', TextOf(TAtlasDesignerShellTextId.SettingsDesignerShowKey));
  Switch('designer.propertySearch', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPropertySearch));
  Switch('designer.usages', TextOf(TAtlasDesignerShellTextId.SettingsDesignerUsages));
  Switch('designer.usages.statusCount', TextOf(TAtlasDesignerShellTextId.SettingsDesignerUsagesStatusCount));
  Choice('designer.usages.scope', TextOf(TAtlasDesignerShellTextId.SettingsDesignerUsagesScope),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerUsagesUnit),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerUsagesProject),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerUsagesGroup)],
    [TAtlasDesignerSettings.cDesignerUsagesUnit, TAtlasDesignerSettings.cDesignerUsagesProject,
    TAtlasDesignerSettings.cDesignerUsagesGroup]);
  Key('designer.usages.key', TextOf(TAtlasDesignerShellTextId.SettingsDesignerUsagesKey));
  Switch('designer.spatialNavigation', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSpatialNavigation));
  Switch('designer.spatialNavigation.crossContainers', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSpatialCross));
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
  mIndex := (TAtlasDesignerStateLogics.Create as IAtlasDesignerStateLogics).New.DesktopLayouts.IndexOf(FLayouts, mName);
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

function TAtlasDesignerSettingsSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasDesignerSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasDesignerSettingsSection.BuildArrangeRows;
begin
  Switch('designer.fitToText', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFitToText));
  Number('designer.fitToText.minWidth', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFitMinWidth));
  Number('designer.fitToText.padding', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFitPadding));
  Line('designer.fitToText.sources', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFitSources));
  Switch('designer.buttonBar', TextOf(TAtlasDesignerShellTextId.SettingsDesignerButtonBar));
  Line('designer.buttonBar.order', TextOf(TAtlasDesignerShellTextId.SettingsDesignerButtonBarOrder));
  Choice('designer.buttonBar.position', TextOf(TAtlasDesignerShellTextId.SettingsDesignerButtonBarPosition),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerBarBottomRight),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerBarBottomLeft),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerBarRightTop),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerBarRightBottom)],
    [TAtlasDesignerSettings.cButtonBarBottomRight, TAtlasDesignerSettings.cButtonBarBottomLeft,
    TAtlasDesignerSettings.cButtonBarRightTop, TAtlasDesignerSettings.cButtonBarRightBottom]);
  Number('designer.buttonBar.gap', TextOf(TAtlasDesignerShellTextId.SettingsDesignerButtonBarGap));
  Number('designer.buttonBar.margin', TextOf(TAtlasDesignerShellTextId.SettingsDesignerButtonBarMargin));
  Switch('designer.buttonBar.setModalResult', TextOf(TAtlasDesignerShellTextId.SettingsDesignerButtonBarModal));
  Line('designer.buttonBar.roles', TextOf(TAtlasDesignerShellTextId.SettingsDesignerButtonBarRoles));
  Switch('designer.duplicateRow', TextOf(TAtlasDesignerShellTextId.SettingsDesignerDuplicateRow));
  Switch('designer.duplicateRow.shareEvents', TextOf(TAtlasDesignerShellTextId.SettingsDesignerDuplicateShare));
  Number('designer.duplicateRow.defaultGap', TextOf(TAtlasDesignerShellTextId.SettingsDesignerDuplicateGap));
  Switch('designer.insertSpace', TextOf(TAtlasDesignerShellTextId.SettingsDesignerInsertSpace));
  Switch('designer.insertSpace.growParent', TextOf(TAtlasDesignerShellTextId.SettingsDesignerInsertSpaceGrow));
  Switch('designer.fitContainer', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFitContainer));
  Number('designer.fitContainer.padding', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFitContainerPadding));
  Switch('designer.fitContainer.alignTopLeft', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFitContainerTopLeft));
  Switch('designer.nearAlignment', TextOf(TAtlasDesignerShellTextId.SettingsDesignerNearAlignment));
  Number('designer.nearAlignment.tolerance', TextOf(TAtlasDesignerShellTextId.SettingsDesignerNearTolerance));
  Switch('designer.nearAlignment.baseline', TextOf(TAtlasDesignerShellTextId.SettingsDesignerNearBaseline));
  Line('designer.nearAlignment.ignoreClasses', TextOf(TAtlasDesignerShellTextId.SettingsDesignerNearIgnore));
  Switch('designer.defaultSizes', TextOf(TAtlasDesignerShellTextId.SettingsDesignerDefaultSizes));
  Line('designer.defaultSizes.table', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSizesTable));
  Switch('designer.defaultSizes.applyOnInsert', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSizesOnInsert));
  Switch('designer.defaultSizes.markDeviations', TextOf(TAtlasDesignerShellTextId.SettingsDesignerSizesMark));
end;

procedure TAtlasDesignerSettingsSection.BuildViewRows;
begin
  Switch('designer.measureDistances', TextOf(TAtlasDesignerShellTextId.SettingsMeasureDistances));
  Switch('designer.measureAltKey', TextOf(TAtlasDesignerShellTextId.SettingsMeasureAltKey));
  Switch('designer.resizePreview', TextOf(TAtlasDesignerShellTextId.SettingsResizePreview));
  Line('designer.resizePreviewSizes', TextOf(TAtlasDesignerShellTextId.SettingsResizeSizes));
  Switch('designer.resizePreviewShowAnchors', TextOf(TAtlasDesignerShellTextId.SettingsResizeAnchors));
  Switch('designer.scalePreview', TextOf(TAtlasDesignerShellTextId.SettingsScalePreview));
  Line('designer.scalePreviewLevels', TextOf(TAtlasDesignerShellTextId.SettingsScaleLevels));
  Line('designer.scalePreviewScreens', TextOf(TAtlasDesignerShellTextId.SettingsScaleScreens));
  Number('designer.longTextFactor', TextOf(TAtlasDesignerShellTextId.SettingsLongTextFactor));
  Switch('designer.nameSuggest', TextOf(TAtlasDesignerShellTextId.SettingsNameSuggest));
  Line('designer.nameSuggestSources', TextOf(TAtlasDesignerShellTextId.SettingsNameSources));
  Choice('designer.nameSuggestUmlauts', TextOf(TAtlasDesignerShellTextId.SettingsNameUmlauts),
    [TextOf(TAtlasDesignerShellTextId.SettingsNameReplace),
    TextOf(TAtlasDesignerShellTextId.SettingsNameRemove)], ['replace', 'remove']);
  Switch('designer.nameSuggestRenameHandlers', TextOf(TAtlasDesignerShellTextId.SettingsNameHandlers));
  Line('designer.nameSuggestPrefixes', TextOf(TAtlasDesignerShellTextId.SettingsNamePrefixes));
  Switch('designer.structure', TextOf(TAtlasDesignerShellTextId.SettingsStructure));
  Switch('designer.structureHideOnForm', TextOf(TAtlasDesignerShellTextId.SettingsStHide));
  Switch('designer.structureReparent', TextOf(TAtlasDesignerShellTextId.SettingsStReparent));
  Switch('designer.dataBindings', TextOf(TAtlasDesignerShellTextId.SettingsDataBindings));
  Switch('designer.extractFrame', TextOf(TAtlasDesignerShellTextId.SettingsExtractFrame));
  Switch('designer.eventMap', TextOf(TAtlasDesignerShellTextId.SettingsEventMap));
  Switch('designer.rememberButtons', TextOf(TAtlasDesignerShellTextId.SettingsRememberButtons));
  BuildLayoutRows;
end;

procedure TAtlasDesignerSettingsSection.BuildLayoutRows;
begin
  Switch('designer.layout', TextOf(TAtlasDesignerShellTextId.SettingsDesktopLayout));
  FLayouts := nil;
  if Assigned(FLayoutNames) then
  begin
    FLayouts := FLayoutNames();
  end;
  FLayoutName := OwnChoice(TextOf(TAtlasDesignerShellTextId.SettingsDesktopName), FLayouts,
    TArray<string>.Create(cLayoutNameKey));
  if FLayoutName <> nil then
  begin
    FLayoutName.Style := csDropDown;
  end;
  Choice('designer.layout.returnTo', TextOf(TAtlasDesignerShellTextId.SettingsDesktopReturn),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesktopPrevious),
    TextOf(TAtlasDesignerShellTextId.SettingsDesktopDefault)],
    [TAtlasDesignerSettings.cDesignerLayoutPrevious, TAtlasDesignerSettings.cDesignerLayoutDefault]);
  Switch('designer.layout.skipWhileDebugging', TextOf(TAtlasDesignerShellTextId.SettingsDesktopSkipDebug));
end;

procedure TAtlasDesignerSettingsSection.BuildToolRows;
begin
  Switch('designer.zOrder', TextOf(TAtlasDesignerShellTextId.SettingsDesignerZOrder));
  Switch('designer.zOrder.shortcuts', TextOf(TAtlasDesignerShellTextId.SettingsDesignerZOrderShortcuts));
  Switch('designer.zOrder.includeParents', TextOf(TAtlasDesignerShellTextId.SettingsDesignerZOrderParents));
  Switch('designer.propertyPainter', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPainter));
  Line('designer.propertyPainter.defaultGroups', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPainterGroups));
  Switch('designer.propertyPainter.rememberPerClass',
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerPainterRemember));
  Switch('designer.suggestAnchors', TextOf(TAtlasDesignerShellTextId.SettingsDesignerAnchors));
  Number('designer.suggestAnchors.edgeDistance', TextOf(TAtlasDesignerShellTextId.SettingsDesignerAnchorsEdge));
  Switch('designer.suggestAnchors.keepExisting', TextOf(TAtlasDesignerShellTextId.SettingsDesignerAnchorsKeep));
  Line('designer.suggestAnchors.fillClasses', TextOf(TAtlasDesignerShellTextId.SettingsDesignerAnchorsFill));
  Switch('designer.textTable', TextOf(TAtlasDesignerShellTextId.SettingsDesignerTexts));
  Line('designer.textTable.checks', TextOf(TAtlasDesignerShellTextId.SettingsDesignerTextsChecks));
  Line('designer.textTable.synonyms', TextOf(TAtlasDesignerShellTextId.SettingsDesignerTextsSynonyms));
  Line('designer.textTable.excludeProperties', TextOf(TAtlasDesignerShellTextId.SettingsDesignerTextsExclude));
  Switch('designer.undo', TextOf(TAtlasDesignerShellTextId.SettingsDesignerUndo));
  Number('designer.undoSteps', TextOf(TAtlasDesignerShellTextId.SettingsDesignerUndoSteps));
  BuildPairRows;
end;

procedure TAtlasDesignerSettingsSection.BuildPairRows;
begin
  Switch('designer.labelPairs', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairs));
  Switch('designer.labelPairs.baseline', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsBaseline));
  Switch('designer.labelPairs.focusControl', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsFocus));
  Switch('designer.labelPairs.moveTogether', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsMove));
  Number('designer.labelPairs.pairDistance', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsDistance));
  Choice('designer.labelPairs.newLabelPosition', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsPosition),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsLeft),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsAbove)],
    [TAtlasDesignerSettings.cLabelLeft, TAtlasDesignerSettings.cLabelAbove]);
  Line('designer.labelPairs.abbreviations', TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsAbbreviations));
  Switch('designer.arrangeForm', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGrid));
  Number('designer.arrangeForm.rowGap', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGridRowGap));
  Number('designer.arrangeForm.labelGap', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGridLabelGap));
  Choice('designer.arrangeForm.labelAlign', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGridAlign),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerGridLeft),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerGridRight),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerPairsAbove)],
    [TAtlasDesignerSettings.cGridLabelLeft, TAtlasDesignerSettings.cGridLabelRight,
    TAtlasDesignerSettings.cGridLabelAbove]);
  Switch('designer.arrangeForm.equalFieldWidth', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGridEqual));
  Switch('designer.arrangeForm.twoPerRow', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGridTwo));
  Switch('designer.arrangeForm.setTabOrder', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGridTabOrder));
  Switch('designer.wrapInContainer', TextOf(TAtlasDesignerShellTextId.SettingsDesignerWrap));
  Number('designer.wrapInContainer.padding', TextOf(TAtlasDesignerShellTextId.SettingsDesignerWrapPadding));
  Line('designer.wrapInContainer.defaultClass', TextOf(TAtlasDesignerShellTextId.SettingsDesignerWrapDefault));
  Line('designer.wrapInContainer.classes', TextOf(TAtlasDesignerShellTextId.SettingsDesignerWrapClasses));
  Switch('designer.fontsColors', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFonts));
  Switch('designer.fontsColors.restoreParent', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFontsRestore));
  Line('designer.fontsColors.ignoreColors', TextOf(TAtlasDesignerShellTextId.SettingsDesignerFontsIgnore));
  Switch('designer.groups', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGroups));
  Choice('designer.groups.memberClick', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGroupsClick),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerGroupsAlt),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerGroupsDouble)],
    [TAtlasDesignerSettings.cDesignerGroupsAltClick, TAtlasDesignerSettings.cDesignerGroupsDoubleClick]);
  Choice('designer.groups.storage', TextOf(TAtlasDesignerShellTextId.SettingsDesignerGroupsStorage),
    [TextOf(TAtlasDesignerShellTextId.SettingsDesignerSetsLocal),
    TextOf(TAtlasDesignerShellTextId.SettingsDesignerSetsShared)],
    [TAtlasDesignerSettings.cDesignerSetsLocal, TAtlasDesignerSettings.cDesignerSetsShared]);
  Switch('designer.inlineCaption', TextOf(TAtlasDesignerShellTextId.SettingsDesignerCaption));
  Switch('designer.inlineCaption.slowDoubleClick', TextOf(TAtlasDesignerShellTextId.SettingsDesignerCaptionSlow));
  Switch('designer.inlineCaption.autoWidth', TextOf(TAtlasDesignerShellTextId.SettingsDesignerCaptionWidth));
  Key('designer.inlineCaption.key', TextOf(TAtlasDesignerShellTextId.SettingsDesignerCaptionKey));
  Line('designer.inlineCaption.properties', TextOf(TAtlasDesignerShellTextId.SettingsDesignerCaptionMap));
end;

procedure TAtlasDesignerSettingsSection.BuildButtonRows;
begin
  Switch('designer.gapHandles', TextOf(TAtlasDesignerShellTextId.SettingsGapHandles));
  Line('designer.gapHandles.snapValues', TextOf(TAtlasDesignerShellTextId.SettingsGapSnap));
  Choice('designer.gapHandles.anchor', TextOf(TAtlasDesignerShellTextId.SettingsGapAnchor),
    [TextOf(TAtlasDesignerShellTextId.SettingsGapCenter),
    TextOf(TAtlasDesignerShellTextId.SettingsGapFirst),
    TextOf(TAtlasDesignerShellTextId.SettingsGapLast)],
    [TAtlasDesignerSettings.cGapAnchorCenter, TAtlasDesignerSettings.cGapAnchorFirst,
    TAtlasDesignerSettings.cGapAnchorLast]);
  Switch('designer.multiResize', TextOf(TAtlasDesignerShellTextId.SettingsResize));
  Choice('designer.multiResize.mode', TextOf(TAtlasDesignerShellTextId.SettingsResizeMode),
    [TextOf(TAtlasDesignerShellTextId.SettingsResizeDelta),
    TextOf(TAtlasDesignerShellTextId.SettingsResizeAlign)],
    [TAtlasDesignerSettings.cResizeModeDelta, TAtlasDesignerSettings.cResizeModeAlign]);
  Switch('designer.multiResize.leftTopHandles', TextOf(TAtlasDesignerShellTextId.SettingsResizeLeftTop));
  Switch('designer.selectionBar', TextOf(TAtlasDesignerShellTextId.SettingsBar));
  Choice('designer.selectionBar.mode', TextOf(TAtlasDesignerShellTextId.SettingsBarMode),
    [TextOf(TAtlasDesignerShellTextId.SettingsBarAuto),
    TextOf(TAtlasDesignerShellTextId.SettingsBarShortcut)],
    [TAtlasDesignerSettings.cSelectionBarAuto, TAtlasDesignerSettings.cSelectionBarShortcut]);
  Number('designer.selectionBar.delayMs', TextOf(TAtlasDesignerShellTextId.SettingsBarDelay));
  Line('designer.selectionBar.items', TextOf(TAtlasDesignerShellTextId.SettingsBarItems));
  Key('designer.selectionBar.key', TextOf(TAtlasDesignerShellTextId.SettingsBarKey));
  Switch('designer.magnifier', TextOf(TAtlasDesignerShellTextId.SettingsMag));
  Number('designer.magnifier.zoom', TextOf(TAtlasDesignerShellTextId.SettingsMagZoom));
  Switch('designer.magnifier.grid', TextOf(TAtlasDesignerShellTextId.SettingsMagGrid));
  Switch('designer.magnifier.edges', TextOf(TAtlasDesignerShellTextId.SettingsMagEdges));
  Key('designer.magnifier.key', TextOf(TAtlasDesignerShellTextId.SettingsMagKey));
end;

end.
