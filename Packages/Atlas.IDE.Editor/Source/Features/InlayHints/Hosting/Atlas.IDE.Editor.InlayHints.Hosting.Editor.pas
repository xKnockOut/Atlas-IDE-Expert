/// <summary>Inlay-Hints im Editor: holt die Marken im Hintergrund und zeichnet sie als Pillen hinter die
/// Zeilen.</summary>
/// <remarks>
/// Inlay-Hints im Editor (#401): Parameternamen vor Literal-Argumenten,
/// standardmäßig aus (Einstellung „Inlay-Hints“).
/// - Abruf: Ein Zeitgeber prüft den oberen Editor. 300 ms nach der letzten
///   Änderung gilt der neue Text; dann holt er textDocument/inlayHint nur für
///   die sichtbaren Zeilen (mit Rand), die im Zwischenspeicher noch fehlen
///   (IAtlasInlayHintStore, je Datei und Textstand). Startet keinen Server.
///   Der Abruf läuft im Hintergrund (TAtlasBackgroundRequest), höchstens einer
///   zugleich; nach einem Fehler wartet er einige Sekunden. Wartete der
///   Hauptthread (etwa bis zu 800 ms), hinge die IDE bei beschäftigtem Server
///   alle paar Sekunden, und keine Antwort käme je an.
/// - Zeichnen: nach dem Zeichnen jeder Zeile (plsEndPaint) kleine Marken mit
///   den Namen hinter dem Zeilenende, in der Reihenfolge der Argumente. Der
///   Editor kennt keinen eingeschobenen Text; so bleiben Datei, Undo und
///   Cursor unberührt. Gezeichnet wird nur, wenn die Zeile im Editor der im
///   Speicher entspricht.
/// - Zeichnen ohne Objektkopien: reines GDI zwischen SaveDC und
///   RestoreDC wie im Problem-Zeichner; Schrift, Stift und Pinsel sind Felder
///   und werden nur bei geänderter Editorschrift bzw. geändertem Hintergrund
///   neu gebaut. Die Einstellung wird erst geprüft, wenn die Zeile Hinweise hat.
/// - Pufferstand: über TAtlasEditorSnapshots, gelesen nur nach einer
///   Änderung; bei inaktiver IDE wird der Puffer nicht geprüft.
/// - Blockende-Beschriftungen (#620, Einstellung BlockEndLabels): Die
///   Endmarkierungen des Servers (inlayHints.endMarkers, „// if …“) stehen
///   hinter dem end langer Blöcke als gedämpfter Text wie ein Kommentar, nicht
///   als Marke. Abgerufen wird, solange Inlay-Hints oder Beschriftungen an
///   sind; jede Art zeichnet nur mit ihrer Einstellung. Die Mindestlänge
///   (BlockEndLabelsMinLines, editor.blockEndLabels.minLines) geht mit jeder
///   Anfrage an den Server; ändert sie sich, wird neu geholt. Ein Linksklick
///   auf die Beschriftung springt zum Blockanfang.
/// - Ausblenden am Element (#628): Inlay-Hints je Codezeile, Beschriftungen je
///   Text der Beschriftung (oder je Datei) über .atlas; jede gezeichnete Marke
///   meldet sich bei IAtlasEditorElements.
/// - Typmarken (#453, Einstellung InlayTypeHints): der abgeleitete Typ von
///   var X := …, const X = … und for var X in … als „: TStringList“ in derselben
///   Pille wie die Parameternamen, hinter ihnen; ausblendbar je Codezeile.
/// - Include-Symbole (#860, Einstellung InlayDefineHints): hinter {$I datei.inc}
///   „definiert COMPLIB_VCL“ in einer Pille; ausblendbar je Codezeile.
/// - Steuerzeichen (#862, Einstellung InlayCharHints): hinter ^C in einer
///   Konstanten der Code „#3“ in einer Pille; ausblendbar je Codezeile.
/// - Methoden ohne Self (#686, Einstellung InlayMethodHints): hinter dem Kopf
///   der Implementierung „braucht kein Self“ in einer Pille; ausblendbar je
///   Codezeile. Ein Linksklick auf die Pille setzt den Cursor ans Ende des
///   Kopfs und öffnet dort die Code-Aktionen wie Strg+. (die Umwandlungen).
/// - Platz hinter dem Zeilenende (#509): teilt sich der Zeichner über
///   TAtlasLineTail mit dem Fehlertext am Zeilenende.</remarks>
unit Atlas.IDE.Editor.InlayHints.Hosting.Editor;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.InlayHints.Contract,
  Atlas.Plugin.Diagnostics.Deadline;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasInlayHintsSessionFunc = reference to function: TLspSession;

  /// <summary>Klickbare Marken: Ein Linksklick auf eine Blockende-Beschriftung springt zum Blockanfang, einer auf die
  /// Marke „braucht kein Self“ ans Ende des Methodenkopfs und öffnet dort die Code-Aktionen.</summary>
  TAtlasInlayHintClicks = class
  private
    FRules: IAtlasInlayRules;
    FStore: IAtlasInlayHintStore;
    FMethodActions: TProc;
    FHits: IAtlasInlayPillHits;
    /// <summary>Ist die Art von AHit noch an, und steht eine Marke „braucht kein Self“ noch im Speicher?</summary>
    function StillShown(const AHit: TAtlasInlayPillHit): Boolean;
    /// <summary>Gemerkte Fläche unter X, Y in der Ansicht AView, die noch gilt.</summary>
    function HitAt(const AView: IOTAEditView; AX, AY: Integer; out AHit: TAtlasInlayPillHit): Boolean;
    /// <summary>Sprung zum Ziel von AHit, bei einer Marke „braucht kein Self“ danach die Code-Aktionen.</summary>
    procedure Open(const AHit: TAtlasInlayPillHit);
  public
    /// <summary>ARules: Entscheidungen ohne Fenster; AStore: Speicher des Zeichners. AMethodActions: Code-Aktionen an
    /// der Schreibmarke öffnen (wie Strg+.); nil = nur der Sprung.</summary>
    constructor Create(const ARules: IAtlasInlayRules; const AStore: IAtlasInlayHintStore;
      const AMethodActions: TProc);
    /// <summary>Verwirft einen Klick, der noch auf das Loslassen der Maustaste wartet.</summary>
    destructor Destroy; override;
    /// <summary>Merkt die gezeichnete Fläche AHit für Klicks.</summary>
    procedure Remember(const AHit: TAtlasInlayPillHit);
    /// <summary>Vergisst alle gemerkten Flächen.</summary>
    procedure Clear;
    /// <summary>Mausklick im Editor an X, Y; nur ein Linksklick ohne Umschalt, Strg und Alt zählt.</summary>
    procedure Click(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
  end;

  /// <summary>Inlay-Hints im Editor: Abruf beim Server, Zeichnen und Klicks.</summary>
  TAtlasEditorInlayHints = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private const
    cTimeoutMs = 5000;
    cRetryMs = 5000;
  private
    FSession: TAtlasInlayHintsSessionFunc;
    FRules: IAtlasInlayRules;
    FStore: IAtlasInlayHintStore;
    FRequest: TAtlasBackgroundRequest;
    FTimer: TTimer;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FFileName: string;
    FText: string;
    FVersion: Cardinal;
    FChangedAt: UInt64;
    FRetryAt: TAtlasDeadline;
    FShowing: Boolean;
    FHintFont: TFont;
    FFontKey: string;
    FBack: COLORREF;
    FBackKnown: Boolean;
    FTextColor: COLORREF;
    FPen: HGDIOBJ;
    FBrush: HGDIOBJ;
    FMinLines: Integer;
    FClicks: TAtlasInlayHintClicks;
    FElements: IAtlasEditorElements;
    /// <summary>Baut FHintFont nur neu, wenn sich Name, Größe oder PPI der Editorschrift geändert haben.</summary>
    procedure EnsureHintFont(const AEditorFont: TFont);
    /// <summary>Stift, Pinsel und Textfarbe nur neu, wenn sich der Hintergrund geändert hat.</summary>
    procedure EnsureColors(ABack: COLORREF);
    /// <summary>Gibt Stift und Pinsel der Pillen frei.</summary>
    procedure FreeColors;
    /// <summary>Takt: Marken ausblenden, wenn alle Arten aus sind, sonst nach der Tipp-Pause holen.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Alle Marken weg, wenn alle Arten aus sind.</summary>
    procedure ClearShown;
    /// <summary>Andere Mindestlänge der Beschriftungen (#620): alles neu holen.</summary>
    procedure SyncMinLines;
    /// <summary>Neuer Pufferstand in AView: merken und True (erst nach der Tipp-Pause holen).</summary>
    function SnapshotChanged(const AView: IOTAEditView): Boolean;
    /// <summary>Holt fehlende Marken für die sichtbaren Zeilen von AView im Hintergrund beim Server.</summary>
    procedure Fetch(const AView: IOTAEditView);
    /// <summary>Antwort des Abrufs im Hauptthread übernehmen; AOk = False: später neu versuchen.</summary>
    procedure Fetched(AOk: Boolean; const AFileName, AText: string; AFrom, ATill: Integer;
      const AHints: TArray<TAtlasInlayHint>);
    /// <summary>Stift, Pinsel, Schrift und Textfarbe der Pillen in ADC wählen.</summary>
    procedure SelectHintStyle(ADC: HDC);
    /// <summary>Zeichnet die Marken AHints als Pillen hinter das Zeilenende in ARect.</summary>
    procedure DrawHints(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const AHints: TAtlasInlayLine);
    /// <summary>Zeichnet die Marken der Zeile, außer unter dem mitlaufenden Kopf.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Mausklick im Editor an die Klicks weitergeben; Fehler gehen an die Sicherung.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Zeichnet den aktuellen Editor neu.</summary>
    class procedure Invalidate; static;
  public
    /// <summary>ARules: Entscheidungen ohne Fenster, eingesetzt von der Komposition. AMethodActions: Code-Aktionen an
    /// der Schreibmarke öffnen (wie Strg+.), für den Klick auf die Marke „braucht kein Self“; nil = nur der Sprung.
    /// AElements: gezeichnete Elemente und Ausblenden (#628).</summary>
    constructor Create(const ASession: TAtlasInlayHintsSessionFunc; const ARules: IAtlasInlayRules;
      const AMethodActions: TProc; const AElements: IAtlasEditorElements);
    destructor Destroy; override;
  end;

implementation

uses
  System.Math,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Editor.Hide,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.EditorLines.Tail,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Editor.InlayHints.Hosting.Texts,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Editor.CodeView;

/// <summary>Zeichnet ALabels als Pillen ab AX (Höhe AHeight ab ATop) und rückt AX hinter die letzte; liefert die
/// Fläche aller Pillen, leer ohne.</summary>
function DrawPills(ADC: HDC; const ALabels: TArray<string>; ATop, AHeight: Integer; var AX: Integer): TRect;
const
  cPillPad = 8;
  cCorner = 6;
  cTextPad = 4;
var
  mName: string;
  mSize: TSize;
  mPill: TRect;
begin
  Result := TRect.Empty;
  for mName in ALabels do
  begin
    GetTextExtentPoint32W(ADC, PChar(mName), Length(mName), mSize);
    mPill := TRect.Create(AX, ATop, AX + mSize.cx + cPillPad, ATop + AHeight + 2);
    RoundRect(ADC, mPill.Left, mPill.Top, mPill.Right, mPill.Bottom, cCorner, cCorner);
    TextOutW(ADC, mPill.Left + cTextPad, mPill.Top + 1, PChar(mName), Length(mName));
    AX := mPill.Right + cTextPad;
    if Result.IsEmpty then
    begin
      Result := mPill;
    end
    else
    begin
      Result.Union(mPill);
    end;
  end;
end;

{ TAtlasEditorInlayHints.TEvents }

function TAtlasEditorInlayHints.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasEditorInlayHints.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasEditorInlayHints }

constructor TAtlasEditorInlayHints.Create(const ASession: TAtlasInlayHintsSessionFunc; const ARules: IAtlasInlayRules;
  const AMethodActions: TProc; const AElements: IAtlasEditorElements);
const
  cTickMs = 150;
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FSession := ASession;
  FElements := AElements;
  FRules := ARules;
  FStore := ARules.NewStore;
  FClicks := TAtlasInlayHintClicks.Create(ARules, FStore, AMethodActions);
  FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.InlayHints);
  FIndex := -1;
  FHintFont := TFont.Create;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasEditorInlayHints.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  FTimer.Free;
  // Laufenden Abruf abwarten; seine Antwort verfällt.
  FRequest.Free;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
    FEvents.OnEditorMouseDown := nil;
  end;
  FEventsRef := nil;
  FreeColors;
  FHintFont.Free;
  FClicks.Free;
  FStore := nil;
  inherited Destroy;
end;

procedure TAtlasEditorInlayHints.EnsureHintFont(const AEditorFont: TFont);
var
  mKey: string;
begin
  mKey := AEditorFont.Name + '|' + IntToStr(AEditorFont.Size) + '|' + IntToStr(AEditorFont.PixelsPerInch);
  if mKey = FFontKey then
  begin
    Exit;
  end;
  FHintFont.Assign(AEditorFont);
  FHintFont.Size := FRules.FontSize(AEditorFont.Size);
  FHintFont.Style := [];
  FFontKey := mKey;
end;

/// <summary>Ist eine der Arten eingeschaltet (Namen, Typen, Include-Symbole, Steuerzeichen, ohne Self,
/// Blockende)?</summary>
function AnyInlayOn: Boolean;
begin
  Result := TAtlasEditorSettings.InlayHintsOn or TAtlasEditorSettings.InlayTypeHintsOn or
    TAtlasEditorSettings.InlayDefineHintsOn;
  Result := Result or TAtlasEditorSettings.InlayCharHintsOn or TAtlasEditorSettings.InlayMethodHintsOn or
    TAtlasEditorSettings.BlockEndLabelsOn;
end;

/// <summary>Vorderste Ansicht, wenn sie eine Pascal-Datei zeigt; sonst nil.</summary>
function TopInlaySourceView(const ARules: IAtlasInlayRules): IOTAEditView;
begin
  Result := TAtlasEditorBuffer.TopSourceView;
  if (Result <> nil) and not ARules.IsSource(Result.Buffer.FileName) then
  begin
    Result := nil;
  end;
end;

procedure TAtlasEditorInlayHints.EnsureColors(ABack: COLORREF);
var
  mColors: TAtlasHintColors;
begin
  if FBackKnown and (FBack = ABack) then
  begin
    Exit;
  end;
  FreeColors;
  mColors := TAtlasColors.InlayHint(TAtlasColor(ABack));
  FTextColor := COLORREF(ColorToRGB(TColor(mColors.Text)));
  FPen := CreatePen(PS_SOLID, 1, ColorToRGB(TColor(mColors.Pen)));
  FBrush := CreateSolidBrush(ColorToRGB(TColor(mColors.Fill)));
  FBack := ABack;
  FBackKnown := True;
end;

procedure TAtlasEditorInlayHints.FreeColors;
begin
  if FPen <> 0 then
  begin
    DeleteObject(FPen);
  end;
  if FBrush <> 0 then
  begin
    DeleteObject(FBrush);
  end;
  FPen := 0;
  FBrush := 0;
  FBackKnown := False;
end;

procedure TAtlasEditorInlayHints.Tick(Sender: TObject);
var
  mView: IOTAEditView;
begin
  // Durch die Sicherung abgeschaltet (#493).
  if TAtlasGuard.Disabled(TAtlasFeature.InlayHints) then
  begin
    Exit;
  end;
  try
    if not AnyInlayOn then
    begin
      ClearShown;
      Exit;
    end;
    SyncMinLines;
    // Ohne Fokus ändert sich der Puffer nur über Neuladen; das markiert den Stand ohnehin als veraltet.
    mView := nil;
    if Application.Active then
    begin
      mView := TopInlaySourceView(FRules);
    end;
    // Erst nach der Tipp-Pause; bis dahin bleiben die Marken unveränderter Zeilen stehen.
    // Im Designer und auf der Willkommensseite ist der Code nicht zu sehen: keine Anfragen an den Server.
    if (mView <> nil) and FRules.FetchDue(True, SnapshotChanged(mView), TAtlasTicks.Since(FChangedAt),
      FRetryAt.Reached, TAtlasIdeCodeView.InFront) then
    begin
      Fetch(mView);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.InlayHints, E);
  end;
end;

procedure TAtlasEditorInlayHints.ClearShown;
begin
  if not FShowing then
  begin
    Exit;
  end;
  FStore.Clear;
  FFileName := '';
  FText := '';
  FVersion := 0;
  FShowing := False;
  Invalidate;
end;

procedure TAtlasEditorInlayHints.SyncMinLines;
begin
  if FMinLines <> TAtlasEditorSettings.BlockEndLabelsMinLines then
  begin
    FMinLines := TAtlasEditorSettings.BlockEndLabelsMinLines;
    FStore.Clear;
    FClicks.Clear;
  end;
end;

function TAtlasEditorInlayHints.SnapshotChanged(const AView: IOTAEditView): Boolean;
var
  mSnapshot: TAtlasEditorSnapshot;
begin
  mSnapshot := TAtlasEditorSnapshots.Get(AView);
  Result := not mSnapshot.Matches(FFileName, FVersion);
  if Result then
  begin
    FFileName := mSnapshot.FileName;
    FText := mSnapshot.Text;
    FVersion := mSnapshot.Version;
    FChangedAt := TAtlasTicks.Now;
  end;
end;

procedure TAtlasEditorInlayHints.Fetch(const AView: IOTAEditView);
var
  mSession: TLspSession;
  mFirst, mLast, mFrom, mTill, mPercent, mMinLines: Integer;
  mFileName, mText: string;
  mHints: TArray<TAtlasInlayHint>;
begin
  FStore.SetText(FFileName, FText);
  FRules.VisibleLines(AView.TopRow, AView.ViewSize.cy, mFirst, mLast);
  if FRequest.Busy or not FStore.Missing(FFileName, mFirst, mLast, mFrom, mTill) then
  begin
    Exit;
  end;
  mSession := FSession();
  if mSession = nil then
  begin
    Exit;
  end;
  // Server indexiert: Er antwortet erst danach (#874). Später noch einmal.
  if mSession.Indexing(mPercent) then
  begin
    FRetryAt := TAtlasDeadline.After(cRetryMs);
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(FFileName, FText);
  mFileName := FFileName;
  mText := FText;
  mMinLines := FMinLines;
  mHints := nil;
  // Server beschäftigt oder weg (AOk = False): später noch einmal, ohne den Editor zu bremsen.
  FRequest.Start(
    mSession.Use.Guarded(
      procedure
      begin
        mHints := mSession.InlayHints(mFileName, mFrom, mTill, mMinLines, cTimeoutMs);
      end),
    procedure(AOk: Boolean; const AError: string)
    begin
      // Die Mindestlänge wurde inzwischen geändert: Der nächste Takt fragt mit der neuen.
      if mMinLines = FMinLines then
      begin
        Fetched(AOk, mFileName, mText, mFrom, mTill, mHints);
      end;
    end);
end;

procedure TAtlasEditorInlayHints.Fetched(AOk: Boolean; const AFileName, AText: string; AFrom, ATill: Integer;
  const AHints: TArray<TAtlasInlayHint>);
begin
  if not AOk then
  begin
    FRetryAt := TAtlasDeadline.After(cRetryMs);
    Exit;
  end;
  // Der Speicher gilt je Datei und Textstand; eine Antwort für einen älteren Stand zeichnet nichts Falsches.
  FStore.Put(AFileName, AText, AFrom, ATill, AHints);
  FShowing := True;
  Invalidate;
end;

procedure TAtlasEditorInlayHints.SelectHintStyle(ADC: HDC);
begin
  SelectObject(ADC, FHintFont.Handle);
  SelectObject(ADC, FPen);
  SelectObject(ADC, FBrush);
  SetTextColor(ADC, FTextColor);
  SetBkMode(ADC, TRANSPARENT);
end;

const
  /// <summary>Gezeichnetes Element jeder Art für .atlas (#628) und die Elementliste.</summary>
  cDrawnElement: array[TAtlasInlayKind] of TAtlasDrawnElement = (TAtlasDrawnElement.InlayHints,
    TAtlasDrawnElement.InlayTypeHints, TAtlasDrawnElement.InlayDefineHints, TAtlasDrawnElement.InlayCharHints,
    TAtlasDrawnElement.InlayMethodHints, TAtlasDrawnElement.BlockEndLabels);

/// <summary>Eingeschaltete Arten der Pillen.</summary>
function KindsOn: TAtlasInlayKinds;
begin
  Result := [];
  if TAtlasEditorSettings.InlayHintsOn then
  begin
    Include(Result, TAtlasInlayKind.Parameters);
  end;
  if TAtlasEditorSettings.InlayTypeHintsOn then
  begin
    Include(Result, TAtlasInlayKind.InferredTypes);
  end;
  if TAtlasEditorSettings.InlayDefineHintsOn then
  begin
    Include(Result, TAtlasInlayKind.Defines);
  end;
  if TAtlasEditorSettings.InlayCharHintsOn then
  begin
    Include(Result, TAtlasInlayKind.Chars);
  end;
  if TAtlasEditorSettings.InlayMethodHintsOn then
  begin
    Include(Result, TAtlasInlayKind.Method);
  end;
end;

/// <summary>In .atlas ausgeblendet (#628) in der Datei AFileName.</summary>
function HiddenIn(const AElements: IAtlasEditorElements; const AFileName: string): TAtlasInlayHiddenFunc;
var
  mFileName: string;
begin
  mFileName := AFileName;
  Result :=
    function(AKind: TAtlasInlayKind; const AText: string): Boolean
    begin
      Result := AElements.Hidden(cDrawnElement[AKind], mFileName, AText);
    end;
end;

/// <summary>Nur, wenn die Zeile im Editor der im Speicher entspricht; setzt Stored und TabWidth.</summary>
function LineMatches(const ARules: IAtlasInlayRules; const AStore: IAtlasInlayHintStore;
  const AContext: INTACodeEditorPaintContext; var AHints: TAtlasInlayLine): Boolean;
var
  mLineState: INTACodeEditorLineState;
begin
  mLineState := AContext.LineState;
  Result := (mLineState <> nil) and (AContext.EditView <> nil) and (AContext.EditView.Buffer <> nil) and
    AStore.LineText(AContext.FileName, AHints.Line, AHints.Stored);
  if not Result then
  begin
    Exit;
  end;
  AHints.TabWidth := TAtlasEditorBuffer.TabWidth(AContext.EditView.Buffer);
  Result := ARules.SameLine(mLineState.Text, AHints.Stored, AHints.TabWidth);
end;

/// <summary>Blockende-Beschriftung (#620): gedämpfter Text wie ein Kommentar, ohne Rahmen; liefert ihre Fläche.
/// </summary>
function DrawEndLabel(ADC: HDC; const ALabel: string; AX, ATop, AHeight: Integer): TRect;
const
  cTextPad = 4;
var
  mSize: TSize;
begin
  GetTextExtentPoint32W(ADC, PChar(ALabel), Length(ALabel), mSize);
  Result := TRect.Create(AX, ATop, AX + mSize.cx + cTextPad, ATop + AHeight + 2);
  TextOutW(ADC, Result.Left + 2, Result.Top + 1, PChar(ALabel), Length(ALabel));
end;

procedure TAtlasEditorInlayHints.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mHints: TAtlasInlayLine;
  mOn: TAtlasInlayKinds;
begin
  // Durch die Sicherung abgeschaltet (#493).
  if TAtlasGuard.Disabled(TAtlasFeature.InlayHints) or BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    // Einstellungen erst, wenn die Zeile Marken hat: die meisten Zeilen haben keine.
    if not FStore.StoredLine(Context.FileName, Context.LogicalLineNum - 1, TAtlasInlayUiTexts.Marks, mHints) then
    begin
      Exit;
    end;
    mOn := KindsOn;
    // .atlas erst, wenn die Zeile im Editor der im Speicher entspricht (Stored ist dann gesetzt).
    if FRules.KeepShown(mHints, mOn, TAtlasEditorSettings.BlockEndLabelsOn, nil) and
      LineMatches(FRules, FStore, Context, mHints) and
      FRules.KeepShown(mHints, mOn, TAtlasEditorSettings.BlockEndLabelsOn, HiddenIn(FElements, Context.FileName)) then
    begin
      DrawHints(Rect, Context, mHints);
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.InlayHints, E);
  end;
end;

/// <summary>Klickfläche ARect in Zeile ALine mit Ziel ATargetLine/ATargetCharacter (0-basiert).</summary>
function PillHit(const AContext: INTACodeEditorPaintContext; ALine: Integer; const ARect: TRect;
  ATargetLine, ATargetCharacter: Integer; AActions: Boolean): TAtlasInlayPillHit;
begin
  Result.FileName := AContext.FileName;
  Result.Line := ALine;
  Result.TopRow := AContext.EditView.TopRow;
  Result.Rect := ARect;
  Result.TargetLine := ATargetLine;
  Result.TargetCharacter := ATargetCharacter;
  Result.Actions := AActions;
end;

procedure TAtlasEditorInlayHints.DrawHints(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AHints: TAtlasInlayLine);
var
  mDC: HDC;
  mCell, mPill: TRect;
  mTailKey: string;
  mX, mTop, mHeight, mSaved: Integer;
  mSample: COLORREF;
  mSize: TSize;
  mRow: TAtlasInlayPillRow;
begin
  mDC := AContext.Canvas.Handle;
  // Zwei Zeichen Abstand hinter dem letzten Zeichen der Zeile.
  mCell := AContext.EditorState.GetCharacterPosPx(FRules.TailColumn(AHints.Stored, AHints.TabWidth),
    AContext.EditorLineNum);
  mTailKey := TAtlasLineTail.KeyOf(AContext.FileName, AContext.LogicalLineNum, AContext.EditorLineNum, ARect.Top);
  mX := TAtlasLineTail.Start(Self, mTailKey, mCell.Left);
  // Hintergrund des Editor-Farbschemas an der Stelle des Hinweises (hinter dem Zeilenende), nicht das
  // IDE-Thema: Sonst stand gedämpftes Grau auf fast gleichem Grau. Farben nur bei Abweichung neu.
  mSample := GetPixel(mDC, mX, ARect.Top + 1);
  if mSample = CLR_INVALID then
  begin
    mSample := COLORREF(ColorToRGB(AContext.Canvas.Brush.Color));
  end;
  EnsureColors(mSample);
  EnsureHintFont(AContext.Canvas.Font);
  // Reines GDI: Zustand der VCL-Canvas der IDE bleibt unberührt.
  mSaved := SaveDC(mDC);
  try
    // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
    TAtlasEditorCodeClip.Apply(mDC, AContext, ARect);
    SelectHintStyle(mDC);
    GetTextExtentPoint32W(mDC, 'Xg', 2, mSize);
    mHeight := mSize.cy;
    mTop := ARect.Top + Max(0, (ARect.Bottom - ARect.Top - mHeight - 2) div 2);
    for mRow in AHints.Rows do
    begin
      mPill := DrawPills(mDC, mRow.Labels, mTop, mHeight, mX);
      FElements.Painted(TAtlasHideTarget.Create(cDrawnElement[mRow.Kind], AContext.FileName, AHints.Line,
        AHints.Stored), mPill, AContext.EditView.TopRow, ARect.Height);
      // Marke „braucht kein Self“ (#686): Ein Klick öffnet die Umwandlungen am Ende des Kopfs.
      if mRow.Kind = TAtlasInlayKind.Method then
      begin
        FClicks.Remember(PillHit(AContext, AHints.Line, mPill, AHints.Line, AHints.MethodCharacter, True));
      end;
    end;
    if AHints.ShowEnd then
    begin
      mPill := DrawEndLabel(mDC, AHints.EndLabel, mX, mTop, mHeight);
      FElements.Painted(TAtlasHideTarget.Create(TAtlasDrawnElement.BlockEndLabels, AContext.FileName, AHints.Line,
        AHints.EndText), mPill, AContext.EditView.TopRow, ARect.Height);
      if AHints.EndHint.HasBlock then
      begin
        FClicks.Remember(PillHit(AContext, AHints.Line, mPill, AHints.EndHint.BlockLine, AHints.EndHint.BlockCharacter,
          False));
      end;
      mX := mPill.Right;
    end;
    TAtlasLineTail.Finish(Self, mTailKey, mX);
  finally
    RestoreDC(mDC, mSaved);
  end;
end;

procedure TAtlasEditorInlayHints.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  try
    FClicks.Click(Button, Shift, X, Y);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.InlayHints, E);
  end;
end;

class procedure TAtlasEditorInlayHints.Invalidate;
begin
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

{ TAtlasInlayHintClicks }

constructor TAtlasInlayHintClicks.Create(const ARules: IAtlasInlayRules; const AStore: IAtlasInlayHintStore;
  const AMethodActions: TProc);
begin
  inherited Create;
  FRules := ARules;
  FStore := AStore;
  FHits := ARules.NewHits;
  FMethodActions := AMethodActions;
end;

destructor TAtlasInlayHintClicks.Destroy;
begin
  TAtlasIdeNavigation.CancelAfterClick(Self);
  inherited Destroy;
end;

function TAtlasInlayHintClicks.StillShown(const AHit: TAtlasInlayPillHit): Boolean;
var
  mCharacter: Integer;
  mStored: Boolean;
begin
  mCharacter := -1;
  mStored := AHit.Actions and FStore.MethodOnLine(AHit.FileName, AHit.Line, mCharacter);
  Result := FRules.HitStillShown(AHit, TAtlasEditorSettings.BlockEndLabelsOn,
    TAtlasEditorSettings.InlayMethodHintsOn, mStored, mCharacter);
end;

function TAtlasInlayHintClicks.HitAt(const AView: IOTAEditView; AX, AY: Integer; out AHit: TAtlasInlayPillHit): Boolean;
var
  mOwner: TAtlasInlayHintClicks;
begin
  mOwner := Self;
  Result := FHits.Find(AView.Buffer.FileName, AView.TopRow, Point(AX, AY),
    function(const AHit: TAtlasInlayPillHit): Boolean
    begin
      Result := mOwner.StillShown(AHit);
    end, AHit);
end;

procedure TAtlasInlayHintClicks.Open(const AHit: TAtlasInlayPillHit);
var
  mHit: TAtlasInlayPillHit;
  mActions: TProc;
begin
  mHit := AHit;
  mActions := nil;
  if AHit.Actions then
  begin
    mActions := FMethodActions;
  end;
  // Erst nach dem Loslassen der Maustaste: Der Editor setzt den Cursor sonst an die Klickstelle und markiert bis
  // zur Sprungstelle.
  TAtlasIdeNavigation.AfterClick(TAtlasFeature.InlayHints, Self,
    procedure
    begin
      TAtlasIdeNavigation.GoToLocation(mHit.FileName, mHit.TargetLine, mHit.TargetCharacter);
      if Assigned(mActions) then
      begin
        mActions();
      end;
    end);
end;

procedure TAtlasInlayHintClicks.Remember(const AHit: TAtlasInlayPillHit);
begin
  FHits.Remember(AHit);
end;

procedure TAtlasInlayHintClicks.Clear;
begin
  FHits.Clear;
end;

procedure TAtlasInlayHintClicks.Click(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
var
  mEditors: IOTAEditorServices;
  mView: IOTAEditView;
  mHit: TAtlasInlayPillHit;
begin
  if not FRules.CountsAsClick(AButton = mbLeft, AShift) or (FHits.Count = 0) then
  begin
    Exit;
  end;
  mView := nil;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mView := mEditors.TopView;
  end;
  if (mView <> nil) and (mView.Buffer <> nil) and HitAt(mView, AX, AY, mHit) then
  begin
    Open(mHit);
  end;
end;

end.
