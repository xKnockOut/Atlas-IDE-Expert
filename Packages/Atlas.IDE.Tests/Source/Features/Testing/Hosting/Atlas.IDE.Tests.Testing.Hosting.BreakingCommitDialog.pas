/// <summary>Fenster mit dem Ergebnis der Suche nach dem verursachenden Commit bzw. Block.</summary>
/// <remarks>
/// Fenster „Verursachenden Commit suchen“ (#3932) und „Ursache unter meinen Änderungen suchen“ (#4003), ohne Open
/// Tools API:
///   Verursacher: c57e8c4 „…“ (PR #3831). Im Pfad des Tests geändert: TAtlasNoteAnchor.Resolve.
///   Schritt  Commit                Ergebnis
///   1        c57e8c4 Notizen …     rot
///   3 Stände gebaut (23 Commits im Bereich) · 7 min
///   [Zum Commit] [Vergleich] [Schließen]
/// Inhalt, Spalten und Knöpfe kommen fertig in TAtlasBreakingInfo. Die Wahl gibt das Fenster zurück; springen,
/// vergleichen und zurücknehmen macht der Aufrufer, nachdem das Fenster zu ist.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.BreakingCommitDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Fenster mit Aussage, Liste der Läufe bzw. Blöcke und Knöpfen; ohne Zeilen fehlt die Liste.</summary>
  TAtlasTestsBreakingCommitDialog = class(TAtlasDialog)
  public const
    /// <summary>Innenbreite des Fensters, logische Pixel.</summary>
    cDialogWidth = 640;
    /// <summary>Anfangshöhe der Liste, logische Pixel.</summary>
    cListHeight = 140;
    /// <summary>Höhe einer Aussage mit einer Zeile, logische Pixel.</summary>
    cNoteHeight = 24;
    /// <summary>Höhe jeder weiteren Zeile einer Aussage, logische Pixel.</summary>
    cLineHeight = 16;
    /// <summary>So viele Zeilen zeigt eine Aussage höchstens.</summary>
    cMaxLines = 8;
    /// <summary>Abstände (cRowGap), die beim Umbruch einer Notiz neben dem Text frei bleiben.</summary>
    cNoteGaps = 4;
    /// <summary>Breiten der Spalten, logische Pixel; die mittlere nimmt den Rest.</summary>
    cColumnWidths: array[0..2] of Integer = (60, 340, 200);
    /// <summary>Spalte, die den Rest der Breite nimmt.</summary>
    cFillColumn = 1;
    /// <summary>ModalResult der ersten Wahl; die übrigen folgen in der Reihenfolge von TAtlasBreakingChoice.</summary>
    cChoiceBase = 100;
  private
    /// <summary>Was das Fenster zeigt.</summary>
    FInfo: TAtlasBreakingInfo;
    /// <summary>Liste der Läufe bzw. Blöcke; nil ohne Zeilen.</summary>
    FList: TAtlasListView;
    /// <summary>Knöpfe in der Reihenfolge der Leiste, zuletzt „Schließen“.</summary>
    FButtons: TArray<TButton>;
    /// <summary>Höhe in logischen Pixeln, die AText umbrochen braucht.</summary>
    function NoteHeight(const AText: string): Integer;
    /// <summary>Zeile mit der leeren Liste und ihren Spalten anlegen.</summary>
    function AddRunList: TPanel;
    /// <summary>Knöpfe aus FInfo und „Schließen“ anlegen.</summary>
    procedure AddButtons;
    /// <summary>Zeilen in die Liste schreiben und die des Verursachers auswählen.</summary>
    procedure Fill;
    /// <summary>OnCustomDrawItem der Liste: rote Läufe in der Fehlerfarbe, ausgewählt in den Farben der
    /// Auswahl.</summary>
    procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
  protected
    /// <summary>Füllt die Liste, sobald sie ein Fenster hat.</summary>
    procedure DoShow; override;
  public
    /// <summary>Fenster für AInfo anlegen; zeigt es nicht.</summary>
    constructor CreateDialog(AOwner: TComponent; const AInfo: TAtlasBreakingInfo);
    /// <summary>Modal zeigen und freigeben; Close ohne Wahl.</summary>
    class function Execute(const AInfo: TAtlasBreakingInfo): TAtlasBreakingChoice; static;
    /// <summary>Wahl zum ModalResult des Fensters.</summary>
    class function ChoiceOf(AModalResult: TModalResult): TAtlasBreakingChoice; static;
    /// <summary>Liste der Läufe bzw. Blöcke (für Tests); nil ohne Zeilen.</summary>
    [TestSeam]
    property List: TAtlasListView read FList;
    /// <summary>Knöpfe von links nach rechts (für Tests).</summary>
    [TestSeam]
    property Buttons: TArray<TButton> read FButtons;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  System.Math,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

{ TAtlasTestsBreakingCommitDialog }

constructor TAtlasTestsBreakingCommitDialog.CreateDialog(AOwner: TComponent; const AInfo: TAtlasBreakingInfo);
var
  mKind: TAtlasSignalKind;
  mRow: TPanel;
begin
  inherited CreateDialog(AOwner, AInfo.Title, cDialogWidth);
  FInfo := AInfo;
  mKind := TAtlasSignalKind.Info;
  if AInfo.IsError then
  begin
    mKind := TAtlasSignalKind.Error;
  end;
  AddNote(NoteHeight(AInfo.Summary)).ShowNote(AInfo.Summary, mKind);
  mRow := nil;
  if Length(AInfo.Rows) > 0 then
  begin
    mRow := AddRunList;
  end;
  if AInfo.Stats <> '' then
  begin
    AddNote(cNoteHeight).ShowNote(AInfo.Stats, TAtlasSignalKind.Idle);
  end;
  AddButtons;
  FitHeight;
  if mRow <> nil then
  begin
    AllowResize(mRow);
    ActiveControl := FList;
  end
  else
  begin
    ActiveControl := FButtons[0];
  end;
end;

function TAtlasTestsBreakingCommitDialog.NoteHeight(const AText: string): Integer;
var
  mLine: string;
  mWidth, mLines: Integer;
begin
  // Nicht die ganze Breite: Beim Umbruch bleibt am Zeilenende Platz frei.
  mWidth := ScaleValue(cDialogWidth - cNoteGaps * cRowGap);
  mLines := 0;
  for mLine in AText.Replace(#13, '').Split([#10]) do
  begin
    mLines := mLines + TextWidth(Font, mLine) div mWidth + 1;
  end;
  Result := cNoteHeight + (EnsureRange(mLines, 1, cMaxLines) - 1) * cLineHeight;
end;

function TAtlasTestsBreakingCommitDialog.AddRunList: TPanel;
var
  mIndex: Integer;
begin
  Result := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Parent := Result;
  FList.Align := alClient;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.OnCustomDrawItem := ListCustomDrawItem;
  for mIndex := 0 to Min(High(FInfo.Columns), High(cColumnWidths)) do
  begin
    FList.AddColumn(FInfo.Columns[mIndex], cColumnWidths[mIndex]);
  end;
  FList.FillColumn(cFillColumn, cColumnWidths[cFillColumn]);
end;

procedure TAtlasTestsBreakingCommitDialog.AddButtons;
var
  mRow: TAtlasButtonRow;
  mKind: TAtlasButtonKind;
  mIndex: Integer;
begin
  mRow := AddButtonRow;
  SetLength(FButtons, Length(FInfo.Actions) + 1);
  mKind := TAtlasButtonKind.Default;
  for mIndex := 0 to High(FInfo.Actions) do
  begin
    FButtons[mIndex] := mRow.AddButton(FInfo.Actions[mIndex].Caption, mKind);
    FButtons[mIndex].ModalResult := cChoiceBase + Ord(FInfo.Actions[mIndex].Choice);
    mKind := TAtlasButtonKind.Plain;
  end;
  FButtons[High(FButtons)] := mRow.AddButton(
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsCompareClose), TAtlasButtonKind.Cancel);
  // Allein ist „Schließen“ auch die Vorgabe: Enter schließt wie Esc.
  FButtons[High(FButtons)].Default := Length(FInfo.Actions) = 0;
end;

procedure TAtlasTestsBreakingCommitDialog.DoShow;
begin
  inherited;
  // Die Liste hat erst jetzt ein Fenster.
  if (FList <> nil) and (FList.Items.Count = 0) then
  begin
    Fill;
  end;
end;

procedure TAtlasTestsBreakingCommitDialog.Fill;
var
  mRow: TAtlasBreakingRow;
  mItem: TListItem;
  mIndex, mSelected: Integer;
begin
  mSelected := 0;
  FList.Items.BeginUpdate;
  try
    for mIndex := 0 to High(FInfo.Rows) do
    begin
      mRow := FInfo.Rows[mIndex];
      mItem := FList.Items.Add;
      mItem.Caption := mRow.Step;
      mItem.SubItems.Add(mRow.Subject);
      mItem.SubItems.Add(mRow.Outcome);
      if mRow.Selected then
      begin
        mSelected := mIndex;
      end;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  FList.FitColumns;
  FList.SelectDataRow(mSelected);
end;

procedure TAtlasTestsBreakingCommitDialog.ListCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  if (Item.Index < 0) or (Item.Index > High(FInfo.Rows)) then
  begin
    Exit;
  end;
  // Auswahl aus Item.Selected, nicht aus cdsSelected: Das ist in der IDE bei jeder Zeile gesetzt.
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, False);
  if FInfo.Rows[Item.Index].Failed and not Item.Selected then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  end;
end;

class function TAtlasTestsBreakingCommitDialog.Execute(const AInfo: TAtlasBreakingInfo): TAtlasBreakingChoice;
var
  mDialog: TAtlasTestsBreakingCommitDialog;
begin
  mDialog := TAtlasTestsBreakingCommitDialog.CreateDialog(nil, AInfo);
  try
    Result := ChoiceOf(mDialog.ShowModal);
  finally
    mDialog.Free;
  end;
end;

class function TAtlasTestsBreakingCommitDialog.ChoiceOf(AModalResult: TModalResult): TAtlasBreakingChoice;
begin
  Result := TAtlasBreakingChoice.Close;
  if InRange(AModalResult, cChoiceBase, cChoiceBase + Ord(High(TAtlasBreakingChoice))) then
  begin
    Result := TAtlasBreakingChoice(AModalResult - cChoiceBase);
  end;
end;

end.
