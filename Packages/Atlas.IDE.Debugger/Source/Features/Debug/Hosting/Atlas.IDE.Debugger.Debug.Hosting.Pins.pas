/// <summary>Angeheftete Debug-Werte (#526) in der IDE: Werte hinter der Zeile im Editor, je Projekt
/// gespeichert.</summary>
/// <remarks>
/// Angeheftete Debug-Werte (#526) in der IDE:
///   - Anheften über „Anheften“ unter dem Wert im Debug-Hover (Actions/Act,
///     über IAtlasDebugValueDetails im Hover). Die Einträge gelten je
///     Projekt (beim Debuggen das gestartete) und stehen in
///     %LOCALAPPDATA%\Atlas\debug-pinned-values.json. Ist die Datei gesperrt,
///     beginnt Atlas leer und überschreibt sie nicht (TAtlasDataFile).
///   - Beim Halt wertet Atlas die Einträge in geöffneten Dateien über
///     TAtlasIdeDebugValueRequest ohne Nebenwirkungen aus (eseNone, Kontext ist Datei
///     und Zeile des Eintrags), im Hauptthread in Zeitscheiben wie die Werte im
///     Editor (#508); auf verzögerte Antworten (LLDB) wartet es höchstens
///     cDeferredTimeoutMs.
///   - Zeichnen: gerahmtes Feld „Ausdruck = Wert ✕“ am Ende der Zeile, hinter
///     den Werten im Editor (TAtlasDebugLineEnd); seit dem vorigen Halt geänderte
///     Werte in der Warnfarbe. Klick auf ✕ löst den Eintrag dauerhaft, aber nur,
///     wenn der Editor noch dieselbe Stelle zeigt wie beim Zeichnen.
///   - Fortsetzen lässt die Felder mit den alten Werten stehen; das Ende der
///     Sitzung blendet sie aus und vergisst die Werte, nicht die Einträge.
/// Ohne debug.pinnedValues ist nichts angemeldet. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Pins;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  ToolsAPI.Editor,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.Pins,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.ValueRequest,
  Atlas.IDE.Debugger.Debug.Hosting.InlineValuePainter,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugPins = class;

  /// <summary>Laufender Teil zu TAtlasIdeDebugPins; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugPinsView = class(TAtlasIdeDebugStopView)
  private
    FOwner: TAtlasIdeDebugPins;
  public const
    /// <summary>Id der Aktion „Anheften“ im Debug-Hover.</summary>
    cPinAction = 526;
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private
    FPins: IAtlasDebugPins;
    FKept: Boolean;
    FMessage: TProc<string>;
    FValues: TAtlasIdeDebugValueRequest;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FStop: Integer;
    /// <summary>Felder zeigen: seit dem ersten Halt der Sitzung bis zu ihrem Ende.</summary>
    FVisible: Boolean;
    FProject: string;
    FQueue: TList<TAtlasDebugPin>;
    FHits: TList<TAtlasPinHit>;
    FStyle: TAtlasInlineValuePainter;
    /// <summary>Legt die Liste an; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    constructor Create(AOwner: TAtlasIdeDebugPins; const AMessage: TProc<string>);
    /// <summary>Lädt die angehefteten Werte; eine unlesbare Datei bleibt unangetastet.</summary>
    procedure Load;
    /// <summary>Speichert die angehefteten Werte, außer die Datei ließ sich nicht lesen.</summary>
    procedure Save;
    /// <summary>Fordert den Wert von APin an; False, wenn keine Auswertung möglich ist.</summary>
    function EvaluateOne(const APin: TAtlasDebugPin): Boolean;
    /// <summary>Übernimmt den Wert AText zu APin und zeichnet die Zeilen neu.</summary>
    procedure ValueArrived(const APin: TAtlasDebugPin; const AText: string; AOk: Boolean);
    /// <summary>Noch am selben Halt und sichtbar?</summary>
    function StillStopped: Boolean;
    /// <summary>Heftet APin an und wertet ihn am Halt gleich aus.</summary>
    procedure Pin(const APin: TAtlasDebugPin);
    /// <summary>Löst APin und entfernt ihn aus der Warteschlange.</summary>
    procedure Unpin(const APin: TAtlasDebugPin);
    /// <summary>Zeichnet die angehefteten Werte hinter den Zeilen.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Klick auf einen angehefteten Wert im Editor.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Merkt die Fläche ARect von APin im Editor von AContext für Klicks.</summary>
    procedure RememberHit(const APin: TAtlasDebugPin; const ARect: TRect;
      const AContext: INTACodeEditorPaintContext);
    /// <summary>Verwirft Flächen, die AEditor gerade mit der Zeile ARect überzeichnet.</summary>
    procedure DropOverpainted(const AEditor: TWinControl; const ARect: TRect);
    /// <summary>Angehefteter Wert, dessen Kreuz in AEditor bei APoint zu sehen ist; False ohne.</summary>
    function HitUnder(const AEditor: TWinControl; const APoint: TPoint; out APin: TAtlasDebugPin): Boolean;
    /// <summary>Darf in AContext gezeichnet werden?</summary>
    function CanPaint(const AContext: INTACodeEditorPaintContext): Boolean;
  protected
    procedure SessionStopped; override;
    procedure SessionEnded; override;
    /// <summary>Jeder Takt wertet ein Stück der Pins aus.</summary>
    procedure Advance; override;
    procedure EvaluateSlice; override;
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugPins = class
  private
    FDebug: TAtlasDebugContext;
    FInstance: TAtlasIdeDebugPinsView;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Beendet den Teil.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.pinnedValues an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Aktionen unter dem Wert im Debug-Hover: „Anheften“, solange der Teil läuft.</summary>
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
    /// <summary>Aktion AAction für AValue an AFileName, ALine (1-basiert).</summary>
    procedure Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer);
    /// <summary>Im selben Halt neu auswerten, etwa nach dem Ändern eines Werts (#868).</summary>
    procedure Reevaluate;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  System.IOUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.LineEnd,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.Text.AppData;

const
  cWhat = 'Angeheftete Werte';
  cFileName = 'debug-pinned-values.json';
  cSliceMs = 30;
  cTickMs = 10;
  cDeferredTimeoutMs = 500;
  /// <summary>Abstand in Pixeln zwischen zwei Feldern einer Zeile.</summary>
  cFieldGap = 6;

function StoreFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    cFileName);
end;

/// <summary>Was AEditor mit der Ansicht AView gerade von AFileName zeigt.</summary>
function PlaceOf(const AEditor: TWinControl; const AView: IOTAEditView; const AFileName: string): TAtlasPinPlace;
begin
  Result.Editor := Pointer(AEditor);
  Result.FileName := AFileName;
  Result.TopRow := AView.TopRow;
  Result.LeftColumn := AView.LeftColumn;
end;

{ TAtlasIdeDebugPinsView.TEvents }

function TAtlasIdeDebugPinsView.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasIdeDebugPinsView.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasIdeDebugPinsView }

constructor TAtlasIdeDebugPinsView.Create(AOwner: TAtlasIdeDebugPins; const AMessage: TProc<string>);
var
  mServices: INTACodeEditorServices;
begin
  FOwner := AOwner;
  inherited Create(AOwner.FDebug);
  FMessage := AMessage;
  FIndex := -1;
  FPins := FOwner.FDebug.ValueLogic.Pins.NewPins();
  FValues := TAtlasIdeDebugValueRequest.Create(FOwner.FDebug, cDeferredTimeoutMs);
  FQueue := TList<TAtlasDebugPin>.Create;
  FHits := TList<TAtlasPinHit>.Create;
  FStyle := TAtlasInlineValuePainter.Create;
  CreateTimer(cTickMs);
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  Load;
end;

destructor TAtlasIdeDebugPinsView.Destroy;
var
  mServices: INTACodeEditorServices;
begin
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
  FreeAndNil(FValues);
  FreeAndNil(FQueue);
  FreeAndNil(FHits);
  FreeAndNil(FStyle);
  FPins := nil;
  FMessage := nil;
  FProject := '';
  inherited Destroy;
end;

procedure TAtlasIdeDebugPinsView.Load;
begin
  // Gesperrt: leer beginnen und die Datei nicht überschreiben; TAtlasDataFile protokolliert ohne Pfad.
  FKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(StoreFile, cWhat,
    function(const AText: string): Boolean
    begin
      Result := FPins.LoadFromText(AText);
    end));
end;

procedure TAtlasIdeDebugPinsView.Save;
begin
  if FKept then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(StoreFile, FPins.ToText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cWhat, E);
  end;
end;

procedure TAtlasIdeDebugPinsView.SessionStopped;
var
  mPin: TAtlasDebugPin;
begin
  FValues.Cancel;
  FQueue.Clear;
  FPins.NewStop;
  FStop := FOwner.FDebug.Session.StopCount;
  FProject := FOwner.FDebug.CurrentProject.FileName;
  FVisible := TAtlasIdeDebugPins.Enabled;
  if not FVisible then
  begin
    Exit;
  end;
  // Nur Einträge in geöffneten Dateien: Die anderen sieht niemand, und jede Auswertung kostet.
  for mPin in FPins.All(FProject) do
  begin
    if TAtlasIdeFiles.BufferOf(mPin.FileName) <> nil then
    begin
      FQueue.Add(mPin);
    end;
  end;
  FTimer.Interval := cTickMs;
  FTimer.Enabled := FQueue.Count > 0;
  TAtlasDebugLineEnd.Invalidate;
end;

procedure TAtlasIdeDebugPinsView.SessionEnded;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FValues.Cancel;
  FQueue.Clear;
  FHits.Clear;
  FPins.EndSession;
  if FVisible then
  begin
    FVisible := False;
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

procedure TAtlasIdeDebugPinsView.Advance;
begin
  EvaluateSlice;
end;

procedure TAtlasIdeDebugPinsView.EvaluateSlice;

var
  mStartedAt: UInt64;
  mChanged, mGoOn: Boolean;
  mPin: TAtlasDebugPin;
begin
  if not StillStopped then
  begin
    FTimer.Enabled := False;
    FQueue.Clear;
    Exit;
  end;
  if FValues.Busy then
  begin
    Exit;
  end;
  mChanged := False;
  mGoOn := True;
  mStartedAt := TAtlasTicks.Now;
  while mGoOn and (FQueue.Count > 0) and (TAtlasTicks.Since(mStartedAt) < cSliceMs) do
  begin
    mPin := FQueue[0];
    FQueue.Delete(0);
    mGoOn := EvaluateOne(mPin);
    mChanged := True;
  end;
  if not FValues.Busy and (FQueue.Count = 0) then
  begin
    FTimer.Enabled := False;
  end;
  if mChanged then
  begin
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

function TAtlasIdeDebugPinsView.EvaluateOne(const APin: TAtlasDebugPin): Boolean;
var
  mPin: TAtlasDebugPin;
begin
  mPin := APin;
  case FValues.Evaluate(mPin.Expression, mPin.FileName, mPin.Line, False,
    procedure(const AText: string; AOk: Boolean)
    begin
      if FOwner.FInstance <> nil then
      begin
        FOwner.FInstance.ValueArrived(mPin, AText, AOk);
      end;
    end) of
    TAtlasDebugRequestState.Waiting:
      Result := False;
    TAtlasDebugRequestState.NoProcess:
      begin
        // Kein angehaltener Prozess mehr.
        FQueue.Clear;
        Result := False;
      end;
  else
    Result := True;
  end;
end;

procedure TAtlasIdeDebugPinsView.ValueArrived(const APin: TAtlasDebugPin; const AText: string; AOk: Boolean);
begin
  FPins.Put(APin, AText, AOk);
  // Verzögerte Antworten kommen außerhalb einer Zeitscheibe: neu zeichnen.
  TAtlasDebugLineEnd.Invalidate;
end;

function TAtlasIdeDebugPinsView.StillStopped: Boolean;
begin
  Result := FOwner.FDebug.ValueLogic.Pins.StillStopped(FVisible, FStop, FOwner.FDebug.Session.StopCount,
    TAtlasIdeDebugSession.StoppedThread <> nil);
end;

procedure TAtlasIdeDebugPinsView.Pin(const APin: TAtlasDebugPin);
var
  mAdded: Boolean;
begin
  mAdded := FPins.Add(APin);
  if mAdded then
  begin
    Save;
    // Gleich auswerten, solange der Prozess steht.
    if StillStopped then
    begin
      FQueue.Add(APin);
      FTimer.Interval := cTickMs;
      FTimer.Enabled := True;
    end;
    TAtlasDebugLineEnd.Invalidate;
  end
  else if FOwner.FDebug.ValueLogic.Pins.ReportLimit(mAdded, Length(FPins.All(APin.Project))) and Assigned(FMessage) then
  begin
    FMessage(TAtlasValuesStrings.Fmt(TAtlasValuesTextId.PinLimit, [cAtlasDebugPinLimit]));
  end;
end;

procedure TAtlasIdeDebugPinsView.Unpin(const APin: TAtlasDebugPin);
var
  mIndex: Integer;
begin
  if not FPins.Remove(APin) then
  begin
    Exit;
  end;
  for mIndex := FQueue.Count - 1 downto 0 do
  begin
    if FOwner.FDebug.ValueLogic.Pins.Same(FQueue[mIndex], APin) then
    begin
      FQueue.Delete(mIndex);
    end;
  end;
  Save;
  TAtlasDebugLineEnd.Invalidate;
end;

procedure TAtlasIdeDebugPinsView.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mPin: TAtlasDebugPin;
  mClose: TRect;
  mTailKey: string;
  mX: Integer;
  mClip: TAtlasEditorCodeClip;
begin
  if BeforeEvent or (Stage <> plsEndPaint) or not CanPaint(Context) then
  begin
    Exit;
  end;
  DropOverpainted(Context.EditControl, Rect);
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasDebugLineEnd.Covered(Rect, Context) then
  begin
    Exit;
  end;
  try
    mX := -1;
    for mPin in FOwner.FDebug.ValueLogic.Pins.OnLine(FPins.InFile(FProject, Context.FileName),
      Context.LogicalLineNum) do
    begin
      if mX < 0 then
      begin
        // Hinter dem letzten Zeichen der Zeile bzw. hinter den Werten im Editor.
        mX := TAtlasDebugLineEnd.Start(Self, Context, Rect, Context.LineState.Text, FStyle, mTailKey);
      end;
      // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
      mClip := TAtlasEditorCodeClip.Enter(Context, Rect);
      try
        mX := FStyle.DrawPin(Context.Canvas.Handle, Rect, mX, FPins.ValueOf(mPin), mClose) + cFieldGap;
      finally
        mClip.Leave;
      end;
      RememberHit(mPin, mClose, Context);
    end;
    if mX >= 0 then
    begin
      TAtlasDebugLineEnd.Finish(Self, mTailKey, mX);
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

procedure TAtlasIdeDebugPinsView.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mOwner: TAtlasIdeDebugPins;
  mPin: TAtlasDebugPin;
begin
  if not FOwner.FDebug.ValueLogic.Pins.WantsClick(Button = mbLeft, Shift * [ssShift, ssCtrl, ssAlt] <> [],
    FVisible) then
  begin
    Exit;
  end;
  if not HitUnder(Editor, Point(X, Y), mPin) then
  begin
    Exit;
  end;
  // Nach dem Mausereignis lösen: Der Editor setzt sonst danach noch den Cursor in die gelöste Zeile.
  mOwner := FOwner;
  mOwner.FDebug.Later(
    procedure
    begin
      if mOwner.FInstance <> nil then
      begin
        mOwner.FInstance.Unpin(mPin);
      end;
    end);
end;

function TAtlasIdeDebugPinsView.HitUnder(const AEditor: TWinControl; const APoint: TPoint;
  out APin: TAtlasDebugPin): Boolean;
var
  mServices: INTACodeEditorServices;
  mState: INTACodeEditorState;
begin
  APin := Default(TAtlasDebugPin);
  Result := False;
  if (FHits.Count = 0) or not Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    Exit;
  end;
  mState := mServices.EditorState[AEditor];
  if (mState = nil) or (mState.View = nil) or (mState.View.Buffer = nil) then
  begin
    Exit;
  end;
  Result := FOwner.FDebug.ValueLogic.Pins.HitAt(FHits.ToArray,
    PlaceOf(AEditor, mState.View, mState.View.Buffer.FileName),
    APoint, APin);
end;

procedure TAtlasIdeDebugPinsView.DropOverpainted(const AEditor: TWinControl; const ARect: TRect);
var
  mIndex: Integer;
begin
  for mIndex := FHits.Count - 1 downto 0 do
  begin
    if FOwner.FDebug.ValueLogic.Pins.Overpainted(FHits[mIndex], Pointer(AEditor), ARect) then
    begin
      FHits.Delete(mIndex);
    end;
  end;
end;

procedure TAtlasIdeDebugPinsView.RememberHit(const APin: TAtlasDebugPin; const ARect: TRect;
  const AContext: INTACodeEditorPaintContext);
var
  mHit: TAtlasPinHit;
  mIndex: Integer;
begin
  if AContext.EditView = nil then
  begin
    Exit;
  end;
  mHit.Pin := APin;
  mHit.Place := PlaceOf(AContext.EditControl, AContext.EditView, AContext.FileName);
  mHit.Rect := ARect;
  for mIndex := FHits.Count - 1 downto 0 do
  begin
    if (FHits[mIndex].Place.Editor = mHit.Place.Editor) and
      FOwner.FDebug.ValueLogic.Pins.Same(FHits[mIndex].Pin, APin) then
    begin
      FHits.Delete(mIndex);
    end;
  end;
  FHits.Add(mHit);
end;

function TAtlasIdeDebugPinsView.CanPaint(const AContext: INTACodeEditorPaintContext): Boolean;
begin
  Result := FVisible and (AContext <> nil) and (AContext.LineState <> nil) and
    not TAtlasGuard.Disabled(TAtlasFeature.Debugger);
end;

{ TAtlasIdeDebugPins }

constructor TAtlasIdeDebugPins.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeDebugPins.Start(const AMessage: TProc<string>);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugPinsView.Create(Self, AMessage);
    FInstance.Listen;
  end;
  FDebug.Session.Start;
  if TAtlasIdeDebugSession.StoppedThread <> nil then
  begin
    FInstance.SessionStopped;
  end;
end;

procedure TAtlasIdeDebugPins.Release;
var
  mInstance: TAtlasIdeDebugPinsView;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  mInstance.Free;
  TAtlasDebugLineEnd.Invalidate;
end;

function TAtlasIdeDebugPins.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugPins.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugPinnedValues;
end;

function TAtlasIdeDebugPins.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := nil;
  if FDebug.ValueLogic.Pins.CanOffer(FInstance <> nil, AValue.Expression) then
  begin
    Result := TArray<TAtlasDebugValueFix>.Create(TAtlasDebugValueFix.Create(TAtlasIdeDebugPinsView.cPinAction,
      TAtlasValuesStrings.Text(TAtlasValuesTextId.PinAction)));
  end;
end;

procedure TAtlasIdeDebugPins.Act(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine, AAction: Integer);
begin
  if (FInstance <> nil) and (AAction = TAtlasIdeDebugPinsView.cPinAction) then
  begin
    FInstance.Pin(TAtlasDebugPin.Create(FDebug.CurrentProject.FileName, AFileName, ALine,
      AValue.Expression));
  end;
end;

procedure TAtlasIdeDebugPins.Reevaluate;
begin
  if (FInstance <> nil) and FInstance.FVisible and (TAtlasIdeDebugSession.StoppedThread <> nil) then
  begin
    FInstance.SessionStopped;
  end;
end;

end.
