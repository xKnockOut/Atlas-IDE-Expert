/// <summary>Exception-Verlauf beim Debuggen in der IDE: Halte wegen Exceptions aufnehmen und im Seitenfenster
/// zeigen.</summary>
/// <remarks>
/// Exception-Verlauf beim Debuggen (#517) in der IDE:
///   - Zuhörer der Debug-Sitzung (TAtlasIdeDebugSession): Start einer Sitzung
///     leert den Verlauf; jeder Halt wegen einer Exception (psException,
///     psFault) wird aufgenommen.
///   - Je Halt: Thread (Kennung, Name), Aufrufstapel (oberster Rahmen mit
///     Quelltext = Ort, sonst die Routine des obersten Rahmens), Klasse und
///     Meldung. Die Open Tools API nennt Klasse und Meldung nicht; sie kommen
///     aus dem Exception-Dialog der IDE (TAtlasIdeExceptionDialog), ersatzweise
///     aus den Zustandstexten von Thread und Prozess. Erscheint bis
///     TAtlasIdeExceptionDialog.cWatchMs kein Dialog, steht der Eintrag mit dem,
///     was bekannt ist (Klasse „Exception“ bzw. „Fehler des Betriebssystems“).
///     Liefert der Debugger den Stapel verzögert (csWait, LLDB), fragt Atlas
///     bis zu StackRetries-mal nach.
///   - Still fortsetzen: Steht die Klasse auf der Ignorier-Liste von Atlas
///     („Klasse künftig ignorieren“ im Kontextmenü) oder Klasse + Datei + Zeile
///     im gestarteten Projekt („Nur an dieser Stelle ignorieren“ der
///     Exception-Leiste, #783, nur mit debug.exceptionBanner und
///     debug.exceptionBanner.ignoreAtLocation), schließt Atlas den Dialog mit
///     „Fortsetzen“ und zählt den Eintrag nur (grau). Exception-Regeln
///     (#2549, Meldung nur mit debug.exceptionMessageRules) gehen vor: die
///     erste passende entscheidet über Anhalten, Fortsetzen mit Eintrag oder
///     Fortsetzen ohne Eintrag. Ohne erkannten Dialog
///     setzt Atlas den Prozess direkt fort. Das wirkt ab dem nächsten Halt, also
///     auch im nächsten Lauf. Ob die IDE Exceptions, die in ihren eigenen
///     Debugger-Optionen ignoriert werden, überhaupt meldet, prüft die Studie
///     zu #783.
///   - Fenster „Exception-Verlauf“ (Befehl Atlas.DebugExceptions): Klick springt
///     zur Stelle (Datei aus dem Stapel, notfalls über die Dateien der
///     Projektgruppe gesucht), Kopieren, Klasse ignorieren und wieder anhalten,
///     Verlauf leeren. Ohne debug.exceptionHistory nimmt Atlas nichts auf, das
///     Fenster und der Befehl fehlen, die IDE verhält sich wie ohne Atlas.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Exceptions;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionDialog,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsFrame,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsWindow;

type
  /// <summary>Gerade aufgenommener Halt wegen einer Exception (für #578 und #783).</summary>
  TAtlasDebugExceptionStop = record
    Exception: TAtlasDebugException;
    Frames: TAtlasDebugFrames;
    /// <summary>Halt Nummer (TAtlasIdeDebugSession.StopCount).</summary>
    Stop: Integer;
    /// <summary>Atlas hat still fortgesetzt.</summary>
    Continued: Boolean;
    /// <summary>Dialog der IDE erkannt (mit „Fortsetzen“).</summary>
    Dialog: TAtlasDebugDialogScan;
  end;

  TAtlasDebugExceptionEvent = reference to procedure(const AStop: TAtlasDebugExceptionStop);

  TAtlasDebugExceptionHandler = record
    Handle: Integer;
    Handler: TAtlasDebugExceptionEvent;
  end;

  TAtlasIdeDebugExceptions = class
  private
    FDebug: TAtlasDebugContext;
    FExceptionsWindow: TAtlasIdeDebugExceptionsWindow;
    FExceptionRules: TAtlasIdeExceptionRules;
  public const
    cStackRetries = 10;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugExceptions;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugExceptions);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    /// <summary>Besitzer des Zeitgebers (OnTimer braucht eine Methode eines Objekts).</summary>
    TTicker = class
    private
      FOwner: TAtlasIdeDebugExceptions;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugExceptions);
      /// <summary>Zeitgeber: versucht erneut, den Stapel zu lesen.</summary>
      procedure Tick(Sender: TObject);
    end;
    /// <summary>Aufnahme des aktuellen Halts: Stapel und Dialog, beide müssen fertig sein (Finish).</summary>
    TCapture = record
      Pending: TAtlasDebugExceptionStop;
      State: TAtlasDebugCaptureState;
    end;
    THandlers = record
      Items: TArray<TAtlasDebugExceptionHandler>;
      NextHandle: Integer;
    end;
  private
    FTicker: TTicker;
    FHistory: IAtlasDebugExceptionHistory;
    FIgnore: TAtlasDebugIgnoreList;
    FListener: IAtlasDebugListener;
    FDialog: TAtlasIdeExceptionDialog;
    FRetry: TTimer;
    FCapture: TCapture;
    FMessage: TProc<string>;
    FHandlers: THandlers;
    /// <summary>Quelle der Klasse schon protokolliert (Studie zu #783; einmal je Sitzung).</summary>
    FStatusLogged: Boolean;
    /// <summary>Rückruf der Exception-Leiste für FDialog.MayHide (auch vor Start gesetzt).</summary>
    FMayHide: TAtlasDebugDialogMayHide;
    /// <summary>Halt wegen einer Exception (AFault für Hardwarefehler): nimmt ihn auf, liest den Stapel und beobachtet
    /// den Dialog.</summary>
    procedure Captured(AFault: Boolean);
    /// <summary>Dialog gefunden, während das Programm lief: den Halt sofort aufnehmen (#783).</summary>
    procedure EarlyFound(const AScan: TAtlasDebugDialogScan);
    /// <summary>Während das Programm läuft auf den Exception-Dialog warten.</summary>
    procedure ArmDialog;
    /// <summary>Liest den Stapel des angehaltenen Threads; liefert der Debugger ihn noch nicht, später
    /// erneut.</summary>
    procedure ReadStack;
    /// <summary>Zeitgeber: liest den Stapel, solange er fehlt.</summary>
    procedure RetryTick;
    /// <summary>Dialog erkannt: übernimmt Klasse und Meldung aus AScan.</summary>
    procedure DialogFound(const AScan: TAtlasDebugDialogScan);
    /// <summary>Kein Dialog erschienen: Halt ohne ihn abschließen.</summary>
    procedure DialogTimeout;
    /// <summary>Wenn Stapel und Dialog fertig sind: in den Verlauf, still fortsetzen, melden.</summary>
    procedure Finish;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugExceptionsFrame);
    /// <summary>Füllt das Fenster mit Verlauf und Ignorier-Liste.</summary>
    procedure RefreshWindow;
    /// <summary>Ablage der persönlichen Regeln für TAtlasIdeExceptionRules (#838).</summary>
    function RuleStore: TAtlasExceptionRuleStore;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AExceptionsWindow: TAtlasIdeDebugExceptionsWindow;
      AExceptionRules: TAtlasIdeExceptionRules);
    /// <summary>AMessage: Zeile für die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Meldet ab und gibt alles frei.</summary>
    procedure Release;
    /// <summary>Ist der Verlauf gestartet?</summary>
    function Started: Boolean;
    /// <summary>Wendet die Einstellungen an; ausgeschaltet wird das Fenster verborgen.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>Fenster „Exception-Verlauf“ zeigen.</summary>
    procedure ShowWindow;
    /// <summary>Für #578/#783: nach jedem aufgenommenen Halt wegen einer Exception (auch still fortgesetzt).
    /// Liefert die Kennung für RemoveExceptionHandler; 0, wenn AHandler fehlt.</summary>
    function AddExceptionHandler(const AHandler: TAtlasDebugExceptionEvent): Integer;
    /// <summary>Meldet den Empfänger AHandle ab.</summary>
    procedure RemoveExceptionHandler(AHandle: Integer);
    /// <summary>Verlauf der Exceptions.</summary>
    function History: IAtlasDebugExceptionHistory;
    /// <summary>Übernimmt und speichert die Ignorier-Liste AList.</summary>
    function SaveIgnoreList(const AList: TAtlasDebugIgnoreList): Boolean;
    /// <summary>Den erkannten Dialog des aktuellen Halts mit „Anhalten“ schließen (#783: Leiste statt Dialog).
    /// </summary>
    function BreakDialog: Boolean;
    /// <summary>Entscheidet, ob der Exception-Dialog der IDE unsichtbar bleiben darf (nil = immer sichtbar).
    /// </summary>
    procedure SetDialogMayHide(const AMayHide: TAtlasDebugDialogMayHide);
    /// <summary>Nimmt die Klasse AClass in die Ignorier-Liste auf (AIgnore) oder entfernt sie und speichert.</summary>
    procedure SetIgnored(const AClass: string; AIgnore: Boolean);
    /// <summary>Klasse an Datei und Zeile im Projekt künftig still fortsetzen (#783). False, wenn sie schon
    /// gemerkt war oder etwas fehlt.</summary>
    function IgnoreLocation(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  System.IOUtils,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.Text.AppData;

function Folder: string;
begin
  Result := TPath.Combine(TAppData.Local, 'Atlas');
end;

/// <summary>Klasse und Meldung aus dem Zustandstext von Thread bzw. Prozess; ALogged: Quelle schon protokolliert.
/// </summary>
procedure StatusTexts(ADebug: TAtlasDebugContext; var ALogged: Boolean; out AClass, AMessage: string);
var
  mThread: IOTAThread;
  mProcess: IOTAProcess;
  mSource: string;
begin
  AClass := '';
  AMessage := '';
  mSource := 'keinem';
  mThread := TAtlasIdeDebugSession.StoppedThread;
  mProcess := TAtlasIdeDebugSession.Process;
  try
    if (mThread <> nil) and ADebug.StopLogic.Exceptions.ParseStatus(mThread.GetStatusString, AClass, AMessage) then
    begin
      mSource := 'Thread';
    end
    else if (mProcess <> nil) and ADebug.StopLogic.Exceptions.ParseStatus(mProcess.GetStatusString, AClass,
      AMessage) then
    begin
      mSource := 'Prozess';
    end;
  except
    // Ältere Debugger ohne Zustandstexte.
    on E: Exception do
    begin
      TAtlasGuard.Log('Debugger: Zustandstext nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      AClass := '';
      AMessage := '';
    end;
  end;
  if mSource = 'keinem' then
  begin
    AClass := '';
    AMessage := '';
  end;
  // Für die Studie (#783, S3): woher die Klasse kam, nie der Text (er kann Daten des Programms enthalten).
  if not ALogged then
  begin
    ALogged := True;
    TAtlasGuard.Log(Format('Exception-Halt: Klasse aus dem Zustandstext von %s', [mSource]));
  end;
end;

{ TAtlasIdeDebugExceptions.TListener }

constructor TAtlasIdeDebugExceptions.TListener.Create(AOwner: TAtlasIdeDebugExceptions);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugExceptions.TListener.DebugStarted;
begin
  if not TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    Exit;
  end;
  FOwner.FHistory.StartSession;
  FOwner.FExceptionRules.SessionStarted;
  FOwner.FDialog.NewSession;
  FOwner.FStatusLogged := False;
  FOwner.FDebug.StopLogic.Exceptions.ResetCapture(FOwner.FCapture.State);
  FOwner.FDebug.Sources.Clear;
  FOwner.RefreshWindow;
  FOwner.ArmDialog;
end;

procedure TAtlasIdeDebugExceptions.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  // Schon über den Dialog aufgenommen (EarlyFound): nicht doppelt.
  if FOwner.FCapture.State.EarlyStop = FOwner.FDebug.Session.StopCount then
  begin
    Exit;
  end;
  // Ein Halt ohne Dialog (Haltepunkt, Schritt): solange er steht, nicht weiter nach dem Dialog suchen.
  if FOwner.FDialog.Armed then
  begin
    FOwner.FDialog.Cancel;
  end;
  if (AStop = TAtlasDebugStop.Paused) or not TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    Exit;
  end;
  FOwner.Captured(AStop = TAtlasDebugStop.Fault);
end;

procedure TAtlasIdeDebugExceptions.TListener.DebugResumed;
begin
  // Weiter ohne Dialog (etwa F9 im Dialog): mit dem Bekannten aufnehmen.
  if FOwner.FCapture.State.HasPending then
  begin
    FOwner.FDebug.StopLogic.Exceptions.ForceCapture(FOwner.FCapture.State);
    FOwner.FDialog.Cancel;
    FOwner.FRetry.Enabled := False;
    FOwner.Finish;
  end;
  FOwner.ArmDialog;
end;

procedure TAtlasIdeDebugExceptions.TListener.DebugEnded;
begin
  DebugResumed;
  FOwner.FDialog.Cancel;
end;

{ TAtlasIdeDebugExceptions }

constructor TAtlasIdeDebugExceptions.Create(ADebug: TAtlasDebugContext;
  AExceptionsWindow: TAtlasIdeDebugExceptionsWindow; AExceptionRules: TAtlasIdeExceptionRules);
begin
  inherited Create;
  FDebug := ADebug;
  FExceptionsWindow := AExceptionsWindow;
  FExceptionRules := AExceptionRules;
end;

procedure TAtlasIdeDebugExceptions.Captured(AFault: Boolean);
var
  mThread: IOTAThread;
  mExceptionClass, mMessage: string;
begin
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if mThread = nil then
  begin
    Exit;
  end;
  // Ein noch offener Halt (kein Dialog, kein Weiterlaufen dazwischen) zuerst abschließen.
  if FCapture.State.HasPending then
  begin
    FDebug.StopLogic.Exceptions.ForceCapture(FCapture.State);
    Finish;
  end;
  StatusTexts(FDebug, FStatusLogged, mExceptionClass, mMessage);
  mExceptionClass := FDebug.StopLogic.Exceptions.ClassOrFallback(mExceptionClass, AFault,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsFault),
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsUnknownClass));
  FCapture.Pending := Default(TAtlasDebugExceptionStop);
  FCapture.Pending.Stop := FDebug.Session.StopCount;
  FCapture.Pending.Exception := TAtlasDebugException.Create(Now, mExceptionClass, mMessage, mThread.GetOSThreadID,
    TAtlasIdeDebugSession.ThreadName(mThread));
  FDebug.StopLogic.Exceptions.OpenCapture(FCapture.State);
  ReadStack;
  FDialog.Watch(DialogFound, DialogTimeout);
end;

procedure TAtlasIdeDebugExceptions.EarlyFound(const AScan: TAtlasDebugDialogScan);
var
  mThread: IOTAThread;
begin
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if mThread = nil then
  begin
    Exit;
  end;
  if FCapture.State.HasPending then
  begin
    FDebug.StopLogic.Exceptions.ForceCapture(FCapture.State);
    Finish;
  end;
  // Die Session zählt diesen Halt erst, wenn die IDE ihren Dialog geschlossen hat: Nummer vorwegnehmen.
  FCapture.State.EarlyStop := FDebug.Session.StopCount + 1;
  FCapture.Pending := Default(TAtlasDebugExceptionStop);
  FCapture.Pending.Stop := FCapture.State.EarlyStop;
  FCapture.Pending.Exception := TAtlasDebugException.Create(Now, AScan.ExceptionClass, AScan.Message,
    mThread.GetOSThreadID, TAtlasIdeDebugSession.ThreadName(mThread));
  FDebug.StopLogic.Exceptions.OpenCapture(FCapture.State);
  ReadStack;
  // Der Dialog ist schon erkannt (FDialog kennt seine Knöpfe): kein neues Watch, das ihn vergäße.
  DialogFound(AScan);
end;

procedure TAtlasIdeDebugExceptions.ArmDialog;
begin
  if (FDialog <> nil) and TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    FDialog.Arm(EarlyFound);
  end;
end;

procedure TAtlasIdeDebugExceptions.ReadStack;
var
  mFrames: TAtlasDebugFrames;
  mThread: IOTAThread;
begin
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if mThread = nil then
  begin
    FCapture.State.StackDone := True;
    Finish;
    Exit;
  end;
  case TAtlasIdeDebugSession.ReadStack(mThread, cAtlasDebugMaxFrames, mFrames) of
    TAtlasDebugStackRead.Wait:
      begin
        if FDebug.StopLogic.Exceptions.RetryCaptureStack(FCapture.State, cStackRetries) then
        begin
          FRetry.Enabled := True;
          Exit;
        end;
      end;
    TAtlasDebugStackRead.Ready:
      begin
        // Pfade auflösen, eigenen Code markieren (#578); mit debug.justMyCode ist der Ort der erste eigene Rahmen.
        FDebug.Sources.MarkFrames(mFrames);
        FCapture.Pending.Frames := mFrames;
        FDebug.StopLogic.Exceptions.ApplyFrames(FCapture.Pending.Exception, mFrames,
          TAtlasDebuggerSettings.Current.DebugJustMyCode);
      end;
  end;
  FCapture.State.StackDone := True;
  Finish;
end;

procedure TAtlasIdeDebugExceptions.RetryTick;
begin
  FRetry.Enabled := False;
  if FCapture.State.HasPending and not FCapture.State.StackDone then
  begin
    ReadStack;
  end;
end;

procedure TAtlasIdeDebugExceptions.DialogFound(const AScan: TAtlasDebugDialogScan);
begin
  if not FCapture.State.HasPending then
  begin
    Exit;
  end;
  FCapture.Pending.Dialog := AScan;
  FCapture.Pending.Exception.ExceptionClass := AScan.ExceptionClass;
  FCapture.Pending.Exception.Message := AScan.Message;
  FCapture.State.DialogDone := True;
  Finish;
end;

procedure TAtlasIdeDebugExceptions.DialogTimeout;
begin
  if not FCapture.State.HasPending then
  begin
    Exit;
  end;
  FCapture.State.DialogDone := True;
  Finish;
end;

/// <summary>Gilt „an dieser Stelle nicht mehr anhalten“ (Leiste und Einstellung an)?</summary>
function LocationsActive: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionBanner and
    TAtlasDebuggerSettings.Current.DebugExceptionBannerIgnoreAtLocation;
end;

/// <summary>Ruft AHandler unter der Sicherung auf; ein Fehler hält die übrigen nicht auf.</summary>
procedure CallHandler(const AHandler: TAtlasDebugExceptionEvent;
  const AStop: TAtlasDebugExceptionStop);
var
  mStop: TAtlasDebugExceptionStop;
begin
  mStop := AStop;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      AHandler(mStop);
    end);
end;

/// <summary>Regeln und Ignorier-Liste anwenden: still fortsetzen oder halten.</summary>
function AutoOf(ADebug: TAtlasDebugContext; AExceptionRules: TAtlasIdeExceptionRules;
  const AIgnore: TAtlasDebugIgnoreList; const AStop: TAtlasDebugExceptionStop): TAtlasDebugAutoContinue;
var
  mAction: TAtlasExceptionAction;
  mRules: IAtlasDebugExceptionRulesLogic;
begin
  // Klasse bzw. Ort auf der Ignorier-Liste: Dialog mit „Fortsetzen“ schließen und nur zählen.
  mRules := ADebug.StopLogic.ExceptionRules;
  Result := ADebug.StopLogic.ExceptionBar.AutoContinue(mRules.IgnoresClass(AIgnore, AStop.Exception.ExceptionClass),
    mRules.IgnoresLocation(AIgnore, ADebug.Session.Launch.Project, AStop.Exception.ExceptionClass,
    AStop.Exception.FileName, AStop.Exception.Line), LocationsActive);
  // Regeln gehen vor (persönliche, dann die des Projekts); ihr Ort ist der erste eigene Rahmen.
  if AExceptionRules.Decide(AIgnore.Rules, TAtlasExceptionFacts.Create(AStop.Exception.ExceptionClass,
    AStop.Exception.Message, ADebug.StopLogic.ExceptionRules.OwnRoutine(AStop.Frames)), mAction) then
  begin
    Result := ADebug.StopLogic.ExceptionBar.WithRule(Result, True, mAction);
  end;
end;

{ TAtlasIdeDebugExceptions }

procedure TAtlasIdeDebugExceptions.Finish;
var
  mDone: TAtlasDebugExceptionStop;
  mEntry: TAtlasDebugExceptionHandler;
  mHandlers: TArray<TAtlasDebugExceptionHandler>;
  mAuto: TAtlasDebugAutoContinue;
begin
  if not FDebug.StopLogic.Exceptions.TakeCapture(FCapture.State) then
  begin
    Exit;
  end;
  mDone := FCapture.Pending;
  mAuto := AutoOf(FDebug, FExceptionRules, FIgnore, mDone);
  // Ohne erkannten Dialog (keiner erschienen oder nicht lesbar) steht der Prozess nur: direkt fortsetzen.
  case FDebug.StopLogic.Exceptions.ResumeOf(mAuto, mDone.Dialog.HasException) of
    TAtlasDebugCaptureResume.ByDialog:
      mDone.Continued := mDone.Dialog.CanContinue and FDialog.ContinueFound;
    TAtlasDebugCaptureResume.ByProcess:
      mDone.Continued := (FDebug.Session.StopCount = mDone.Stop) and FDebug.Session.Resume;
  end;
  mDone.Exception.Ignored := mDone.Continued;
  // Regel „weiterlaufen“: kein Eintrag im Verlauf.
  if not (mDone.Continued and (mAuto = TAtlasDebugAutoContinue.Silent)) then
  begin
    FHistory.Add(mDone.Exception);
    RefreshWindow;
  end;
  mHandlers := FHandlers.Items;
  for mEntry in mHandlers do
  begin
    CallHandler(mEntry.Handler, mDone);
  end;
end;

/// <summary>Eigene Routine: Jeder Aufruf braucht seine eigene gefangene Variable.</summary>
function TAtlasIdeDebugExceptions.RuleStore: TAtlasExceptionRuleStore;
begin
  Result.Read :=
    function: TAtlasExceptionRuleList
    begin
      Result := FIgnore.Rules;
    end;
  Result.Save :=
    procedure(const ARules: TAtlasExceptionRuleList; const ASaid: string)
    var
      mList: TAtlasDebugIgnoreList;
    begin
      mList := FIgnore;
      mList.Rules := ARules;
      if SaveIgnoreList(mList) and (ASaid <> '') and Assigned(FMessage) then
      begin
        FMessage(ASaid);
      end;
    end;
end;

/// <summary>Regeln nach Meldungstext (#2549) und Fenster „Exception-Regeln“ (#838) im Kontextmenü des Verlaufs.
/// </summary>
procedure WireRuleHooks(AExceptionRules: TAtlasIdeExceptionRules; AFrame: TAtlasDebugExceptionsFrame);
begin
  AFrame.Hooks.MessageRule :=
    procedure(AException: TAtlasDebugException; AIgnore: Boolean)
    begin
      AExceptionRules.AskMessageRule(AException, AIgnore);
    end;
  AFrame.Hooks.RemoveMessageRules :=
    procedure(AClass: string)
    begin
      AExceptionRules.RemoveMessageRules(AClass);
    end;
  AFrame.Hooks.ShowRules :=
    procedure
    begin
      AExceptionRules.ShowWindow;
    end;
  AFrame.Hooks.MessageRulesOn := TAtlasDebuggerSettings.Current.DebugExceptionMessageRules;
end;

{ TAtlasIdeDebugExceptions }

procedure TAtlasIdeDebugExceptions.WireFrame(AFrame: TAtlasDebugExceptionsFrame);
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  AFrame.Hooks.Open :=
    procedure(AException: TAtlasDebugException)
    var
      Path: string;
    begin
      Path := FDebug.Sources.Resolve(AException.FileName);
      if Path <> '' then
      begin
        TAtlasIdeNavigation.GoToLocation(Path, AException.Line - 1, 0);
      end
      else if Assigned(FMessage) then
      begin
        FMessage(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsNoSource, [AException.FileName]));
      end;
    end;
  // Rahmen aus dem Aufrufstapel (#578): Pfad ist schon aufgelöst.
  AFrame.Stack.OnOpenFrame :=
    procedure(AFrameInfo: TAtlasDebugFrame)
    begin
      TAtlasIdeNavigation.GoToLocation(AFrameInfo.FileName, AFrameInfo.Line - 1, 0);
    end;
  AFrame.Hooks.Copy :=
    procedure(AException: TAtlasDebugException)
    begin
      Clipboard.AsText := FDebug.StopLogic.Exceptions.ExceptionCopyText(AException);
    end;
  AFrame.Hooks.IgnoreClass :=
    procedure(AClass: string; AIgnore: Boolean)
    begin
      SetIgnored(AClass, AIgnore);
    end;
  AFrame.Hooks.Clear :=
    procedure
    begin
      if FHistory <> nil then
      begin
        FHistory.Clear;
      end;
      RefreshWindow;
    end;
  WireRuleHooks(FExceptionRules, AFrame);
  AFrame.Stack.JustMyCode := TAtlasDebuggerSettings.Current.DebugJustMyCode;
  AFrame.SetHistory(FHistory, FIgnore);
end;

procedure TAtlasIdeDebugExceptions.RefreshWindow;
var
  mFrame: TAtlasDebugExceptionsFrame;
begin
  mFrame := FExceptionsWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.Stack.JustMyCode := TAtlasDebuggerSettings.Current.DebugJustMyCode;
    mFrame.Hooks.MessageRulesOn := TAtlasDebuggerSettings.Current.DebugExceptionMessageRules;
    mFrame.SetHistory(FHistory, FIgnore);
  end;
end;

procedure TAtlasIdeDebugExceptions.SetIgnored(const AClass: string; AIgnore: Boolean);
var
  mList: TAtlasDebugIgnoreList;
  mChanged: Boolean;
begin
  mList := FIgnore;
  if AIgnore then
  begin
    mChanged := FDebug.StopLogic.ExceptionRules.AddIgnoredClass(mList, AClass);
  end
  else
  begin
    mChanged := FDebug.StopLogic.ExceptionRules.RemoveIgnoredClass(mList, AClass);
  end;
  if not mChanged then
  begin
    Exit;
  end;
  if SaveIgnoreList(mList) and Assigned(FMessage) then
  begin
    if AIgnore then
    begin
      FMessage(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsIgnoredClassSaid, [AClass]));
    end
    else
    begin
      FMessage(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsStopAgainSaid, [AClass]));
    end;
  end;
end;

procedure TAtlasIdeDebugExceptions.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FHistory = nil then
  begin
    FHistory := FDebug.StopLogic.Exceptions.NewHistory();
  end;
  FIgnore := FDebug.StopLogic.ExceptionRules.LoadIgnoreList(Folder);
  FExceptionRules.Bind(RuleStore);
  if FDialog = nil then
  begin
    FDialog := TAtlasIdeExceptionDialog.Create(FDebug);
  end;
  FDialog.MayHide := FMayHide;
  if FRetry = nil then
  begin
    FRetry := TTimer.Create(nil);
    FRetry.Enabled := False;
    FRetry.Interval := 100;
    if FTicker = nil then
    begin
      FTicker := TTicker.Create(Self);
    end;
    FRetry.OnTimer := FTicker.Tick;
  end;
  FExceptionsWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugExceptionsFrame)
    begin
      WireFrame(AFrame);
    end;
  FExceptionsWindow.Prepare;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugExceptions.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FExceptionRules.Bind(Default(TAtlasExceptionRuleStore));
  FHandlers.Items := nil;
  FDebug.StopLogic.Exceptions.ResetCapture(FCapture.State);
  FExceptionsWindow.Release;
  FreeAndNil(FRetry);
  FreeAndNil(FTicker);
  FreeAndNil(FDialog);
  FHistory := nil;
  FDebug.Sources.Release;
  FMessage := nil;
end;

function TAtlasIdeDebugExceptions.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugExceptions.ApplySettings;
begin
  // debug.ownCodeFolders bzw. debug.justMyCode geändert (#578): Ordner neu, Anzeige des Stapels neu.
  FDebug.Sources.Clear;
  if not TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    FExceptionsWindow.Hide;
    Exit;
  end;
  RefreshWindow;
end;

procedure TAtlasIdeDebugExceptions.ThemeChanged;
begin
  FExceptionsWindow.ApplyTheme;
end;

procedure TAtlasIdeDebugExceptions.ShowWindow;
var
  mFrame: TAtlasDebugExceptionsFrame;
begin
  if not TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    Exit;
  end;
  mFrame := FExceptionsWindow.Show;
  if mFrame <> nil then
  begin
    WireFrame(mFrame);
    mFrame.SetHistory(FHistory, FIgnore);
  end;
end;

function TAtlasIdeDebugExceptions.AddExceptionHandler(const AHandler: TAtlasDebugExceptionEvent): Integer;
var
  mEntry: TAtlasDebugExceptionHandler;
begin
  Result := 0;
  if not Assigned(AHandler) then
  begin
    Exit;
  end;
  Inc(FHandlers.NextHandle);
  mEntry.Handle := FHandlers.NextHandle;
  mEntry.Handler := AHandler;
  FHandlers.Items := FHandlers.Items + [mEntry];
  Result := mEntry.Handle;
end;

{ TAtlasIdeDebugExceptions.TTicker }

constructor TAtlasIdeDebugExceptions.TTicker.Create(AOwner: TAtlasIdeDebugExceptions);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugExceptions.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.RetryTick);
end;

{ TAtlasIdeDebugExceptions }

procedure TAtlasIdeDebugExceptions.RemoveExceptionHandler(AHandle: Integer);
var
  mIndex: Integer;
begin
  for mIndex := High(FHandlers.Items) downto 0 do
  begin
    if FHandlers.Items[mIndex].Handle = AHandle then
    begin
      Delete(FHandlers.Items, mIndex, 1);
    end;
  end;
end;

function TAtlasIdeDebugExceptions.History: IAtlasDebugExceptionHistory;
begin
  Result := FHistory;
end;

function TAtlasIdeDebugExceptions.SaveIgnoreList(const AList: TAtlasDebugIgnoreList): Boolean;
begin
  FIgnore := AList;
  Result := FDebug.StopLogic.ExceptionRules.SaveIgnoreList(Folder, FIgnore);
  RefreshWindow;
  if not Result and Assigned(FMessage) then
  begin
    FMessage(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugIgnoreListNotSaved,
      [TAtlasDebugIgnoreList.cFileName]));
  end;
end;

function TAtlasIdeDebugExceptions.BreakDialog: Boolean;
begin
  Result := (FDialog <> nil) and FDialog.BreakFound;
end;

procedure TAtlasIdeDebugExceptions.SetDialogMayHide(const AMayHide: TAtlasDebugDialogMayHide);
begin
  FMayHide := AMayHide;
  if FDialog <> nil then
  begin
    FDialog.MayHide := AMayHide;
  end;
end;

function TAtlasIdeDebugExceptions.IgnoreLocation(const AProject, AClass, AFileName: string;
  ALine: Integer): Boolean;
var
  mList: TAtlasDebugIgnoreList;
begin
  mList := FIgnore;
  Result := FDebug.StopLogic.Exceptions.CanIgnoreLocation(AProject, AFileName, ALine) and
    FDebug.StopLogic.ExceptionRules.AddIgnoredLocation(mList, AProject, AClass, AFileName, ALine);
  if not Result then
  begin
    Exit;
  end;
  if SaveIgnoreList(mList) and Assigned(FMessage) then
  begin
    FMessage(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugBannerIgnoredLocationSaid,
      [AClass, ExtractFileName(AFileName) + ':' + IntToStr(ALine)]));
  end;
end;

end.
