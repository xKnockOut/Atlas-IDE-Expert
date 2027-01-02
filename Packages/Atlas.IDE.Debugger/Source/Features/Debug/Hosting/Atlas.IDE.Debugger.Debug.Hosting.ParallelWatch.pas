/// <summary>Ausdrücke in allen Threads auswerten (#866) in der IDE: Fenster „Parallel auswerten“ mit einer Zeile je
/// Thread.</summary>
/// <remarks>
/// Ausdrücke in allen Threads auswerten (#866) in der IDE: Fenster „Parallel auswerten“ (TAtlasIdeDebugDockPanel).
///   - Ausdrücke je Projekt in %LOCALAPPDATA%\Atlas\debug-parallel-watch.json (höchstens cLimit, ältester links).
///   - Bei jedem Halt, solange das Fenster sichtbar ist: Stapel aller Threads lesen (TAtlasIdeDebugThreads, wie
///     „Parallele Aufrufstapel“ #837; unter LLDB bis zu cRetries Versuche), dann je Thread und Ausdruck auswerten, in
///     Zeitscheiben von cSliceMs, damit die IDE bedienbar bleibt. Ab TAtlasParallelWatch.cAutoLimit Threads erst
///     auf „Auswerten“.
///   - Ausgewertet wird mit IOTAThread.Evaluate des jeweiligen Threads; als Ort bekommt der Debugger Datei und Zeile
///     des obersten eigenen Rahmens (#578). Den aktuellen Thread wechselt Atlas dafür nicht; hat ihn die IDE
///     dennoch gewechselt, stellt Atlas ihn nach jeder Zeitscheibe wieder her. Alle Auswertungen laufen als eigene
///     Auswertung der Sitzung (Zustandswechsel sind kein Fortsetzen).
///   - Doppelklick bzw. Enter wechselt zum Thread und springt auf die Zeile seines Rahmens.
///   - Markierte Threads (#852, mit debug.threadsInSource) stehen oben und tragen ⚑.
/// Teil „DebugParallelWatch“ (debug.parallelWatch); aus = kein Fenster, kein Menüpunkt. Nur im Hauptthread
/// verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ParallelWatch;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.DockPanel,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelWatchFrame,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsInSource;

type
  /// <summary>Laufender Teil zu TAtlasIdeDebugParallelWatch; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugParallelWatchView = class(TAtlasIdeDebugStopView)
  private
    FThreadsInSource: TAtlasIdeDebugThreadsInSource;
  public const
    cTickMs = 10;
    cSliceMs = 30;
    /// <summary>So lange wartet Atlas auf einen verzögerten Wert (LLDB).</summary>
    cValueTimeoutMs = 500;
    cRetries = 10;
    cRetryMs = 150;
    cLimit = 20;
    cFileName = 'debug-parallel-watch.json';
  private type
    {$SCOPEDENUMS ON}
    TStep = (Idle, Read, Evaluate);
    {$SCOPEDENUMS OFF}
  private
    FPanel: TAtlasIdeDebugDockPanel;
    FStore: IAtlasExpressionStore;
    FStep: TStep;
    FStacks: TAtlasDebugThreadStacks;
    FRows: TAtlasParallelRows;
    /// <summary>Nächste Zelle: Zeile * Zahl der Ausdrücke + Spalte.</summary>
    FNext: Integer;
    FRetries: Integer;
    /// <summary>„Auswerten“ gedrückt: in diesem Halt auch ab cAutoLimit Threads.</summary>
    FAsked: Boolean;
    /// <summary>Legt Ablage und Fenster an.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AThreadsInSource: TAtlasIdeDebugThreadsInSource);
    /// <summary>Inhalt des Fensters, wenn es sichtbar ist; sonst nil.</summary>
    function Frame: TAtlasDebugParallelWatchFrame;
    /// <summary>Ausdrücke des aktuellen Projekts; die Ablage wird beim ersten Aufruf geladen.</summary>
    function Expressions: TArray<string>;
    /// <summary>Ersetzt die Ausdrücke des aktuellen Projekts durch AList und speichert.</summary>
    procedure SetExpressions(const AList: TArray<string>);
    /// <summary>Beginnt die Auswertung am aktuellen Halt neu; läuft das Programm, zeigt es den Hinweis.</summary>
    procedure Refresh;
    /// <summary>Liest die Stapel aller Threads.</summary>
    procedure ReadStacks;
    /// <summary>Bildet die Zeilen und beginnt mit den Werten, wenn automatisch ausgewertet wird.</summary>
    procedure StartValues;
    /// <summary>Wertet die nächsten Zellen aus und zeigt den Fortschritt.</summary>
    procedure EvaluateCells;
    /// <summary>Wertet die Zelle ACell (Zeile mal Ausdruck) im Thread der Zeile aus; False ohne Ausdrücke.</summary>
    function EvaluateCell(const AProcess: IOTAProcess; ACell: Integer): Boolean;
    /// <summary>Zeigt die Tabelle mit dem Hinweis ANote.</summary>
    procedure Show(const ANote: string);
    /// <summary>Programm läuft: Ergebnisse verwerfen und Hinweis zeigen.</summary>
    procedure ShowRunning;
    /// <summary>Wählt den Thread der Zeile ARow und zeigt seine Stelle.</summary>
    procedure Open(ARow: Integer);
    /// <summary>Hängt AExpression an; ein gleicher Ausdruck wandert ans Ende.</summary>
    procedure Add(const AExpression: string);
    /// <summary>Ersetzt den Ausdruck AIndex durch AExpression.</summary>
    procedure Rename(AIndex: Integer; const AExpression: string);
    /// <summary>Entfernt den Ausdruck AIndex.</summary>
    procedure Remove(AIndex: Integer);
    /// <summary>Verbindet die Ereignisse des Fensters AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugParallelWatchFrame);
  protected
    procedure SessionStopped; override;
    procedure SessionResumed; override;
    procedure SessionEnded; override;
    procedure Advance; override;
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugParallelWatch = class
  private
    FDebug: TAtlasDebugContext;
    FThreadsInSource: TAtlasIdeDebugThreadsInSource;
    FInstance: TAtlasIdeDebugParallelWatchView;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AThreadsInSource: TAtlasIdeDebugThreadsInSource);
    /// <summary>Teil starten.</summary>
    procedure Start;
    /// <summary>Beendet den Teil.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.parallelWatch an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Befehl Atlas.DebugParallelWatch: Fenster zeigen und füllen.</summary>
    procedure ShowWindow;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  System.Classes,
  Vcl.Forms,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelWatchTexts;

const
  /// <summary>Für das Protokoll beim Lesen und Schreiben der Datei.</summary>
  cWhat = 'parallel watch expressions';

/// <summary>Thread mit der Kennung AThreadId in AProcess; nil ohne.</summary>
function ThreadOf(const AProcess: IOTAProcess; AThreadId: Cardinal): IOTAThread;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AProcess.ThreadCount - 1 do
  begin
    if AProcess.Threads[mIndex].GetOSThreadID = AThreadId then
    begin
      Exit(AProcess.Threads[mIndex]);
    end;
  end;
  Result := nil;
end;

/// <summary>Markierte Threads (#852), sofern „Threads im Quelltext“ läuft.</summary>
function Flagged(AThreadsInSource: TAtlasIdeDebugThreadsInSource): TAtlasDebugThreadSet;
begin
  Result := Default(TAtlasDebugThreadSet);
  if AThreadsInSource.Started then
  begin
    Result := AThreadsInSource.Flagged;
  end;
end;

{ TAtlasIdeDebugParallelWatchView }

constructor TAtlasIdeDebugParallelWatchView.Create(ADebug: TAtlasDebugContext;
  AThreadsInSource: TAtlasIdeDebugThreadsInSource);
begin
  FThreadsInSource := AThreadsInSource;
  inherited Create(ADebug);
  FStore := FDebug.ValueLogic.Dialogs.NewStore(cFileName, cWhat, cLimit);
  FPanel := TAtlasIdeDebugDockPanel.Create('AtlasDebugParallelWatch', TAtlasDebugParallelWatchFrame,
    function: string
    begin
      Result := TAtlasParallelWatchStrings.Text(TAtlasParallelWatchTextId.ParallelWatchCaption);
    end);
  CreateTimer(cTickMs);
end;

destructor TAtlasIdeDebugParallelWatchView.Destroy;
begin
  FreeAndNil(FPanel);
  FStore := nil;
  FStacks := nil;
  FRows := nil;
  inherited Destroy;
end;

function TAtlasIdeDebugParallelWatchView.Frame: TAtlasDebugParallelWatchFrame;
begin
  Result := nil;
  if (FPanel <> nil) and FPanel.Visible and (FPanel.ExistingFrame is TAtlasDebugParallelWatchFrame) then
  begin
    Result := TAtlasDebugParallelWatchFrame(FPanel.ExistingFrame);
  end;
end;

function TAtlasIdeDebugParallelWatchView.Expressions: TArray<string>;
var
  mItems: TArray<string>;
  mIndex: Integer;
begin
  FStore.Load;
  // Gespeichert jüngster zuerst; angezeigt ältester links.
  mItems := FStore.Items(FDebug.CurrentProject.FileName);
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[High(mItems) - mIndex] := mItems[mIndex];
  end;
end;

procedure TAtlasIdeDebugParallelWatchView.SetExpressions(const AList: TArray<string>);
begin
  FStore.Replace(FDebug.CurrentProject.FileName, AList);
end;

procedure TAtlasIdeDebugParallelWatchView.SessionStopped;
begin
  FAsked := False;
  Refresh;
end;

procedure TAtlasIdeDebugParallelWatchView.SessionResumed;
begin
  ShowRunning;
end;

procedure TAtlasIdeDebugParallelWatchView.SessionEnded;
begin
  ShowRunning;
end;

procedure TAtlasIdeDebugParallelWatchView.ShowRunning;
begin
  FTimer.Enabled := False;
  FStep := TStep.Idle;
  FStacks := nil;
  FRows := nil;
  Show(TAtlasParallelWatchStrings.Text(TAtlasParallelWatchTextId.ParallelWatchRunning));
end;

procedure TAtlasIdeDebugParallelWatchView.Show(const ANote: string);
var
  mFrame: TAtlasDebugParallelWatchFrame;
begin
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.SetTable(Expressions, FRows, ANote, (FStep = TStep.Idle) and (FRows <> nil) and (Expressions <> nil));
  end;
end;

procedure TAtlasIdeDebugParallelWatchView.Refresh;
begin
  FTimer.Enabled := False;
  FStep := TStep.Idle;
  FStacks := nil;
  FRows := nil;
  if TAtlasIdeDebugSession.StoppedThread = nil then
  begin
    ShowRunning;
    Exit;
  end;
  if Frame = nil then
  begin
    Exit;
  end;
  FRetries := 0;
  FStep := TStep.Read;
  FTimer.Interval := cTickMs;
  FTimer.Enabled := True;
end;

procedure TAtlasIdeDebugParallelWatchView.Advance;
begin
  FTimer.Enabled := False;
  if (TAtlasIdeDebugSession.StoppedThread = nil) or (Frame = nil) then
  begin
    FStep := TStep.Idle;
    Exit;
  end;
  if FStep = TStep.Read then
  begin
    ReadStacks;
  end
  else if FStep = TStep.Evaluate then
  begin
    EvaluateCells;
  end;
end;

procedure TAtlasIdeDebugParallelWatchView.ReadStacks;
var
  mProcess: IOTAProcess;
  mStacks: TAtlasDebugThreadStacks;
begin
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess = nil then
  begin
    FStep := TStep.Idle;
    Exit;
  end;
  mStacks := nil;
  if FDebug.Threads.ReadRange(mProcess, 0, mProcess.ThreadCount, mStacks) and (FRetries < cRetries) then
  begin
    // Der Debugger liefert noch (LLDB): gleich noch einmal.
    Inc(FRetries);
    Show(TAtlasParallelWatchStrings.Fmt(TAtlasParallelWatchTextId.ParallelWatchReading,
      [Length(mStacks), mProcess.ThreadCount]));
    FTimer.Interval := cRetryMs;
    FTimer.Enabled := True;
    Exit;
  end;
  FStacks := mStacks;
  StartValues;
end;

procedure TAtlasIdeDebugParallelWatchView.StartValues;
begin
  FRows := FDebug.ValueLogic.ParallelWatch.Rows(FStacks, Length(Expressions), Flagged(FThreadsInSource));
  FNext := 0;
  FStep := TStep.Idle;
  if (Expressions <> nil) and (FDebug.ValueLogic.ParallelWatch.Automatic(Length(FStacks)) or FAsked) then
  begin
    FStep := TStep.Evaluate;
    Show(TAtlasParallelWatchStrings.Fmt(TAtlasParallelWatchTextId.ParallelWatchEvaluating,
      [0, Length(FRows) * Length(Expressions)]));
    FTimer.Interval := cTickMs;
    FTimer.Enabled := True;
  end
  else if Expressions <> nil then
  begin
    Show(TAtlasParallelWatchStrings.Fmt(TAtlasParallelWatchTextId.ParallelWatchManual, [Length(FStacks)]));
  end
  else
  begin
    Show('');
  end;
end;

procedure TAtlasIdeDebugParallelWatchView.EvaluateCells;
var
  mProcess: IOTAProcess;
  mCurrent: IOTAThread;
  mTotal: Integer;
  mUntil: UInt64;
begin
  mProcess := TAtlasIdeDebugSession.Process;
  mTotal := Length(FRows) * Length(Expressions);
  if mProcess = nil then
  begin
    FStep := TStep.Idle;
    Exit;
  end;
  mCurrent := mProcess.CurrentThread;
  mUntil := TThread.GetTickCount64 + cSliceMs;
  FDebug.Session.BeginInternal;
  try
    while (FNext < mTotal) and (TThread.GetTickCount64 < mUntil) and EvaluateCell(mProcess, FNext) do
    begin
      Inc(FNext);
    end;
  finally
    // Der Thread des Halts bleibt der aktuelle.
    if (mCurrent <> nil) and (mProcess.CurrentThread <> nil) and
      (mProcess.CurrentThread.GetOSThreadID <> mCurrent.GetOSThreadID) then
    begin
      mProcess.CurrentThread := mCurrent;
    end;
    FDebug.Session.EndInternal;
  end;
  if FStep <> TStep.Evaluate then
  begin
    Exit;
  end;
  if FNext >= mTotal then
  begin
    FStep := TStep.Idle;
    Show('');
    Exit;
  end;
  Show(TAtlasParallelWatchStrings.Fmt(TAtlasParallelWatchTextId.ParallelWatchEvaluating, [FNext, mTotal]));
  FTimer.Interval := cTickMs;
  FTimer.Enabled := True;
end;

function TAtlasIdeDebugParallelWatchView.EvaluateCell(const AProcess: IOTAProcess; ACell: Integer): Boolean;
var
  mExpressions: TArray<string>;
  mRow, mColumn: Integer;
  mThread: IOTAThread;
  mRows: TAtlasParallelRows;
  mText: string;
  mOk: Boolean;
begin
  mExpressions := Expressions;
  Result := mExpressions <> nil;
  if not Result then
  begin
    Exit;
  end;
  mRow := ACell div Length(mExpressions);
  mColumn := ACell mod Length(mExpressions);
  if (mRow > High(FRows)) or (mColumn > High(FRows[mRow].Cells)) then
  begin
    Exit;
  end;
  mThread := ThreadOf(AProcess, FRows[mRow].ThreadId);
  mText := '';
  mRows := FRows;
  mOk := (mThread <> nil) and TAtlasIdeDebugEvaluator.EvaluateIn(mThread, mExpressions[mColumn],
    TAtlasIdeEvaluatePlace.Create(FRows[mRow].FileName, FRows[mRow].Line), TAtlasVisualizerEvaluation.Properties,
    cValueTimeoutMs, mText);
  // Das Warten auf den Debugger verarbeitet Nachrichten: Dabei kann das Programm weiterlaufen (ShowRunning) oder die
  // Tabelle neu beginnen. Dann gehört die Antwort nirgends mehr hin.
  if (FStep <> TStep.Evaluate) or (Pointer(FRows) <> Pointer(mRows)) then
  begin
    Exit(False);
  end;
  FRows[mRow].Cells[mColumn] := TAtlasParallelCell.Create(mOk, mText);
end;

procedure TAtlasIdeDebugParallelWatchView.Open(ARow: Integer);
begin
  if (ARow < 0) or (ARow > High(FRows)) then
  begin
    Exit;
  end;
  TAtlasIdeDebugThreads.Select(FRows[ARow].ThreadId);
  if (FRows[ARow].FileName <> '') and (FRows[ARow].Line > 0) then
  begin
    TAtlasIdeNavigation.MarkLine(FRows[ARow].FileName, FRows[ARow].Line - 1);
  end;
end;

procedure TAtlasIdeDebugParallelWatchView.Add(const AExpression: string);
var
  mList: TArray<string>;
  mExpression: string;
begin
  mList := nil;
  // Schon da: nach rechts (jüngster).
  for mExpression in Expressions do
  begin
    if mExpression <> AExpression then
    begin
      mList := mList + [mExpression];
    end;
  end;
  SetExpressions(mList + [AExpression]);
  Refresh;
end;

procedure TAtlasIdeDebugParallelWatchView.Rename(AIndex: Integer; const AExpression: string);
var
  mList: TArray<string>;
begin
  mList := Expressions;
  if (AIndex < 0) or (AIndex > High(mList)) or (mList[AIndex] = AExpression) then
  begin
    Exit;
  end;
  mList[AIndex] := AExpression;
  SetExpressions(mList);
  Refresh;
end;

procedure TAtlasIdeDebugParallelWatchView.Remove(AIndex: Integer);
var
  mList: TArray<string>;
begin
  mList := Expressions;
  if (AIndex < 0) or (AIndex > High(mList)) then
  begin
    Exit;
  end;
  FStore.Remove(FDebug.CurrentProject.FileName, mList[AIndex]);
  // Die übrigen Werte bleiben; eine laufende Auswertung beginnt neu. Beim Lesen der Stapel läuft der Zeitgeber weiter.
  FDebug.ValueLogic.ParallelWatch.DeleteColumn(FRows, AIndex);
  if FStep = TStep.Evaluate then
  begin
    FTimer.Enabled := False;
    StartValues;
  end
  else
  begin
    Show('');
  end;
end;

procedure TAtlasIdeDebugParallelWatchView.WireFrame(AFrame: TAtlasDebugParallelWatchFrame);
var
  mEvents: TAtlasParallelWatchEvents;
begin
  AFrame.Debug := FDebug;
  mEvents := Default(TAtlasParallelWatchEvents);
  mEvents.OnAdd :=
    procedure(AExpression: string)
    begin
      Add(AExpression);
    end;
  mEvents.OnRename :=
    procedure(AIndex: Integer; const AExpression: string)
    begin
      Rename(AIndex, AExpression);
    end;
  mEvents.OnRemove :=
    procedure(AIndex: Integer; const AExpression: string)
    begin
      Remove(AIndex);
    end;
  mEvents.OnOpen :=
    procedure(ARow: Integer)
    begin
      Open(ARow);
    end;
  mEvents.OnEvaluate :=
    procedure
    begin
      FAsked := True;
      if FStacks <> nil then
      begin
        StartValues;
      end;
    end;
  AFrame.Events := mEvents;
end;

{ TAtlasIdeDebugParallelWatch }

constructor TAtlasIdeDebugParallelWatch.Create(ADebug: TAtlasDebugContext;
  AThreadsInSource: TAtlasIdeDebugThreadsInSource);
begin
  inherited Create;
  FDebug := ADebug;
  FThreadsInSource := AThreadsInSource;
end;

procedure TAtlasIdeDebugParallelWatch.Start;
begin
  if FInstance <> nil then
  begin
    Exit;
  end;
  FInstance := TAtlasIdeDebugParallelWatchView.Create(FDebug, FThreadsInSource);
  FInstance.FPanel.OnFrame :=
    procedure(AFrame: TCustomFrame)
    begin
      if (FInstance <> nil) and (AFrame is TAtlasDebugParallelWatchFrame) then
      begin
        FInstance.WireFrame(TAtlasDebugParallelWatchFrame(AFrame));
      end;
    end;
  // Früh anmelden, damit der Desktop das Fenster speichert und wiederherstellt (#879).
  FInstance.FPanel.Prepare;
  FInstance.Listen;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugParallelWatch.Release;
begin
  FreeAndNil(FInstance);
end;

function TAtlasIdeDebugParallelWatch.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugParallelWatch.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.Enabled and TAtlasDebuggerSettings.Current.DebugParallelWatch;
end;

procedure TAtlasIdeDebugParallelWatch.ShowWindow;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  FInstance.FPanel.Show;
  FInstance.Refresh;
end;

procedure TAtlasIdeDebugParallelWatch.ThemeChanged;
begin
  if Started then
  begin
    FInstance.FPanel.ApplyTheme;
  end;
end;

end.
