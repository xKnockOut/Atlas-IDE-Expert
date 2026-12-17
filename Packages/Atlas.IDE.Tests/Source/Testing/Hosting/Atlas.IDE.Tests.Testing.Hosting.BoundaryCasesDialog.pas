/// <summary>Fenster „Grenzfälle von &lt;Routine&gt;“: vorgeschlagene Fälle wählen, benennen und als TestCase
/// übernehmen.</summary>
/// <remarks>
/// Fenster „Grenzfälle von &lt;Routine&gt;“ (#2173), ohne Open Tools API:
///   Nehmen | Name        | AMenge: Integer | AKunde: TKunde | Erwartet: Integer | Grund
///   ✓      | AMenge 99   | 99              | Normal         |                   | AMenge &gt;= 100: knapp darunter
///   ✓      | AMenge 100  | 100             | Normal         | 5                 | AMenge &gt;= 100: genau darauf
///   –      | AKunde nil  | 0               | nil            |                   | passt in kein [TestCase]
///   Hinweis bzw. Grund der Sperre                 [Übernehmen] [Heutiges Ergebnis übernehmen] [Schließen]
/// Name und Erwartet sind bearbeitbar, Leertaste oder Doppelklick in einer Zeile wählt den Fall. Die Spalte
/// Erwartet gibt es nur bei Funktionen. Übernehmen verlangt bei Funktionen für jeden gewählten Fall einen Wert;
/// „Heutiges Ergebnis übernehmen“ lässt offene Werte zu (das Modul trägt das Ergebnis eines Laufs ein) und ist mit
/// einem Grund gesperrt, wenn es kein Testprojekt gibt. Das Fenster schreibt nichts: ModalResult mrOk =
/// Übernehmen, mrYes = Heutiges Ergebnis; die gewählten Fälle stehen in Cases.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.BoundaryCasesDialog;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Grids,
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasTestsBoundaryDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 860;
    cGridHeight = 300;
    cNoteHeight = 40;
    cUseWidth = 56;
    cNameWidth = 130;
    cValueWidth = 100;
    cReasonWidth = 260;
    cUseMark = '✓';
    cNoUseMark = '–';
  private
    FSuggestion: TAtlasBoundarySuggestion;
    FTodayLock: string;
    FGrid: TStringGrid;
    FNote: TAtlasNoteLabel;
    FApply: TButton;
    FToday: TButton;
    FFilling: Boolean;
    /// <summary>Spalte „Erwartet“; -1, wenn die Routine kein Ergebnis hat.</summary>
    function ExpectedColumn: Integer;
    /// <summary>Spalte „Grund“ (die letzte).</summary>
    function ReasonColumn: Integer;
    /// <summary>Ist die Spalte ACol bearbeitbar (Name und Erwartet)?</summary>
    function Editable(ACol: Integer): Boolean;
    /// <summary>Grund des Falls ACase; Fälle, die nicht als TestCase passen, mit Hinweis davor.</summary>
    function ReasonText(const ACase: TAtlasBoundaryCase): string;
    /// <summary>Gitter aus dem Vorschlag füllen: Kopfzeile, je Fall Wahl, Name, Werte, Erwartet und Grund.</summary>
    procedure Fill;
    /// <summary>Spalte „Nehmen“ der Zeile AIndex setzen: Haken, leer oder Strich für unpassende Fälle.</summary>
    procedure FillUse(AIndex: Integer);
    /// <summary>Wahl des Falls AIndex umschalten; unpassende Fälle und ungültige Indizes bleiben unverändert.</summary>
    procedure Toggle(AIndex: Integer);
    /// <summary>Anzahl der gewählten Fälle.</summary>
    function ChosenCount: Integer;
    /// <summary>Fehlt bei einem gewählten Fall der erwartete Wert (nur bei Routinen mit Ergebnis)?</summary>
    function MissingExpected: Boolean;
    /// <summary>Knöpfe und Hinweis nach der Wahl und den fehlenden erwarteten Werten setzen.</summary>
    procedure UpdateState;
    /// <summary>Bearbeiteten Namen oder erwarteten Wert in den Fall übernehmen.</summary>
    procedure GridSetEditText(Sender: TObject; ACol, ARow: Integer; const Value: string);
    /// <summary>Bearbeiten nur in den Spalten Name und Erwartet zulassen.</summary>
    procedure GridSelectCell(Sender: TObject; ACol, ARow: Integer; var CanSelect: Boolean);
    /// <summary>Doppelklick außerhalb der bearbeitbaren Spalten schaltet die Wahl der Zeile um.</summary>
    procedure GridDblClick(Sender: TObject);
    /// <summary>Leertaste außerhalb der bearbeitbaren Spalten schaltet die Wahl der Zeile um.</summary>
    procedure GridKeyPress(Sender: TObject; var Key: Char);
    /// <summary>Klick auf einen Knopf: Zellwert übernehmen, Zustand prüfen und das Fenster mit dem Ergebnis des Knopfs
    /// schließen.</summary>
    procedure ButtonClick(Sender: TObject);
  public
    /// <summary>ATodayLock: Grund, warum „Heutiges Ergebnis übernehmen“ gesperrt ist; '' = frei.</summary>
    constructor CreateDialog(AOwner: TComponent; const ASuggestion: TAtlasBoundarySuggestion;
      const ATodayLock: string);
    /// <summary>Gewählte Fälle mit Name und Erwartet aus dem Fenster.</summary>
    function Cases: TArray<TAtlasBoundaryCase>;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

/// <summary>Wert des Parameters AIndex im Fall ACase; '' ohne.</summary>
function ValueAt(const ACase: TAtlasBoundaryCase; AIndex: Integer): string;
begin
  Result := '';
  if AIndex <= High(ACase.Values) then
  begin
    Result := ACase.Values[AIndex];
  end;
end;

/// <summary>Titel des Fensters: der des Vorschlags (Testvorschlag zu einer Mutante), sonst „Grenzfälle von …“.
/// </summary>
function TitleOf(const ASuggestion: TAtlasBoundarySuggestion): string;
begin
  Result := ASuggestion.Title;
  if Result = '' then
  begin
    Result := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsBoundaryTitle, [ASuggestion.Routine]);
  end;
end;

{ TAtlasTestsBoundaryDialog }

constructor TAtlasTestsBoundaryDialog.CreateDialog(AOwner: TComponent; const ASuggestion: TAtlasBoundarySuggestion;
  const ATodayLock: string);
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TitleOf(ASuggestion), cDialogWidth);
  FSuggestion := ASuggestion;
  FSuggestion.Cases := Copy(ASuggestion.Cases);
  FTodayLock := ATodayLock;
  mRow := AddRow(cGridHeight);
  FGrid := TStringGrid.Create(Self);
  FGrid.Parent := mRow;
  FGrid.Align := alClient;
  FGrid.FixedCols := 0;
  FGrid.Options := FGrid.Options + [goTabs, goColSizing, goThumbTracking] - [goRangeSelect];
  FGrid.OnSetEditText := GridSetEditText;
  FGrid.OnSelectCell := GridSelectCell;
  FGrid.OnDblClick := GridDblClick;
  FGrid.OnKeyPress := GridKeyPress;
  FNote := AddNote(cNoteHeight);
  mButtons := AddButtonRow;
  FApply := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryApply),
    TAtlasButtonKind.Default);
  FApply.ModalResult := mrNone;
  FApply.OnClick := ButtonClick;
  FToday := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryToday));
  FToday.ModalResult := mrNone;
  FToday.OnClick := ButtonClick;
  mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryClose),
    TAtlasButtonKind.Cancel);
  Fill;
  UpdateState;
  ActiveControl := FGrid;
  FitHeight;
  AllowResize(mRow);
end;

function TAtlasTestsBoundaryDialog.ExpectedColumn: Integer;
begin
  Result := -1;
  if FSuggestion.HasResult then
  begin
    Result := Length(FSuggestion.Parameters) + 2;
  end;
end;

function TAtlasTestsBoundaryDialog.ReasonColumn: Integer;
begin
  Result := Length(FSuggestion.Parameters) + 2;
  if FSuggestion.HasResult then
  begin
    Inc(Result);
  end;
end;

function TAtlasTestsBoundaryDialog.Editable(ACol: Integer): Boolean;
begin
  Result := (ACol = 1) or ((ACol = ExpectedColumn) and (ACol >= 0));
end;

function TAtlasTestsBoundaryDialog.ReasonText(const ACase: TAtlasBoundaryCase): string;
begin
  Result := ACase.Reason;
  if not ACase.TestCase then
  begin
    Result := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryNotFitting) + ' · ' + Result;
  end;
end;

procedure TAtlasTestsBoundaryDialog.Fill;
var
  mRow, mCol: Integer;
  mCase: TAtlasBoundaryCase;
begin
  FFilling := True;
  try
    FGrid.ColCount := ReasonColumn + 1;
    FGrid.RowCount := Max(2, Length(FSuggestion.Cases) + 1);
    FGrid.FixedRows := 1;
    FGrid.Cells[0, 0] := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryUse);
    FGrid.ColWidths[0] := cUseWidth;
    FGrid.Cells[1, 0] := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryName);
    FGrid.ColWidths[1] := cNameWidth;
    for mCol := 0 to High(FSuggestion.Parameters) do
    begin
      FGrid.Cells[mCol + 2, 0] := FSuggestion.Parameters[mCol].Name + ': ' + FSuggestion.Parameters[mCol].TypeName;
      FGrid.ColWidths[mCol + 2] := cValueWidth;
    end;
    if FSuggestion.HasResult then
    begin
      FGrid.Cells[ExpectedColumn, 0] := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsBoundaryExpected,
        [FSuggestion.ResultType]);
      FGrid.ColWidths[ExpectedColumn] := cValueWidth;
    end;
    FGrid.Cells[ReasonColumn, 0] := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryReason);
    FGrid.ColWidths[ReasonColumn] := cReasonWidth;
    for mRow := 0 to High(FSuggestion.Cases) do
    begin
      mCase := FSuggestion.Cases[mRow];
      FillUse(mRow);
      FGrid.Cells[1, mRow + 1] := mCase.Name;
      for mCol := 0 to High(FSuggestion.Parameters) do
      begin
        FGrid.Cells[mCol + 2, mRow + 1] := ValueAt(mCase, mCol);
      end;
      FGrid.Cells[ReasonColumn, mRow + 1] := ReasonText(mCase);
    end;
  finally
    FFilling := False;
  end;
end;

procedure TAtlasTestsBoundaryDialog.FillUse(AIndex: Integer);
begin
  if not FSuggestion.Cases[AIndex].TestCase then
  begin
    FGrid.Cells[0, AIndex + 1] := cNoUseMark;
  end
  else if FSuggestion.Cases[AIndex].Use then
  begin
    FGrid.Cells[0, AIndex + 1] := cUseMark;
  end
  else
  begin
    FGrid.Cells[0, AIndex + 1] := '';
  end;
end;

procedure TAtlasTestsBoundaryDialog.Toggle(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FSuggestion.Cases)) or not FSuggestion.Cases[AIndex].TestCase then
  begin
    Exit;
  end;
  FSuggestion.Cases[AIndex].Use := not FSuggestion.Cases[AIndex].Use;
  FillUse(AIndex);
  UpdateState;
end;

function TAtlasTestsBoundaryDialog.ChosenCount: Integer;
begin
  Result := Length(FSuggestion.Chosen);
end;

function TAtlasTestsBoundaryDialog.MissingExpected: Boolean;
var
  mCase: TAtlasBoundaryCase;
begin
  Result := False;
  if not FSuggestion.HasResult then
  begin
    Exit;
  end;
  for mCase in FSuggestion.Chosen do
  begin
    if Trim(mCase.Expected) = '' then
    begin
      Exit(True);
    end;
  end;
end;

procedure TAtlasTestsBoundaryDialog.UpdateState;
var
  mChosen: Boolean;
  mNote: string;
  mKind: TAtlasSignalKind;
begin
  mChosen := ChosenCount > 0;
  FApply.Enabled := mChosen and not MissingExpected;
  FToday.Enabled := mChosen and FSuggestion.HasResult and (FTodayLock = '');
  FToday.Visible := FSuggestion.HasResult;
  mKind := TAtlasSignalKind.Info;
  if not FSuggestion.HasResult then
  begin
    mNote := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryHintProcedure);
  end
  else if FTodayLock <> '' then
  begin
    mNote := FTodayLock;
    mKind := TAtlasSignalKind.Warn;
  end
  else if mChosen and MissingExpected then
  begin
    mNote := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryNoExpected);
  end
  else
  begin
    mNote := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsBoundaryHint);
  end;
  if FSuggestion.Truncated then
  begin
    mNote := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsBoundaryTruncated,
      [Length(FSuggestion.Cases)]) + ' ' +
      mNote;
  end;
  if FSuggestion.Hint <> '' then
  begin
    mNote := FSuggestion.Hint + ' ' + mNote;
  end;
  FNote.ShowNote(mNote, mKind);
end;

procedure TAtlasTestsBoundaryDialog.GridSetEditText(Sender: TObject; ACol, ARow: Integer; const Value: string);
var
  mRow: Integer;
begin
  mRow := ARow - 1;
  if FFilling or (mRow < 0) or (mRow > High(FSuggestion.Cases)) or not Editable(ACol) then
  begin
    Exit;
  end;
  if ACol = 1 then
  begin
    FSuggestion.Cases[mRow].Name := Value;
  end
  else
  begin
    FSuggestion.Cases[mRow].Expected := Value;
  end;
  UpdateState;
end;

procedure TAtlasTestsBoundaryDialog.GridSelectCell(Sender: TObject; ACol, ARow: Integer; var CanSelect: Boolean);
begin
  // Nur Name und Erwartet sind bearbeitbar; Werte und Grund kommen aus der Routine.
  if Editable(ACol) then
  begin
    FGrid.Options := FGrid.Options + [goEditing];
  end
  else
  begin
    FGrid.Options := FGrid.Options - [goEditing];
  end;
end;

procedure TAtlasTestsBoundaryDialog.GridDblClick(Sender: TObject);
begin
  if not Editable(FGrid.Col) then
  begin
    Toggle(FGrid.Row - 1);
  end;
end;

procedure TAtlasTestsBoundaryDialog.GridKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = ' ') and not FGrid.EditorMode and not Editable(FGrid.Col) then
  begin
    Toggle(FGrid.Row - 1);
    Key := #0;
  end;
end;

procedure TAtlasTestsBoundaryDialog.ButtonClick(Sender: TObject);
begin
  // Werte im Editor der Zelle zuerst übernehmen.
  FGrid.EditorMode := False;
  UpdateState;
  if (Sender = FApply) and FApply.Enabled then
  begin
    ModalResult := mrOk;
  end
  else if (Sender = FToday) and FToday.Enabled then
  begin
    ModalResult := mrYes;
  end;
end;

function TAtlasTestsBoundaryDialog.Cases: TArray<TAtlasBoundaryCase>;
begin
  Result := FSuggestion.Chosen;
end;

end.
