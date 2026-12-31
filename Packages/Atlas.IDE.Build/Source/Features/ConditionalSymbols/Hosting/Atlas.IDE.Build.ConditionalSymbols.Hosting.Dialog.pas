/// <summary>Modaler Dialog „Bedingte Symbole“ (VCL, im Code gebaut): Zusammenfassung, ein Symbol je Zeile, Sprünge und
/// Aktualisieren.</summary>
/// <remarks>
/// Modaler Dialog „Bedingte Symbole“ (#572), reine VCL, im Code gebaut:
/// - Oben die Zusammenfassung (Zahl der Auffälligkeiten, Hinweis „unsicher“), darunter je Symbol eine Zeile: Symbol,
///   Befund (in Ordnung, unbekannt, nie abgefragt), Zahl der Abfragen und woher das Symbol kommt (Compiler,
///   Projektoptionen, {$DEFINE}, conditionals.external). Vorgabe: nur Symbole mit Befund; „Auch Symbole ohne Befund“
///   zeigt alle.
/// - Aktionen für die gewählte Zeile: zur ersten Abfrage springen (auch per Doppelklick), zur Definition springen,
///   Aktualisieren.
/// Den Bericht holt der Server (atlas.server.conditionalSymbols); der Dialog liest nichts selbst, er ruft die Haken
/// des Dienstes.</remarks>
unit Atlas.IDE.Build.ConditionalSymbols.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.ConditionalSymbols.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Bericht neu holen; die Antwort setzt SetReport.</summary>
  TAtlasConditionalReload = reference to procedure;

  /// <summary>Was der Dialog tun lässt; setzt der Dienst.</summary>
  TAtlasConditionalDialogHooks = record
    Open: TAtlasConditionalOpen;
    Reload: TAtlasConditionalReload;
  end;

  TAtlasConditionalDialog = class(TAtlasDialog)
  private
    FReport: TAtlasConditionalReport;
    FRows: TArray<Integer>;
    FHooks: TAtlasConditionalDialogHooks;
    FSummary: TAtlasNoteLabel;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FAll: TCheckBox;
    FQuery: TButton;
    FDefinition: TButton;
    FRefresh: TButton;
    /// <summary>Baut Zusammenfassung, Liste, Schalter und Schaltflächen.</summary>
    procedure BuildControls;
    /// <summary>Legt die Spalten der Liste an.</summary>
    procedure FillColumns;
    /// <summary>Füllt die Liste mit den Zeilen des Berichts.</summary>
    procedure FillRows;
    /// <summary>Zeigt die Zusammenfassung: keine Auffälligkeiten oder ihre Zahl, mit Hinweis, wenn der Bericht unsicher
    /// ist.</summary>
    procedure ShowSummary;
    /// <summary>Schaltet die Sprung-Schaltflächen nach der gewählten Zeile frei.</summary>
    procedure UpdateButtons;
    /// <summary>Symbol der gewählten Zeile in ASymbol; False ohne Auswahl.</summary>
    function SelectedSymbol(out ASymbol: TAtlasConditionalSymbol): Boolean;
    /// <summary>Springt zur ersten Stelle aus APlaces.</summary>
    procedure Jump(const APlaces: TArray<TAtlasConditionalPlace>);
    /// <summary>Auswahl geändert: Schaltflächen neu freischalten.</summary>
    procedure SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Springt zur ersten Abfrage des gewählten Symbols.</summary>
    procedure JumpClick(Sender: TObject);
    /// <summary>Springt zur Definition des gewählten Symbols.</summary>
    procedure DefinitionClick(Sender: TObject);
    /// <summary>Holt den Bericht neu und zeigt bis dahin „wird gelesen“.</summary>
    procedure RefreshClick(Sender: TObject);
    /// <summary>Schalter „Auch Symbole ohne Befund“ geändert: zeigt den Bericht neu.</summary>
    procedure AllClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog für das Projekt AProject mit dem Bericht AReport.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProject: string; const AReport: TAtlasConditionalReport;
      const AHooks: TAtlasConditionalDialogHooks);
    /// <summary>Zeigt einen neuen Bericht (nach „Aktualisieren“); die Auswahl geht verloren.</summary>
    procedure SetReport(const AReport: TAtlasConditionalReport);
    /// <summary>Zeigt den Fehler AText (misslungenes „Aktualisieren“) statt „wird gelesen“; die Zeilen bleiben
    /// stehen.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Zeile AIndex wählen.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Zur ersten Abfrage der gewählten Zeile springen, sonst zur ersten Definition (Doppelklick).</summary>
    procedure JumpToSelected;
    /// <summary>Zur ersten Definition der gewählten Zeile springen.</summary>
    procedure JumpToDefinition;
    /// <summary>Befund der Zeile als Text.</summary>
    function StatusText(AIndex: Integer): string;
    /// <summary>Woher das Symbol der Zeile kommt, als Text.</summary>
    function SetByText(AIndex: Integer): string;
    /// <summary>Der gezeigte Bericht.</summary>
    property Report: TAtlasConditionalReport read FReport;
    /// <summary>Indizes der gezeigten Symbole in Report.Symbols.</summary>
    property Rows: TArray<Integer> read FRows;
  end;

implementation

uses
  Vcl.ExtCtrls,
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 900;
  cListHeight = 360;
  cNoteHeight = 20;
  cCheckHeight = 24;
  cSymbolColumnWidth = 260;
  cStatusColumnWidth = 110;
  cQueriesColumnWidth = 80;
  cSetByColumnWidth = 400;
  cSetBySeparator = '; ';
  cStatusTexts: array[TAtlasConditionalStatus] of TAtlasConditionalTextId = (TAtlasConditionalTextId.StatusOk,
    TAtlasConditionalTextId.StatusUnknown, TAtlasConditionalTextId.StatusUnused);

{ TAtlasConditionalDialog }

constructor TAtlasConditionalDialog.CreateDialog(AOwner: TComponent; const AProject: string;
  const AReport: TAtlasConditionalReport; const AHooks: TAtlasConditionalDialogHooks);
begin
  FReport := AReport;
  FHooks := AHooks;
  FRows := FReport.Shown(False);
  inherited CreateDialog(AOwner, TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.Title,
    [ExtractFileName(AProject)]), cDialogWidth);
  BuildControls;
  FillColumns;
  FillRows;
  ShowSummary;
  UpdateButtons;
  ActiveControl := FList;
end;

procedure TAtlasConditionalDialog.BuildControls;
var
  mList, mCheck: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FSummary := AddNote(cNoteHeight);
  FSummary.ShowAccelChar := False;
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
  FList.OnDblClick := JumpClick;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mCheck := AddRow(cCheckHeight);
  FAll := TCheckBox.Create(Self);
  FAll.Align := alClient;
  FAll.Caption := TAtlasConditionalStrings.Text(TAtlasConditionalTextId.ShowAll);
  FAll.Parent := mCheck;
  FAll.OnClick := AllClick;
  mButtons := AddButtonRow;
  FQuery := mButtons.AddButton(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.JumpQuery));
  FDefinition := mButtons.AddButton(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.JumpDefinition));
  FRefresh := mButtons.AddButton(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.Refresh));
  mButtons.AddButton(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.Close), TAtlasButtonKind.Cancel);
  FQuery.OnClick := JumpClick;
  FDefinition.OnClick := DefinitionClick;
  FRefresh.OnClick := RefreshClick;
  FitHeight;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(mList);
end;

procedure TAtlasConditionalDialog.FillColumns;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.ColumnSymbol), cSymbolColumnWidth);
    FList.AddColumn(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.ColumnStatus), cStatusColumnWidth);
    FList.AddColumn(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.ColumnQueries), cQueriesColumnWidth);
    FList.AddColumn(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.ColumnSetBy), cSetByColumnWidth);
  finally
    FList.Columns.EndUpdate;
  end;
end;

function TAtlasConditionalDialog.StatusText(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex <= High(FRows)) then
  begin
    Result := TAtlasConditionalStrings.Text(cStatusTexts[FReport.Symbols[FRows[AIndex]].Status]);
  end;
end;

function TAtlasConditionalDialog.SetByText(AIndex: Integer): string;
var
  mSymbol: TAtlasConditionalSymbol;
  mParts: TArray<string>;
begin
  Result := '';
  if (AIndex < 0) or (AIndex > High(FRows)) then
  begin
    Exit;
  end;
  mSymbol := FReport.Symbols[FRows[AIndex]];
  mParts := nil;
  if mSymbol.Compiler then
  begin
    mParts := mParts + [TAtlasConditionalStrings.Text(TAtlasConditionalTextId.SetByCompiler)];
  end;
  if Length(mSymbol.ProjectColumns) > 0 then
  begin
    if FReport.InAllColumns(mSymbol) then
    begin
      mParts := mParts + [TAtlasConditionalStrings.Text(TAtlasConditionalTextId.SetByOptionsAll)];
    end
    else
    begin
      mParts := mParts + [TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.SetByOptionsSome,
        [Length(mSymbol.ProjectColumns), Length(FReport.Columns)])];
    end;
  end;
  if mSymbol.Definitions > 0 then
  begin
    mParts := mParts + [TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.SetByDefine, [mSymbol.Definitions])];
  end;
  if mSymbol.External then
  begin
    mParts := mParts + [TAtlasConditionalStrings.Text(TAtlasConditionalTextId.SetByExternal)];
  end;
  Result := string.Join(cSetBySeparator, mParts);
  if Result = '' then
  begin
    Result := TAtlasConditionalStrings.Text(TAtlasConditionalTextId.SetByNothing);
  end;
end;

procedure TAtlasConditionalDialog.FillRows;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FRows) do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := FReport.Symbols[FRows[mIndex]].Name;
      mItem.SubItems.Add(StatusText(mIndex));
      mItem.SubItems.Add(IntToStr(FReport.Symbols[FRows[mIndex]].Queries));
      mItem.SubItems.Add(SetByText(mIndex));
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
end;

procedure TAtlasConditionalDialog.ShowSummary;
begin
  if FReport.IssueCount = 0 then
  begin
    FSummary.ShowNote(TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.SummaryNone, [FReport.Files]),
      TAtlasSignalKind.Ok);
  end
  else
  begin
    FSummary.ShowNote(TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.Summary,
      [FReport.IssueCount, FReport.Files]), TAtlasSignalKind.Warn);
  end;
  if FReport.Uncertain then
  begin
    FNote.ShowNote(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.Uncertain), TAtlasSignalKind.Warn);
  end;
end;

function TAtlasConditionalDialog.SelectedSymbol(out ASymbol: TAtlasConditionalSymbol): Boolean;
begin
  ASymbol := Default(TAtlasConditionalSymbol);
  Result := (FList.Selected <> nil) and (FList.SelectedRow >= 0) and (FList.SelectedRow <= High(FRows));
  if Result then
  begin
    ASymbol := FReport.Symbols[FRows[FList.SelectedRow]];
  end;
end;

procedure TAtlasConditionalDialog.UpdateButtons;
var
  mSymbol: TAtlasConditionalSymbol;
  mPlace: TAtlasConditionalPlace;
begin
  FQuery.Enabled := Assigned(FHooks.Open) and SelectedSymbol(mSymbol) and
    mSymbol.JumpTarget(mPlace);
  FDefinition.Enabled := Assigned(FHooks.Open) and SelectedSymbol(mSymbol) and (Length(mSymbol.DefinitionPlaces) > 0);
  FRefresh.Enabled := Assigned(FHooks.Reload);
end;

procedure TAtlasConditionalDialog.SetReport(const AReport: TAtlasConditionalReport);
begin
  FReport := AReport;
  FRows := FReport.Shown(FAll.Checked);
  FillRows;
  FNote.ShowNote('', TAtlasSignalKind.Info);
  ShowSummary;
  UpdateButtons;
end;

procedure TAtlasConditionalDialog.ShowError(const AText: string);
begin
  FNote.ShowNote(AText, TAtlasSignalKind.Error);
end;

procedure TAtlasConditionalDialog.SelectRow(AIndex: Integer);
begin
  FList.SelectRow(AIndex);
  UpdateButtons;
end;

procedure TAtlasConditionalDialog.SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateButtons;
end;

procedure TAtlasConditionalDialog.Jump(const APlaces: TArray<TAtlasConditionalPlace>);
begin
  if (Length(APlaces) > 0) and Assigned(FHooks.Open) then
  begin
    FHooks.Open(APlaces[0]);
  end
  else
  begin
    FNote.ShowNote(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.NoPlace), TAtlasSignalKind.Warn);
  end;
end;

procedure TAtlasConditionalDialog.JumpToSelected;
var
  mSymbol: TAtlasConditionalSymbol;
  mPlace: TAtlasConditionalPlace;
begin
  if not SelectedSymbol(mSymbol) then
  begin
    Exit;
  end;
  if mSymbol.JumpTarget(mPlace) then
  begin
    Jump([mPlace]);
  end
  else
  begin
    Jump(nil);
  end;
end;

procedure TAtlasConditionalDialog.JumpToDefinition;
var
  mSymbol: TAtlasConditionalSymbol;
begin
  if SelectedSymbol(mSymbol) then
  begin
    Jump(mSymbol.DefinitionPlaces);
  end;
end;

procedure TAtlasConditionalDialog.JumpClick(Sender: TObject);
begin
  JumpToSelected;
end;

procedure TAtlasConditionalDialog.DefinitionClick(Sender: TObject);
begin
  JumpToDefinition;
end;

procedure TAtlasConditionalDialog.RefreshClick(Sender: TObject);
begin
  if Assigned(FHooks.Reload) then
  begin
    FNote.ShowNote(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.Reading), TAtlasSignalKind.Info);
    FHooks.Reload();
  end;
end;

procedure TAtlasConditionalDialog.AllClick(Sender: TObject);
begin
  // Der Bericht enthält schon alle Symbole; nur die Auswahl der Zeilen ändert sich.
  SetReport(FReport);
end;

end.
