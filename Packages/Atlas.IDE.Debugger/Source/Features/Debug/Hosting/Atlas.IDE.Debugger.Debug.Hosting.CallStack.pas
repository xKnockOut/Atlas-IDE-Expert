/// <summary>Fenster „Atlas-Aufrufstapel“ in der IDE: liest bei jedem Halt den Stapel, ergänzt Parameter und füllt das
/// Fenster.</summary>
/// <remarks>
/// Fenster „Atlas-Aufrufstapel“ (#843): füllt bei jedem Halt das Fenster mit dem Aufrufstapel des aktuellen Threads.
///   - Gelesen wird nur, solange das Fenster sichtbar ist (IOTAThread über TAtlasIdeDebugSession.ReadStack, eigener
///     Code nach #578). Liefert der Win64-Debugger (LLDB) den Stapel erst später, fragt Atlas bis zu cRetries mal.
///   - Namen und Typen der Parameter: atlas.server.routineParameters je sichtbarem Rahmen mit Quelltext, im
///     Hintergrund über TAtlasDebugHost (Antwort im Hauptthread, nur solange das Modul angemeldet ist); startet keinen
///     Server. Ohne Server bleiben die Werte aus dem Rahmentext der IDE ohne Namen.
///   - Werte (debug.callStackWindow.evaluateParams): ein Parameter je Zeitgeberschritt über TAtlasIdeDebugEvaluator
///     ohne Nebenwirkungen und mit Zeitlimit, nur für sichtbare Rahmen. Im obersten Rahmen über den Namen, sonst
///     über eine Typumwandlung der Adresse aus dem Rahmentext (die ToolsAPI wählt keinen anderen Rahmen). Erst die
///     Visualisierer (#835), dann Objekte mit Klasse und Namensfeld, sonst der Wert der IDE.
///   - Vergleich: Fortsetzen merkt den Stapel je Stelle des Halts (höchstens 20 Stellen, je Sitzung); beim nächsten
///     Halt an derselben Stelle steht er neben dem aktuellen.
///   - Enter bzw. Doppelklick auf einen Rahmen springt auf seine Zeile; den Rahmen im Fenster Aufrufstack der IDE
///     wählt die ToolsAPI nicht.
///   - Herkunft eingereihter Methoden (#859): Ist der Teil „DebugAsyncOrigin“ an, ergänzt er über SetOrigin den
///     gelesenen Stapel hinter der anonymen Methode um den Stapel der Einreihung.
/// Teil „DebugCallStackWindow“ (debug.callStackWindow); Release meldet den Zuhörer ab und gibt Zeitgeber und Fenster
/// frei (Regel 3). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.CallStack;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackFrame,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Visualizers;

type
  /// <summary>Serverbefehl im Hintergrund; ADone im Hauptthread mit der Antwort als JSON-Text ('' bei Fehler).
  /// False = nicht gestartet.</summary>
  TAtlasCallStackRunner = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Ergänzt den gelesenen Stapel (Herkunft eingereihter Methoden, #859).</summary>
  TAtlasCallStackOrigin = reference to procedure(var AStack: TAtlasDebugStackView);

  TAtlasIdeDebugCallStack = class
  private
    FDebug: TAtlasDebugContext;
    FCallStackWindow: TAtlasIdeDebugCallStackWindow;
    FVisualizers: TAtlasIdeVisualizers;
  public const
    cTickMs = 30;
    cRetries = 10;
    cRequestTimeoutMs = 3000;
    cEvaluateTimeoutMs = 500;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugCallStack;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugCallStack);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    private
      FOwner: TAtlasIdeDebugCallStack;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugCallStack);
      /// <summary>Zeitgeber: führt den nächsten Schritt aus.</summary>
      procedure Tick(Sender: TObject);
    end;
    {$SCOPEDENUMS ON}
    TPhase = (Idle, Read, Names, Waiting, Values);
    {$SCOPEDENUMS OFF}
  private
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FRun: TAtlasCallStackRunner;
    FOrigin: TAtlasCallStackOrigin;
    FMessage: TProc<string>;
    FHistory: IAtlasDebugStackHistory;
    FStack: TAtlasDebugStackView;
    FPrevious: TAtlasDebugStackView;
    FHasPrevious: Boolean;
    FPhase: TPhase;
    FRetries: Integer;
    FStop: Integer;
    FRequest: Integer;
    /// <summary>Neuer Halt: merkt den alten Stapel und beginnt das Lesen, wenn das Fenster zu sehen ist.</summary>
    procedure Refresh;
    /// <summary>Nächster Schritt je nach Phase: Stapel lesen, Server fragen oder Parameter auswerten.</summary>
    procedure Step;
    /// <summary>Liest den Stapel des angehaltenen Threads; liefert der Debugger ihn noch nicht, später
    /// erneut.</summary>
    procedure ReadStep;
    /// <summary>Fragt den Server nach Namen und Typen der Parameter des nächsten Rahmens ohne sie; sonst weiter zu den
    /// Werten.</summary>
    procedure AskNext;
    /// <summary>Antwort AAnswer des Servers zum Rahmen AFrame der Anfrage ARequest: übernimmt die Parameter, wenn sie
    /// noch gilt.</summary>
    procedure Accept(ARequest, AFrame: Integer; const AAnswer: string);
    /// <summary>Wertet den nächsten Parameter aus, wenn die Einstellung es erlaubt; sonst fertig.</summary>
    procedure EvaluateNext;
    /// <summary>Wert des Parameters AParam im Rahmen AFrame als Text; leer, wenn die Auswertung scheitert.</summary>
    function EvaluateParam(AFrame, AParam: Integer): string;
    /// <summary>Gibt den aktuellen Stapel an den Verlauf und beginnt leer.</summary>
    procedure Remember;
    /// <summary>Beginnt ohne Stapel und ohne Vergleich.</summary>
    procedure ClearStack;
    /// <summary>Programm läuft: zeigt das im Fenster und beendet laufende Schritte.</summary>
    procedure ShowRunning;
    /// <summary>Füllt das Fenster mit dem Stapel, beim Vergleich gegen den Stapel des letzten Halts an derselben
    /// Stelle.</summary>
    procedure ShowUpdate;
    /// <summary>Wechselt in die Phase APhase; der Zeitgeber läuft nur außerhalb des Leerlaufs.</summary>
    procedure Schedule(APhase: TPhase);
    /// <summary>Steht noch derselbe Halt, und ist das Fenster zu sehen?</summary>
    function StillStopped: Boolean;
    /// <summary>Öffnet den Rahmen AIndex im Editor, wenn er Quelltext hat.</summary>
    procedure OpenFrame(AIndex: Integer);
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugCallStackFrame);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ACallStackWindow: TAtlasIdeDebugCallStackWindow;
      AVisualizers: TAtlasIdeVisualizers);
    /// <summary>Startet das Fenster mit dem Ausführer ARun und der Meldungsausgabe AMessage.</summary>
    procedure Start(const ARun: TAtlasCallStackRunner; const AMessage: TProc<string>);
    /// <summary>Meldet den Empfänger ab und gibt Zeitgeber und Verlauf frei.</summary>
    procedure Release;
    /// <summary>Ist das Fenster gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl Atlas.DebugCallStack: Fenster zeigen und füllen.</summary>
    procedure ShowWindow;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>Ergänzung der Herkunft setzen; nil löst sie. Gehört dem Teil „DebugAsyncOrigin“ und bleibt beim
    /// Lösen dieses Teils bestehen.</summary>
    procedure SetOrigin(const AOrigin: TAtlasCallStackOrigin);
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackTexts;

/// <summary>Fenster, falls es sichtbar ist; sonst nil.</summary>
function ShownFrame(ACallStackWindow: TAtlasIdeDebugCallStackWindow): TAtlasDebugCallStackFrame;
begin
  Result := nil;
  if ACallStackWindow.Visible then
  begin
    Result := ACallStackWindow.ExistingFrame;
  end;
end;

{ TAtlasIdeDebugCallStack.TListener }

constructor TAtlasIdeDebugCallStack.TListener.Create(AOwner: TAtlasIdeDebugCallStack);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugCallStack.TListener.DebugStarted;
begin
  // Adressen und Stellen gelten nur in ihrer Sitzung.
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if FOwner.FHistory <> nil then
      begin
        FOwner.FHistory.Clear;
      end;
    end);
end;

procedure TAtlasIdeDebugCallStack.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Refresh);
end;

procedure TAtlasIdeDebugCallStack.TListener.DebugResumed;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.ShowRunning);
end;

procedure TAtlasIdeDebugCallStack.TListener.DebugEnded;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.ShowRunning);
end;

{ TAtlasIdeDebugCallStack.TTicker }

constructor TAtlasIdeDebugCallStack.TTicker.Create(AOwner: TAtlasIdeDebugCallStack);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugCallStack.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Step);
end;

{ TAtlasIdeDebugCallStack }

constructor TAtlasIdeDebugCallStack.Create(ADebug: TAtlasDebugContext; ACallStackWindow: TAtlasIdeDebugCallStackWindow;
  AVisualizers: TAtlasIdeVisualizers);
begin
  inherited Create;
  FDebug := ADebug;
  FCallStackWindow := ACallStackWindow;
  FVisualizers := AVisualizers;
end;

procedure TAtlasIdeDebugCallStack.Refresh;
var
  mFrame: TAtlasDebugCallStackFrame;
begin
  // Am selben Halt noch einmal (Befehl erneut): Er ist nicht der vorige.
  if FHistory <> nil then
  begin
    FHistory.RememberStop(FStack, FStop, FDebug.Session.StopCount);
  end;
  ClearStack;
  Inc(FRequest);
  mFrame := ShownFrame(FCallStackWindow);
  if (FTimer = nil) or (mFrame = nil) then
  begin
    Schedule(TPhase.Idle);
    Exit;
  end;
  FStop := FDebug.Session.StopCount;
  FRetries := 0;
  mFrame.ShowStatus(TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackReading));
  FPhase := TPhase.Read;
  ReadStep;
end;

procedure TAtlasIdeDebugCallStack.Step;
begin
  if FTimer = nil then
  begin
    Exit;
  end;
  FTimer.Enabled := False;
  if not StillStopped then
  begin
    FPhase := TPhase.Idle;
    Exit;
  end;
  case FPhase of
    TPhase.Read:
      ReadStep;
    TPhase.Names:
      AskNext;
    TPhase.Values:
      EvaluateNext;
  else
    // Ruhend bzw. wartend: nichts weiterzuführen.
  end;
end;

procedure TAtlasIdeDebugCallStack.ReadStep;
var
  mFrames: TAtlasDebugFrames;
  mFrame: TAtlasDebugCallStackFrame;
begin
  if not StillStopped then
  begin
    Schedule(TPhase.Idle);
    Exit;
  end;
  case TAtlasIdeDebugSession.ReadStack(TAtlasIdeDebugSession.StoppedThread, cAtlasDebugMaxFrames,
    mFrames) of
    TAtlasDebugStackRead.Wait:
      begin
        if FDebug.CallStackLogic.RetryRead(FRetries, cRetries) then
        begin
          Schedule(TPhase.Read);
          Exit;
        end;
        mFrames := nil;
      end;
    TAtlasDebugStackRead.None:
      mFrames := nil;
  end;
  FDebug.Sources.MarkFrames(mFrames);
  FStack := FDebug.CallStackLogic.StackFromFrames(mFrames);
  FHasPrevious := FHistory.Previous(FDebug.CallStackLogic.StackKey(FStack), FPrevious);
  mFrame := ShownFrame(FCallStackWindow);
  if Assigned(FOrigin) then
  begin
    FOrigin(FStack);
  end;
  if FHasPrevious then
  begin
    FDebug.CallStackLogic.CompareStacks(FStack, FPrevious);
    FDebug.CallStackLogic.CompareStacks(FPrevious, FStack);
  end;
  mFrame.SetStack(FStack, FPrevious, FHasPrevious);
  Schedule(TPhase.Names);
end;

procedure TAtlasIdeDebugCallStack.AskNext;
var
  mUnnamed: TArray<Integer>;
  mFrame, mTarget, mRequest: Integer;
  mArguments: string;
begin
  mUnnamed := FDebug.CallStackLogic.StackUnnamed(FStack, ShownFrame(FCallStackWindow).Rows);
  if mUnnamed = nil then
  begin
    Schedule(TPhase.Values);
    Exit;
  end;
  mTarget := mUnnamed[0];
  // Gilt auch, wenn die Antwort ausbleibt: dann bleiben die Werte ohne Namen.
  FStack.Entries[mTarget].Named := True;
  if not Assigned(FRun) then
  begin
    Schedule(TPhase.Names);
    Exit;
  end;
  mArguments := FDebug.CallStackLogic.ParamArguments(
    TLspSession.PathToUri(FStack.Entries[mTarget].Frame.FileName), FStack.Entries[mTarget].Frame.Line - 1);
  Inc(FRequest);
  mRequest := FRequest;
  FPhase := TPhase.Waiting;
  if not FRun(cAtlasCallStackParamsCommand, mArguments, cRequestTimeoutMs,
    procedure(AAnswer: string)
    begin
      Accept(mRequest, mTarget, AAnswer);
    end) then
  begin
    // Kein Server: alle sichtbaren Rahmen bleiben ohne Namen.
    for mFrame in mUnnamed do
    begin
      FStack.Entries[mFrame].Named := True;
    end;
    Schedule(TPhase.Values);
  end;
end;

procedure TAtlasIdeDebugCallStack.Accept(ARequest, AFrame: Integer; const AAnswer: string);
var
  mRoutine: string;
  mDeclared: TAtlasCallStackDeclaredList;
begin
  // Nur die jüngste Antwort, und nur, solange derselbe Halt besteht.
  if not FDebug.CallStackLogic.AcceptsParam(ARequest, FRequest, FPhase = TPhase.Waiting, AFrame, FStack) then
  begin
    Exit;
  end;
  if not StillStopped then
  begin
    Schedule(TPhase.Idle);
    Exit;
  end;
  if FDebug.CallStackLogic.ReadParamAnswer(AAnswer, mRoutine, mDeclared) and
    FDebug.CallStackLogic.CombineParams(FStack.Entries[AFrame].Params, mDeclared, Pos('.', mRoutine) > 0) then
  begin
    ShowUpdate;
  end;
  Schedule(TPhase.Names);
end;

procedure TAtlasIdeDebugCallStack.EvaluateNext;
var
  mFrame, mParam: Integer;
  mValue: string;
begin
  if not TAtlasDebuggerSettings.Current.DebugCallStackWindowEvaluateParams or
    not FDebug.CallStackLogic.NextParam(FStack, ShownFrame(FCallStackWindow).Rows, mFrame, mParam) then
  begin
    Schedule(TPhase.Idle);
    Exit;
  end;
  // Einer je Schritt; dazwischen bedient die IDE Tasten und Zeichnen.
  FStack.Entries[mFrame].Params[mParam].Done := True;
  mValue := EvaluateParam(mFrame, mParam);
  if mValue <> '' then
  begin
    FStack.Entries[mFrame].Params[mParam].Value := mValue;
    ShowUpdate;
  end;
  Schedule(TPhase.Values);
end;

function TAtlasIdeDebugCallStack.EvaluateParam(AFrame, AParam: Integer): string;
var
  mParam: TAtlasCallStackParam;
  mExpression, mText, mName: string;
begin
  Result := '';
  mParam := FStack.Entries[AFrame].Params[AParam];
  mExpression := FDebug.CallStackLogic.ParamExpression(mParam, AFrame = 0);
  FDebug.Session.BeginInternal;
  try
    if not TAtlasIdeDebugEvaluator.Evaluate(mExpression, TAtlasVisualizerEvaluation.Fields, cEvaluateTimeoutMs,
      mText) then
    begin
      Exit;
    end;
    // Ersatztext der Visualisierer (#835), etwa für TObjectList<TKunde>.
    if mParam.TypeName <> '' then
    begin
      Result := FVisualizers.HoverText(mExpression, [mParam.TypeName], mText);
    end;
    if Result <> '' then
    begin
      Exit;
    end;
    if not FDebug.CallStackLogic.IsStructure(mText) then
    begin
      Result := FDebug.CallStackLogic.ParamValueText(mText,
        FDebug.CallStackLogic.IsStringType(mParam.TypeName));
      Exit;
    end;
    // Objekt: Klasse laut Deklaration und, falls vorhanden, das Namensfeld.
    if FDebug.CallStackLogic.AsksName(mParam.Raw, AFrame) then
    begin
      mName := FDebug.CallStackLogic.NameOf(TAtlasIdeDebugEvaluator.Evaluate(mExpression + '.Name',
        TAtlasVisualizerEvaluation.Fields, cEvaluateTimeoutMs, mText), mText);
      Result := FDebug.CallStackLogic.ParamObjectText(mParam.TypeName, mName, mParam.Raw);
    end;
  finally
    FDebug.Session.EndInternal;
  end;
end;

procedure TAtlasIdeDebugCallStack.Remember;
begin
  // Der Stapel des zu Ende gehenden Halts, mit den Werten, die bis dahin da waren.
  if (FHistory <> nil) and (FStack.Count > 0) then
  begin
    FHistory.Remember(FStack);
  end;
  ClearStack;
end;

procedure TAtlasIdeDebugCallStack.ClearStack;
begin
  FStack := Default(TAtlasDebugStackView);
  FPrevious := Default(TAtlasDebugStackView);
  FHasPrevious := False;
end;

procedure TAtlasIdeDebugCallStack.ShowRunning;
var
  mFrame: TAtlasDebugCallStackFrame;
begin
  Remember;
  Inc(FRequest);
  Schedule(TPhase.Idle);
  mFrame := ShownFrame(FCallStackWindow);
  if mFrame <> nil then
  begin
    mFrame.ShowStatus(TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackRunning));
  end;
end;

procedure TAtlasIdeDebugCallStack.ShowUpdate;
var
  mFrame: TAtlasDebugCallStackFrame;
begin
  mFrame := ShownFrame(FCallStackWindow);
  if mFrame = nil then
  begin
    Exit;
  end;
  if FHasPrevious then
  begin
    FDebug.CallStackLogic.CompareStacks(FStack, FPrevious);
    FDebug.CallStackLogic.CompareStacks(FPrevious, FStack);
  end;
  mFrame.UpdateStack(FStack, FPrevious);
end;

procedure TAtlasIdeDebugCallStack.Schedule(APhase: TPhase);
begin
  FPhase := APhase;
  if FTimer <> nil then
  begin
    FTimer.Enabled := APhase <> TPhase.Idle;
  end;
end;

function TAtlasIdeDebugCallStack.StillStopped: Boolean;
begin
  Result := (FTimer <> nil) and (TAtlasIdeDebugSession.StoppedThread <> nil) and
    (FDebug.Session.StopCount = FStop) and (ShownFrame(FCallStackWindow) <> nil);
end;

procedure TAtlasIdeDebugCallStack.OpenFrame(AIndex: Integer);
begin
  if not FDebug.CallStackLogic.CanOpenFrame(FStack, AIndex) then
  begin
    Exit;
  end;
  TAtlasIdeNavigation.MarkLine(FStack.Entries[AIndex].Frame.FileName, FStack.Entries[AIndex].Frame.Line - 1);
end;

procedure TAtlasIdeDebugCallStack.WireFrame(AFrame: TAtlasDebugCallStackFrame);
begin
  AFrame.OnOpenFrame :=
    procedure(AIndex: Integer)
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        begin
          OpenFrame(AIndex);
        end);
    end;
  AFrame.OnExpand :=
    procedure
    begin
      // Aufgeklappte Rahmen bekommen Namen und Werte.
      if StillStopped then
      begin
        Schedule(TPhase.Names);
      end;
    end;
  AFrame.OnCopied :=
    procedure(ACount: Integer)
    begin
      if Assigned(FMessage) then
      begin
        FMessage(TAtlasCallStackStrings.Fmt(TAtlasCallStackTextId.CallStackCopied, [ACount]));
      end;
    end;
end;

procedure TAtlasIdeDebugCallStack.Start(const ARun: TAtlasCallStackRunner; const AMessage: TProc<string>);
begin
  FRun := ARun;
  FMessage := AMessage;
  if FTicker = nil then
  begin
    FTicker := TTicker.Create(Self);
  end;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cTickMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  if FHistory = nil then
  begin
    FHistory := FDebug.CallStackLogic.NewStackHistory();
  end;
  FCallStackWindow.Prepare;
  FCallStackWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugCallStackFrame)
    begin
      WireFrame(AFrame);
    end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugCallStack.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  // Späte Serverantworten vergleichen ihre Nummer und verfallen.
  Inc(FRequest);
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FHistory := nil;
  FCallStackWindow.Release;
  FRun := nil;
  FMessage := nil;
  FStack := Default(TAtlasDebugStackView);
  FPrevious := Default(TAtlasDebugStackView);
  FPhase := TPhase.Idle;
end;

function TAtlasIdeDebugCallStack.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugCallStack.ShowWindow;
begin
  if not Started then
  begin
    Exit;
  end;
  if FCallStackWindow.Show = nil then
  begin
    Exit;
  end;
  if TAtlasIdeDebugSession.StoppedThread = nil then
  begin
    ShowRunning;
  end
  else
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeDebugCallStack.ThemeChanged;
begin
  FCallStackWindow.ApplyTheme;
end;

procedure TAtlasIdeDebugCallStack.SetOrigin(const AOrigin: TAtlasCallStackOrigin);
begin
  FOrigin := AOrigin;
end;

end.
