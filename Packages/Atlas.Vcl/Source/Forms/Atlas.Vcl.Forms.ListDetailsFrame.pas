/// <summary>Gemeinsamer Aufbau der Werkzeugfenster mit einer Liste und den Einzelheiten der gewählten Zeile.</summary>
/// <remarks>
/// Gemeinsamer Aufbau der Werkzeugfenster mit einer Liste (#2583, #3954), von oben nach unten: Überschrift, Befehle,
/// eigene Zeilen des Fensters (BuildHeader), Suche, eigene Hinweise (BuildNotes), Liste, Einzelheiten der gewählten
/// Zeile, Statuszeile und Tastenzeile. Der Nachfahre liefert nur Spalten, Zeilen und Texte:
/// - Fill holt die Zeilen zur Suche neu (RowsFor) und behält die Auswahl über ihren Schlüssel; ohne Fenster füllt erst
///   CreateWnd.
/// - ShowRows zeigt die Liste, ShowMessage an ihrer Stelle einen Grund (leer, lädt, gescheitert).
/// - Enter und Doppelklick rufen RunRow; die Tasten der Befehle gelten in der Liste, solange der Knopf gilt.
/// - Wird es eng, geben die Einzelheiten vor der Liste nach (DetailsHeight).
/// Die leere .dfm dieser Unit gilt auch für die Nachfahren (Frames brauchen eine Ressource). Nur im Hauptthread.
/// </remarks>
unit Atlas.Vcl.Forms.ListDetailsFrame;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.WrapLabel;

type
  /// <summary>Spalte der Liste: Überschrift und Breite in 96 dpi; die letzte Spalte füllt den Rest.</summary>
  TAtlasListDetailsColumn = record
    Caption: string;
    Width: Integer;
    /// <summary>Spalte ACaption, AWidth breit.</summary>
    class function Make(const ACaption: string; AWidth: Integer): TAtlasListDetailsColumn; static;
  end;

  /// <summary>Zeile der Liste: Schlüssel (gleich, solange es dieselbe Zeile ist) und ihre Zellen.</summary>
  TAtlasListDetailsRow = record
    Key: string;
    Cells: TArray<string>;
    /// <summary>Zeile AKey mit ACells, eine Zelle je Spalte.</summary>
    class function Make(const AKey: string; const ACells: TArray<string>): TAtlasListDetailsRow; static;
  end;

  /// <summary>Basis der Werkzeugfenster mit Liste und Einzelheiten.</summary>
  TAtlasListDetailsFrame = class(TFrame)
  public const
    /// <summary>Höhe der Einzelheiten in 96 dpi: gewünscht und mindestens; dazu die Mindesthöhe der Liste.</summary>
    cDetailsHeight = 120;
    cMinDetailsHeight = 60;
    cMinListHeight = 100;
  private type
    TParts = record
      Heading: TAtlasStatusLabel;
      Commands: TFlowPanel;
      Search: TAtlasFilterBar;
      List: TAtlasListView;
      Empty: TAtlasEmptyNote;
      Details: TMemo;
      Status: TAtlasStatusLabel;
      Keys: TAtlasWrapLabel;
    end;
    /// <summary>Knopf mit seiner Taste in der Liste (0 = ohne).</summary>
    TCommand = record
      Button: TButton;
      Key: TShortCut;
    end;
  private
    FParts: TParts;
    FCommands: TArray<TCommand>;
    /// <summary>Zeigt das Fenster Zeilen (ShowRows) und keinen Grund (ShowMessage)?</summary>
    FShowsRows: Boolean;
    /// <summary>Hatte die Liste den Fokus, als ein Grund sie ersetzte?</summary>
    FListHadFocus: Boolean;
    /// <summary>Schlüssel der gezeigten Zeilen, um die Auswahl wiederzufinden.</summary>
    FKeys: TArray<string>;
    /// <summary>Überschrift, Befehle, Suche und was der Nachfahre dazwischen legt.</summary>
    procedure BuildTop;
    /// <summary>Liste und der Text, der sie ersetzt, wenn sie leer ist.</summary>
    procedure BuildList;
    /// <summary>Von unten nach oben: Tastenzeile, Statuszeile, Einzelheiten.</summary>
    procedure BuildBottom;
    /// <summary>Hat die Liste ein Fenster (bei Bedarf angelegt)? Legt dann auch die Spalten an.</summary>
    function ListReady: Boolean;
    /// <summary>Gibt der Liste den Fokus zurück, den ihr ein Grund genommen hat; nicht, wenn inzwischen ein anderes
    /// Steuerelement ihn hat.</summary>
    procedure RestoreFocus;
    /// <summary>Suche geändert: Zeilen neu holen.</summary>
    procedure SearchChanged(Sender: TObject);
    /// <summary>Andere Zeile gewählt: Einzelheiten neu.</summary>
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Enter führt die Zeile aus, die Tasten der Befehle ihren Knopf.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Doppelklick führt die gewählte Zeile aus.</summary>
    procedure ListDoubleClick(Sender: TObject);
  protected
    /// <inheritdoc/>
    procedure CreateWnd; override;
    /// <inheritdoc/>
    procedure Resize; override;
    /// <summary>Knöpfe und eigene Zeilen zwischen Überschrift und Suche (AddCommand, AddRow).</summary>
    procedure BuildHeader; virtual;
    /// <summary>Eigene Hinweise zwischen Suche und Liste (AddNote).</summary>
    procedure BuildNotes; virtual;
    /// <summary>Knopf in der Befehlszeile, so breit wie sein Text; AKey löst ihn in der Liste aus (0 = ohne).
    /// </summary>
    function AddCommand(const ACaption: string; AKey: TShortCut; const AOnClick: TNotifyEvent): TButton;
    /// <summary>Weitere Fließzeile, die umbricht und ihre Höhe der Zeilenzahl anpasst.</summary>
    function AddRow: TFlowPanel;
    /// <summary>Mehrzeiliger grauer Hinweis unter der letzten Zeile.</summary>
    function AddNote(const AText: string): TAtlasWrapLabel;
    /// <summary>Spalten der Liste.</summary>
    function Columns: TArray<TAtlasListDetailsColumn>; virtual; abstract;
    /// <summary>Alle Zeilen zur Suche ASearch ('' = ohne Suche).</summary>
    function RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>; virtual; abstract;
    /// <summary>Text der Einzelheiten zur Zeile AIndex aus dem letzten RowsFor.</summary>
    function DetailsText(AIndex: Integer): string; virtual; abstract;
    /// <summary>Text anstelle der Liste, wenn RowsFor nichts liefert.</summary>
    function EmptyText: string; virtual; abstract;
    /// <summary>Enter oder Doppelklick auf der Zeile AIndex.</summary>
    procedure RunRow(AIndex: Integer); virtual; abstract;
    /// <summary>Einzelheiten nach Zustand und Auswahl; Nachfahren ergänzen Statuszeile, Knöpfe und Hinweise.
    /// </summary>
    procedure UpdateDisplay; virtual;
    /// <summary>Zeilen neu holen und zeigen; ohne Fenster erst beim Anlegen.</summary>
    procedure Fill;
    /// <summary>Die Liste zeigen.</summary>
    procedure ShowRows;
    /// <summary>AText anstelle der Liste zeigen, bis zum nächsten ShowRows.</summary>
    procedure ShowMessage(const AText: string);
  public
    /// <inheritdoc/>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Höhe der Einzelheiten in 96 dpi, wenn Liste und Einzelheiten zusammen AAvailable haben.</summary>
    class function DetailsHeight(AAvailable: Integer): Integer; static;
    /// <summary>Gewählte Zeile; -1 ohne.</summary>
    function SelectedIndex: Integer;
    /// <summary>Überschrift.</summary>
    property Heading: TAtlasStatusLabel read FParts.Heading;
    /// <summary>Suchfeld.</summary>
    property Search: TAtlasFilterBar read FParts.Search;
    /// <summary>Liste.</summary>
    property List: TAtlasListView read FParts.List;
    /// <summary>Text anstelle der leeren Liste.</summary>
    property Empty: TAtlasEmptyNote read FParts.Empty;
    /// <summary>Einzelheiten der gewählten Zeile.</summary>
    property Details: TMemo read FParts.Details;
    /// <summary>Statuszeile.</summary>
    property Status: TAtlasStatusLabel read FParts.Status;
    /// <summary>Tastenzeile.</summary>
    property Keys: TAtlasWrapLabel read FParts.Keys;
  end;

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Menus,
  Atlas.Plugin.Style.Scaling,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

type
  /// <summary>Zugriff auf das geschützte AutoSize von TControl (Knöpfe zeigen es nicht).</summary>
  TAutoSizeAccess = class(TControl);

const
  cBaseDpi = 96;
  // Reihenfolge der alTop- und alBottom-Elemente (Top ordnet; bei alBottom ist größer weiter unten).
  cRowStep = 100;
  cDetailsTop = 10000;
  cStatusTop = 20000;
  cKeysTop = 30000;
  /// <summary>Mindestbreite der letzten Spalte, die den Rest füllt.</summary>
  cLastMinWidth = 100;

/// <summary>AValue in 96 dpi als Gerätepixel von AFrame.</summary>
function Scaled(AFrame: TAtlasListDetailsFrame; AValue: Integer): Integer;
begin
  Result := TAtlasScaling.ToDevice(AValue, AFrame.CurrentPPI);
end;

/// <summary>Mehrzeiliger grauer Text in AFrame an der Kante AAlign; ATop ordnet.</summary>
function NewWrapText(AFrame: TAtlasListDetailsFrame; AAlign: TAlign; ATop: Integer): TAtlasWrapLabel;
begin
  Result := TAtlasWrapLabel.Create(AFrame);
  Result.AutoSize := True;
  Result.AlignWithMargins := True;
  Result.Top := ATop;
  Result.Align := AAlign;
  Result.Parent := AFrame;
  TAtlasUiTheme.UseFontColor(Result, clGrayText);
end;

/// <summary>Einzeilige Textzeile in AFrame an der Kante AAlign; der Tooltipp zeigt den ganzen Text.</summary>
function NewStatusLine(AFrame: TAtlasListDetailsFrame; AAlign: TAlign; ATop: Integer): TAtlasStatusLabel;
begin
  Result := TAtlasStatusLabel.Create(AFrame);
  Result.ShowFull := True;
  Result.Top := ATop;
  Result.Align := AAlign;
  Result.Parent := AFrame;
end;

/// <summary>Lage der nächsten Zeile von AFrame: alTop ordnet nach Top, jedes neue Element kommt darunter.</summary>
function NextTop(AFrame: TWinControl): Integer;
begin
  Result := (AFrame.ControlCount + 1) * cRowStep;
end;

{ TAtlasListDetailsColumn }

class function TAtlasListDetailsColumn.Make(const ACaption: string; AWidth: Integer): TAtlasListDetailsColumn;
begin
  Result.Caption := ACaption;
  Result.Width := AWidth;
end;

{ TAtlasListDetailsRow }

class function TAtlasListDetailsRow.Make(const AKey: string; const ACells: TArray<string>): TAtlasListDetailsRow;
begin
  Result.Key := AKey;
  Result.Cells := ACells;
end;

{ TAtlasListDetailsFrame }

constructor TAtlasListDetailsFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  // Reihenfolge der Anlage = Tabulatorreihenfolge.
  BuildTop;
  BuildList;
  BuildBottom;
end;

procedure TAtlasListDetailsFrame.BuildTop;
begin
  FParts.Heading := NewStatusLine(Self, alTop, 0);
  FParts.Commands := AddRow;
  BuildHeader;
  FParts.Search := TAtlasFilterBar.Create(Self);
  FParts.Search.Top := NextTop(Self);
  FParts.Search.Align := alTop;
  FParts.Search.Parent := Self;
  FParts.Search.OnFilter := SearchChanged;
  FParts.Search.FitToEdit;
  BuildNotes;
end;

procedure TAtlasListDetailsFrame.BuildList;
begin
  FParts.List := TAtlasListView.Create(Self);
  FParts.List.ReadOnly := True;
  FParts.List.RowSelect := True;
  FParts.List.HideSelection := False;
  FParts.List.Align := alClient;
  FParts.List.Parent := Self;
  FParts.List.OnSelectItem := ListSelectItem;
  FParts.List.OnKeyDown := ListKeyDown;
  FParts.List.OnDblClick := ListDoubleClick;
  FParts.Empty := TAtlasEmptyNote.Create(Self);
  FParts.Empty.Parent := Self;
  FParts.Empty.List := FParts.List;
  FParts.Search.ListTarget := FParts.List;
end;

procedure TAtlasListDetailsFrame.BuildBottom;
begin
  FParts.Keys := NewWrapText(Self, alBottom, cKeysTop);
  FParts.Status := NewStatusLine(Self, alBottom, cStatusTop);
  FParts.Details := TMemo.Create(Self);
  FParts.Details.ReadOnly := True;
  FParts.Details.WordWrap := False;
  FParts.Details.ScrollBars := ssBoth;
  FParts.Details.Height := Scaled(Self, cDetailsHeight);
  FParts.Details.Top := cDetailsTop;
  FParts.Details.Align := alBottom;
  FParts.Details.Parent := Self;
end;

procedure TAtlasListDetailsFrame.BuildHeader;
begin
  // Ohne eigene Zeilen.
end;

procedure TAtlasListDetailsFrame.BuildNotes;
begin
  // Ohne eigene Hinweise.
end;

function TAtlasListDetailsFrame.AddRow: TFlowPanel;
begin
  Result := TFlowPanel.Create(Self);
  // Top vor Align und Parent: alTop ordnet nach Top.
  Result.Top := NextTop(Self);
  Result.Align := alTop;
  Result.Parent := Self;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.ParentBackground := True;
  Result.AutoWrap := True;
  TAutoSizeAccess(Result).AutoSize := True;
end;

function TAtlasListDetailsFrame.AddNote(const AText: string): TAtlasWrapLabel;
begin
  Result := NewWrapText(Self, alTop, NextTop(Self));
  Result.Caption := AText;
end;

function TAtlasListDetailsFrame.AddCommand(const ACaption: string; AKey: TShortCut;
  const AOnClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  TAutoSizeAccess(Result).AutoSize := True;
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
  Result.Parent := FParts.Commands;
  SetLength(FCommands, Length(FCommands) + 1);
  FCommands[High(FCommands)].Button := Result;
  FCommands[High(FCommands)].Key := AKey;
end;

{ Zeilen }

function TAtlasListDetailsFrame.ListReady: Boolean;
var
  mColumns: TArray<TAtlasListDetailsColumn>;
  mColumn: TAtlasListDetailsColumn;
begin
  if not FParts.List.HandleAllocated and HandleAllocated then
  begin
    FParts.List.HandleNeeded;
  end;
  Result := FParts.List.HandleAllocated;
  if not Result or (FParts.List.Columns.Count > 0) then
  begin
    Exit;
  end;
  mColumns := Columns;
  FParts.List.Columns.BeginUpdate;
  try
    for mColumn in mColumns do
    begin
      FParts.List.AddColumn(mColumn.Caption, mColumn.Width);
    end;
  finally
    FParts.List.Columns.EndUpdate;
  end;
  FParts.List.FillColumn(High(mColumns), cLastMinWidth);
end;

function TAtlasListDetailsFrame.SelectedIndex: Integer;
begin
  Result := -1;
  // ItemIndex fragt das Fenster.
  if FShowsRows and FParts.List.HandleAllocated and InRange(FParts.List.ItemIndex, 0, High(FKeys)) then
  begin
    Result := FParts.List.ItemIndex;
  end;
end;

procedure TAtlasListDetailsFrame.Fill;
var
  mKeep: string;
  mKeys: TArray<string>;
  mRows: TArray<TAtlasListDetailsRow>;
  mItem: TListItem;
  mIndex: Integer;
begin
  if not FShowsRows or not ListReady then
  begin
    Exit;
  end;
  mKeep := '';
  if SelectedIndex >= 0 then
  begin
    mKeep := FKeys[SelectedIndex];
  end;
  // Während des Umbaus gibt es keine gewählte Zeile: Clear meldet das Abwählen.
  FKeys := nil;
  mRows := RowsFor(FParts.Search.FilterText);
  SetLength(mKeys, Length(mRows));
  FParts.List.Items.BeginUpdate;
  try
    FParts.List.Items.Clear;
    for mIndex := 0 to High(mRows) do
    begin
      mItem := FParts.List.Items.Add;
      mItem.Caption := mRows[mIndex].Cells[0];
      mItem.SubItems.AddStrings(Copy(mRows[mIndex].Cells, 1, High(mRows[mIndex].Cells)));
      mKeys[mIndex] := mRows[mIndex].Key;
    end;
  finally
    FParts.List.Items.EndUpdate;
  end;
  FKeys := mKeys;
  FParts.List.SelectRow(IndexText(mKeep, mKeys));
  FParts.Empty.Caption := EmptyText;
  FListHadFocus := FListHadFocus or FParts.List.Focused;
  FParts.Empty.ShowIf(mRows = nil);
  UpdateDisplay;
  RestoreFocus;
end;

procedure TAtlasListDetailsFrame.RestoreFocus;
var
  mActive: TWinControl;
begin
  if FListHadFocus and FParts.List.Visible then
  begin
    FListHadFocus := False;
    mActive := Screen.ActiveControl;
    if ((mActive = nil) or mActive.ContainsControl(FParts.List)) and TAtlasControls.CanFocusNow(FParts.List) then
    begin
      FParts.List.SetFocus;
    end;
  end;
end;

procedure TAtlasListDetailsFrame.ShowRows;
begin
  FShowsRows := True;
  Fill;
end;

procedure TAtlasListDetailsFrame.ShowMessage(const AText: string);
begin
  FShowsRows := False;
  FListHadFocus := FListHadFocus or FParts.List.Focused;
  FParts.Empty.Caption := AText;
  FParts.Empty.ShowIf(True);
  UpdateDisplay;
end;

procedure TAtlasListDetailsFrame.UpdateDisplay;
begin
  if SelectedIndex >= 0 then
  begin
    FParts.Details.Text := DetailsText(SelectedIndex);
  end
  else
  begin
    FParts.Details.Text := '';
  end;
end;

{ Fenster }

procedure TAtlasListDetailsFrame.CreateWnd;
begin
  inherited CreateWnd;
  Fill;
end;

class function TAtlasListDetailsFrame.DetailsHeight(AAvailable: Integer): Integer;
begin
  Result := EnsureRange(AAvailable - cMinListHeight, cMinDetailsHeight, cDetailsHeight);
end;

procedure TAtlasListDetailsFrame.Resize;
var
  mFree: Integer;
  mIndex: Integer;
begin
  inherited Resize;
  if (FParts.Details = nil) or not HandleAllocated then
  begin
    Exit;
  end;
  // Was die übrigen Zeilen lassen, teilen sich Liste und Einzelheiten.
  mFree := ClientHeight;
  for mIndex := 0 to ControlCount - 1 do
  begin
    if Controls[mIndex].Visible and (Controls[mIndex].Align in [alTop, alBottom]) and
      (Controls[mIndex] <> FParts.Details) then
    begin
      Dec(mFree, Controls[mIndex].Height);
    end;
  end;
  FParts.Details.Height := Scaled(Self, DetailsHeight(MulDiv(mFree, cBaseDpi, Max(CurrentPPI, 1))));
end;

{ Ereignisse }

procedure TAtlasListDetailsFrame.SearchChanged(Sender: TObject);
begin
  Fill;
end;

procedure TAtlasListDetailsFrame.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateDisplay;
end;

procedure TAtlasListDetailsFrame.ListDoubleClick(Sender: TObject);
begin
  if SelectedIndex >= 0 then
  begin
    RunRow(SelectedIndex);
  end;
end;

procedure TAtlasListDetailsFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mCommand: TCommand;
  mKey: TShortCut;
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    ListDoubleClick(Sender);
    Exit;
  end;
  mKey := Vcl.Menus.ShortCut(Key, Shift);
  for mCommand in FCommands do
  begin
    if (mCommand.Key <> 0) and (mCommand.Key = mKey) then
    begin
      Key := 0;
      // Auch per Taste nur, solange der Knopf gilt.
      if mCommand.Button.Enabled then
      begin
        mCommand.Button.Click;
      end;
    end;
  end;
end;

end.
