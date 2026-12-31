/// <summary>Modaler Dialog „Projektoptionen durchsuchen“ (VCL, im Code gebaut): Suchfeld, Treffer und ihre Werte je
/// Konfiguration und Plattform.</summary>
/// <remarks>
/// Modaler Dialog „Projektoptionen durchsuchen“ (#792), reine VCL, im Code gebaut:
/// - Oben das Suchfeld; jede Änderung stößt nach kurzer Pause (OnSearch) die Suche beim Server an, die Treffer kommen
///   über ShowResult.
/// - Die Liste zeigt je Treffer Anzeigename, Seite in den Projektoptionen und die Werte; darunter der Wert je
///   Konfiguration und Plattform mit Herkunft zum gewählten Treffer. Weicht der Wert ab, steht er fett in der
///   Warnfarbe.
/// - Pfeil hoch und runter wählen den Treffer, auch im Suchfeld; Enter schließt mit mrOk („Seite öffnen“), Strg+C
///   kopiert Name und Werte (OnCopy), Esc schließt.
/// Nur lesen: Ändern bleibt in den Projektoptionen der IDE, die der Dienst nach dem Schließen auf der Seite öffnet.
/// </remarks>
unit Atlas.IDE.Build.ProjectOptionSearch.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Build.ProjectOptionSearch.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Suche für diese Eingabe beim Server anstoßen; die Antwort kommt über ShowResult.</summary>
  TAtlasOptionSearchRequest = reference to procedure(const AQuery: string);

  TAtlasOptionSearchDialog = class(TAtlasDialog)
  private
    FResult: TAtlasOptionSearchResult;
    FOnSearch: TAtlasOptionSearchRequest;
    FOnCopy: TAtlasOptionSearchCopyHit;
    FSearch: TEdit;
    FList: TAtlasListView;
    FDetails: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FTimer: TTimer;
    FPending: Boolean;
    /// <summary>Neue Liste in AParent.</summary>
    function NewList(AParent: TWinControl): TAtlasListView;
    /// <summary>Legt die Spalten der Trefferliste und der Wertetabelle an.</summary>
    procedure FillColumns;
    /// <summary>Füllt die Trefferliste.</summary>
    procedure FillHits;
    /// <summary>Füllt die Werte je Konfiguration und Plattform zum gewählten Treffer.</summary>
    procedure FillDetails;
    /// <summary>Zeigt die Werte und die Hinweiszeile zum gewählten Treffer oder „wird gelesen“.</summary>
    procedure ShowSelection;
    /// <summary>Suchtext geändert: startet den Zeitgeber neu.</summary>
    procedure QueryChanged(Sender: TObject);
    /// <summary>Pause abgelaufen: sucht jetzt.</summary>
    procedure TimerElapsed(Sender: TObject);
    /// <summary>Treffer gewählt: zeigt seine Werte.</summary>
    procedure SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Tasten des Dialogs: ↑/↓ wechseln den Treffer, Strg+C kopiert ihn.</summary>
    procedure DialogKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    /// <summary>Zeichnet abweichende Werte fett in der Warnfarbe.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer;
      AState: TCustomDrawState; var ADefaultDraw: Boolean);
    /// <summary>Wählt den Treffer ADelta Zeilen weiter, begrenzt auf die Liste.</summary>
    procedure MoveSelection(ADelta: Integer);
    /// <summary>Stößt die Suche mit dem jetzigen Suchtext an.</summary>
    procedure SearchNow;
  public
    /// <summary>Baut den Dialog für das Projekt AProjectName mit dem Suchtext AQuery.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProjectName, AQuery: string);
    /// <summary>Treffer des Servers zeigen und den ersten wählen.</summary>
    procedure ShowResult(const AResult: TAtlasOptionSearchResult);
    /// <summary>Fehler bei der Suche; die alten Treffer bleiben stehen.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Suchtext setzen wie durch Eingabe; die Suche läuft sofort.</summary>
    procedure SetQuery(const AQuery: string);
    /// <summary>Gewählter Treffer; False ohne Treffer.</summary>
    function SelectedHit(out AHit: TAtlasOptionSearchHit): Boolean;
    /// <summary>Gewählten Treffer kopieren (OnCopy).</summary>
    procedure CopySelected;
    /// <summary>Zeile des Treffers wählen wie durch Klick (Reihenfolge der Anzeige).</summary>
    procedure SelectRow(ARow: Integer);
    /// <summary>Die gezeigten Treffer.</summary>
    property Answer: TAtlasOptionSearchResult read FResult;
    /// <summary>Sucht beim Server nach dem Suchtext.</summary>
    property OnSearch: TAtlasOptionSearchRequest read FOnSearch write FOnSearch;
    /// <summary>Kopiert Name und Werte eines Treffers.</summary>
    property OnCopy: TAtlasOptionSearchCopyHit read FOnCopy write FOnCopy;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.ProjectOptionSearch.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 900;
  cSearchHeight = 26;
  cListHeight = 280;
  cDetailsHeight = 120;
  cNoteHeight = 20;
  cOptionColumnWidth = 280;
  cPageColumnWidth = 300;
  cValueColumnWidth = 280;
  cConfigColumnWidth = 220;
  cOriginColumnWidth = 300;
  /// <summary>Entwurfszeit der Eingabe: Nach dieser Pause fragt der Dialog den Server.</summary>
  cSearchDelayMs = 200;
  cNoSelection = -1;
  cValueSubItem = 2;

{ TAtlasOptionSearchDialog }

constructor TAtlasOptionSearchDialog.CreateDialog(AOwner: TComponent; const AProjectName, AQuery: string);
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasOptionSearchStrings.Fmt(TAtlasOptionSearchTextId.Title, [AProjectName]),
    cDialogWidth);
  mRow := AddRow(cSearchHeight);
  FSearch := TEdit.Create(Self);
  FSearch.Parent := mRow;
  FSearch.Align := alClient;
  FSearch.TextHint := TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.SearchHint);
  FSearch.Text := AQuery;
  FSearch.OnChange := QueryChanged;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cSearchDelayMs;
  FTimer.OnTimer := TimerElapsed;
  FList := NewList(AddRow(cListHeight));
  FList.OnSelectItem := SelectionChanged;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FDetails := NewList(AddRow(cDetailsHeight));
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.OpenPage), TAtlasButtonKind.Default);
  mButtons.AddButton(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.Close), TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(FList.Parent);
  FillColumns;
  KeyPreview := True;
  OnKeyDown := DialogKeyDown;
  ActiveControl := FSearch;
end;

function TAtlasOptionSearchDialog.NewList(AParent: TWinControl): TAtlasListView;
begin
  Result := TAtlasListView.Create(Self);
  Result.Sortable := True;
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.Align := alClient;
  Result.Parent := AParent;
end;

procedure TAtlasOptionSearchDialog.FillColumns;
begin
  FList.HandleNeeded;
  FList.AddColumn(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.ColumnOption), cOptionColumnWidth);
  FList.AddColumn(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.ColumnPage), cPageColumnWidth);
  FList.AddColumn(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.ColumnValue), cValueColumnWidth);
  FDetails.HandleNeeded;
  FDetails.AddColumn(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.DetailColumn), cConfigColumnWidth);
  FDetails.AddColumn(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.DetailValue), cValueColumnWidth);
  FDetails.AddColumn(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.DetailOrigin), cOriginColumnWidth);
end;

procedure TAtlasOptionSearchDialog.ShowResult(const AResult: TAtlasOptionSearchResult);
begin
  FPending := False;
  FResult := AResult;
  FillHits;
end;

procedure TAtlasOptionSearchDialog.FillHits;
var
  mHit: TAtlasOptionSearchHit;
  mItem: TListItem;
begin
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mHit in FResult.Hits do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := mHit.Display;
      mItem.SubItems.Add(mHit.Page);
      mItem.SubItems.Add(TAtlasOptionSearchStrings.ValueSummary(mHit));
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
  if FList.Items.Count > 0 then
  begin
    SelectRow(0);
  end
  else
  begin
    ShowSelection;
  end;
end;

procedure TAtlasOptionSearchDialog.SelectRow(ARow: Integer);
begin
  if (ARow >= 0) and (ARow < FList.Items.Count) then
  begin
    FList.Selected := FList.Items[ARow];
    FList.ItemFocused := FList.Items[ARow];
    FList.Items[ARow].MakeVisible(False);
  end;
  ShowSelection;
end;

function TAtlasOptionSearchDialog.SelectedHit(out AHit: TAtlasOptionSearchHit): Boolean;
begin
  AHit := Default(TAtlasOptionSearchHit);
  Result := (FList.Selected <> nil) and (FList.SelectedRow <= High(FResult.Hits));
  if Result then
  begin
    AHit := FResult.Hits[FList.SelectedRow];
  end;
end;

procedure TAtlasOptionSearchDialog.FillDetails;
var
  mHit: TAtlasOptionSearchHit;
  mIndex: Integer;
  mItem: TListItem;
begin
  FDetails.HandleNeeded;
  FDetails.Items.BeginUpdate;
  try
    FDetails.Items.Clear;
    if SelectedHit(mHit) then
    begin
      for mIndex := 0 to High(mHit.Cells) do
      begin
        mItem := FDetails.Items.Add;
        mItem.Caption := '';
        if mIndex <= High(FResult.Columns) then
        begin
          mItem.Caption := FResult.Columns[mIndex];
        end;
        mItem.SubItems.Add(TAtlasOptionSearchStrings.CellText(mHit.Cells[mIndex]));
        mItem.SubItems.Add(mHit.Cells[mIndex].Origin);
      end;
    end;
  finally
    FDetails.Items.EndUpdate;
    FDetails.Resort;
  end;
end;

procedure TAtlasOptionSearchDialog.ShowSelection;
var
  mHit: TAtlasOptionSearchHit;
begin
  FillDetails;
  if SelectedHit(mHit) then
  begin
    FNote.ShowNote(TAtlasOptionSearchStrings.HitNote(mHit), TAtlasSignalKind.Info);
  end
  else if FPending then
  begin
    FNote.ShowNote(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.Reading), TAtlasSignalKind.Info);
  end
  else
  begin
    FNote.ShowNote(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoHits), TAtlasSignalKind.Info);
  end;
end;

procedure TAtlasOptionSearchDialog.ShowError(const AText: string);
begin
  FPending := False;
  FNote.ShowNote(AText, TAtlasSignalKind.Error);
end;

procedure TAtlasOptionSearchDialog.SearchNow;
begin
  FTimer.Enabled := False;
  FPending := True;
  if Assigned(FOnSearch) then
  begin
    FOnSearch(Trim(FSearch.Text));
  end;
end;

procedure TAtlasOptionSearchDialog.SetQuery(const AQuery: string);
begin
  FSearch.Text := AQuery;
  SearchNow;
end;

procedure TAtlasOptionSearchDialog.QueryChanged(Sender: TObject);
begin
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TAtlasOptionSearchDialog.TimerElapsed(Sender: TObject);
begin
  SearchNow;
end;

procedure TAtlasOptionSearchDialog.SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if ASelected then
  begin
    ShowSelection;
  end;
end;

procedure TAtlasOptionSearchDialog.MoveSelection(ADelta: Integer);
var
  mRow: Integer;
begin
  mRow := cNoSelection;
  if FList.Selected <> nil then
  begin
    mRow := FList.Selected.Index;
  end;
  SelectRow(Max(0, Min(FList.Items.Count - 1, mRow + ADelta)));
end;

procedure TAtlasOptionSearchDialog.CopySelected;
var
  mHit: TAtlasOptionSearchHit;
begin
  if SelectedHit(mHit) and Assigned(FOnCopy) then
  begin
    FOnCopy(mHit, FResult.Columns);
  end;
end;

procedure TAtlasOptionSearchDialog.DialogKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  case AKey of
    VK_DOWN:
      MoveSelection(1);
    VK_UP:
      MoveSelection(-1);
    Ord('C'):
      begin
        // Mit markiertem Text im Suchfeld kopiert das Feld selbst.
        if (ssCtrl in AShift) and not (FSearch.Focused and (FSearch.SelLength > 0)) then
        begin
          CopySelected;
          AKey := 0;
        end;
        Exit;
      end;
  else
    Exit;
  end;
  AKey := 0;
end;

procedure TAtlasOptionSearchDialog.ListCustomDrawSubItem(Sender: TCustomListView; AItem: TListItem;
  ASubItem: Integer; AState: TCustomDrawState; var ADefaultDraw: Boolean);
begin
  ADefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, AItem.Selected, False);
  if (ASubItem = cValueSubItem) and (FList.RowOf(AItem) <= High(FResult.Hits)) and
    FResult.Hits[FList.RowOf(AItem)].Differs and not AItem.Selected then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
end;

end.
