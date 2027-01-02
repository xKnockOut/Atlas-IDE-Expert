/// <summary>Reiter „Hauptthread je Modul“ des Diagnose-Fensters: Zeiten je Package und Einträge eines
/// Moduls.</summary>
/// <remarks>
/// Reiter „Hauptthread je Modul“ (#3925), reine VCL: oben je Modul die Zeit der
/// letzten 60 Sekunden, die Spitzen ab 50 ms und der häufigste Eintrag, die
/// teuersten cTopModules einzeln und die übrigen in einer Sammelzeile. Ein Klick
/// auf eine Überschrift sortiert, ein zweiter kehrt um; Doppelklick auf ein
/// Modul zeigt unten (mit Teiler) seine Einträge seit dem Start der Messung.
/// Die Fußzeile nennt die Zeit von Atlas insgesamt, ohne das Zeichnen im Editor. Wahl und gezeigte Einträge
/// folgen dem Modul bzw. der Methode, nicht der Zeilennummer. Ist die Seite zu
/// niedrig für beide Tabellen, wird die obere kleiner; mit Platz bekommt sie
/// ihre Höhe (Vorgabe oder am Teiler gezogen) zurück. Ist die Messung aus
/// (diagnostics.mainThreadByModule), steht nur ein Hinweis da.</remarks>
unit Atlas.Vcl.Diagnostics.Internals.ModulePage;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.ModuleLoad,
  Atlas.Plugin.Diagnostics.ModuleLoadView,
  Atlas.Vcl.Diagnostics.Internals.Grid;

type
  /// <summary>Inhalt des Reiters „Hauptthread je Modul“.</summary>
  TAtlasModulePage = class(TPanel)
  public const
    /// <summary>So viele Module stehen einzeln in der Tabelle.</summary>
    cTopModules = 10;
  private
    FOffNote: TLabel;
    FBody: TPanel;
    FModules: TAtlasDiagnosticGrid;
    /// <summary>Gewünschte Höhe von FModules bei 96 dpi.</summary>
    FModulesWanted: Integer;
    FSplitter: TSplitter;
    FEntriesCaption: TLabel;
    FEntries: TAtlasDiagnosticGrid;
    FTotal: TLabel;
    FSnapshot: TAtlasModuleLoadSnapshot;
    /// <summary>Gezeigte Zeilen in ihrer Reihenfolge.</summary>
    FRows: TArray<TAtlasModuleLoadRow>;
    FSort: TAtlasModuleLoadColumn;
    FDescending: Boolean;
    /// <summary>Modul, dessen Einträge unten stehen; '' vor dem ersten Doppelklick.</summary>
    FOpened: string;
    /// <summary>Neue Beschriftung ALabel in AParent an der Kante AAlign.</summary>
    function PlaceLabel(ALabel: TLabel; AParent: TWinControl; AAlign: TAlign): TLabel;
    /// <summary>Baut die Tabelle der Module, den Teiler und die Tabelle der Einträge.</summary>
    procedure BuildTables;
    /// <summary>Teiler gezogen: merkt die neue Höhe der Modultabelle.</summary>
    procedure SplitterMoved(Sender: TObject);
    /// <summary>Füllt die Tabelle der Module und behält die Wahl.</summary>
    procedure FillModules;
    /// <summary>Füllt die Tabelle der Einträge zum geöffneten Modul und behält die Wahl.</summary>
    procedure FillEntries;
    /// <summary>Klick auf eine Überschrift: danach sortieren bzw. die Richtung umkehren.</summary>
    procedure ModulesHeader(Sender: TObject; AColumn: Integer);
    /// <summary>Doppelklick auf ein Modul: zeigt seine Einträge.</summary>
    procedure ModulesOpen(Sender: TObject);
  protected
    /// <summary>Teilt die Höhe auf, so dass Teiler, Einträge und Fußzeile zu sehen bleiben.</summary>
    procedure Resize; override;
  public
    /// <summary>Legt Hinweis, Tabellen und Fußzeile an; bis zum ersten SetSnapshot steht nur der Hinweis da.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt den Stand ASnapshot; AOn = False zeigt nur den Hinweis, dass die Messung aus ist.</summary>
    procedure SetSnapshot(const ASnapshot: TAtlasModuleLoadSnapshot; AOn: Boolean);
    /// <summary>Setzt die Farben beider Tabellen.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Gewähltes Modul; '' ohne Wahl und auf der Sammelzeile.</summary>
    function SelectedModule: string;
    /// <summary>Hinweis bei ausgeschalteter Messung.</summary>
    property OffNote: TLabel read FOffNote;
    /// <summary>Tabellen und Fußzeile; nur bei laufender Messung zu sehen.</summary>
    property Body: TPanel read FBody;
    /// <summary>Tabelle der Module.</summary>
    property Modules: TAtlasDiagnosticGrid read FModules;
    /// <summary>Überschrift der Einträge.</summary>
    property EntriesCaption: TLabel read FEntriesCaption;
    /// <summary>Tabelle der Einträge.</summary>
    property Entries: TAtlasDiagnosticGrid read FEntries;
    /// <summary>Fußzeile mit der Zeit von Atlas insgesamt und dem, was die Messung nicht enthält.</summary>
    property Total: TLabel read FTotal;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.SplitPane,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Diagnostics.ModuleLoadReport,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Diagnostics.Internals.PluginRows;

const
  // Höhe der Modulliste über dem Teiler bei 96 dpi: Kopfzeile, zehn Module und die Sammelzeile.
  cModulesHeight = 250;
  // Mindesthöhe jeder der beiden Tabellen bei 96 dpi: Kopfzeile und zwei Zeilen.
  cLeastHeight = 60;

/// <summary>Zeile von ARows mit dem Namen AName in der ersten Spalte; -1 ohne.</summary>
function IndexOfName(const ARows: TArray<TAtlasGridRow>; const AName: string): Integer;
begin
  Result := High(ARows);
  while (Result >= 0) and (ARows[Result].Cells[0] <> AName) do
  begin
    Dec(Result);
  end;
end;

{ TAtlasModulePage }

constructor TAtlasModulePage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ParentBackground := True;
  FSort := TAtlasModuleLoadColumn.Window;
  FDescending := True;
  FOffNote := PlaceLabel(TAtlasWrapLabel.Create(Self), Self, alTop);
  FOffNote.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagModulesOff);
  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align := alClient;
  FBody.BevelOuter := bvNone;
  FBody.ParentBackground := True;
  FBody.ShowCaption := False;
  BuildTables;
  FTotal := PlaceLabel(TLabel.Create(Self), FBody, alBottom);
  TAtlasUiTheme.UseFontColor(FTotal, clGrayText);
  SetSnapshot(Default(TAtlasModuleLoadSnapshot), False);
end;

function TAtlasModulePage.PlaceLabel(ALabel: TLabel; AParent: TWinControl; AAlign: TAlign): TLabel;
begin
  Result := ALabel;
  Result.Parent := AParent;
  Result.Align := AAlign;
  Result.AlignWithMargins := True;
  Result.ShowAccelChar := False;
end;

procedure TAtlasModulePage.BuildTables;
begin
  FModulesWanted := cModulesHeight;
  FModules := TAtlasDiagnosticGrid.Create(Self);
  FModules.Parent := FBody;
  FModules.Align := alTop;
  FModules.Height := MulDiv(cModulesHeight, CurrentPPI, 96);
  FModules.EmptyText := TAtlasModuleLoadReport.EmptyCaption;
  FModules.OnHeader := ModulesHeader;
  FModules.OnOpen := ModulesOpen;
  FSplitter := TAtlasSplitPane.Place(Self, FBody, FModules, alTop);
  FSplitter.OnMoved := SplitterMoved;
  FEntriesCaption := TLabel.Create(Self);
  FEntriesCaption.Top := FSplitter.Top + FSplitter.Height;
  PlaceLabel(FEntriesCaption, FBody, alTop);
  FEntries := TAtlasDiagnosticGrid.Create(Self);
  FEntries.Parent := FBody;
  FEntries.Align := alClient;
  FEntries.SetColumns(TAtlasPluginGridRows.EntryColumns);
end;

procedure TAtlasModulePage.Resize;
var
  mLeast, mRest: Integer;
begin
  inherited Resize;
  // Die Fußzeile entsteht zuletzt; vorher fehlen Teile.
  if FTotal = nil then
  begin
    Exit;
  end;
  mLeast := MulDiv(cLeastHeight, CurrentPPI, 96);
  mRest := Height - FSplitter.Height - TAtlasControls.OuterHeight(FEntriesCaption) -
    TAtlasControls.OuterHeight(FTotal);
  FModules.Height := TAtlasSplitPane.SideSize(mRest, MulDiv(FModulesWanted, CurrentPPI, 96), mLeast, mLeast);
end;

procedure TAtlasModulePage.SplitterMoved(Sender: TObject);
begin
  FModulesWanted := MulDiv(FModules.Height, 96, CurrentPPI);
end;

procedure TAtlasModulePage.FillModules;
var
  mIndex, mSelected: Integer;
  mKeep: string;
  mKeepRest: Boolean;
begin
  mKeep := SelectedModule;
  mKeepRest := (FModules.Selected >= 0) and (mKeep = '');
  FRows := TAtlasModuleLoadView.Sorted(TAtlasModuleLoadView.Top(FSnapshot.Rows, cTopModules), FSort, FDescending);
  mSelected := -1;
  for mIndex := 0 to High(FRows) do
  begin
    // Die Sammelzeile (Others) hat keinen Modulnamen, behält die Wahl aber ebenso.
    if ((mKeep <> '') and (FRows[mIndex].Module = mKeep)) or (mKeepRest and (FRows[mIndex].Others > 0)) then
    begin
      mSelected := mIndex;
    end;
  end;
  FModules.SetColumns(TAtlasPluginGridRows.ModuleColumns(FSnapshot, FSort, FDescending));
  FModules.SetRows(TAtlasPluginGridRows.Modules(FRows));
  // Die Wahl folgt dem Modul, nicht der Zeilennummer.
  if mSelected <> FModules.Selected then
  begin
    FModules.SelectRow(mSelected);
  end;
end;

procedure TAtlasModulePage.FillEntries;
var
  mRow: TAtlasModuleLoadRow;
  mEntries: TArray<TAtlasEntryLoad>;
  mRows: TArray<TAtlasGridRow>;
  mSelected: Integer;
begin
  mEntries := nil;
  FEntriesCaption.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagModuleHint);
  for mRow in FSnapshot.Rows do
  begin
    if (FOpened <> '') and (mRow.Module = FOpened) then
    begin
      mEntries := mRow.Entries;
      FEntriesCaption.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagModuleEntries, [FOpened]);
    end;
  end;
  mRows := TAtlasPluginGridRows.Entries(mEntries, FSnapshot.SlowUs);
  mSelected := FEntries.Selected;
  if mSelected >= 0 then
  begin
    // Die Zeilen sind nach Zeit sortiert: Ein anderer Eintrag kann den gewählten überholt haben.
    mSelected := IndexOfName(mRows, FEntries.Rows[mSelected].Cells[0]);
  end;
  FEntries.SetRows(mRows);
  FEntries.SelectRow(mSelected);
end;

procedure TAtlasModulePage.ModulesHeader(Sender: TObject; AColumn: Integer);
begin
  if AColumn = Ord(FSort) then
  begin
    FDescending := not FDescending;
  end
  else
  begin
    FSort := TAtlasModuleLoadColumn(AColumn);
    // Zahlen zuerst die größten, Namen zuerst A.
    FDescending := FSort in [TAtlasModuleLoadColumn.Window, TAtlasModuleLoadColumn.Slow];
  end;
  FillModules;
end;

procedure TAtlasModulePage.ModulesOpen(Sender: TObject);
begin
  if SelectedModule <> '' then
  begin
    if SelectedModule <> FOpened then
    begin
      FEntries.SelectRow(-1);
      TAtlasBoxWheel.ToTop(FEntries);
    end;
    FOpened := SelectedModule;
    FillEntries;
  end;
end;

procedure TAtlasModulePage.SetSnapshot(const ASnapshot: TAtlasModuleLoadSnapshot; AOn: Boolean);
begin
  FSnapshot := ASnapshot;
  FOffNote.Visible := not AOn;
  FBody.Visible := AOn;
  FillModules;
  FillEntries;
  FTotal.Caption := TAtlasModuleLoadReport.TotalLine(FSnapshot) + ' ' + TAtlasModuleLoadReport.DrawingNote;
end;

procedure TAtlasModulePage.SetColors(const AColors: TAtlasColors);
begin
  FModules.SetColors(AColors);
  FEntries.SetColors(AColors);
end;

function TAtlasModulePage.SelectedModule: string;
begin
  Result := '';
  if (FModules.Selected >= 0) and (FModules.Selected <= High(FRows)) then
  begin
    Result := FRows[FModules.Selected].Module;
  end;
end;

end.
