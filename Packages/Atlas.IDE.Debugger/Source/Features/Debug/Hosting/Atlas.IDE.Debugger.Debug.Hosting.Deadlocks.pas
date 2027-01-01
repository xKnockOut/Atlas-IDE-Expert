/// <summary>Befehl „Was wartet worauf?“: Stapel aller Threads lesen und Wartepunkte im Ergebnisfenster
/// zeigen.</summary>
/// <remarks>
/// Befehl „Was wartet worauf?“ (#587): liest bei angehaltenem Programm die Aufrufstapel aller Threads
/// (IOTAProcess.Threads, IOTAThread wie im Fenster Aufrufstack), markiert eigenen Code (#578) und zeigt im
/// Ergebnisfenster die erkannten Muster und je Thread den Wartepunkt. Doppelklick wechselt zum Thread und springt
/// auf seine erste eigene Codezeile.
///   - Der Win64-Debugger (LLDB) liefert Stapel erst nach einer Weile (csWait): Atlas fragt bis zu cRetries mal im
///     Abstand von cIntervalMs nach; was dann noch fehlt, steht als „nicht lesbar“ in der Liste.
///   - Wer eine Sperre hält, liefert die IDE nicht (siehe Atlas.IDE.Debugger.Debug.Internals.Threads).
/// Teil „DebugDeadlocks“ (debug.deadlocks); Release gibt Zeitgeber und die Liste im Ergebnisfenster frei (Regel 3).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Deadlocks;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugDeadlocks = class
  private
    FDebug: TAtlasDebugContext;
  public const
    /// <summary>Besitzer der Liste im Ergebnisfenster.</summary>
    cOwner = 'debug.deadlocks';
    cIntervalMs = 150;
    cRetries = 10;
    /// <summary>Höchstens so viele Threads liest Atlas.</summary>
    cMaxThreads = 512;
  private type
    TTicker = class
    private
      FOwner: TAtlasIdeDebugDeadlocks;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugDeadlocks);
      /// <summary>Zeitgeber: zeigt das Ergebnis, sobald die Stapel gelesen sind.</summary>
      procedure Tick(Sender: TObject);
    end;
  private
    FTicker: TTicker;
    FTimer: TTimer;
    FMessage: TProc<string>;
    FRetries: Integer;
    FReport: TAtlasDebugWaitReport;
    FStarted: Boolean;
    /// <summary>Stapel lesen; False, solange der Debugger noch Stapel nachliefert und Versuche übrig sind.</summary>
    function TryRead: Boolean;
    /// <summary>Zeigt Muster und Wartepunkte im Ergebnisfenster; ohne Halt nur eine Meldung.</summary>
    procedure Show;
    /// <summary>Wechselt zum Thread des Eintrags AItemId und springt auf seine erste eigene Codezeile.</summary>
    procedure Open(const AItemId: string);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Startet den Befehl mit der Meldungsausgabe AMessage.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Gibt Zeitgeber und Ergebnis frei.</summary>
    procedure Release;
    /// <summary>Ist der Befehl gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl Atlas.DebugDeadlocks.</summary>
    procedure Run;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.DeadlocksView,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts;

const
  cPatternPrefix = 'p';

{ TAtlasIdeDebugDeadlocks.TTicker }

constructor TAtlasIdeDebugDeadlocks.TTicker.Create(AOwner: TAtlasIdeDebugDeadlocks);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugDeadlocks.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if FOwner.TryRead then
      begin
        FOwner.FTimer.Enabled := False;
        FOwner.Show;
      end;
    end);
end;

{ TAtlasIdeDebugDeadlocks }

constructor TAtlasIdeDebugDeadlocks.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeDebugDeadlocks.TryRead: Boolean;
var
  mProcess: IOTAProcess;
  mStacks: TAtlasDebugThreadStacks;
  mPending: Boolean;
begin
  Result := True;
  mProcess := TAtlasIdeDebugSession.Process;
  if (mProcess = nil) or (TAtlasIdeDebugSession.StoppedThread = nil) then
  begin
    // Das Programm läuft wieder: nichts mehr zeigen.
    FReport := Default(TAtlasDebugWaitReport);
    Exit;
  end;
  mStacks := nil;
  mPending := FDebug.Threads.ReadRange(mProcess, 0, cMaxThreads, mStacks);
  Inc(FRetries);
  Result := (not mPending) or (FRetries > cRetries);
  FReport := FDebug.StopLogic.Threads.AnalyzeWaits(mStacks);
end;

procedure TAtlasIdeDebugDeadlocks.Show;
var
  mList: TAtlasResultsItemList;
  mGroup: TAtlasResultsItemGroup;
  mItem: TAtlasResultsItem;
  mIndex: Integer;
begin
  if FReport.Stacks = nil then
  begin
    FMessage(TAtlasThreadsStrings.Text(TAtlasThreadsTextId.DebugWaitsNotStopped));
    Exit;
  end;
  mList := Default(TAtlasResultsItemList);
  mList.Owner := cOwner;
  mList.Title := TAtlasDebugWaitTexts.Title(FReport);
  mList.OnOpen := Open;
  mGroup := Default(TAtlasResultsItemGroup);
  mGroup.Caption := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.DebugWaitsPatterns);
  for mIndex := 0 to High(FReport.Patterns) do
  begin
    mItem := Default(TAtlasResultsItem);
    mItem.Id := cPatternPrefix + IntToStr(FReport.Patterns[mIndex].Threads[0]) + '.' + IntToStr(mIndex);
    mItem.Caption := TAtlasDebugWaitTexts.PatternText(FDebug, FReport, FReport.Patterns[mIndex]);
    mGroup.Items := mGroup.Items + [mItem];
  end;
  if FReport.Patterns = nil then
  begin
    mItem := Default(TAtlasResultsItem);
    mItem.Id := cPatternPrefix;
    mItem.Caption := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.DebugWaitsNoPattern);
    mGroup.Items := [mItem];
  end;
  mList.Groups := [mGroup];
  mGroup := Default(TAtlasResultsItemGroup);
  mGroup.Caption := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.DebugWaitsThreads);
  for mIndex := 0 to High(FReport.Stacks) do
  begin
    mItem := Default(TAtlasResultsItem);
    mItem.Id := IntToStr(mIndex);
    mItem.Caption := TAtlasDebugWaitTexts.ThreadItem(FDebug, FReport, mIndex);
    mGroup.Items := mGroup.Items + [mItem];
  end;
  mList.Groups := mList.Groups + [mGroup];
  FDebug.Host.ShowResults(mList);
end;

procedure TAtlasIdeDebugDeadlocks.Open(const AItemId: string);
var
  mId: string;
  mIndex, mJump: Integer;
begin
  // Muster: „p<Thread>.<Muster>“, Thread: „<Thread>“.
  mId := AItemId;
  if mId.StartsWith(cPatternPrefix) then
  begin
    mId := Copy(mId, Length(cPatternPrefix) + 1, Pos('.', mId) - Length(cPatternPrefix) - 1);
  end;
  mIndex := StrToIntDef(mId, -1);
  if (mIndex < 0) or (mIndex > High(FReport.Stacks)) then
  begin
    Exit;
  end;
  TAtlasIdeDebugThreads.Select(FReport.Stacks[mIndex].ThreadId);
  mJump := FDebug.StopLogic.Threads.JumpFrame(FReport.Stacks[mIndex]);
  if mJump >= 0 then
  begin
    TAtlasIdeNavigation.MarkLine(FReport.Stacks[mIndex].Frames[mJump].FileName,
      FReport.Stacks[mIndex].Frames[mJump].Line - 1);
  end;
end;

procedure TAtlasIdeDebugDeadlocks.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FTicker = nil then
  begin
    FTicker := TTicker.Create(Self);
  end;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cIntervalMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  FStarted := True;
end;

procedure TAtlasIdeDebugDeadlocks.Release;
begin
  FStarted := False;
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FMessage := nil;
  FReport := Default(TAtlasDebugWaitReport);
  FDebug.Host.ReleaseResults(cOwner);
end;

function TAtlasIdeDebugDeadlocks.Started: Boolean;
begin
  Result := FStarted;
end;

procedure TAtlasIdeDebugDeadlocks.Run;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FTimer.Enabled := False;
  if TAtlasIdeDebugSession.StoppedThread = nil then
  begin
    FMessage(TAtlasThreadsStrings.Text(TAtlasThreadsTextId.DebugWaitsNotStopped));
    Exit;
  end;
  FRetries := 0;
  if TryRead then
  begin
    Show;
  end
  else
  begin
    FTimer.Enabled := True;
  end;
end;

end.
