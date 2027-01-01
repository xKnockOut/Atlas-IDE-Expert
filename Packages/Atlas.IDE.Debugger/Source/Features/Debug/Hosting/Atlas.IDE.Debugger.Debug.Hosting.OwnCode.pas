/// <summary>Nur eigener Code beim Debuggen (#578) in der IDE: Schritte und Sprünge in fremden Code laufen bis zur
/// Rückkehr in eigenen Code weiter.</summary>
/// <remarks>Was die Open Tools API dafür hergibt (Prüfung aus dem Issue):
///   - Aufrufstapel: IOTAThread.GetCallCount/GetCallHeader/GetCallPos (über
///     TAtlasIdeDebugSession.ReadStack, mit csWait unter LLDB).
///   - Schritte: IOTAProcess.Run(ormRunUntilReturn) setzt bis zur Rückkehr fort.
///   - Was der Benutzer gedrückt hat, meldet die OTA nicht. Den Schritt
///     „Einzelne Anweisung“ (F7) meldet TAtlasIdeDebugTrace, auch wenn Atlas
///     selbst hineinspringt (Schrittfilter #850); Atlas merkt ihn sich.
///   - Den Editor setzt IOTAActionServices/IOTAEditView (Sprung, Markierung).
/// Ablauf:
///   - F7: Hält der Schritt in Code ohne Quelltext (oberster Rahmen ohne Datei,
///     die IDE zeigt sonst die CPU-Ansicht), setzt Atlas „Bis zur Rückkehr“
///     fort, bis wieder Quelltext erreicht ist (höchstens
///     TAtlasDebugOwnCode.cMaxReturns-mal).
///   - Exception: Ist der oberste Rahmen mit Quelltext kein eigener Code,
///     springt Atlas nach dem Schließen des Exception-Dialogs der IDE (kein
///     modales Fenster mehr, Prozess steht noch am selben Halt) zur ersten
///     eigenen Zeile des Stapels und markiert sie. Der ursprüngliche Ort bleibt
///     über den Aufrufstapel der IDE und das Fenster „Atlas: Exceptions“
///     erreichbar.
/// Ohne debug.justMyCode ist nichts angemeldet und die Aktion unverändert.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.OwnCode;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Trace,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugOwnCode = class
  private
    FDebug: TAtlasDebugContext;
  public const
    /// <summary>Name des Empfängers bei TAtlasIdeDebugTrace.</summary>
    cTraceHandler = 'OwnCode';
    /// <summary>So lange wartet Atlas höchstens auf das Schließen des Exception-Dialogs.</summary>
    cJumpWaitMs = 120000;
    cIntervalMs = 150;
    cStackRetries = 10;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugOwnCode;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugOwnCode);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    private
      FOwner: TAtlasIdeDebugOwnCode;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugOwnCode);
      /// <summary>Zeitgeber nach einem Schritt: prüft den Halt.</summary>
      procedure StepTick(Sender: TObject);
      /// <summary>Zeitgeber nach einem Sprung: prüft den Halt.</summary>
      procedure JumpTick(Sender: TObject);
    end;
  private
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FStepTimer: TTimer;
    FJumpTimer: TTimer;
    FMessage: TProc<string>;
    FStepping: Boolean;
    /// <summary>StopCount beim Auslösen des Schritts; der nächste Halt (+1) gehört dazu.</summary>
    FStepStop: Integer;
    FReturns: Integer;
    FStepRetries: Integer;
    FJumpStop: Integer;
    FJumpStarted: UInt64;
    FJumpQuiet: Integer;
    FJumpRetries: Integer;
    /// <summary>Merkt einen Schritt, wenn „Nur eigener Code“ an und das Programm angehalten ist.</summary>
    procedure Stepped;
    /// <summary>Nach einem Schritt: liegt der Halt in fremdem Code, bis zur Rückkehr weiterlaufen.</summary>
    procedure CheckStep;
    /// <summary>Startet die Prüfung nach einem Sprung, wenn „Nur eigener Code“ an ist.</summary>
    procedure ScheduleJump;
    /// <summary>Nach einem Sprung: Aufrufstapel lesen und zum eigenen Code springen.</summary>
    procedure CheckJump;
    /// <summary>Darf der Sprung jetzt lesen? Hält den Zeitgeber an, wenn der Halt nicht mehr gilt.</summary>
    function JumpReady: Boolean;
    /// <summary>Zum ersten eigenen Rahmen springen und es melden.</summary>
    procedure JumpTo(const AFrames: TAtlasDebugFrames);
    /// <summary>Liest den Aufrufstapel des angehaltenen Threads in AFrames.</summary>
    function ReadFrames(out AFrames: TAtlasDebugFrames): TAtlasDebugStackRead;
    /// <summary>Neuer gestoppter Zeitgeber mit AOnTimer.</summary>
    class function NewTimer(const AOnTimer: TNotifyEvent): TTimer; static;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Beendet den Teil: Beobachter und Handler abmelden, Zeitgeber freigeben.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl Atlas.DebugJustMyCode: debug.justMyCode umschalten und speichern.</summary>
    class procedure ToggleSetting(const AMessage: TProc<string>); static;
    /// <summary>Gemeldeter Schritt (TAtlasIdeDebugTrace): nur „Einzelne Anweisung“ zählt.</summary>
    procedure Traced(AKind: TAtlasTraceKind);
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts;

{ TAtlasIdeDebugOwnCode.TTicker }

constructor TAtlasIdeDebugOwnCode.TTicker.Create(AOwner: TAtlasIdeDebugOwnCode);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugOwnCode.TTicker.StepTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.CheckStep);
end;

procedure TAtlasIdeDebugOwnCode.TTicker.JumpTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.CheckJump);
end;

{ TAtlasIdeDebugOwnCode.TListener }

constructor TAtlasIdeDebugOwnCode.TListener.Create(AOwner: TAtlasIdeDebugOwnCode);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugOwnCode.TListener.DebugStarted;
begin
  FOwner.FStepping := False;
  FOwner.FJumpTimer.Enabled := False;
  FOwner.FStepTimer.Enabled := False;
end;

procedure TAtlasIdeDebugOwnCode.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  case AStop of
    TAtlasDebugStop.Paused:
      // Nur der Halt direkt nach dem Schritt bzw. nach Atlas' „Bis zur Rückkehr“ gehört dazu.
      if FOwner.FStepping and (FOwner.FDebug.Session.StopCount = FOwner.FStepStop + 1) then
      begin
        FOwner.FStepRetries := 0;
        FOwner.CheckStep;
      end
      else
      begin
        FOwner.FStepping := False;
      end;
    TAtlasDebugStop.Exception, TAtlasDebugStop.Fault:
      begin
        FOwner.FStepping := False;
        FOwner.ScheduleJump;
      end;
  end;
end;

procedure TAtlasIdeDebugOwnCode.TListener.DebugEnded;
begin
  FOwner.FStepping := False;
  FOwner.FJumpTimer.Enabled := False;
  FOwner.FStepTimer.Enabled := False;
end;

{ TAtlasIdeDebugOwnCode }

constructor TAtlasIdeDebugOwnCode.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeDebugOwnCode.Stepped;
begin
  if not TAtlasDebuggerSettings.Current.DebugJustMyCode or (TAtlasIdeDebugSession.StoppedThread = nil) then
  begin
    Exit;
  end;
  FStepping := True;
  FStepStop := FDebug.Session.StopCount;
  FReturns := 0;
end;

procedure TAtlasIdeDebugOwnCode.CheckStep;
var
  mFrames: TAtlasDebugFrames;
begin
  FStepTimer.Enabled := False;
  if not FStepping then
  begin
    Exit;
  end;
  case ReadFrames(mFrames) of
    TAtlasDebugStackRead.Wait:
      begin
        Inc(FStepRetries);
        if FStepRetries <= cStackRetries then
        begin
          FStepTimer.Enabled := True;
        end
        else
        begin
          FStepping := False;
        end;
        Exit;
      end;
    TAtlasDebugStackRead.None:
      begin
        FStepping := False;
        Exit;
      end;
  end;
  if not FDebug.CallStackLogic.ShouldReturn(TAtlasDebuggerSettings.Current.DebugJustMyCode, FStepping, mFrames,
    FReturns) then
  begin
    FStepping := False;
    Exit;
  end;
  Inc(FReturns);
  FStepStop := FDebug.Session.StopCount;
  if not FDebug.Session.RunMode(ormRunUntilReturn) then
  begin
    FStepping := False;
  end;
end;

procedure TAtlasIdeDebugOwnCode.ScheduleJump;
begin
  if not TAtlasDebuggerSettings.Current.DebugJustMyCode then
  begin
    Exit;
  end;
  FJumpStop := FDebug.Session.StopCount;
  FJumpStarted := TThread.GetTickCount64;
  FJumpQuiet := 0;
  FJumpRetries := 0;
  FJumpTimer.Enabled := True;
end;

procedure TAtlasIdeDebugOwnCode.CheckJump;
var
  mFrames: TAtlasDebugFrames;
begin
  if not JumpReady then
  begin
    Exit;
  end;
  case ReadFrames(mFrames) of
    TAtlasDebugStackRead.Wait:
      begin
        Inc(FJumpRetries);
        if FJumpRetries > cStackRetries then
        begin
          FJumpTimer.Enabled := False;
        end;
      end;
    TAtlasDebugStackRead.None:
      FJumpTimer.Enabled := False;
  else
    begin
      FJumpTimer.Enabled := False;
      JumpTo(mFrames);
    end;
  end;
end;

function TAtlasIdeDebugOwnCode.JumpReady: Boolean;
begin
  Result := False;
  // Weitergelaufen (Fortsetzen, still fortgesetzt) oder neuer Halt: kein Sprung.
  if (FDebug.Session.StopCount <> FJumpStop) or (TAtlasIdeDebugSession.StoppedThread = nil) or
    (TThread.GetTickCount64 - FJumpStarted > cJumpWaitMs) then
  begin
    FJumpTimer.Enabled := False;
  end
  // Erst wenn der Exception-Dialog zu ist und die IDE ihren Ort gezeigt hat (zwei ruhige Takte).
  else if Application.ModalLevel > 0 then
  begin
    FJumpQuiet := 0;
  end
  else
  begin
    Inc(FJumpQuiet);
    Result := FJumpQuiet >= 2;
  end;
end;

procedure TAtlasIdeDebugOwnCode.JumpTo(const AFrames: TAtlasDebugFrames);
var
  mIndex: Integer;
begin
  mIndex := FDebug.CallStackLogic.JumpIndex(AFrames, TAtlasDebuggerSettings.Current.DebugJustMyCode);
  if mIndex < 0 then
  begin
    Exit;
  end;
  TAtlasIdeNavigation.MarkLine(AFrames[mIndex].FileName, AFrames[mIndex].Line - 1);
  if Assigned(FMessage) then
  begin
    FMessage(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugJustMyCodeJumped,
      [ExtractFileName(AFrames[mIndex].FileName), AFrames[mIndex].Line, mIndex]));
  end;
end;

function TAtlasIdeDebugOwnCode.ReadFrames(out AFrames: TAtlasDebugFrames): TAtlasDebugStackRead;
var
  mThread: IOTAThread;
begin
  AFrames := nil;
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if mThread = nil then
  begin
    Exit(TAtlasDebugStackRead.None);
  end;
  Result := TAtlasIdeDebugSession.ReadStack(mThread, cAtlasDebugMaxFrames, AFrames);
  if Result = TAtlasDebugStackRead.Ready then
  begin
    FDebug.Sources.MarkFrames(AFrames);
  end;
end;

class function TAtlasIdeDebugOwnCode.NewTimer(const AOnTimer: TNotifyEvent): TTimer;
begin
  Result := TTimer.Create(nil);
  Result.Enabled := False;
  Result.Interval := cIntervalMs;
  Result.OnTimer := AOnTimer;
end;

procedure TAtlasIdeDebugOwnCode.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FTicker = nil then
  begin
    FTicker := TTicker.Create(Self);
  end;
  if FStepTimer = nil then
  begin
    FStepTimer := NewTimer(FTicker.StepTick);
  end;
  if FJumpTimer = nil then
  begin
    FJumpTimer := NewTimer(FTicker.JumpTick);
  end;
  FDebug.Trace.AddHandler(cTraceHandler,
    procedure(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin)
    begin
      Traced(AKind);
    end);
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugOwnCode.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FDebug.Trace.RemoveHandler(cTraceHandler);
  FreeAndNil(FStepTimer);
  FreeAndNil(FJumpTimer);
  FreeAndNil(FTicker);
  FStepping := False;
  FMessage := nil;
  // Den Zwischenspeicher teilt sich Atlas mit dem Exception-Verlauf; er baut ihn bei Bedarf neu auf.
  FDebug.Sources.Release;
end;

function TAtlasIdeDebugOwnCode.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeDebugOwnCode.ToggleSetting(const AMessage: TProc<string>);
var
  mNext: TAtlasDebuggerValues;
begin
  mNext := TAtlasDebuggerSettings.Stored;
  mNext.DebugJustMyCode := not mNext.DebugJustMyCode;
  TAtlasDebuggerSettings.Update(mNext);
  if Assigned(AMessage) then
  begin
    if mNext.DebugJustMyCode then
    begin
      AMessage(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugJustMyCodeOn));
    end
    else
    begin
      AMessage(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugJustMyCodeOff));
    end;
  end;
end;

procedure TAtlasIdeDebugOwnCode.Traced(AKind: TAtlasTraceKind);
begin
  if AKind = TAtlasTraceKind.TraceInto then
  begin
    Stepped;
  end;
end;

end.
