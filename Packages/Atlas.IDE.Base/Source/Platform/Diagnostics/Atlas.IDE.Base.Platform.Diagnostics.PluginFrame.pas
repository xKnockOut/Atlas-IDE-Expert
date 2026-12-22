/// <summary>Inhalt des Fensters „Atlas-Diagnose“: Reiter, Leiste mit Belegung und Knöpfen, Tabellen und
/// Fußzeile.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Diagnose“, reine VCL: oben die
/// Reiter Hauptthread, Hauptthread je Modul, Server, Hintergrund, Hänger,
/// Vervollständigung und Stabilität, darunter für die Reiter des Plugins die
/// Leiste mit Belegung, Schwelle und Knöpfen (TAtlasDiagnosticBar) und unten die
/// Fußzeile „Messung seit …“.
/// - Hauptthread: TAtlasMainThreadPage.
/// - Hauptthread je Modul (#3925): TAtlasModulePage mit eigener Messung, eigenem
///   Schalter und eigener Fußzeile; sie läuft auch ohne die Messung des Plugins.
/// - Server, Hintergrund, Hänger: je eine Tabelle (TAtlasTablePage); unter den
///   Hängern der Knopf „Auswerten“ (#3636, AnalyzeButton), den die Einstellung
///   diagnostics.hangAnalysis ein- und ausblendet (ShowAnalyze).
/// - Vervollständigung: der bisherige Inhalt (TAtlasTimingFrame, #479) mit
///   eigenen Knöpfen.
/// - Stabilität: das Stabilitätsbuch über Wochen (TAtlasStabilityPage, #4016),
///   ebenfalls mit eigenen Knöpfen und unabhängig von der Messung.
/// Ist die Messung des Plugins aus, zeigen ihre vier Reiter nur einen Hinweis.
/// Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine
/// Ressource verlangt; aufgebaut wird im Code.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.PluginFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.IDE.Base.Platform.Diagnostics.PluginParts,
  Atlas.IDE.Base.Platform.Diagnostics.MainThreadPage,
  Atlas.IDE.Base.Platform.Diagnostics.ModulePage,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityPage,
  Atlas.IDE.Base.Platform.Diagnostics.TimingFrame;

type
  TAtlasDiagnosticsFrame = class(TFrame)
  private
    FTabs: TAtlasDiagnosticTabs;
    FBar: TAtlasDiagnosticBar;
    FFooter: TLabel;
    FOffNote: TLabel;
    FMain: TAtlasMainThreadPage;
    FModules: TAtlasModulePage;
    FServer: TAtlasTablePage;
    FBackground: TAtlasTablePage;
    FHangs: TAtlasTablePage;
    FAnalyze: TButton;
    FCompletionPage: TPanel;
    FCompletion: TAtlasTimingFrame;
    FStability: TAtlasStabilityPage;
    FPluginOn: Boolean;
    /// <summary>Fläche des Reiters APage.</summary>
    function Page(APage: TAtlasDiagnosticPage): TPanel;
    /// <summary>Neue Beschriftung, ausgerichtet nach AAlign.</summary>
    function NewLabel(AAlign: TAlign): TLabel;
    /// <summary>ALabel ausgerichtet in den Frame setzen.</summary>
    function PlaceLabel(ALabel: TLabel; AAlign: TAlign): TLabel;
    /// <summary>Setzt die Seite APage in den Frame, zunächst verborgen.</summary>
    procedure Place(APage: TPanel);
    /// <summary>Reiter gewechselt: zeigt die passende Seite.</summary>
    procedure TabsChange(Sender: TObject);
    /// <summary>Zeigt die Seite des aktiven Reiters und die Leiste nur bei den Reitern des Plugins.</summary>
    procedure ShowPages;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Neuer Stand; AWorkers = belegte Arbeiter der Datenquellen.</summary>
    procedure SetSnapshot(const ASnapshot: TAtlasPluginSnapshot; AWorkers: Integer);
    /// <summary>Setzt die Farben aller Teile.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Messung des Plugins an (Reiter mit Tabellen) oder aus (nur Hinweis).</summary>
    procedure SetPluginTimings(AOn: Boolean);
    /// <summary>Wählt den Reiter APage und zeigt seine Seite.</summary>
    procedure SelectPage(APage: TAtlasDiagnosticPage);
    /// <summary>Knopf „Auswerten“ unter den Hängern zeigen oder ausblenden (diagnostics.hangAnalysis).</summary>
    procedure ShowAnalyze(AVisible: Boolean);
    /// <summary>Knopf „Auswerten“ sperren, solange die Auswertung läuft.</summary>
    procedure SetAnalyzeBusy(ABusy: Boolean);
    /// <summary>Hinweis nach „… ausschalten“: die Funktion und wie sie wieder angeht.</summary>
    procedure FeatureDisabled(AFeature: TAtlasFeature);
    /// <summary>Aktiver Reiter.</summary>
    function ActivePage: TAtlasDiagnosticPage;
    /// <summary>Reiterleiste.</summary>
    property Tabs: TAtlasDiagnosticTabs read FTabs;
    /// <summary>Leiste mit Belegung, Schwelle und Knöpfen.</summary>
    property Bar: TAtlasDiagnosticBar read FBar;
    /// <summary>Reiter „Hauptthread“.</summary>
    property MainThread: TAtlasMainThreadPage read FMain;
    /// <summary>Reiter „Hauptthread je Modul“.</summary>
    property Modules: TAtlasModulePage read FModules;
    /// <summary>Reiter „Server“.</summary>
    property Server: TAtlasTablePage read FServer;
    /// <summary>Reiter „Hintergrund“.</summary>
    property Background: TAtlasTablePage read FBackground;
    /// <summary>Reiter „Hänger“.</summary>
    property Hangs: TAtlasTablePage read FHangs;
    /// <summary>Knopf „Auswerten“ unter den Hängern (#3636).</summary>
    property AnalyzeButton: TButton read FAnalyze;
    /// <summary>Reiter „Vervollständigung“.</summary>
    property Completion: TAtlasTimingFrame read FCompletion;
    /// <summary>Reiter „Stabilität“ (#4016).</summary>
    property Stability: TAtlasStabilityPage read FStability;
    /// <summary>Fußzeile unter den Reitern des Plugins.</summary>
    property Footer: TLabel read FFooter;
    /// <summary>Hinweis bei abgeschalteter Messung des Plugins.</summary>
    property OffNote: TLabel read FOffNote;
    /// <summary>True, wenn die Messung des Plugins an ist.</summary>
    property PluginTimings: Boolean read FPluginOn;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.PluginReport,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.IDE.Base.Platform.Diagnostics.PluginRows,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

const
  // Breite des Knopfs „Auswerten“ bei 96 dpi.
  cAnalyzeButtonWidth = 130;

{ TAtlasDiagnosticsFrame }

constructor TAtlasDiagnosticsFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FPluginOn := True;
  FTabs := TAtlasDiagnosticTabs.Create(Self);
  FTabs.Parent := Self;
  FTabs.OnChange := TabsChange;
  FBar := TAtlasDiagnosticBar.Create(Self);
  FBar.Parent := Self;
  FBar.Align := alTop;
  FBar.Top := FTabs.Height;
  FFooter := NewLabel(alBottom);
  TAtlasUiTheme.UseFontColor(FFooter, clGrayText);
  FOffNote := PlaceLabel(TAtlasWrapLabel.Create(Self), alTop);
  FOffNote.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagPluginOff);
  FMain := TAtlasMainThreadPage.Create(Self);
  Place(FMain);
  FModules := TAtlasModulePage.Create(Self);
  Place(FModules);
  FServer := TAtlasTablePage.CreatePage(Self, False);
  FServer.Grid.SetColumns(TAtlasPluginGridRows.RequestColumns);
  Place(FServer);
  FBackground := TAtlasTablePage.CreatePage(Self, True);
  FBackground.Grid.SetColumns(TAtlasPluginGridRows.SourceColumns);
  Place(FBackground);
  FHangs := TAtlasTablePage.CreatePage(Self, True);
  FHangs.Grid.SetColumns(TAtlasPluginGridRows.HangColumns);
  FAnalyze := FHangs.AddFooterButton(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalButton),
    cAnalyzeButtonWidth);
  FAnalyze.Hint := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalHint);
  FAnalyze.ShowHint := True;
  Place(FHangs);
  FCompletionPage := TPanel.Create(Self);
  FCompletionPage.BevelOuter := bvNone;
  FCompletionPage.ParentBackground := True;
  Place(FCompletionPage);
  FCompletion := TAtlasTimingFrame.Create(Self);
  FCompletion.Parent := FCompletionPage;
  FCompletion.Align := alClient;
  FStability := TAtlasStabilityPage.Create(Self);
  Place(FStability);
  SetSnapshot(Default(TAtlasPluginSnapshot), 0);
  ShowPages;
end;

function TAtlasDiagnosticsFrame.Page(APage: TAtlasDiagnosticPage): TPanel;
begin
  case APage of
    TAtlasDiagnosticPage.MainThread:
      Result := FMain;
    TAtlasDiagnosticPage.Modules:
      Result := FModules;
    TAtlasDiagnosticPage.Server:
      Result := FServer;
    TAtlasDiagnosticPage.Background:
      Result := FBackground;
    TAtlasDiagnosticPage.Hangs:
      Result := FHangs;
    TAtlasDiagnosticPage.Stability:
      Result := FStability;
  else
    Result := FCompletionPage;
  end;
end;

function TAtlasDiagnosticsFrame.NewLabel(AAlign: TAlign): TLabel;
begin
  Result := PlaceLabel(TLabel.Create(Self), AAlign);
end;

function TAtlasDiagnosticsFrame.PlaceLabel(ALabel: TLabel; AAlign: TAlign): TLabel;
begin
  Result := ALabel;
  Result.Parent := Self;
  Result.Align := AAlign;
  Result.AlignWithMargins := True;
  Result.ShowAccelChar := False;
end;

procedure TAtlasDiagnosticsFrame.Place(APage: TPanel);
begin
  APage.Parent := Self;
  APage.Align := alClient;
  APage.Visible := False;
end;

procedure TAtlasDiagnosticsFrame.TabsChange(Sender: TObject);
begin
  ShowPages;
end;

procedure TAtlasDiagnosticsFrame.ShowPages;
var
  mPage: TAtlasDiagnosticPage;
  mPluginPage: Boolean;
begin
  mPluginPage := not (FTabs.Active in [TAtlasDiagnosticPage.Modules, TAtlasDiagnosticPage.Completion,
    TAtlasDiagnosticPage.Stability]);
  // Leiste und Fußzeile gehören den Reitern des Plugins; Vervollständigung und Stabilität haben eigene Knöpfe, die
  // Module eine eigene Fußzeile.
  FBar.Visible := FPluginOn and (mPluginPage or (FTabs.Active = TAtlasDiagnosticPage.Modules));
  FFooter.Visible := mPluginPage and FPluginOn;
  FOffNote.Visible := mPluginPage and not FPluginOn;
  for mPage := Low(TAtlasDiagnosticPage) to High(TAtlasDiagnosticPage) do
  begin
    Page(mPage).Visible := (mPage = FTabs.Active) and (FPluginOn or not mPluginPage);
  end;
  FStability.SetActive(FTabs.Active = TAtlasDiagnosticPage.Stability);
end;

procedure TAtlasDiagnosticsFrame.SetSnapshot(const ASnapshot: TAtlasPluginSnapshot; AWorkers: Integer);
var
  mHangs: TArray<TAtlasHangEntry>;
  mHang: TAtlasHangEntry;
  mWithAtlas: Integer;
  mFooter: string;
begin
  FBar.SetSnapshot(ASnapshot);
  FMain.SetSnapshot(ASnapshot);
  FServer.Grid.SetRows(TAtlasPluginGridRows.Requests(TAtlasPluginRows.Requests(ASnapshot), ASnapshot.ThresholdMs));
  FBackground.Grid.SetRows(TAtlasPluginGridRows.Sources(TAtlasPluginRows.Sources(ASnapshot)));
  FBackground.Header.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagWorkers, [AWorkers]);
  mHangs := TAtlasPluginRows.Hangs(ASnapshot);
  FHangs.Grid.SetRows(TAtlasPluginGridRows.Hangs(mHangs));
  mWithAtlas := 0;
  for mHang in mHangs do
  begin
    if mHang.WithAtlas then
    begin
      Inc(mWithAtlas);
    end;
  end;
  FHangs.Header.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagHangSummary, [Length(mHangs),
    mWithAtlas]);
  mFooter := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagSince, [FormatDateTime('hh":"nn":"ss',
    ASnapshot.Since),
    Length(ASnapshot.Features)]);
  if ASnapshot.Paused then
  begin
    mFooter := mFooter + ' · ' + TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagPaused);
  end;
  FFooter.Caption := mFooter + ' · ' + TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagHint);
end;

procedure TAtlasDiagnosticsFrame.SetColors(const AColors: TAtlasColors);
begin
  FTabs.Colors := AColors;
  FBar.SetColors(AColors);
  FMain.SetColors(AColors);
  FModules.SetColors(AColors);
  FServer.Grid.SetColors(AColors);
  FBackground.Grid.SetColors(AColors);
  FHangs.Grid.SetColors(AColors);
  FCompletion.SetColors(AColors);
  FStability.SetColors(AColors);
end;

procedure TAtlasDiagnosticsFrame.SetPluginTimings(AOn: Boolean);
begin
  FPluginOn := AOn;
  ShowPages;
end;

procedure TAtlasDiagnosticsFrame.SelectPage(APage: TAtlasDiagnosticPage);
begin
  FTabs.Active := APage;
  ShowPages;
end;

procedure TAtlasDiagnosticsFrame.FeatureDisabled(AFeature: TAtlasFeature);
begin
  FBar.ShowNote(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagDisabled,
    [TAtlasGuard.FeatureName(AFeature)]));
end;

procedure TAtlasDiagnosticsFrame.ShowAnalyze(AVisible: Boolean);
begin
  FHangs.Footer.Visible := AVisible;
end;

procedure TAtlasDiagnosticsFrame.SetAnalyzeBusy(ABusy: Boolean);
begin
  FAnalyze.Enabled := not ABusy;
  if ABusy then
  begin
    FAnalyze.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalRunning);
  end
  else
  begin
    FAnalyze.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalButton);
  end;
end;

function TAtlasDiagnosticsFrame.ActivePage: TAtlasDiagnosticPage;
begin
  Result := FTabs.Active;
end;

end.
