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
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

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
  public const
    cStackRetries = 10;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    /// <summary>Besitzer des Zeitgebers (OnTimer braucht eine Methode eines Objekts).</summary>
    TTicker = class
    public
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
  private class var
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
    class procedure Captured(AFault: Boolean); static;
    /// <summary>Dialog gefunden, während das Programm lief: den Halt sofort aufnehmen (#783).</summary>
    class procedure EarlyFound(const AScan: TAtlasDebugDialogScan); static;
    /// <summary>Während das Programm läuft auf den Exception-Dialog warten.</summary>
    class procedure ArmDialog; static;
    /// <summary>Liest den Stapel des angehaltenen Threads; liefert der Debugger ihn noch nicht, später
    /// erneut.</summary>
    class procedure ReadStack; static;
    /// <summary>Zeitgeber: liest den Stapel, solange er fehlt.</summary>
    class procedure RetryTick; static;
    /// <summary>Dialog erkannt: übernimmt Klasse und Meldung aus AScan.</summary>
    class procedure DialogFound(const AScan: TAtlasDebugDialogScan); static;
    /// <summary>Kein Dialog erschienen: Halt ohne ihn abschließen.</summary>
    class procedure DialogTimeout; static;
    /// <summary>Wenn Stapel und Dialog fertig sind: in den Verlauf, still fortsetzen, melden.</summary>
    class procedure Finish; static;
    /// <summary>Ruft AHandler mit AStop geschützt auf.</summary>
    class procedure CallHandler(const AHandler: TAtlasDebugExceptionEvent;
      const AStop: TAtlasDebugExceptionStop); static;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    class procedure WireFrame(AFrame: TAtlasDebugExceptionsFrame); static;
    /// <summary>Füllt das Fenster mit Verlauf und Ignorier-Liste.</summary>
    class procedure RefreshWindow; static;
    /// <summary>Nimmt die Klasse AClass in die Ignorier-Liste auf (AIgnore) oder entfernt sie und speichert.</summary>
    class procedure SetIgnored(const AClass: string; AIgnore: Boolean); static;
    /// <summary>Persönliche Exception-Regeln (#2549, #838) aus debug-ignore.json.</summary>
    class function Rules: TAtlasExceptionRuleList; static;
    /// <summary>Persönliche Regeln ersetzen, speichern und ASaid melden ('' = still).</summary>
    class procedure SetRules(const ARules: TAtlasExceptionRuleList; const ASaid: string); static;
  public
    /// <summary>AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Start(const AMessage: TProc<string>); static;
    /// <summary>Meldet ab und gibt alles frei.</summary>
    class procedure Release; static;
    /// <summary>Ist der Verlauf gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Wendet die Einstellungen an; ausgeschaltet wird das Fenster verborgen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Fenster „Exception-Verlauf“ zeigen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Für #578/#783: nach jedem aufgenommenen Halt wegen einer Exception (auch still fortgesetzt).
    /// Liefert die Kennung für RemoveExceptionHandler; 0, wenn AHandler fehlt.</summary>
    class function AddExceptionHandler(const AHandler: TAtlasDebugExceptionEvent): Integer; static;
    /// <summary>Meldet den Empfänger AHandle ab.</summary>
    class procedure RemoveExceptionHandler(AHandle: Integer); static;
    /// <summary>Verlauf der Exceptions.</summary>
    class function History: IAtlasDebugExceptionHistory; static;
    /// <summary>Übernimmt und speichert die Ignorier-Liste AList.</summary>
    class function SaveIgnoreList(const AList: TAtlasDebugIgnoreList): Boolean; static;
    /// <summary>Den erkannten Dialog des aktuellen Halts mit „Anhalten“ schließen (#783: Leiste statt Dialog).
    /// </summary>
    class function BreakDialog: Boolean; static;
    /// <summary>Entscheidet, ob der Exception-Dialog der IDE unsichtbar bleiben darf (nil = immer sichtbar).
    /// </summary>
    class procedure SetDialogMayHide(const AMayHide: TAtlasDebugDialogMayHide); static;
    /// <summary>Klasse künftig still fortsetzen (Ignorier-Liste speichern, Meldung).</summary>
    class procedure IgnoreClass(const AClass: string); static;
    /// <summary>Klasse an Datei und Zeile im Projekt künftig still fortsetzen (#783). False, wenn sie schon
    /// gemerkt war oder etwas fehlt.</summary>
    class function IgnoreLocation(const AProject, AClass, AFileName: string; ALine: Integer): Boolean; static;
    /// <summary>Gemerkte Orte wirken (debug.exceptionBanner und debug.exceptionBanner.ignoreAtLocation).
    /// </summary>
    class function LocationsActive: Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  System.IOUtils,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.Text.AppData;

function Folder: string;
begin
  Result := TPath.Combine(TAppData.Local, 'Atlas');
end;


/// <summary>Klasse und Meldung aus dem Zustandstext von Thread bzw. Prozess; ALogged: Quelle schon protokolliert.
/// </summary>
procedure StatusTexts(var ALogged: Boolean; out AClass, AMessage: string);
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
    if (mThread <> nil) and TAtlasDebugExceptionsSlot.Get.ParseStatus(mThread.GetStatusString, AClass, AMessage) then
    begin
      mSource := 'Thread';
    end
    else if (mProcess <> nil) and TAtlasDebugExceptionsSlot.Get.ParseStatus(mProcess.GetStatusString, AClass,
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

procedure TAtlasIdeDebugExceptions.TListener.DebugStarted;
begin
  if not TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    Exit;
  end;
  FHistory.StartSession;
  TAtlasIdeExceptionRules.SessionStarted;
  FDialog.NewSession;
  FStatusLogged := False;
  TAtlasDebugExceptionsSlot.Get.ResetCapture(FCapture.State);
  TAtlasIdeDebugSources.Clear;
  RefreshWindow;
  ArmDialog;
end;

procedure TAtlasIdeDebugExceptions.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  // Schon über den Dialog aufgenommen (EarlyFound): nicht doppelt.
  if FCapture.State.EarlyStop = TAtlasIdeDebugSession.StopCount then
  begin
    Exit;
  end;
  // Ein Halt ohne Dialog (Haltepunkt, Schritt): solange er steht, nicht weiter nach dem Dialog suchen.
  if FDialog.Armed then
  begin
    FDialog.Cancel;
  end;
  if (AStop = TAtlasDebugStop.Paused) or not TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    Exit;
  end;
  Captured(AStop = TAtlasDebugStop.Fault);
end;

procedure TAtlasIdeDebugExceptions.TListener.DebugResumed;
begin
  // Weiter ohne Dialog (etwa F9 im Dialog): mit dem Bekannten aufnehmen.
  if FCapture.State.HasPending then
  begin
    TAtlasDebugExceptionsSlot.Get.ForceCapture(FCapture.State);
    FDialog.Cancel;
    FRetry.Enabled := False;
    Finish;
  end;
  ArmDialog;
end;

procedure TAtlasIdeDebugExceptions.TListener.DebugEnded;
begin
  DebugResumed;
  FDialog.Cancel;
end;

{ TAtlasIdeDebugExceptions }

class procedure TAtlasIdeDebugExceptions.Captured(AFault: Boolean);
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
    TAtlasDebugExceptionsSlot.Get.ForceCapture(FCapture.State);
    Finish;
  end;
  StatusTexts(FStatusLogged, mExceptionClass, mMessage);
  mExceptionClass := TAtlasDebugExceptionsSlot.Get.ClassOrFallback(mExceptionClass, AFault,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsFault),
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsUnknownClass));
  FCapture.Pending := Default(TAtlasDebugExceptionStop);
  FCapture.Pending.Stop := TAtlasIdeDebugSession.StopCount;
  FCapture.Pending.Exception := TAtlasDebugException.Create(Now, mExceptionClass, mMessage, mThread.GetOSThreadID,
    TAtlasIdeDebugSession.ThreadName(mThread));
  TAtlasDebugExceptionsSlot.Get.OpenCapture(FCapture.State);
  ReadStack;
  FDialog.Watch(DialogFound, DialogTimeout);
end;

class procedure TAtlasIdeDebugExceptions.EarlyFound(const AScan: TAtlasDebugDialogScan);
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
    TAtlasDebugExceptionsSlot.Get.ForceCapture(FCapture.State);
    Finish;
  end;
  // Die Session zählt diesen Halt erst, wenn die IDE ihren Dialog geschlossen hat: Nummer vorwegnehmen.
  FCapture.State.EarlyStop := TAtlasIdeDebugSession.StopCount + 1;
  FCapture.Pending := Default(TAtlasDebugExceptionStop);
  FCapture.Pending.Stop := FCapture.State.EarlyStop;
  FCapture.Pending.Exception := TAtlasDebugException.Create(Now, AScan.ExceptionClass, AScan.Message,
    mThread.GetOSThreadID, TAtlasIdeDebugSession.ThreadName(mThread));
  TAtlasDebugExceptionsSlot.Get.OpenCapture(FCapture.State);
  ReadStack;
  // Der Dialog ist schon erkannt (FDialog kennt seine Knöpfe): kein neues Watch, das ihn vergäße.
  DialogFound(AScan);
end;

class procedure TAtlasIdeDebugExceptions.ArmDialog;
begin
  if (FDialog <> nil) and TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    FDialog.Arm(EarlyFound);
  end;
end;

class procedure TAtlasIdeDebugExceptions.ReadStack;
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
        if TAtlasDebugExceptionsSlot.Get.RetryCaptureStack(FCapture.State, cStackRetries) then
        begin
          FRetry.Enabled := True;
          Exit;
        end;
      end;
    TAtlasDebugStackRead.Ready:
      begin
        // Pfade auflösen, eigenen Code markieren (#578); mit debug.justMyCode ist der Ort der erste eigene Rahmen.
        TAtlasIdeDebugSources.MarkFrames(mFrames);
        FCapture.Pending.Frames := mFrames;
        TAtlasDebugExceptionsSlot.Get.ApplyFrames(FCapture.Pending.Exception, mFrames,
          TAtlasDebuggerSettings.Current.DebugJustMyCode);
      end;
  end;
  FCapture.State.StackDone := True;
  Finish;
end;

class procedure TAtlasIdeDebugExceptions.RetryTick;
begin
  FRetry.Enabled := False;
  if FCapture.State.HasPending and not FCapture.State.StackDone then
  begin
    ReadStack;
  end;
end;

class procedure TAtlasIdeDebugExceptions.DialogFound(const AScan: TAtlasDebugDialogScan);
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

class procedure TAtlasIdeDebugExceptions.DialogTimeout;
begin
  if not FCapture.State.HasPending then
  begin
    Exit;
  end;
  FCapture.State.DialogDone := True;
  Finish;
end;

/// <summary>Regeln und Ignorier-Liste anwenden: still fortsetzen oder halten.</summary>
function AutoOf(const AIgnore: TAtlasDebugIgnoreList; const AStop: TAtlasDebugExceptionStop): TAtlasDebugAutoContinue;
var
  mAction: TAtlasExceptionAction;
  mRules: IAtlasDebugExceptionRulesLogic;
begin
  // Klasse bzw. Ort auf der Ignorier-Liste: Dialog mit „Fortsetzen“ schließen und nur zählen.
  mRules := TAtlasDebugExceptionRulesSlot.Get;
  Result := TAtlasDebugExceptionBarSlot.Get.AutoContinue(mRules.IgnoresClass(AIgnore, AStop.Exception.ExceptionClass),
    mRules.IgnoresLocation(AIgnore, TAtlasIdeDebugSession.LaunchProject, AStop.Exception.ExceptionClass,
    AStop.Exception.FileName, AStop.Exception.Line), TAtlasIdeDebugExceptions.LocationsActive);
  // Regeln gehen vor (persönliche, dann die des Projekts); ihr Ort ist der erste eigene Rahmen.
  if TAtlasIdeExceptionRules.Decide(AIgnore.Rules, TAtlasExceptionFacts.Create(AStop.Exception.ExceptionClass,
    AStop.Exception.Message, TAtlasDebugExceptionRulesSlot.Get.OwnRoutine(AStop.Frames)), mAction) then
  begin
    Result := TAtlasDebugExceptionBarSlot.Get.WithRule(Result, True, mAction);
  end;
end;

class procedure TAtlasIdeDebugExceptions.Finish;
var
  mDone: TAtlasDebugExceptionStop;
  mEntry: TAtlasDebugExceptionHandler;
  mHandlers: TArray<TAtlasDebugExceptionHandler>;
  mAuto: TAtlasDebugAutoContinue;
begin
  if not TAtlasDebugExceptionsSlot.Get.TakeCapture(FCapture.State) then
  begin
    Exit;
  end;
  mDone := FCapture.Pending;
  mAuto := AutoOf(FIgnore, mDone);
  // Ohne erkannten Dialog (keiner erschienen oder nicht lesbar) steht der Prozess nur: direkt fortsetzen.
  case TAtlasDebugExceptionsSlot.Get.ResumeOf(mAuto, mDone.Dialog.HasException) of
    TAtlasDebugCaptureResume.ByDialog:
      mDone.Continued := mDone.Dialog.CanContinue and FDialog.ContinueFound;
    TAtlasDebugCaptureResume.ByProcess:
      mDone.Continued := (TAtlasIdeDebugSession.StopCount = mDone.Stop) and TAtlasIdeDebugSession.Resume;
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
class procedure TAtlasIdeDebugExceptions.CallHandler(const AHandler: TAtlasDebugExceptionEvent;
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

/// <summary>Ablage der persönlichen Regeln für TAtlasIdeExceptionRules (#838).</summary>
function RuleStore: TAtlasExceptionRuleStore;
begin
  Result.Read :=
    function: TAtlasExceptionRuleList
    begin
      Result := TAtlasIdeDebugExceptions.Rules;
    end;
  Result.Save :=
    procedure(const ARules: TAtlasExceptionRuleList; const ASaid: string)
    begin
      TAtlasIdeDebugExceptions.SetRules(ARules, ASaid);
    end;
end;

/// <summary>Regeln nach Meldungstext (#2549) und Fenster „Exception-Regeln“ (#838) im Kontextmenü des Verlaufs.
/// </summary>
procedure WireRuleHooks(AFrame: TAtlasDebugExceptionsFrame);
begin
  AFrame.Hooks.MessageRule :=
    procedure(AException: TAtlasDebugException; AIgnore: Boolean)
    begin
      TAtlasIdeExceptionRules.AskMessageRule(AException, AIgnore);
    end;
  AFrame.Hooks.RemoveMessageRules :=
    procedure(AClass: string)
    begin
      TAtlasIdeExceptionRules.RemoveMessageRules(AClass);
    end;
  AFrame.Hooks.ShowRules :=
    procedure
    begin
      TAtlasIdeExceptionRules.ShowWindow;
    end;
  AFrame.Hooks.MessageRulesOn := TAtlasDebuggerSettings.Current.DebugExceptionMessageRules;
end;

class procedure TAtlasIdeDebugExceptions.WireFrame(AFrame: TAtlasDebugExceptionsFrame);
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
      Path := TAtlasIdeDebugSources.Resolve(AException.FileName);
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
      Clipboard.AsText := TAtlasDebugExceptionsSlot.Get.ExceptionCopyText(AException);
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
  WireRuleHooks(AFrame);
  AFrame.Stack.JustMyCode := TAtlasDebuggerSettings.Current.DebugJustMyCode;
  AFrame.SetHistory(FHistory, FIgnore);
end;

class procedure TAtlasIdeDebugExceptions.RefreshWindow;
var
  mFrame: TAtlasDebugExceptionsFrame;
begin
  mFrame := TAtlasIdeDebugExceptionsWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.Stack.JustMyCode := TAtlasDebuggerSettings.Current.DebugJustMyCode;
    mFrame.Hooks.MessageRulesOn := TAtlasDebuggerSettings.Current.DebugExceptionMessageRules;
    mFrame.SetHistory(FHistory, FIgnore);
  end;
end;

class procedure TAtlasIdeDebugExceptions.SetIgnored(const AClass: string; AIgnore: Boolean);
var
  mList: TAtlasDebugIgnoreList;
  mChanged: Boolean;
begin
  mList := FIgnore;
  if AIgnore then
  begin
    mChanged := TAtlasDebugExceptionRulesSlot.Get.AddIgnoredClass(mList, AClass);
  end
  else
  begin
    mChanged := TAtlasDebugExceptionRulesSlot.Get.RemoveIgnoredClass(mList, AClass);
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

class procedure TAtlasIdeDebugExceptions.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FHistory = nil then
  begin
    FHistory := TAtlasDebugExceptionsSlot.Get.NewHistory();
  end;
  FIgnore := TAtlasDebugExceptionRulesSlot.Get.LoadIgnoreList(Folder);
  TAtlasIdeExceptionRules.Bind(RuleStore);
  if FDialog = nil then
  begin
    FDialog := TAtlasIdeExceptionDialog.Create;
  end;
  FDialog.MayHide := FMayHide;
  if FRetry = nil then
  begin
    FRetry := TTimer.Create(nil);
    FRetry.Enabled := False;
    FRetry.Interval := 100;
    if FTicker = nil then
    begin
      FTicker := TTicker.Create;
    end;
    FRetry.OnTimer := FTicker.Tick;
  end;
  TAtlasIdeDebugExceptionsWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugExceptionsFrame)
    begin
      WireFrame(AFrame);
    end;
  TAtlasIdeDebugExceptionsWindow.Prepare;
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugExceptions.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  TAtlasIdeExceptionRules.Bind(Default(TAtlasExceptionRuleStore));
  FHandlers.Items := nil;
  TAtlasDebugExceptionsSlot.Get.ResetCapture(FCapture.State);
  TAtlasIdeDebugExceptionsWindow.Release;
  FreeAndNil(FRetry);
  FreeAndNil(FTicker);
  FreeAndNil(FDialog);
  FHistory := nil;
  TAtlasIdeDebugSources.Release;
  FMessage := nil;
end;

class function TAtlasIdeDebugExceptions.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeDebugExceptions.ApplySettings;
begin
  // debug.ownCodeFolders bzw. debug.justMyCode geändert (#578): Ordner neu, Anzeige des Stapels neu.
  TAtlasIdeDebugSources.Clear;
  if not TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    TAtlasIdeDebugExceptionsWindow.Hide;
    Exit;
  end;
  RefreshWindow;
end;

class procedure TAtlasIdeDebugExceptions.ThemeChanged;
begin
  TAtlasIdeDebugExceptionsWindow.ApplyTheme;
end;

class procedure TAtlasIdeDebugExceptions.ShowWindow;
var
  mFrame: TAtlasDebugExceptionsFrame;
begin
  if not TAtlasDebuggerSettings.Current.DebugExceptionHistory then
  begin
    Exit;
  end;
  mFrame := TAtlasIdeDebugExceptionsWindow.Show;
  if mFrame <> nil then
  begin
    WireFrame(mFrame);
    mFrame.SetHistory(FHistory, FIgnore);
  end;
end;

class function TAtlasIdeDebugExceptions.AddExceptionHandler(const AHandler: TAtlasDebugExceptionEvent): Integer;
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

procedure TAtlasIdeDebugExceptions.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugExceptions.RetryTick);
end;

class procedure TAtlasIdeDebugExceptions.RemoveExceptionHandler(AHandle: Integer);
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

class function TAtlasIdeDebugExceptions.History: IAtlasDebugExceptionHistory;
begin
  Result := FHistory;
end;

class function TAtlasIdeDebugExceptions.SaveIgnoreList(const AList: TAtlasDebugIgnoreList): Boolean;
begin
  FIgnore := AList;
  Result := TAtlasDebugExceptionRulesSlot.Get.SaveIgnoreList(Folder, FIgnore);
  RefreshWindow;
  if not Result and Assigned(FMessage) then
  begin
    FMessage(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugIgnoreListNotSaved,
      [TAtlasDebugIgnoreList.cFileName]));
  end;
end;

class function TAtlasIdeDebugExceptions.BreakDialog: Boolean;
begin
  Result := (FDialog <> nil) and FDialog.BreakFound;
end;

class procedure TAtlasIdeDebugExceptions.SetDialogMayHide(const AMayHide: TAtlasDebugDialogMayHide);
begin
  FMayHide := AMayHide;
  if FDialog <> nil then
  begin
    FDialog.MayHide := AMayHide;
  end;
end;

class procedure TAtlasIdeDebugExceptions.IgnoreClass(const AClass: string);
begin
  SetIgnored(AClass, True);
end;

class function TAtlasIdeDebugExceptions.IgnoreLocation(const AProject, AClass, AFileName: string;
  ALine: Integer): Boolean;
var
  mList: TAtlasDebugIgnoreList;
begin
  mList := FIgnore;
  Result := TAtlasDebugExceptionsSlot.Get.CanIgnoreLocation(AProject, AFileName, ALine) and
    TAtlasDebugExceptionRulesSlot.Get.AddIgnoredLocation(mList, AProject, AClass, AFileName, ALine);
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

class function TAtlasIdeDebugExceptions.Rules: TAtlasExceptionRuleList;
begin
  Result := FIgnore.Rules;
end;

class procedure TAtlasIdeDebugExceptions.SetRules(const ARules: TAtlasExceptionRuleList; const ASaid: string);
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

class function TAtlasIdeDebugExceptions.LocationsActive: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionBanner and
    TAtlasDebuggerSettings.Current.DebugExceptionBannerIgnoreAtLocation;
end;

end.
