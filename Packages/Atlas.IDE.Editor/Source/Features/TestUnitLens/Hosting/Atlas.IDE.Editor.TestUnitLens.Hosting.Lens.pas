/// <summary>Code Lens „→ Testunit …“ über der Zeile „unit …;“ (#189).</summary>
/// <remarks>
/// - Abruf: Ein Zeitgeber prüft den oberen Editor. Nach einer Tipp-Pause fragt
///   er atlas.server.testUnit für die Datei (nur, wenn der Server ohnehin
///   läuft) und merkt sich die Antwort je Datei und Textstand. Ohne Änderung
///   fragt er alle RefreshMs neu, damit eine inzwischen angelegte Testunit
///   erscheint. Der Befehl läuft im Hintergrund (TAtlasLensPoll.AskAsync), der
///   Hauptthread wartet nicht auf den Server.
/// - Zeichnen: hinter dem Ende der Zeile „unit …;“ (plsEndPaint) eine Marke
///   mit dem Text der Lens; ihr Rechteck wird gemerkt. Den Platz hinter dem
///   Zeilenende teilt sie über TAtlasLineEndSlot mit Fehlertext, Metrik-Lens
///   und „n von m Methoden getestet“, die in derselben Zeile stehen können.
/// - Klick: Linksklick in die Marke wechselt wie der Befehl „Zur Testunit
///   wechseln“ (nach dem Mausereignis, über die Warteschlange).
/// Abschaltbar über die Einstellung „Code Lens Testunit“, je Datei über
/// „In dieser Datei ausblenden“ (#628, Eintrag in .atlas).</remarks>
unit Atlas.IDE.Editor.TestUnitLens.Hosting.Lens;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.TestUnit,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.ToolsApi.EditorLines.Lens;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasTestUnitLensSessionFunc = reference to function: TLspSession;

  TAtlasEditorTestUnitLens = class(TAtlasAliveObject)
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private const
    cQuietMs = 500;
    // Im Hintergrund: Ein langsamer Server hält nur die Lens auf, nicht die IDE.
    cTimeoutMs = 5000;
    cRetryMs = 5000;
    cRefreshMs = 10000;
  private
    FSession: TAtlasTestUnitLensSessionFunc;
    FRun: TAtlasLensCommandProc;
    FSwitchTestUnit: TProc;
    FElements: IAtlasEditorElements;
    FTimer: TTimer;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    /// <summary>Abruf; FPoll.FetchedText ist der Textstand, zu dem FInfo gehört.</summary>
    FPoll: TAtlasLensPoll;
    FInfo: TAtlasTestUnitInfo;
    FLine: Integer;
    FShowing: Boolean;
    /// <summary>Gezeichnete Marke (Koordinaten des Editors) und die oberste sichtbare Zeile dabei.</summary>
    FLensRect: TRect;
    FLensTopRow: Integer;
    /// <summary>Takt: nach einer Tipp-Pause die Lens für die oberste Pascal-Datei erfragen; ausgeschaltet
    /// entfernen.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Zeile „unit …;“ suchen und den Server im Hintergrund nach der Gegenstelle fragen.</summary>
    procedure Fetch;
    /// <summary>Rückruf für die Antwort zur Zeile „unit …;“ ALine.</summary>
    function Answer(ALine: Integer): TProc<TJSONValue>;
    /// <summary>Antwort AAnswer zur Zeile ALine übernehmen und neu zeichnen.</summary>
    procedure Take(AAnswer: TJSONValue; ALine: Integer);
    /// <summary>Lens und Stand vergessen.</summary>
    procedure Clear;
    /// <summary>Beschriftung der Lens: zur Testunit, zur Unit oder Testunit anlegen.</summary>
    function Caption: string;
    /// <summary>Am Ende der Zeile „unit …;“ die Lens zeichnen.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Klick auf die Lens: zwischen Unit und Testunit wechseln.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Wechsel nach dem Mausereignis einreihen und danach neu fragen; entfällt nach dem Abmelden.</summary>
    procedure QueueSwitch;
    /// <summary>Aktuellen Editor neu zeichnen.</summary>
    class procedure Invalidate; static;
  public
    /// <summary>ASession für den Textstand, ARun für den Befehl im Hintergrund, AElements für gezeichnete und
    /// ausgeblendete Elemente (#628), ASwitchTestUnit wechselt beim Klick zwischen Unit und Testunit (die Lens
    /// importiert die Editorbefehle nicht).</summary>
    constructor Create(const ASession: TAtlasTestUnitLensSessionFunc; const ARun: TAtlasLensCommandProc;
      const AElements: IAtlasEditorElements; const ASwitchTestUnit: TProc);
    destructor Destroy; override;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.TestUnitLens.Hosting.Settings,
  Atlas.IDE.Editor.TestUnitLens.Hosting.Texts,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Editor.Hide,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.EditorLines.LensSession,
  Atlas.ToolsApi.Editor.Snapshot;

const
  cTestUnitCommand = 'atlas.server.testUnit';

{ TAtlasEditorTestUnitLens.TEvents }

function TAtlasEditorTestUnitLens.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasEditorTestUnitLens.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasEditorTestUnitLens }

constructor TAtlasEditorTestUnitLens.Create(const ASession: TAtlasTestUnitLensSessionFunc;
  const ARun: TAtlasLensCommandProc; const AElements: IAtlasEditorElements; const ASwitchTestUnit: TProc);
const
  cTickMs = 250;
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FSession := ASession;
  FElements := AElements;
  FRun := ARun;
  FSwitchTestUnit := ASwitchTestUnit;
  FIndex := -1;
  FLine := -1;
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

destructor TAtlasEditorTestUnitLens.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  FTimer.Free;
  // Eine ausstehende Antwort erreicht die Lens nicht mehr.
  FPoll.Close;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  FEvents.OnEditorPaintLine := nil;
  FEvents.OnEditorMouseDown := nil;
  FEventsRef := nil;
  inherited Destroy;
end;

procedure TAtlasEditorTestUnitLens.Fetch;
var
  mLine: Integer;
begin
  mLine := TAtlasTestUnits.UnitLine(FPoll.Text.Replace(#13#10, #10).Split([#10]));
  if mLine < 0 then
  begin
    Clear;
    FPoll.Fetched;
    Exit;
  end;
  FPoll.AskAsync(TAtlasLensSessions.SyncOf(FSession()), FRun, TAtlasFeature.CodeLens,
    TAtlasLensRequest.Create(cTestUnitCommand, FPoll.UriLineArguments(mLine), cTimeoutMs), cRetryMs, Answer(mLine));
end;

function Wanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.Enabled and TAtlasTestUnitLensSettings.From(ASettings).CodeLensTestUnit and
    not TAtlasGuard.Disabled(TAtlasFeature.CodeLens);
end;

procedure TAtlasEditorTestUnitLens.Tick(Sender: TObject);
var
  mView: IOTAEditView;
begin
  try
    if not Wanted(TAtlasEditorSettings.Current) then
    begin
      Clear;
      Exit;
    end;
    mView := TAtlasEditorBuffer.TopView;
    // Gleicher Stand schon gefragt: nur ab und zu neu (Testunit inzwischen angelegt).
    if (mView <> nil) and (mView.Buffer <> nil) and SameText(ExtractFileExt(mView.Buffer.FileName), '.pas') and
      FPoll.Due(mView.Buffer.FileName, TAtlasEditorSnapshots.Get(mView).Text, cQuietMs, cRefreshMs) then
    begin
      Fetch;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.CodeLens, E);
  end;
end;

function TAtlasEditorTestUnitLens.Answer(ALine: Integer): TProc<TJSONValue>;
begin
  Result :=
    procedure(AAnswer: TJSONValue)
    begin
      Take(AAnswer, ALine);
    end;
end;

procedure TAtlasEditorTestUnitLens.Take(AAnswer: TJSONValue; ALine: Integer);
var
  mInfo: TAtlasTestUnitInfo;
begin
  // Den Wert gibt der Manager frei.
  if not FPoll.Answered(AAnswer, cRetryMs) then
  begin
    Exit;
  end;
  mInfo := TAtlasTestUnitInfo.FromJson(AAnswer,
    function(AUri: string): string
    begin
      Result := TLspSession.UriToPath(AUri);
    end);
  if (mInfo.Lens = FInfo.Lens) and (mInfo.Counterpart = FInfo.Counterpart) and (ALine = FLine) then
  begin
    Exit;
  end;
  FInfo := mInfo;
  FLine := ALine;
  FShowing := mInfo.Lens <> TAtlasTestUnitLens.None;
  Invalidate;
end;

procedure TAtlasEditorTestUnitLens.Clear;
begin
  FInfo := Default(TAtlasTestUnitInfo);
  FPoll.Forget;
  FLine := -1;
  FLensRect := TRect.Empty;
  if FShowing then
  begin
    FShowing := False;
    Invalidate;
  end;
end;

function TAtlasEditorTestUnitLens.Caption: string;
begin
  case FInfo.Lens of
    TAtlasTestUnitLens.ToTest:
      Result := TAtlasTestUnitLensTexts.Fmt(TAtlasTestUnitLensTextId.TestUnitLensTest, [FInfo.Counterpart]);
    TAtlasTestUnitLens.ToUnit:
      Result := TAtlasTestUnitLensTexts.Fmt(TAtlasTestUnitLensTextId.TestUnitLensUnit, [FInfo.Counterpart]);
    TAtlasTestUnitLens.CreateTest:
      Result := TAtlasStrings.Fmt(TAtlasTextId.TestUnitLensCreate, [FInfo.Counterpart]);
  else
    Result := '';
  end;
end;

procedure TAtlasEditorTestUnitLens.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
const
  // Rahmen und Fläche der Linse, Anteil der Akzentfarbe
  cPillBorder = 0.35;
  cPillFill = 0.12;
var
  mText, mLine: string;
  mSlot: TAtlasLineEndSlot;
  mBack: TAtlasColor;
begin
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if not FShowing or not TAtlasLensPill.Ready(Stage, BeforeEvent, Context, FPoll.FetchedFile) or
    TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    if not Wanted(TAtlasEditorSettings.Current) or (Context.LogicalLineNum - 1 <> FLine) then
    begin
      Exit;
    end;
    // In dieser Datei ausgeblendet (#628): keine Marke, kein Klickziel.
    if FElements.FileHidden(TAtlasDrawnElement.CodeLensTestUnit, Context.FileName) then
    begin
      FLensRect := TRect.Empty;
      Exit;
    end;
    mText := Caption;
    mLine := Context.LineState.Text;
    // Nur über einer echten Zeile „unit …“ (Text kann seit dem Abruf verschoben sein).
    if (mText = '') or (TAtlasTestUnits.UnitLine([mLine]) <> 0) then
    begin
      Exit;
    end;
    mSlot := TAtlasLineEndSlot.Take(Self, Context, Rect, mLine);
    mBack := TAtlasIdeStyle.SampleBack(Context.Canvas, mSlot.Left, Rect.Top + 1);
    FLensRect := mSlot.Paint(Rect, mText,
      TAtlasLensPillStyle.Create(TAtlasColors.ForBackground(mBack).Accent, mBack, cPillBorder, cPillFill,
      [fsUnderline]));
    mSlot.Done(FLensRect.Right);
    FLensTopRow := Context.EditView.TopRow;
    FElements.Painted(TAtlasHideTarget.Create(TAtlasDrawnElement.CodeLensTestUnit, Context.FileName,
      FLine, ''), FLensRect, FLensTopRow, Rect.Height);
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.CodeLens, E);
  end;
end;

procedure TAtlasEditorTestUnitLens.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  mView: IOTAEditView;
begin
  if (Button <> mbLeft) or (Shift * [ssShift, ssCtrl, ssAlt] <> []) or not FShowing or
    not PtInRect(FLensRect, Point(X, Y)) then
  begin
    Exit;
  end;
  // Nur, wenn die Marke noch dort steht: gleiche Datei, nicht gescrollt.
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, FPoll.FetchedFile) or
    (mView.TopRow <> FLensTopRow) then
  begin
    Exit;
  end;
  QueueSwitch;
end;

procedure TAtlasEditorTestUnitLens.QueueSwitch;
var
  mAlive: IAtlasRequestAlive;
begin
  // Erst nach dem Mausereignis: der Editor setzt sonst den Cursor nach dem Wechsel.
  mAlive := Alive;
  TAtlasMainThread.ForceQueue(TAtlasFeature.CodeLens,
    procedure
    begin
      // Das Modul kann bis hierher und während des Wechsels abgemeldet werden.
      if not mAlive.Alive then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.CodeLens,
        procedure
        begin
          FSwitchTestUnit();
        end);
      // Neu fragen: eine angelegte Testunit ändert die Lens.
      if mAlive.Alive then
      begin
        FPoll.FetchedAt := 0;
      end;
    end);
end;

class procedure TAtlasEditorTestUnitLens.Invalidate;
begin
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

end.
