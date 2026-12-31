/// <summary>Fenster „Benchmark“: Messungen eines Benchmarks mit Median, Streuung und Unterschied zum Stand
/// davor.</summary>
/// <remarks>
/// Fenster „Benchmark“ (#2622), ohne Open Tools API:
///   Benchmark: TBenchIndex.BuildBase (1 Aufwärmlauf + 7 Läufe)
///   Messung                  | Median | Streuung | min … max   | Läufe | Unterschied
///   Demo.Tests.TBenchIndex…  | 2,12 s | ±0,05    | 2,05 … 2,21 | 6 / 7 | 12 % schneller · … · belastbar (…)
///     letzter Commit 3fa81c2 | 2,41 s | ±0,08    | 2,30 … 2,52 | 7     |
///   Ausreißer verworfen: Lauf 3 (4,10 s)
///   Streuung ist die mittlere Abweichung vom Median. …                                      [Schließen]
/// Die Zeilen und Hinweise kommen fertig aus Atlas.IDE.Tests.Testing.Internals.Benchmark (TAtlasBenchmarkView); das
/// Fenster zeigt sie nur. Die Zeile des früheren Stands steht eingerückt unter ihrem Test; die Liste lässt sich nicht
/// umsortieren, sonst verlöre sie ihren Platz.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.BenchmarkDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasTestsBenchmarkDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 1000;
    cListHeight = 260;
    cTestWidth = 270;
    cMedianWidth = 80;
    cSpreadWidth = 80;
    cRangeWidth = 130;
    cRunsWidth = 60;
    cChangeMinWidth = 360;
    /// <summary>Spalte „Unterschied“: Sie füllt die Breite.</summary>
    cChangeColumn = 5;
    cNotesHeight = 64;
    cHintHeight = 48;
  private
    FView: TAtlasBenchmarkView;
    FList: TAtlasListView;
    FClose: TButton;
    /// <summary>Zeilen der Messung aus FView in die Liste schreiben.</summary>
    procedure Fill;
  protected
    procedure DoShow; override;
  public
    /// <summary>Fenster für die Messung AView anlegen: Liste der Messungen, Hinweis und „Schließen“.</summary>
    constructor CreateDialog(AOwner: TComponent; const AView: TAtlasBenchmarkView);
    /// <summary>Modal zeigen.</summary>
    class procedure Execute(const AView: TAtlasBenchmarkView); static;
    /// <summary>Liste der Messungen (für Tests).</summary>
    [TestSeam]
    property List: TAtlasListView read FList;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.ResultLists;

{ TAtlasTestsBenchmarkDialog }

constructor TAtlasTestsBenchmarkDialog.CreateDialog(AOwner: TComponent; const AView: TAtlasBenchmarkView);
var
  mRow: TPanel;
  mNote: TAtlasNoteLabel;
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkTitle) + ': ' +
    AView.Title, cDialogWidth);
  FView := AView;
  mRow := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Parent := mRow;
  FList.Align := alClient;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.Sortable := False;
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkColumnTest), cTestWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkColumnMedian), cMedianWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkColumnSpread), cSpreadWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkColumnRange), cRangeWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkColumnRuns), cRunsWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkColumnChange), cChangeMinWidth);
  FList.FillColumn(cChangeColumn, cChangeMinWidth);
  // Hinweise der Messung (Ausreißer, Fehlschläge, Grundlage des Vergleichs) und die Erklärung der Begriffe.
  mNote := AddNote(cNotesHeight);
  mNote.ShowNote(String.Join(sLineBreak, AView.Notes), TAtlasSignalKind.Warn);
  mNote := AddNote(cHintHeight);
  mNote.ShowNote(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkHint), TAtlasSignalKind.Info);
  mButtons := AddButtonRow;
  FClose := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsCompareClose),
    TAtlasButtonKind.Cancel);
  ActiveControl := FList;
  FitHeight;
  AllowResize(mRow);
end;

procedure TAtlasTestsBenchmarkDialog.DoShow;
begin
  inherited;
  Fill;
end;

procedure TAtlasTestsBenchmarkDialog.Fill;
var
  mRow: TAtlasBenchmarkRow;
  mItem: TListItem;
begin
  FList.Items.BeginUpdate;
  try
    for mRow in FView.Rows do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := TAtlasTestsBenchmarkRows.Caption(mRow);
      mItem.SubItems.Add(mRow.Median);
      mItem.SubItems.Add(mRow.Spread);
      mItem.SubItems.Add(mRow.Range);
      mItem.SubItems.Add(mRow.Runs);
      mItem.SubItems.Add(mRow.Change);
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

class procedure TAtlasTestsBenchmarkDialog.Execute(const AView: TAtlasBenchmarkView);
var
  mDialog: TAtlasTestsBenchmarkDialog;
begin
  mDialog := TAtlasTestsBenchmarkDialog.CreateDialog(nil, AView);
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

end.
