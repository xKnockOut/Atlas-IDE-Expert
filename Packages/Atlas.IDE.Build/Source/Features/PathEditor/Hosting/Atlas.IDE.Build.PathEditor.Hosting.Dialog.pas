/// <summary>Modaler Dialog „Pfad bearbeiten“ (VCL, im Code gebaut): ein Reiter je Ebene, Tabelle der Einträge mit
/// Zustand und Bearbeiten.</summary>
/// <remarks>
/// Modaler Dialog „Pfad bearbeiten“ (#781), reine VCL, im Code gebaut:
/// - Oben ein Reiter je Ebene (Basis, Konfigurationen, Plattformen bzw. beim Bibliothekspfad die Plattformen der IDE),
///   darunter die Tabelle der Einträge: Nummer, Text wie gespeichert, aufgelöster Pfad, Zahl der .pas und .dcu/.dcp,
///   Zustand (vorhanden, fehlt, doppelt, nur .dcu/.dcp, Makro unbekannt, geerbt) und in wie vielen Gegenstücken der
///   Eintrag steht. Fehlendes steht in der Farbe für Fehler, Doppeltes und Unklares in der Warnfarbe.
/// - Bearbeiten: Hinzufügen per Ordnerauswahl, Alt+↑/↓ oder Ziehen zum Umordnen, Entf, F2, „Relativ machen“, Strg+V
///   fügt eine ;-getrennte Liste als einzelne Einträge ein, Strg+C kopiert die gewählten Einträge (ohne Auswahl alle).
///   „In alle Konfigurationen übernehmen“ und „Aus allen entfernen“ gleichen die Ebenen derselben Gruppe ab.
/// - Die Fußzeile fasst vorher/nachher zusammen („2 hinzugefügt, 1 entfernt“). Übernehmen schließt mit mrOk, Abbrechen
///   und Esc verwerfen alles; geschrieben wird erst nach dem Schließen (Atlas.IDE.Build.PathEditor.Hosting.Service).
/// Die Listen hält TAtlasPathEditor (Kern, ohne VCL); der Dialog zeigt sie nur.</remarks>
unit Atlas.IDE.Build.PathEditor.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.PathEditor.Hosting.Editor,
  Atlas.IDE.Build.PathEditor.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  {$SCOPEDENUMS ON}
  /// <summary>Was die Knöpfe und Tasten des Dialogs tun.</summary>
  TAtlasPathAction = (Add, Edit, Remove, MoveUp, MoveDown, MakeRelative, Paste, Copy, Share, RemoveAll);
  {$SCOPEDENUMS OFF}

  TAtlasPathEditorDialog = class(TAtlasDialog)
  private
    FEditor: TAtlasPathEditor;
    FServices: TAtlasPathEditorServices;
    FTabs: TTabControl;
    FList: TAtlasListView;
    FButtons: array[TAtlasPathAction] of TButton;
    FSummary: TAtlasNoteLabel;
    FRows: TAtlasPathRows;
    /// <summary>Legt die Reiter der Ebenen in AParent an.</summary>
    procedure BuildTabs(AParent: TWinControl);
    /// <summary>Legt die Tabelle der Einträge in AParent an (Mehrfachauswahl, Ziehen zum Umordnen).</summary>
    procedure BuildList(AParent: TWinControl);
    /// <summary>Legt die Schaltflächen der Aktionen in Zeilen an.</summary>
    procedure BuildButtons;
    /// <summary>Legt in AParent die Schaltfläche ACaption für die Aktion AAction an.</summary>
    procedure NewActionButton(AParent: TWinControl; AAction: TAtlasPathAction; const ACaption: string);
    /// <summary>Führt die Aktion der gedrückten Schaltfläche aus.</summary>
    procedure ActionClick(Sender: TObject);
    /// <summary>Reiter gewechselt: zeigt die Einträge der Ebene.</summary>
    procedure TabChanged(Sender: TObject);
    /// <summary>Auswahl geändert: Schaltflächen neu freischalten.</summary>
    procedure SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Doppelklick bearbeitet den gewählten Eintrag.</summary>
    procedure ListDoubleClick(Sender: TObject);
    /// <summary>Lässt das Ziehen nur innerhalb der Tabelle auf einen Eintrag zu.</summary>
    procedure ListDragOver(Sender, ASource: TObject; AX, AY: Integer; AState: TDragState; var AAccept: Boolean);
    /// <summary>Verschiebt den gewählten Eintrag an die Stelle des Ziels.</summary>
    procedure ListDragDrop(Sender, ASource: TObject; AX, AY: Integer);
    /// <summary>Färbt fehlende Einträge in der Fehlerfarbe, doppelte und unklare in der Warnfarbe.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer;
      AState: TCustomDrawState; var ADefaultDraw: Boolean);
    /// <summary>Führt die Aktion zur Taste aus (Entf, F2, Alt+↑/↓, Strg+C, Strg+V …).</summary>
    procedure DialogKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    /// <summary>Aktion zur Taste AKey mit AShift in AAction; False, wenn die Taste keine hat.</summary>
    function KeyAction(AKey: Word; AShift: TShiftState; out AAction: TAtlasPathAction): Boolean;
    /// <summary>Füllt die Tabelle neu und wählt den Eintrag ASelect.</summary>
    procedure Refill(ASelect: Integer);
    /// <summary>Schaltet die Schaltflächen nach der Auswahl frei.</summary>
    procedure UpdateButtons;
    /// <summary>Zeigt die Zusammenfassung in der Fußzeile, mit AMessage davor.</summary>
    procedure ShowFooter(const AMessage: string);
    /// <summary>Index des gewählten Eintrags; -1 ohne Auswahl.</summary>
    function Selected: Integer;
    /// <summary>Indizes aller gewählten Einträge.</summary>
    function SelectedIndexes: TArray<Integer>;
    /// <summary>Fügt einen Ordner aus der Ordnerauswahl hinzu.</summary>
    procedure AddEntry;
    /// <summary>Bearbeitet den Text des gewählten Eintrags in einer Eingabe.</summary>
    procedure EditEntry;
    /// <summary>Entfernt die gewählten Einträge.</summary>
    procedure RemoveSelected;
    /// <summary>Fügt die Einträge aus der Zwischenablage hinter dem gewählten ein.</summary>
    procedure PasteEntries;
    /// <summary>Kopiert die gewählten Einträge (ohne Auswahl alle) in die Zwischenablage.</summary>
    procedure CopyEntries;
    /// <summary>Übernimmt den gewählten Eintrag in die Gegenstücke der Ebene.</summary>
    procedure ShareEntry;
    /// <summary>Entfernt den gewählten Eintrag auch aus den Gegenstücken.</summary>
    procedure RemoveEverywhere;
  public
    /// <summary>AEditor bleibt beim Aufrufer; der Dialog ändert seine Listen, bis er schließt.</summary>
    constructor CreateDialog(AOwner: TComponent; AEditor: TAtlasPathEditor;
      const AServices: TAtlasPathEditorServices; const ATitle: string);
    /// <summary>Wählt die Zeile (Stelle in der Liste der offenen Ebene) wie durch Klick.</summary>
    procedure SelectRow(ARow: Integer);
    /// <summary>Führt eine Aktion aus wie durch Knopf oder Taste.</summary>
    procedure Perform(AAction: TAtlasPathAction);
    /// <summary>Offene Ebene wählen wie durch Klick auf den Reiter.</summary>
    procedure SelectLevel(ALevel: Integer);
    /// <summary>Zahl der Zeilen der offenen Ebene.</summary>
    function RowCount: Integer;
    /// <summary>Text der Fußzeile mit der Zusammenfassung.</summary>
    function FooterText: string;
    /// <summary>Die Rechnung hinter der Tabelle.</summary>
    property Editor: TAtlasPathEditor read FEditor;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Vcl.Dialogs,
  Atlas.IDE.Build.Framework.Paths.List,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.PathEditor.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 1000;
  cTabRowHeight = 26;
  cTabsPerRow = 6;
  cListHeight = 300;
  cNoteHeight = 20;
  cNumberColumnWidth = 44;
  cEntryColumnWidth = 260;
  cResolvedColumnWidth = 320;
  cCountColumnWidth = 60;
  cStateColumnWidth = 220;
  cScopeColumnWidth = 90;
  cButtonPadding = 24;
  cButtonGap = 6;
  cNoSelection = -1;
  /// <summary>Spalte „Steht in“ (0 ist die Nummer als Beschriftung der Zeile).</summary>
  cColumnScope = 6;

{ TAtlasPathEditorDialog }

constructor TAtlasPathEditorDialog.CreateDialog(AOwner: TComponent; AEditor: TAtlasPathEditor;
  const AServices: TAtlasPathEditorServices; const ATitle: string);
var
  mButtons: TAtlasButtonRow;
  mRow: TWinControl;
begin
  inherited CreateDialog(AOwner, ATitle, cDialogWidth);
  FEditor := AEditor;
  FServices := AServices;
  BuildTabs(AddRow(cTabRowHeight * Max(1, (AEditor.LevelCount + cTabsPerRow - 1) div cTabsPerRow)));
  mRow := AddRow(cListHeight);
  BuildList(mRow);
  BuildButtons;
  FSummary := AddNote(cNoteHeight);
  FSummary.ShowAccelChar := False;
  AddNote(cNoteHeight).ShowNote(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Footer), TAtlasSignalKind.Idle);
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Apply), TAtlasButtonKind.Default);
  mButtons.AddButton(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Cancel), TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(mRow);
  KeyPreview := True;
  OnKeyDown := DialogKeyDown;
  ActiveControl := FList;
  Refill(0);
end;

procedure TAtlasPathEditorDialog.BuildTabs(AParent: TWinControl);
var
  mIndex: Integer;
begin
  FTabs := TTabControl.Create(Self);
  FTabs.Parent := AParent;
  FTabs.Align := alClient;
  FTabs.MultiLine := True;
  // Reiter erst mit Fenster: TTabControl braucht dafür eins.
  FTabs.HandleNeeded;
  for mIndex := 0 to FEditor.LevelCount - 1 do
  begin
    FTabs.Tabs.Add(FEditor.LevelAt(mIndex).Caption);
  end;
  FTabs.TabIndex := FEditor.Current;
  FTabs.OnChange := TabChanged;
end;

procedure TAtlasPathEditorDialog.BuildList(AParent: TWinControl);
begin
  FList := TAtlasListView.Create(Self);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.MultiSelect := True;
  FList.DragMode := dmAutomatic;
  FList.Align := alClient;
  FList.Parent := AParent;
  FList.HandleNeeded;
  FList.AddColumn(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.ColumnNumber), cNumberColumnWidth);
  FList.AddColumn(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.ColumnEntry), cEntryColumnWidth);
  FList.AddColumn(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.ColumnResolved), cResolvedColumnWidth);
  FList.AddColumn(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.ColumnSources), cCountColumnWidth);
  FList.AddColumn(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.ColumnBinaries), cCountColumnWidth);
  FList.AddColumn(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.ColumnState), cStateColumnWidth);
  FList.AddColumn(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.ColumnScope), cScopeColumnWidth);
  FList.OnSelectItem := SelectionChanged;
  FList.OnDblClick := ListDoubleClick;
  FList.OnDragOver := ListDragOver;
  FList.OnDragDrop := ListDragDrop;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
end;

procedure TAtlasPathEditorDialog.NewActionButton(AParent: TWinControl; AAction: TAtlasPathAction;
  const ACaption: string);
begin
  FButtons[AAction] := NewTextButton(AParent, ACaption, cButtonPadding, cButtonGap);
  FButtons[AAction].Tag := Ord(AAction);
  FButtons[AAction].OnClick := ActionClick;
end;

procedure TAtlasPathEditorDialog.BuildButtons;
var
  mFirst, mSecond: TFlowPanel;
  mKind: TAtlasPathKind;
begin
  mKind := FEditor.Kind;
  mFirst := NewFlowRow(cButtonGap);
  NewActionButton(mFirst, TAtlasPathAction.Add, TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Add));
  NewActionButton(mFirst, TAtlasPathAction.Edit, TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Edit));
  NewActionButton(mFirst, TAtlasPathAction.Remove, TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Remove));
  NewActionButton(mFirst, TAtlasPathAction.MoveUp, TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.MoveUp));
  NewActionButton(mFirst, TAtlasPathAction.MoveDown, TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.MoveDown));
  NewActionButton(mFirst, TAtlasPathAction.MakeRelative,
    TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.MakeRelative));
  NewActionButton(mFirst, TAtlasPathAction.Paste, TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Paste));
  NewActionButton(mFirst, TAtlasPathAction.Copy, TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Copy));
  mSecond := NewFlowRow(cButtonGap);
  NewActionButton(mSecond, TAtlasPathAction.Share, TAtlasPathEditorStrings.ShareText(mKind));
  NewActionButton(mSecond, TAtlasPathAction.RemoveAll, TAtlasPathEditorStrings.RemoveAllText(mKind));
end;

function TAtlasPathEditorDialog.Selected: Integer;
begin
  if Assigned(FList.Selected) then
  begin
    Result := FList.Selected.Index;
  end
  else
  begin
    Result := cNoSelection;
  end;
end;

function TAtlasPathEditorDialog.SelectedIndexes: TArray<Integer>;
var
  mItem: TListItem;
begin
  Result := nil;
  for mItem in FList.Items do
  begin
    if mItem.Selected then
    begin
      Result := Result + TArray<Integer>.Create(mItem.Index);
    end;
  end;
end;

procedure TAtlasPathEditorDialog.SelectRow(ARow: Integer);
begin
  if (ARow >= 0) and (ARow < FList.Items.Count) then
  begin
    FList.ClearSelection;
    FList.Selected := FList.Items[ARow];
    FList.ItemFocused := FList.Items[ARow];
    FList.Items[ARow].MakeVisible(False);
  end;
  UpdateButtons;
end;

procedure TAtlasPathEditorDialog.Refill(ASelect: Integer);
var
  mRow: TAtlasPathRow;
  mItem: TListItem;
begin
  FRows := FEditor.Rows;
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mRow in FRows do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := IntToStr(mRow.Entry.Number);
      mItem.SubItems.Add(mRow.Entry.Text);
      mItem.SubItems.Add(mRow.Entry.Resolved);
      mItem.SubItems.Add(IntToStr(mRow.Entry.Facts.Sources));
      mItem.SubItems.Add(IntToStr(mRow.Entry.Facts.Binaries));
      mItem.SubItems.Add(TAtlasPathEditorStrings.StateText(mRow.Entry));
      mItem.SubItems.Add(TAtlasPathEditorStrings.ScopeText(mRow));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  SelectRow(Min(ASelect, FList.Items.Count - 1));
  ShowFooter('');
end;

procedure TAtlasPathEditorDialog.UpdateButtons;
var
  mHas, mCanShare: Boolean;
begin
  mHas := Selected >= 0;
  mCanShare := mHas and FEditor.CanShare(Selected);
  FButtons[TAtlasPathAction.Edit].Enabled := mHas;
  FButtons[TAtlasPathAction.Remove].Enabled := mHas;
  FButtons[TAtlasPathAction.MoveUp].Enabled := mHas and (Selected > 0);
  FButtons[TAtlasPathAction.MoveDown].Enabled := mHas and (Selected < FList.Items.Count - 1);
  FButtons[TAtlasPathAction.MakeRelative].Enabled := mHas and (FEditor.Source.Folder <> '');
  FButtons[TAtlasPathAction.Share].Enabled := mCanShare;
  FButtons[TAtlasPathAction.RemoveAll].Enabled := mCanShare;
end;

procedure TAtlasPathEditorDialog.ShowFooter(const AMessage: string);
var
  mText: string;
begin
  mText := TAtlasPathEditorStrings.SummaryText(FEditor.Summary);
  if AMessage <> '' then
  begin
    mText := AMessage + ' · ' + mText;
  end;
  FSummary.ShowNote(mText, TAtlasSignalKind.Info);
end;

function TAtlasPathEditorDialog.FooterText: string;
begin
  Result := FSummary.Caption;
end;

function TAtlasPathEditorDialog.RowCount: Integer;
begin
  Result := FList.Items.Count;
end;

procedure TAtlasPathEditorDialog.SelectLevel(ALevel: Integer);
begin
  FEditor.Current := ALevel;
  FTabs.TabIndex := FEditor.Current;
  Refill(0);
end;

procedure TAtlasPathEditorDialog.TabChanged(Sender: TObject);
begin
  SelectLevel(FTabs.TabIndex);
end;

procedure TAtlasPathEditorDialog.SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateButtons;
end;

procedure TAtlasPathEditorDialog.ListDoubleClick(Sender: TObject);
begin
  Perform(TAtlasPathAction.Edit);
end;

procedure TAtlasPathEditorDialog.ListDragOver(Sender, ASource: TObject; AX, AY: Integer; AState: TDragState;
  var AAccept: Boolean);
begin
  AAccept := (ASource = FList) and (FList.GetItemAt(AX, AY) <> nil) and (Selected >= 0);
end;

procedure TAtlasPathEditorDialog.ListDragDrop(Sender, ASource: TObject; AX, AY: Integer);
var
  mTarget: TListItem;
  mFrom: Integer;
begin
  mTarget := FList.GetItemAt(AX, AY);
  mFrom := Selected;
  if (mTarget <> nil) and (mFrom >= 0) and (mTarget.Index <> mFrom) then
  begin
    Refill(FEditor.Move(mFrom, mTarget.Index - mFrom));
  end;
end;

procedure TAtlasPathEditorDialog.ListCustomDrawSubItem(Sender: TCustomListView; AItem: TListItem;
  ASubItem: Integer; AState: TCustomDrawState; var ADefaultDraw: Boolean);
var
  mEntry: TAtlasPathEntry;
begin
  ADefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, AItem.Selected, False);
  if (AItem.Index > High(FRows)) or AItem.Selected then
  begin
    Exit;
  end;
  mEntry := FRows[AItem.Index].Entry;
  if mEntry.State = TAtlasPathState.Missing then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  end
  else if mEntry.IsDuplicate or (mEntry.State in [TAtlasPathState.OnlyBinary, TAtlasPathState.Unresolved]) then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end
  else if mEntry.State = TAtlasPathState.FromParent then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Idle);
  end;
  if FRows[AItem.Index].OnlyHere and (ASubItem = cColumnScope) then
  begin
    Sender.Canvas.Font.Style := [fsBold];
  end;
end;

procedure TAtlasPathEditorDialog.AddEntry;
var
  mFolder: string;
begin
  if Assigned(FServices.Pick) and FServices.Pick(FEditor.Source.Folder, mFolder) then
  begin
    Refill(FEditor.Add(mFolder));
  end;
end;

procedure TAtlasPathEditorDialog.EditEntry;
var
  mText: string;
begin
  if Selected < 0 then
  begin
    Exit;
  end;
  mText := FEditor.Entries[Selected];
  if InputQuery(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.EditTitle),
    TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.EditPrompt), mText) and FEditor.Replace(Selected, mText) then
  begin
    Refill(Selected);
  end;
end;

procedure TAtlasPathEditorDialog.RemoveSelected;
var
  mIndexes: TArray<Integer>;
  mIndex, mFirst: Integer;
begin
  mIndexes := SelectedIndexes;
  if Length(mIndexes) = 0 then
  begin
    Exit;
  end;
  mFirst := mIndexes[0];
  // Von hinten, damit die Stellen davor gültig bleiben.
  for mIndex := High(mIndexes) downto 0 do
  begin
    FEditor.Remove(mIndexes[mIndex]);
  end;
  Refill(mFirst);
end;

procedure TAtlasPathEditorDialog.PasteEntries;
var
  mText: string;
  mAt, mCount: Integer;
begin
  mText := '';
  if Assigned(FServices.ClipboardText) then
  begin
    mText := FServices.ClipboardText();
  end;
  mAt := cNoSelection;
  if Selected >= 0 then
  begin
    mAt := Selected + 1;
  end;
  mCount := FEditor.Paste(mText, mAt);
  if mCount = 0 then
  begin
    ShowFooter(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.NothingToPaste));
    Exit;
  end;
  // Auf den ersten eingefügten Eintrag stellen (steht er schon in der Liste, auf den vorhandenen).
  Refill(Max(0, TAtlasPathList.IndexOf(FEditor.Entries, TAtlasPathList.Split(mText)[0])));
  ShowFooter(TAtlasPathEditorStrings.Fmt(TAtlasPathEditorTextId.Pasted, [mCount]));
end;

procedure TAtlasPathEditorDialog.CopyEntries;
var
  mIndexes: TArray<Integer>;
  mCount: Integer;
begin
  mIndexes := SelectedIndexes;
  if Assigned(FServices.Copy) then
  begin
    FServices.Copy(FEditor.CopyText(mIndexes));
    mCount := Length(mIndexes);
    if mCount = 0 then
    begin
      mCount := FList.Items.Count;
    end;
    ShowFooter(TAtlasPathEditorStrings.Fmt(TAtlasPathEditorTextId.Copied, [mCount]));
  end;
end;

procedure TAtlasPathEditorDialog.ShareEntry;
var
  mCount: Integer;
begin
  if not FEditor.CanShare(Selected) then
  begin
    ShowFooter(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.NoPeers));
    Exit;
  end;
  mCount := FEditor.ShareWithPeers(Selected);
  Refill(Selected);
  ShowFooter(TAtlasPathEditorStrings.Fmt(TAtlasPathEditorTextId.Shared, [mCount]));
end;

procedure TAtlasPathEditorDialog.RemoveEverywhere;
var
  mCount, mAt: Integer;
begin
  mAt := Selected;
  if not FEditor.CanShare(mAt) then
  begin
    ShowFooter(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.NoPeers));
    Exit;
  end;
  mCount := FEditor.RemoveEverywhere(mAt);
  Refill(mAt);
  ShowFooter(TAtlasPathEditorStrings.Fmt(TAtlasPathEditorTextId.RemovedEverywhere, [mCount]));
end;

procedure TAtlasPathEditorDialog.Perform(AAction: TAtlasPathAction);
begin
  case AAction of
    TAtlasPathAction.Add:
      AddEntry;
    TAtlasPathAction.Edit:
      EditEntry;
    TAtlasPathAction.Remove:
      RemoveSelected;
    TAtlasPathAction.MoveUp:
      Refill(FEditor.Move(Selected, -1));
    TAtlasPathAction.MoveDown:
      Refill(FEditor.Move(Selected, 1));
    TAtlasPathAction.MakeRelative:
      begin
        if FEditor.MakeRelative(Selected) then
        begin
          Refill(Selected);
        end
        else
        begin
          ShowFooter(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.NotRelative));
        end;
      end;
    TAtlasPathAction.Paste:
      PasteEntries;
    TAtlasPathAction.Copy:
      CopyEntries;
    TAtlasPathAction.Share:
      ShareEntry;
  else
    RemoveEverywhere;
  end;
end;

procedure TAtlasPathEditorDialog.ActionClick(Sender: TObject);
begin
  Perform(TAtlasPathAction(TButton(Sender).Tag));
end;

function TAtlasPathEditorDialog.KeyAction(AKey: Word; AShift: TShiftState; out AAction: TAtlasPathAction): Boolean;
begin
  Result := False;
  AAction := TAtlasPathAction.Edit;
  case AKey of
    VK_DELETE:
      begin
        AAction := TAtlasPathAction.Remove;
        Result := True;
      end;
    VK_F2:
      Result := True;
    VK_UP:
      begin
        AAction := TAtlasPathAction.MoveUp;
        Result := ssAlt in AShift;
      end;
    VK_DOWN:
      begin
        AAction := TAtlasPathAction.MoveDown;
        Result := ssAlt in AShift;
      end;
    Ord('V'):
      begin
        AAction := TAtlasPathAction.Paste;
        Result := ssCtrl in AShift;
      end;
    Ord('C'):
      begin
        AAction := TAtlasPathAction.Copy;
        Result := ssCtrl in AShift;
      end;
  end;
end;

procedure TAtlasPathEditorDialog.DialogKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
var
  mAction: TAtlasPathAction;
begin
  if KeyAction(AKey, AShift, mAction) then
  begin
    Perform(mAction);
    AKey := 0;
  end;
end;

end.
