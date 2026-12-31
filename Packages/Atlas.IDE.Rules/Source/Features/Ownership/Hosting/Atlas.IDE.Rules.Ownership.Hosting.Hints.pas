/// <summary>Marke „Wer gibt das frei?“ am Ende jeder Zeile mit T.Create(…): Abruf, Zeichnen, Klick und
/// Tooltip.</summary>
/// <remarks>
/// Marke „Wer gibt das frei?“ (#1877) am Ende jeder Zeile mit T.Create(…) im
/// Modul Prüfregeln: grün „frei in Destroy, Z. 48“, gelb „weitergegeben an
/// Registry.Add“, rot „nie freigegeben“. Lesen, Ton und Texte stehen in
/// Atlas.IDE.Rules.Ownership.Internals.Marks und .Plan, erreichbar über IAtlasOwnershipLogic;
/// hier bleiben Abruf, Zeichnen, Klick und Tooltip. Was die Marke von Base braucht
/// (Server, letzte Prüfung, Debuggen, Ausblenden am Element), reicht die Shell des
/// Moduls als TAtlasOwnershipServices herein.
/// - Abruf: Beim Zeichnen einer Zeile fragt die Marke den laufenden Server im
///   Hintergrund (atlas.server.ownership), wenn die Datei eine andere ist oder
///   die normale Prüfung dieser Datei seit dem letzten Abruf neu gelaufen ist
///   (TAtlasOwnershipServices.LastCheck). Kein eigener Zeitgeber; die Antwort
///   zeichnet den Editor über TAtlasIdeEditorRefresh neu.
/// - Zeichnen: nur die Zeilen, die der Editor zeichnet (plsEndPaint), und nur,
///   solange die Zeile noch so lautet wie beim Abruf. Den Platz hinter dem
///   Zeilenende teilt die Marke über TAtlasLineEndSlot mit Inlay-Hints und dem
///   Fehlertext am Zeilenende.
/// - Klick springt zur freigebenden Zeile; Überfahren zeigt nach der üblichen
///   Verzögerung einen Tooltip mit dem Weg zur Einstufung (der Zeitgeber dafür
///   läuft nur, solange die Maus auf einer Marke steht).
/// Abschaltbar über editor.ownershipHints (Vorgabe aus; aus = keine Anfrage),
/// nur Problemfälle über editor.ownershipHints.onlyProblems; gehört zum
/// Modulschalter ruleChecks. Ausblenden am Element (#628) je Zeile (Anker ist
/// ihr Text) oder je Datei.</remarks>
unit Atlas.IDE.Rules.Ownership.Hosting.Hints;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI.Editor,
  Atlas.IDE.Rules.Ownership.Contract,
  Atlas.Vcl.Popup.TitledTip;

type
  /// <summary>Letzte normale Prüfung einer Datei im Editor ('' = noch keine) und ihre Zeit.</summary>
  TAtlasOwnershipCheck = record
    FileName: string;
    At: TDateTime;
  end;

  /// <summary>Anfrage im Hintergrund an den laufenden Server; ADone läuft im Hauptthread und nur, solange der Scope
  /// des Moduls offen ist. False = nicht gestartet.</summary>
  TAtlasOwnershipAsk = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Marke an einer Zeile ausgeblendet (#628)? Datei und Rohtext der Zeile als Anker.</summary>
  TAtlasOwnershipHidden = reference to function(const AFileName, AAnchor: string): Boolean;

  /// <summary>Marke an einer Zeile gezeichnet (für „Element ausblenden …“, #628): Datei, Zeile ab 0, Rohtext der
  /// Zeile, Rechteck in Koordinaten des Editors, oberste Zeile und Zeilenhöhe.</summary>
  TAtlasOwnershipPainted = reference to procedure(const AFileName: string; ALine: Integer; const AAnchor: string;
    const ARect: TRect; ATopRow, ALineHeight: Integer);

  /// <summary>Was die Marke von Base braucht; die Shell des Moduls setzt es.</summary>
  TAtlasOwnershipServices = record
    /// <summary>Server fragen (atlas.server.ownership).</summary>
    Ask: TAtlasOwnershipAsk;
    /// <summary>Letzte normale Prüfung einer Datei.</summary>
    LastCheck: TFunc<TAtlasOwnershipCheck>;
    /// <summary>Befunde beim Debuggen ausgeblendet (problems.hideWhileDebugging, #2962)?</summary>
    HiddenWhileDebugging: TFunc<Boolean>;
    Hidden: TAtlasOwnershipHidden;
    Painted: TAtlasOwnershipPainted;
  end;

  TAtlasIdeOwnershipHints = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;

    /// <summary>Lebt, solange die Marke lebt; Antwort und eingereihter Klick prüfen es. Generation zählt jede
    /// Anfrage: eine ältere Antwort zählt nicht mehr.</summary>
    TState = class(TInterfacedObject)
    public
      Alive: Boolean;
      Generation: Integer;
    end;

    /// <summary>Gezeichnete Marke: Rechteck (Koordinaten des Editors), oberste Zeile dabei, ihre Stellen.</summary>
    THit = record
      Rect: TRect;
      TopRow: Integer;
      Line: Integer;
      Marks: TArray<TAtlasOwnershipMark>;
    end;
  private
    FLogic: IAtlasOwnershipLogic;
    FServices: TAtlasOwnershipServices;
    FState: TState;
    FStateRef: IInterface;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FFetch: TAtlasOwnershipFetch;
    /// <summary>Datei, zu der FMarks gehören.</summary>
    FFileName: string;
    FMarks: TArray<TAtlasOwnershipMark>;
    FTexts: TAtlasOwnershipTexts;
    FHits: TArray<THit>;
    FTip: TAtlasTitledTip;
    FHoverTimer: TTimer;
    FHover: Integer;
    FHoverSince: UInt64;
    FHoverScreen: TRect;
    /// <summary>Marken der Datei verwerfen, Abruf zurücksetzen, Tooltip verbergen und neu zeichnen lassen.</summary>
    procedure Clear;
    /// <summary>Nach einer neuen Prüfung der Datei AFileName den Server nach den Stellen fragen.</summary>
    procedure AskIfDue(const AFileName: string);
    /// <summary>Antwort AJson zur Anfrage AGeneration übernehmen; veraltete oder leere Antworten ändern
    /// nichts.</summary>
    procedure Answered(AGeneration: Integer; const AFileName, AJson: string);
    /// <summary>Nach dem Zeichnen einer Zeile ihre Marken an das Zeilenende malen.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Stellen der Zeile von AContext (fragt bei Bedarf neu); nil ohne Marke.</summary>
    function LineMarks(const AContext: INTACodeEditorPaintContext; out ALine: string): TArray<TAtlasOwnershipMark>;
    /// <summary>Marken AMarks der Zeile ALine im Ton der Zeile ans Zeilenende zeichnen und als Treffer
    /// merken.</summary>
    procedure PaintMarks(const ARect: TRect; const AContext: INTACodeEditorPaintContext; const ALine: string;
      const AMarks: TArray<TAtlasOwnershipMark>);
    /// <summary>Gezeichnete Marke AHit merken; nach dem Rollen verfallen die alten.</summary>
    procedure Remember(const AHit: THit);
    /// <summary>Index der Marke unter dem Punkt (AX, AY); -1 ohne.</summary>
    function HitAt(AX, AY: Integer): Integer;
    /// <summary>Steht die Marke AHit noch so im Editor, wie sie gezeichnet wurde?</summary>
    function StillShown(const AHit: THit): Boolean;
    /// <summary>Klick im Editor: auf einer Marke zur freigebenden Zeile springen.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Maus im Editor bewegt: Tooltip der Marke darunter vorbereiten oder verbergen.</summary>
    procedure EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
    /// <summary>Takt des Tooltips: nach der Verzögerung zeigen, beim Verlassen verbergen.</summary>
    procedure HoverTick(Sender: TObject);
    /// <summary>Tooltip verbergen und den Takt anhalten.</summary>
    procedure HideTip;
  public
    /// <summary>ALogic liest und entscheidet; AServices.Ask antwortet nur, solange der Scope des Moduls offen ist.
    /// </summary>
    constructor Create(const ALogic: IAtlasOwnershipLogic; const AServices: TAtlasOwnershipServices);
    destructor Destroy; override;
    /// <summary>Nach geänderten Einstellungen neu zeichnen; aus = Marken weg, ein laufender Abruf zählt nicht mehr.
    /// </summary>
    procedure ApplySettings;
    /// <summary>Marken zeichnen und fragen? editor.ownershipHints an, Atlas an, Prüfung nicht gesperrt.</summary>
    function Wanted: Boolean;
    /// <summary>Texte in der Sprache der IDE.</summary>
    class function Texts: TAtlasOwnershipTexts; static;
    /// <summary>Gründe je Art und Behälter in der Sprache der IDE (Teil von Texts).</summary>
    class procedure AddReasons(var ATexts: TAtlasOwnershipTexts); static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.CloseRules,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Rules.Ownership.Hosting.Settings,
  Atlas.IDE.Rules.Ownership.Hosting.Texts,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style;

const
  cTimeoutMs = 20000;
  cHoverTickMs = 100;
  /// <summary>Anteil des Tons an Rahmen und Füllung der Marke wie bei der Code Lens der Kennzahlen.</summary>
  cPillBorder = 0.3;
  cPillFill = 0.1;

{ TAtlasIdeOwnershipHints.TEvents }

function TAtlasIdeOwnershipHints.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasIdeOwnershipHints.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ Hilfen }

/// <summary>Antwort an die Marke, solange sie lebt (Regel 3); eigene Routine, damit die Referenz nur Zustand,
/// Generation und Datei einfängt.</summary>
function AnswerFor(AHints: TAtlasIdeOwnershipHints; const AState: IInterface; AGeneration: Integer;
  const AFileName: string): TProc<string>;
var
  mHints: TAtlasIdeOwnershipHints;
  mState: IInterface;
  mGeneration: Integer;
  mFileName: string;
begin
  mHints := AHints;
  mState := AState;
  mGeneration := AGeneration;
  mFileName := AFileName;
  Result :=
    procedure(AJson: string)
    begin
      if TAtlasIdeOwnershipHints.TState(mState as TObject).Alive then
      begin
        mHints.Answered(mGeneration, mFileName, AJson);
      end;
    end;
end;

{ TAtlasIdeOwnershipHints }

constructor TAtlasIdeOwnershipHints.Create(const ALogic: IAtlasOwnershipLogic;
  const AServices: TAtlasOwnershipServices);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FLogic := ALogic;
  FServices := AServices;
  FState := TState.Create;
  FState.Alive := True;
  FStateRef := FState;
  FIndex := -1;
  FHover := -1;
  FTexts := Texts;
  FTip := TAtlasTitledTip.Create(nil);
  FTip.GuardFeature := TAtlasFeature.Problems;
  FHoverTimer := TTimer.Create(nil);
  FHoverTimer.Enabled := False;
  FHoverTimer.Interval := cHoverTickMs;
  FHoverTimer.OnTimer := HoverTick;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  FEvents.OnEditorMouseMove := EditorMouseMove;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  if Wanted then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
end;

destructor TAtlasIdeOwnershipHints.Destroy;
var
  mServices: INTACodeEditorServices;
  mShowing: Boolean;
begin
  FState.Alive := False;
  FStateRef := nil;
  FHoverTimer.Free;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
    FEvents.OnEditorMouseDown := nil;
    FEvents.OnEditorMouseMove := nil;
  end;
  FEventsRef := nil;
  FTip.Free;
  mShowing := FMarks <> nil;
  FMarks := nil;
  FHits := nil;
  FServices := Default(TAtlasOwnershipServices);
  if mShowing then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
  inherited Destroy;
end;

procedure TAtlasIdeOwnershipHints.Clear;
var
  mShowing: Boolean;
begin
  mShowing := FMarks <> nil;
  Inc(FState.Generation);
  FFetch.Reset;
  FFileName := '';
  FMarks := nil;
  FHits := nil;
  HideTip;
  if mShowing then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
end;

procedure TAtlasIdeOwnershipHints.AskIfDue(const AFileName: string);
var
  mCheck: TAtlasOwnershipCheck;
begin
  mCheck := FServices.LastCheck();
  if not FLogic.Due(FFetch, AFileName, mCheck.FileName, mCheck.At) then
  begin
    Exit;
  end;
  // Auch ohne Server gilt der Stand als gefragt: Die nächste Prüfung fragt erneut, nicht jede gezeichnete Zeile.
  FFetch := FLogic.Asked(AFileName, mCheck.FileName, mCheck.At);
  Inc(FState.Generation);
  FServices.Ask(cAtlasOwnershipCommand, FLogic.Arguments(TLspSessionJson.PathToUri(AFileName)), cTimeoutMs,
    AnswerFor(Self, FStateRef, FState.Generation, AFileName));
end;

procedure TAtlasIdeOwnershipHints.Answered(AGeneration: Integer; const AFileName, AJson: string);
begin
  if (AGeneration <> FState.Generation) or not Wanted then
  begin
    Exit;
  end;
  // Keine Antwort (Zeitgrenze, Fehler): die bisherigen Marken der Datei bleiben, ihr Zeilentext schützt sie.
  if AJson = '' then
  begin
    Exit;
  end;
  FFileName := AFileName;
  FMarks := FLogic.Parse(AJson);
  FHits := nil;
  HideTip;
  TAtlasIdeEditorRefresh.RepaintTop;
end;

procedure TAtlasIdeOwnershipHints.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLine: string;
  mMarks: TArray<TAtlasOwnershipMark>;
begin
  if BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    if Wanted then
    begin
      mMarks := LineMarks(Context, mLine);
      if mMarks <> nil then
      begin
        PaintMarks(Rect, Context, mLine, mMarks);
      end;
    end
    else if FMarks <> nil then
    begin
      Clear;
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

function TAtlasIdeOwnershipHints.LineMarks(const AContext: INTACodeEditorPaintContext;
  out ALine: string): TArray<TAtlasOwnershipMark>;
begin
  Result := nil;
  ALine := '';
  if (AContext.LineState = nil) or (AContext.EditView = nil) or (AContext.EditView.Buffer = nil) or
    not FLogic.MarksFile(AContext.FileName) then
  begin
    Exit;
  end;
  AskIfDue(AContext.FileName);
  if TPathKeys.Same(AContext.FileName, FFileName) then
  begin
    ALine := AContext.LineState.Text;
    Result := FLogic.AtLine(FLogic.Visible(FMarks, TAtlasOwnershipSettings.Current.OwnershipHintsOnlyProblems),
      AContext.LogicalLineNum - 1, ALine);
  end;
  // Ausgeblendet am Element (#628): Anker ist der Text der Zeile.
  if (Result <> nil) and FServices.Hidden(AContext.FileName, ALine) then
  begin
    Result := nil;
  end;
end;

procedure TAtlasIdeOwnershipHints.PaintMarks(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const ALine: string; const AMarks: TArray<TAtlasOwnershipMark>);
var
  mSlot: TAtlasLineEndSlot;
  mBack, mTone: TAtlasColor;
  mColors: TAtlasColors;
  mHit: THit;
begin
  mSlot := TAtlasLineEndSlot.Take(Self, AContext, ARect, ALine);
  mBack := TAtlasIdeStyle.SampleBack(AContext.Canvas, mSlot.Left, ARect.Top + 1);
  mColors := TAtlasColors.ForBackground(mBack);
  case FLogic.LineTone(AMarks) of
    TAtlasOwnershipTone.Safe:
      mTone := mColors.Add;
    TAtlasOwnershipTone.Never:
      mTone := mColors.Error;
  else
    mTone := mColors.Warn;
  end;
  mHit := Default(THit);
  mHit.Rect := mSlot.Paint(ARect, FLogic.LineCaption(AMarks, FTexts),
    TAtlasLensPillStyle.Create(mTone, mBack, cPillBorder, cPillFill, []));
  mSlot.Done(mHit.Rect.Right);
  mHit.TopRow := AContext.EditView.TopRow;
  mHit.Line := AContext.LogicalLineNum - 1;
  mHit.Marks := AMarks;
  Remember(mHit);
  FServices.Painted(AContext.FileName, mHit.Line, ALine, mHit.Rect, mHit.TopRow, ARect.Height);
end;

/// <summary>Marke merken; ersetzt die derselben Zeile und vergisst die einer anderen obersten Zeile.</summary>
procedure TAtlasIdeOwnershipHints.Remember(const AHit: THit);
var
  mIndex, mFirstTop: Integer;
  mLines: TArray<Integer>;
begin
  mFirstTop := -1;
  if FHits <> nil then
  begin
    mFirstTop := FHits[0].TopRow;
  end;
  if FLogic.ForgetsHits(FHits <> nil, mFirstTop, AHit.TopRow) then
  begin
    FHits := nil;
    HideTip;
  end;
  SetLength(mLines, Length(FHits));
  for mIndex := 0 to High(FHits) do
  begin
    mLines[mIndex] := FHits[mIndex].Line;
  end;
  mIndex := FLogic.SameLine(mLines, AHit.Line);
  if mIndex >= 0 then
  begin
    FHits[mIndex] := AHit;
    Exit;
  end;
  SetLength(FHits, Length(FHits) + 1);
  FHits[High(FHits)] := AHit;
end;

function TAtlasIdeOwnershipHints.HitAt(AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FHits) do
  begin
    if PtInRect(FHits[mIndex].Rect, Point(AX, AY)) and StillShown(FHits[mIndex]) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Steht die Marke noch dort: gleiche Datei vorn, nicht gescrollt.</summary>
function TAtlasIdeOwnershipHints.StillShown(const AHit: THit): Boolean;
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil) and TPathKeys.Same(mView.Buffer.FileName, FFileName) and
    (mView.TopRow = AHit.TopRow);
end;

procedure TAtlasIdeOwnershipHints.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  mHit, mLine: Integer;
begin
  try
    if not FLogic.ClickJumps(Button = mbLeft, Shift * [ssShift, ssAlt, ssCtrl] <> [], FHits <> nil, Wanted) then
    begin
      Exit;
    end;
    mHit := HitAt(X, Y);
    if mHit < 0 then
    begin
      Exit;
    end;
    HideTip;
    mLine := FLogic.JumpLine(FHits[mHit].Marks);
    if mLine >= 0 then
    begin
      // Erst nach dem Loslassen: Solange die Taste gedrückt ist, markiert der Editor bis zur Sprungstelle.
      TAtlasIdeNavigation.JumpAfterClick(TAtlasFeature.Problems, FFileName, mLine, 0, nil);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

procedure TAtlasIdeOwnershipHints.EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
var
  mHit: Integer;
begin
  try
    mHit := -1;
    if (Editor <> nil) and (FHits <> nil) then
    begin
      mHit := HitAt(X, Y);
    end;
    if mHit < 0 then
    begin
      // Über dem Tooltip selbst bleibt er offen (HoverTick).
      if not FTip.IsShown or not PtInRect(FTip.BoundsRect, Mouse.CursorPos) then
      begin
        HideTip;
      end;
      Exit;
    end;
    if mHit = FHover then
    begin
      Exit;
    end;
    HideTip;
    FHover := mHit;
    FHoverSince := TThread.GetTickCount64;
    FHoverScreen := TRect.Create(Editor.ClientToScreen(FHits[mHit].Rect.TopLeft),
      Editor.ClientToScreen(FHits[mHit].Rect.BottomRight));
    FHoverTimer.Enabled := True;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

procedure TAtlasIdeOwnershipHints.HoverTick(Sender: TObject);
var
  mCursor: TPoint;
begin
  try
    if (FHover < 0) or (FHover > High(FHits)) then
    begin
      HideTip;
      Exit;
    end;
    mCursor := Mouse.CursorPos;
    // Maus hat die Marke verlassen, ohne dass der Editor es gemeldet hat (anderes Fenster).
    case FLogic.TipStep(PtInRect(FHoverScreen, mCursor) or
      (FTip.IsShown and PtInRect(FTip.BoundsRect, mCursor)), FTip.IsShown, FHoverSince, TThread.GetTickCount64,
      TAtlasCloseRules.cTooltipShowDelayMs) of
      TAtlasOwnershipTipStep.Close:
        HideTip;
      TAtlasOwnershipTipStep.Show:
        begin
          // Farben und Schrift des IDE-Themas, sonst hell im dunklen Editor.
          TAtlasIdeStyle.Apply(FTip, FHoverScreen);
          FTip.ShowNote(FLogic.TipTitle(FHits[FHover].Marks, FTexts),
            FLogic.TipText(FHits[FHover].Marks, FTexts),
            Point(FHoverScreen.Left, FHoverScreen.Bottom + 2));
        end;
    end;
  except
    on E: Exception do
    begin
      HideTip;
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
    end;
  end;
end;

procedure TAtlasIdeOwnershipHints.HideTip;
begin
  FHover := -1;
  if FHoverTimer <> nil then
  begin
    FHoverTimer.Enabled := False;
  end;
  if (FTip <> nil) and FTip.IsShown then
  begin
    FTip.HidePopup;
  end;
end;

procedure TAtlasIdeOwnershipHints.ApplySettings;
begin
  FTexts := Texts;
  if not Wanted then
  begin
    Clear;
    Exit;
  end;
  // An und aus von „nur Problemfälle“ zeichnet nur neu; die Antwort enthält alle Stellen.
  TAtlasIdeEditorRefresh.RepaintTop;
end;

function TAtlasIdeOwnershipHints.Wanted: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  // Beim Debuggen wie die Befunde ausblenden (#2962): Der Text am Zeilenende verdeckt sonst die Debug-Werte. Die
  // Befundanzeige zeichnet beim Wechsel den Editor neu, das deckt auch diese Marken ab.
  Result := FLogic.Wanted(mSettings.Enabled, TAtlasOwnershipSettings.From(mSettings).OwnershipHints,
    TAtlasGuard.Disabled(TAtlasFeature.Problems))
    and not FServices.HiddenWhileDebugging();
end;

class function TAtlasIdeOwnershipHints.Texts: TAtlasOwnershipTexts;
begin
  Result := Default(TAtlasOwnershipTexts);
  Result.Labels[TAtlasOwnershipKind.InDestroy] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipDestroy);
  Result.Labels[TAtlasOwnershipKind.InFinally] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipFinally);
  Result.Labels[TAtlasOwnershipKind.Freed] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipFreed);
  Result.Labels[TAtlasOwnershipKind.Owner] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipOwner);
  Result.Labels[TAtlasOwnershipKind.OwnedList] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipOwnedList);
  Result.Labels[TAtlasOwnershipKind.RefCounted] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipInterface);
  Result.Labels[TAtlasOwnershipKind.Returned] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipReturned);
  Result.Labels[TAtlasOwnershipKind.Passed] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipPassed);
  Result.Labels[TAtlasOwnershipKind.Unknown] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipUnknown);
  Result.Labels[TAtlasOwnershipKind.Never] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipNever);
  Result.Labels[TAtlasOwnershipKind.FreedBy] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipFreedBy);
  Result.Labels[TAtlasOwnershipKind.TakenBy] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipTakenBy);
  Result.Labels[TAtlasOwnershipKind.Lent] := TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipLent);
  Result.FreedIn := TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipFreedIn);
  Result.PassedSomewhere := TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipPassedSomewhere);
  AddReasons(Result);
  Result.Title := TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipTipTitle);
  Result.Jump := TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipTipJump);
end;

class procedure TAtlasIdeOwnershipHints.AddReasons(var ATexts: TAtlasOwnershipTexts);
begin
  ATexts.Reasons[TAtlasOwnershipKind.InDestroy] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyDestroy);
  ATexts.Reasons[TAtlasOwnershipKind.InFinally] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyFinally);
  ATexts.Reasons[TAtlasOwnershipKind.Freed] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyFreed);
  ATexts.Reasons[TAtlasOwnershipKind.Owner] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyOwner);
  ATexts.Reasons[TAtlasOwnershipKind.OwnedList] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyOwnedList);
  ATexts.Reasons[TAtlasOwnershipKind.RefCounted] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyInterface);
  ATexts.Reasons[TAtlasOwnershipKind.Returned] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyReturned);
  ATexts.Reasons[TAtlasOwnershipKind.Passed] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyPassed);
  ATexts.Reasons[TAtlasOwnershipKind.Unknown] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyUnknown);
  ATexts.Reasons[TAtlasOwnershipKind.Never] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyNever);
  ATexts.Reasons[TAtlasOwnershipKind.FreedBy] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyFreedBy);
  ATexts.Reasons[TAtlasOwnershipKind.TakenBy] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyTakenBy);
  ATexts.Reasons[TAtlasOwnershipKind.Lent] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyLent);
  ATexts.ContainerLabels[TAtlasOwnershipContainer.OwnsElements] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipOwnsElements);
  ATexts.ContainerLabels[TAtlasOwnershipContainer.ElementsOwned] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipElementsOwned);
  ATexts.ContainerReasons[TAtlasOwnershipContainer.OwnsElements] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyOwnsElements);
  ATexts.ContainerReasons[TAtlasOwnershipContainer.ElementsOwned] :=
    TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId.OwnershipWhyElementsOwned);
end;

end.
