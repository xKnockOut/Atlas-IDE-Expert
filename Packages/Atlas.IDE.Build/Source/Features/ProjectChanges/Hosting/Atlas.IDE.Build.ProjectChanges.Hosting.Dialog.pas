/// <summary>Modaler Dialog „Projektänderungen“ (VCL, im Code gebaut): eine Zeile je Änderung mit Zustand und
/// „Rückgängig“.</summary>
/// <remarks>
/// Modaler Dialog „Projektänderungen“ (#561), reine VCL, im Code gebaut:
/// - Oben, womit verglichen wird (letzter Commit oder Stand beim Öffnen), darunter je Änderung eine Zeile in Klartext
///   mit Konfiguration und Plattform, daneben der Zustand („zurückgenommen“).
/// - „Rückgängig“ nimmt die gewählte Zeile über OnUndo zurück (Projektoptionen der IDE, nicht der Text der Datei); die
///   übrigen Zeilen bleiben.
/// - Darunter der Zähler „3 Änderungen ohne Wirkung ausgeblendet“ und Meldungen (zurückgenommen, nicht gefunden).
/// Die Zeilen holt der Server (atlas.server.projectChanges); der Dialog ändert nichts selbst.</remarks>
unit Atlas.IDE.Build.ProjectChanges.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.ProjectChanges.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Nimmt die Änderung zurück; der Dialog zeigt den Ausgang.</summary>
  TAtlasProjectChangesUndoRequest = reference to function(const AChange: TAtlasProjectChange):
    TAtlasProjectUndoOutcome;

  TAtlasProjectChangesDialog = class(TAtlasDialog)
  private
    FSet: TAtlasProjectChangeSet;
    FUndone: TArray<Boolean>;
    FOnUndo: TAtlasProjectChangesUndoRequest;
    FSource: TAtlasNoteLabel;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FUndo: TButton;
    /// <summary>Legt die Spalten an und füllt die Zeilen.</summary>
    procedure FillRows;
    /// <summary>Zeigt den Hinweis: ungespeicherte Änderungen, ausgeblendete Änderungen oder keine.</summary>
    procedure ShowSummary(AUnsaved: Boolean);
    /// <summary>Schaltet „Rückgängig“ nach der gewählten Zeile frei.</summary>
    procedure UpdateButton;
    /// <summary>Auswahl geändert: „Rückgängig“ neu freischalten.</summary>
    procedure SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Nimmt die gewählte Änderung zurück.</summary>
    procedure UndoClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog für das Projekt AProjectName mit dem Vergleichsstand ASource und den Änderungen
    /// ASet.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProjectName: string; ASource: TAtlasProjectBaselineSource;
      const ASet: TAtlasProjectChangeSet; AUnsaved: Boolean);
    /// <summary>Die gewählte Zeile zurücknehmen wie durch „Rückgängig“.</summary>
    procedure UndoSelected;
    /// <summary>Zeile AIndex wählen.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Zustand der Zeile: '' offen, „zurückgenommen“ oder „nicht zurücknehmbar“.</summary>
    function StateOf(AIndex: Integer): string;
    /// <summary>Kann „Rückgängig“ jetzt wirken (Zeile gewählt, zurücknehmbar, nicht schon zurückgenommen)?</summary>
    function CanUndoSelected: Boolean;
    /// <summary>Die gezeigten Änderungen.</summary>
    property ChangeSet: TAtlasProjectChangeSet read FSet;
    /// <summary>Nimmt eine Änderung über die Projektoptionen der IDE zurück.</summary>
    property OnUndo: TAtlasProjectChangesUndoRequest read FOnUndo write FOnUndo;
  end;

implementation

uses
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.ProjectChanges.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 880;
  cListHeight = 340;
  cNoteHeight = 20;
  cChangeColumnWidth = 700;
  cStateColumnWidth = 140;
  cNoSelection = -1;

{ TAtlasProjectChangesDialog }

constructor TAtlasProjectChangesDialog.CreateDialog(AOwner: TComponent; const AProjectName: string;
  ASource: TAtlasProjectBaselineSource; const ASet: TAtlasProjectChangeSet; AUnsaved: Boolean);
var
  mList: TPanel;
  mButtons: TAtlasButtonRow;
  mSource: TAtlasProjectChangesTextId;
begin
  FSet := ASet;
  SetLength(FUndone, Length(FSet.Changes));
  inherited CreateDialog(AOwner, TAtlasProjectChangesStrings.Fmt(TAtlasProjectChangesTextId.Title, [AProjectName]),
    cDialogWidth);
  mSource := TAtlasProjectChangesTextId.SourceCommit;
  if ASource = TAtlasProjectBaselineSource.Opened then
  begin
    mSource := TAtlasProjectChangesTextId.SourceOpened;
  end;
  FSource := AddNote(cNoteHeight);
  FSource.ShowAccelChar := False;
  FSource.ShowNote(TAtlasProjectChangesStrings.Text(mSource), TAtlasSignalKind.Info);
  mList := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Sortable := True;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := mList;
  FList.OnSelectItem := SelectionChanged;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mButtons := AddButtonRow;
  FUndo := mButtons.AddButton(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.Undo));
  mButtons.AddButton(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.Close), TAtlasButtonKind.Cancel);
  FUndo.OnClick := UndoClick;
  FitHeight;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(mList);
  FillRows;
  ShowSummary(AUnsaved);
  UpdateButton;
  ActiveControl := FList;
end;

procedure TAtlasProjectChangesDialog.FillRows;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.ColumnChange), cChangeColumnWidth);
    FList.AddColumn(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.ColumnState), cStateColumnWidth);
  finally
    FList.Columns.EndUpdate;
  end;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FSet.Changes) do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := FSet.Changes[mIndex].Text;
      mItem.SubItems.Add(StateOf(mIndex));
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
end;

procedure TAtlasProjectChangesDialog.ShowSummary(AUnsaved: Boolean);
begin
  if AUnsaved then
  begin
    FNote.ShowNote(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.Unsaved), TAtlasSignalKind.Warn);
  end
  else if FSet.HiddenText <> '' then
  begin
    FNote.ShowNote(FSet.HiddenText, TAtlasSignalKind.Info);
  end
  else if Length(FSet.Changes) = 0 then
  begin
    FNote.ShowNote(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoChanges), TAtlasSignalKind.Info);
  end
  else
  begin
    FNote.ShowNote(TAtlasProjectChangesStrings.Fmt(TAtlasProjectChangesTextId.Summary, [Length(FSet.Changes)]),
      TAtlasSignalKind.Info);
  end;
end;

function TAtlasProjectChangesDialog.StateOf(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex < 0) or (AIndex > High(FSet.Changes)) then
  begin
    Exit;
  end;
  if FUndone[AIndex] then
  begin
    Result := TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.Undone);
  end
  else if not (FSet.Changes[AIndex].CanUndo and FSet.Changes[AIndex].HasKnownSites) then
  begin
    Result := TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NotUndoable);
  end;
end;

function TAtlasProjectChangesDialog.CanUndoSelected: Boolean;
var
  mIndex: Integer;
begin
  mIndex := cNoSelection;
  if FList.Selected <> nil then
  begin
    mIndex := FList.SelectedRow;
  end;
  Result := (mIndex >= 0) and (mIndex <= High(FSet.Changes)) and not FUndone[mIndex] and
    FSet.Changes[mIndex].CanUndo and FSet.Changes[mIndex].HasKnownSites and Assigned(FOnUndo);
end;

procedure TAtlasProjectChangesDialog.UpdateButton;
begin
  FUndo.Enabled := CanUndoSelected;
end;

procedure TAtlasProjectChangesDialog.SelectRow(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < FList.Items.Count) then
  begin
    FList.SelectDataRow(AIndex);
  end;
  UpdateButton;
end;

procedure TAtlasProjectChangesDialog.SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateButton;
end;

procedure TAtlasProjectChangesDialog.UndoClick(Sender: TObject);
begin
  UndoSelected;
end;

procedure TAtlasProjectChangesDialog.UndoSelected;
var
  mIndex: Integer;
  mOutcome: TAtlasProjectUndoOutcome;
begin
  if not CanUndoSelected then
  begin
    Exit;
  end;
  mIndex := FList.SelectedRow;
  mOutcome := FOnUndo(FSet.Changes[mIndex]);
  case mOutcome of
    TAtlasProjectUndoOutcome.Done:
      begin
        FUndone[mIndex] := True;
        FList.ItemOfRow(mIndex).SubItems[0] := StateOf(mIndex);
        FNote.ShowNote(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.UndoneNote),
          TAtlasSignalKind.Ok);
      end;
    TAtlasProjectUndoOutcome.Partial:
      FNote.ShowNote(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.UndoPartial),
        TAtlasSignalKind.Warn);
  else
    FNote.ShowNote(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.UndoUnavailable),
      TAtlasSignalKind.Error);
  end;
  UpdateButton;
end;

end.
