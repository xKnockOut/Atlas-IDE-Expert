/// <summary>Hover-Tooltip im Editor: Maus, Tasten, Zeitgeber und Anfrage an den Server im Hintergrund.</summary>
/// <remarks>
/// Hover-Tooltip im Editor (#442) über die Code-Editor-API (ToolsAPI.Editor):
///   - Mausbewegung im Editor → Bezeichner unter der Maus (Zeile, Wortgrenzen).
///   - Nach 500 ms Verweilen auf demselben Bezeichner: textDocument/hover (im Hintergrund; die IDE wartet nie auf den
///     Server)
///     (TLspSession.HoverResponseAt) und Tooltip unter dem Wort (Kurzform).
///   - Schließen 300 ms nachdem die Maus Bezeichner und Tooltip verlassen hat;
///     sofort bei Taste (außer Umschalt, Strg, Alt allein), Mausklick, Scrollen,
///     Größenänderung, IDE inaktiv (ein Wächter prüft das, solange der Tooltip
///     offen ist, #414).
/// Navigation über Typen (#588):
///   - Klick auf einen Typ (Deklaration, Kette, Pfad) zeigt dessen Inhalt im
///     selben Fenster (Hover über den Fundort, TAtlasHoverHistory) und heftet
///     den Tooltip an: Dann schließt er nur mit Esc oder Klick in den Editor.
///   - Strg+Klick springt zur Deklaration und schließt.
///   - Tasten über den gemeinsamen Hook, solange der Tooltip sichtbar ist:
///     Esc schließt; angeheftet Rücktaste bzw. Alt+← zurück; angeheftet oder mit
///     der Maus über dem Tooltip F12, Umschalt+F12, Strg+C und F1 für den
///     angezeigten Typ.
/// Probleme (#398): Liegt unter der Maus ein Problem, zeigt der Tooltip es oben
/// an, auch ohne Bezeichner (dann nur das Problem). Aktionen unter einem
/// uses-Hinweis (#621) gehen über OnProblemAction mit der Kennung der
/// Code-Aktion (uses.remove, uses.removeAll, uses.move) an die Befehle.
/// Befund-Hover (#909): Die Aktionszeile unter Regelbefunden
/// (hover.problemActions) meldet rule.fix, rule.suppressLine und
/// rule.configure (öffnet die Einstellungsseite auf der Regel). Angeheftet oder
/// mit der Maus über dem Tooltip wendet Alt+Enter die Korrektur an, Tab und
/// Umschalt+Tab markieren die Aktionen, Enter löst die markierte aus.
/// Debuggen (#891): Ist der Prozess angehalten, wertet Atlas den Ausdruck unter
/// der Maus über den Debugger der IDE aus (IAtlasDebugValueSource des Moduls Debugger) und zeigt den
/// Wert ganz oben; ohne Antwort des Servers nur den Wert. Antwortet der Debugger
/// verzögert, steht dort „wird ausgewertet …“, bis der Wert kommt. Schalter
/// debug.hoverValues (DebugHoverValues). Für Listen, Datenmengen, Farben und
/// die anderen Arten aus debug.visualizers.types bereiten die Visualisierer
/// (#835) den Wert auf, sobald der Server den Typ gemeldet hat; das gilt auch
/// unter Win64, wo die Visualisierer der IDE nicht laufen. Den Ersatztext gibt
/// OnVisualize (die Debug-Schicht setzt es, der Tooltip kennt sie nicht).
/// Aufklappen (#895): Zeilen und alten Wert liefert IAtlasDebugValueDetails
/// des Moduls Debugger; mit der Maus über dem Tooltip wählen ↑/↓ eine Zeile,
/// → klappt auf, ← zu; Rechtsklick bietet die Aktionen der Zeile an.
/// Scheitert die Auswertung mit „kein Zugriff“ (#840), kommen Ursache und
/// Korrekturen aus derselben Quelle.
/// Die IDE zeigt dann keinen eigenen Tooltip: GetHintText und GetHelpInsightHtml
/// liefern '' (Manager). Bedient Atlas die Datei nicht (Hauptschalter, Server
/// fehlt, Sicherung), übernimmt die IDE und der Atlas-Tooltip bleibt zu.
/// Mitlaufender Kopf: Er verdeckt die obersten Zeilen. Steht die Maus auf ihm,
/// gilt der Quelltext, den er zeigt (Bezeichner im Kopf), nie die verdeckte
/// Zeile darunter; wo er keinen zeigt (Zusammenfassung „A › B“, Einrückung,
/// gekürzte Parameterliste), kommt kein Tooltip.
/// Delphi 12 (#281): Tastatur-Ereignisse des Code-Editors gibt es erst ab
/// Delphi 13 (INTACodeEditorEvents370). Dort schließt der Tooltip über den
/// Tastatur-Hook, solange er sichtbar ist.</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.Editor;
interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.ToolsApi.Editor.CloseRules,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Editor.Hover.Hosting.EditorContent,
  Atlas.IDE.Editor.Hover.Hosting.IdeHelpInsight;

type
  /// <summary>Stelle unter der Maus im Editor: Zeile (1-basiert), Spalte und sichtbare Zeile des Editors, Index im
  /// Zeilentext (0-basiert).</summary>
  TAtlasHoverMousePos = record
    State: INTACodeEditorState;
    Editor: TWinControl;
    View: IOTAEditView;
    Line: Integer;
    Column: Integer;
    VisibleLine: Integer;
    Index: Integer;
    Text: string;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Was am Mauspunkt im Editor liegt: kein mitlaufender Kopf; Kopf mit Quelltext an dieser Stelle; Kopf
  /// ohne Quelltext.</summary>
  TAtlasHoverStickyHit = (None, Source, Covered);
  {$SCOPEDENUMS OFF}

  /// <summary>Quelltext unter dem mitlaufenden Kopf an AX, AY in AView: Zeile ALine (1-basiert) und Index AIndex im
  /// Zeilentext; die Komposition setzt die Leiste ein.</summary>
  TAtlasHoverStickySource = reference to function(const AView: IOTAEditView; AX, AY, AColumn: Integer;
    out ALine, AIndex: Integer): TAtlasHoverStickyHit;

  /// <summary>Hover-Tooltip im Editor: Editor-Ereignisse, Tasten und Zeitgeber.</summary>
  TAtlasEditorHover = class(TAtlasEditorHoverActions)
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
    end;

    THoverKeys = class(TAtlasKeyClient)
    private
      FOwner: TAtlasEditorHover;
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    public
      /// <summary>Tasten des Tooltips für AOwner; nach Vervollständigung und Parameter-Hint an der Reihe.</summary>
      constructor Create(AOwner: TAtlasEditorHover);
    end;
  public const
    /// <summary>Nach Vervollständigung (0) und Parameter-Hint (10).</summary>
    cKeyPriority = 20;
  private
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FKeys: THoverKeys;
    FShowTimer: TTimer;
    FHideTimer: TTimer;
    FWatchTimer: TTimer;
    // Anfrage an den Server im Hintergrund: Die IDE friert nie ein, auch wenn er langsam ist.
    // FRequest zählt die Anfragen; nur die jüngste wird angezeigt.
    FRequest: Integer;
    FWorkers: TAtlasWorkerSlot;
    // Fenster beim Anzeigen (Fokus, Datei, oberste Zeile); TAtlasCloseRules vergleicht damit.
    FShown: TAtlasEditorWindowState;
    // Blendet Help Insight der IDE aus, solange der Atlas-Tooltip gilt (Delphi 12 merkt sich den Schalter nicht).
    FHelpInsight: TAtlasIdeHelpInsightGuard;
    FStickySource: TAtlasHoverStickySource;
    /// <summary>Fokus, Datei und oberste Zeile des oberen Editors, zum Vergleich mit dem Stand beim Anzeigen.</summary>
    function WindowState: TAtlasEditorWindowState;
    /// <summary>Wächter für Help Insight der IDE anlegen.</summary>
    procedure CreateHelpInsightGuard;
    /// <summary>Maus im Editor: Wort oder Problem unter ihr bestimmen und den Tooltip zeigen bzw. schließen.</summary>
    procedure EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
    /// <summary>Stelle unter der Maus in einer Datei, die Atlas bedient; False sonst.</summary>
    function MousePos(const AEditor: TWinControl; AX, AY: Integer; out APos: TAtlasHoverMousePos): Boolean;
    /// <summary>Schlüssel des Bezeichners an APos ('' ohne); ein neuer setzt Wort, Ausdruck und Wortrechteck.
    /// </summary>
    function WordKey(const APos: TAtlasHoverMousePos): string;
    /// <summary>Schlüssel eines Problems ohne Bezeichner an APos ('' ohne), etwa ein fehlendes Semikolon.</summary>
    function ProblemKey(const APos: TAtlasHoverMousePos): string;
    /// <summary>Zeitgeber nach dem Schlüssel unter der Maus: anzeigen, offen lassen oder schließen.</summary>
    procedure TrackKey(const AKey: string);
    /// <summary>Mausklick im Editor schließt den Tooltip.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    {$IF CompilerVersion >= 37.0}
    /// <summary>Taste im Editor schließt den Tooltip; Umschalt, Strg und Alt allein nicht.</summary>
    procedure EditorKeyDown(const Editor: TWinControl; Key: Word; Shift: TShiftState; var Handled: Boolean);
    {$ENDIF}
    /// <summary>Scrollen im Editor schließt den Tooltip.</summary>
    procedure EditorScrolled(const Editor: TWinControl; const Direction: TCodeEditorScrollDirection);
    /// <summary>Größenänderung des Editors schließt den Tooltip.</summary>
    procedure EditorResized(const Editor: TWinControl);
    /// <summary>Zeigt die Antwort AData samt Problemen und Debug-Wert, solange die Maus noch über dem Editor
    /// steht.</summary>
    procedure ShowData(const AData: TAtlasHoverData);
    /// <summary>Pause vorbei: Probleme und Debug-Wert holen und den Hover beim Server anfragen bzw. nur die Probleme
    /// zeigen.</summary>
    procedure ShowTimerTick(Sender: TObject);
    /// <summary>textDocument/hover im Hintergrund; das Ergebnis zeigt ShowData im Hauptthread.</summary>
    procedure RequestHover(ASession: TLspSession);
    /// <summary>Schließt den Tooltip, wenn die Maus Wort und Tooltip verlassen hat und er nicht angeheftet
    /// ist.</summary>
    procedure HideTimerTick(Sender: TObject);
    /// <summary>Schließt den Tooltip, wenn Anwendung, Editor-Tab, Fokus oder Scrollstand sich geändert haben.</summary>
    procedure WatchTimerTick(Sender: TObject);
    /// <summary>Zustand des Tooltips für die Tastenauswahl (TAtlasHoverKeys).</summary>
    function KeyState: TAtlasHoverKeyState;
    /// <summary>Will der Tooltip die Taste? Ohne Tastatur-Ereignisse des Editors schließen andere Tasten
    /// danach.</summary>
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Pfeile im aufgeklappten Debug-Wert (#895): wählen, → auf-, ← zuklappen.</summary>
    procedure DebugTreeKey(ACommand: TAtlasHoverKeyCommand);
    /// <summary>Gibt die Taste an den Tooltip; Fehler gehen an die Sicherung.</summary>
    procedure HandleKey(AKey: Word; AShift: TShiftState);
  public
    /// <summary>ARules: Entscheidungen ohne Fenster (Atlas.IDE.Editor.Hover.Providers.Rules).</summary>
    constructor Create(const ASession: TAtlasHoverSessionFunc; const ARules: IAtlasHoverRules;
      const ALog: TAtlasHoverLogFunc; const AProblemsAt: TAtlasHoverProblemsFunc;
      const AHandles: TAtlasHoverHandlesFunc; const AServices: TAtlasHoverServices);
    destructor Destroy; override;
    procedure Hide; override;
    /// <summary>Laufende Anfragen abwarten, bevor die Sitzung wegfällt (Neustart, Abschalten).
    /// Ihre Ergebnisse zeigt der Tooltip nicht mehr. Nur im Hauptthread.</summary>
    procedure Shutdown;
    /// <summary>Mitlaufender Kopf über dem Editor; ohne Wert gilt überall TAtlasHoverStickyHit.None.</summary>
    property StickySource: TAtlasHoverStickySource read FStickySource write FStickySource;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Winapi.Windows,
  Vcl.Forms,
  Atlas.Plugin.Hover.DebugValue,
  Atlas.IDE.Editor.Hover.Hosting.Settings,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.IDE.Editor.Hover.Hosting.ProbeValue,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Editor.Settings;

{ TAtlasEditorHover.TEvents }

function TAtlasEditorHover.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevWindowEvents, cevMouseEvents];
  {$IF CompilerVersion >= 37.0}
  Include(Result, cevKeyboardEvents);
  {$ENDIF}
end;

{ TAtlasEditorHover.THoverKeys }

constructor TAtlasEditorHover.THoverKeys.Create(AOwner: TAtlasEditorHover);
begin
  inherited Create(cKeyPriority);
  FOwner := AOwner;
end;

function TAtlasEditorHover.THoverKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := FOwner.WantsKey(AKey, AShift);
  {$IF CompilerVersion < 37.0}
  // Ohne Tastatur-Ereignisse des Editors: andere Tasten schließen nach der Verarbeitung (wie EditorKeyDown).
  if FOwner.FRules.ClosesAfter(AKey, Result, FOwner.FHistory.Pinned) then
  begin
    TAtlasMainThread.ForceQueue(TAtlasFeature.Hover,
      procedure
      begin
        FOwner.Hide;
      end);
  end;
  {$ENDIF}
end;

procedure TAtlasEditorHover.THoverKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  try
    FOwner.HandleKey(AKey, AShift);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

{ TAtlasEditorHover }

constructor TAtlasEditorHover.Create(const ASession: TAtlasHoverSessionFunc; const ARules: IAtlasHoverRules;
  const ALog: TAtlasHoverLogFunc; const AProblemsAt: TAtlasHoverProblemsFunc; const AHandles: TAtlasHoverHandlesFunc;
  const AServices: TAtlasHoverServices);
const
  cWatchMs = 250;
var
  mServices: INTACodeEditorServices;
begin
  inherited Create(ASession, ARules, ALog, AProblemsAt, AHandles, AServices);
  FIndex := -1;
  FKeys := THoverKeys.Create(Self);
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FShowTimer := TTimer.Create(nil);
  FShowTimer.Enabled := False;
  FShowTimer.Interval := TAtlasCloseRules.cTooltipShowDelayMs;
  FShowTimer.OnTimer := ShowTimerTick;
  FHideTimer := TTimer.Create(nil);
  FHideTimer.Enabled := False;
  FHideTimer.Interval := TAtlasCloseRules.cTooltipHideDelayMs;
  FHideTimer.OnTimer := HideTimerTick;
  FWatchTimer := TTimer.Create(nil);
  FWatchTimer.Enabled := False;
  FWatchTimer.Interval := cWatchMs;
  FWatchTimer.OnTimer := WatchTimerTick;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorMouseMove := EditorMouseMove;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  {$IF CompilerVersion >= 37.0}
  FEvents.OnEditorKeyDown := EditorKeyDown;
  {$ENDIF}
  FEvents.OnEditorScrolled := EditorScrolled;
  FEvents.OnEditorResized := EditorResized;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  CreateHelpInsightGuard;
end;

procedure TAtlasEditorHover.CreateHelpInsightGuard;
begin
  FHelpInsight := TAtlasIdeHelpInsightGuard.Create(FRules,
    function: Boolean
    begin
      Result := TAtlasEditorSettings.Current.Enabled and TAtlasEditorSettings.Current.HoverTooltip;
    end,
    function: string
    var
      mView: IOTAEditView;
    begin
      Result := '';
      mView := TAtlasEditorBuffer.TopView;
      if (mView <> nil) and (mView.Buffer <> nil) then
      begin
        Result := mView.Buffer.FileName;
      end;
    end,
    function(AFileName: string): Boolean
    begin
      Result := Handles(AFileName);
    end);
end;

destructor TAtlasEditorHover.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  FreeAndNil(FHelpInsight);
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  TAtlasKeyHook.Remove(FKeys);
  if FEvents <> nil then
  begin
    FEvents.OnEditorMouseMove := nil;
    FEvents.OnEditorMouseDown := nil;
    {$IF CompilerVersion >= 37.0}
    FEvents.OnEditorKeyDown := nil;
    {$ENDIF}
    FEvents.OnEditorScrolled := nil;
    FEvents.OnEditorResized := nil;
  end;
  FEventsRef := nil;
  // Laufende Anfragen zeigen nichts mehr; auf sie warten, bevor die Sitzung wegfällt.
  if FAlive <> nil then
  begin
    FAlive.Alive := False;
  end;
  if FWorkers <> nil then
  begin
    FWorkers.Stop(TAtlasWorkerSlot.cWaitForever);
  end;
  FreeAndNil(FWorkers);
  FShowTimer.Free;
  FHideTimer.Free;
  FWatchTimer.Free;
  FKeys.Free;
  inherited Destroy;
end;

procedure TAtlasEditorHover.Hide;
begin
  FWatchTimer.Enabled := False;
  FShowTimer.Enabled := False;
  FHideTimer.Enabled := False;
  TAtlasKeyHook.Remove(FKeys);
  inherited Hide;
end;

function TAtlasEditorHover.WindowState: TAtlasEditorWindowState;
var
  mView: IOTAEditView;
begin
  Result := Default(TAtlasEditorWindowState);
  Result.AppActive := Application.Active;
  Result.Focus := GetFocus;
  mView := TAtlasEditorBuffer.TopView;
  if mView = nil then
  begin
    Exit;
  end;
  Result.TopRow := mView.TopRow;
  Result.Rows := mView.ViewSize.cy;
  if mView.Buffer <> nil then
  begin
    Result.FileName := mView.Buffer.FileName;
  end;
end;

procedure TAtlasEditorHover.EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
var
  mPos: TAtlasHoverMousePos;
  mKey: string;
begin
  // Durch die Sicherung abgeschaltet (#493).
  if TAtlasGuard.Disabled(TAtlasFeature.Hover) then
  begin
    Exit;
  end;
  try
    if not TAtlasEditorSettings.Current.Enabled or not TAtlasEditorSettings.Current.HoverTooltip then
    begin
      Exit;
    end;
    // Angeheftet: Der Tooltip bleibt, bis Esc oder ein Klick in den Editor ihn schließt (#588).
    if FHistory.Pinned and FTip.IsShown then
    begin
      Exit;
    end;
    mKey := '';
    if MousePos(Editor, X, Y, mPos) then
    begin
      mKey := WordKey(mPos);
      if mKey = '' then
      begin
        mKey := ProblemKey(mPos);
      end;
    end;
    // Help Insight der IDE entscheidet nach dem Editor unter der Maus (auch in Dateien, die Atlas nicht bedient).
    if (FHelpInsight <> nil) and (mPos.View <> nil) and (mPos.View.Buffer <> nil) then
    begin
      FHelpInsight.MouseOver(mPos.View.Buffer.FileName);
    end;
    TrackKey(mKey);
  except
    on E: Exception do
    begin
      Log('Hover: ' + E.Message);
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
    end;
  end;
end;

/// <summary>Steht an AX, AY der mitlaufende Kopf, zeigt APos auf den Quelltext darin (Zeile, Text, Index). False,
/// wo der Kopf keinen zeigt; sonst bleibt APos, wie es ist.</summary>
function StickyPos(const ASource: TAtlasHoverStickySource; var APos: TAtlasHoverMousePos; AX, AY: Integer):
  Boolean;
var
  mLine, mIndex: Integer;
begin
  Result := True;
  if not Assigned(ASource) then
  begin
    Exit;
  end;
  case ASource(APos.View, AX, AY, APos.Column, mLine, mIndex) of
    TAtlasHoverStickyHit.Source:
      begin
        APos.Line := mLine;
        APos.Text := TAtlasEditorBuffer.LineText(APos.View, mLine);
        APos.Index := mIndex;
      end;
    TAtlasHoverStickyHit.Covered:
      Result := False;
  end;
end;

function TAtlasEditorHover.MousePos(const AEditor: TWinControl; AX, AY: Integer; out APos: TAtlasHoverMousePos):
  Boolean;
var
  mServices: INTACodeEditorServices;
begin
  APos := Default(TAtlasHoverMousePos);
  APos.Editor := AEditor;
  Result := Supports(BorlandIDEServices, INTACodeEditorServices, mServices);
  if Result then
  begin
    APos.State := mServices.EditorState[AEditor];
    Result := (APos.State <> nil) and APos.State.PointToCharacterPos(Point(AX, AY), APos.Column, APos.VisibleLine);
  end;
  if not Result then
  begin
    Exit;
  end;
  APos.View := APos.State.View;
  APos.Line := APos.State.LineState[APos.VisibleLine].LogicalLineNum;
  // Nur, wo Atlas die Code Insight übernimmt; sonst zeigt die IDE ihren Tooltip, und es wären zwei.
  Result := (APos.View <> nil) and (APos.View.Buffer <> nil) and (APos.Line > 0) and
    Handles(APos.View.Buffer.FileName);
  if Result then
  begin
    APos.Text := TAtlasEditorBuffer.LineText(APos.View, APos.Line);
    APos.Index := TLspSession.ColumnToIndex(APos.Text, APos.Column, TAtlasEditorBuffer.TabWidth(APos.View.Buffer));
    Result := StickyPos(FStickySource, APos, AX, AY);
  end;
end;

function TAtlasEditorHover.WordKey(const APos: TAtlasHoverMousePos): string;
var
  mStart, mStop: Integer;
  mFirst, mLast: TRect;
begin
  Result := '';
  if not FRules.WordAt(APos.Text, APos.Index, mStart, mStop) then
  begin
    Exit;
  end;
  Result := FRules.WordKey(APos.View.Buffer.FileName, APos.Line, mStart);
  if Result = FKey then
  begin
    Exit;
  end;
  FEditor := APos.Editor;
  FView := APos.View;
  FLine := APos.Line;
  FStart := mStart;
  FMouseCharacter := APos.Index;
  FProblemsOnly := False;
  FDebugExpression := '';
  if TAtlasEditorSettings.Current.DebugHoverValues and DebugStopped then
  begin
    // Mit Aufrufen (#3110): ausgewertet erst mit Erlaubnis, sonst ein Hinweis im Hover.
    FDebugExpression := TAtlasDebugExpression.At(APos.Text, mStart, mStop, True);
  end;
  // Wortrechteck aus der ersten und letzten Spalte des Worts (Bildschirmkoordinaten).
  mFirst := APos.State.GetCharacterPosPx(APos.Column - (APos.Index - mStart), APos.VisibleLine);
  mLast := APos.State.GetCharacterPosPx(APos.Column + (mStop - APos.Index - 1), APos.VisibleLine);
  FWordRect := TRect.Create(APos.Editor.ClientToScreen(mFirst.TopLeft), APos.Editor.ClientToScreen(mLast.BottomRight));
end;

function TAtlasEditorHover.ProblemKey(const APos: TAtlasHoverMousePos): string;
var
  mFirst: TRect;
begin
  Result := '';
  if not Assigned(FProblemsAt) or (Length(FProblemsAt(APos.View.Buffer.FileName, APos.Line - 1, APos.Index)) = 0)
  then
  begin
    Exit;
  end;
  // Kein Bezeichner, aber ein Problem (etwa ein fehlendes Semikolon): nur das Problem zeigen.
  Result := FRules.ProblemKey(APos.View.Buffer.FileName, APos.Line, APos.Index);
  if Result = FKey then
  begin
    Exit;
  end;
  FEditor := APos.Editor;
  FView := APos.View;
  FLine := APos.Line;
  FStart := APos.Index;
  FMouseCharacter := APos.Index;
  FProblemsOnly := True;
  FDebugExpression := '';
  mFirst := APos.State.GetCharacterPosPx(APos.Column, APos.VisibleLine);
  FWordRect := TRect.Create(APos.Editor.ClientToScreen(mFirst.TopLeft),
    APos.Editor.ClientToScreen(mFirst.BottomRight));
end;

procedure TAtlasEditorHover.TrackKey(const AKey: string);
begin
  case FRules.Track(AKey, FShownKey, FKey) of
    TAtlasHoverTrack.Leave:
      begin
        // Kein Bezeichner: offenen Tooltip nach 300 ms schließen, wartenden verwerfen.
        FShowTimer.Enabled := False;
        FKey := '';
        FHideTimer.Enabled := FHideTimer.Enabled or FTip.IsShown;
      end;
    TAtlasHoverTrack.Stay:
      FHideTimer.Enabled := False;
    TAtlasHoverTrack.Restart:
      begin
        FKey := AKey;
        FShowTimer.Enabled := False;
        FShowTimer.Enabled := True;
        FHideTimer.Enabled := FHideTimer.Enabled or FTip.IsShown;
      end;
  end;
end;

procedure TAtlasEditorHover.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  try
    Hide;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHover.EditorScrolled(const Editor: TWinControl; const Direction: TCodeEditorScrollDirection);
begin
  try
    Hide;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHover.EditorResized(const Editor: TWinControl);
begin
  try
    Hide;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHover.ShowData(const AData: TAtlasHoverData);
var
  mView: TAtlasHoverView;
begin
  if (FView = nil) or not Application.Active or not MouseOverEditor then
  begin
    Exit;
  end;
  if not FRules.HasContent(AData.Found, Length(FProblems), FDebugValue.Visible) then
  begin
    Hide;
    Exit;
  end;
  FHistory.Start(AData);
  FUsagesCount := -1;
  TAtlasIdeStyle.Apply(FTip, FWordRect);
  FTip.ProblemActions := TAtlasHoverSettings.Current.HoverProblemActions;
  FTip.HideCompilerCode := not TAtlasEditorSettings.Current.ProblemsShowCompilerCode;
  FTip.MembersMaxLines := TAtlasHoverSettings.Current.HoverMembersMaxLines;
  FTip.SignatureParams := TAtlasHoverSettings.Current.HoverSignatureParams;
  mView := CurrentView;
  FTip.ShowContent(mView, FWordRect);
  TAtlasHoverProbe.Show(FServices.Publish, mView);
  TAtlasKeyHook.Add(FKeys);
  FShownKey := FKey;
  FShown := WindowState;
  FHideTimer.Enabled := False;
  FWatchTimer.Enabled := True;
end;

procedure TAtlasEditorHover.ShowTimerTick(Sender: TObject);
var
  mSession: TLspSession;
begin
  // Durch die Sicherung abgeschaltet (#493).
  if TAtlasGuard.Disabled(TAtlasFeature.Hover) then
  begin
    Exit;
  end;
  FShowTimer.Enabled := False;
  try
    if (FView = nil) or (FKey = '') or not Application.Active then
    begin
      Exit;
    end;
    FProblems := nil;
    FExamples := nil;
    if Assigned(FProblemsAt) then
    begin
      FProblems := FProblemsAt(FView.Buffer.FileName, FLine - 1, FMouseCharacter);
    end;
    EvaluateDebugValue;
    mSession := nil;
    if not FProblemsOnly then
    begin
      mSession := CurrentSession;
    end;
    if mSession = nil then
    begin
      ShowData(Default(TAtlasHoverData));
    end
    else
    begin
      RequestHover(mSession);
    end;
  except
    on E: Exception do
    begin
      Log('Hover: ' + E.Message);
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
    end;
  end;
end;

procedure TAtlasEditorHover.RequestHover(ASession: TLspSession);
var
  mText, mFileName, mKey: string;
  mLine, mCharacter, mRequest: Integer;
  mOwner: TAtlasEditorHover;
  mAlive: TAtlasHoverAlive;
  mAliveRef: IInterface;
  mWorker: TThread;
  mRules: IAtlasHoverRules;
begin
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mText := TAtlasEditorBuffer.Text(FView.Buffer);
  mFileName := FView.Buffer.FileName;
  ASession.Sync(mFileName, mText);
  FWorkers.Prune;
  Inc(FRequest);
  mRequest := FRequest;
  mKey := FKey;
  mLine := FLine - 1;
  mCharacter := FStart;
  mOwner := Self;
  mAlive := FAlive;
  mAliveRef := FAliveRef;
  mRules := FRules;
  mWorker := TThread.CreateAnonymousThread(
    procedure
    var
      mData: TAtlasHoverData;
      mShow: TThreadProcedure;
    begin
      mData := Default(TAtlasHoverData);
      try
        mData := mRules.ReadResponse(ASession.HoverResponseAt(mFileName, mLine, mCharacter, 0));
      except
        // Server langsam oder weg: kein Tooltip, die IDE wartet nie darauf.
        on ELspClientError do
        begin
          mData := Default(TAtlasHoverData);
        end;
      end;
      mShow :=
        procedure
        begin
          // Nur die jüngste Anfrage und nur, solange die Maus noch auf demselben Wort steht.
          if not mAlive.Alive or (mAliveRef = nil) or (mOwner.FRequest <> mRequest) or (mOwner.FKey <> mKey) then
          begin
            Exit;
          end;
          TAtlasGuard.Run(TAtlasFeature.Hover,
            procedure
            begin
              mOwner.ShowData(mData);
            end);
        end;
      // Atlas gehört der Eintrag: beim Entladen verworfen, übersteht aber das Freigeben beendeter Arbeiter.
      TAtlasMainThread.Queue(TAtlasFeature.Hover, mShow);
    end);
  FWorkers.Start(mWorker);
end;


procedure TAtlasEditorHover.HideTimerTick(Sender: TObject);
begin
  try
    FHideTimer.Enabled := False;
    // Angeheftet bleibt der Tooltip; sonst darf die Maus in den Tooltip wandern (#442).
    case FRules.HideStep(FTip.IsShown, FHistory.Pinned, MouseOverTip, Application.Active) of
      TAtlasHoverHideStep.Close:
        Hide;
      TAtlasHoverHideStep.Recheck:
        FHideTimer.Enabled := True;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHover.WatchTimerTick(Sender: TObject);
begin
  try
    // Andere Anwendung im Vordergrund, anderer Editor-Tab, Fokus woanders in der IDE (Objektinspektor,
    // Projektverwaltung …), gescrollt (#414). Größe und Scrollen melden zusätzlich die Editor-Ereignisse.
    if not FTip.IsShown then
    begin
      FWatchTimer.Enabled := False;
    end
    else if TAtlasCloseRules.Tooltip(FShown, WindowState, FHistory.Pinned, MouseOverTip) <>
      TAtlasCloseReason.None then
    begin
      Hide;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

function TAtlasEditorHover.KeyState: TAtlasHoverKeyState;
var
  mData: TAtlasHoverData;
begin
  Result := Default(TAtlasHoverKeyState);
  Result.Shown := FTip.IsShown;
  if not Result.Shown then
  begin
    Exit;
  end;
  mData := FHistory.Current;
  Result.Pinned := FHistory.Pinned;
  Result.CanGoBack := FHistory.CanGoBack;
  Result.MouseOverTip := MouseOverTip;
  Result.HasSelection := FTip.HasSelection;
  Result.HasFix := FTip.HasFix;
  Result.HasProblemActions := FTip.HasProblemActions;
  Result.ProblemActionMarked := FTip.ProblemActionMarked;
  Result.DebugExpandable := FTip.View.DebugValue.Expandable;
  Result.HasLocation := mData.Location.HasLocation;
  Result.HasHelp := mData.DocWiki <> '';
end;

function TAtlasEditorHover.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := FRules.KeyCommand(AKey, AShift, KeyState) <> TAtlasHoverKeyCommand.None;
end;

procedure TAtlasEditorHover.DebugTreeKey(ACommand: TAtlasHoverKeyCommand);
begin
  case ACommand of
    TAtlasHoverKeyCommand.DebugUp:
      FTip.MoveDebugSelection(-1);
    TAtlasHoverKeyCommand.DebugDown:
      FTip.MoveDebugSelection(1);
    TAtlasHoverKeyCommand.DebugExpand:
      FTip.ToggleDebugSelection(True);
  else
    FTip.ToggleDebugSelection(False);
  end;
  // Aktionen gelten der gewählten Zeile: neu berechnen.
  Refresh;
end;

{$IF CompilerVersion >= 37.0}
procedure TAtlasEditorHover.EditorKeyDown(const Editor: TWinControl; Key: Word; Shift: TShiftState;
  var Handled: Boolean);
begin
  try
    // Umschalt, Strg und Alt allein schließen nicht: Strg+Klick und die Kürzel brauchen sie.
    if FRules.IsModifier(Key) then
    begin
      Exit;
    end;
    Hide;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;
{$ENDIF}

procedure TAtlasEditorHover.HandleKey(AKey: Word; AShift: TShiftState);
var
  mCommand: TAtlasHoverKeyCommand;
begin
  mCommand := FRules.KeyCommand(AKey, AShift, KeyState);
  if mCommand = TAtlasHoverKeyCommand.None then
  begin
    Exit;
  end;
  case mCommand of
    TAtlasHoverKeyCommand.Close:
      Hide;
    TAtlasHoverKeyCommand.Back:
      TipBack(nil);
    TAtlasHoverKeyCommand.Navigate:
      Execute(TAtlasHoverAction.Navigate);
    TAtlasHoverKeyCommand.Usages:
      Execute(TAtlasHoverAction.Usages);
    TAtlasHoverKeyCommand.Help:
      Execute(TAtlasHoverAction.Help);
    TAtlasHoverKeyCommand.Copy:
      Execute(TAtlasHoverAction.Copy);
    TAtlasHoverKeyCommand.NextAction:
      FTip.StepProblemAction(True);
    TAtlasHoverKeyCommand.PreviousAction:
      FTip.StepProblemAction(False);
    TAtlasHoverKeyCommand.ApplyFix:
      FTip.ApplyFix;
    TAtlasHoverKeyCommand.ActivateAction:
      FTip.ActivateProblemAction;
  else
    // DebugUp, DebugDown, DebugExpand, DebugCollapse.
    DebugTreeKey(mCommand);
  end;
end;

procedure TAtlasEditorHover.Shutdown;
begin
  // Eingereihte Ergebnisse veralten (Show vergleicht FRequest); die Arbeiter halten die Sitzung als rohen Zeiger.
  // Ohne Hide: Der Tooltip zeigt kopierte Daten, ein Neustart soll ihn nicht schließen.
  Inc(FRequest);
  FWorkers.Stop(TAtlasWorkerSlot.cWaitForever);
  // Ebenso die Anfrage nach einem Klick auf einen Typ (#4580).
  FHasPendingLink := False;
  FLinkRequest.Cancel;
end;

end.
