/// <summary>Code Lens mit Code-Metriken im Editor: Werte je Methode und Aufbau als Pille am Zeilenende.</summary>
/// <remarks>
/// Code Lens mit Code-Metriken (#66) im Modul Analyse (#1756; bis dahin in
/// Base): Länge, Verschachtelungstiefe, zyklomatische und kognitive
/// Komplexität und Parameteranzahl je Methode, dazu die Kennzahlen des Aufbaus
/// (#939, #980).
/// - Werte: Base holt sie je Datei und Textstand für alle Leser (die
///   Atlas-Statusleiste liest denselben Abruf). Die Lens meldet über
///   TAtlasMetricsLensParts.Want Bedarf „zeigen“ an, solange sie läuft und
///   codeLens.metrics an ist; dann zeichnet der Abruf nach jeder Antwort den
///   Editor neu. Ändert sich der Stand (Version), liest die Lens die Werte neu.
/// - Abruf, Beschriftung und gezeichnete Elemente reicht die Shell als
///   TAtlasMetricsLensParts herein (#3093); die Unit selbst kennt nur das
///   Zeichnen.
/// - Zeichnen: hinter dem Ende der Kopfzeile jeder implementierten Methode
///   (plsEndPaint) eine Marke mit den Werten; ein Wert über dem Grenzwert ist
///   markiert und die Marke in der Warnfarbe. Die IDE kann keine eigene Zeile
///   über der Methode einfügen, darum steht die Lens hinter dem Kopf. Den Platz
///   hinter dem Zeilenende teilt sie über TAtlasLineEndSlot mit Inlay-Hints und
///   dem Fehlertext am Zeilenende (#509).
/// - Kein Klickziel: Die Werte sind Information; die Regeln metric-* melden
///   Überschreitungen als Problem.
/// Abschaltbar über „Code Lens mit Code-Metriken“ (codeLens.metrics, auch als
/// Schnellschalter, gehört zum Modulschalter analysis.enabled); die
/// Server-Einstellung codeLens.metrics in settings.json schaltet sie ebenfalls
/// ab. Ausblenden am Element (#628): je Methode („Nur hier“, Anker = Name der
/// Methode) oder je Datei über .atlas.</remarks>
unit Atlas.IDE.Analysis.MetricsLens.Hosting.Lens;

interface

uses
  System.Types,
  System.SysUtils,
  ToolsAPI.Editor,
  Atlas.Plugin.Metrics.Values,
  Atlas.IDE.Base.Foundation.EditorElements;

type
  /// <summary>Zuletzt abgerufene Werte: Datei und Kennzahlen; False ohne.</summary>
  TAtlasMetricsLensFetch = reference to function(out AFileName: string; out AMetrics: TAtlasFileMetrics): Boolean;

  /// <summary>Beschriftung der Lens in Zeile ALine (0-basiert): Name des Elements, Text und ob ein Wert über dem
  /// Grenzwert liegt; False ohne Lens.</summary>
  TAtlasMetricsLensAt = reference to function(const AMetrics: TAtlasFileMetrics; ALine: Integer;
    out AName, AText: string; out AOver: Boolean): Boolean;

  /// <summary>Teile der Lens, die die Shell füllt.</summary>
  TAtlasMetricsLensParts = record
    /// <summary>Bedarf beim Abruf: True zeigen, False keiner.</summary>
    Want: TProc<Boolean>;
    /// <summary>Stand des Abrufs; ändert er sich, liest die Lens die Werte neu.</summary>
    Version: TFunc<Cardinal>;
    Fetched: TAtlasMetricsLensFetch;
    LensAt: TAtlasMetricsLensAt;
    /// <summary>Trägt die Zeile (erstes Argument) noch den Namen (zweites)?</summary>
    LineMatches: TFunc<string, string, Boolean>;
    Elements: IAtlasEditorElements;
  end;

  TAtlasAnalysisMetricsLens = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private
    FParts: TAtlasMetricsLensParts;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FWanted: Boolean;
    /// <summary>Stand des Abrufs, zu dem FFileName und FMetrics gehören.</summary>
    FVersion: Cardinal;
    FFileName: string;
    FMetrics: TAtlasFileMetrics;
    procedure Refresh;
    /// <summary>True, wenn die Lens zeigen soll: gewünscht, Datei bekannt, Metriken an und Werte vorhanden.</summary>
    function Showing: Boolean;
    /// <summary>True, wenn der Benutzer die Lens für AName in AFileName ausgeblendet hat.</summary>
    function Hidden(const AFileName, AName: string): Boolean;
    /// <summary>Zeichnet nach dem Text einer Zeile die Pille der Methode bzw. des Aufbaus, sofern die Zeile dazu
    /// passt.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Zeichnet die Pille mit Text AText am Zeilenende, hervorgehoben bei AOver (Maus darüber).</summary>
    procedure PaintPill(const ARect: TRect; const AContext: INTACodeEditorPaintContext; const ALine, AName,
      AText: string; AOver: Boolean);
  public
    /// <summary>Meldet sich bei den Editordiensten für das Zeichnen an.</summary>
    constructor Create(const AParts: TAtlasMetricsLensParts);
    destructor Destroy; override;
    /// <summary>Bedarf beim Abruf nach codeLens.metrics; beim Ausschalten verschwinden die Marken sofort.</summary>
    procedure ApplySettings;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Theme.Style;

{ TAtlasAnalysisMetricsLens.TEvents }

function TAtlasAnalysisMetricsLens.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasAnalysisMetricsLens.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasAnalysisMetricsLens }

function Wanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.Enabled and ASettings.Metrics and ASettings.CodeLensMetrics and
    not TAtlasGuard.Disabled(TAtlasFeature.CodeLens);
end;

{ TAtlasAnalysisMetricsLens }

constructor TAtlasAnalysisMetricsLens.Create(const AParts: TAtlasMetricsLensParts);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FParts := AParts;
  FIndex := -1;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  ApplySettings;
end;

destructor TAtlasAnalysisMetricsLens.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  // Base hält danach keinen Bedarf des Moduls mehr (Regel 3).
  FParts.Want(False);
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  FEvents.OnEditorPaintLine := nil;
  FEventsRef := nil;
  if FWanted then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
  FParts := Default(TAtlasMetricsLensParts);
  inherited Destroy;
end;

/// <summary>Werte neu lesen, wenn der Abruf einen neuen Stand hat.</summary>
procedure TAtlasAnalysisMetricsLens.Refresh;
begin
  if FVersion = FParts.Version() then
  begin
    Exit;
  end;
  FVersion := FParts.Version();
  if not FParts.Fetched(FFileName, FMetrics) then
  begin
    FFileName := '';
  end;
end;

function TAtlasAnalysisMetricsLens.Showing: Boolean;
begin
  Result := FWanted and (FFileName <> '') and FMetrics.Enabled and
    ((Length(FMetrics.Methods) > 0) or (Length(FMetrics.Structures) > 0));
end;

procedure TAtlasAnalysisMetricsLens.PaintPill(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const ALine, AName, AText: string; AOver: Boolean);
const
  // Anteil der Tonfarbe an Rahmen und Füllung der Pille.
  cPillBorder = 0.3;
  cPillFill = 0.1;
var
  mSlot: TAtlasLineEndSlot;
  mPill: TRect;
  mBack, mTone: TAtlasColor;
begin
  mSlot := TAtlasLineEndSlot.Take(Self, AContext, ARect, ALine);
  mBack := TAtlasIdeStyle.SampleBack(AContext.Canvas, mSlot.Left, ARect.Top + 1);
  mTone := TAtlasColors.ForBackground(mBack).Muted;
  if AOver then
  begin
    mTone := TAtlasColors.ForBackground(mBack).Warn;
  end;
  mPill := mSlot.Paint(ARect, AText,
    TAtlasLensPillStyle.Create(mTone, mBack, cPillBorder, cPillFill, []));
  mSlot.Done(mPill.Right);
  if FParts.Elements <> nil then
  begin
    FParts.Elements.Painted(TAtlasHideTarget.Create(TAtlasDrawnElement.CodeLensMetrics, AContext.FileName,
      AContext.LogicalLineNum - 1, AName), mPill, AContext.EditView.TopRow, ARect.Height);
  end;
end;

function TAtlasAnalysisMetricsLens.Hidden(const AFileName, AName: string): Boolean;
begin
  Result := (FParts.Elements <> nil) and FParts.Elements.Hidden(TAtlasDrawnElement.CodeLensMetrics, AFileName, AName);
end;

procedure TAtlasAnalysisMetricsLens.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mText, mLine, mName: string;
  mOver: Boolean;
begin
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    Refresh;
    if not Showing or not TAtlasLensPill.Ready(Stage, BeforeEvent, Context, FFileName) then
    begin
      Exit;
    end;
    mLine := Context.LineState.Text;
    // Nur, wenn die Zeile noch den Namen trägt (Text kann seit dem Abruf verschoben sein).
    if not FParts.LensAt(FMetrics, Context.LogicalLineNum - 1, mName, mText, mOver) or
      not FParts.LineMatches(mLine, mName) or Hidden(Context.FileName, mName) then
    begin
      Exit;
    end;
    PaintPill(Rect, Context, mLine, mName, mText, mOver);
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.CodeLens, E);
  end;
end;

procedure TAtlasAnalysisMetricsLens.ApplySettings;
var
  mWanted: Boolean;
begin
  mWanted := Wanted(TAtlasSettings.Current);
  if mWanted = FWanted then
  begin
    Exit;
  end;
  FWanted := mWanted;
  FParts.Want(mWanted);
  TAtlasIdeEditorRefresh.RepaintTop;
end;

end.
