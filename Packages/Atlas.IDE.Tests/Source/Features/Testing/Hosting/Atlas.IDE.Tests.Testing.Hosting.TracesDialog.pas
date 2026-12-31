/// <summary>Fenster „Spuren der Tests“: Spuren je Fixture, Sprung zur Fixture und Entfernen neuer Einträge.</summary>
/// <remarks>
/// Fenster „Spuren der Tests“ (#2625), ohne Open Tools API:
///   Spuren der Tests: Lauf je Fixture, 14 Fixtures
///   Fixture                  | Spur
///   TTestSettingsTransfer    | + HKCU\Software\Demo\Profile\Test1 (angelegt, nicht gelöscht)
///   TTestWelcomeProjects     | ~ %APPDATA%\Demo\recent.json (geändert)
///   TTestExport              | + Projektordner\Export\out.csv (angelegt)
///   Neue Einträge lassen sich entfernen; … Doppelklick springt zur Fixture.
///                                    [Zur Fixture] [Spuren entfernen …] [Schließen]
/// Die Zeilen und Hinweise kommen fertig aus Atlas.IDE.Tests.Testing.Traces (TAtlasTraceView); das Fenster zeigt sie
/// nur. „Spuren entfernen …“ ruft den Haken des Aufrufers (er fragt nach, löscht und liefert die neue Sicht) und
/// zeigt die Liste danach neu. Doppelklick, Eingabetaste und „Zur Fixture“ schließen das Fenster und nennen die
/// gewählte Zeile; springen tut der Aufrufer (Editor erst nach dem modalen Fenster).</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.TracesDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasTestsTracesDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 900;
    cListHeight = 300;
    cFixtureWidth = 260;
    cTraceMinWidth = 520;
    /// <summary>Spalte „Spur“: Sie füllt die Breite.</summary>
    cTraceColumn = 1;
    cNotesHeight = 48;
    cHintHeight = 48;
  private
    FView: TAtlasTraceView;
    FRemoveHook: TAtlasTraceRemoveFunc;
    FList: TAtlasListView;
    FNotes: TAtlasNoteLabel;
    FJump: TButton;
    FRemove: TButton;
    FClose: TButton;
    FChosen: Integer;
    /// <summary>Zeilen der Spuren aus FView in die Liste schreiben.</summary>
    procedure Fill;
    /// <summary>Hinweise unter der Liste setzen.</summary>
    procedure ShowNotes;
    /// <summary>Knöpfe „Zur Fixture“ und „Spuren entfernen …“ nachführen.</summary>
    procedure UpdateButtons;
    /// <summary>Lässt sich zur gewählten Zeile springen?</summary>
    function CanJump: Boolean;
    /// <summary>Gewählte Zeile als Ergebnis merken und das Fenster schließen, wenn sich springen lässt.</summary>
    procedure Choose;
    /// <summary>Knopf „Zur Fixture“: Zeile wählen.</summary>
    procedure JumpClick(Sender: TObject);
    /// <summary>Knopf „Spuren entfernen …“: neue Einträge entfernen.</summary>
    procedure RemoveClick(Sender: TObject);
    /// <summary>Doppelklick wählt die Zeile.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Enter wählt die Zeile.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Auswahl geändert: Knöpfe nachführen.</summary>
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
  protected
    procedure DoShow; override;
  public
    /// <summary>AView ist die Sicht; ARemove (darf nil sein) entfernt die neuen Einträge und liefert die Sicht
    /// danach.</summary>
    constructor CreateDialog(AOwner: TComponent; const AView: TAtlasTraceView; const ARemove: TAtlasTraceRemoveFunc);
    /// <summary>Zeilen eintragen, sobald die Liste ein Fenster hat (auch für Tests).</summary>
    procedure ShowRows;
    /// <summary>„Spuren entfernen …“: Haken rufen und die Liste mit der neuen Sicht zeigen.</summary>
    procedure RemoveTraces;
    /// <summary>Modal zeigen; Ergebnis ist die gewählte Zeile (Doppelklick, Eingabetaste, „Zur Fixture“), sonst -1.
    /// </summary>
    class function Execute(const AView: TAtlasTraceView; const ARemove: TAtlasTraceRemoveFunc): Integer; static;
    /// <summary>Liste der Spuren (für Tests).</summary>
    [TestSeam]
    property List: TAtlasListView read FList;
    /// <summary>Knopf „Zur Fixture“ (für Tests).</summary>
    [TestSeam]
    property JumpButton: TButton read FJump;
    /// <summary>Knopf „Spuren entfernen …“ (für Tests).</summary>
    [TestSeam]
    property RemoveButton: TButton read FRemove;
    /// <summary>Index der gewählten Zeile; -1 ohne Wahl.</summary>
    property Chosen: Integer read FChosen;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tests.Testing.Hosting.ListKeys,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.ResultLists;

{ TAtlasTestsTracesDialog }

constructor TAtlasTestsTracesDialog.CreateDialog(AOwner: TComponent; const AView: TAtlasTraceView;
  const ARemove: TAtlasTraceRemoveFunc);
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesTitle) + ': ' +
    AView.Title, cDialogWidth);
  FView := AView;
  FRemoveHook := ARemove;
  FChosen := -1;
  mRow := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Parent := mRow;
  FList.Align := alClient;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.Sortable := False;
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesColumnFixture), cFixtureWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesColumnTrace), cTraceMinWidth);
  FList.FillColumn(cTraceColumn, cTraceMinWidth);
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  FList.OnSelectItem := ListSelect;
  // Hinweise des Standes (abgeschnitten, nicht entfernt) und die Erklärung darunter.
  FNotes := AddNote(cNotesHeight);
  AddNote(cHintHeight).ShowNote(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesHint),
    TAtlasSignalKind.Info);
  mButtons := AddButtonRow;
  FJump := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesJump));
  FJump.OnClick := JumpClick;
  FRemove := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesRemove));
  FRemove.OnClick := RemoveClick;
  FClose := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsCompareClose),
    TAtlasButtonKind.Cancel);
  ActiveControl := FList;
  ShowNotes;
  UpdateButtons;
  FitHeight;
  AllowResize(mRow);
end;

procedure TAtlasTestsTracesDialog.DoShow;
begin
  inherited;
  ShowRows;
end;

procedure TAtlasTestsTracesDialog.Fill;
var
  mRow: TAtlasTraceRow;
  mItem: TListItem;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mRow in FView.Rows do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := mRow.Fixture;
      mItem.SubItems.Add(mRow.Text);
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FList.Items.Count > 0 then
  begin
    FList.Items[0].Selected := True;
    FList.Items[0].Focused := True;
  end;
  FList.FitColumns;
end;

procedure TAtlasTestsTracesDialog.ShowNotes;
begin
  FNotes.ShowNote(TAtlasTestsTraceRows.NotesText(FView), TAtlasTestsTraceRows.NotesKind(FView));
end;

function TAtlasTestsTracesDialog.CanJump: Boolean;
var
  mSelected: Integer;
begin
  mSelected := -1;
  if FList.Selected <> nil then
  begin
    mSelected := FList.Selected.Index;
  end;
  Result := TAtlasTestsTraceRows.CanJump(FView, mSelected);
end;

procedure TAtlasTestsTracesDialog.UpdateButtons;
begin
  FJump.Enabled := CanJump;
  FRemove.Enabled := Assigned(FRemoveHook) and TAtlasTestsTraceRows.AnyRemovable(FView);
end;

procedure TAtlasTestsTracesDialog.Choose;
begin
  if not CanJump then
  begin
    Exit;
  end;
  FChosen := FList.Selected.Index;
  ModalResult := mrOk;
end;

procedure TAtlasTestsTracesDialog.JumpClick(Sender: TObject);
begin
  Choose;
end;

procedure TAtlasTestsTracesDialog.RemoveClick(Sender: TObject);
begin
  RemoveTraces;
end;

procedure TAtlasTestsTracesDialog.ListDblClick(Sender: TObject);
begin
  Choose;
end;

procedure TAtlasTestsTracesDialog.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasTestsListKeys.ChooseOnReturn(Key, Choose);
end;

procedure TAtlasTestsTracesDialog.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateButtons;
end;

procedure TAtlasTestsTracesDialog.ShowRows;
begin
  if FList.Items.Count = 0 then
  begin
    Fill;
  end;
  UpdateButtons;
end;

procedure TAtlasTestsTracesDialog.RemoveTraces;
begin
  if not Assigned(FRemoveHook) then
  begin
    Exit;
  end;
  FView := FRemoveHook();
  Fill;
  ShowNotes;
  UpdateButtons;
end;

class function TAtlasTestsTracesDialog.Execute(const AView: TAtlasTraceView;
  const ARemove: TAtlasTraceRemoveFunc): Integer;
var
  mDialog: TAtlasTestsTracesDialog;
begin
  mDialog := TAtlasTestsTracesDialog.CreateDialog(nil, AView, ARemove);
  try
    Result := -1;
    if mDialog.ShowModal = mrOk then
    begin
      Result := mDialog.Chosen;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
