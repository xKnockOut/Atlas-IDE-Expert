/// <summary>Fenster „Langsamste Tests“: Dauer, Vergleich mit früheren Läufen, Verlauf und Phasen je Test.</summary>
/// <remarks>
/// Fenster „Langsamste Tests“ (#1772), ohne Open Tools API:
///   Langsamste Tests
///   [ ] Nur langsamer gewordene (2)
///   Dauer           | vorher (Median) | Verlauf             | Setup | Ausführung | TearDown | Test
///   1,2 s · langsam | 1,1 s           | ▃▃▃█ 1,1× langsamer | 0,9 s | 0,2 s      | 90 ms    | Demo.Tests.….Laden
///   180 ms          |                 |                     | 10 ms | 160 ms     | 10 ms    | Demo.Tests.…Summe.Gross
///   Doppelklick springt zum Test. Langsam ab 500 ms.          [Schließen]
/// Die Spalten „vorher (Median)“ und „Verlauf“ und der Filter gehören zum Vergleich mit den Läufen davor (#2398). Die
/// Spalten „Setup“, „Ausführung“ und „TearDown“ (#2619) gibt es nur, wenn der Logger des Testprojekts sie getrennt
/// geschrieben hat (AList.HasPhases); sonst bleibt es bei der Dauer.
/// Die Zeilen kommen fertig aus Atlas.IDE.Tests.Testing.Internals.Durations; Doppelklick bzw.
/// Eingabetaste schließt das Fenster und nennt die gewählte Zeile, springen
/// tut der Aufrufer (Editor erst nach dem modalen Fenster).</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.SlowestDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasTestsSlowestDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 900;
    cListHeight = 360;
    cDurationWidth = 130;
    cBeforeWidth = 120;
    cSeriesWidth = 210;
    cTestWidth = 400;
    /// <summary>Spalte „Test“ ohne die Spalten der Zeiten; mit ihnen kommen cPhaseColumns davor.</summary>
    cTestColumn = 3;
    cPhaseColumns = 3;
    cPhaseWidth = 90;
    cNoteHeight = 24;
    cCheckHeight = 24;
  private
    FRows: TArray<TAtlasTestSlowRow>;
    /// <summary>Indizes in FRows der Zeilen, die die Liste zeigt (Filter „Nur langsamer gewordene“).</summary>
    FShown: TArray<Integer>;
    FList: TAtlasListView;
    FOnlySlower: TCheckBox;
    FClose: TButton;
    FChosen: Integer;
    /// <summary>Die Liste hat die Spalten für Setup, Ausführung und TearDown (#2619).</summary>
    FHasPhases: Boolean;
    /// <summary>Indizes in FRows der Zeilen, die die Liste zeigt (mit dem Filter nur die langsamer gewordenen).
    /// </summary>
    function ShownRows: TArray<Integer>;
    /// <summary>Liste mit den gezeigten Zeilen füllen (bei „Nur langsamer gewordene“ gefiltert).</summary>
    procedure Fill;
    /// <summary>Gewählte Zeile als Ergebnis merken und das Fenster schließen.</summary>
    procedure Choose;
    /// <summary>„Nur langsamer gewordene“ umgeschaltet: Liste neu füllen.</summary>
    procedure OnlySlowerClick(Sender: TObject);
    /// <summary>Doppelklick wählt die Zeile.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Enter wählt die Zeile.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  protected
    procedure DoShow; override;
  public
    /// <summary>Liste AList; ihre Grenzen nennt der Hinweis.</summary>
    constructor CreateDialog(AOwner: TComponent; const AList: TAtlasTestSlowList);
    /// <summary>Zeilen eintragen, sobald die Liste ein Fenster hat (auch für Tests).</summary>
    procedure ShowRows;
    /// <summary>Modal zeigen; Ergebnis ist die per Doppelklick bzw. Eingabetaste gewählte Zeile (Index in
    /// AList.Rows), sonst -1.</summary>
    class function Execute(const AList: TAtlasTestSlowList): Integer; static;
    /// <summary>Liste der Tests (für Tests).</summary>
    [TestSeam]
    property List: TAtlasListView read FList;
    /// <summary>Kästchen „Nur langsamer gewordene“ (für Tests).</summary>
    [TestSeam]
    property OnlySlower: TCheckBox read FOnlySlower;
    /// <summary>Index der gewählten Zeile in der Liste der Tests; -1 ohne Wahl.</summary>
    property Chosen: Integer read FChosen;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tests.Testing.Hosting.ListKeys,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.ResultLists;

{ TAtlasTestsSlowestDialog }

constructor TAtlasTestsSlowestDialog.CreateDialog(AOwner: TComponent; const AList: TAtlasTestSlowList);
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestTitle),
    cDialogWidth + cPhaseWidth * cPhaseColumns * Ord(AList.HasPhases));
  FRows := AList.Rows;
  FChosen := -1;
  FHasPhases := AList.HasPhases;
  FOnlySlower := TCheckBox.Create(Self);
  FOnlySlower.Parent := AddRow(cCheckHeight);
  FOnlySlower.Align := alClient;
  FOnlySlower.Caption := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsSlowestOnlySlower,
    [AList.SlowerCount]);
  FOnlySlower.Enabled := AList.SlowerCount > 0;
  FOnlySlower.OnClick := OnlySlowerClick;
  mRow := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Sortable := True;
  FList.Parent := mRow;
  FList.Align := alClient;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestDuration), cDurationWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestBefore), cBeforeWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestSeries), cSeriesWidth);
  if FHasPhases then
  begin
    FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestSetup), cPhaseWidth);
    FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestRun), cPhaseWidth);
    FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestTearDown), cPhaseWidth);
  end;
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestTest), cTestWidth);
  FList.FillColumn(cTestColumn + cPhaseColumns * Ord(FHasPhases), cTestWidth);
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  AddNote(cNoteHeight).ShowNote(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsSlowestHint,
    [AList.SlowMs]) + ' ' + TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsSlowestCompareHint,
    [AList.Factor, AList.MinMs]), TAtlasSignalKind.Info);
  mButtons := AddButtonRow;
  FClose := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsCompareClose),
    TAtlasButtonKind.Cancel);
  ActiveControl := FList;
  FitHeight;
  AllowResize(mRow);
end;

procedure TAtlasTestsSlowestDialog.DoShow;
begin
  inherited;
  ShowRows;
end;

function TAtlasTestsSlowestDialog.ShownRows: TArray<Integer>;
begin
  Result := TAtlasTestsSlowestRows.Shown(FRows, FOnlySlower.Checked);
end;

procedure TAtlasTestsSlowestDialog.Fill;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FShown := ShownRows;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex in FShown do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := FRows[mIndex].Caption;
      mItem.SubItems.Add(FRows[mIndex].BeforeText);
      mItem.SubItems.Add(TAtlasTestsSlowestRows.SeriesText(FRows[mIndex]));
      if FHasPhases then
      begin
        mItem.SubItems.Add(FRows[mIndex].SetupText);
        mItem.SubItems.Add(FRows[mIndex].TestText);
        mItem.SubItems.Add(FRows[mIndex].TearDownText);
      end;
      mItem.SubItems.Add(FRows[mIndex].Test);
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
  if FList.Items.Count > 0 then
  begin
    FList.Items[0].Selected := True;
    FList.Items[0].Focused := True;
  end;
  FList.FitColumns;
end;

procedure TAtlasTestsSlowestDialog.Choose;
begin
  if FList.Selected = nil then
  begin
    Exit;
  end;
  FChosen := FShown[FList.SelectedRow];
  ModalResult := mrOk;
end;

procedure TAtlasTestsSlowestDialog.OnlySlowerClick(Sender: TObject);
begin
  Fill;
end;

procedure TAtlasTestsSlowestDialog.ListDblClick(Sender: TObject);
begin
  Choose;
end;

procedure TAtlasTestsSlowestDialog.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasTestsListKeys.ChooseOnReturn(Key, Choose);
end;

procedure TAtlasTestsSlowestDialog.ShowRows;
begin
  if FList.Items.Count = 0 then
  begin
    Fill;
  end;
end;

class function TAtlasTestsSlowestDialog.Execute(const AList: TAtlasTestSlowList): Integer;
var
  mDialog: TAtlasTestsSlowestDialog;
begin
  mDialog := TAtlasTestsSlowestDialog.CreateDialog(nil, AList);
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
