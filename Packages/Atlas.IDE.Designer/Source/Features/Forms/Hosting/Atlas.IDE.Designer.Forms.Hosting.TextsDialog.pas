/// <summary>Dialog „Texte des Formulars“.</summary>
/// <remarks>
/// Dialog „Texte des Formulars“ (#728), reine VCL:
///   [Filter          ] [ ] Nur mit Hinweisen              12 Texte, 2 mit Hinweis
///   Komponente  Klasse   Eigenschaft  Text        Länge  Hinweise
///   btnSave     TButton  Caption      &amp;Speichern  10     Tastenkürzel doppelt (&amp;S: btnSearch)
///   [Text der markierten Zeile                         ] [Übernehmen] [Schließen]
/// Klick auf eine Spalte sortiert, ein Klick auf eine Zeile meldet die
/// Komponente (Auswahl im Designer). F2 oder Lostippen in der Liste bearbeitet
/// den Text; Enter übernimmt und springt zur nächsten Zeile, Esc schließt.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.TextsDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.IDE.Designer.Forms.Contract.FormTexts,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.IDE.Designer.Forms.Hosting.Dialog;

type
  /// <summary>Text von Eintrag AIndex auf AText setzen; liefert alle Einträge neu geprüft.</summary>
  TAtlasTextsChange = reference to function(AIndex: Integer; const AText: string): TArray<TAtlasTextEntry>;

  TAtlasTextsDialog = class(TAtlasDesignerDialog)
  public const
    cDialogWidth = 760;
    cListHeight = 380;
  private
    FLogic: TAtlasDesignerLogic;
    FEntries: TArray<TAtlasTextEntry>;
    FRows: TArray<Integer>;
    FSortColumn: Integer;
    FSortDescending: Boolean;
    FFilter: TEdit;
    FOnlyFindings: TCheckBox;
    FCount: TLabel;
    FList: TListView;
    FText: TEdit;
    FOnSelect: TProc<string>;
    FOnChange: TAtlasTextsChange;
    /// <summary>Legt die obere Zeile an: Filter, Kästchen „Nur mit Hinweisen“ und Zähler.</summary>
    procedure AddTop;
    /// <summary>Legt die Liste der Texte an.</summary>
    procedure AddList;
    /// <summary>Legt die untere Zeile mit dem Eingabefeld an.</summary>
    procedure AddBottom;
    /// <summary>Füllt die Liste nach Filter und Sortierung neu und wählt den Eintrag ASelect.</summary>
    procedure Fill(ASelect: Integer);
    /// <summary>Sortiert die Zeilen nach der gewählten Spalte.</summary>
    procedure SortRows;
    /// <summary>Index des gewählten Eintrags; -1 ohne Auswahl.</summary>
    function CurrentEntry: Integer;
    /// <summary>Filter geändert: füllt die Liste neu.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>Zeile gewählt: zeigt den Text im Eingabefeld und meldet die Komponente.</summary>
    procedure ListSelect(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Klick auf den Spaltenkopf: sortiert nach der Spalte, beim zweiten Klick absteigend.</summary>
    procedure ListColumnClick(Sender: TObject; AColumn: TListColumn);
    /// <summary>F2 in der Liste: springt ins Eingabefeld.</summary>
    procedure ListKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    /// <summary>Tippen in der Liste: beginnt den Text im Eingabefeld neu.</summary>
    procedure ListKeyPress(Sender: TObject; var AKey: Char);
    /// <summary>Enter im Eingabefeld: übernimmt den Text.</summary>
    procedure TextKeyPress(Sender: TObject; var AKey: Char);
    /// <summary>Übernimmt den Text für den gewählten Eintrag und geht zur nächsten Zeile.</summary>
    procedure ApplyClick(Sender: TObject);
  public
    /// <summary>Dialog für das Formular AForm mit AEntries; AOnSelect meldet die gewählte Komponente, AOnChange
    /// übernimmt einen Text.</summary>
    constructor CreateDialog(AOwner: TComponent; const AForm: string; const AEntries: TArray<TAtlasTextEntry>;
      const AOnSelect: TProc<string>; const AOnChange: TAtlasTextsChange; ALogic: TAtlasDesignerLogic);
    /// <summary>Text der Spalte AColumn (0 Komponente … 5 Hinweise).</summary>
    class function Cell(const AEntry: TAtlasTextEntry; AColumn: Integer): string; static;
    /// <summary>Hinweise als Text, durch „; “ getrennt.</summary>
    class function FindingsText(const AEntry: TAtlasTextEntry): string; static;
    /// <summary>Modal zeigen.</summary>
    class procedure Execute(ALogic: TAtlasDesignerLogic; const AForm: string; const AEntries: TArray<TAtlasTextEntry>;
      const AOnSelect: TProc<string>; const AOnChange: TAtlasTextsChange); static;
    /// <summary>Liste der Texte.</summary>
    property List: TListView read FList;
    /// <summary>Filterfeld.</summary>
    property Filter: TEdit read FFilter;
    /// <summary>Kästchen „Nur mit Hinweisen“.</summary>
    property OnlyFindings: TCheckBox read FOnlyFindings;
    /// <summary>Eingabefeld für den Text.</summary>
    property TextEdit: TEdit read FText;
  end;

implementation

uses
  Atlas.Text.Chars,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView,
  System.Generics.Defaults,
  System.Generics.Collections,
  Winapi.Windows,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

const
  cColumnWidths: array [0 .. 4] of Integer = (120, 100, 140, 180, 50);
  cComponentColumn = 0;
  cClassColumn = 1;
  cPropertyColumn = 2;
  cTextColumn = 3;
  cLengthColumn = 4;
  cFindingsColumn = 5;
  cVerticalGaps = 4;

function FindingText(const AFinding: TAtlasTextFinding): string;
const
  cIds: array [TAtlasTextCheck] of TAtlasDesignerTextId = (TAtlasDesignerTextId.TextFindingAccelerators,
    TAtlasDesignerTextId.TextFindingVariants, TAtlasDesignerTextId.TextFindingTruncated,
    TAtlasDesignerTextId.TextFindingWhitespace, TAtlasDesignerTextId.TextFindingLabelColon);
begin
  Result := TAtlasDesignerStrings.Fmt(cIds[AFinding.Check], [AFinding.Detail]);
end;

{ TAtlasTextsDialog }

constructor TAtlasTextsDialog.CreateDialog(AOwner: TComponent; const AForm: string;
  const AEntries: TArray<TAtlasTextEntry>; const AOnSelect: TProc<string>; const AOnChange: TAtlasTextsChange;
    ALogic: TAtlasDesignerLogic);
begin
  inherited CreateDesignerDialog(AOwner, TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerTextsTitle, [AForm]),
    cDialogWidth, bsSizeToolWin);
  FLogic := ALogic;
  FEntries := AEntries;
  FOnSelect := AOnSelect;
  FOnChange := AOnChange;
  FSortColumn := -1;
  AddTop;
  AddBottom;
  AddList;
  // Abstände über dem Filter, über und unter der Liste und unter dem Textfeld.
  ClientHeight := ScaleValue(cListHeight) + FFilter.Height + FText.Height + cVerticalGaps * Gap;
  Fill(-1);
  ActiveControl := FList;
end;

procedure TAtlasTextsDialog.AddTop;
var
  mPanel: TPanel;
  mFilterBar: TAtlasFilterBar;
begin
  mPanel := TPanel.Create(Self);
  mPanel.Parent := Self;
  mPanel.Align := alTop;
  mPanel.BevelOuter := bvNone;
  mPanel.AlignWithMargins := True;
  mPanel.Margins.SetBounds(Gap, Gap, Gap, 0);
  // Filterleiste: Enter und Esc gehen an den Dialog.
  mFilterBar := TAtlasFilterBar.Create(Self);
  mFilterBar.Parent := mPanel;
  mFilterBar.Align := alLeft;
  mFilterBar.Width := ScaleValue(cColumnWidths[cComponentColumn] * 2);
  mFilterBar.Delay := 0;
  mFilterBar.PassEnter := True;
  mFilterBar.EscMode := TAtlasFilterEsc.PassThrough;
  mFilterBar.OnFilter := FilterChange;
  FFilter := mFilterBar.Edit;
  FFilter.AlignWithMargins := False;
  FFilter.TextHint := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsFilter);
  mPanel.Height := FFilter.Height;
  FOnlyFindings := TCheckBox.Create(Self);
  FOnlyFindings.Parent := mPanel;
  FOnlyFindings.Align := alLeft;
  FOnlyFindings.AlignWithMargins := True;
  FOnlyFindings.Margins.SetBounds(Gap, 0, 0, 0);
  FOnlyFindings.Left := mFilterBar.Width + 1;
  FOnlyFindings.Width := ScaleValue(cColumnWidths[cTextColumn]);
  FOnlyFindings.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsOnlyFindings);
  FOnlyFindings.OnClick := FilterChange;
  FCount := TLabel.Create(Self);
  FCount.Parent := mPanel;
  FCount.Align := alRight;
  FCount.Layout := tlCenter;
  FCount.ShowAccelChar := False;
end;

procedure TAtlasTextsDialog.AddList;
var
  mColumn: TListColumn;
  mIndex: Integer;
begin
  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(Gap, Gap, Gap, 0);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  for mIndex := 0 to cFindingsColumn do
  begin
    mColumn := FList.Columns.Add;
    if mIndex < cFindingsColumn then
    begin
      mColumn.Width := ScaleValue(cColumnWidths[mIndex]);
    end
    else
    begin
      mColumn.AutoSize := True;
    end;
  end;
  FList.Columns[cComponentColumn].Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsComponent);
  FList.Columns[cClassColumn].Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsClass);
  FList.Columns[cPropertyColumn].Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsProperty);
  FList.Columns[cTextColumn].Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsText);
  FList.Columns[cLengthColumn].Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsLength);
  FList.Columns[cFindingsColumn].Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsFindings);
  FList.OnSelectItem := ListSelect;
  FList.OnColumnClick := ListColumnClick;
  FList.OnKeyDown := ListKeyDown;
  FList.OnKeyPress := ListKeyPress;
end;

procedure TAtlasTextsDialog.AddBottom;
var
  mPanel: TPanel;
  mButton: TButton;
begin
  mPanel := TPanel.Create(Self);
  mPanel.Parent := Self;
  mPanel.Align := alBottom;
  mPanel.BevelOuter := bvNone;
  mPanel.AlignWithMargins := True;
  mPanel.Margins.SetBounds(Gap, Gap, Gap, Gap);
  mButton := TButton.Create(Self);
  mButton.Parent := mPanel;
  mButton.Align := alRight;
  mButton.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsClose);
  mButton.Cancel := True;
  mButton.ModalResult := mrCancel;
  mButton := TButton.Create(Self);
  mButton.Parent := mPanel;
  mButton.Align := alRight;
  mButton.AlignWithMargins := True;
  mButton.Margins.SetBounds(Gap, 0, Gap, 0);
  mButton.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsApply);
  mButton.OnClick := ApplyClick;
  FText := TEdit.Create(Self);
  FText.Parent := mPanel;
  FText.Align := alClient;
  FText.OnKeyPress := TextKeyPress;
  mPanel.Height := FText.Height;
end;

procedure TAtlasTextsDialog.Fill(ASelect: Integer);
var
  mIndex, mColumn, mFindings: Integer;
  mItem: TListItem;
begin
  FRows := nil;
  mFindings := 0;
  for mIndex := 0 to High(FEntries) do
  begin
    if FEntries[mIndex].HasFindings then
    begin
      Inc(mFindings);
    end;
    if FLogic.Model.FormTexts.Matches(FEntries[mIndex], FFilter.Text, FOnlyFindings.Checked) then
    begin
      FRows := FRows + [mIndex];
    end;
  end;
  SortRows;
  FCount.Caption := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerTextsCount, [Length(FEntries), mFindings]);
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex in FRows do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := Cell(FEntries[mIndex], 0);
      for mColumn := 1 to cFindingsColumn do
      begin
        mItem.SubItems.Add(Cell(FEntries[mIndex], mColumn));
      end;
      if mIndex = ASelect then
      begin
        mItem.Selected := True;
        mItem.Focused := True;
        mItem.MakeVisible(False);
      end;
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

procedure TAtlasTextsDialog.SortRows;
var
  mColumn: Integer;
  mDescending: Boolean;
begin
  if FSortColumn < 0 then
  begin
    Exit;
  end;
  mColumn := FSortColumn;
  mDescending := FSortDescending;
  TArray.Sort<Integer>(FRows, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      if mColumn = cLengthColumn then
      begin
        Result := Length(FEntries[ALeft].Text) - Length(FEntries[ARight].Text);
      end
      else
      begin
        Result := CompareText(Cell(FEntries[ALeft], mColumn), Cell(FEntries[ARight], mColumn));
      end;
      if mDescending then
      begin
        Result := -Result;
      end;
      if Result = 0 then
      begin
        Result := ALeft - ARight;
      end;
    end));
end;

function TAtlasTextsDialog.CurrentEntry: Integer;
begin
  Result := -1;
  if (FList.Selected <> nil) and (FList.Selected.Index <= High(FRows)) then
  begin
    Result := FRows[FList.Selected.Index];
  end;
end;

procedure TAtlasTextsDialog.FilterChange(Sender: TObject);
begin
  Fill(CurrentEntry);
end;

procedure TAtlasTextsDialog.ListSelect(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if not ASelected or (CurrentEntry < 0) then
  begin
    Exit;
  end;
  FText.Text := FEntries[CurrentEntry].Text;
  if Assigned(FOnSelect) then
  begin
    FOnSelect(FEntries[CurrentEntry].Component);
  end;
end;

procedure TAtlasTextsDialog.ListColumnClick(Sender: TObject; AColumn: TListColumn);
begin
  // Zweiter Klick auf dieselbe Spalte kehrt um, Pfeil im Kopf (#3878).
  FSortDescending := (AColumn.Index = FSortColumn) and not FSortDescending;
  FSortColumn := AColumn.Index;
  Fill(CurrentEntry);
  (FList as TAtlasListView).MarkSorted(FSortColumn, FSortDescending);
end;

procedure TAtlasTextsDialog.ListKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  if (AKey = VK_F2) and (CurrentEntry >= 0) then
  begin
    AKey := 0;
    FText.SetFocus;
    FText.SelectAll;
  end;
end;

procedure TAtlasTextsDialog.ListKeyPress(Sender: TObject; var AKey: Char);
begin
  // Lostippen ersetzt den Text der markierten Zeile.
  if TTextChars.IsTyped(AKey) and (CurrentEntry >= 0) then
  begin
    FText.SetFocus;
    FText.Text := AKey;
    FText.SelStart := Length(FText.Text);
    AKey := #0;
  end;
end;

procedure TAtlasTextsDialog.TextKeyPress(Sender: TObject; var AKey: Char);
begin
  if AKey = #13 then
  begin
    AKey := #0;
    ApplyClick(Sender);
  end;
end;

procedure TAtlasTextsDialog.ApplyClick(Sender: TObject);
var
  mEntry, mRow: Integer;
begin
  mEntry := CurrentEntry;
  if (mEntry < 0) or not Assigned(FOnChange) then
  begin
    Exit;
  end;
  mRow := FList.Selected.Index;
  if FText.Text <> FEntries[mEntry].Text then
  begin
    FEntries := FOnChange(mEntry, FText.Text);
    Fill(mEntry);
  end;
  // Nächste Zeile; fällt die bearbeitete aus dem Filter, steht die nächste schon an ihrer Stelle.
  if FList.Selected <> nil then
  begin
    mRow := FList.Selected.Index + 1;
  end;
  if mRow <= High(FRows) then
  begin
    FList.Items[mRow].Selected := True;
    FList.Items[mRow].Focused := True;
    FList.Items[mRow].MakeVisible(False);
  end;
  FList.SetFocus;
end;

class function TAtlasTextsDialog.Cell(const AEntry: TAtlasTextEntry; AColumn: Integer): string;
begin
  case AColumn of
    cComponentColumn:
      Result := AEntry.Component;
    cClassColumn:
      Result := AEntry.ClassName;
    cPropertyColumn:
      Result := AEntry.Path;
    cTextColumn:
      Result := AEntry.Text;
    cLengthColumn:
      Result := IntToStr(Length(AEntry.Text));
  else
    Result := FindingsText(AEntry);
  end;
end;

class function TAtlasTextsDialog.FindingsText(const AEntry: TAtlasTextEntry): string;
var
  mFinding: TAtlasTextFinding;
begin
  Result := '';
  for mFinding in AEntry.Findings do
  begin
    if Result <> '' then
    begin
      Result := Result + '; ';
    end;
    Result := Result + FindingText(mFinding);
  end;
end;

class procedure TAtlasTextsDialog.Execute(ALogic: TAtlasDesignerLogic; const AForm: string;
  const AEntries: TArray<TAtlasTextEntry>; const AOnSelect: TProc<string>; const AOnChange: TAtlasTextsChange);
var
  mDialog: TAtlasTextsDialog;
begin
  mDialog := TAtlasTextsDialog.CreateDialog(nil, AForm, AEntries, AOnSelect, AOnChange, ALogic);
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

end.
