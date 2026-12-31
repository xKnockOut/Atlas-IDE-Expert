/// <summary>Reiter „Editor“, Bearbeiten mit den Editor-Funktionen im Optionsdialog.</summary>
/// <remarks>
/// Reiter „Editor“, Bearbeiten mit den Editor-Funktionen: neu zugewiesene Variablen (#712), Typ des Ausdrucks
/// (#689), Methodenreihenfolge (#660), Regionen und große Blöcke beim Öffnen (#1814, #2795), Übersichtsleiste,
/// Kommentare fortsetzen (#696), Umschließen (#672), Anweisung vervollständigen (#697), Einfügen als Delphi-Typen
/// (#2558), Formatieren (#43), Muster fortsetzen (#671), mehrere Einfügemarken (#589), verknüpftes Bearbeiten (#658),
/// Einfügen mit uses (#515), Rekursionssymbole (#623) und Testunit-Linse. Die Einstellungen liest nur das Modul; fehlt
/// es, fehlen die Zeilen, die Werte bleiben gespeichert (#1455). Austrittspunkte, Fehlertext am Zeilenende, Zeilen
/// verfolgen und Metriken stehen weiter bei Base.</remarks>
unit Atlas.IDE.Editor.Shell.SettingsSection.Code;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Reassigned,
  Atlas.IDE.Editor.Overview.Hosting.Layout,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Core.SettingsSection;

type
  /// <summary>Bearbeiten im Editor auf dem Reiter „Editor“ (#2929).</summary>
  TAtlasEditorCodeSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.editor';
    cAreaId = 'Editor';
    cReassignedTargetsKey = 'highlight.reassigned.targets';
    cReassignedColorKey = 'highlight.reassigned.color';
    cOverviewKindsKey = 'editor.overviewRulerKinds';
    cBlockPrefixKey = 'editor.continueComments.blockPrefix';
    cBeginEndKey = 'editor.completeStatement.beginEnd';
  private
    FReassignedTargets: array[TAtlasReassignedTarget] of TCheckBox;
    FReassignedColor: TEdit;
    FOverviewKinds: array[TAtlasOverviewKind] of TCheckBox;
    FBlockPrefix: TEdit;
    /// <summary>Eigene Auswahl: Unbekanntes zeigt „mehrzeilig“, nicht den ersten Eintrag.</summary>
    FBeginEnd: TAtlasChoiceBox;
    /// <summary>Neu zugewiesene Variablen: Schalter, Arten, Linie und Farbe.</summary>
    procedure BuildReassigned;
    /// <summary>Typ des Ausdrucks, Methodenreihenfolge, Regionen und große Blöcke.</summary>
    procedure BuildCode;
    /// <summary>Übersichtsleiste mit den Arten ihrer Marken.</summary>
    procedure BuildOverview;
    /// <summary>Tipphilfen: Kommentare fortsetzen, Markierung umschließen, Anweisung vervollständigen.</summary>
    procedure BuildTyping;
    /// <summary>Befehle: Einfügen als Delphi-Typen, Formatieren, Muster fortsetzen, Mehrfachmarken, Mitziehen,
    /// Einfügen.</summary>
    procedure BuildCommands;
    /// <summary>Rekursionssymbole und Testunit-Linse.</summary>
    procedure BuildMarkers;
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Zum Testen: Häkchen je Art (#712).</summary>
    function ReassignedTargetCheck(ATarget: TAtlasReassignedTarget): TCheckBox;
    /// <summary>Zum Testen: Häkchen je Markierung der Übersichtsleiste.</summary>
    function OverviewKindCheck(AKind: TAtlasOverviewKind): TCheckBox;
    /// <summary>Feld für die Farbe der Linie unter neu zugewiesenen Variablen.</summary>
    property ReassignedColorEdit: TEdit read FReassignedColor;
    /// <summary>Feld für das Präfix fortgesetzter Blockkommentare.</summary>
    property ContinueCommentsBlockPrefix: TEdit read FBlockPrefix;
    /// <summary>Auswahl, wie „Anweisung vervollständigen“ begin/end setzt.</summary>
    property CompleteStatementBeginEnd: TAtlasChoiceBox read FBeginEnd;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings,
  Atlas.IDE.Editor.Shell.Texts,
  Atlas.IDE.Editor.Typing.Hosting.Settings;

function Txt(AId: TAtlasEditorTextId): string;
begin
  Result := TAtlasEditorStrings.Text(AId);
end;

function ValuesOf(const AValues: array of string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result[mIndex] := AValues[mIndex];
  end;
end;

function ReassignedStyleValues: TArray<string>;
var
  mStyle: TAtlasReassignedStyle;
begin
  Result := nil;
  for mStyle := Low(TAtlasReassignedStyle) to High(TAtlasReassignedStyle) do
  begin
    Result := Result + [TAtlasReassignedNames.cStyles[mStyle]];
  end;
end;

{ TAtlasEditorCodeSection }

function TAtlasEditorCodeSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasEditorCodeSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasEditorCodeSection.BuildReassigned;
begin
  // Neu zugewiesene Variablen (#712): Schalter, Arten, Linie und Farbe.
  Switch('highlight.reassigned', Txt(TAtlasEditorTextId.SettingsReassigned));
  FReassignedTargets[TAtlasReassignedTarget.Locals] := OwnCheck(Txt(TAtlasEditorTextId.SettingsReassignedLocals),
    TArray<string>.Create(cReassignedTargetsKey));
  FReassignedTargets[TAtlasReassignedTarget.LoopVars] := OwnCheck(
    Txt(TAtlasEditorTextId.SettingsReassignedLoopVars), TArray<string>.Create(cReassignedTargetsKey));
  FReassignedTargets[TAtlasReassignedTarget.ValueParams] := OwnCheck(
    Txt(TAtlasEditorTextId.SettingsReassignedValueParams), TArray<string>.Create(cReassignedTargetsKey));
  FReassignedTargets[TAtlasReassignedTarget.VarParams] := OwnCheck(
    Txt(TAtlasEditorTextId.SettingsReassignedVarParams), TArray<string>.Create(cReassignedTargetsKey));
  FReassignedTargets[TAtlasReassignedTarget.Fields] := OwnCheck(Txt(TAtlasEditorTextId.SettingsReassignedFields),
    TArray<string>.Create(cReassignedTargetsKey));
  Choice('highlight.reassigned.style', Txt(TAtlasEditorTextId.SettingsReassignedStyle),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsReassignedStyleDotted),
    Txt(TAtlasEditorTextId.SettingsReassignedStyleSolid), Txt(TAtlasEditorTextId.SettingsReassignedStyleWavy)),
    ReassignedStyleValues);
  // Eigenes Feld: Save schreibt nur eine lesbare Farbe, sonst theme.
  FReassignedColor := OwnText(Txt(TAtlasEditorTextId.SettingsReassignedColor),
    TArray<string>.Create(cReassignedColorKey));
end;

procedure TAtlasEditorCodeSection.BuildCode;
begin
  // Typ des Ausdrucks (#689).
  Switch('hints.expressionType', Txt(TAtlasEditorTextId.SettingsExpressionType));
  Switch('hints.expressionType.conversions', Txt(TAtlasEditorTextId.SettingsExpressionTypeConversions));
  Switch('hints.expressionType.constValue', Txt(TAtlasEditorTextId.SettingsExpressionTypeConstValue));
  Key('keys.expressionType', TAtlasStrings.Text(TAtlasTextId.ExpressionTypeCommand));
  // Methodenrümpfe einordnen (#660).
  Choice('editor.methodPlacement', Txt(TAtlasEditorTextId.SettingsMethodPlacement),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsMethodPlacementGrouped),
    Txt(TAtlasEditorTextId.SettingsMethodPlacementDeclaration),
    Txt(TAtlasEditorTextId.SettingsMethodPlacementAlphabetical), Txt(TAtlasEditorTextId.SettingsMethodPlacementOff)),
    ValuesOf(cAtlasMethodPlacements));
  // Regionen beim Öffnen (#1814) und große Blöcke (#2795).
  Choice('editor.regionFolds', Txt(TAtlasEditorTextId.SettingsRegionFolds),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsRegionFoldsKeep),
    Txt(TAtlasEditorTextId.SettingsRegionFoldsCollapse), Txt(TAtlasEditorTextId.SettingsRegionFoldsExpand),
    Txt(TAtlasEditorTextId.SettingsRegionFoldsOff)), ValuesOf(cAtlasRegionFoldModes));
  Switch('editor.blockFolds', Txt(TAtlasEditorTextId.SettingsBlockFolds));
  Number('editor.blockFolds.minLines', Txt(TAtlasEditorTextId.SettingsBlockFoldsMinLines));
end;

procedure TAtlasEditorCodeSection.BuildOverview;
var
  mKind: TAtlasOverviewKind;
  mTexts: array[TAtlasOverviewKind] of TAtlasEditorTextId;
begin
  mTexts[TAtlasOverviewKind.Diagnostics] := TAtlasEditorTextId.SettingsOverviewDiagnostics;
  mTexts[TAtlasOverviewKind.Search] := TAtlasEditorTextId.SettingsOverviewSearch;
  mTexts[TAtlasOverviewKind.Changes] := TAtlasEditorTextId.SettingsOverviewChanges;
  mTexts[TAtlasOverviewKind.Breakpoints] := TAtlasEditorTextId.SettingsOverviewBreakpoints;
  mTexts[TAtlasOverviewKind.Bookmarks] := TAtlasEditorTextId.SettingsOverviewBookmarks;
  mTexts[TAtlasOverviewKind.Cursor] := TAtlasEditorTextId.SettingsOverviewCursor;
  // Übersichtsleiste neben der Scrollleiste: Schalter und je Markierung ein Häkchen.
  Switch('editor.overviewRuler', Txt(TAtlasEditorTextId.SettingsOverviewRuler));
  for mKind := Low(TAtlasOverviewKind) to High(TAtlasOverviewKind) do
  begin
    FOverviewKinds[mKind] := OwnCheck(Txt(mTexts[mKind]), TArray<string>.Create(cOverviewKindsKey));
  end;
end;

procedure TAtlasEditorCodeSection.BuildTyping;
begin
  // Kommentare fortsetzen (#696); das Präfix behält Leerraum am Rand.
  Switch('editor.continueComments', Txt(TAtlasEditorTextId.SettingsContinueComments));
  Switch('editor.continueComments.lineComments', Txt(TAtlasEditorTextId.SettingsContinueCommentsLineComments));
  Switch('editor.continueComments.lists', Txt(TAtlasEditorTextId.SettingsContinueCommentsLists));
  FBlockPrefix := OwnText(Txt(TAtlasEditorTextId.SettingsContinueCommentsBlockPrefix),
    TArray<string>.Create(cBlockPrefixKey));
  // Markierung beim Tippen umschließen (#672).
  Switch('editor.wrapSelection', Txt(TAtlasEditorTextId.SettingsWrapSelection));
  Line('editor.wrapSelection.chars', Txt(TAtlasEditorTextId.SettingsWrapSelectionChars));
  // Anweisung vervollständigen (#697).
  Switch('editor.completeStatement', Txt(TAtlasEditorTextId.SettingsCompleteStatement));
  Key('keys.completeStatement', TAtlasStrings.Text(TAtlasTextId.CompleteStatementCommand));
  FBeginEnd := OwnChoice(Txt(TAtlasEditorTextId.SettingsCompleteStatementBeginEnd),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsBeginEndAlways),
    Txt(TAtlasEditorTextId.SettingsBeginEndMultiLine), Txt(TAtlasEditorTextId.SettingsBeginEndNever)),
    TArray<string>.Create(cBeginEndKey));
  Choice('editor.completeStatement.tryKind', Txt(TAtlasEditorTextId.SettingsCompleteStatementTryKind),
    TArray<string>.Create(TAtlasStrings.Text(TAtlasTextId.CompleteStatementTryFinally),
    TAtlasStrings.Text(TAtlasTextId.CompleteStatementTryExcept), Txt(TAtlasEditorTextId.SettingsTryKindAsk)),
    TArray<string>.Create(TAtlasTypingSettings.cTryKindFinally, TAtlasTypingSettings.cTryKindExcept,
    TAtlasTypingSettings.cTryKindAsk));
  Switch('editor.completeStatement.methodBody', Txt(TAtlasEditorTextId.SettingsCompleteStatementMethodBody));
end;

procedure TAtlasEditorCodeSection.BuildCommands;
begin
  // Einfügen als Delphi-Typen (#2558): JSON-Objekte als Record oder Klasse.
  Key('keys.pasteAs', TAtlasStrings.Text(TAtlasTextId.PasteAsCommand));
  Choice('editor.pasteAs.objectKind', Txt(TAtlasEditorTextId.SettingsPasteAsObjectKind),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsPasteAsRecord), Txt(TAtlasEditorTextId.SettingsPasteAsClass)),
    TArray<string>.Create(TAtlasTypingSettings.cPasteAsRecord, TAtlasTypingSettings.cPasteAsClass));
  // Formatieren (#43).
  Switch('editor.format', Txt(TAtlasEditorTextId.SettingsFormatCode));
  Key('keys.format', TAtlasStrings.Text(TAtlasTextId.FormatCodeCommand));
  // Muster fortsetzen (#671).
  Switch('editor.continuePattern', Txt(TAtlasEditorTextId.SettingsContinuePattern));
  Number('editor.continuePattern.minLines', Txt(TAtlasEditorTextId.SettingsContinuePatternMinLines));
  // Mehrere Einfügemarken (#589).
  Switch('editor.multiCursor', Txt(TAtlasEditorTextId.SettingsMultiCursor));
  Choice('editor.multiCursorModifier', Txt(TAtlasEditorTextId.SettingsMultiCursorModifier),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsMultiCursorAlt),
    Txt(TAtlasEditorTextId.SettingsMultiCursorCtrl)),
    TArray<string>.Create(TAtlasMultiCursorSettings.cMultiCursorModifierAlt,
    TAtlasMultiCursorSettings.cMultiCursorModifierCtrl));
  Key('keys.multiCursor.next', Txt(TAtlasEditorTextId.SettingsMultiCursorNext));
  Key('keys.multiCursor.skip', Txt(TAtlasEditorTextId.SettingsMultiCursorSkip));
  Key('keys.multiCursor.lineEnds', Txt(TAtlasEditorTextId.SettingsMultiCursorLineEnds));
  Key('keys.multiCursor.above', Txt(TAtlasEditorTextId.SettingsMultiCursorAbove));
  Key('keys.multiCursor.below', Txt(TAtlasEditorTextId.SettingsMultiCursorBelow));
  // Verknüpftes Bearbeiten (#658).
  Switch('editor.linkedEditing', Txt(TAtlasEditorTextId.SettingsLinkedEditing));
  // Einfügen mit uses und Einrückung (#515).
  Choice('editor.smartPaste', Txt(TAtlasEditorTextId.SettingsSmartPaste),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsSmartPasteOff), Txt(TAtlasEditorTextId.SettingsSmartPasteUses),
    Txt(TAtlasEditorTextId.SettingsSmartPasteIndent), Txt(TAtlasEditorTextId.SettingsSmartPasteBoth)),
    TArray<string>.Create('off', 'uses', 'indent', 'both'));
end;

procedure TAtlasEditorCodeSection.BuildMarkers;
begin
  // Rekursionssymbole (#623) und Testunit-Linse.
  Switch('editor.recursionMarkers', Txt(TAtlasEditorTextId.SettingsRecursionMarkers));
  Number('editor.recursionMarkers.depth', Txt(TAtlasEditorTextId.SettingsRecursionMarkersDepth));
  Switch('codeLens.testUnit', Txt(TAtlasEditorTextId.SettingsCodeLensTestUnit));
end;

procedure TAtlasEditorCodeSection.BuildRows;
begin
  BuildReassigned;
  BuildCode;
  BuildOverview;
  BuildTyping;
  BuildCommands;
  BuildMarkers;
end;

procedure TAtlasEditorCodeSection.Load(const AValues: IAtlasSettingsValues);
var
  mTarget: TAtlasReassignedTarget;
  mTargets: TAtlasReassignedTargets;
  mKind: TAtlasOverviewKind;
  mKinds: TAtlasOverviewKinds;
  mBeginEnd: string;
begin
  inherited Load(AValues);
  if Closed then
  begin
    Exit;
  end;
  mTargets := TAtlasReassignedNames.ParseTargets(AValues.ReadString(cReassignedTargetsKey));
  for mTarget := Low(TAtlasReassignedTarget) to High(TAtlasReassignedTarget) do
  begin
    FReassignedTargets[mTarget].Checked := mTarget in mTargets;
  end;
  FReassignedColor.Text := AValues.ReadString(cReassignedColorKey);
  mKinds := TAtlasOverview.Kinds(AValues.ReadString(cOverviewKindsKey));
  for mKind := Low(TAtlasOverviewKind) to High(TAtlasOverviewKind) do
  begin
    FOverviewKinds[mKind].Checked := mKind in mKinds;
  end;
  FBlockPrefix.Text := AValues.ReadString(cBlockPrefixKey);
  // Reihenfolge der Auswahl: always, multiLine, never; Unbekanntes zeigt multiLine.
  mBeginEnd := AValues.ReadString(cBeginEndKey);
  FBeginEnd.Choice := 1;
  if mBeginEnd = TAtlasTypingSettings.cBeginEndAlways then
  begin
    FBeginEnd.Choice := 0;
  end
  else if mBeginEnd = TAtlasTypingSettings.cBeginEndNever then
  begin
    FBeginEnd.Choice := 2;
  end;
end;

procedure TAtlasEditorCodeSection.Save(const AValues: IAtlasSettingsValues);
var
  mTarget: TAtlasReassignedTarget;
  mTargets: TAtlasReassignedTargets;
  mKind: TAtlasOverviewKind;
  mKinds: TAtlasOverviewKinds;
begin
  inherited Save(AValues);
  if Closed then
  begin
    Exit;
  end;
  mTargets := [];
  for mTarget := Low(TAtlasReassignedTarget) to High(TAtlasReassignedTarget) do
  begin
    if FReassignedTargets[mTarget].Checked then
    begin
      Include(mTargets, mTarget);
    end;
  end;
  AValues.WriteString(cReassignedTargetsKey, TAtlasReassignedNames.TargetsText(mTargets));
  AValues.WriteString(cReassignedColorKey, TAtlasReassignedNames.NormalizeColor(FReassignedColor.Text));
  mKinds := [];
  for mKind := Low(TAtlasOverviewKind) to High(TAtlasOverviewKind) do
  begin
    if FOverviewKinds[mKind].Checked then
    begin
      Include(mKinds, mKind);
    end;
  end;
  AValues.WriteString(cOverviewKindsKey, TAtlasOverview.KindsText(mKinds));
  // Leerraum am Rand gehört zum Präfix (' * ').
  AValues.WriteString(cBlockPrefixKey, FBlockPrefix.Text);
  case FBeginEnd.Choice of
    0:
      AValues.WriteString(cBeginEndKey, TAtlasTypingSettings.cBeginEndAlways);
    2:
      AValues.WriteString(cBeginEndKey, TAtlasTypingSettings.cBeginEndNever);
  else
    AValues.WriteString(cBeginEndKey, TAtlasTypingSettings.cBeginEndMultiLine);
  end;
end;

function TAtlasEditorCodeSection.ReassignedTargetCheck(ATarget: TAtlasReassignedTarget): TCheckBox;
begin
  Result := FReassignedTargets[ATarget];
end;

function TAtlasEditorCodeSection.OverviewKindCheck(AKind: TAtlasOverviewKind): TCheckBox;
begin
  Result := FOverviewKinds[AKind];
end;

procedure TAtlasEditorCodeSection.Close;
var
  mTarget: TAtlasReassignedTarget;
  mKind: TAtlasOverviewKind;
begin
  // Die Elemente gehören der Seite.
  for mTarget := Low(TAtlasReassignedTarget) to High(TAtlasReassignedTarget) do
  begin
    FReassignedTargets[mTarget] := nil;
  end;
  for mKind := Low(TAtlasOverviewKind) to High(TAtlasOverviewKind) do
  begin
    FOverviewKinds[mKind] := nil;
  end;
  FReassignedColor := nil;
  FBlockPrefix := nil;
  FBeginEnd := nil;
  inherited Close;
end;

end.
