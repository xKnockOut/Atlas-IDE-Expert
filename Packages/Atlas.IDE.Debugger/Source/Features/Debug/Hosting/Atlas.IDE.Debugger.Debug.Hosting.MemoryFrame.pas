/// <summary>Inhalt des Fensters „Atlas: Speicher“: Wahl der Reihe, Knöpfe, Linie und aktuelle Werte.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas: Speicher“ (#858): oben die Wahl der Reihe und
/// die Knöpfe „Marke setzen“, „CSV kopieren“ und „Leeren“, in der Mitte die
/// Linie (TAtlasDebugMemoryChart), unten die aktuellen Werte, der Zuwachs im
/// gewählten Bereich und ein Hinweis zur Bedienung. Den Verlauf besitzt die
/// IDE-Schicht (Atlas.IDE.Debugger.Debug.Hosting.MemoryTimeline); sie meldet neue Messungen mit
/// Refresh und reagiert auf OnMark, OnCopyCsv und OnClear.
/// Mit debug.memoryTimeline.objectCount (experimentell) steht unter der Linie
/// der Bereich „Objekte zählen“ (TAtlasDebugObjectCountPanel, ShowObjectCount).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.MemoryFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Contract.Memory,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryChart,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectCountPanel,
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Hosting.LogicFrame;

type
  /// <summary>Texte des Fensters „Atlas: Speicher“.</summary>
  TAtlasMemoryTexts = class
  public
    /// <summary>Name der Reihe ASeries.</summary>
    class function SeriesName(ASeries: TAtlasMemorySeries): string; static;
    /// <summary>„Jetzt: Privater Speicher 120,3 MB · … · USER-Objekte 30“.</summary>
    class function NowText(ADebug: TAtlasDebugLogic; const AValues: TAtlasMemoryValues): string; static;
    /// <summary>„Bereich 4,0 s bis 64,0 s (60,0 s): Privater Speicher +38,0 MB · …“; '' ohne gültigen Bereich.
    /// </summary>
    class function RangeText(ADebug: TAtlasDebugLogic; const AGrowth: TAtlasMemoryGrowth): string; static;
  end;

  TAtlasDebugMemoryFrame = class(TAtlasDebugLogicFrame)
  private type
    TControls = record
      SeriesBox: TComboBox;
      Mark: TButton;
      CopyCsv: TButton;
      Clear: TButton;
      Chart: TAtlasDebugMemoryChart;
      NowLabel: TLabel;
      RangeLabel: TLabel;
      ObjectCount: TAtlasDebugObjectCountPanel;
      ObjectCountSplitter: TSplitter;
    end;
    TEvents = record
      Mark: TProc;
      CopyCsv: TProc;
      Clear: TProc;
    end;
  private
    FControls: TControls;
    FEvents: TEvents;
    FTimeline: IAtlasMemoryTimeline;
    FMeasuring: Boolean;
    /// <summary>Setter für Measuring.</summary>
    procedure SetMeasuring(AValue: Boolean);
    /// <summary>Füllt die Auswahl der Reihen einmal.</summary>
    procedure FillSeries;
    /// <summary>Zeigt die aktuellen Werte und den Zuwachs im gewählten Bereich.</summary>
    procedure UpdateLabels;
    /// <summary>Reihe gewechselt: Linie umstellen.</summary>
    procedure SeriesChange(Sender: TObject);
    /// <summary>Setzt eine Marke.</summary>
    procedure MarkClick(Sender: TObject);
    /// <summary>Kopiert den Verlauf als CSV.</summary>
    procedure CopyCsvClick(Sender: TObject);
    /// <summary>Hebt die Auswahl auf und leert den Verlauf.</summary>
    procedure ClearClick(Sender: TObject);
    /// <summary>Bereich gewählt: Werte neu zeigen.</summary>
    procedure ChartSelection(Sender: TObject);
  protected
    /// <inheritdoc/>
    procedure DebugChanged; override;
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Verlauf zeigen (nicht im Besitz; nil = leer).</summary>
    procedure SetTimeline(ATimeline: IAtlasMemoryTimeline);
    /// <summary>Neue Messung oder Marke: Linie und Werte neu.</summary>
    procedure Refresh;
    /// <summary>Bereich „Objekte zählen“ zeigen oder verbergen (debug.memoryTimeline.objectCount).</summary>
    procedure ShowObjectCount(AVisible: Boolean);
    /// <summary>Wird gerade gemessen? Sonst ist der Knopf „Marke setzen“ gesperrt: Nach dem Ende der Sitzung gibt es keine
    /// Messung mehr, zu der die Marke gehörte.</summary>
    property Measuring: Boolean read FMeasuring write SetMeasuring;
    /// <summary>Linie.</summary>
    property Chart: TAtlasDebugMemoryChart read FControls.Chart;
    /// <summary>Auswahl der Reihe.</summary>
    property SeriesBox: TComboBox read FControls.SeriesBox;
    /// <summary>Knopf „Marke setzen“.</summary>
    property MarkButton: TButton read FControls.Mark;
    /// <summary>Knopf „CSV kopieren“.</summary>
    property CopyCsvButton: TButton read FControls.CopyCsv;
    /// <summary>Knopf „Leeren“.</summary>
    property ClearButton: TButton read FControls.Clear;
    /// <summary>Aktuelle Werte.</summary>
    property NowLabel: TLabel read FControls.NowLabel;
    /// <summary>Zuwachs im gewählten Bereich.</summary>
    property RangeLabel: TLabel read FControls.RangeLabel;
    /// <summary>Objektzählung.</summary>
    property ObjectCount: TAtlasDebugObjectCountPanel read FControls.ObjectCount;
    /// <summary>Marke setzen.</summary>
    property OnMark: TProc read FEvents.Mark write FEvents.Mark;
    /// <summary>Als CSV kopieren.</summary>
    property OnCopyCsv: TProc read FEvents.CopyCsv write FEvents.CopyCsv;
    /// <summary>Verlauf leeren.</summary>
    property OnClear: TProc read FEvents.Clear write FEvents.Clear;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.ToolRow;

{$R *.dfm}

const
  cSeriesTexts: array[TAtlasMemorySeries] of TAtlasMemoryTextId = (TAtlasMemoryTextId.MemorySeriesPrivateBytes,
    TAtlasMemoryTextId.MemorySeriesWorkingSet, TAtlasMemoryTextId.MemorySeriesHandles,
    TAtlasMemoryTextId.MemorySeriesGdiObjects, TAtlasMemoryTextId.MemorySeriesUserObjects);
  cSeparator = ' · ';
  /// <summary>Höhe der Leiste oben und Breite der Wahl der Reihe, logische Pixel.</summary>
  cBarHeight = 32;
  cSeriesWidth = 170;
  cButtonWidth = 96;
  /// <summary>Reihenfolge der Beschriftungen unten (alBottom: größeres Top liegt weiter unten).</summary>
  cOrderHint = 30000;
  cOrderRange = 20000;
  cOrderNow = 10000;
  /// <summary>Objektzählung ganz unten unter den Beschriftungen, die Trennleiste darüber.</summary>
  cOrderObjectCount = 50000;
  cOrderSplitter = 40000;
  cObjectCountHeight = 220;

function Seconds(AMs: Int64): string;
begin
  Result := FormatFloat('0.0', AMs / 1000, FormatSettings);
end;

{ TAtlasMemoryTexts }

class function TAtlasMemoryTexts.SeriesName(ASeries: TAtlasMemorySeries): string;
begin
  Result := TAtlasMemoryStrings.Text(cSeriesTexts[ASeries]);
end;

class function TAtlasMemoryTexts.NowText(ADebug: TAtlasDebugLogic; const AValues: TAtlasMemoryValues): string;
var
  mSeries: TAtlasMemorySeries;
  mParts: TArray<string>;
begin
  SetLength(mParts, Ord(High(TAtlasMemorySeries)) + 1);
  for mSeries := Low(TAtlasMemorySeries) to High(TAtlasMemorySeries) do
  begin
    mParts[Ord(mSeries)] := SeriesName(mSeries) + ' ' + ADebug.RunLogic.Memory.Value(mSeries, AValues[mSeries],
      FormatSettings);
  end;
  Result := TAtlasMemoryStrings.Fmt(TAtlasMemoryTextId.MemoryNow, [string.Join(cSeparator, mParts)]);
end;

class function TAtlasMemoryTexts.RangeText(ADebug: TAtlasDebugLogic; const AGrowth: TAtlasMemoryGrowth): string;
var
  mSeries: TAtlasMemorySeries;
  mParts: TArray<string>;
begin
  Result := '';
  if not AGrowth.Valid then
  begin
    Exit;
  end;
  SetLength(mParts, Ord(High(TAtlasMemorySeries)) + 1);
  for mSeries := Low(TAtlasMemorySeries) to High(TAtlasMemorySeries) do
  begin
    mParts[Ord(mSeries)] := SeriesName(mSeries) + ' ' + ADebug.RunLogic.Memory.Signed(mSeries,
      AGrowth.Deltas[mSeries], FormatSettings);
  end;
  Result := TAtlasMemoryStrings.Fmt(TAtlasMemoryTextId.MemoryRange, [Seconds(AGrowth.FromMs), Seconds(AGrowth.ToMs),
    Seconds(AGrowth.DurationMs), string.Join(cSeparator, mParts)]);
end;

{ Aufbau }

/// <summary>Knopf rechts in AParent (Besitzer AFrame).</summary>
function AddButton(AFrame: TAtlasDebugMemoryFrame; AParent: TWinControl; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  Result.Parent := AParent;
  Result.Width := MulDiv(cButtonWidth, AFrame.CurrentPPI, 96);
  Result.Caption := ACaption;
  Result.OnClick := AClick;
end;

/// <summary>Umbrechende Beschriftung unten in AFrame; größeres ATop liegt weiter unten.</summary>
function AddBottomLabel(AFrame: TAtlasDebugMemoryFrame; ATop: Integer; const ACaption: string): TLabel;
begin
  Result := TAtlasWrapLabel.Create(AFrame);
  Result.Top := ATop;
  Result.Align := alBottom;
  Result.Parent := AFrame;
  Result.AlignWithMargins := True;
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
end;

/// <summary>Leiste oben: Wahl der Reihe links, Knöpfe rechts.</summary>
procedure CreateTopBar(AFrame: TAtlasDebugMemoryFrame);
var
  mBar: TAtlasToolRow;
begin
  // Umbrechende Leiste (#858): schmal stehen die Knöpfe unter der Wahl der Reihe.
  mBar := TAtlasToolRow.Create(AFrame);
  mBar.RowHeight := cBarHeight;
  mBar.Height := MulDiv(cBarHeight, AFrame.CurrentPPI, 96);
  mBar.Align := alTop;
  mBar.Parent := AFrame;
  AFrame.FControls.Clear := AddButton(AFrame, mBar, TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryClear),
    AFrame.ClearClick);
  AFrame.FControls.CopyCsv := AddButton(AFrame, mBar, TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryCopyCsv),
    AFrame.CopyCsvClick);
  AFrame.FControls.Mark := AddButton(AFrame, mBar, TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryMark),
    AFrame.MarkClick);
  AFrame.FControls.SeriesBox := TComboBox.Create(AFrame);
  AFrame.FControls.SeriesBox.Parent := mBar;
  AFrame.FControls.SeriesBox.Style := csDropDownList;
  AFrame.FControls.SeriesBox.Width := MulDiv(cSeriesWidth, AFrame.CurrentPPI, 96);
  AFrame.FControls.SeriesBox.OnChange := AFrame.SeriesChange;
  mBar.SetItems(TArray<TControl>.Create(AFrame.FControls.SeriesBox), TArray<TControl>.Create(AFrame.FControls.Mark,
    AFrame.FControls.CopyCsv, AFrame.FControls.Clear), TArray<Integer>.Create(cSeriesWidth, cButtonWidth,
    cButtonWidth, cButtonWidth));
end;

/// <summary>Bereich „Objekte zählen“ samt Trennleiste, zunächst verborgen.</summary>
procedure CreateObjectCount(AFrame: TAtlasDebugMemoryFrame);
begin
  AFrame.FControls.ObjectCount := TAtlasDebugObjectCountPanel.Create(AFrame);
  AFrame.FControls.ObjectCount.Visible := False;
  AFrame.FControls.ObjectCount.Top := cOrderObjectCount;
  AFrame.FControls.ObjectCount.Height := MulDiv(cObjectCountHeight, AFrame.CurrentPPI, 96);
  AFrame.FControls.ObjectCount.Align := alBottom;
  AFrame.FControls.ObjectCount.Parent := AFrame;
  AFrame.FControls.ObjectCountSplitter := TSplitter.Create(AFrame);
  AFrame.FControls.ObjectCountSplitter.Visible := False;
  AFrame.FControls.ObjectCountSplitter.Top := cOrderSplitter;
  AFrame.FControls.ObjectCountSplitter.Align := alBottom;
  AFrame.FControls.ObjectCountSplitter.Parent := AFrame;
end;

/// <summary>Leiste anpassen (#3546): Leiste oben, Hinweis- und Standzeilen unten; der Weg zurück auf dem
/// Diagramm.</summary>
procedure CustomizeMemoryBar(AFrame: TAtlasDebugMemoryFrame; AHint: TLabel);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'debugger.memory');
  mBars.Add('series', TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemorySeriesCaption),
    [AFrame.FControls.SeriesBox]);
  mBars.EndGroup;
  mBars.AddControl('mark', AFrame.FControls.Mark);
  mBars.AddControl('copyCsv', AFrame.FControls.CopyCsv);
  mBars.AddControl('clear', AFrame.FControls.Clear);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine),
    [AFrame.FControls.NowLabel, AFrame.FControls.RangeLabel]);
  mBars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [AHint]);
  mBars.AddBars([AFrame.FControls.SeriesBox.Parent]);
  mBars.AttachMenu(AFrame.FControls.Chart);
  mBars.AttachMenu(AHint);
  mBars.Load;
end;

{ TAtlasDebugMemoryFrame }

constructor TAtlasDebugMemoryFrame.Create(AOwner: TComponent);
var
  mHint: TLabel;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FMeasuring := True;
  CreateTopBar(Self);
  mHint := AddBottomLabel(Self, cOrderHint, TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryRangeHint));
  TAtlasUiTheme.UseFontColor(mHint, clGrayText);
  FControls.RangeLabel := AddBottomLabel(Self, cOrderRange, '');
  FControls.NowLabel := AddBottomLabel(Self, cOrderNow, '');
  CreateObjectCount(Self);
  FControls.Chart := TAtlasDebugMemoryChart.Create(Self);
  FControls.Chart.Parent := Self;
  FControls.Chart.Align := alClient;
  FControls.Chart.AlignWithMargins := True;
  FControls.Chart.EmptyText := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryEmpty);
  FControls.Chart.OnSelection := ChartSelection;
  UpdateLabels;
  CustomizeMemoryBar(Self, mHint);
end;

procedure TAtlasDebugMemoryFrame.DebugChanged;
begin
  FControls.ObjectCount.Debug := Debug;
  FControls.Chart.Debug := Debug;
end;

procedure TAtlasDebugMemoryFrame.CreateWnd;
begin
  inherited CreateWnd;
  // TComboBox.Items braucht ein Fenster.
  FillSeries;
end;

procedure TAtlasDebugMemoryFrame.FillSeries;
var
  mSeries: TAtlasMemorySeries;
begin
  if not FControls.SeriesBox.HandleAllocated then
  begin
    if not HandleAllocated then
    begin
      Exit;
    end;
    FControls.SeriesBox.HandleNeeded;
  end;
  if FControls.SeriesBox.Items.Count > 0 then
  begin
    Exit;
  end;
  FControls.SeriesBox.Items.BeginUpdate;
  try
    for mSeries := Low(TAtlasMemorySeries) to High(TAtlasMemorySeries) do
    begin
      FControls.SeriesBox.Items.Add(TAtlasMemoryTexts.SeriesName(mSeries));
    end;
  finally
    FControls.SeriesBox.Items.EndUpdate;
  end;
  FControls.SeriesBox.ItemIndex := Ord(FControls.Chart.Series);
end;

procedure TAtlasDebugMemoryFrame.UpdateLabels;
var
  mHas: Boolean;
begin
  mHas := (FTimeline <> nil) and (FTimeline.Count > 0);
  if mHas then
  begin
    FControls.NowLabel.Caption := TAtlasMemoryTexts.NowText(Debug, FTimeline[FTimeline.Count - 1].Values);
  end
  else
  begin
    FControls.NowLabel.Caption := '';
  end;
  FControls.RangeLabel.Caption := '';
  if mHas and FControls.Chart.HasSelection then
  begin
    FControls.RangeLabel.Caption := TAtlasMemoryTexts.RangeText(Debug,
      FTimeline.Growth(FControls.Chart.SelectionFromMs,
      FControls.Chart.SelectionToMs));
  end;
  FControls.CopyCsv.Enabled := mHas;
  FControls.Clear.Enabled := mHas;
  FControls.Mark.Enabled := mHas and FMeasuring;
end;

procedure TAtlasDebugMemoryFrame.SeriesChange(Sender: TObject);
begin
  if FControls.SeriesBox.ItemIndex >= 0 then
  begin
    FControls.Chart.Series := TAtlasMemorySeries(FControls.SeriesBox.ItemIndex);
  end;
end;

procedure TAtlasDebugMemoryFrame.MarkClick(Sender: TObject);
begin
  if Assigned(FEvents.Mark) then
  begin
    FEvents.Mark();
  end;
end;

procedure TAtlasDebugMemoryFrame.CopyCsvClick(Sender: TObject);
begin
  if Assigned(FEvents.CopyCsv) then
  begin
    FEvents.CopyCsv();
  end;
end;

procedure TAtlasDebugMemoryFrame.ClearClick(Sender: TObject);
begin
  FControls.Chart.ClearSelection;
  if Assigned(FEvents.Clear) then
  begin
    FEvents.Clear();
  end;
end;

procedure TAtlasDebugMemoryFrame.ChartSelection(Sender: TObject);
begin
  UpdateLabels;
end;

procedure TAtlasDebugMemoryFrame.SetMeasuring(AValue: Boolean);
begin
  if AValue <> FMeasuring then
  begin
    FMeasuring := AValue;
    UpdateLabels;
  end;
end;

procedure TAtlasDebugMemoryFrame.SetTimeline(ATimeline: IAtlasMemoryTimeline);
begin
  FTimeline := ATimeline;
  FControls.Chart.Timeline := ATimeline;
  Refresh;
end;

procedure TAtlasDebugMemoryFrame.Refresh;
begin
  FControls.Chart.Invalidate;
  UpdateLabels;
end;

procedure TAtlasDebugMemoryFrame.ShowObjectCount(AVisible: Boolean);
begin
  if FControls.ObjectCount.Visible = AVisible then
  begin
    Exit;
  end;
  // Ganz nach unten (unter die Beschriftungen), die Trennleiste direkt darüber. Height statt
  // ClientHeight: Das holt das Fenster und scheitert, solange der Frame noch keinen Parent hat.
  FControls.ObjectCount.Top := Height + cOrderObjectCount;
  FControls.ObjectCount.Visible := AVisible;
  FControls.ObjectCountSplitter.Top := FControls.ObjectCount.Top - 1;
  FControls.ObjectCountSplitter.Visible := AVisible;
end;

end.
