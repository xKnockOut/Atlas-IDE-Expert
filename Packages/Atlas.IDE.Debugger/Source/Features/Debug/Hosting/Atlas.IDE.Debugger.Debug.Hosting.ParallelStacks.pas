/// <summary>Parallele Aufrufstapel (#837): füllt bei jedem Halt das Fenster „Parallele Aufrufstapel“ mit den Stapeln
/// aller Threads als Baum.</summary>
/// <remarks>
/// Parallele Aufrufstapel (#837): füllt bei jedem Halt das Fenster „Parallele Aufrufstapel“ mit den Stapeln aller
/// Threads als Baum (Atlas.IDE.Debugger.Debug.Internals.ParallelStacks).
///   - Gelesen wird nur, solange das Fenster sichtbar ist. Ab debug.parallelStacks.maxThreads Threads liest Atlas
///     je Zeitgeberschritt höchstens so viele Stapel und zeigt den Baum dazwischen, damit die IDE bedienbar bleibt.
///   - Liefert der Win64-Debugger (LLDB) Stapel erst später, fragt Atlas bis zu cRetries mal nach.
///   - Enter bzw. Doppelklick auf einen Knoten wechselt zum Thread (bei mehreren über eine Auswahlliste) und springt
///     auf die Zeile des Rahmens. Den Rahmen im Fenster Aufrufstack der IDE wählt die ToolsAPI nicht.
///   - Kontextmenü „Thread markieren“ (#852, mit debug.threadsInSource): markierte Threads stehen in der
///     Auswahlliste oben und tragen ⚑.
/// Teil „DebugParallelStacks“ (debug.parallelStacks); Release meldet den Zuhörer ab und gibt Zeitgeber und Fenster
/// frei (Regel 3). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ParallelStacks;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksFrame,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsInSource;

type
  TAtlasIdeDebugParallelStacks = class
  private
    FDebug: TAtlasDebugContext;
    FParallelStacksWindow: TAtlasIdeDebugParallelStacksWindow;
    FThreadsInSource: TAtlasIdeDebugThreadsInSource;
  public const
    cIntervalMs = 150;
    cRetries = 10;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugParallelStacks;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugParallelStacks);
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    private
      FOwner: TAtlasIdeDebugParallelStacks;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugParallelStacks);
      /// <summary>Zeitgeber: liest den nächsten Abschnitt der Stapel.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Menüeintrag eines Threads gewählt: markieren oder dorthin springen.</summary>
      procedure PickThread(Sender: TObject);
      /// <summary>Befehl „Thread markieren“ für den gewählten Knoten.</summary>
      procedure FlagSelected(Sender: TObject);
      /// <summary>Blendet den Befehl zum Markieren nur ein, wenn die Thread-Marken laufen.</summary>
      procedure TreePopup(Sender: TObject);
    end;
  private
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FMenu: TPopupMenu;
    FStacks: TAtlasDebugThreadStacks;
    FTree: TAtlasDebugStackTree;
    FNext: Integer;
    FRetries: Integer;
    FPickNode: Integer;
    /// <summary>Die Auswahlliste markiert statt zu springen.</summary>
    FPickFlag: Boolean;
    /// <summary>Liest die Stapel neu, wenn das Fenster sichtbar ist.</summary>
    procedure Refresh;
    /// <summary>Liest einen Abschnitt der Stapel (höchstens die eingestellte Zahl Threads) und zeigt den Zwischenstand;
    /// wiederholt, solange der Debugger noch nicht bereit ist.</summary>
    procedure ReadStep;
    /// <summary>Baut den Baum aus den gelesenen Stapeln und zeigt ihn mit der Statuszeile AStatus.</summary>
    procedure Rebuild(const AStatus: string);
    /// <summary>Programm läuft: Stapel verwerfen und den Hinweis im Fenster zeigen.</summary>
    procedure ShowRunning;
    /// <summary>Öffnet den Knoten ANode: zum Thread springen.</summary>
    procedure Open(ANode: Integer);
    /// <summary>Knoten ANode gewählt: mit einem Thread gleich springen bzw. markieren (AFlag), mit mehreren
    /// Auswahlliste an der Maus.</summary>
    procedure Pick(ANode: Integer; AFlag: Boolean);
    /// <summary>Hängt das Kontextmenü mit „Thread markieren“ an den Baum von AFrame.</summary>
    procedure AddFlagMenu(AFrame: TAtlasDebugParallelStacksFrame);
    /// <summary>Wählt den Thread AThread und zeigt die Zeile des Knotens ANode, wenn sie Quelltext hat.</summary>
    procedure Jump(AThread, ANode: Integer);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AParallelStacksWindow: TAtlasIdeDebugParallelStacksWindow;
      AThreadsInSource: TAtlasIdeDebugThreadsInSource);
    /// <summary>Teil starten.</summary>
    procedure Start;
    /// <summary>Beendet den Teil: Beobachter abmelden, Zeitgeber und Menü freigeben.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl Atlas.DebugParallelStacks: Fenster zeigen und füllen.</summary>
    procedure ShowWindow;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Vcl.Controls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadMarks,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts;

/// <summary>Fenster, falls es sichtbar ist; sonst nil.</summary>
function ShownFrame(AParallelStacksWindow: TAtlasIdeDebugParallelStacksWindow): TAtlasDebugParallelStacksFrame;
begin
  Result := nil;
  if AParallelStacksWindow.Visible then
  begin
    Result := AParallelStacksWindow.ExistingFrame;
  end;
end;

{ TAtlasIdeDebugParallelStacks.TListener }

constructor TAtlasIdeDebugParallelStacks.TListener.Create(AOwner: TAtlasIdeDebugParallelStacks);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugParallelStacks.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Refresh);
end;

procedure TAtlasIdeDebugParallelStacks.TListener.DebugResumed;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.ShowRunning);
end;

procedure TAtlasIdeDebugParallelStacks.TListener.DebugEnded;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.ShowRunning);
end;

{ TAtlasIdeDebugParallelStacks.TTicker }

constructor TAtlasIdeDebugParallelStacks.TTicker.Create(AOwner: TAtlasIdeDebugParallelStacks);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugParallelStacks.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.ReadStep);
end;

procedure TAtlasIdeDebugParallelStacks.TTicker.PickThread(Sender: TObject);
var
  mThread: Integer;
begin
  mThread := (Sender as TMenuItem).Tag;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if FOwner.FPickFlag then
      begin
        // Das Programm kann bei offenem Menü weitergelaufen sein: Dann sind die Stapel weg.
        if (mThread >= 0) and (mThread <= High(FOwner.FStacks)) then
        begin
          FOwner.FThreadsInSource.ToggleFlag(FOwner.FStacks[mThread]);
        end;
      end
      else
      begin
        FOwner.Jump(mThread, FOwner.FPickNode);
      end;
    end);
end;

procedure TAtlasIdeDebugParallelStacks.TTicker.FlagSelected(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    var
      mFrame: TAtlasDebugParallelStacksFrame;
    begin
      mFrame := ShownFrame(FOwner.FParallelStacksWindow);
      if mFrame <> nil then
      begin
        FOwner.Pick(mFrame.SelectedNode, True);
      end;
    end);
end;

procedure TAtlasIdeDebugParallelStacks.TTicker.TreePopup(Sender: TObject);
var
  mMenu: TPopupMenu;
begin
  // Nur mit „Threads im Quelltext“ (#852): sonst gibt es keine Markierung.
  mMenu := Sender as TPopupMenu;
  if mMenu.Items.Count > 0 then
  begin
    mMenu.Items[0].Visible := FOwner.FThreadsInSource.Started;
  end;
end;

{ TAtlasIdeDebugParallelStacks }

constructor TAtlasIdeDebugParallelStacks.Create(ADebug: TAtlasDebugContext;
  AParallelStacksWindow: TAtlasIdeDebugParallelStacksWindow; AThreadsInSource: TAtlasIdeDebugThreadsInSource);
begin
  inherited Create;
  FDebug := ADebug;
  FParallelStacksWindow := AParallelStacksWindow;
  FThreadsInSource := AThreadsInSource;
end;

procedure TAtlasIdeDebugParallelStacks.Refresh;
begin
  if (FTimer = nil) or (ShownFrame(FParallelStacksWindow) = nil) then
  begin
    Exit;
  end;
  FTimer.Enabled := False;
  FStacks := nil;
  FNext := 0;
  FRetries := 0;
  ReadStep;
end;

procedure TAtlasIdeDebugParallelStacks.ReadStep;
var
  mProcess: IOTAProcess;
  mChunk: TAtlasDebugThreadStacks;
  mCount: Integer;
begin
  FTimer.Enabled := False;
  mProcess := TAtlasIdeDebugSession.Process;
  if (mProcess = nil) or (TAtlasIdeDebugSession.StoppedThread = nil) or (ShownFrame(FParallelStacksWindow) = nil) then
  begin
    Exit;
  end;
  mCount := TAtlasDebuggerSettings.Current.DebugParallelStacksMaxThreads;
  mChunk := nil;
  if FDebug.Threads.ReadRange(mProcess, FNext, mCount, mChunk) and (FRetries < cRetries) then
  begin
    // Der Debugger liefert noch: denselben Abschnitt gleich noch einmal lesen.
    Inc(FRetries);
    FTimer.Enabled := True;
    Exit;
  end;
  FRetries := 0;
  FStacks := FStacks + mChunk;
  FNext := FNext + Length(mChunk);
  if (mChunk <> nil) and (FNext < mProcess.ThreadCount) then
  begin
    Rebuild(TAtlasThreadsStrings.Fmt(TAtlasThreadsTextId.ParallelStacksReading, [FNext, mProcess.ThreadCount]));
    FTimer.Enabled := True;
    Exit;
  end;
  Rebuild('');
end;

procedure TAtlasIdeDebugParallelStacks.Rebuild(const AStatus: string);
var
  mFrame: TAtlasDebugParallelStacksFrame;
  mProcess: IOTAProcess;
  mCurrent: Integer;
begin
  mFrame := ShownFrame(FParallelStacksWindow);
  if mFrame = nil then
  begin
    Exit;
  end;
  mCurrent := -1;
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    mCurrent := TAtlasIdeDebugThreads.CurrentIndex(mProcess, FStacks);
  end;
  FTree := FDebug.StopLogic.Threads.BuildStackTree(FStacks, mCurrent,
    FDebug.StopLogic.Threads.ParseWaitRoutines(TAtlasDebuggerSettings.Current.DebugParallelStacksWaitRoutines),
      mFrame.Filter);
  mFrame.SetTree(FStacks, FTree, AStatus);
end;

procedure TAtlasIdeDebugParallelStacks.ShowRunning;
var
  mFrame: TAtlasDebugParallelStacksFrame;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FStacks := nil;
  FTree := Default(TAtlasDebugStackTree);
  mFrame := ShownFrame(FParallelStacksWindow);
  if mFrame <> nil then
  begin
    mFrame.ShowStatus(TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ParallelStacksRunning));
  end;
end;

procedure TAtlasIdeDebugParallelStacks.Open(ANode: Integer);
begin
  Pick(ANode, False);
end;

procedure TAtlasIdeDebugParallelStacks.Pick(ANode: Integer; AFlag: Boolean);
var
  mThread: Integer;
  mThreads: TArray<Integer>;
  mFlagged: TAtlasDebugThreadSet;
  mItem: TMenuItem;
begin
  if (ANode < 0) or (ANode > High(FTree.Nodes)) then
  begin
    Exit;
  end;
  // Markierte Threads (#852) oben und mit ⚑.
  mFlagged := FThreadsInSource.Flagged;
  mThreads := FDebug.StopLogic.Threads.OrderedThreads(FStacks, FTree.Nodes[ANode].Threads, mFlagged);
  if Length(mThreads) = 1 then
  begin
    if AFlag then
    begin
      FThreadsInSource.ToggleFlag(FStacks[mThreads[0]]);
    end
    else
    begin
      Jump(mThreads[0], ANode);
    end;
    Exit;
  end;
  // Mehrere Threads: Auswahlliste an der Maus.
  FreeAndNil(FMenu);
  FMenu := TPopupMenu.Create(nil);
  FPickNode := ANode;
  FPickFlag := AFlag;
  for mThread in mThreads do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := TAtlasThreadMarkTexts.ThreadLabel(FStacks[mThread],
      mFlagged.Contains(FStacks[mThread].ThreadId));
    mItem.Tag := mThread;
    mItem.OnClick := FTicker.PickThread;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(Mouse.CursorPos.X, Mouse.CursorPos.Y);
end;

procedure TAtlasIdeDebugParallelStacks.AddFlagMenu(AFrame: TAtlasDebugParallelStacksFrame);
var
  mMenu: TPopupMenu;
  mItem: TMenuItem;
begin
  // Gehört dem Frame und geht mit ihm.
  mMenu := TPopupMenu.Create(AFrame);
  mItem := TMenuItem.Create(mMenu);
  mItem.Caption := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ThreadMarksFlagCommand);
  mItem.OnClick := FTicker.FlagSelected;
  mMenu.Items.Add(mItem);
  mMenu.OnPopup := FTicker.TreePopup;
  AFrame.Tree.RightClickSelect := True;
  AFrame.Tree.PopupMenu := mMenu;
end;

procedure TAtlasIdeDebugParallelStacks.Jump(AThread, ANode: Integer);
begin
  if (AThread < 0) or (AThread > High(FStacks)) or (ANode < 0) or (ANode > High(FTree.Nodes)) then
  begin
    Exit;
  end;
  TAtlasIdeDebugThreads.Select(FStacks[AThread].ThreadId);
  if FTree.Nodes[ANode].Frame.HasSource then
  begin
    TAtlasIdeNavigation.MarkLine(FTree.Nodes[ANode].Frame.FileName, FTree.Nodes[ANode].Frame.Line - 1);
  end;
end;

procedure TAtlasIdeDebugParallelStacks.Start;
begin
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
  FParallelStacksWindow.Prepare;
  FParallelStacksWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugParallelStacksFrame)
    begin
      AFrame.OnOpen :=
        procedure(ANode: Integer)
        begin
          TAtlasGuard.Run(TAtlasFeature.Debugger,
            procedure
            begin
              Open(ANode);
            end);
        end;
      AFrame.OnFilter :=
        procedure
        begin
          // Ohne Halt gibt es keine Stapel; der Hinweis „läuft“ bleibt stehen.
          if TAtlasIdeDebugSession.StoppedThread = nil then
          begin
            ShowRunning;
          end
          else
          begin
            Rebuild('');
          end;
        end;
      AddFlagMenu(AFrame);
    end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugParallelStacks.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FMenu);
  FreeAndNil(FTicker);
  FParallelStacksWindow.Release;
  FStacks := nil;
  FTree := Default(TAtlasDebugStackTree);
end;

function TAtlasIdeDebugParallelStacks.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugParallelStacks.ShowWindow;
begin
  if not Started then
  begin
    Exit;
  end;
  if FParallelStacksWindow.Show = nil then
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

procedure TAtlasIdeDebugParallelStacks.ThemeChanged;
begin
  FParallelStacksWindow.ApplyTheme;
end;

end.
