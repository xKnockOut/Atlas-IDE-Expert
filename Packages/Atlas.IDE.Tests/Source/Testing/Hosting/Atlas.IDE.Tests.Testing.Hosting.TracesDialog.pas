unit Atlas.IDE.Tests.Testing.Hosting.TracesDialog;

// Fenster „Spuren der Tests“ (#2625), ohne Open Tools API:
//   Spuren der Tests: Lauf je Fixture, 14 Fixtures
//   Fixture                  | Spur
//   TTestSettingsTransfer    | + HKCU\Software\Demo\Profile\Test1 (angelegt, nicht gelöscht)
//   TTestWelcomeProjects     | ~ %APPDATA%\Demo\recent.json (geändert)
//   TTestExport              | + Projektordner\Export\out.csv (angelegt)
//   Neue Einträge lassen sich entfernen; … Doppelklick springt zur Fixture.
//                                    [Zur Fixture] [Spuren entfernen …] [Schließen]
// Die Zeilen und Hinweise kommen fertig aus Atlas.IDE.Tests.Testing.Traces (TAtlasTraceView); das Fenster zeigt sie
// nur. „Spuren entfernen …“ ruft den Haken des Aufrufers (er fragt nach, löscht und liefert die neue Sicht) und
// zeigt die Liste danach neu. Doppelklick, Eingabetaste und „Zur Fixture“ schließen das Fenster und nennen die
// gewählte Zeile; springen tut der Aufrufer (Editor erst nach dem modalen Fenster).

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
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
    procedure Fill;
    procedure ShowNotes;
    procedure UpdateButtons;
    function CanJump: Boolean;
    function AnyRemovable: Boolean;
    procedure Choose;
    procedure JumpClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure ListDblClick(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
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
    property List: TAtlasListView read FList;
    property JumpButton: TButton read FJump;
    property RemoveButton: TButton read FRemove;
    property Chosen: Integer read FChosen;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tests.Testing.Hosting.ListKeys,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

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
var
  mKind: TAtlasSignalKind;
begin
  mKind := TAtlasSignalKind.Warn;
  if Length(FView.Rows) = 0 then
  begin
    mKind := TAtlasSignalKind.Info;
  end;
  FNotes.ShowNote(String.Join(sLineBreak, FView.Notes), mKind);
end;

function TAtlasTestsTracesDialog.CanJump: Boolean;
begin
  Result := (FList.Selected <> nil) and (FList.Selected.Index <= High(FView.Rows)) and
    (FView.Rows[FList.Selected.Index].FileName <> '');
end;

function TAtlasTestsTracesDialog.AnyRemovable: Boolean;
var
  mRow: TAtlasTraceRow;
begin
  Result := False;
  for mRow in FView.Rows do
  begin
    Result := Result or mRow.Removable;
  end;
end;

procedure TAtlasTestsTracesDialog.UpdateButtons;
begin
  FJump.Enabled := CanJump;
  FRemove.Enabled := Assigned(FRemoveHook) and AnyRemovable;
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
