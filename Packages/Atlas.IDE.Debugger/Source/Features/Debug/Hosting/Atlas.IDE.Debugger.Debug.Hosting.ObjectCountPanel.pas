/// <summary>Bereich „Objekte zählen“ im Fenster „Atlas: Speicher“ (#858, experimentell): Knopf, Filter, Zusammenfassung
/// und Tabelle je Klasse.</summary>
/// <remarks>
/// Bereich „Objekte zählen“ im Fenster „Atlas: Speicher“ (#858, experimentell): oben der Knopf, das Filterfeld
/// und die Zusammenfassung, darunter die Tabelle Klasse, Anzahl, Zuwachs, Größe (Zuwächse oben), unten ein
/// Hinweis. Gezählt wird in der IDE-Schicht (Atlas.IDE.Debugger.Debug.Hosting.ObjectCount) auf OnCount; sie reicht
/// das Ergebnis mit SetCounts herein. Die Tabelle ist ein TStringGrid, weil dessen Zellen auch ohne Fenster gefüllt
/// werden können.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ObjectCountPanel;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  Atlas.IDE.Debugger.Debug.Contract.ObjectCount,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  TAtlasDebugObjectCountPanel = class(TPanel)
  private
    FDebug: TAtlasDebugLogic;
  private type
    TControls = record
      Count: TButton;
      Filter: TEdit;
      Summary: TLabel;
      Grid: TStringGrid;
    end;
    TCounts = record
      Base: TAtlasObjectCount;
      Current: TAtlasObjectCount;
      HasBase: Boolean;
      HasCurrent: Boolean;
    end;
  private
    FControls: TControls;
    FCounts: TCounts;
    FOnCount: TProc;
    /// <summary>Legt die Leiste mit Knopf, Filterfeld und Zusammenfassung an.</summary>
    procedure CreateBar;
    /// <summary>Legt die Tabelle an.</summary>
    procedure CreateGrid;
    /// <summary>Füllt die Tabelle mit den gefilterten Zeilen.</summary>
    procedure FillGrid;
    /// <summary>Klick auf „Objekte zählen“: ruft OnCount.</summary>
    procedure CountClick(Sender: TObject);
    /// <summary>Filter geändert: Tabelle neu füllen.</summary>
    procedure FilterChange(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Neue Zählung zeigen; mit AHasBase den Zuwachs gegenüber ABase.</summary>
    procedure SetCounts(const ABase, ACurrent: TAtlasObjectCount; AHasBase: Boolean);
    /// <summary>Tabelle und Zusammenfassung leeren (neue Sitzung).</summary>
    procedure ClearCounts;
    /// <summary>Meldung statt der Zusammenfassung (etwa „nur angehalten“).</summary>
    procedure ShowStatus(const AText: string);
    /// <summary>Zeilen, wie die Tabelle sie zeigt (gefiltert und sortiert).</summary>
    function Rows: TArray<TAtlasObjectCountRow>;
    /// <summary>Knopf „Objekte zählen“.</summary>
    property CountButton: TButton read FControls.Count;
    /// <summary>Filterfeld.</summary>
    property FilterEdit: TEdit read FControls.Filter;
    /// <summary>Zusammenfassung über der Tabelle.</summary>
    property SummaryLabel: TLabel read FControls.Summary;
    /// <summary>Tabelle Klasse, Anzahl, Zuwachs, Größe.</summary>
    property Grid: TStringGrid read FControls.Grid;
    /// <summary>Wird beim Klick auf „Objekte zählen“ gerufen.</summary>
    property OnCount: TProc read FOnCount write FOnCount;
    /// <summary>Dienste des Debuggers; der Frame setzt sie, sobald er sie hat.</summary>
    property Debug: TAtlasDebugLogic read FDebug write FDebug;
  end;

implementation

uses
  Atlas.Vcl.Controls.FilterBar,
  Winapi.Windows,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Text.Numbers,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Maße in logischen Pixeln.</summary>
  cBarHeight = 32;
  cButtonWidth = 110;
  cFilterWidth = 160;
  cClassWidth = 260;
  cNumberWidth = 80;
  cRowHeight = 20;
  cColumnCount = 4;
  cColClass = 0;
  cColCount = 1;
  cColDelta = 2;
  cColBytes = 3;

{ TAtlasDebugObjectCountPanel }

constructor TAtlasDebugObjectCountPanel.Create(AOwner: TComponent);
var
  mHint: TLabel;
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  ParentBackground := True;
  CreateBar;
  mHint := TAtlasWrapLabel.Create(Self);
  mHint.Align := alBottom;
  mHint.Parent := Self;
  mHint.AlignWithMargins := True;
  mHint.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(mHint, clGrayText);
  mHint.Caption := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountHint);
  CreateGrid;
end;

procedure TAtlasDebugObjectCountPanel.CreateBar;
var
  mBar: TPanel;
  mFilterBar: TAtlasFilterBar;
begin
  mBar := TPanel.Create(Self);
  mBar.Height := MulDiv(cBarHeight, CurrentPPI, 96);
  mBar.Align := alTop;
  mBar.Parent := Self;
  mBar.BevelOuter := bvNone;
  mBar.ShowCaption := False;
  mBar.ParentBackground := True;
  FControls.Count := TButton.Create(Self);
  FControls.Count.Parent := mBar;
  FControls.Count.Align := alLeft;
  FControls.Count.AlignWithMargins := True;
  FControls.Count.Width := MulDiv(cButtonWidth, CurrentPPI, 96);
  FControls.Count.Caption := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountButton);
  FControls.Count.OnClick := CountClick;
  mFilterBar := TAtlasFilterBar.Create(Self);
  mFilterBar.Left := FControls.Count.Left + FControls.Count.Width + 1;
  mFilterBar.Parent := mBar;
  mFilterBar.Align := alLeft;
  mFilterBar.Width := MulDiv(cFilterWidth, CurrentPPI, 96);
  mFilterBar.Delay := 0;
  mFilterBar.OnFilter := FilterChange;
  FControls.Filter := mFilterBar.Edit;
  FControls.Filter.TextHint := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountFilter);
  FControls.Summary := TLabel.Create(Self);
  FControls.Summary.Parent := mBar;
  FControls.Summary.Align := alClient;
  FControls.Summary.AlignWithMargins := True;
  FControls.Summary.Layout := tlCenter;
  FControls.Summary.ShowAccelChar := False;
  FControls.Summary.EllipsisPosition := epEndEllipsis;
end;

procedure TAtlasDebugObjectCountPanel.CreateGrid;
begin
  FControls.Grid := TStringGrid.Create(Self);
  FControls.Grid.Parent := Self;
  FControls.Grid.Align := alClient;
  FControls.Grid.AlignWithMargins := True;
  FControls.Grid.ColCount := cColumnCount;
  FControls.Grid.RowCount := 2;
  FControls.Grid.FixedCols := 0;
  FControls.Grid.FixedRows := 1;
  FControls.Grid.Options := [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect,
    goThumbTracking];
  FControls.Grid.DefaultRowHeight := MulDiv(cRowHeight, CurrentPPI, 96);
  FControls.Grid.ColWidths[cColClass] := MulDiv(cClassWidth, CurrentPPI, 96);
  FControls.Grid.ColWidths[cColCount] := MulDiv(cNumberWidth, CurrentPPI, 96);
  FControls.Grid.ColWidths[cColDelta] := MulDiv(cNumberWidth, CurrentPPI, 96);
  FControls.Grid.ColWidths[cColBytes] := MulDiv(cNumberWidth, CurrentPPI, 96);
  FControls.Grid.Cells[cColClass, 0] := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountColumnClass);
  FControls.Grid.Cells[cColCount, 0] := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountColumnCount);
  FControls.Grid.Cells[cColDelta, 0] := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountColumnDelta);
  FControls.Grid.Cells[cColBytes, 0] := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountColumnBytes);
end;

procedure TAtlasDebugObjectCountPanel.FillGrid;
var
  mRows: TArray<TAtlasObjectCountRow>;
  mIndex: Integer;
begin
  mRows := Rows;
  // Mindestens eine Zeile unter der Kopfzeile, sonst verliert das Gitter FixedRows.
  FControls.Grid.RowCount := 1 + Length(mRows) + Ord(Length(mRows) = 0);
  FControls.Grid.Rows[1].Clear;
  for mIndex := 0 to High(mRows) do
  begin
    FControls.Grid.Cells[cColClass, mIndex + 1] := mRows[mIndex].Name;
    FControls.Grid.Cells[cColCount, mIndex + 1] := IntToStr(mRows[mIndex].Count);
    FControls.Grid.Cells[cColDelta, mIndex + 1] := '';
    if FCounts.HasBase then
    begin
      FControls.Grid.Cells[cColDelta, mIndex + 1] := TTextNumbers.Signed(mRows[mIndex].Delta);
    end;
    FControls.Grid.Cells[cColBytes, mIndex + 1] := FDebug.RunLogic.Memory.Bytes(mRows[mIndex].Bytes, FormatSettings);
  end;
end;

procedure TAtlasDebugObjectCountPanel.CountClick(Sender: TObject);
begin
  if Assigned(FOnCount) then
  begin
    FOnCount();
  end;
end;

procedure TAtlasDebugObjectCountPanel.FilterChange(Sender: TObject);
begin
  FillGrid;
end;

procedure TAtlasDebugObjectCountPanel.SetCounts(const ABase, ACurrent: TAtlasObjectCount; AHasBase: Boolean);
var
  mText: string;
begin
  FCounts.Base := ABase;
  FCounts.Current := ACurrent;
  FCounts.HasBase := AHasBase;
  FCounts.HasCurrent := True;
  mText := TAtlasMemoryStrings.Fmt(TAtlasMemoryTextId.ObjectCountSummary, [ACurrent.Total,
    Length(ACurrent.Classes), FDebug.RunLogic.Memory.Bytes(Int64(ACurrent.ScannedBytes), FormatSettings)]);
  if AHasBase then
  begin
    mText := mText + ' ' + TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountCompared);
  end;
  FControls.Summary.Caption := mText;
  FillGrid;
end;

procedure TAtlasDebugObjectCountPanel.ClearCounts;
begin
  FCounts := Default(TCounts);
  FControls.Summary.Caption := '';
  FillGrid;
end;

procedure TAtlasDebugObjectCountPanel.ShowStatus(const AText: string);
begin
  FControls.Summary.Caption := AText;
end;

function TAtlasDebugObjectCountPanel.Rows: TArray<TAtlasObjectCountRow>;
begin
  Result := nil;
  if FCounts.HasCurrent then
  begin
    Result := FDebug.ValueLogic.ObjectCount.Rows(FCounts.Base, FCounts.Current, FCounts.HasBase,
      FControls.Filter.Text);
  end;
end;

end.
