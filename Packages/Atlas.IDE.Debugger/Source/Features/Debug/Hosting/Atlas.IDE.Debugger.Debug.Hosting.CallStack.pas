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
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackFrame,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Serverbefehl im Hintergrund; ADone im Hauptthread mit der Antwort als JSON-Text ('' bei Fehler).
  /// False = nicht gestartet.</summary>
  TAtlasCallStackRunner = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Ergänzt den gelesenen Stapel (Herkunft eingereihter Methoden, #859).</summary>
  TAtlasCallStackOrigin = reference to procedure(var AStack: TAtlasDebugStackView);

  TAtlasIdeDebugCallStack = class
  public const
    cTickMs = 30;
    cRetries = 10;
    cRequestTimeoutMs = 3000;
    cEvaluateTimeoutMs = 500;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    public
      /// <summary>Zeitgeber: führt den nächsten Schritt aus.</summary>
      procedure Tick(Sender: TObject);
    end;
    {$SCOPEDENUMS ON}
    TPhase = (Idle, Read, Names, Waiting, Values);
    {$SCOPEDENUMS OFF}
  private class var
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
    class procedure Refresh; static;
    /// <summary>Nächster Schritt je nach Phase: Stapel lesen, Server fragen oder Parameter auswerten.</summary>
    class procedure Step; static;
    /// <summary>Liest den Stapel des angehaltenen Threads; liefert der Debugger ihn noch nicht, später
    /// erneut.</summary>
    class procedure ReadStep; static;
    /// <summary>Fragt den Server nach Namen und Typen der Parameter des nächsten Rahmens ohne sie; sonst weiter zu den
    /// Werten.</summary>
    class procedure AskNext; static;
    /// <summary>Antwort AAnswer des Servers zum Rahmen AFrame der Anfrage ARequest: übernimmt die Parameter, wenn sie
    /// noch gilt.</summary>
    class procedure Accept(ARequest, AFrame: Integer; const AAnswer: string); static;
    /// <summary>Wertet den nächsten Parameter aus, wenn die Einstellung es erlaubt; sonst fertig.</summary>
    class procedure EvaluateNext; static;
    /// <summary>Wert des Parameters AParam im Rahmen AFrame als Text; leer, wenn die Auswertung scheitert.</summary>
    class function EvaluateParam(AFrame, AParam: Integer): string; static;
    /// <summary>Gibt den aktuellen Stapel an den Verlauf und beginnt leer.</summary>
    class procedure Remember; static;
    /// <summary>Beginnt ohne Stapel und ohne Vergleich.</summary>
    class procedure ClearStack; static;
    /// <summary>Programm läuft: zeigt das im Fenster und beendet laufende Schritte.</summary>
    class procedure ShowRunning; static;
    /// <summary>Füllt das Fenster mit dem Stapel, beim Vergleich gegen den Stapel des letzten Halts an derselben
    /// Stelle.</summary>
    class procedure ShowUpdate; static;
    /// <summary>Wechselt in die Phase APhase; der Zeitgeber läuft nur außerhalb des Leerlaufs.</summary>
    class procedure Schedule(APhase: TPhase); static;
    /// <summary>Steht noch derselbe Halt, und ist das Fenster zu sehen?</summary>
    class function StillStopped: Boolean; static;
    /// <summary>Öffnet den Rahmen AIndex im Editor, wenn er Quelltext hat.</summary>
    class procedure OpenFrame(AIndex: Integer); static;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    class procedure WireFrame(AFrame: TAtlasDebugCallStackFrame); static;
  public
    /// <summary>Startet das Fenster mit dem Ausführer ARun und der Meldungsausgabe AMessage.</summary>
    class procedure Start(const ARun: TAtlasCallStackRunner; const AMessage: TProc<string>); static;
    /// <summary>Meldet den Empfänger ab und gibt Zeitgeber und Verlauf frei.</summary>
    class procedure Release; static;
    /// <summary>Ist das Fenster gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl Atlas.DebugCallStack: Fenster zeigen und füllen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Ergänzung der Herkunft setzen; nil löst sie. Gehört dem Teil „DebugAsyncOrigin“ und bleibt beim
    /// Lösen dieses Teils bestehen.</summary>
    class procedure SetOrigin(const AOrigin: TAtlasCallStackOrigin); static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.Visualizers,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackWindow,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackTexts;

/// <summary>Fenster, falls es sichtbar ist; sonst nil.</summary>
function ShownFrame: TAtlasDebugCallStackFrame;
begin
  Result := nil;
  if TAtlasIdeDebugCallStackWindow.Visible then
  begin
    Result := TAtlasIdeDebugCallStackWindow.ExistingFrame;
  end;
end;

{ TAtlasIdeDebugCallStack.TListener }

procedure TAtlasIdeDebugCallStack.TListener.DebugStarted;
begin
  // Adressen und Stellen gelten nur in ihrer Sitzung.
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if TAtlasIdeDebugCallStack.FHistory <> nil then
      begin
        TAtlasIdeDebugCallStack.FHistory.Clear;
      end;
    end);
end;

procedure TAtlasIdeDebugCallStack.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugCallStack.Refresh);
end;

procedure TAtlasIdeDebugCallStack.TListener.DebugResumed;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugCallStack.ShowRunning);
end;

procedure TAtlasIdeDebugCallStack.TListener.DebugEnded;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugCallStack.ShowRunning);
end;

{ TAtlasIdeDebugCallStack.TTicker }

procedure TAtlasIdeDebugCallStack.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugCallStack.Step);
end;

{ TAtlasIdeDebugCallStack }

class procedure TAtlasIdeDebugCallStack.Refresh;
var
  mFrame: TAtlasDebugCallStackFrame;
begin
  // Am selben Halt noch einmal (Befehl erneut): Er ist nicht der vorige.
  if FHistory <> nil then
  begin
    FHistory.RememberStop(FStack, FStop, TAtlasIdeDebugSession.StopCount);
  end;
  ClearStack;
  Inc(FRequest);
  mFrame := ShownFrame;
  if (FTimer = nil) or (mFrame = nil) then
  begin
    Schedule(TPhase.Idle);
    Exit;
  end;
  FStop := TAtlasIdeDebugSession.StopCount;
  FRetries := 0;
  mFrame.ShowStatus(TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackReading));
  FPhase := TPhase.Read;
  ReadStep;
end;

class procedure TAtlasIdeDebugCallStack.Step;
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

class procedure TAtlasIdeDebugCallStack.ReadStep;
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
        if TAtlasDebugCallStackSlot.Get.RetryRead(FRetries, cRetries) then
        begin
          Schedule(TPhase.Read);
          Exit;
        end;
        mFrames := nil;
      end;
    TAtlasDebugStackRead.None:
      mFrames := nil;
  end;
  TAtlasIdeDebugSources.MarkFrames(mFrames);
  FStack := TAtlasDebugCallStackSlot.Get.StackFromFrames(mFrames);
  FHasPrevious := FHistory.Previous(TAtlasDebugCallStackSlot.Get.StackKey(FStack), FPrevious);
  mFrame := ShownFrame;
  if Assigned(FOrigin) then
  begin
    FOrigin(FStack);
  end;
  if FHasPrevious then
  begin
    TAtlasDebugCallStackSlot.Get.CompareStacks(FStack, FPrevious);
    TAtlasDebugCallStackSlot.Get.CompareStacks(FPrevious, FStack);
  end;
  mFrame.SetStack(FStack, FPrevious, FHasPrevious);
  Schedule(TPhase.Names);
end;

class procedure TAtlasIdeDebugCallStack.AskNext;
var
  mUnnamed: TArray<Integer>;
  mFrame, mTarget, mRequest: Integer;
  mArguments: string;
begin
  mUnnamed := TAtlasDebugCallStackSlot.Get.StackUnnamed(FStack, ShownFrame.Rows);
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
  mArguments := TAtlasDebugCallStackSlot.Get.ParamArguments(
    TLspSession.PathToUri(FStack.Entries[mTarget].Frame.FileName), FStack.Entries[mTarget].Frame.Line - 1);
  Inc(FRequest);
  mRequest := FRequest;
  FPhase := TPhase.Waiting;
  if not FRun(cAtlasCallStackParamsCommand, mArguments, cRequestTimeoutMs,
    procedure(AAnswer: string)
    begin
      TAtlasIdeDebugCallStack.Accept(mRequest, mTarget, AAnswer);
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

class procedure TAtlasIdeDebugCallStack.Accept(ARequest, AFrame: Integer; const AAnswer: string);
var
  mRoutine: string;
  mDeclared: TAtlasCallStackDeclaredList;
begin
  // Nur die jüngste Antwort, und nur, solange derselbe Halt besteht.
  if not TAtlasDebugCallStackSlot.Get.AcceptsParam(ARequest, FRequest, FPhase = TPhase.Waiting, AFrame, FStack) then
  begin
    Exit;
  end;
  if not StillStopped then
  begin
    Schedule(TPhase.Idle);
    Exit;
  end;
  if TAtlasDebugCallStackSlot.Get.ReadParamAnswer(AAnswer, mRoutine, mDeclared) and
    TAtlasDebugCallStackSlot.Get.CombineParams(FStack.Entries[AFrame].Params, mDeclared, Pos('.', mRoutine) > 0) then
  begin
    ShowUpdate;
  end;
  Schedule(TPhase.Names);
end;

class procedure TAtlasIdeDebugCallStack.EvaluateNext;
var
  mFrame, mParam: Integer;
  mValue: string;
begin
  if not TAtlasDebuggerSettings.Current.DebugCallStackWindowEvaluateParams or
    not TAtlasDebugCallStackSlot.Get.NextParam(FStack, ShownFrame.Rows, mFrame, mParam) then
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

class function TAtlasIdeDebugCallStack.EvaluateParam(AFrame, AParam: Integer): string;
var
  mParam: TAtlasCallStackParam;
  mExpression, mText, mName: string;
begin
  Result := '';
  mParam := FStack.Entries[AFrame].Params[AParam];
  mExpression := TAtlasDebugCallStackSlot.Get.ParamExpression(mParam, AFrame = 0);
  TAtlasIdeDebugSession.BeginInternal;
  try
    if not TAtlasIdeDebugEvaluator.Evaluate(mExpression, TAtlasVisualizerEvaluation.Fields, cEvaluateTimeoutMs,
      mText) then
    begin
      Exit;
    end;
    // Ersatztext der Visualisierer (#835), etwa für TObjectList<TKunde>.
    if mParam.TypeName <> '' then
    begin
      Result := TAtlasIdeVisualizers.HoverText(mExpression, [mParam.TypeName], mText);
    end;
    if Result <> '' then
    begin
      Exit;
    end;
    if not TAtlasDebugCallStackSlot.Get.IsStructure(mText) then
    begin
      Result := TAtlasDebugCallStackSlot.Get.ParamValueText(mText,
        TAtlasDebugCallStackSlot.Get.IsStringType(mParam.TypeName));
      Exit;
    end;
    // Objekt: Klasse laut Deklaration und, falls vorhanden, das Namensfeld.
    if TAtlasDebugCallStackSlot.Get.AsksName(mParam.Raw, AFrame) then
    begin
      mName := TAtlasDebugCallStackSlot.Get.NameOf(TAtlasIdeDebugEvaluator.Evaluate(mExpression + '.Name',
        TAtlasVisualizerEvaluation.Fields, cEvaluateTimeoutMs, mText), mText);
      Result := TAtlasDebugCallStackSlot.Get.ParamObjectText(mParam.TypeName, mName, mParam.Raw);
    end;
  finally
    TAtlasIdeDebugSession.EndInternal;
  end;
end;

class procedure TAtlasIdeDebugCallStack.Remember;
begin
  // Der Stapel des zu Ende gehenden Halts, mit den Werten, die bis dahin da waren.
  if (FHistory <> nil) and (FStack.Count > 0) then
  begin
    FHistory.Remember(FStack);
  end;
  ClearStack;
end;

class procedure TAtlasIdeDebugCallStack.ClearStack;
begin
  FStack := Default(TAtlasDebugStackView);
  FPrevious := Default(TAtlasDebugStackView);
  FHasPrevious := False;
end;

class procedure TAtlasIdeDebugCallStack.ShowRunning;
var
  mFrame: TAtlasDebugCallStackFrame;
begin
  Remember;
  Inc(FRequest);
  Schedule(TPhase.Idle);
  mFrame := ShownFrame;
  if mFrame <> nil then
  begin
    mFrame.ShowStatus(TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackRunning));
  end;
end;

class procedure TAtlasIdeDebugCallStack.ShowUpdate;
var
  mFrame: TAtlasDebugCallStackFrame;
begin
  mFrame := ShownFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if FHasPrevious then
  begin
    TAtlasDebugCallStackSlot.Get.CompareStacks(FStack, FPrevious);
    TAtlasDebugCallStackSlot.Get.CompareStacks(FPrevious, FStack);
  end;
  mFrame.UpdateStack(FStack, FPrevious);
end;

class procedure TAtlasIdeDebugCallStack.Schedule(APhase: TPhase);
begin
  FPhase := APhase;
  if FTimer <> nil then
  begin
    FTimer.Enabled := APhase <> TPhase.Idle;
  end;
end;

class function TAtlasIdeDebugCallStack.StillStopped: Boolean;
begin
  Result := (FTimer <> nil) and (TAtlasIdeDebugSession.StoppedThread <> nil) and
    (TAtlasIdeDebugSession.StopCount = FStop) and (ShownFrame <> nil);
end;

class procedure TAtlasIdeDebugCallStack.OpenFrame(AIndex: Integer);
begin
  if not TAtlasDebugCallStackSlot.Get.CanOpenFrame(FStack, AIndex) then
  begin
    Exit;
  end;
  TAtlasIdeNavigation.MarkLine(FStack.Entries[AIndex].Frame.FileName, FStack.Entries[AIndex].Frame.Line - 1);
end;

class procedure TAtlasIdeDebugCallStack.WireFrame(AFrame: TAtlasDebugCallStackFrame);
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

class procedure TAtlasIdeDebugCallStack.Start(const ARun: TAtlasCallStackRunner; const AMessage: TProc<string>);
begin
  FRun := ARun;
  FMessage := AMessage;
  if FTicker = nil then
  begin
    FTicker := TTicker.Create;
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
    FHistory := TAtlasDebugCallStackSlot.Get.NewStackHistory();
  end;
  TAtlasIdeDebugCallStackWindow.Prepare;
  TAtlasIdeDebugCallStackWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugCallStackFrame)
    begin
      WireFrame(AFrame);
    end;
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugCallStack.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  // Späte Serverantworten vergleichen ihre Nummer und verfallen.
  Inc(FRequest);
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FHistory := nil;
  TAtlasIdeDebugCallStackWindow.Release;
  FRun := nil;
  FMessage := nil;
  FStack := Default(TAtlasDebugStackView);
  FPrevious := Default(TAtlasDebugStackView);
  FPhase := TPhase.Idle;
end;

class function TAtlasIdeDebugCallStack.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeDebugCallStack.ShowWindow;
begin
  if not Started then
  begin
    Exit;
  end;
  if TAtlasIdeDebugCallStackWindow.Show = nil then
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

class procedure TAtlasIdeDebugCallStack.ThemeChanged;
begin
  TAtlasIdeDebugCallStackWindow.ApplyTheme;
end;

class procedure TAtlasIdeDebugCallStack.SetOrigin(const AOrigin: TAtlasCallStackOrigin);
begin
  FOrigin := AOrigin;
end;

end.
