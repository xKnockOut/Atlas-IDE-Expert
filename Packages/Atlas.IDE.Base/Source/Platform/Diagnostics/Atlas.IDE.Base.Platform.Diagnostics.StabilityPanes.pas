/// <summary>Aufbau des Reiters „Stabilität“ (#4016): Befehle, Filter, Meldung, Tagesbalken, beide Tabellen und ihre
/// Höhen.</summary>
/// <remarks>
/// Von oben: Befehlszeile und Filterzeile (brechen um), Meldungszeile, Tagesbalken, Überschrift und Tabelle je
/// Version, Statuszeile, Tastenzeile; darunter der Teiler und die Ereignisse des gewählten Tages. Ohne Ereignisse
/// steht statt Balken und Tabellen ein Leertext. Der Inhalt ist mindestens 300 × 380 groß und so hoch, dass neben den
/// umgebrochenen Zeilen jeder Teil seine Mindesthöhe hat; darunter rollt er (TAtlasStabilityLayout.Body). Wie viel
/// Höhe Balken und Ereignisse bekommen, rechnet TAtlasStabilityLayout.Split; eine gezogene Höhe der Ereignisse kehrt
/// zurück, sobald wieder Platz ist. Was die Teile zeigen und auslösen, setzt TAtlasStabilityPage.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityPanes;

interface

uses
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Diagnostics.StabilityLayout,
  Atlas.Plugin.Diagnostics.StabilityModel,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Platform.Diagnostics.Grid,
  Atlas.IDE.Base.Platform.Diagnostics.KeyGrid,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityBars,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter;

type
  /// <summary>Steuerelemente des Reiters.</summary>
  TAtlasStabilityParts = record
    /// <summary>Befehlszeile, bricht um.</summary>
    Commands: TFlowPanel;
    /// <summary>„Bericht kopieren“.</summary>
    CopyReport: TButton;
    /// <summary>„Verlauf leeren …“.</summary>
    ClearBook: TButton;
    /// <summary>Zeitraum, Version und Ereignisart.</summary>
    Filter: TAtlasStabilityFilterBar;
    /// <summary>Meldungszeile; ohne Meldung verborgen.</summary>
    Note: TAtlasNoteLabel;
    /// <summary>Balken je Tag.</summary>
    Bars: TAtlasStabilityBars;
    /// <summary>Überschrift der Tabelle je Version.</summary>
    VersionsTitle: TLabel;
    /// <summary>Kennzahlen je Version.</summary>
    Versions: TAtlasKeyGrid;
    /// <summary>Statuszeile: Zahl der Ereignisse und Versionen, Zeitraum, Größe und Zeit des Lesens.</summary>
    Status: TAtlasStatusLabel;
    /// <summary>Tastenzeile.</summary>
    Keys: TAtlasWrapLabel;
    /// <summary>Text anstelle von Balken und Tabellen.</summary>
    Empty: TAtlasEmptyNote;
    /// <summary>Teiler zwischen Übersicht und Ereignissen.</summary>
    Splitter: TSplitter;
    /// <summary>Überschrift der Ereignisse mit dem gewählten Tag.</summary>
    EventsTitle: TLabel;
    /// <summary>Ereignisse des gewählten Tages.</summary>
    Events: TAtlasKeyGrid;
  end;

  /// <summary>Rollfläche mit allen Steuerelementen des Reiters.</summary>
  TAtlasStabilityPanes = class(TScrollBox)
  private
    FParts: TAtlasStabilityParts;
    FBody: TPanel;
    /// <summary>Teil über dem Teiler: Zeilen, Balken und Tabelle je Version.</summary>
    FUpper: TPanel;
    FLower: TPanel;
    /// <summary>Zuletzt gezogene Höhe der Ereignisse (96 dpi); 0 = nie gezogen.</summary>
    FDragged: Integer;
    /// <summary>Arrange läuft; die Höhen, die es setzt, sollen es nicht erneut auslösen.</summary>
    FArranging: Boolean;
    FWheel: TAtlasBoxWheel;
    /// <summary>Randlose Fläche in AParent.</summary>
    function NewPanel(AParent: TWinControl): TPanel;
    /// <summary>Befehlsknopf AId in der Befehlszeile.</summary>
    function NewButton(AId: TAtlasDiagnosticsTextId): TButton;
    /// <summary>Überschrift einer Tabelle in AParent.</summary>
    function NewTitle(AParent: TWinControl): TLabel;
    /// <summary>Tabelle mit Tasten in AParent, füllt den freien Platz.</summary>
    function NewGrid(AParent: TWinControl; AEmpty: TAtlasDiagnosticsTextId): TAtlasKeyGrid;
    /// <summary>Befehls-, Filter- und Meldungszeile.</summary>
    procedure BuildHead;
    /// <summary>Tagesbalken, Tabelle je Version, Status- und Tastenzeile, Leertext.</summary>
    procedure BuildOverview;
    /// <summary>Teiler und Ereignisse des gewählten Tages.</summary>
    procedure BuildEvents;
    /// <summary>Eine Fließzeile ist umgebrochen: Höhen neu verteilen.</summary>
    procedure RowResize(Sender: TObject);
    /// <summary>Teiler gezogen: Höhe merken.</summary>
    procedure SplitterMoved(Sender: TObject);
    /// <summary>Höhe der Zeilen über dem Teiler, die ihre Höhe selbst bestimmen, und der Ränder des Balkens.</summary>
    function FixedHeight: Integer;
    /// <summary>Platz für die Teile bei der aktuellen Größe des Inhalts.</summary>
    function Space: TAtlasStabilitySpace;
    /// <summary>Höhe, die der Inhalt bei der aktuellen Breite braucht; mit Leertext 0.</summary>
    function NeededHeight: Integer;
    /// <summary>Setzt die Größe des Inhalts.</summary>
    procedure PlaceBody;
    /// <summary>Reihenfolge der oberen Zeilen festlegen: Die VCL ordnet alTop nach der Lage, und eine wieder gezeigte
    /// Zeile trägt noch ihre alte.</summary>
    procedure OrderRows;
  protected
    /// <summary>Verteilt die Höhe bei jeder neuen Größe.</summary>
    procedure Resize; override;
    /// <summary>Rollt den ganzen Inhalt, sobald die Tabelle mit dem Fokus nicht weiter kann.</summary>
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    /// <summary>Baut alle Teile auf und zeigt den Leertext, noch ohne Text.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Verteilt die Höhe neu, etwa nach neuen Zeilen in der Tabelle je Version.</summary>
    procedure Arrange;
    /// <summary>Bei AEmpty steht der Leertext AText an der Stelle von Balken und Tabellen.</summary>
    procedure ShowEmpty(AEmpty: Boolean; const AText: string);
    /// <summary>Meldungszeile zeigen; ohne Text verschwindet sie.</summary>
    procedure ShowNote(const ANote: TAtlasStabilityNote);
    /// <summary>Setzt die Farben von Balken und Tabellen.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Steuerelemente des Reiters.</summary>
    property Parts: TAtlasStabilityParts read FParts;
    /// <summary>Teil unter dem Teiler: Überschrift und Tabelle der Ereignisse.</summary>
    property Lower: TPanel read FLower;
    /// <summary>Inhalt, der bei zu wenig Platz rollt.</summary>
    property Body: TPanel read FBody;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.SplitPane,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityRows;

const
  // Bei 96 dpi: Befehlsknöpfe so breit wie ihr längerer Text (deutsch) plus 32.
  cButtonWidth = 120;
  cButtonHeight = 24;
  // Teiler: kleinste Höhe der Ereignisse und Dicke.
  cSplitterSize = 4;
  // Eine neue Breite ändert den Umbruch und damit den Bedarf, ein Rollbalken wieder die Breite: höchstens so oft neu.
  cBodyPasses = 3;
  // Abstand der vorläufigen Lagen in OrderRows; größer als jeder Rand.
  cRowStep = 16;
  // Zeile beim Rollen mit dem Mausrad, so hoch wie eine Zeile der Tabellen.
  cWheelLine = 20;

{ TAtlasStabilityPanes }

constructor TAtlasStabilityPanes.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BorderStyle := bsNone;
  FBody := NewPanel(Self);
  // Der obere Teil zuerst: In dieser Folge springt auch die Tabulatortaste.
  FUpper := NewPanel(FBody);
  FUpper.Align := alClient;
  FLower := NewPanel(FBody);
  BuildHead;
  BuildOverview;
  BuildEvents;
  OrderRows;
  ShowEmpty(True, '');
end;

function TAtlasStabilityPanes.NewPanel(AParent: TWinControl): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := AParent;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.ParentBackground := True;
end;

function TAtlasStabilityPanes.NewButton(AId: TAtlasDiagnosticsTextId): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := FParts.Commands;
  Result.AlignWithMargins := True;
  Result.Width := Result.ScaleValue(cButtonWidth);
  Result.Height := Result.ScaleValue(cButtonHeight);
  Result.Caption := TAtlasDiagnosticsStrings.Text(AId);
end;

function TAtlasStabilityPanes.NewTitle(AParent: TWinControl): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := AParent;
  Result.Align := alTop;
  Result.AlignWithMargins := True;
  Result.ShowAccelChar := False;
  Result.EllipsisPosition := epEndEllipsis;
end;

function TAtlasStabilityPanes.NewGrid(AParent: TWinControl; AEmpty: TAtlasDiagnosticsTextId): TAtlasKeyGrid;
begin
  Result := TAtlasKeyGrid.Create(Self);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.EmptyText := TAtlasDiagnosticsStrings.Text(AEmpty);
end;

procedure TAtlasStabilityPanes.BuildHead;
begin
  FParts.Commands := TFlowPanel.Create(Self);
  FParts.Commands.Parent := FUpper;
  FParts.Commands.Align := alTop;
  FParts.Commands.BevelOuter := bvNone;
  FParts.Commands.ShowCaption := False;
  FParts.Commands.ParentBackground := True;
  FParts.Commands.AutoWrap := True;
  FParts.Commands.AutoSize := True;
  FParts.Commands.OnResize := RowResize;
  FParts.CopyReport := NewButton(TAtlasDiagnosticsTextId.DiagnosticCopy);
  FParts.ClearBook := NewButton(TAtlasDiagnosticsTextId.StabilityClear);
  FParts.Filter := TAtlasStabilityFilterBar.Create(Self);
  FParts.Filter.Parent := FUpper;
  FParts.Filter.Align := alTop;
  FParts.Filter.OnResize := RowResize;
  // Einzeilig und am Ende gekürzt; der Hinweis zeigt den ganzen Text.
  FParts.Note := TAtlasNoteLabel.Create(Self);
  FParts.Note.Parent := FUpper;
  FParts.Note.Align := alTop;
  FParts.Note.AlignWithMargins := True;
  FParts.Note.ShowAccelChar := False;
  FParts.Note.WordWrap := False;
  FParts.Note.EllipsisPosition := epEndEllipsis;
  FParts.Note.ShowHint := True;
  FParts.Note.Visible := False;
end;

procedure TAtlasStabilityPanes.BuildOverview;
begin
  FParts.Bars := TAtlasStabilityBars.Create(Self);
  FParts.Bars.Parent := FUpper;
  FParts.Bars.Height := FParts.Bars.ScaleValue(TAtlasStabilityLayout.cBars);
  FParts.Bars.Align := alTop;
  FParts.Bars.AlignWithMargins := True;
  FParts.VersionsTitle := NewTitle(FUpper);
  FParts.VersionsTitle.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityPerVersion);
  FParts.VersionsTitle.Hint := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityMarkerHint);
  FParts.VersionsTitle.ShowHint := True;
  FParts.Versions := NewGrid(FUpper, TAtlasDiagnosticsTextId.StabilityNoMatch);
  TAtlasStabilityGridRows.SetVersionColumns(FParts.Versions);
  // alBottom von unten nach oben: Tastenzeile, darüber die Statuszeile.
  FParts.Keys := TAtlasWrapLabel.Create(Self);
  FParts.Keys.Parent := FUpper;
  FParts.Keys.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityKeys);
  FParts.Keys.Top := FUpper.Height + cRowStep;
  FParts.Keys.Align := alBottom;
  FParts.Keys.AlignWithMargins := True;
  FParts.Status := TAtlasStatusLabel.Create(Self);
  FParts.Status.ShowFull := True;
  FParts.Status.Parent := FUpper;
  FParts.Empty := TAtlasEmptyNote.Create(Self);
  FParts.Empty.Parent := FUpper;
  FParts.Empty.List := FParts.Versions;
end;

procedure TAtlasStabilityPanes.BuildEvents;
begin
  FLower.Height := FLower.ScaleValue(TAtlasStabilityLayout.cMinEvents);
  FLower.Align := alBottom;
  FParts.Splitter := TAtlasSplitPane.Place(Self, FBody, FLower, alBottom, TAtlasStabilityLayout.cMinEvents,
    cSplitterSize);
  FParts.Splitter.OnMoved := SplitterMoved;
  FParts.EventsTitle := NewTitle(FLower);
  FParts.Events := NewGrid(FLower, TAtlasDiagnosticsTextId.StabilityDayEmpty);
  TAtlasStabilityGridRows.SetEventColumns(FParts.Events);
end;

procedure TAtlasStabilityPanes.OrderRows;
var
  mRow: TControl;
  mTop: Integer;
begin
  mTop := 0;
  FUpper.DisableAlign;
  try
    for mRow in TArray<TControl>.Create(FParts.Commands, FParts.Filter, FParts.Note, FParts.Bars,
      FParts.VersionsTitle) do
    begin
      mRow.Top := mTop;
      Inc(mTop, mRow.Height + ScaleValue(cRowStep));
    end;
  finally
    FUpper.EnableAlign;
  end;
end;

procedure TAtlasStabilityPanes.ShowEmpty(AEmpty: Boolean; const AText: string);
var
  mPart: TControl;
begin
  FParts.Empty.Caption := AText;
  if AEmpty <> FParts.Empty.Visible then
  begin
    FBody.DisableAlign;
    FUpper.DisableAlign;
    try
      for mPart in TArray<TControl>.Create(FParts.Bars, FParts.VersionsTitle, FParts.Status, FParts.Keys,
        FParts.Splitter, FLower) do
      begin
        mPart.Visible := not AEmpty;
      end;
      FParts.Empty.ShowIf(AEmpty);
      // Der Teiler gehört über die Ereignisse, gleich wie hoch sie inzwischen sind.
      FParts.Splitter.Top := FLower.Top - FParts.Splitter.Height;
      OrderRows;
    finally
      FUpper.EnableAlign;
      FBody.EnableAlign;
    end;
  end;
  Arrange;
end;

procedure TAtlasStabilityPanes.ShowNote(const ANote: TAtlasStabilityNote);
begin
  FParts.Note.ShowNote(ANote.Text, ANote.Kind);
  FParts.Note.Hint := ANote.Text;
  if FParts.Note.Visible <> (ANote.Text <> '') then
  begin
    FUpper.DisableAlign;
    try
      FParts.Note.Visible := ANote.Text <> '';
      OrderRows;
    finally
      FUpper.EnableAlign;
    end;
    Arrange;
  end;
end;

procedure TAtlasStabilityPanes.SetColors(const AColors: TAtlasColors);
begin
  FParts.Bars.SetColors(AColors);
  FParts.Versions.SetColors(AColors);
  FParts.Events.SetColors(AColors);
end;

function TAtlasStabilityPanes.FixedHeight: Integer;
var
  mRow: TControl;
begin
  Result := TAtlasControls.OuterHeight(FParts.Bars) - FParts.Bars.Height;
  for mRow in TArray<TControl>.Create(FParts.Commands, FParts.Filter, FParts.Note, FParts.VersionsTitle,
    FParts.Status, FParts.Keys) do
  begin
    Inc(Result, TAtlasControls.OuterHeight(mRow));
  end;
end;

function TAtlasStabilityPanes.Space: TAtlasStabilitySpace;
begin
  Result.Height := FBody.Height;
  Result.Fixed := FixedHeight;
  Result.Splitter := FParts.Splitter.Height;
  // Kopfzeile und je Version eine Zeile, dazu der Rollbalken, wenn die Spalten nicht nebeneinander passen.
  Result.Versions := FParts.Versions.Box.Height;
  if FParts.Versions.LeastWidth > FParts.Versions.Width then
  begin
    Inc(Result.Versions, FParts.Versions.ScrollBarSize);
  end;
  Result.Events := ScaleValue(FDragged);
end;

function TAtlasStabilityPanes.NeededHeight: Integer;
begin
  Result := 0;
  if FLower.Visible then
  begin
    Result := TAtlasStabilityLayout.Needed(Space, CurrentPPI);
  end;
end;

procedure TAtlasStabilityPanes.PlaceBody;
var
  mNeeded, mPass: Integer;
  mSize: TSize;
begin
  // Vom jetzigen Bedarf aus: Würde der Inhalt zwischendurch niedriger, setzte die VCL den Bildlauf zurück.
  mPass := 0;
  repeat
    Inc(mPass);
    mNeeded := NeededHeight;
    mSize := TAtlasStabilityLayout.Body(Width, Height, FParts.Versions.ScrollBarSize, mNeeded, CurrentPPI);
    FBody.SetBounds(-HorzScrollBar.Position, -VertScrollBar.Position, mSize.cx, mSize.cy);
  until (NeededHeight = mNeeded) or (mPass = cBodyPasses);
end;

procedure TAtlasStabilityPanes.Arrange;
var
  mHeights: TAtlasStabilityHeights;
begin
  // Resize kommt auch beim Auf- und Abbau; das Verteilen selbst ändert Höhen und ruft Resize erneut.
  if FArranging or (FParts.Events = nil) or (csDestroying in ComponentState) then
  begin
    Exit;
  end;
  FArranging := True;
  try
    PlaceBody;
    if FLower.Visible then
    begin
      mHeights := TAtlasStabilityLayout.Split(Space, CurrentPPI);
      FParts.Bars.Height := mHeights.Bars;
      FLower.Height := mHeights.Events;
    end;
  finally
    FArranging := False;
  end;
end;

procedure TAtlasStabilityPanes.Resize;
begin
  inherited Resize;
  Arrange;
end;

function TAtlasStabilityPanes.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos) or
    FWheel.Scroll(Self, WheelDelta, ScaleValue(cWheelLine));
end;

procedure TAtlasStabilityPanes.RowResize(Sender: TObject);
begin
  Arrange;
end;

procedure TAtlasStabilityPanes.SplitterMoved(Sender: TObject);
begin
  FDragged := MulDiv(FLower.Height, 96, CurrentPPI);
  Arrange;
end;

end.
