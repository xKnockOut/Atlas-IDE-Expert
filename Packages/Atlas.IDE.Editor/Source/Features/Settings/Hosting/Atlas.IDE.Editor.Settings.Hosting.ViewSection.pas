/// <summary>Reiter „Editor“, Anzeige der Editor-Funktionen im Optionsdialog.</summary>
/// <remarks>
/// Reiter „Editor“, Anzeige der Editor-Funktionen: Tooltip und XMLDoc, Paarfarben und Blocklinien, lokale Routinen,
/// Inlay Hints, Blockende, uses abblenden, Editorleiste (#1101) mit „Leiste anpassen …“, mitlaufender Kopf (#506),
/// Minimap (#873), Atlas-Spalte (#768) und gleiche Stellen (#709). Die Einstellungen liest nur das Modul; fehlt es,
/// fehlen die Zeilen, die Werte bleiben gespeichert (#1455). Brotkrumen, Statusleiste, Aufrufdiagramm und
/// Maustasten stehen weiter bei Base, Änderungsmarken bei der Versionsverwaltung.</remarks>
unit Atlas.IDE.Editor.Settings.Hosting.ViewSection;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Editor.Settings.Contract;

type
  /// <summary>Anzeige im Editor auf dem Reiter „Editor“ (#2929).</summary>
  TAtlasEditorViewSection = class(TAtlasOptionsSection)
  public const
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
    FOnCustomizeToolbar: TAtlasToolbarPageCustomize;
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
    /// <summary>Neuer Abschnitt, dessen Knopf „Leiste anpassen …“ (#1101) ACustomize aufruft; nil = der Knopf tut
    /// nichts.</summary>
    class function New(const ACustomize: TAtlasToolbarPageCustomize): TAtlasEditorViewSection; static;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Feld für die Knöpfe der Editorleiste (zum Testen).</summary>
    [TestSeam]
    property ToolbarItemsEdit: TEdit read FToolbarItems;
    /// <summary>Auswahl der Position der Editorleiste.</summary>
    [TestSeam]
    property ToolbarPositionBox: TAtlasChoiceBox read FToolbarPosition;
    /// <summary>Knopf „Leiste anpassen …“.</summary>
    [TestSeam]
    property ToolbarCustomizeButton: TButton read FToolbarCustomize;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  Vcl.Controls,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Editor.Framework.PairColors.RoutineNesting,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.Vcl.Options.RowButton,
  Atlas.IDE.Editor.Settings.Hosting.Texts;

const
  // Zeile mit dem Knopf „Anpassen …“ in Pixeln bei 96 dpi: Höhe und Breite des Knopfs.
  cCustomizeRowHeight = 32;
  cCustomizeWidth = 180;

function Txt(AId: TAtlasEditorPageTextId): string;
begin
  Result := TAtlasEditorPageStrings.Text(AId);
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

class function TAtlasEditorViewSection.New(const ACustomize: TAtlasToolbarPageCustomize): TAtlasEditorViewSection;
begin
  Result := TAtlasEditorViewSection.Create;
  Result.FOnCustomizeToolbar := ACustomize;
end;

function TAtlasEditorViewSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasEditorViewSection.BuildHover;
begin
  Switch('editor.hoverTooltip', Txt(TAtlasEditorPageTextId.Hover));
  // Aktionszeile unter Befunden im Hover (#909).
  Switch('hover.problemActions', Txt(TAtlasEditorPageTextId.HoverProblemActions));
  // Compilermeldungen erklären (#54).
  Switch('hover.explainMessages', Txt(TAtlasEditorPageTextId.HoverExplainMessages));
  // „Erklären“ an der Stelle (#2618).
  Switch('hover.explainAtLocation', Txt(TAtlasEditorPageTextId.HoverExplainAtLocation));
  // Beispiel falsch/richtig aus dem Regelkatalog im Befund-Hover (#145).
  Switch('hover.ruleExamples', Txt(TAtlasEditorPageTextId.HoverRuleExamples));
  // Rollbereich der published-Mitglieder (#1841).
  Number('hover.membersMaxLines', Txt(TAtlasEditorPageTextId.HoverMembersMaxLines));
  // Parameter und Rückgabe immer offen (#1919).
  Switch('hover.signatureParams', Txt(TAtlasEditorPageTextId.HoverSignatureParams));
  // XMLDoc in Tooltip und Detailpanel (#654, #770): zu- oder aufgeklappt beim Öffnen.
  Choice('hints.xmlDocExpand', Txt(TAtlasEditorPageTextId.XmlDocExpand),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.XmlDocCollapsed), Txt(TAtlasEditorPageTextId.XmlDocLast),
    Txt(TAtlasEditorPageTextId.XmlDocExpanded)), XmlDocExpandValues);
  Number('hints.xmlDocMaxLines', Txt(TAtlasEditorPageTextId.XmlDocMaxLines));
end;

procedure TAtlasEditorViewSection.BuildPairs;
begin
  Switch('highlight.pairColors', Txt(TAtlasEditorPageTextId.Pairs));
  Switch('highlight.pairGuides', Txt(TAtlasEditorPageTextId.PairGuides));
  // Anweisungen mitfärben, Linienbreite und Deckkraft (#653); wirken nur mit der Paarfärbung.
  Switch('highlight.pairOwners', Txt(TAtlasEditorPageTextId.PairOwners));
  Number('highlight.pairGuideWidth', Txt(TAtlasEditorPageTextId.PairGuideWidth));
  Number('highlight.pairGuideOpacity', Txt(TAtlasEditorPageTextId.PairGuideOpacity));
  // Lokale Routinen abheben (#1788): Färbung und Band getrennt.
  Choice('highlight.nestedRoutines', Txt(TAtlasEditorPageTextId.NestedRoutines),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.NestedRoutinesOuter),
    Txt(TAtlasEditorPageTextId.NestedRoutinesDeeper), Txt(TAtlasEditorPageTextId.NestedRoutinesColor)),
    NestedRoutineValues);
  Switch('highlight.nestedRoutineBand', Txt(TAtlasEditorPageTextId.NestedRoutineBand));
  Switch('highlight.inactiveDim', Txt(TAtlasEditorPageTextId.InactiveDim));
end;

procedure TAtlasEditorViewSection.BuildHints;
begin
  Switch('inlayHints.parameterNames', Txt(TAtlasEditorPageTextId.InlayHints));
  // Typmarken von Inline-Variablen (#453), unabhängig von den Parameternamen.
  Switch('inlayHints.inferredTypes', Txt(TAtlasEditorPageTextId.InlayTypeHints));
  // Symbole aus Include-Dateien hinter {$I} (#860).
  Switch('inlayHints.includeDefines', Txt(TAtlasEditorPageTextId.InlayDefineHints));
  // Code hinter Steuerzeichen wie ^C (#862).
  Switch('inlayHints.controlChars', Txt(TAtlasEditorPageTextId.InlayCharHints));
  // Marke „braucht kein Self“ hinter Methoden, die Self nicht brauchen (#686).
  Switch('inlayHints.methodKind', Txt(TAtlasEditorPageTextId.InlayMethodHints));
  // Beschriftung hinter dem end langer Blöcke (#620).
  Switch('editor.blockEndLabels', Txt(TAtlasEditorPageTextId.BlockEndLabels));
  Number('editor.blockEndLabels.minLines', Txt(TAtlasEditorPageTextId.BlockEndLabelsMinLines));
  Switch('editor.dimUnusedUses', Txt(TAtlasEditorPageTextId.DimUnusedUses));
  Switch('editor.highlightMovableUses', Txt(TAtlasEditorPageTextId.HighlightMovableUses));
end;

/// <summary>Atlas-Editorleiste (#1101): Position, Einträge mit Anpassen-Knopf, Beschriftungen.</summary>
procedure TAtlasEditorViewSection.BuildToolbar;
var
  mRow: TWinControl;
begin
  Switch('editor.toolbar', Txt(TAtlasEditorPageTextId.EditorToolbar));
  FToolbarPosition := Choice('editor.toolbar.position', TAtlasStrings.Text(TAtlasTextId.EditorToolbarPosition),
    TArray<string>.Create(TAtlasStrings.Text(TAtlasTextId.EditorToolbarPositionBelow),
    TAtlasStrings.Text(TAtlasTextId.EditorToolbarPositionAbove),
    TAtlasStrings.Text(TAtlasTextId.EditorToolbarPositionInline)), ToolbarPositionValues);
  // Eigenes Feld: Save schreibt die Belegung bereinigt.
  FToolbarItems := OwnText(Txt(TAtlasEditorPageTextId.EditorToolbarItems),
    TArray<string>.Create(cToolbarItemsKey));
  mRow := Host.AddRow(cCustomizeRowHeight, nil) as TWinControl;
  FToolbarCustomize := TAtlasSettingsRowButton.New(FOwner, mRow, 0, cCustomizeWidth,
    Txt(TAtlasEditorPageTextId.EditorToolbarCustomize), ToolbarCustomizeClick);
  Host.Attach(mRow, FToolbarItems);
  Switch('editor.toolbar.returnButton', Txt(TAtlasEditorPageTextId.EditorToolbarReturnButton));
  FToolbarLabels := Switch('editor.toolbar.labels', TAtlasStrings.Text(TAtlasTextId.EditorToolbarLabels));
end;

procedure TAtlasEditorViewSection.BuildStickyScroll;
begin
  // Mitlaufender Kopf (#506).
  Switch('editor.stickyScroll', Txt(TAtlasEditorPageTextId.StickyScroll));
  Number('editor.stickyScrollMaxLines', Txt(TAtlasEditorPageTextId.StickyScrollMaxLines));
  Switch('editor.stickyScrollTypes', Txt(TAtlasEditorPageTextId.StickyScrollTypes));
  Switch('editor.stickyScrollRoutines', Txt(TAtlasEditorPageTextId.StickyScrollRoutines));
  Switch('editor.stickyScrollBlocks', Txt(TAtlasEditorPageTextId.StickyScrollBlocks));
  Switch('editor.stickyScrollLoops', Txt(TAtlasEditorPageTextId.StickyScrollLoops));
  Switch('editor.stickyScrollTry', Txt(TAtlasEditorPageTextId.StickyScrollTry));
  Switch('editor.stickyScrollCase', Txt(TAtlasEditorPageTextId.StickyScrollCase));
  Switch('editor.stickyScrollWith', Txt(TAtlasEditorPageTextId.StickyScrollWith));
  Number('editor.stickyScrollBlockMinLines', Txt(TAtlasEditorPageTextId.StickyScrollBlockMinLines));
end;

procedure TAtlasEditorViewSection.BuildMinimap;
begin
  // Minimap neben der Scrollleiste (#873).
  Switch('editor.minimap', Txt(TAtlasEditorPageTextId.Minimap));
  FMinimapRender := Choice('editor.minimap.render', Txt(TAtlasEditorPageTextId.MinimapRender),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.MinimapBlocks),
    Txt(TAtlasEditorPageTextId.MinimapCharacters)), TArray<string>.Create('blocks', 'characters'));
  Number('editor.minimap.width', Txt(TAtlasEditorPageTextId.MinimapWidth));
  Number('editor.minimap.scale', Txt(TAtlasEditorPageTextId.MinimapScale));
  Number('editor.minimap.maxColumn', Txt(TAtlasEditorPageTextId.MinimapMaxColumn));
  Choice('editor.minimap.side', Txt(TAtlasEditorPageTextId.MinimapSide),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.MinimapRight), Txt(TAtlasEditorPageTextId.MinimapLeft)),
    TArray<string>.Create('right', 'left'));
  Choice('editor.minimap.showSlider', Txt(TAtlasEditorPageTextId.MinimapSlider),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.MinimapSliderAlways),
    Txt(TAtlasEditorPageTextId.MinimapSliderHover)), TArray<string>.Create('always', 'mouseover'));
  Switch('editor.minimap.sectionHeaders', Txt(TAtlasEditorPageTextId.MinimapHeaders));
  Switch('editor.minimap.highlightMethod', Txt(TAtlasEditorPageTextId.MinimapMethod));
  Switch('editor.minimap.markers', Txt(TAtlasEditorPageTextId.MinimapMarkers));
  Switch('editor.minimap.clickJumps', Txt(TAtlasEditorPageTextId.MinimapClickJumps));
end;

procedure TAtlasEditorViewSection.BuildGutter;
begin
  // Atlas-Spalte in der Zeilenleiste (#768): Hauptschalter und je Symbolart ein Häkchen.
  Switch('editor.gutterColumn', Txt(TAtlasEditorPageTextId.GutterColumn));
  Switch('editor.gutterColumn.problems', Txt(TAtlasEditorPageTextId.GutterColumnProblems));
  Switch('editor.gutterColumn.codeActions', Txt(TAtlasEditorPageTextId.GutterColumnActions));
  Switch('editor.gutterColumn.overrides', Txt(TAtlasEditorPageTextId.GutterColumnOverrides));
  // Gleichen Text wie die Markierung hervorheben (#709).
  Switch('highlight.selectionMatches', Txt(TAtlasEditorPageTextId.SelectionMatches));
  Number('highlight.selectionMatches.minLength', Txt(TAtlasEditorPageTextId.SelectionMatchesMinLength));
  Switch('highlight.selectionMatches.caseSensitive', Txt(TAtlasEditorPageTextId.SelectionMatchesCase));
  Switch('highlight.selectionMatches.wholeWord', Txt(TAtlasEditorPageTextId.SelectionMatchesWholeWord));
  Switch('highlight.selectionMatches.navigateF3', Txt(TAtlasEditorPageTextId.SelectionMatchesF3));
  Number('highlight.selectionMatches.maxMatches', Txt(TAtlasEditorPageTextId.SelectionMatchesMax));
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
  mLayout: TAtlasToolbarPageValues;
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
