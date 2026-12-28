/// <summary>Reiter „Stabilität“ im Fenster „Atlas-Diagnose“ (#4016): zeigt das Stabilitätsbuch je Tag und je
/// Version.</summary>
/// <remarks>
/// Verbindet das Modell (TAtlasStabilityModel: Filter, gewählter Tag, Zustand) mit den Steuerelementen
/// (TAtlasStabilityPanes), reine VCL. Gelesen und geleert wird das Buch über Actions: Beides läuft im Hintergrund, die
/// Antwort kommt mit SetContent. Beim Wechsel auf den Reiter wird neu gelesen; bis zur ersten Antwort steht dort
/// „Stabilitätsbuch wird gelesen …“, danach bleibt der alte Stand bis zum neuen stehen.
/// Tasten in den Ereignissen: Enter kopiert die Einzelheiten, Strg+C die Zeile; ein Doppelklick auf einen Hänger zeigt
/// ihn im Reiter „Hänger“.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityPage;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Plugin.Diagnostics.StabilityModel,
  Atlas.Text.Stability.Contract,
  Atlas.Text.TestSeam,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityPanes;

type
  /// <summary>Was der Reiter auslöst; nicht Zugewiesenes tut nichts.</summary>
  TAtlasStabilityActions = record
    /// <summary>Buch lesen; die Antwort kommt mit SetContent.</summary>
    Reload: TProc;
    /// <summary>Alle Ereignisse löschen (schon bestätigt); die Antwort kommt mit SetContent.</summary>
    Clear: TProc;
    /// <summary>Text in die Zwischenablage; False, wenn es nicht ging.</summary>
    CopyText: TFunc<string, Boolean>;
    /// <summary>Hänger im Reiter „Hänger“ zeigen.</summary>
    ShowHang: TProc<TStabilityEvent>;
  end;

  /// <summary>Seite des Reiters „Stabilität“.</summary>
  TAtlasStabilityPage = class(TPanel)
  private
    FModel: TAtlasStabilityModel;
    FPanes: TAtlasStabilityPanes;
    FActions: TAtlasStabilityActions;
    FConfirm: TFunc<string, Boolean>;
    FRecording: Boolean;
    /// <summary>Reiter gewählt (SetActive).</summary>
    FActive: Boolean;
    /// <summary>Meldung zur letzten Aktion (ShowNotice).</summary>
    FNotice: string;
    /// <summary>Tag und Ereignisse, die die Tabelle gerade zeigt; das Modell kann schon weiter sein.</summary>
    FShownDay: TDateTime;
    FShownEvents: TArray<TStabilityEvent>;
    /// <summary>Verbindet die Steuerelemente mit den Methoden unten.</summary>
    procedure Wire;
    /// <summary>Auswahl in der Filterzeile geändert.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>Knopf „Bericht kopieren“.</summary>
    procedure CopyReportClick(Sender: TObject);
    /// <summary>Knopf „Verlauf leeren …“: fragt und leert.</summary>
    procedure ClearClick(Sender: TObject);
    /// <summary>Strg+C in einer der Tabellen: kopiert die gewählte Zeile.</summary>
    procedure RowCopy(Sender: TObject);
    /// <summary>Enter in den Ereignissen: kopiert die Einzelheiten.</summary>
    procedure EventDetails(Sender: TObject);
    /// <summary>Doppelklick auf ein Ereignis: zeigt einen Hänger im Reiter „Hänger“.</summary>
    procedure EventOpen(Sender: TObject);
    /// <summary>Klick auf einen Tagesbalken.</summary>
    procedure DaySelected(AIndex: Integer);
    /// <summary>Kopiert AText und meldet es.</summary>
    procedure CopyText(const AText: string);
    /// <summary>Gewähltes Ereignis; False ohne.</summary>
    function SelectedEvent(out AEvent: TStabilityEvent): Boolean;
    /// <summary>Zeigt den ganzen Stand des Modells.</summary>
    procedure ShowModel;
    /// <summary>Zeigt die Kennzahlen je Version; gewählt bleibt dieselbe Version, sonst die neueste.</summary>
    procedure ShowVersions;
    /// <summary>Zeigt Balken und Ereignisse zum gewählten Tag; gewählt bleibt dasselbe Ereignis, ein anderer Tag
    /// beginnt oben.</summary>
    procedure ShowDay;
  public
    /// <summary>Seite im Zustand „lädt“, bis der erste Stand kommt.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Gibt zuerst die Steuerelemente frei, denn sie rufen bis zuletzt in die Seite.</summary>
    destructor Destroy; override;
    /// <summary>Gelesener Stand des Buchs.</summary>
    procedure SetContent(const AContent: TAtlasStabilityContent);
    /// <summary>Schreibt Atlas mit (diagnostics.stabilityLog)? Wenn nicht, sagt es die Meldungszeile.</summary>
    procedure SetRecording(ARecording: Boolean);
    /// <summary>Reiter gewählt oder verlassen; beim Wählen wird neu gelesen und der Zeitraum bekommt den Fokus.
    /// </summary>
    procedure SetActive(AActive: Boolean);
    /// <summary>Kurze Meldung zur letzten Aktion; bleibt bis zur nächsten.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Setzt die Farben aller Teile.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Was der Reiter auslöst.</summary>
    property Actions: TAtlasStabilityActions read FActions write FActions;
    /// <summary>Antwort auf die Rückfrage vor dem Leeren (Tests); ohne Zuweisung fragt ein Meldungsfenster.</summary>
    [TestSeam]
    property Confirm: TFunc<string, Boolean> read FConfirm write FConfirm;
    /// <summary>Filter, gewählter Tag und Zustand.</summary>
    property Model: TAtlasStabilityModel read FModel;
    /// <summary>Steuerelemente und ihre Anordnung.</summary>
    property Panes: TAtlasStabilityPanes read FPanes;
  end;

implementation

uses
  Vcl.Controls,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Platform.Diagnostics.Grid,
  Atlas.IDE.Base.Platform.Diagnostics.KeyGrid,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityRows;

/// <summary>Zeile, in der AEvent in AEvents steht; -1 ohne.</summary>
function IndexOfEvent(const AEvents: TArray<TStabilityEvent>; const AEvent: TStabilityEvent): Integer;
begin
  Result := High(AEvents);
  while (Result >= 0) and not ((AEvents[Result].TimeUtc = AEvent.TimeUtc) and
    (AEvents[Result].Kind = AEvent.Kind) and (AEvents[Result].Detail = AEvent.Detail)) do
  begin
    Dec(Result);
  end;
end;

{ TAtlasStabilityPage }

constructor TAtlasStabilityPage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  ParentBackground := True;
  FRecording := True;
  FModel := TAtlasStabilityModel.Create;
  FPanes := TAtlasStabilityPanes.Create(Self);
  FPanes.Parent := Self;
  FPanes.Align := alClient;
  Wire;
  ShowModel;
end;

destructor TAtlasStabilityPage.Destroy;
begin
  // Zuerst die Steuerelemente: Sie rufen bis zuletzt in diese Seite.
  FreeAndNil(FPanes);
  FModel.Free;
  inherited;
end;

procedure TAtlasStabilityPage.Wire;
var
  mParts: TAtlasStabilityParts;
begin
  mParts := FPanes.Parts;
  mParts.CopyReport.OnClick := CopyReportClick;
  mParts.ClearBook.OnClick := ClearClick;
  mParts.Filter.OnChange := FilterChange;
  mParts.Bars.OnSelectDay := DaySelected;
  mParts.Versions.OnCopyKey := RowCopy;
  mParts.Events.OnCopyKey := RowCopy;
  mParts.Events.OnEnterKey := EventDetails;
  mParts.Events.OnOpen := EventOpen;
end;

procedure TAtlasStabilityPage.ShowModel;
var
  mFilled: Boolean;
  mParts: TAtlasStabilityParts;
begin
  mFilled := FModel.State = TAtlasStabilityState.Filled;
  mParts := FPanes.Parts;
  mParts.CopyReport.Enabled := mFilled;
  mParts.ClearBook.Enabled := (FModel.State <> TAtlasStabilityState.Loading) and (FModel.Content.SizeBytes > 0);
  mParts.Status.Caption := TAtlasStabilityView.Status(FModel.Content, FModel.Shown, FModel.Filter.Days);
  ShowVersions;
  ShowDay;
  FPanes.ShowNote(FModel.Note(FNotice, FRecording));
  FPanes.ShowEmpty(not mFilled, FModel.EmptyText);
  // Erst jetzt steht die Höhe der Tabelle fest: Viele Versionen verdeckten sonst die gewählte neueste ganz unten.
  mParts.Versions.RevealRow(mParts.Versions.Selected);
end;

procedure TAtlasStabilityPage.ShowVersions;
var
  mGrid: TAtlasKeyGrid;
  mIndex, mSelect: Integer;
  mKept: string;
begin
  mGrid := FPanes.Parts.Versions;
  mKept := '';
  if (mGrid.Selected >= 0) and (mGrid.Selected <= High(mGrid.Rows)) then
  begin
    mKept := mGrid.Rows[mGrid.Selected].Cells[0];
  end;
  mGrid.SetRows(TAtlasStabilityGridRows.Versions(FModel.Versions));
  mSelect := High(mGrid.Rows);
  for mIndex := 0 to High(mGrid.Rows) do
  begin
    if mGrid.Rows[mIndex].Cells[0] = mKept then
    begin
      mSelect := mIndex;
    end;
  end;
  mGrid.SelectRow(mSelect);
end;

procedure TAtlasStabilityPage.ShowDay;
var
  mKept: TStabilityEvent;
  mParts: TAtlasStabilityParts;
  mSelect: Integer;
begin
  mParts := FPanes.Parts;
  mSelect := -1;
  if SelectedEvent(mKept) then
  begin
    mSelect := IndexOfEvent(FModel.DayEvents, mKept);
  end;
  mParts.Bars.SetDays(FModel.Days, FModel.DayIndex);
  mParts.EventsTitle.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityEventsOn,
    [TAtlasStabilityView.DayText(FModel.SelectedDay)]);
  mParts.Events.SetRows(TAtlasStabilityGridRows.Events(FModel.DayEvents, FModel.Content.UtcOffset));
  mParts.Events.SelectRow(mSelect);
  if FModel.SelectedDay <> FShownDay then
  begin
    TAtlasBoxWheel.ToTop(mParts.Events);
  end;
  FShownDay := FModel.SelectedDay;
  FShownEvents := FModel.DayEvents;
end;

procedure TAtlasStabilityPage.SetContent(const AContent: TAtlasStabilityContent);
begin
  FModel.Load(AContent);
  FPanes.Parts.Filter.SetVersions(FModel.VersionNames, FModel.Filter.Version);
  ShowModel;
end;

procedure TAtlasStabilityPage.SetRecording(ARecording: Boolean);
begin
  FRecording := ARecording;
  FPanes.ShowNote(FModel.Note(FNotice, FRecording));
end;

procedure TAtlasStabilityPage.SetActive(AActive: Boolean);
var
  mPeriod: TWinControl;
begin
  if AActive = FActive then
  begin
    Exit;
  end;
  FActive := AActive;
  if FActive then
  begin
    ShowNotice('');
    TAtlasCalls.Call(FActions.Reload);
    mPeriod := FPanes.Parts.Filter.Boxes[TAtlasStabilityChoice.Period];
    if TAtlasControls.CanFocusNow(mPeriod) then
    begin
      mPeriod.SetFocus;
    end;
  end;
end;

procedure TAtlasStabilityPage.ShowNotice(const AText: string);
begin
  FNotice := AText;
  FPanes.ShowNote(FModel.Note(FNotice, FRecording));
end;

procedure TAtlasStabilityPage.SetColors(const AColors: TAtlasColors);
begin
  FPanes.SetColors(AColors);
end;

procedure TAtlasStabilityPage.FilterChange(Sender: TObject);
var
  mFilter: TAtlasStabilityFilterBar;
begin
  mFilter := FPanes.Parts.Filter;
  FNotice := '';
  FModel.SetPeriod(mFilter.Days);
  FModel.SetVersion(mFilter.Version);
  FModel.SetKinds(mFilter.Kinds);
  ShowModel;
end;

procedure TAtlasStabilityPage.DaySelected(AIndex: Integer);
begin
  FModel.SelectDay(AIndex);
  FPanes.Parts.Events.SelectRow(-1);
  ShowDay;
  ShowNotice('');
end;

procedure TAtlasStabilityPage.CopyText(const AText: string);
begin
  if Assigned(FActions.CopyText) and FActions.CopyText(AText) then
  begin
    ShowNotice(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticCopied));
  end;
end;

procedure TAtlasStabilityPage.CopyReportClick(Sender: TObject);
begin
  CopyText(FModel.Report);
end;

procedure TAtlasStabilityPage.ClearClick(Sender: TObject);
begin
  if TAtlasDialog.Confirmed(FConfirm, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityClearAsk)) then
  begin
    ShowNotice('');
    TAtlasCalls.Call(FActions.Clear);
  end;
end;

procedure TAtlasStabilityPage.RowCopy(Sender: TObject);
var
  mGrid: TAtlasKeyGrid;
begin
  mGrid := Sender as TAtlasKeyGrid;
  CopyText(mGrid.RowText(mGrid.Selected));
end;

function TAtlasStabilityPage.SelectedEvent(out AEvent: TStabilityEvent): Boolean;
var
  mIndex: Integer;
begin
  AEvent := Default(TStabilityEvent);
  mIndex := FPanes.Parts.Events.Selected;
  Result := (mIndex >= 0) and (mIndex <= High(FShownEvents));
  if Result then
  begin
    AEvent := FShownEvents[mIndex];
  end;
end;

procedure TAtlasStabilityPage.EventDetails(Sender: TObject);
var
  mEvent: TStabilityEvent;
begin
  if SelectedEvent(mEvent) then
  begin
    CopyText(TAtlasStabilityView.Details(mEvent, FModel.Content.UtcOffset));
  end;
end;

procedure TAtlasStabilityPage.EventOpen(Sender: TObject);
var
  mEvent: TStabilityEvent;
begin
  if SelectedEvent(mEvent) and (mEvent.Kind = TStabilityKind.Hang) and Assigned(FActions.ShowHang) then
  begin
    FActions.ShowHang(mEvent);
  end;
end;

end.
