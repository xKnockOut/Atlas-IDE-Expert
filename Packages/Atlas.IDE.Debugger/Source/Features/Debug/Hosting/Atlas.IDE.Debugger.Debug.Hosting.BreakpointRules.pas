/// <summary>Abhängige Haltepunkte und Trefferbedingungen in der IDE: Regeln speichern, bei jedem Halt anwenden und
/// Halte freigeben.</summary>
/// <remarks>
/// Abhängige Haltepunkte und Trefferbedingungen (#864) im Debugger der IDE:
/// - Befehl „Haltepunkt-Regeln …“ (Kontextmenü des Editors unter Atlas ›
///   Debuggen, Menü Atlas, Befehlspalette) für den Haltepunkt an der
///   Cursorzeile bzw. der angeklickten Randzeile.
/// - Start der Sitzung: Zählung und Scharfschaltung beginnen neu; abhängige
///   Haltepunkte schaltet Atlas aus. Fehlt der auslösende Haltepunkt, bleibt
///   der abhängige normal an (Zeile in den Meldungen).
/// - Halt: Steht der Prozess an einem Auslöser, schaltet Atlas die abhängigen
///   ein. Steht er an einem Haltepunkt mit Regel, entscheidet
///   IAtlasBreakpointRuleSession.Decide; „weiter“ setzt sofort fort (ormRun), „nur
///   einmal“ schaltet den Haltepunkt nach dem Halt wieder aus.
/// - Aufrufer (#2548): Nennt die Regel einen Aufrufer, liest Atlas beim Halt
///   den Aufrufstapel (TAtlasIdeDebugSession.ReadStack). Ist er nicht lesbar,
///   hält Atlas lieber an, als einen Halt zu verschlucken. Nach cAtlasCallerSkipWarn
///   übergangenen Halten in einer Sitzung steht einmal ein Hinweis auf die
///   Laufzeit in den Meldungen.
/// - Ende der Sitzung: abhängige Haltepunkte wieder an, wie der Benutzer sie
///   gesetzt hat.
/// - Regeln liegen in %LOCALAPPDATA%\Atlas\breakpoint-rules.json und ziehen
///   mit, wenn ein Haltepunkt umzieht (Moved, gemeldet von TAtlasIdeBreakpoints). Bestand, Zählung und
///   Scharfschaltung führt IAtlasBreakpointRuleSession.
/// Ein Teil der Feature-Tabelle. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointRules;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchors;

type
  TAtlasIdeBreakpointRules = class
  private
    FDebug: TAtlasDebugContext;
    FBreakpointAnchors: TAtlasIdeBreakpointAnchors;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeBreakpointRules;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeBreakpointRules);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugEnded; override;
    end;
  private const
    cAtlasFolder = 'Atlas';
    cMoveHandler = 'BreakpointRules';
  private
    FListener: IAtlasDebugListener;
    FMessage: TAtlasMessageSink;
    /// <summary>Regeln und ihr Zustand; nil, solange der Teil nicht gestartet ist.</summary>
    FRules: IAtlasBreakpointRuleSession;
    /// <summary>Schreibt die Regeln; meldet, warum es nicht ging.</summary>
    procedure Save;
    /// <summary>Schaltet den Haltepunkt der Regel ARule ein oder aus, wenn er besteht.</summary>
    class procedure SetEnabled(const ARule: TAtlasBreakpointRule; AEnabled: Boolean); static;
    /// <summary>Schaltet den Haltepunkt der Regel ARule nach ihrem Zustand; ohne Auslöser bleibt er, wie der Benutzer
    /// ihn eingestellt hat.</summary>
    procedure ApplyState(const ARule: TAtlasBreakpointRule);
    /// <summary>Ort „Datei:Zeile“ zum Haltepunkt in AFileName, Zeile ALine (0-basiert).</summary>
    class function PlaceText(const AFileName: string; ALine: Integer): string; static;
    /// <summary>Thread des Halts AThread mit Name, Kennung und Kennung des Hauptthreads aus AProcess.</summary>
    class function StopThread(const AProcess: IOTAProcess; const AThread: IOTAThread): TAtlasStopThread; static;
    /// <summary>Neue Sitzung: Zählungen zurücksetzen und abhängige Haltepunkte ausschalten.</summary>
    procedure SessionStarted;
    /// <summary>Halt: wendet die Regel des Haltepunkts an und läuft weiter, wenn sie nicht anhalten will.</summary>
    procedure Stopped;
    /// <summary>Schaltet die Haltepunkte scharf, die vom Haltepunkt in AFileName, Zeile ALine abhängen.</summary>
    procedure ArmTriggered(const AFileName: string; ALine: Integer);
    /// <summary>Entscheidung der Regel am Haltepunkt AFileName, Zeile ALine: anhalten oder weiterlaufen.</summary>
    function DecideHere(const AFileName: string; ALine: Integer; const AProcess: IOTAProcess;
      const AThread: IOTAThread): TAtlasRuleDecision;
    /// <summary>Routinen des Stapels von AThread (die des Halts zuerst); False, wenn er nicht lesbar ist.
    /// </summary>
    function ReadRoutines(const AThread: IOTAThread; out ARoutines: TArray<string>): Boolean;
    /// <summary>Haltepunkt umgezogen (#841, #4570): Regeln ziehen mit.</summary>
    procedure Moved(const AFileName: string; AFromLine, AToLine: Integer);
    /// <summary>Sitzung zu Ende: abhängige Haltepunkte wieder einschalten, Zustände vergessen.</summary>
    procedure SessionEnded;
    /// <summary>Vorschläge für den Aufrufer: Routinen des angehaltenen Stapels ohne die oberste.</summary>
    function CallerChoices: TArray<string>;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ABreakpointAnchors: TAtlasIdeBreakpointAnchors);
    /// <summary>Teil starten: Zuhörer der Debug-Sitzung, Regeln laden. AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Meldet den Empfänger ab und stellt die Haltepunkte wieder her.</summary>
    procedure Release;
    /// <summary>Sind die Regeln gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.breakpointRules an und Teil gestartet?</summary>
    function Enabled: Boolean;
    /// <summary>Befehl „Haltepunkt-Regeln …“.</summary>
    procedure Edit;
    /// <summary>Regel des Haltepunkts an AFileName/ALine (ab 0); False ohne (für das Haltepunktfenster #863).
    /// </summary>
    function RuleAt(const AFileName: string; ALine: Integer; out ARule: TAtlasBreakpointRule): Boolean;
    /// <summary>Hat eine Regel in AFileName einen Aufrufer (Rinne, #2548)?</summary>
    function HasCallers(const AFileName: string): Boolean;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRulesView,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.Text.AppData;

{ TAtlasIdeBreakpointRules.TListener }

constructor TAtlasIdeBreakpointRules.TListener.Create(AOwner: TAtlasIdeBreakpointRules);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeBreakpointRules.TListener.DebugStarted;
begin
  FOwner.SessionStarted;
end;

procedure TAtlasIdeBreakpointRules.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  if AStop = TAtlasDebugStop.Paused then
  begin
    FOwner.Stopped;
  end;
end;

procedure TAtlasIdeBreakpointRules.TListener.DebugEnded;
begin
  FOwner.SessionEnded;
end;

{ TAtlasIdeBreakpointRules }

constructor TAtlasIdeBreakpointRules.Create(ADebug: TAtlasDebugContext; ABreakpointAnchors: TAtlasIdeBreakpointAnchors);
begin
  inherited Create;
  FDebug := ADebug;
  FBreakpointAnchors := ABreakpointAnchors;
end;

procedure TAtlasIdeBreakpointRules.Save;
var
  mError: string;
begin
  if not FRules.Save(mError) then
  begin
    FMessage.Say(mError);
  end;
end;

class procedure TAtlasIdeBreakpointRules.SetEnabled(const ARule: TAtlasBreakpointRule; AEnabled: Boolean);
var
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoint := TAtlasIdeBreakpoints.Find(ARule.FileName, ARule.Line);
  if (mBreakpoint <> nil) and (mBreakpoint.Enabled <> AEnabled) then
  begin
    mBreakpoint.Enabled := AEnabled;
  end;
end;

procedure TAtlasIdeBreakpointRules.ApplyState(const ARule: TAtlasBreakpointRule);
var
  mEnabled: Boolean;
begin
  if FRules.Switches(ARule, mEnabled) then
  begin
    SetEnabled(ARule, mEnabled);
  end;
end;

class function TAtlasIdeBreakpointRules.PlaceText(const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasBreakpointRuleDialog.TriggerText(TAtlasRuleTrigger.Create(AFileName, ALine));
end;

class function TAtlasIdeBreakpointRules.StopThread(const AProcess: IOTAProcess;
  const AThread: IOTAThread): TAtlasStopThread;
var
  mMainId: Cardinal;
begin
  mMainId := 0;
  // Der erste Thread des Prozesses ist der Hauptthread.
  if AProcess.ThreadCount > 0 then
  begin
    mMainId := AProcess.Threads[0].GetOSThreadID;
  end;
  Result := TAtlasStopThread.Create(TAtlasIdeDebugSession.ThreadName(AThread), AThread.GetOSThreadID, mMainId);
end;

procedure TAtlasIdeBreakpointRules.SessionStarted;
var
  mRule: TAtlasBreakpointRule;
  mTriggerMissing: Boolean;
begin
  // Gerade noch Zeilen eingefügt: Regeln erst an die neuen Zeilen, dann anwenden.
  FBreakpointAnchors.FollowNow;
  FRules.BeginSession;
  if not Enabled then
  begin
    Exit;
  end;
  for mRule in FRules.Rules do
  begin
    mTriggerMissing := mRule.HasTrigger and
      (TAtlasIdeBreakpoints.Find(mRule.TriggerFile, mRule.TriggerLine) = nil);
    if mTriggerMissing then
    begin
      FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointRulesTriggerMissing,
        [PlaceText(mRule.FileName, mRule.Line), PlaceText(mRule.TriggerFile, mRule.TriggerLine)]));
    end;
    FRules.StartRule(mRule, mTriggerMissing);
    ApplyState(mRule);
  end;
end;

procedure TAtlasIdeBreakpointRules.Stopped;
var
  mProcess: IOTAProcess;
  mThread: IOTAThread;
  mFileName: string;
  mLine: Integer;
begin
  mProcess := TAtlasIdeDebugSession.Process;
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if not Enabled or FRules.IsEmpty or (mProcess = nil) or
    not TAtlasIdeBreakpoints.Position(mThread, mFileName, mLine) then
  begin
    Exit;
  end;
  // Erst die eigene Regel (ein Auslöser kann selbst Regeln haben), dann die abhängigen scharf schalten.
  if DecideHere(mFileName, mLine, mProcess, mThread) = TAtlasRuleDecision.Continue then
  begin
    ArmTriggered(mFileName, mLine);
    mProcess.Run(ormRun);
    Exit;
  end;
  ArmTriggered(mFileName, mLine);
end;

procedure TAtlasIdeBreakpointRules.ArmTriggered(const AFileName: string; ALine: Integer);
var
  mRule: TAtlasBreakpointRule;
begin
  for mRule in FRules.TriggeredBy(AFileName, ALine) do
  begin
    if FRules.Arm(mRule) then
    begin
      FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointRulesArmed,
        [PlaceText(mRule.FileName, mRule.Line), PlaceText(AFileName, ALine)]));
    end;
    SetEnabled(mRule, True);
  end;
end;

function TAtlasIdeBreakpointRules.ReadRoutines(const AThread: IOTAThread;
  out ARoutines: TArray<string>): Boolean;
var
  mFrames: TAtlasDebugFrames;
  mFrame: TAtlasDebugFrame;
begin
  ARoutines := nil;
  Result := TAtlasIdeDebugSession.ReadStack(AThread, cAtlasDebugMaxFrames, mFrames) =
    TAtlasDebugStackRead.Ready;
  for mFrame in mFrames do
  begin
    ARoutines := ARoutines + [FDebug.CallStackLogic.RoutineOf(mFrame.Header)];
  end;
end;

function TAtlasIdeBreakpointRules.DecideHere(const AFileName: string; ALine: Integer;
  const AProcess: IOTAProcess; const AThread: IOTAThread): TAtlasRuleDecision;
var
  mRule: TAtlasBreakpointRule;
  mStop: TAtlasStopThread;
  mSkipWarn: Boolean;
begin
  Result := TAtlasRuleDecision.Stop;
  if not FRules.RuleAt(AFileName, ALine, mRule) then
  begin
    Exit;
  end;
  mStop := StopThread(AProcess, AThread);
  // Stapel nicht lesbar: lieber halten als einen Halt verschlucken.
  if mRule.HasCaller and not ReadRoutines(AThread, mStop.Routines) then
  begin
    Exit;
  end;
  Result := FRules.Decide(mRule, mStop, mSkipWarn);
  if mSkipWarn then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointRulesCallerSlow,
      [PlaceText(mRule.FileName, mRule.Line), cAtlasCallerSkipWarn]));
  end;
  ApplyState(mRule);
end;

procedure TAtlasIdeBreakpointRules.SessionEnded;
var
  mRule: TAtlasBreakpointRule;
begin
  // Abhängige wieder an, wie gesetzt; die Zählung gilt nur je Sitzung.
  for mRule in FRules.Rules do
  begin
    if mRule.HasTrigger then
    begin
      SetEnabled(mRule, True);
    end;
  end;
  FRules.EndSession;
end;

procedure TAtlasIdeBreakpointRules.Start(const AMessage: TProc<string>);
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  if FListener = nil then
  begin
    FRules := FDebug.BreakpointLogic.BreakpointRules.NewSession(TPath.Combine(TAppData.Local, cAtlasFolder));
    FRules.Load;
    FListener := TListener.Create(Self);
    FDebug.Breakpoints.SetMoveHandler(cMoveHandler, Moved);
    FDebug.Session.AddListener(FListener);
    FDebug.Session.Start;
  end;
end;

procedure TAtlasIdeBreakpointRules.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Breakpoints.SetMoveHandler(cMoveHandler, nil);
    FDebug.Session.RemoveListener(FListener);
    // Abhängige Haltepunkte nicht ausgeschaltet zurücklassen.
    SessionEnded;
  end;
  FListener := nil;
  FMessage.Clear;
  FRules := nil;
end;

function TAtlasIdeBreakpointRules.Started: Boolean;
begin
  Result := FListener <> nil;
end;

function TAtlasIdeBreakpointRules.Enabled: Boolean;
begin
  Result := Started and TAtlasSettings.Current.Enabled and TAtlasDebuggerSettings.Current.DebugBreakpointRules;
end;

/// <summary>Andere Quelltext-Haltepunkte als mögliche Auslöser.</summary>
function Triggers(const AFileName: string; ALine: Integer): TAtlasRuleTriggers;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint <> nil) and (mBreakpoint.LineNumber > 0) and
      not (TPathKeys.Same(mBreakpoint.FileName, AFileName) and (mBreakpoint.LineNumber - 1 = ALine)) then
    begin
      Result := Result + [TAtlasRuleTrigger.Create(mBreakpoint.FileName, mBreakpoint.LineNumber - 1)];
    end;
  end;
end;

/// <summary>Datei und Zeile des Befehls: angeklickte Randzeile, sonst Cursorzeile.</summary>
function TargetLine(ADebug: TAtlasDebugContext; out AFileName: string; out ALine: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  ALine := -1;
  mView := TAtlasEditorBuffer.ActiveView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if not Result then
  begin
    Exit;
  end;
  AFileName := mView.Buffer.FileName;
  if not ADebug.Host.TakeGutterLine(AFileName, ALine) then
  begin
    ALine := mView.CursorPos.Line - 1;
  end;
end;

{ TAtlasIdeBreakpointRules }

function TAtlasIdeBreakpointRules.CallerChoices: TArray<string>;
var
  mRoutines: TArray<string>;
begin
  Result := nil;
  if TAtlasIdeDebugSession.StoppedThread = nil then
  begin
    Exit;
  end;
  if ReadRoutines(TAtlasIdeDebugSession.StoppedThread, mRoutines) and
    (Length(mRoutines) > 1) then
  begin
    Result := Copy(mRoutines, 1, MaxInt);
  end;
end;

procedure TAtlasIdeBreakpointRules.Edit;
var
  mFileName: string;
  mLine: Integer;
  mRule, mChosen: TAtlasBreakpointRule;
begin
  if not Started then
  begin
    Exit;
  end;
  if not TargetLine(FDebug, mFileName, mLine) then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointRulesNoEditor));
    Exit;
  end;
  if TAtlasIdeBreakpoints.Find(mFileName, mLine) = nil then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointRulesNoBreakpoint, [mLine + 1]));
    Exit;
  end;
  if not FRules.RuleAt(mFileName, mLine, mRule) then
  begin
    mRule.FileName := mFileName;
    mRule.Line := mLine;
  end;
  if not TAtlasBreakpointRuleDialog.Execute(FDebug, mRule, Triggers(mFileName, mLine), CallerChoices, mChosen) then
  begin
    Exit;
  end;
  FRules.Put(mChosen);
  Save;
  if FRules.Releases(mRule, mChosen) then
  begin
    SetEnabled(mChosen, True);
  end;
  TAtlasIdeEditorRefresh.RepaintTop;
  if mChosen.IsEmpty then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointRulesRemoved, [PlaceText(mFileName,
      mLine)]));
  end
  else
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointRulesSaved, [PlaceText(mFileName,
      mLine)]));
  end;
end;

procedure TAtlasIdeBreakpointRules.Moved(const AFileName: string; AFromLine, AToLine: Integer);
begin
  if Started and not FRules.IsEmpty then
  begin
    FRules.Move(AFileName, AFromLine, AToLine);
    Save;
  end;
end;

function TAtlasIdeBreakpointRules.RuleAt(const AFileName: string; ALine: Integer;
  out ARule: TAtlasBreakpointRule): Boolean;
begin
  ARule := Default(TAtlasBreakpointRule);
  Result := (FRules <> nil) and FRules.RuleAt(AFileName, ALine, ARule);
end;

function TAtlasIdeBreakpointRules.HasCallers(const AFileName: string): Boolean;
begin
  Result := (FRules <> nil) and FRules.HasCallers(AFileName);
end;

end.
