/// <summary>Werte im Editor beim Debuggen in der IDE: Bezeichner beim Server erfragen, auswerten und hinter die Zeilen
/// schreiben.</summary>
/// <remarks>
/// Werte im Editor beim Debuggen (#508) in der IDE:
///   - Auslöser: Halt der Debug-Sitzung (TAtlasIdeDebugSession). Atlas liest
///     den obersten Rahmen des Aufrufstapels (Datei und Zeile des
///     Ausführungspunkts; LLDB liefert ihn verzögert, dann wieder in 50 ms).
///     Nur diese Datei bekommt Werte.
///   - Bezeichner: textDocument/inlineValue des Servers (Syntaxbaum, #262) im
///     Hintergrund-Thread. Den Text der Datei gleicht Atlas vorher im
///     Hauptthread ab. Startet keinen Server.
///   - Werte: IOTAThread.Evaluate über TAtlasIdeDebugThreadValues ohne
///     Nebenwirkungen (eseNone), im Hauptthread in Zeitscheiben von höchstens
///     SliceMs; dazwischen bedient die IDE Tasten und Zeichnen, ein
///     Einzelschritt wird so nicht spürbar länger. Ausgewertet werden nur
///     schlichte Bezeichner (TAtlasInlineValues.IsPlainIdentifier). Antwortet
///     der Debugger verzögert (Win64/LLDB), wartet Atlas höchstens
///     DeferredTimeoutMs auf den Wert und lässt ihn sonst weg.
///   - Zeichnen: nach dem Zeichnen jeder Zeile (plsEndPaint) gedimmt hinter
///     dem Zeilenende („Count = 3, Name = 'Meier'“), seit dem letzten Halt
///     geänderte Werte in der Warnfarbe; nur, wenn die Zeile im Editor dem
///     abgeglichenen Text entspricht. Platz hinter dem Zeilenende über
///     TAtlasLineTail. Schrift, Farben und GDI: TAtlasInlineValuePainter.
///   - Fortsetzen, neuer Halt und Ende der Sitzung verwerfen die Werte und
///     laufende Anfragen.
///   - Kein Zugriff (#840): Mit debug.explainUnavailable steht ein Name, dessen
///     Auswertung mit einem bekannten Text scheitert, als „Name = ‹kein
///     Zugriff›“ da (TAtlasIdeDebugUnavailable); die Ursache zeigt der Hover.
/// Ohne debug.inlineValues ist nichts angemeldet. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.InlineValues;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  ToolsAPI.Editor,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.InlineValues,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator,
  Atlas.IDE.Debugger.Debug.Hosting.InlineValuePainter,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.Unavailable;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasInlineValuesSessionFunc = reference to function: TLspSession;

  /// <summary>Wert AText des Namens AName an AFileName, ALine (1-basiert) mit Etikett (#839); ohne Etikett AText.
  /// </summary>
  TAtlasInlineValueMarker = reference to function(const AName, AText, AFileName: string; ALine: Integer): string;
  /// <summary>Zusammenfassung des Objekts AName vom Typ ATypeName mit Wert AText (#3110); '' = AText lassen.
  /// </summary>
  TAtlasInlineValueSummary = reference to function(const AName, ATypeName, AText: string): string;

  TAtlasIdeDebugInlineValues = class;

  /// <summary>Laufender Teil zu TAtlasIdeDebugInlineValues; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugInlineValuesView = class(TAtlasIdeDebugStopView)
  private
    FOwner: TAtlasIdeDebugInlineValues;
  public const
    /// <summary>Höchstens so lange wertet Atlas am Stück aus.</summary>
    cSliceMs = 30;
    cTickMs = 10;
    /// <summary>So lange wartet Atlas auf einen verzögerten Wert (LLDB).</summary>
    cDeferredTimeoutMs = 500;
    cRequestTimeoutMs = 3000;
    /// <summary>Versuche, bis der Aufrufstapel bzw. der Editor der Datei da ist (je cRetryTicks Takte).</summary>
    cLocationRetries = 20;
    cRetryTicks = 5;
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
    /// <summary>Verzögerter Wert (LLDB) und seit wann Atlas auf ihn wartet.</summary>
    TDeferred = record
      Name: string;
      Since: UInt64;
    end;
  private
    FSession: TAtlasInlineValuesSessionFunc;
    FValues: IAtlasInlineValues;
    /// <summary>Eigene Auswertungen im angehaltenen Thread (BeginInternal/EndInternal darin).</summary>
    FEvaluator: TAtlasIdeDebugThreadValues;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FWorkers: TAtlasWorkerSlot;
    FDeferred: TDeferred;
    FFileName: string;
    FContext: string;
    FLine: Integer;
    FText: string;
    FLines: TArray<string>;
    FStyle: TAtlasInlineValuePainter;
    /// <summary>Legt die Funktion mit der Sitzungsquelle ASession an.</summary>
    constructor Create(AOwner: TAtlasIdeDebugInlineValues; const ASession: TAtlasInlineValuesSessionFunc);
    /// <summary>Werte und laufende Arbeit verwerfen; AForget auch die gemerkten Werte (Ende der Sitzung).</summary>
    procedure Drop(AForget: Boolean);
    /// <summary>Antwort ARequest mit den Bezeichnern ARefs: beginnt die Auswertung, wenn die Anfrage noch
    /// gilt.</summary>
    procedure Accept(ARequest: Integer; const ARefs: TAtlasInlineValueRefs);
    /// <summary>Wartet Atlas noch auf den verzögerten Wert? Nach DeferredTimeoutMs ohne ihn weiter.</summary>
    function DeferredPending: Boolean;
    /// <summary>Wertet AName aus; AChanged meldet eine Änderung seit dem letzten Halt. Ergebnis: weiter, warten oder
    /// fertig.</summary>
    function EvaluateOne(const AName: string; var AChanged: Boolean): TAtlasInlineStep;
    /// <summary>Text AText zu AName, ergänzt durch OnMarked.</summary>
    function Marked(const AName, AText: string): string;
    /// <summary>AText eines Objekts als Zusammenfassung (Datenmenge, sonst Klasse und Name, #3110) statt des ersten
    /// Felds; sonst unverändert.</summary>
    function Summarized(const AName, AText: string): string;
    /// <summary>Verzögerter Wert AValue ist da: übernimmt ihn für den wartenden Namen.</summary>
    procedure DeferredDone(const AValue: TAtlasDebugValue);
    /// <summary>Zeichnet die Werte hinter das Ende der Zeile.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
  protected
    procedure SessionStarted; override;
    procedure SessionStopped; override;
    procedure SessionResumed; override;
    procedure SessionEnded; override;
    /// <summary>Datei und Zeile des Ausführungspunkts; False: später noch einmal bzw. aufgeben
    /// (FProgress.Phase).</summary>
    function ReadLocation: Boolean; override;
    procedure Ask; override;
    procedure EvaluateSlice; override;
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugInlineValues = class
  private
    FDebug: TAtlasDebugContext;
    FUnavailable: TAtlasIdeDebugUnavailable;
    FOnMarked: TAtlasInlineValueMarker;
    FOnSummary: TAtlasInlineValueSummary;
    FInstance: TAtlasIdeDebugInlineValuesView;
    /// <summary>Lässt den obersten Editor neu zeichnen.</summary>
    class procedure Invalidate; static;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AUnavailable: TAtlasIdeDebugUnavailable);
    /// <summary>Legt die Instanz an und meldet sie an; steht schon ein Halt, beginnt sie gleich.</summary>
    procedure Start(const ASession: TAtlasInlineValuesSessionFunc);
    /// <summary>Gibt die Instanz frei.</summary>
    procedure Release;
    /// <summary>Ist die Funktion gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.inlineValues an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Setzt die Composition, solange markierte Objekte (#839) laufen; sonst nil.</summary>
    property OnMarked: TAtlasInlineValueMarker read FOnMarked write FOnMarked;
    /// <summary>Setzt die Composition (Visualisierer, #3110); nil = Text des Debuggers.</summary>
    property OnSummary: TAtlasInlineValueSummary read FOnSummary write FOnSummary;
  end;

/// <summary>Werte im Editor im selben Halt neu auswerten, etwa nach dem Ändern eines Werts (#868); geänderte Werte
/// stehen dann in der Warnfarbe. Ohne laufenden Teil nichts.</summary>
procedure ReevaluateInlineValues(AOwner: TAtlasIdeDebugInlineValues);

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.EditorLines.Tail,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress;

{ TAtlasIdeDebugInlineValuesView.TEvents }

function TAtlasIdeDebugInlineValuesView.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasIdeDebugInlineValuesView.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasIdeDebugInlineValuesView }

constructor TAtlasIdeDebugInlineValuesView.Create(AOwner: TAtlasIdeDebugInlineValues;
  const ASession: TAtlasInlineValuesSessionFunc);
var
  mServices: INTACodeEditorServices;
begin
  FOwner := AOwner;
  inherited Create(AOwner.FDebug);
  FSession := ASession;
  FIndex := -1;
  FValues := FOwner.FDebug.ValueLogic.InlineValues.NewValues();
  FEvaluator := TAtlasIdeDebugThreadValues.Create(FOwner.FDebug.Session);
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FStyle := TAtlasInlineValuePainter.Create;
  CreateTimer(cTickMs);
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasIdeDebugInlineValuesView.Destroy;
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
  end;
  FEventsRef := nil;
  FEvaluator.Cancel;
  // Laufende Anfragen halten die Sitzung als rohen Zeiger: abwarten.
  if FWorkers <> nil then
  begin
    FWorkers.Stop(TAtlasWorkerSlot.cWaitForever);
  end;
  FreeAndNil(FWorkers);
  FreeAndNil(FEvaluator);
  FValues := nil;
  FreeAndNil(FStyle);
  FText := '';
  FLines := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugInlineValuesView.Drop(AForget: Boolean);
var
  mHad: Boolean;
begin
  mHad := FValues.Active;
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FEvaluator.Cancel;
  FDeferred.Name := '';
  // Antworten noch laufender Anfragen verwerfen.
  FOwner.FDebug.StopLogic.StopProgress.StopDiscard(FProgress);
  if AForget then
  begin
    FValues.Reset;
  end
  else
  begin
    FValues.Clear;
  end;
  FText := '';
  FLines := nil;
  FWorkers.Prune;
  if mHad then
  begin
    TAtlasIdeDebugInlineValues.Invalidate;
  end;
end;

procedure TAtlasIdeDebugInlineValuesView.SessionStarted;
begin
  Drop(True);
end;

procedure TAtlasIdeDebugInlineValuesView.SessionStopped;
begin
  Drop(False);
  if not TAtlasIdeDebugInlineValues.Enabled then
  begin
    Exit;
  end;
  FValues.SetUnavailable(FOwner.FUnavailable.InlineCaption, FOwner.FUnavailable.Patterns);
  FOwner.FDebug.StopLogic.StopProgress.StopRestart(FProgress, FOwner.FDebug.Session.StopCount);
  if ReadLocation then
  begin
    Ask;
  end;
end;

procedure TAtlasIdeDebugInlineValuesView.SessionResumed;
begin
  Drop(False);
end;

procedure TAtlasIdeDebugInlineValuesView.SessionEnded;
begin
  Drop(True);
end;

function TAtlasIdeDebugInlineValuesView.ReadLocation: Boolean;

var
  mFrames: TAtlasDebugFrames;
  mBuffer: IOTAEditBuffer;
  mRead: TAtlasDebugStackRead;
  mWithoutSource: Boolean;
begin
  mBuffer := nil;
  mRead := TAtlasIdeDebugSession.ReadStack(TAtlasIdeDebugSession.StoppedThread, 1, mFrames);
  // Kein Quelltext am Ausführungspunkt (RTL ohne Quellen, Assembler).
  mWithoutSource := (mRead = TAtlasDebugStackRead.Ready) and ((Length(mFrames) = 0) or not mFrames[0].HasSource);
  if (mRead = TAtlasDebugStackRead.Ready) and not mWithoutSource then
  begin
    FOwner.FDebug.Sources.MarkFrames(mFrames);
    mBuffer := TAtlasIdeFiles.BufferOf(mFrames[0].FileName);
  end;
  // LLDB liefert den Stapel bzw. die IDE öffnet die Datei des Halts erst gleich danach.
  case FOwner.FDebug.StopLogic.StopProgress.StopLocate(FProgress, mRead = TAtlasDebugStackRead.None, mWithoutSource,
    mBuffer <> nil, cLocationRetries) of
    TAtlasStopLocation.Retry:
      begin
        FTimer.Interval := cTickMs * cRetryTicks;
        FTimer.Enabled := True;
        Exit(False);
      end;
    TAtlasStopLocation.GiveUp:
      Exit(False);
  end;
  FFileName := mBuffer.FileName;
  FContext := FOwner.FDebug.ValueLogic.InlineValues.ContextOf(FFileName,
    FOwner.FDebug.ValueLogic.InlineValues.RoutineOf(mFrames[0].Header));
  FLine := mFrames[0].Line - 1;
  FText := TAtlasEditorBuffer.Text(mBuffer);
  FLines := FText.Split([#13#10, #10]);
  Result := True;
end;

procedure TAtlasIdeDebugInlineValuesView.Ask;
var
  mOwner: TAtlasIdeDebugInlineValues;
  mSession: TLspSession;
  mFileName: string;
  mLine, mRequest: Integer;
  mWorker: TThread;
begin
  FTimer.Enabled := False;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    FProgress.Phase := TAtlasStopPhase.Idle;
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mFileName := FFileName;
  mLine := FLine;
  mSession.Sync(mFileName, FText);
  FWorkers.Prune;
  mRequest := FOwner.FDebug.StopLogic.StopProgress.StopNextRequest(FProgress);
  mOwner := FOwner;
  mWorker := TThread.CreateAnonymousThread(
    procedure
    var
      Refs: TAtlasInlineValueRefs;
    begin
      Refs := nil;
      try
        // Vom Dateianfang bis zum Halt; der Server beschränkt auf die Routine.
        Refs := mSession.InlineValues(mFileName, 0, mLine, mLine, cRequestTimeoutMs);
      except
        // Server langsam oder weg: keine Werte.
        on ELspClientError do
        begin
          Refs := nil;
        end;
      end;
      // Beim Entladen verworfen; der Besitzer gilt bis dahin.
      mOwner.FDebug.Queue(
        procedure
        begin
          if mOwner.FInstance <> nil then
          begin
            mOwner.FInstance.Accept(mRequest, Refs);
          end;
        end);
    end);
  FWorkers.Start(mWorker);
end;

procedure TAtlasIdeDebugInlineValuesView.Accept(ARequest: Integer; const ARefs: TAtlasInlineValueRefs);
begin
  // Nur die jüngste Antwort, und nur, solange derselbe Halt besteht.
  if not FOwner.FDebug.StopLogic.StopProgress.StopAccepts(FProgress, ARequest) then
  begin
    Exit;
  end;
  if not StillAtStop or not TAtlasIdeDebugInlineValues.Enabled or (Length(ARefs) = 0) then
  begin
    FProgress.Phase := TAtlasStopPhase.Idle;
    Exit;
  end;
  FValues.Start(FFileName, FContext, FLine, ARefs, TAtlasDebuggerSettings.Current.DebugInlineValuesPerLine);
  BeginEvaluate(cTickMs);
  EvaluateSlice;
end;

procedure TAtlasIdeDebugInlineValuesView.EvaluateSlice;
var
  mStartedAt: UInt64;
  mName: string;
  mStep: TAtlasInlineStep;
  mChanged: Boolean;
begin
  if not StillAtStop then
  begin
    Drop(False);
    Exit;
  end;
  if DeferredPending then
  begin
    Exit;
  end;
  mChanged := False;
  mStep := TAtlasInlineStep.Next;
  mStartedAt := TAtlasTicks.Now;
  while (mStep = TAtlasInlineStep.Next) and (TAtlasTicks.Since(mStartedAt) < cSliceMs) and FValues.NextPending(mName) do
  begin
    mStep := EvaluateOne(mName, mChanged);
  end;
  if mStep = TAtlasInlineStep.Dropped then
  begin
    Exit;
  end;
  if FOwner.FDebug.ValueLogic.InlineValues.SliceDone(FDeferred.Name, FValues.NextPending(mName)) then
  begin
    FTimer.Enabled := False;
    FProgress.Phase := TAtlasStopPhase.Idle;
  end;
  if mChanged then
  begin
    TAtlasIdeDebugInlineValues.Invalidate;
  end;
end;

procedure ReevaluateInlineValues(AOwner: TAtlasIdeDebugInlineValues);
begin
  if (AOwner.FInstance <> nil) and (TAtlasIdeDebugSession.StoppedThread <> nil) then
  begin
    AOwner.FInstance.SessionStopped;
  end;
end;

{ TAtlasIdeDebugInlineValuesView }

function TAtlasIdeDebugInlineValuesView.DeferredPending: Boolean;
begin
  Result := False;
  // Verzögerter Wert (LLDB): höchstens DeferredTimeoutMs warten, dann ohne ihn weiter.
  if FDeferred.Name = '' then
  begin
    Exit;
  end;
  Result := not FOwner.FDebug.ValueLogic.InlineValues.DeferredExpired(TAtlasTicks.Since(FDeferred.Since),
    cDeferredTimeoutMs);
  if not Result then
  begin
    FEvaluator.Cancel;
    FValues.Put(FDeferred.Name, '', False);
    FDeferred.Name := '';
  end;
end;

/// <summary>AText mit dem Etikett eines markierten Objekts (#839), solange der Teil läuft.</summary>
function TAtlasIdeDebugInlineValuesView.Marked(const AName, AText: string): string;
begin
  Result := AText;
  if Assigned(FOwner.OnMarked) then
  begin
    Result := FOwner.OnMarked(AName, AText, FFileName, FLine + 1);
  end;
end;

function TAtlasIdeDebugInlineValuesView.Summarized(const AName, AText: string): string;
var
  mType, mSummary: string;
begin
  Result := AText;
  mType := FValues.TypeNameOf(AName);
  if (mType = '') or not Assigned(FOwner.OnSummary) then
  begin
    Exit;
  end;
  mSummary := FOwner.OnSummary(AName, mType, AText);
  if mSummary <> '' then
  begin
    Result := mSummary;
  end;
end;

function TAtlasIdeDebugInlineValuesView.EvaluateOne(const AName: string; var AChanged: Boolean): TAtlasInlineStep;
var
  mValue: TAtlasDebugValue;
begin
  // Eigene Auswertung ohne Nebenwirkungen: Zustandswechsel dabei sind kein Fortsetzen
  // (TAtlasIdeDebugThreadValues).
  mValue := FEvaluator.Evaluate(AName, FFileName, FLine + 1, False, DeferredDone);
  Result := FOwner.FDebug.ValueLogic.InlineValues.StepOf(mValue.State);
  case Result of
    TAtlasInlineStep.Wait:
      begin
        FDeferred.Name := AName;
        FDeferred.Since := TAtlasTicks.Now;
      end;
    TAtlasInlineStep.Next:
      if mValue.State = TAtlasDebugValueState.Value then
      begin
        FValues.Put(AName, Marked(AName, Summarized(AName, mValue.Text)), True);
        AChanged := True;
      end
      else
      begin
        // Der Text entscheidet, ob „kein Zugriff“ dasteht; wie bei verzögerter Antwort (DeferredDone).
        FValues.Put(AName, Marked(AName, mValue.Text), False);
        AChanged := True;
      end;
  else
    // Kein angehaltener Prozess mehr.
    Drop(False);
  end;
end;

procedure TAtlasIdeDebugInlineValuesView.DeferredDone(const AValue: TAtlasDebugValue);
begin
  if FDeferred.Name = '' then
  begin
    Exit;
  end;
  if AValue.State = TAtlasDebugValueState.Value then
  begin
    FValues.Put(FDeferred.Name, Marked(FDeferred.Name, Summarized(FDeferred.Name, AValue.Text)), True);
  end
  else
  begin
    FValues.Put(FDeferred.Name, Marked(FDeferred.Name, AValue.Text), False);
  end;
  FDeferred.Name := '';
  TAtlasIdeDebugInlineValues.Invalidate;
end;

{ TAtlasIdeDebugInlineValues }

constructor TAtlasIdeDebugInlineValues.Create(ADebug: TAtlasDebugContext; AUnavailable: TAtlasIdeDebugUnavailable);
begin
  inherited Create;
  FDebug := ADebug;
  FUnavailable := AUnavailable;
end;

class procedure TAtlasIdeDebugInlineValues.Invalidate;
begin
  TAtlasIdeEditorRefresh.RepaintTop;
end;

procedure TAtlasIdeDebugInlineValues.Start(const ASession: TAtlasInlineValuesSessionFunc);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugInlineValuesView.Create(Self, ASession);
    FInstance.Listen;
  end;
  FDebug.Session.Start;
  // Eingeschaltet, während der Prozess steht: gleich für diesen Halt.
  if TAtlasIdeDebugSession.StoppedThread <> nil then
  begin
    FInstance.SessionStopped;
  end;
end;

procedure TAtlasIdeDebugInlineValues.Release;
var
  mInstance: TAtlasIdeDebugInlineValuesView;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  mInstance.Free;
  Invalidate;
end;

function TAtlasIdeDebugInlineValues.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugInlineValues.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugInlineValues;
end;

/// <summary>Entspricht die Zeile im Editor der abgeglichenen AStored? ATabWidth: Tabweite des Puffers.</summary>
function LineMatches(ADebug: TAtlasDebugContext; const AContext: INTACodeEditorPaintContext; const AStored: string;
  out ATabWidth: Integer): Boolean;
var
  mLineState: INTACodeEditorLineState;
begin
  ATabWidth := 0;
  mLineState := AContext.LineState;
  Result := (mLineState <> nil) and (AContext.EditView <> nil) and (AContext.EditView.Buffer <> nil);
  if Result then
  begin
    ATabWidth := TAtlasEditorBuffer.TabWidth(AContext.EditView.Buffer);
    Result := ADebug.ValueLogic.InlineValues.SameLine(mLineState.Text, AStored, ATabWidth);
  end;
end;

{ TAtlasIdeDebugInlineValuesView }

procedure TAtlasIdeDebugInlineValuesView.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mItems: TAtlasInlineValueItems;
  mLine, mTabWidth, mX: Integer;
  mStored, mTailKey: string;
  mCell: TRect;
  mClip: TAtlasEditorCodeClip;
begin
  if TAtlasGuard.Disabled(TAtlasFeature.Debugger) or BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) or
    not FValues.Active then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    mLine := Context.LogicalLineNum - 1;
    mItems := FValues.Line(Context.FileName, mLine);
    // Nur, wenn die Zeile im Editor der abgeglichenen entspricht.
    if (Length(mItems) = 0) or (mLine < 0) or (mLine > High(FLines)) or
      not LineMatches(FOwner.FDebug, Context, FLines[mLine], mTabWidth) then
    begin
      Exit;
    end;
    mStored := FLines[mLine];
    // Zwei Zeichen Abstand hinter dem letzten Zeichen der Zeile.
    mCell := Context.EditorState.GetCharacterPosPx(
      FOwner.FDebug.ValueLogic.InlineValues.ColumnOf(mStored, Length(TrimRight(mStored)), mTabWidth) + 2,
      Context.EditorLineNum);
    mTailKey := TAtlasLineTail.KeyOf(Context.FileName, Context.LogicalLineNum, Context.EditorLineNum, Rect.Top);
    mX := TAtlasLineTail.Start(Self, mTailKey, mCell.Left);
    // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
    mClip := TAtlasEditorCodeClip.Enter(Context, Rect);
    try
      mX := FStyle.DrawOn(Context.Canvas, Rect, mX, mItems);
    finally
      mClip.Leave;
    end;
    TAtlasLineTail.Finish(Self, mTailKey, mX);
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

end.
