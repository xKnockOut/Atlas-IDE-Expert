/// <summary>Bedingung am Halt zerlegen (#3927) in der IDE: Steht der Debugger an if, while, until, case oder Assert,
/// zeigt Atlas unter der Bedingung ihre Teile mit den Ergebnissen.</summary>
/// <remarks>
/// Bedingung am Halt zerlegen (#3927) in der IDE:
///   - Auslöser: Halt der Debug-Sitzung. Atlas liest den obersten Rahmen
///     (LLDB liefert ihn verzögert) und fragt den Server im Hintergrund mit
///     atlas.server.conditionBreakdown. Startet keinen Server.
///   - Datei seit dem Start der Sitzung geändert (IAtlasBuiltSources) oder
///     Halt ohne Quelltext: kein Fenster.
///   - Werte: IOTAThread.Evaluate über TAtlasIdeDebugValueRequest im
///     Hauptthread in Zeitscheiben. Von selbst nur, was der Server sicher
///     nennt, und immer ohne Nebenwirkungen; mit Nebenwirkungen allein der Teil,
///     dessen „auswerten“ der Benutzer angeklickt hat. Welcher Teil als Nächstes
///     dran ist, entscheidet TAtlasConditionBreakdown.
///   - Fenster: erst, wenn alle Werte da sind, spätestens nach cShowAfterMs;
///     sonst flackern Zeilen, die ein kurzer Vergleich wieder zusammenlegt.
///     Wo es steht und wann es verschwindet, regelt TAtlasConditionPopup.
///   - Fortsetzen, neuer Halt, Ende der Sitzung, Änderung der Zeilen,
///     Abschalten der Funktion und das Kreuz verwerfen alles und brechen die
///     Auswertung ab (Drop); Antworten und Klicks tragen die Nummer der Anfrage
///     und gelten nur für ihren Halt.
///   - Ein freigegebener Aufruf lässt den Prozess laufen: Bis er zurück ist oder
///     cCallTimeoutMs vorbei sind, bleibt das Fenster stehen, und Kreuz und
///     Einklappen gelten auch dann; nach dem Kreuz läuft der Aufruf ungesehen
///     aus. Dauert er länger oder hält er selbst an (Exception, Haltepunkt),
///     ist das ein neuer Halt.
///   - Wählt der Benutzer einen anderen Thread, bleibt der fertige Baum des
///     bisherigen stehen. Fehlen noch Werte oder klickt er auf „auswerten“ oder
///     „weitere Teile zeigen“, beginnt Atlas für den neuen von vorn, sonst
///     mischten sich die Werte zweier Threads.
/// Solange der Baum besteht, trifft Covers für seine Zeilen zu; dort zeigt die Vorhersage keinen Hinweis. Ohne
/// debug.conditionBreakdown ist nichts angemeldet. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdown;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.ValueRequest,
  Atlas.IDE.Debugger.Debug.Hosting.WhyHere,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPopup,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownView,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.Unavailable,
  System.SysUtils;

type
  TAtlasIdeDebugConditionBreakdown = class;

  /// <summary>Laufender Teil zu TAtlasIdeDebugConditionBreakdown; es legt ihn beim Start an und gibt ihn
  /// frei.</summary>
  TAtlasIdeDebugConditionBreakdownView = class(TAtlasIdeDebugStopView)
  private
    FOwner: TAtlasIdeDebugConditionBreakdown;
  private type
    /// <summary>Ort des Halts und sein Quelltext.</summary>
    TPlace = record
      /// <summary>Datei des obersten Rahmens.</summary>
      FileName: string;
      /// <summary>Zeile des Halts (ab 0).</summary>
      Line: Integer;
      /// <summary>Thread, für den der Baum gilt (Kennung des Betriebssystems).</summary>
      ThreadId: LongWord;
      /// <summary>Text der Datei beim Halt.</summary>
      Text: string;
      /// <summary>Seine Zeilen.</summary>
      Lines: TArray<string>;
    end;
  private
    FSession: TAtlasWhyHereSessionFunc;
    FRun: TAtlasWhyHereRunner;
    FBreakdown: IAtlasConditionBreakdown;
    FBuilt: IAtlasBuiltSources;
    /// <summary>Auswertungen ohne Nebenwirkungen.</summary>
    FValues: TAtlasIdeDebugValueRequest;
    /// <summary>Freigegebene Aufrufe; sie dürfen länger dauern.</summary>
    FCalls: TAtlasIdeDebugValueRequest;
    FPopup: TAtlasConditionPopup;
    FPlace: TPlace;
    /// <summary>Beginn der Auswertung (TAtlasTicks).</summary>
    FSince: UInt64;
    /// <summary>Hat sich der Baum geändert, seit das Fenster ihn zuletzt bekam?</summary>
    FChanged: Boolean;
    /// <summary>Läuft gerade eine Auswertung?</summary>
    FEvaluating: Boolean;
    /// <summary>Legt den Teil an; ASession liefert die Sitzung, ARun schickt Befehle an den Server.</summary>
    constructor Create(AOwner: TAtlasIdeDebugConditionBreakdown; const ASession: TAtlasWhyHereSessionFunc;
      const ARun: TAtlasWhyHereRunner);
    /// <summary>Verwirft Fenster, Anfragen und Auswertungen, auch einen laufenden Aufruf.</summary>
    procedure Drop;
    /// <summary>Verwirft Fenster, Anfragen und Auswertungen, lässt einen laufenden Aufruf aber zu Ende kommen.
    /// </summary>
    procedure Discard;
    /// <summary>Schließt den Baum auf Wunsch des Benutzers bis zum nächsten Halt.</summary>
    procedure CloseTree;
    /// <summary>Gilt der Baum noch, für diesen Halt und für jeden offenen Wert auch für diesen Thread? Sonst verwirft
    /// Atlas ihn bzw. beginnt für den anderen Thread von vorn.</summary>
    function TreeHolds: Boolean;
    /// <summary>Antwort AAnswer auf die Anfrage ARequest.</summary>
    procedure Accept(ARequest: Integer; const AAnswer: string);
    /// <summary>Wertet den Teil ARef aus; False, wenn die Zeitscheibe damit endet.</summary>
    function EvaluateOne(const ARef: TAtlasConditionRef): Boolean;
    /// <summary>Übernimmt den Wert AText zu ARef.</summary>
    procedure ValueArrived(const ARef: TAtlasConditionRef; const AText: string; AOk: Boolean);
    /// <summary>Lädt den Stand in das Fenster; von jetzt an darf es zu sehen sein.</summary>
    procedure Present;
    /// <summary>Klick im Fenster: nach dem Mausereignis ausführen.</summary>
    procedure WindowAction(AAction: TAtlasConditionAction; const ARow: TAtlasConditionRow);
    /// <summary>Führt AAction für ARow aus, wenn sie dem Baum der Anfrage ARequest galt.</summary>
    procedure RunAction(ARequest: Integer; AAction: TAtlasConditionAction; const ARow: TAtlasConditionRow);
    /// <summary>Führt AAction für ARow aus, die einen angehaltenen Prozess braucht (Open, Evaluate, ShowAll).</summary>
    procedure RunAtStop(AAction: TAtlasConditionAction; const ARow: TAtlasConditionRow);
  protected
    /// <inheritdoc/>
    procedure SessionStarted; override;
    /// <inheritdoc/>
    procedure SessionStopped; override;
    /// <inheritdoc/>
    procedure SessionResumed; override;
    /// <inheritdoc/>
    procedure SessionEnded; override;
    /// <inheritdoc/>
    function ReadLocation: Boolean; override;
    /// <inheritdoc/>
    procedure Ask; override;
    /// <inheritdoc/>
    procedure EvaluateSlice; override;
  public
    /// <inheritdoc/>
    destructor Destroy; override;
  end;

  /// <summary>Zerlegt die Bedingung am Halt und zeigt sie unter ihr.</summary>
  TAtlasIdeDebugConditionBreakdown = class
  private
    FDebug: TAtlasDebugContext;
    FEvaluate: TAtlasIdeDebugEvaluate;
    FUnavailable: TAtlasIdeDebugUnavailable;
    FInstance: TAtlasIdeDebugConditionBreakdownView;
    /// <summary>Eingeklappt? Gilt, bis die IDE endet.</summary>
    FCollapsed: Boolean;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AEvaluate: TAtlasIdeDebugEvaluate;
      AUnavailable: TAtlasIdeDebugUnavailable);
    /// <summary>Teil starten; ASession liefert die Sitzung, ARun schickt Befehle an den Server.</summary>
    procedure Start(const ASession: TAtlasWhyHereSessionFunc; const ARun: TAtlasWhyHereRunner);
    /// <summary>Beendet den Teil.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.conditionBreakdown an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Gehört die Zeile ALine (ab 0) von AFileName zu der zerlegten Bedingung?</summary>
    function Covers(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Im selben Halt neu auswerten, weil der Benutzer einen Wert geändert hat; geschlossen bleibt
    /// geschlossen.</summary>
    procedure Reevaluate;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownTexts,
  Atlas.IDE.Debugger.Debug.Hosting.LineEnd,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  cSliceMs = 30;
  cTickMs = 10;
  /// <summary>So lange wartet das Fenster höchstens auf die Werte.</summary>
  cShowAfterMs = 300;
  cDeferredTimeoutMs = 500;
  /// <summary>Wie im Fenster „Atlas: Auswerten“.</summary>
  cCallTimeoutMs = 2000;
  cRequestTimeoutMs = 3000;
  cLocationRetries = 20;
  /// <summary>Wartezeit zwischen zwei Versuchen, den Ausführungspunkt zu lesen: so viele Takte.</summary>
  cLocationTicks = 5;

{ TAtlasIdeDebugConditionBreakdownView }

constructor TAtlasIdeDebugConditionBreakdownView.Create(AOwner: TAtlasIdeDebugConditionBreakdown;
  const ASession: TAtlasWhyHereSessionFunc;
  const ARun: TAtlasWhyHereRunner);
begin
  FOwner := AOwner;
  inherited Create(AOwner.FDebug);
  FSession := ASession;
  FRun := ARun;
  FBreakdown := FOwner.FDebug.StopLogic.Condition.NewBreakdown();
  FBuilt := FOwner.FDebug.StopLogic.Condition.NewBuiltSources;
  // Mitten in einer Sitzung eingeschaltet: Was jetzt ungespeichert ist, gilt als geändert.
  FBuilt.Start(Now);
  FValues := TAtlasIdeDebugValueRequest.Create(FOwner.FDebug, cDeferredTimeoutMs);
  FCalls := TAtlasIdeDebugValueRequest.Create(FOwner.FDebug, cCallTimeoutMs);
  FPopup := TAtlasConditionPopup.Create(WindowAction);
  FPopup.OnOutdated := Drop;
  CreateTimer(cTickMs);
end;

destructor TAtlasIdeDebugConditionBreakdownView.Destroy;
begin
  if FPopup <> nil then
  begin
    FPopup.OnOutdated := nil;
  end;
  FreeAndNil(FPopup);
  FreeAndNil(FCalls);
  FreeAndNil(FValues);
  FBuilt := nil;
  FBreakdown := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugConditionBreakdownView.Drop;
begin
  FCalls.Cancel;
  Discard;
end;

procedure TAtlasIdeDebugConditionBreakdownView.Discard;
var
  mHad: Boolean;
begin
  mHad := FBreakdown.Active;
  FTimer.Enabled := False;
  FValues.Cancel;
  // Antworten noch laufender Anfragen, Werte und eingereihte Klicks verwerfen.
  FOwner.FDebug.StopLogic.StopProgress.StopDiscard(FProgress);
  FPopup.Close;
  FBreakdown.Clear;
  FChanged := False;
  FPlace.Text := '';
  FPlace.Lines := nil;
  if mHad then
  begin
    // Die Vorhersage zeigt ihren Hinweis wieder.
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

procedure TAtlasIdeDebugConditionBreakdownView.CloseTree;
begin
  Discard;
  if FCalls.Busy then
  begin
    // Bräche Atlas den Aufruf ab, zählte sein Ende als neuer Halt, und das Fenster käme zurück. Der Takt wacht über
    // die Frist.
    BeginEvaluate(cTickMs);
  end;
end;

procedure TAtlasIdeDebugConditionBreakdownView.SessionStarted;
var
  mBuffer: IOTAEditBuffer;
begin
  Drop;
  FBuilt.Start(Now);
  for mBuffer in TAtlasIdeFiles.ModifiedBuffers do
  begin
    FBuilt.Add(mBuffer.FileName, TAtlasEditorBuffer.Text(mBuffer));
  end;
end;

procedure TAtlasIdeDebugConditionBreakdownView.SessionStopped;
begin
  Drop;
  BeginStop(TAtlasIdeDebugConditionBreakdown.Enabled);
end;

procedure TAtlasIdeDebugConditionBreakdownView.SessionResumed;
begin
  Drop;
end;

procedure TAtlasIdeDebugConditionBreakdownView.SessionEnded;
begin
  Drop;
end;

function TAtlasIdeDebugConditionBreakdownView.ReadLocation: Boolean;
var
  mThread: IOTAThread;
  mFrames: TAtlasDebugFrames;
  mBuffer: IOTAEditBuffer;
  mRead: TAtlasDebugStackRead;
  mWithoutSource: Boolean;
begin
  mBuffer := nil;
  mThread := TAtlasIdeDebugSession.StoppedThread;
  mRead := TAtlasIdeDebugSession.ReadStack(mThread, 1, mFrames);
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
        FTimer.Interval := cTickMs * cLocationTicks;
        FTimer.Enabled := True;
        Exit(False);
      end;
    TAtlasStopLocation.GiveUp:
      Exit(False);
  end;
  FPlace.ThreadId := mThread.GetOSThreadID;
  FPlace.FileName := mBuffer.FileName;
  FPlace.Line := mFrames[0].Line - 1;
  FPlace.Text := TAtlasEditorBuffer.Text(mBuffer);
  FPlace.Lines := FPlace.Text.Split([#13#10, #10]);
  // Seit dem Start geändert: Die Zeile nennt vielleicht eine andere Bedingung als das laufende Programm.
  Result := FBuilt.Unchanged(FPlace.FileName, FPlace.Text, mBuffer.IsModified);
  if not Result then
  begin
    FProgress.Phase := TAtlasStopPhase.Idle;
  end;
end;

{ TAtlasIdeDebugConditionBreakdown }

constructor TAtlasIdeDebugConditionBreakdown.Create(ADebug: TAtlasDebugContext; AEvaluate: TAtlasIdeDebugEvaluate;
  AUnavailable: TAtlasIdeDebugUnavailable);
begin
  inherited Create;
  FDebug := ADebug;
  FEvaluate := AEvaluate;
  FUnavailable := AUnavailable;
end;

{ TAtlasIdeDebugConditionBreakdownView }

procedure TAtlasIdeDebugConditionBreakdownView.Ask;
var
  mOwner: TAtlasIdeDebugConditionBreakdown;
  mSession: TLspSession;
  mRequest: Integer;
begin
  FTimer.Enabled := False;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if (mSession = nil) or not Assigned(FRun) then
  begin
    FProgress.Phase := TAtlasStopPhase.Idle;
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(FPlace.FileName, FPlace.Text);
  mRequest := FOwner.FDebug.StopLogic.StopProgress.StopNextRequest(FProgress);
  // Der Besitzer überlebt die Ansicht: Die Antwort darf nur ihn anfassen.
  mOwner := FOwner;
  if not FRun(cAtlasConditionBreakdownCommand, FOwner.FDebug.StopLogic.Condition.Arguments(
    TLspSession.PathToUri(FPlace.FileName), FPlace.Line), cRequestTimeoutMs,
    procedure(AAnswer: string)
    begin
      if mOwner.FInstance <> nil then
      begin
        mOwner.FInstance.Accept(mRequest, AAnswer);
      end;
    end) then
  begin
    FProgress.Phase := TAtlasStopPhase.Idle;
  end;
end;

procedure TAtlasIdeDebugConditionBreakdownView.Accept(ARequest: Integer; const AAnswer: string);
var
  mCondition: TAtlasCondition;
begin
  // Nur die jüngste Antwort (Drop zählt die Anfragen weiter), und nur, solange derselbe Halt besteht.
  if not FOwner.FDebug.StopLogic.StopProgress.StopIsNewest(FProgress,
    ARequest) or not StillAtStop or not TAtlasIdeDebugConditionBreakdown.Enabled then
  begin
    Exit;
  end;
  FProgress.Phase := TAtlasStopPhase.Idle;
  if not FOwner.FDebug.StopLogic.Condition.ReadAnswer(AAnswer, mCondition) or (mCondition.Line < 0) or
    (mCondition.EndLine > High(FPlace.Lines)) then
  begin
    Exit;
  end;
  FBreakdown.Start(FPlace.FileName, mCondition, FOwner.FUnavailable.Patterns);
  if not FBreakdown.Active then
  begin
    Exit;
  end;
  FPopup.Follow(FPlace.FileName, mCondition, FPlace.Lines);
  FChanged := True;
  FSince := TAtlasTicks.Now;
  BeginEvaluate(cTickMs);
  EvaluateSlice;
  // Zeichnet die Zeilen neu: Das Fenster erfährt, wo sie stehen, und die Vorhersage nimmt ihren Hinweis zurück.
  TAtlasDebugLineEnd.Invalidate;
end;

procedure TAtlasIdeDebugConditionBreakdownView.ValueArrived(const ARef: TAtlasConditionRef; const AText: string;
  AOk: Boolean);
begin
  // Während des Aufrufs geschlossen: Den Wert will niemand mehr.
  if FBreakdown.Active then
  begin
    FBreakdown.Put(ARef, AText, AOk);
    FChanged := True;
  end;
end;

function TAtlasIdeDebugConditionBreakdownView.EvaluateOne(const ARef: TAtlasConditionRef): Boolean;
var
  mRef: TAtlasConditionRef;
  mValues: TAtlasIdeDebugValueRequest;
  mState: TAtlasDebugRequestState;
begin
  mRef := ARef;
  mValues := FValues;
  if mRef.SideEffects then
  begin
    mValues := FCalls;
  end;
  FEvaluating := True;
  try
    mState := mValues.Evaluate(mRef.Expression, FPlace.FileName, FPlace.Line + 1, mRef.SideEffects,
      procedure(const AText: string; AOk: Boolean)
      begin
        if FOwner.FInstance <> nil then
        begin
          FOwner.FInstance.ValueArrived(mRef, AText, AOk);
        end;
      end);
  finally
    FEvaluating := False;
  end;
  if mState = TAtlasDebugRequestState.NoProcess then
  begin
    // Kein angehaltener Prozess mehr.
    Drop;
  end;
  Result := mState = TAtlasDebugRequestState.Done;
end;

function TAtlasIdeDebugConditionBreakdownView.TreeHolds: Boolean;
var
  mCalling: Boolean;
  mRef: TAtlasConditionRef;
begin
  // Für einen Aufruf lässt der Debugger den Prozess laufen: Solange zählt nur, ob es noch derselbe Halt ist. Eine
  // Auswertung ohne Aufruf hält ihn nicht auf; läuft er trotzdem, hat der Benutzer fortgesetzt.
  mCalling := FCalls.Busy;
  Result := FOwner.FDebug.StopLogic.StopProgress.StopStillAt(FProgress, FOwner.FDebug.Session.StopCount,
    mCalling or (TAtlasIdeDebugSession.StoppedThread <> nil));
  if not Result then
  begin
    Drop;
  end
  else if not mCalling and not FValues.Busy and FBreakdown.NextPending(mRef) and
    (TAtlasIdeDebugSession.StoppedThread.GetOSThreadID <> FPlace.ThreadId) then
  begin
    // Der Benutzer hat den Thread gewechselt: Dessen Werte gehören nicht in diesen Baum.
    SessionStopped;
    Result := False;
  end;
end;

procedure TAtlasIdeDebugConditionBreakdownView.EvaluateSlice;
var
  mStartedAt: UInt64;
  mRef: TAtlasConditionRef;
  mGoOn, mPending: Boolean;
begin
  // Eine Auswertung darf Nachrichten abarbeiten lassen: Der Takt wertet dann nicht dazwischen aus.
  if FEvaluating or not TreeHolds then
  begin
    Exit;
  end;
  mGoOn := not FValues.Busy and not FCalls.Busy;
  mStartedAt := TAtlasTicks.Now;
  while mGoOn and (FProgress.Phase = TAtlasStopPhase.Evaluate) and (TAtlasTicks.Since(mStartedAt) < cSliceMs) and
    FBreakdown.NextPending(mRef) do
  begin
    mGoOn := EvaluateOne(mRef);
  end;
  if FProgress.Phase <> TAtlasStopPhase.Evaluate then
  begin
    Exit;
  end;
  mPending := FBreakdown.NextPending(mRef) or FCalls.Busy;
  if not mPending then
  begin
    FTimer.Enabled := False;
    FProgress.Phase := TAtlasStopPhase.Idle;
  end;
  if FPopup.Ready or not mPending or (TAtlasTicks.Since(FSince) >= cShowAfterMs) then
  begin
    Present;
  end;
end;

procedure TAtlasIdeDebugConditionBreakdownView.Present;
begin
  if FChanged then
  begin
    FChanged := False;
    FPopup.Show(FBreakdown.Tree(TAtlasConditionStrings.All), FOwner.FCollapsed, FOwner.FEvaluate.Started);
  end;
end;

procedure TAtlasIdeDebugConditionBreakdownView.WindowAction(AAction: TAtlasConditionAction;
  const ARow: TAtlasConditionRow);
var
  mOwner: TAtlasIdeDebugConditionBreakdown;
  mRow: TAtlasConditionRow;
  mRequest: Integer;
begin
  mRow := ARow;
  mRequest := FProgress.Request;
  mOwner := FOwner;
  mOwner.FDebug.Later(
    procedure
    begin
      if mOwner.FInstance <> nil then
      begin
        mOwner.FInstance.RunAction(mRequest, AAction, mRow);
      end;
    end);
end;

procedure TAtlasIdeDebugConditionBreakdownView.RunAction(ARequest: Integer; AAction: TAtlasConditionAction;
  const ARow: TAtlasConditionRow);
begin
  // Der Klick galt diesem Baum: Nach einem Schritt meint dieselbe Zeile einen anderen Ausdruck.
  if not FOwner.FDebug.StopLogic.StopProgress.StopIsNewest(FProgress, ARequest) then
  begin
    Exit;
  end;
  case AAction of
    TAtlasConditionAction.None: ;
    TAtlasConditionAction.Fold:
      begin
        FOwner.FCollapsed := not FOwner.FCollapsed;
        FChanged := True;
        Present;
      end;
    TAtlasConditionAction.Close:
      CloseTree;
    TAtlasConditionAction.Open, TAtlasConditionAction.Evaluate, TAtlasConditionAction.ShowAll:
      if StillAtStop then
      begin
        RunAtStop(AAction, ARow);
      end;
  end;
end;

procedure TAtlasIdeDebugConditionBreakdownView.RunAtStop(AAction: TAtlasConditionAction;
  const ARow: TAtlasConditionRow);
begin
  if AAction = TAtlasConditionAction.Open then
  begin
    if FOwner.FEvaluate.Started then
    begin
      FOwner.FEvaluate.ShowWindow(ARow.Expression);
    end;
    Exit;
  end;
  if AAction = TAtlasConditionAction.Evaluate then
  begin
    FBreakdown.Allow(ARow.Part);
  end
  else
  begin
    FBreakdown.ShowAll;
  end;
  // Mehr Teile freigegeben: weiter auswerten.
  FChanged := True;
  BeginEvaluate(cTickMs);
  EvaluateSlice;
end;

{ TAtlasIdeDebugConditionBreakdown }

procedure TAtlasIdeDebugConditionBreakdown.Start(const ASession: TAtlasWhyHereSessionFunc;
  const ARun: TAtlasWhyHereRunner);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugConditionBreakdownView.Create(Self, ASession, ARun);
    FInstance.Listen;
  end;
  FDebug.Session.Start;
  if TAtlasIdeDebugSession.StoppedThread <> nil then
  begin
    FInstance.SessionStopped;
  end;
end;

procedure TAtlasIdeDebugConditionBreakdown.Release;
var
  mInstance: TAtlasIdeDebugConditionBreakdownView;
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

function TAtlasIdeDebugConditionBreakdown.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugConditionBreakdown.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugConditionBreakdown;
end;

function TAtlasIdeDebugConditionBreakdown.Covers(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := (FInstance <> nil) and FInstance.FBreakdown.Covers(AFileName, ALine);
end;

procedure TAtlasIdeDebugConditionBreakdown.Reevaluate;
begin
  if (FInstance <> nil) and FInstance.FBreakdown.Active then
  begin
    FInstance.SessionStopped;
  end;
end;

end.
