/// <summary>Reiter „Editor“, Anzeige der Editor-Funktionen im Optionsdialog.</summary>
/// <remarks>
/// Reiter „Editor“, Anzeige der Editor-Funktionen: Tooltip und XMLDoc, Paarfarben und Blocklinien, lokale Routinen,
/// Inlay Hints, Blockende, uses abblenden, Editorleiste (#1101) mit „Leiste anpassen …“, mitlaufender Kopf (#506),
/// Minimap (#873), Atlas-Spalte (#768) und gleiche Stellen (#709). Die Einstellungen liest nur das Modul; fehlt es,
/// fehlen die Zeilen, die Werte bleiben gespeichert (#1455). Brotkrumen, Statusleiste, Aufrufdiagramm und
/// Maustasten stehen weiter bei Base, Änderungsmarken bei der Versionsverwaltung.</remarks>
unit Atlas.IDE.Editor.Shell.SettingsSection.View;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  /// <summary>Anzeige im Editor auf dem Reiter „Editor“ (#2929).</summary>
  TAtlasEditorViewSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.editor';
    cAreaId = 'Editor';
    cToolbarItemsKey = 'editor.toolbar.items';
  private
    /// <summary>Besitzer der eigenen Elemente in den Zeilen der Seite; frei in Close.</summary>
    FOwner: TComponent;
    FToolbarPosition: TAtlasChoiceBox;
    FToolbarItems: TEdit;
    FToolbarLabels: TCheckBox;
    FToolbarCustomize: TButton;
    FMinimapRender: TAtlasChoiceBox;
    FOnCustomizeToolbar: TAtlasToolbarCustomizeFunc;
    /// <summary>Tooltip, Aktionen und Erklärungen im Hover und XMLDoc.</summary>
    procedure BuildHover;
    /// <summary>Paarfarben, Blocklinien, lokale Routinen und inaktive Zweige.</summary>
    procedure BuildPairs;
    /// <summary>Inlay Hints, Blockende und uses abblenden.</summary>
    procedure BuildHints;
    procedure BuildToolbar;
    /// <summary>Mitlaufender Kopf mit Zeilenzahl und Arten der Blöcke.</summary>
    procedure BuildStickyScroll;
    /// <summary>Minimap: Darstellung, Maße, Seite, Schieber, Überschriften und Marken.</summary>
    procedure BuildMinimap;
    /// <summary>Atlas-Spalte in der Zeilenleiste und gleicher Text wie die Markierung.</summary>
    procedure BuildGutter;
    procedure ToolbarCustomizeClick(Sender: TObject);
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>„Leiste anpassen …“ der Editorleiste (#1101); setzt der Anbieter
    /// (Atlas.IDE.Editor.Shell.SettingsProvider). nil = der Knopf tut nichts.</summary>
    property OnCustomizeToolbar: TAtlasToolbarCustomizeFunc read FOnCustomizeToolbar write FOnCustomizeToolbar;
    /// <summary>Zum Testen.</summary>
    property ToolbarItemsEdit: TEdit read FToolbarItems;
    /// <summary>Auswahl der Position der Editorleiste.</summary>
    property ToolbarPositionBox: TAtlasChoiceBox read FToolbarPosition;
    /// <summary>Häkchen für Beschriftungen der Editorleiste.</summary>
    property ToolbarLabelsCheck: TCheckBox read FToolbarLabels;
    /// <summary>Knopf „Leiste anpassen …“.</summary>
    property ToolbarCustomizeButton: TButton read FToolbarCustomize;
    /// <summary>Auswahl der Darstellung der Minimap.</summary>
    property MinimapRender: TAtlasChoiceBox read FMinimapRender;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  Vcl.Controls,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Editor.RoutineNesting,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets,
  Atlas.IDE.Editor.Shell.Texts;

const
  // Zeile mit dem Knopf „Anpassen …“ in Pixeln bei 96 dpi: Höhe und Breite des Knopfs.
  cCustomizeRowHeight = 32;
  cCustomizeWidth = 180;

function Txt(AId: TAtlasEditorTextId): string;
begin
  Result := TAtlasEditorStrings.Text(AId);
end;

/// <summary>Werte von hints.xmlDocExpand in der Reihenfolge der Auswahl.</summary>
function XmlDocExpandValues: TArray<string>;
var
  mExpand: TAtlasDocExpand;
begin
  Result := nil;
  for mExpand := Low(TAtlasDocExpand) to High(TAtlasDocExpand) do
  begin
    Result := Result + [TAtlasDocDisplay.ExpandName(mExpand)];
  end;
end;

/// <summary>Werte von highlight.nestedRoutines in der Reihenfolge der Auswahl.</summary>
function NestedRoutineValues: TArray<string>;
var
  mStyle: TAtlasNestedRoutineStyle;
begin
  Result := nil;
  for mStyle := Low(TAtlasNestedRoutineStyle) to High(TAtlasNestedRoutineStyle) do
  begin
    Result := Result + [TAtlasRoutineNesting.cStyleNames[mStyle]];
  end;
end;

function ToolbarPositionValues: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(cAtlasToolbarPositions) do
  begin
    Result := Result + [cAtlasToolbarPositions[mIndex]];
  end;
end;

{ TAtlasEditorViewSection }

function TAtlasEditorViewSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasEditorViewSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasEditorViewSection.BuildHover;
begin
  Switch('editor.hoverTooltip', Txt(TAtlasEditorTextId.SettingsHover));
  // Aktionszeile unter Befunden im Hover (#909).
  Switch('hover.problemActions', Txt(TAtlasEditorTextId.SettingsHoverProblemActions));
  // Compilermeldungen erklären (#54).
  Switch('hover.explainMessages', Txt(TAtlasEditorTextId.SettingsHoverExplainMessages));
  // „Erklären“ an der Stelle (#2618).
  Switch('hover.explainAtLocation', Txt(TAtlasEditorTextId.SettingsHoverExplainAtLocation));
  // Beispiel falsch/richtig aus dem Regelkatalog im Befund-Hover (#145).
  Switch('hover.ruleExamples', Txt(TAtlasEditorTextId.SettingsHoverRuleExamples));
  // Rollbereich der published-Mitglieder (#1841).
  Number('hover.membersMaxLines', Txt(TAtlasEditorTextId.SettingsHoverMembersMaxLines));
  // Parameter und Rückgabe immer offen (#1919).
  Switch('hover.signatureParams', Txt(TAtlasEditorTextId.SettingsHoverSignatureParams));
  // XMLDoc in Tooltip und Detailpanel (#654, #770): zu- oder aufgeklappt beim Öffnen.
  Choice('hints.xmlDocExpand', Txt(TAtlasEditorTextId.SettingsXmlDocExpand),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsXmlDocCollapsed), Txt(TAtlasEditorTextId.SettingsXmlDocLast),
    Txt(TAtlasEditorTextId.SettingsXmlDocExpanded)), XmlDocExpandValues);
  Number('hints.xmlDocMaxLines', Txt(TAtlasEditorTextId.SettingsXmlDocMaxLines));
end;

procedure TAtlasEditorViewSection.BuildPairs;
begin
  Switch('highlight.pairColors', Txt(TAtlasEditorTextId.SettingsPairs));
  Switch('highlight.pairGuides', Txt(TAtlasEditorTextId.SettingsPairGuides));
  // Anweisungen mitfärben, Linienbreite und Deckkraft (#653); wirken nur mit der Paarfärbung.
  Switch('highlight.pairOwners', Txt(TAtlasEditorTextId.SettingsPairOwners));
  Number('highlight.pairGuideWidth', Txt(TAtlasEditorTextId.SettingsPairGuideWidth));
  Number('highlight.pairGuideOpacity', Txt(TAtlasEditorTextId.SettingsPairGuideOpacity));
  // Lokale Routinen abheben (#1788): Färbung und Band getrennt.
  Choice('highlight.nestedRoutines', Txt(TAtlasEditorTextId.SettingsNestedRoutines),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsNestedRoutinesOuter),
    Txt(TAtlasEditorTextId.SettingsNestedRoutinesDeeper), Txt(TAtlasEditorTextId.SettingsNestedRoutinesColor)),
    NestedRoutineValues);
  Switch('highlight.nestedRoutineBand', Txt(TAtlasEditorTextId.SettingsNestedRoutineBand));
  Switch('highlight.inactiveDim', Txt(TAtlasEditorTextId.SettingsInactiveDim));
end;

procedure TAtlasEditorViewSection.BuildHints;
begin
  Switch('inlayHints.parameterNames', Txt(TAtlasEditorTextId.SettingsInlayHints));
  // Typmarken von Inline-Variablen (#453), unabhängig von den Parameternamen.
  Switch('inlayHints.inferredTypes', Txt(TAtlasEditorTextId.SettingsInlayTypeHints));
  // Symbole aus Include-Dateien hinter {$I} (#860).
  Switch('inlayHints.includeDefines', Txt(TAtlasEditorTextId.SettingsInlayDefineHints));
  // Code hinter Steuerzeichen wie ^C (#862).
  Switch('inlayHints.controlChars', Txt(TAtlasEditorTextId.SettingsInlayCharHints));
  // Marke „braucht kein Self“ hinter Methoden, die Self nicht brauchen (#686).
  Switch('inlayHints.methodKind', Txt(TAtlasEditorTextId.SettingsInlayMethodHints));
  // Beschriftung hinter dem end langer Blöcke (#620).
  Switch('editor.blockEndLabels', Txt(TAtlasEditorTextId.SettingsBlockEndLabels));
  Number('editor.blockEndLabels.minLines', Txt(TAtlasEditorTextId.SettingsBlockEndLabelsMinLines));
  Switch('editor.dimUnusedUses', Txt(TAtlasEditorTextId.SettingsDimUnusedUses));
  Switch('editor.highlightMovableUses', Txt(TAtlasEditorTextId.SettingsHighlightMovableUses));
end;

/// <summary>Atlas-Editorleiste (#1101): Position, Einträge mit Anpassen-Knopf, Beschriftungen.</summary>
procedure TAtlasEditorViewSection.BuildToolbar;
var
  mRow: TWinControl;
begin
  Switch('editor.toolbar', Txt(TAtlasEditorTextId.SettingsEditorToolbar));
  FToolbarPosition := Choice('editor.toolbar.position', TAtlasStrings.Text(TAtlasTextId.EditorToolbarPosition),
    TArray<string>.Create(TAtlasStrings.Text(TAtlasTextId.EditorToolbarPositionBelow),
    TAtlasStrings.Text(TAtlasTextId.EditorToolbarPositionAbove),
    TAtlasStrings.Text(TAtlasTextId.EditorToolbarPositionInline)), ToolbarPositionValues);
  // Eigenes Feld: Save schreibt die Belegung bereinigt.
  FToolbarItems := OwnText(Txt(TAtlasEditorTextId.SettingsEditorToolbarItems),
    TArray<string>.Create(cToolbarItemsKey));
  mRow := Host.AddRow(cCustomizeRowHeight, nil) as TWinControl;
  FToolbarCustomize := TAtlasSettingsPageSheets.NewRowButton(FOwner, mRow, 0, cCustomizeWidth,
    Txt(TAtlasEditorTextId.SettingsEditorToolbarCustomize), ToolbarCustomizeClick);
  Host.Attach(mRow, FToolbarItems);
  Switch('editor.toolbar.returnButton', Txt(TAtlasEditorTextId.SettingsEditorToolbarReturnButton));
  FToolbarLabels := Switch('editor.toolbar.labels', TAtlasStrings.Text(TAtlasTextId.EditorToolbarLabels));
end;

procedure TAtlasEditorViewSection.BuildStickyScroll;
begin
  // Mitlaufender Kopf (#506).
  Switch('editor.stickyScroll', Txt(TAtlasEditorTextId.SettingsStickyScroll));
  Number('editor.stickyScrollMaxLines', Txt(TAtlasEditorTextId.SettingsStickyScrollMaxLines));
  Switch('editor.stickyScrollTypes', Txt(TAtlasEditorTextId.SettingsStickyScrollTypes));
  Switch('editor.stickyScrollRoutines', Txt(TAtlasEditorTextId.SettingsStickyScrollRoutines));
  Switch('editor.stickyScrollBlocks', Txt(TAtlasEditorTextId.SettingsStickyScrollBlocks));
  Switch('editor.stickyScrollLoops', Txt(TAtlasEditorTextId.SettingsStickyScrollLoops));
  Switch('editor.stickyScrollTry', Txt(TAtlasEditorTextId.SettingsStickyScrollTry));
  Switch('editor.stickyScrollCase', Txt(TAtlasEditorTextId.SettingsStickyScrollCase));
  Switch('editor.stickyScrollWith', Txt(TAtlasEditorTextId.SettingsStickyScrollWith));
  Number('editor.stickyScrollBlockMinLines', Txt(TAtlasEditorTextId.SettingsStickyScrollBlockMinLines));
end;

procedure TAtlasEditorViewSection.BuildMinimap;
begin
  // Minimap neben der Scrollleiste (#873).
  Switch('editor.minimap', Txt(TAtlasEditorTextId.SettingsMinimap));
  FMinimapRender := Choice('editor.minimap.render', Txt(TAtlasEditorTextId.SettingsMinimapRender),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsMinimapBlocks),
    Txt(TAtlasEditorTextId.SettingsMinimapCharacters)), TArray<string>.Create('blocks', 'characters'));
  Number('editor.minimap.width', Txt(TAtlasEditorTextId.SettingsMinimapWidth));
  Number('editor.minimap.scale', Txt(TAtlasEditorTextId.SettingsMinimapScale));
  Number('editor.minimap.maxColumn', Txt(TAtlasEditorTextId.SettingsMinimapMaxColumn));
  Choice('editor.minimap.side', Txt(TAtlasEditorTextId.SettingsMinimapSide),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsMinimapRight), Txt(TAtlasEditorTextId.SettingsMinimapLeft)),
    TArray<string>.Create('right', 'left'));
  Choice('editor.minimap.showSlider', Txt(TAtlasEditorTextId.SettingsMinimapSlider),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsMinimapSliderAlways),
    Txt(TAtlasEditorTextId.SettingsMinimapSliderHover)), TArray<string>.Create('always', 'mouseover'));
  Switch('editor.minimap.sectionHeaders', Txt(TAtlasEditorTextId.SettingsMinimapHeaders));
  Switch('editor.minimap.highlightMethod', Txt(TAtlasEditorTextId.SettingsMinimapMethod));
  Switch('editor.minimap.markers', Txt(TAtlasEditorTextId.SettingsMinimapMarkers));
  Switch('editor.minimap.clickJumps', Txt(TAtlasEditorTextId.SettingsMinimapClickJumps));
end;

procedure TAtlasEditorViewSection.BuildGutter;
begin
  // Atlas-Spalte in der Zeilenleiste (#768): Hauptschalter und je Symbolart ein Häkchen.
  Switch('editor.gutterColumn', Txt(TAtlasEditorTextId.SettingsGutterColumn));
  Switch('editor.gutterColumn.problems', Txt(TAtlasEditorTextId.SettingsGutterColumnProblems));
  Switch('editor.gutterColumn.codeActions', Txt(TAtlasEditorTextId.SettingsGutterColumnActions));
  Switch('editor.gutterColumn.overrides', Txt(TAtlasEditorTextId.SettingsGutterColumnOverrides));
  // Gleichen Text wie die Markierung hervorheben (#709).
  Switch('highlight.selectionMatches', Txt(TAtlasEditorTextId.SettingsSelectionMatches));
  Number('highlight.selectionMatches.minLength', Txt(TAtlasEditorTextId.SettingsSelectionMatchesMinLength));
  Switch('highlight.selectionMatches.caseSensitive', Txt(TAtlasEditorTextId.SettingsSelectionMatchesCase));
  Switch('highlight.selectionMatches.wholeWord', Txt(TAtlasEditorTextId.SettingsSelectionMatchesWholeWord));
  Switch('highlight.selectionMatches.navigateF3', Txt(TAtlasEditorTextId.SettingsSelectionMatchesF3));
  Number('highlight.selectionMatches.maxMatches', Txt(TAtlasEditorTextId.SettingsSelectionMatchesMax));
end;

procedure TAtlasEditorViewSection.BuildRows;
begin
  FreeAndNil(FOwner);
  FOwner := TComponent.Create(nil);
  BuildHover;
  BuildPairs;
  BuildHints;
  BuildToolbar;
  BuildStickyScroll;
  BuildMinimap;
  BuildGutter;
end;

procedure TAtlasEditorViewSection.Load(const AValues: IAtlasSettingsValues);
begin
  inherited Load(AValues);
  if Closed then
  begin
    Exit;
  end;
  FToolbarItems.Text := AValues.ReadString(cToolbarItemsKey);
end;

procedure TAtlasEditorViewSection.Save(const AValues: IAtlasSettingsValues);
begin
  inherited Save(AValues);
  if Closed then
  begin
    Exit;
  end;
  AValues.WriteString(cToolbarItemsKey, TAtlasToolbarItems.Normalize(FToolbarItems.Text));
end;

/// <summary>„Leiste anpassen …“ (#1101): Dialog auf den Werten der Seite; übernommen wird erst mit OK der Optionen.
/// </summary>
procedure TAtlasEditorViewSection.ToolbarCustomizeClick(Sender: TObject);
var
  mLayout: TAtlasToolbarArrangement;
begin
  if Closed or not Assigned(FOnCustomizeToolbar) then
  begin
    Exit;
  end;
  mLayout.Items := FToolbarItems.Text;
  mLayout.Labels := FToolbarLabels.Checked;
  mLayout.Position := cAtlasToolbarPositions[EnsureRange(FToolbarPosition.Choice, 0, High(cAtlasToolbarPositions))];
  if not FOnCustomizeToolbar(mLayout) then
  begin
    Exit;
  end;
  FToolbarItems.Text := mLayout.Items;
  FToolbarLabels.Checked := mLayout.Labels;
  FToolbarPosition.Choice := Max(0, IndexText(mLayout.Position, cAtlasToolbarPositions));
  Host.Changed;
end;

procedure TAtlasEditorViewSection.Close;
begin
  FToolbarPosition := nil;
  FToolbarItems := nil;
  FToolbarLabels := nil;
  FToolbarCustomize := nil;
  FMinimapRender := nil;
  FreeAndNil(FOwner);
  inherited Close;
end;

end.
