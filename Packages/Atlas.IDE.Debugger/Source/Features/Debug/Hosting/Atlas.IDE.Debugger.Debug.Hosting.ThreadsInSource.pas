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
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts,
  Atlas.IDE.Debugger.Debug.Contract.Threads;

type
  TAtlasIdeDebugThreadsInSource = class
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
    public
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    public
      /// <summary>Zeitgeber: liest die Stapel und zeigt die Marken, sobald das Lesen fertig ist.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Menüeintrag eines Threads gewählt: Aktion für ihn ausführen.</summary>
      procedure Pick(Sender: TObject);
    end;
  private class var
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
    class function TryRead: Boolean; static;
    /// <summary>Löscht Stapel und Marken und zeichnet die Rinne neu.</summary>
    class procedure Clear; static;
    /// <summary>Bildet die Marken je Zeile aus den Stapeln und zeichnet die Rinne neu.</summary>
    class procedure Rebuild; static;
    /// <summary>Zeigt die Zahl der eingefrorenen Threads in der Statuszeile oder entfernt sie.</summary>
    class procedure UpdateStatus; static;
    /// <summary>Meldet AId mit dem Namen von AThread in der Meldungsansicht.</summary>
    class procedure Say(AId: TAtlasThreadsTextId; const AThread: TAtlasDebugThreadStack); static;
    /// <summary>Threads für einen Befehl aus dem Kontextmenü (siehe Kopf).</summary>
    class function ContextThreads: TArray<Integer>; static;
    /// <summary>Wendet AAction auf AThreads an: einer direkt, mehrere über eine Auswahl an der Maus; ohne Halt
    /// Meldung.</summary>
    class procedure Choose(AAction: TAtlasThreadAction; const AThreads: TArray<Integer>); static;
    /// <summary>Wendet AAction auf den Thread AThread an (wechseln, markieren, einfrieren, auftauen).</summary>
    class procedure Apply(AAction: TAtlasThreadAction; AThread: Integer); static;
  public
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht, ARegistry nimmt die Statuszeile
    /// auf.</summary>
    class procedure Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry); static;
    /// <summary>Beendet den Teil: Beobachter abmelden, Threads auftauen und Markierungen vergessen.</summary>
    class procedure Release; static;
    /// <summary>Teil gestartet?</summary>
    class function Started: Boolean; static;
    { Für die Rinne }
    /// <summary>Marken je Zeile.</summary>
    class function Marks: TAtlasDebugThreadMarks; static;
    /// <summary>Gelesene Stapel der Threads.</summary>
    class function Stacks: TAtlasDebugThreadStacks; static;
    /// <summary>Markierte Threads.</summary>
    class function Flagged: TAtlasDebugThreadSet; static;
    /// <summary>Zum Thread AThread (Index in Stacks) wechseln und auf seine Zeile springen.</summary>
    class procedure Switch(AThread: Integer); static;
    /// <summary>Markierung des Threads AStack umschalten (auch aus den parallelen Aufrufstapeln, #837).</summary>
    class procedure ToggleFlag(const AStack: TAtlasDebugThreadStack); static;
    { Befehle }
    /// <summary>Markiert die Threads an der Zeile.</summary>
    class procedure FlagAtLine; static;
    /// <summary>Friert die Threads an der Zeile ein, wenn die Einstellung an ist.</summary>
    class procedure FreezeAtLine; static;
    /// <summary>Lässt die Threads an der Zeile wieder laufen.</summary>
    class procedure ThawAtLine; static;
    /// <summary>Lässt alle eingefrorenen Threads wieder laufen und meldet es.</summary>
    class procedure ThawAll; static;
    /// <summary>Einfrieren erlaubt (debug.threadFreeze) und das Programm steht?</summary>
    class function FreezeAvailable: Boolean; static;
    /// <summary>Ist ein Thread eingefroren?</summary>
    class function AnyFrozen: Boolean; static;
    /// <summary>Eingefrorene Threads; leer, solange der Teil nicht gestartet ist.</summary>
    class function Frozen: TAtlasDebugThreadSet; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Vcl.Controls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadMarks,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

{ TAtlasIdeDebugThreadsInSource.TListener }

procedure TAtlasIdeDebugThreadsInSource.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      TAtlasIdeDebugThreadsInSource.FRetries := 0;
      if TAtlasIdeDebugThreadsInSource.TryRead then
      begin
        TAtlasIdeDebugThreadsInSource.Rebuild;
      end
      else
      begin
        TAtlasIdeDebugThreadsInSource.FTimer.Enabled := True;
      end;
    end);
end;

procedure TAtlasIdeDebugThreadsInSource.TListener.DebugResumed;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugThreadsInSource.Clear);
end;

procedure TAtlasIdeDebugThreadsInSource.TListener.DebugEnded;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      // Ende der Sitzung: alle auftauen, Markierungen vergessen (die Thread-IDs gelten nicht mehr).
      TAtlasIdeDebugThreadsInSource.FFreeze.ThawAll;
      TAtlasIdeDebugThreadsInSource.FFlagged.Clear;
      TAtlasIdeDebugThreadsInSource.Clear;
      TAtlasIdeDebugThreadsInSource.UpdateStatus;
    end);
end;

{ TAtlasIdeDebugThreadsInSource.TTicker }

procedure TAtlasIdeDebugThreadsInSource.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if TAtlasIdeDebugThreadsInSource.TryRead then
      begin
        TAtlasIdeDebugThreadsInSource.FTimer.Enabled := False;
        TAtlasIdeDebugThreadsInSource.Rebuild;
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
      for mThread in TAtlasDebugThreadsSlot.Get.Targets(mTag, TAtlasIdeDebugThreadsInSource.FPickThreads) do
      begin
        TAtlasIdeDebugThreadsInSource.Apply(TAtlasIdeDebugThreadsInSource.FPickAction, mThread);
      end;
    end);
end;

{ TAtlasIdeDebugThreadsInSource }

class function TAtlasIdeDebugThreadsInSource.TryRead: Boolean;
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
  mPending := TAtlasIdeDebugThreads.ReadRange(mProcess, 0, cMaxThreads, mStacks);
  Inc(FRetries);
  Result := TAtlasDebugThreadsSlot.Get.ReadDone(mPending, FRetries, cRetries);
  FStacks := mStacks;
end;

class procedure TAtlasIdeDebugThreadsInSource.Clear;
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
  TAtlasDebugHostSlot.Get.InvalidateGutter();
end;

class procedure TAtlasIdeDebugThreadsInSource.Rebuild;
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
  FMarks := TAtlasDebugThreadsSlot.Get.BuildMarks(FStacks, mCurrent, FFlagged);
  TAtlasDebugHostSlot.Get.InvalidateGutter();
end;

class procedure TAtlasIdeDebugThreadsInSource.UpdateStatus;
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
        TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugThreadsInSource.ThawAll);
      end);
    FStatusRef := mLine;
    FStatusLine := mLine;
    FRegistry.Add(FStatusRef);
  end;
  // Gelb: Eingefrorene Threads verändern, wie das Programm läuft.
  FStatusLine.Update(TAtlasThreadMarkTexts.FrozenText(mCount), TAtlasStatusState.Yellow);
end;

class procedure TAtlasIdeDebugThreadsInSource.Say(AId: TAtlasThreadsTextId; const AThread: TAtlasDebugThreadStack);
begin
  if Assigned(FMessage) then
  begin
    FMessage(TAtlasThreadsStrings.Fmt(AId, [TAtlasThreadMarkTexts.ThreadLabel(AThread, False)]));
  end;
end;

class function TAtlasIdeDebugThreadsInSource.ContextThreads: TArray<Integer>;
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
    if (mFileName <> '') and not TAtlasDebugHostSlot.Get.TakeGutterLine(mFileName, mLine) then
    begin
      mLine := mView.CursorPos.Line - 1;
    end;
  end;
  Result := TAtlasDebugThreadsSlot.Get.ThreadsAt(FMarks, mFileName, mLine + 1);
  if Result <> nil then
  begin
    Exit;
  end;
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    Result := TAtlasDebugThreadsSlot.Get.CurrentOnly(TAtlasIdeDebugThreads.CurrentIndex(mProcess, FStacks));
  end;
end;

class procedure TAtlasIdeDebugThreadsInSource.Choose(AAction: TAtlasThreadAction; const AThreads: TArray<Integer>);
var
  mThread: Integer;
  mItem: TMenuItem;
begin
  case TAtlasDebugThreadsSlot.Get.PickOf(FStacks <> nil, TAtlasIdeDebugSession.StoppedThread <> nil,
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
  if TAtlasDebugThreadsSlot.Get.OffersAll(AAction) then
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ThreadMarksAllHere);
    mItem.Tag := cAllTag;
    mItem.OnClick := FTicker.Pick;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(Mouse.CursorPos.X, Mouse.CursorPos.Y);
end;

class procedure TAtlasIdeDebugThreadsInSource.Apply(AAction: TAtlasThreadAction; AThread: Integer);
var
  mStack: TAtlasDebugThreadStack;
begin
  if not TAtlasDebugThreadsSlot.Get.ValidThread(AThread, Length(FStacks)) then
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
        TAtlasDebugHostSlot.Get.InvalidateGutter();
      end;
    TAtlasThreadAction.Thaw:
      begin
        if FFreeze.Thaw(mStack.ThreadId) then
        begin
          Say(TAtlasThreadsTextId.ThreadMarksThawed, mStack);
        end;
        UpdateStatus;
        TAtlasDebugHostSlot.Get.InvalidateGutter();
      end;
  end;
end;

class procedure TAtlasIdeDebugThreadsInSource.Start(const AMessage: TProc<string>;
  const ARegistry: IAtlasStatusRegistry);
begin
  FMessage := AMessage;
  FRegistry := ARegistry;
  if FFreeze = nil then
  begin
    FFreeze := TAtlasDebugThreadsSlot.Get.NewFreeze;
  end;
  if FTicker = nil then
  begin
    FTicker := TTicker.Create;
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
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugThreadsInSource.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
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

class function TAtlasIdeDebugThreadsInSource.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class function TAtlasIdeDebugThreadsInSource.Marks: TAtlasDebugThreadMarks;
begin
  Result := FMarks;
end;

class function TAtlasIdeDebugThreadsInSource.Stacks: TAtlasDebugThreadStacks;
begin
  Result := FStacks;
end;

class function TAtlasIdeDebugThreadsInSource.Flagged: TAtlasDebugThreadSet;
begin
  Result := FFlagged;
end;

class procedure TAtlasIdeDebugThreadsInSource.Switch(AThread: Integer);
var
  mJump: Integer;
begin
  if not TAtlasDebugThreadsSlot.Get.ValidThread(AThread, Length(FStacks)) then
  begin
    Exit;
  end;
  TAtlasIdeDebugThreads.Select(FStacks[AThread].ThreadId);
  mJump := TAtlasDebugThreadsSlot.Get.JumpFrame(FStacks[AThread]);
  if mJump >= 0 then
  begin
    TAtlasIdeNavigation.MarkLine(FStacks[AThread].Frames[mJump].FileName, FStacks[AThread].Frames[mJump].Line - 1);
  end;
end;

class procedure TAtlasIdeDebugThreadsInSource.ToggleFlag(const AStack: TAtlasDebugThreadStack);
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

class procedure TAtlasIdeDebugThreadsInSource.FlagAtLine;
begin
  Choose(TAtlasThreadAction.Flag, ContextThreads);
end;

class procedure TAtlasIdeDebugThreadsInSource.FreezeAtLine;
begin
  if not TAtlasDebuggerSettings.Current.DebugThreadFreeze then
  begin
    Exit;
  end;
  Choose(TAtlasThreadAction.Freeze, ContextThreads);
end;

class procedure TAtlasIdeDebugThreadsInSource.ThawAtLine;
begin
  Choose(TAtlasThreadAction.Thaw, ContextThreads);
end;

class procedure TAtlasIdeDebugThreadsInSource.ThawAll;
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
  TAtlasDebugHostSlot.Get.InvalidateGutter();
end;

class function TAtlasIdeDebugThreadsInSource.FreezeAvailable: Boolean;
begin
  Result := Started and TAtlasDebuggerSettings.Current.DebugThreadFreeze;
end;

class function TAtlasIdeDebugThreadsInSource.AnyFrozen: Boolean;
begin
  Result := Frozen.Count > 0;
end;

class function TAtlasIdeDebugThreadsInSource.Frozen: TAtlasDebugThreadSet;
begin
  Result := Default(TAtlasDebugThreadSet);
  if FFreeze <> nil then
  begin
    Result := FFreeze.Frozen;
  end;
end;

end.
