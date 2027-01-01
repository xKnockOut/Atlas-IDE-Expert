/// <summary>Reiter „Editor“, Bearbeiten mit den Editor-Funktionen im Optionsdialog.</summary>
/// <remarks>
/// Reiter „Editor“, Bearbeiten mit den Editor-Funktionen: neu zugewiesene Variablen (#712), Typ des Ausdrucks
/// (#689), Methodenreihenfolge (#660), Regionen und große Blöcke beim Öffnen (#1814, #2795), Übersichtsleiste,
/// Kommentare fortsetzen (#696), Umschließen (#672), Anweisung vervollständigen (#697), Einfügen als Delphi-Typen
/// (#2558), Formatieren (#43), Muster fortsetzen (#671), mehrere Einfügemarken (#589), verknüpftes Bearbeiten (#658),
/// Einfügen mit uses (#515), Rekursionssymbole (#623) und Testunit-Linse. Die Einstellungen liest nur das Modul; fehlt
/// es, fehlen die Zeilen, die Werte bleiben gespeichert (#1455). Austrittspunkte, Fehlertext am Zeilenende, Zeilen
/// verfolgen und Metriken stehen weiter bei Base.</remarks>
unit Atlas.IDE.Editor.Settings.Hosting.CodeSection;

interface

uses
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Reassigned,
  Atlas.Plugin.Settings.OverviewKinds,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Options.Section;

type
  /// <summary>Bearbeiten im Editor auf dem Reiter „Editor“ (#2929).</summary>
  TAtlasEditorCodeSection = class(TAtlasOptionsSection)
  public const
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
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Zum Testen: Häkchen je Art (#712).</summary>
    [TestSeam]
    function ReassignedTargetCheck(ATarget: TAtlasReassignedTarget): TCheckBox;
    /// <summary>Feld für die Farbe der Linie unter neu zugewiesenen Variablen.</summary>
    [TestSeam]
    property ReassignedColorEdit: TEdit read FReassignedColor;
    /// <summary>Feld für das Präfix fortgesetzter Blockkommentare.</summary>
    [TestSeam]
    property ContinueCommentsBlockPrefix: TEdit read FBlockPrefix;
    /// <summary>Auswahl, wie „Anweisung vervollständigen“ begin/end setzt.</summary>
    [TestSeam]
    property CompleteStatementBeginEnd: TAtlasChoiceBox read FBeginEnd;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Editor.Framework.SettingChoices,
  Atlas.IDE.Editor.Settings.Hosting.Texts;

function Txt(AId: TAtlasEditorPageTextId): string;
begin
  Result := TAtlasEditorPageStrings.Text(AId);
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

function TAtlasEditorCodeSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasEditorCodeSection.BuildReassigned;
begin
  // Neu zugewiesene Variablen (#712): Schalter, Arten, Linie und Farbe.
  Switch('highlight.reassigned', Txt(TAtlasEditorPageTextId.Reassigned));
  FReassignedTargets[TAtlasReassignedTarget.Locals] := OwnCheck(Txt(TAtlasEditorPageTextId.ReassignedLocals),
    TArray<string>.Create(cReassignedTargetsKey));
  FReassignedTargets[TAtlasReassignedTarget.LoopVars] := OwnCheck(
    Txt(TAtlasEditorPageTextId.ReassignedLoopVars), TArray<string>.Create(cReassignedTargetsKey));
  FReassignedTargets[TAtlasReassignedTarget.ValueParams] := OwnCheck(
    Txt(TAtlasEditorPageTextId.ReassignedValueParams), TArray<string>.Create(cReassignedTargetsKey));
  FReassignedTargets[TAtlasReassignedTarget.VarParams] := OwnCheck(
    Txt(TAtlasEditorPageTextId.ReassignedVarParams), TArray<string>.Create(cReassignedTargetsKey));
  FReassignedTargets[TAtlasReassignedTarget.Fields] := OwnCheck(Txt(TAtlasEditorPageTextId.ReassignedFields),
    TArray<string>.Create(cReassignedTargetsKey));
  Choice('highlight.reassigned.style', Txt(TAtlasEditorPageTextId.ReassignedStyle),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.ReassignedStyleDotted),
    Txt(TAtlasEditorPageTextId.ReassignedStyleSolid), Txt(TAtlasEditorPageTextId.ReassignedStyleWavy)),
    ReassignedStyleValues);
  // Eigenes Feld: Save schreibt nur eine lesbare Farbe, sonst theme.
  FReassignedColor := OwnText(Txt(TAtlasEditorPageTextId.ReassignedColor),
    TArray<string>.Create(cReassignedColorKey));
end;

procedure TAtlasEditorCodeSection.BuildCode;
begin
  // Typ des Ausdrucks (#689).
  Switch('hints.expressionType', Txt(TAtlasEditorPageTextId.ExpressionType));
  Switch('hints.expressionType.conversions', Txt(TAtlasEditorPageTextId.ExpressionTypeConversions));
  Switch('hints.expressionType.constValue', Txt(TAtlasEditorPageTextId.ExpressionTypeConstValue));
  Key('keys.expressionType', TAtlasStrings.Text(TAtlasTextId.ExpressionTypeCommand));
  // Methodenrümpfe einordnen (#660).
  Choice('editor.methodPlacement', Txt(TAtlasEditorPageTextId.MethodPlacement),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.MethodPlacementGrouped),
    Txt(TAtlasEditorPageTextId.MethodPlacementDeclaration),
    Txt(TAtlasEditorPageTextId.MethodPlacementAlphabetical), Txt(TAtlasEditorPageTextId.MethodPlacementOff)),
    ValuesOf(cAtlasMethodPlacements));
  // Regionen beim Öffnen (#1814) und große Blöcke (#2795).
  Choice('editor.regionFolds', Txt(TAtlasEditorPageTextId.RegionFolds),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.RegionFoldsKeep),
    Txt(TAtlasEditorPageTextId.RegionFoldsCollapse), Txt(TAtlasEditorPageTextId.RegionFoldsExpand),
    Txt(TAtlasEditorPageTextId.RegionFoldsOff)), ValuesOf(cAtlasRegionFoldModes));
  Switch('editor.blockFolds', Txt(TAtlasEditorPageTextId.BlockFolds));
  Number('editor.blockFolds.minLines', Txt(TAtlasEditorPageTextId.BlockFoldsMinLines));
end;

procedure TAtlasEditorCodeSection.BuildOverview;
var
  mKind: TAtlasOverviewKind;
  mTexts: array[TAtlasOverviewKind] of TAtlasEditorPageTextId;
begin
  mTexts[TAtlasOverviewKind.Diagnostics] := TAtlasEditorPageTextId.OverviewDiagnostics;
  mTexts[TAtlasOverviewKind.Search] := TAtlasEditorPageTextId.OverviewSearch;
  mTexts[TAtlasOverviewKind.Changes] := TAtlasEditorPageTextId.OverviewChanges;
  mTexts[TAtlasOverviewKind.Breakpoints] := TAtlasEditorPageTextId.OverviewBreakpoints;
  mTexts[TAtlasOverviewKind.Bookmarks] := TAtlasEditorPageTextId.OverviewBookmarks;
  mTexts[TAtlasOverviewKind.Cursor] := TAtlasEditorPageTextId.OverviewCursor;
  // Übersichtsleiste neben der Scrollleiste: Schalter und je Markierung ein Häkchen.
  Switch('editor.overviewRuler', Txt(TAtlasEditorPageTextId.OverviewRuler));
  for mKind := Low(TAtlasOverviewKind) to High(TAtlasOverviewKind) do
  begin
    FOverviewKinds[mKind] := OwnCheck(Txt(mTexts[mKind]), TArray<string>.Create(cOverviewKindsKey));
  end;
end;

procedure TAtlasEditorCodeSection.BuildTyping;
begin
  // Kommentare fortsetzen (#696); das Präfix behält Leerraum am Rand.
  Switch('editor.continueComments', Txt(TAtlasEditorPageTextId.ContinueComments));
  Switch('editor.continueComments.lineComments', Txt(TAtlasEditorPageTextId.ContinueCommentsLineComments));
  Switch('editor.continueComments.lists', Txt(TAtlasEditorPageTextId.ContinueCommentsLists));
  FBlockPrefix := OwnText(Txt(TAtlasEditorPageTextId.ContinueCommentsBlockPrefix),
    TArray<string>.Create(cBlockPrefixKey));
  // Markierung beim Tippen umschließen (#672).
  Switch('editor.wrapSelection', Txt(TAtlasEditorPageTextId.WrapSelection));
  Line('editor.wrapSelection.chars', Txt(TAtlasEditorPageTextId.WrapSelectionChars));
  // Anweisung vervollständigen (#697).
  Switch('editor.completeStatement', Txt(TAtlasEditorPageTextId.CompleteStatement));
  Key('keys.completeStatement', TAtlasStrings.Text(TAtlasTextId.CompleteStatementCommand));
  FBeginEnd := OwnChoice(Txt(TAtlasEditorPageTextId.CompleteStatementBeginEnd),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.BeginEndAlways),
    Txt(TAtlasEditorPageTextId.BeginEndMultiLine), Txt(TAtlasEditorPageTextId.BeginEndNever)),
    TArray<string>.Create(cBeginEndKey));
  Choice('editor.completeStatement.tryKind', Txt(TAtlasEditorPageTextId.CompleteStatementTryKind),
    TArray<string>.Create(TAtlasStrings.Text(TAtlasTextId.CompleteStatementTryFinally),
    TAtlasStrings.Text(TAtlasTextId.CompleteStatementTryExcept), Txt(TAtlasEditorPageTextId.TryKindAsk)),
    TArray<string>.Create(TAtlasTypingChoices.cTryKindFinally, TAtlasTypingChoices.cTryKindExcept,
    TAtlasTypingChoices.cTryKindAsk));
  Switch('editor.completeStatement.methodBody', Txt(TAtlasEditorPageTextId.CompleteStatementMethodBody));
end;

procedure TAtlasEditorCodeSection.BuildCommands;
begin
  // Einfügen als Delphi-Typen (#2558): JSON-Objekte als Record oder Klasse.
  Key('keys.pasteAs', TAtlasStrings.Text(TAtlasTextId.PasteAsCommand));
  Choice('editor.pasteAs.objectKind', Txt(TAtlasEditorPageTextId.PasteAsObjectKind),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.PasteAsRecord), Txt(TAtlasEditorPageTextId.PasteAsClass)),
    TArray<string>.Create(TAtlasTypingChoices.cPasteAsRecord, TAtlasTypingChoices.cPasteAsClass));
  // Formatieren (#43).
  Switch('editor.format', Txt(TAtlasEditorPageTextId.FormatCode));
  Key('keys.format', TAtlasStrings.Text(TAtlasTextId.FormatCodeCommand));
  // Muster fortsetzen (#671).
  Switch('editor.continuePattern', Txt(TAtlasEditorPageTextId.ContinuePattern));
  Number('editor.continuePattern.minLines', Txt(TAtlasEditorPageTextId.ContinuePatternMinLines));
  // Mehrere Einfügemarken (#589).
  Switch('editor.multiCursor', Txt(TAtlasEditorPageTextId.MultiCursor));
  Choice('editor.multiCursorModifier', Txt(TAtlasEditorPageTextId.MultiCursorModifier),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.MultiCursorAlt),
    Txt(TAtlasEditorPageTextId.MultiCursorCtrl)),
    TArray<string>.Create(TAtlasMultiCursorChoices.cModifierAlt,
    TAtlasMultiCursorChoices.cModifierCtrl));
  Key('keys.multiCursor.next', Txt(TAtlasEditorPageTextId.MultiCursorNext));
  Key('keys.multiCursor.skip', Txt(TAtlasEditorPageTextId.MultiCursorSkip));
  Key('keys.multiCursor.lineEnds', Txt(TAtlasEditorPageTextId.MultiCursorLineEnds));
  Key('keys.multiCursor.above', Txt(TAtlasEditorPageTextId.MultiCursorAbove));
  Key('keys.multiCursor.below', Txt(TAtlasEditorPageTextId.MultiCursorBelow));
  // Verknüpftes Bearbeiten (#658).
  Switch('editor.linkedEditing', Txt(TAtlasEditorPageTextId.LinkedEditing));
  // Einfügen mit uses und Einrückung (#515).
  Choice('editor.smartPaste', Txt(TAtlasEditorPageTextId.SmartPaste),
    TArray<string>.Create(Txt(TAtlasEditorPageTextId.SmartPasteOff), Txt(TAtlasEditorPageTextId.SmartPasteUses),
    Txt(TAtlasEditorPageTextId.SmartPasteIndent), Txt(TAtlasEditorPageTextId.SmartPasteBoth)),
    TArray<string>.Create('off', 'uses', 'indent', 'both'));
end;

procedure TAtlasEditorCodeSection.BuildMarkers;
begin
  // Rekursionssymbole (#623) und Testunit-Linse.
  Switch('editor.recursionMarkers', Txt(TAtlasEditorPageTextId.RecursionMarkers));
  Number('editor.recursionMarkers.depth', Txt(TAtlasEditorPageTextId.RecursionMarkersDepth));
  Switch('codeLens.testUnit', Txt(TAtlasEditorPageTextId.CodeLensTestUnit));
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
  mKinds := TAtlasOverviewKindNames.Parse(AValues.ReadString(cOverviewKindsKey));
  for mKind := Low(TAtlasOverviewKind) to High(TAtlasOverviewKind) do
  begin
    FOverviewKinds[mKind].Checked := mKind in mKinds;
  end;
  FBlockPrefix.Text := AValues.ReadString(cBlockPrefixKey);
  // Reihenfolge der Auswahl: always, multiLine, never; Unbekanntes zeigt multiLine.
  mBeginEnd := AValues.ReadString(cBeginEndKey);
  FBeginEnd.Choice := 1;
  if mBeginEnd = TAtlasTypingChoices.cBeginEndAlways then
  begin
    FBeginEnd.Choice := 0;
  end
  else if mBeginEnd = TAtlasTypingChoices.cBeginEndNever then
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
  AValues.WriteString(cOverviewKindsKey, TAtlasOverviewKindNames.Text(mKinds));
  // Leerraum am Rand gehört zum Präfix (' * ').
  AValues.WriteString(cBlockPrefixKey, FBlockPrefix.Text);
  case FBeginEnd.Choice of
    0:
      AValues.WriteString(cBeginEndKey, TAtlasTypingChoices.cBeginEndAlways);
    2:
      AValues.WriteString(cBeginEndKey, TAtlasTypingChoices.cBeginEndNever);
  else
    AValues.WriteString(cBeginEndKey, TAtlasTypingChoices.cBeginEndMultiLine);
  end;
end;

function TAtlasEditorCodeSection.ReassignedTargetCheck(ATarget: TAtlasReassignedTarget): TCheckBox;
begin
  Result := FReassignedTargets[ATarget];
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
