/// <summary>Threads im Quelltext (#852): Bei jedem Halt merkt Atlas je Zeile, welche anderen Threads dort stehen, und
/// zeigt sie in der Rinne.</summary>
/// <remarks>
/// Threads im Quelltext (#852): Bei jedem Halt liest Atlas die Stapel aller Threads und merkt je Zeile, welche
/// anderen Threads dort mit ihrem obersten eigenen Rahmen stehen (Atlas.IDE.Debugger.Debug.Internals.ThreadMarks). Die
/// Schicht der Rinne (Atlas.IDE.Debugger.Debug.Hosting.ThreadsGutter) zeigt daraus das Zeichen mit Anzahl und den
/// Tooltip.
///   - Markieren: Die Markierung gilt für die Sitzung und folgt der Thread-ID; markierte Threads stehen in Tooltip,
///     Auswahllisten und den parallelen Aufrufstapeln (#837) oben und tragen ⚑.
///   - Einfrieren (debug.threadFreeze, experimentell): über IAtlasDebugThreadFreeze; die Statusleiste von Atlas
///     zeigt „2 Threads eingefroren“, solange das gilt. Ende der Sitzung und Abschalten tauen alle auf.
///   - Befehle im Kontextmenü des Editors gelten für die Threads an der Zeile des letzten Rechtsklicks in die Rinne
///     (sonst der Schreibmarke); stehen dort mehrere, wählt man über eine Auswahlliste. Ohne Thread an der Zeile gilt
///     der aktuelle Thread.
///   - Liefert der Win64-Debugger (LLDB) Stapel erst später, fragt Atlas bis zu cRetries mal nach.
/// Teil „DebugThreadsInSource“ (debug.threadsInSource); Release meldet den Zuhörer ab, taut alle Threads auf, entfernt
/// die Zeile der Statusleiste und gibt Zeitgeber und Menü frei (Regel 3). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ThreadsInSource;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugThreadsInSource = class
  private
    FDebug: TAtlasDebugContext;
  public const
    cIntervalMs = 150;
    cRetries = 10;
    /// <summary>Höchstens so viele Threads liest Atlas.</summary>
    cMaxThreads = 512;
    cStatusId = 'atlas.debug.frozenThreads';
    cStatusOrder = 86;
    /// <summary>Tag des Eintrags „Alle Threads dieser Zeile“.</summary>
    cAllTag = cAtlasThreadsAllTag;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugThreadsInSource;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugThreadsInSource);
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    private
      FOwner: TAtlasIdeDebugThreadsInSource;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugThreadsInSource);
      /// <summary>Zeitgeber: liest die Stapel und zeigt die Marken, sobald das Lesen fertig ist.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Menüeintrag eines Threads gewählt: Aktion für ihn ausführen.</summary>
      procedure Pick(Sender: TObject);
    end;
  private
    /// <summary>Eingefrorene Threads; von Start bis Release.</summary>
    FFreeze: IAtlasDebugThreadFreeze;
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FMenu: TPopupMenu;
    FRegistry: IAtlasStatusRegistry;
    FStatusRef: IAtlasStatusItem;
    /// <summary>Dieselbe Zeile wie FStatusRef, zum Aktualisieren.</summary>
    FStatusLine: TAtlasStatusLine;
    FMessage: TProc<string>;
    FRetries: Integer;
    FStacks: TAtlasDebugThreadStacks;
    FMarks: TAtlasDebugThreadMarks;
    FFlagged: TAtlasDebugThreadSet;
    FPickAction: TAtlasThreadAction;
    FPickThreads: TArray<Integer>;
    /// <summary>Liest die Stapel aller Threads; False, solange der Debugger noch liefert und ein weiterer Versuch
    /// folgt.</summary>
    function TryRead: Boolean;
    /// <summary>Löscht Stapel und Marken und zeichnet die Rinne neu.</summary>
    procedure Clear;
    /// <summary>Bildet die Marken je Zeile aus den Stapeln und zeichnet die Rinne neu.</summary>
    procedure Rebuild;
    /// <summary>Zeigt die Zahl der eingefrorenen Threads in der Statuszeile oder entfernt sie.</summary>
    procedure UpdateStatus;
    /// <summary>Meldet AId mit dem Namen von AThread in der Meldungsansicht.</summary>
    procedure Say(AId: TAtlasThreadsTextId; const AThread: TAtlasDebugThreadStack);
    /// <summary>Threads für einen Befehl aus dem Kontextmenü (siehe Kopf).</summary>
    function ContextThreads: TArray<Integer>;
    /// <summary>Wendet AAction auf AThreads an: einer direkt, mehrere über eine Auswahl an der Maus; ohne Halt
    /// Meldung.</summary>
    procedure Choose(AAction: TAtlasThreadAction; const AThreads: TArray<Integer>);
    /// <summary>Wendet AAction auf den Thread AThread an (wechseln, markieren, einfrieren, auftauen).</summary>
    procedure Apply(AAction: TAtlasThreadAction; AThread: Integer);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht, ARegistry nimmt die Statuszeile
    /// auf.</summary>
    procedure Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
    /// <summary>Beendet den Teil: Beobachter abmelden, Threads auftauen und Markierungen vergessen.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    { Für die Rinne }
    /// <summary>Marken je Zeile.</summary>
    function Marks: TAtlasDebugThreadMarks;
    /// <summary>Gelesene Stapel der Threads.</summary>
    function Stacks: TAtlasDebugThreadStacks;
    /// <summary>Markierte Threads.</summary>
    function Flagged: TAtlasDebugThreadSet;
    /// <summary>Zum Thread AThread (Index in Stacks) wechseln und auf seine Zeile springen.</summary>
    procedure Switch(AThread: Integer);
    /// <summary>Markierung des Threads AStack umschalten (auch aus den parallelen Aufrufstapeln, #837).</summary>
    procedure ToggleFlag(const AStack: TAtlasDebugThreadStack);
    { Befehle }
    /// <summary>Markiert die Threads an der Zeile.</summary>
    procedure FlagAtLine;
    /// <summary>Friert die Threads an der Zeile ein, wenn die Einstellung an ist.</summary>
    procedure FreezeAtLine;
    /// <summary>Lässt die Threads an der Zeile wieder laufen.</summary>
    procedure ThawAtLine;
    /// <summary>Lässt alle eingefrorenen Threads wieder laufen und meldet es.</summary>
    procedure ThawAll;
    /// <summary>Einfrieren erlaubt (debug.threadFreeze) und das Programm steht?</summary>
    function FreezeAvailable: Boolean;
    /// <summary>Ist ein Thread eingefroren?</summary>
    function AnyFrozen: Boolean;
    /// <summary>Eingefrorene Threads; leer, solange der Teil nicht gestartet ist.</summary>
    function Frozen: TAtlasDebugThreadSet;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Vcl.Controls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadMarks;

{ TAtlasIdeDebugThreadsInSource.TListener }

constructor TAtlasIdeDebugThreadsInSource.TListener.Create(AOwner: TAtlasIdeDebugThreadsInSource);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugThreadsInSource.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      FOwner.FRetries := 0;
      if FOwner.TryRead then
      begin
        FOwner.Rebuild;
      end
      else
      begin
        FOwner.FTimer.Enabled := True;
      end;
    end);
end;

procedure TAtlasIdeDebugThreadsInSource.TListener.DebugResumed;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Clear);
end;

procedure TAtlasIdeDebugThreadsInSource.TListener.DebugEnded;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      // Ende der Sitzung: alle auftauen, Markierungen vergessen (die Thread-IDs gelten nicht mehr).
      FOwner.FFreeze.ThawAll;
      FOwner.FFlagged.Clear;
      FOwner.Clear;
      FOwner.UpdateStatus;
    end);
end;

{ TAtlasIdeDebugThreadsInSource.TTicker }

constructor TAtlasIdeDebugThreadsInSource.TTicker.Create(AOwner: TAtlasIdeDebugThreadsInSource);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugThreadsInSource.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if FOwner.TryRead then
      begin
        FOwner.FTimer.Enabled := False;
        FOwner.Rebuild;
      end;
    end);
end;

procedure TAtlasIdeDebugThreadsInSource.TTicker.Pick(Sender: TObject);
var
  mTag: Integer;
begin
  mTag := (Sender as TMenuItem).Tag;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    var
      mThread: Integer;
    begin
      for mThread in FOwner.FDebug.StopLogic.Threads.Targets(mTag, FOwner.FPickThreads) do
      begin
        FOwner.Apply(FOwner.FPickAction, mThread);
      end;
    end);
end;

{ TAtlasIdeDebugThreadsInSource }

constructor TAtlasIdeDebugThreadsInSource.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeDebugThreadsInSource.TryRead: Boolean;
var
  mProcess: IOTAProcess;
  mStacks: TAtlasDebugThreadStacks;
  mPending: Boolean;
begin
  Result := True;
  mProcess := TAtlasIdeDebugSession.Process;
  if (mProcess = nil) or (TAtlasIdeDebugSession.StoppedThread = nil) then
  begin
    FStacks := nil;
    Exit;
  end;
  mStacks := nil;
  mPending := FDebug.Threads.ReadRange(mProcess, 0, cMaxThreads, mStacks);
  Inc(FRetries);
  Result := FDebug.StopLogic.Threads.ReadDone(mPending, FRetries, cRetries);
  FStacks := mStacks;
end;

procedure TAtlasIdeDebugThreadsInSource.Clear;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  if FMarks.Marks = nil then
  begin
    FStacks := nil;
    Exit;
  end;
  FStacks := nil;
  FMarks := Default(TAtlasDebugThreadMarks);
  FDebug.Host.InvalidateGutter();
end;

procedure TAtlasIdeDebugThreadsInSource.Rebuild;
var
  mProcess: IOTAProcess;
  mCurrent: Integer;
begin
  mCurrent := -1;
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    mCurrent := TAtlasIdeDebugThreads.CurrentIndex(mProcess, FStacks);
  end;
  FMarks := FDebug.StopLogic.Threads.BuildMarks(FStacks, mCurrent, FFlagged);
  FDebug.Host.InvalidateGutter();
end;

procedure TAtlasIdeDebugThreadsInSource.UpdateStatus;
var
  mLine: TAtlasStatusLine;
  mCount: Integer;
begin
  if FRegistry = nil then
  begin
    Exit;
  end;
  mCount := Frozen.Count;
  if mCount = 0 then
  begin
    if FStatusRef <> nil then
    begin
      FRegistry.Remove(cStatusId);
    end;
    FStatusRef := nil;
    FStatusLine := nil;
    Exit;
  end;
  if FStatusRef = nil then
  begin
    // Klick auf die Zeile taut alle auf.
    mLine := TAtlasStatusLine.Create(FRegistry, cStatusId, cStatusOrder,
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger, ThawAll);
      end);
    FStatusRef := mLine;
    FStatusLine := mLine;
    FRegistry.Add(FStatusRef);
  end;
  // Gelb: Eingefrorene Threads verändern, wie das Programm läuft.
  FStatusLine.Update(TAtlasThreadMarkTexts.FrozenText(mCount), TAtlasStatusState.Yellow);
end;

procedure TAtlasIdeDebugThreadsInSource.Say(AId: TAtlasThreadsTextId; const AThread: TAtlasDebugThreadStack);
begin
  if Assigned(FMessage) then
  begin
    FMessage(TAtlasThreadsStrings.Fmt(AId, [TAtlasThreadMarkTexts.ThreadLabel(AThread, False)]));
  end;
end;

function TAtlasIdeDebugThreadsInSource.ContextThreads: TArray<Integer>;
var
  mView: IOTAEditView;
  mFileName: string;
  mLine: Integer;
  mProcess: IOTAProcess;
begin
  mFileName := '';
  mLine := 0;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) then
  begin
    mFileName := mView.Buffer.FileName;
    if (mFileName <> '') and not FDebug.Host.TakeGutterLine(mFileName, mLine) then
    begin
      mLine := mView.CursorPos.Line - 1;
    end;
  end;
  Result := FDebug.StopLogic.Threads.ThreadsAt(FMarks, mFileName, mLine + 1);
  if Result <> nil then
  begin
    Exit;
  end;
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    Result := FDebug.StopLogic.Threads.CurrentOnly(TAtlasIdeDebugThreads.CurrentIndex(mProcess, FStacks));
  end;
end;

procedure TAtlasIdeDebugThreadsInSource.Choose(AAction: TAtlasThreadAction; const AThreads: TArray<Integer>);
var
  mThread: Integer;
  mItem: TMenuItem;
begin
  case FDebug.StopLogic.Threads.PickOf(FStacks <> nil, TAtlasIdeDebugSession.StoppedThread <> nil,
    Length(AThreads)) of
    TAtlasThreadPick.NotStopped:
      begin
        if Assigned(FMessage) then
        begin
          FMessage(TAtlasThreadsStrings.Text(TAtlasThreadsTextId.DebugWaitsNotStopped));
        end;
        Exit;
      end;
    TAtlasThreadPick.Nothing:
      Exit;
    TAtlasThreadPick.Direct:
      begin
        Apply(AAction, AThreads[0]);
        Exit;
      end;
    TAtlasThreadPick.Menu:
      FreeAndNil(FMenu);
  end;
  // Mehrere Threads: Auswahlliste an der Maus, markierte oben (Reihenfolge der Marke).
  FMenu := TPopupMenu.Create(nil);
  FPickAction := AAction;
  FPickThreads := AThreads;
  for mThread in AThreads do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := TAtlasThreadMarkTexts.ThreadLabel(FStacks[mThread],
      FFlagged.Contains(FStacks[mThread].ThreadId));
    mItem.Tag := mThread;
    mItem.OnClick := FTicker.Pick;
    FMenu.Items.Add(mItem);
  end;
  if FDebug.StopLogic.Threads.OffersAll(AAction) then
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ThreadMarksAllHere);
    mItem.Tag := cAllTag;
    mItem.OnClick := FTicker.Pick;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(Mouse.CursorPos.X, Mouse.CursorPos.Y);
end;

procedure TAtlasIdeDebugThreadsInSource.Apply(AAction: TAtlasThreadAction; AThread: Integer);
var
  mStack: TAtlasDebugThreadStack;
begin
  if not FDebug.StopLogic.Threads.ValidThread(AThread, Length(FStacks)) then
  begin
    Exit;
  end;
  mStack := FStacks[AThread];
  case AAction of
    TAtlasThreadAction.Switch:
      Switch(AThread);
    TAtlasThreadAction.Flag:
      ToggleFlag(mStack);
    TAtlasThreadAction.Freeze:
      begin
        if FFreeze.Freeze(mStack.ThreadId) then
        begin
          Say(TAtlasThreadsTextId.ThreadMarksFrozenOn, mStack);
        end
        else
        begin
          Say(TAtlasThreadsTextId.ThreadMarksFreezeFailed, mStack);
        end;
        UpdateStatus;
        FDebug.Host.InvalidateGutter();
      end;
    TAtlasThreadAction.Thaw:
      begin
        if FFreeze.Thaw(mStack.ThreadId) then
        begin
          Say(TAtlasThreadsTextId.ThreadMarksThawed, mStack);
        end;
        UpdateStatus;
        FDebug.Host.InvalidateGutter();
      end;
  end;
end;

procedure TAtlasIdeDebugThreadsInSource.Start(const AMessage: TProc<string>;
  const ARegistry: IAtlasStatusRegistry);
begin
  FMessage := AMessage;
  FRegistry := ARegistry;
  if FFreeze = nil then
  begin
    FFreeze := FDebug.StopLogic.Threads.NewFreeze;
  end;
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
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugThreadsInSource.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  // Die Freigabe taut alle Threads auf.
  FFreeze := nil;
  FFlagged.Clear;
  if (FRegistry <> nil) and (FStatusRef <> nil) then
  begin
    FRegistry.Remove(cStatusId);
  end;
  FStatusRef := nil;
  FStatusLine := nil;
  FRegistry := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FMenu);
  FreeAndNil(FTicker);
  FMessage := nil;
  FStacks := nil;
  FMarks := Default(TAtlasDebugThreadMarks);
  FPickThreads := nil;
end;

function TAtlasIdeDebugThreadsInSource.Started: Boolean;
begin
  Result := FListener <> nil;
end;

function TAtlasIdeDebugThreadsInSource.Marks: TAtlasDebugThreadMarks;
begin
  Result := FMarks;
end;

function TAtlasIdeDebugThreadsInSource.Stacks: TAtlasDebugThreadStacks;
begin
  Result := FStacks;
end;

function TAtlasIdeDebugThreadsInSource.Flagged: TAtlasDebugThreadSet;
begin
  Result := FFlagged;
end;

procedure TAtlasIdeDebugThreadsInSource.Switch(AThread: Integer);
var
  mJump: Integer;
begin
  if not FDebug.StopLogic.Threads.ValidThread(AThread, Length(FStacks)) then
  begin
    Exit;
  end;
  TAtlasIdeDebugThreads.Select(FStacks[AThread].ThreadId);
  mJump := FDebug.StopLogic.Threads.JumpFrame(FStacks[AThread]);
  if mJump >= 0 then
  begin
    TAtlasIdeNavigation.MarkLine(FStacks[AThread].Frames[mJump].FileName, FStacks[AThread].Frames[mJump].Line - 1);
  end;
end;

procedure TAtlasIdeDebugThreadsInSource.ToggleFlag(const AStack: TAtlasDebugThreadStack);
begin
  if FFlagged.Toggle(AStack.ThreadId) then
  begin
    Say(TAtlasThreadsTextId.ThreadMarksFlaggedOn, AStack);
  end
  else
  begin
    Say(TAtlasThreadsTextId.ThreadMarksFlaggedOff, AStack);
  end;
  Rebuild;
end;

procedure TAtlasIdeDebugThreadsInSource.FlagAtLine;
begin
  Choose(TAtlasThreadAction.Flag, ContextThreads);
end;

procedure TAtlasIdeDebugThreadsInSource.FreezeAtLine;
begin
  if not TAtlasDebuggerSettings.Current.DebugThreadFreeze then
  begin
    Exit;
  end;
  Choose(TAtlasThreadAction.Freeze, ContextThreads);
end;

procedure TAtlasIdeDebugThreadsInSource.ThawAtLine;
begin
  Choose(TAtlasThreadAction.Thaw, ContextThreads);
end;

procedure TAtlasIdeDebugThreadsInSource.ThawAll;
begin
  if not AnyFrozen then
  begin
    Exit;
  end;
  FFreeze.ThawAll;
  if Assigned(FMessage) then
  begin
    FMessage(TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ThreadMarksThawedAll));
  end;
  UpdateStatus;
  FDebug.Host.InvalidateGutter();
end;

function TAtlasIdeDebugThreadsInSource.FreezeAvailable: Boolean;
begin
  Result := Started and TAtlasDebuggerSettings.Current.DebugThreadFreeze;
end;

function TAtlasIdeDebugThreadsInSource.AnyFrozen: Boolean;
begin
  Result := Frozen.Count > 0;
end;

function TAtlasIdeDebugThreadsInSource.Frozen: TAtlasDebugThreadSet;
begin
  Result := Default(TAtlasDebugThreadSet);
  if FFreeze <> nil then
  begin
    Result := FFreeze.Frozen;
  end;
end;

end.
