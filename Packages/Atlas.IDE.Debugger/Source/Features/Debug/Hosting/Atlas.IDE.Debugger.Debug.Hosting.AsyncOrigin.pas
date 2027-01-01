/// <summary>Herkunft eingereihter Methoden in der IDE: Halte an den Aufrufstellen, Stapel merken und beim Halt
/// zeigen.</summary>
/// <remarks>
/// Herkunft eingereihter Methoden (#859, experimentell): woher eine anonyme Methode kam, die über TThread.Queue,
/// Synchronize, ForceQueue, TTask.Run, TTask.Create oder TParallel.For gestartet wurde.
///   - Beim Start der Sitzung (oder beim Einschalten während einer) sucht Atlas in den Units des gestarteten Projekts
///     die Aufrufstellen (Atlas.IDE.Debugger.Debug.Internals.AsyncOrigin) und setzt auf jede einen Haltepunkt der
///     Gruppe Atlas.Herkunft. Steht dort schon ein Haltepunkt des Benutzers, bleibt er, wie er ist.
///   - Hält das Programm an einer Aufrufstelle, merkt Atlas Thread und Aufrufstapel und setzt sofort fort; die übrigen
///     Funktionen des Debuggers erfahren davon nichts (Filter in TAtlasIdeDebugSession). Am Haltepunkt des Benutzers
///     merkt Atlas ebenso, hält aber. Ebenso, wenn dort ein Schritt (F7, F8, Umschalt+F8), „Bis zum Cursor“ (F4) oder
///     „Bis hier ausführen“ ankommt (#4570): Fortsetzen ließe das Programm davonlaufen.
///   - Hält das Programm später in der anonymen Methode einer Aufrufstelle, ordnet Atlas die Einreihung zu (die älteste
///     offene der Stelle). Im Fenster „Atlas-Aufrufstapel“ (#843) steht sie hinter dem Rahmen der anonymen Methode:
///     „Eingereiht mit TThread.Queue von Thread 4120“, darunter der damalige Stapel (kursiv), mit Suche, Kopieren und
///     Sprung zur Zeile. Ist das Fenster nicht offen, zeigt Atlas sie im Ergebnisfenster. Weitere Halte desselben
///     Threads in derselben Methode (Schritte) behalten die Zuordnung.
///   - Gemerkt wird über einen Haltepunkt mit sofortigem Fortsetzen, nicht über einen Logpunkt (#583): Logpunkte
///     schreiben nur Text ins Ereignisprotokoll und liefern keinen Aufrufstapel.
///   - Die Statusleiste von Atlas zeigt, solange Haltepunkte gesetzt sind, „Herkunft: 12 Aufrufstellen“ in Gelb: Das
///     Anhalten an jeder Stelle bremst das Programm.
/// Die Adresse der übergebenen Methode liest Atlas nicht (am Haltepunkt ist sie noch nicht gebaut); die Zuordnung
/// folgt deshalb der Reihenfolge je Aufrufstelle.
/// Teil „DebugAsyncOrigin“ (debug.asyncOrigin); Release entfernt Haltepunkte, Filter, Zuhörer, Statuszeile und die
/// Liste im Ergebnisfenster (Regel 3). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.AsyncOrigin;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackWindow,
  Atlas.IDE.Debugger.Debug.Hosting.RunTo;

type
  TAtlasIdeDebugAsyncOrigin = class
  private
    FDebug: TAtlasDebugContext;
    FCallStack: TAtlasIdeDebugCallStack;
    FCallStackWindow: TAtlasIdeDebugCallStackWindow;
    FRunTo: TAtlasIdeRunTo;
  public const
    /// <summary>Besitzer der Liste im Ergebnisfenster.</summary>
    cOwner = 'debug.asyncOrigin';
    cBreakpointGroup = 'Atlas.Herkunft';
    cStatusId = 'atlas.debug.asyncOrigin';
    cStatusOrder = 87;
    /// <summary>Name des Empfängers bei TAtlasIdeDebugTrace.</summary>
    cStepHandler = 'AtlasAsyncOrigin';
    /// <summary>Rahmen, die Atlas an einer Aufrufstelle merkt.</summary>
    cMaxFrames = 32;
    cIntervalMs = 150;
    cRetries = 10;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugAsyncOrigin;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugAsyncOrigin);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    private
      FOwner: TAtlasIdeDebugAsyncOrigin;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugAsyncOrigin);
      /// <summary>Zeitgeber: versucht die Herkunft zu zeigen und hält an, sobald das gelang.</summary>
      procedure Tick(Sender: TObject);
    end;
    /// <summary>Letzte Zuordnung: gilt weiter, solange derselbe Thread in derselben Methode hält.</summary>
    TShown = record
      Has: Boolean;
      /// <summary>Eine offene Einreihung gefunden (sonst gab es keine).</summary>
      Found: Boolean;
      ThreadId: Cardinal;
      Site: Integer;
      Entry: TAtlasAsyncEntry;
    end;
  private
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FRetries: Integer;
    FMessage: TProc<string>;
    FRegistry: IAtlasStatusRegistry;
    FStatusRef: IAtlasStatusItem;
    FSites: TAtlasAsyncSiteList;
    /// <summary>Je Aufrufstelle: Haltepunkt von Atlas (True) oder des Benutzers.</summary>
    FOwnBreak: TArray<Boolean>;
    FBreaks: TArray<IOTABreakpoint>;
    FOrigins: IAtlasAsyncOrigins;
    FShown: TShown;
    FStarted: Boolean;
    /// <summary>Sucht die Aufrufstellen in den Units des gestarteten Projekts und setzt auf jede einen Halt.</summary>
    procedure Arm;
    /// <summary>Entfernt die Halte und vergisst Aufrufstellen und gemerkte Stapel.</summary>
    procedure Disarm;
    /// <summary>Halt an einer Aufrufstelle: merken; True, wenn allein der Haltepunkt von Atlas hielt (dann
    /// fortgesetzt).</summary>
    function Remember(AStop: TAtlasDebugStop): Boolean;
    /// <summary>Halt in einer eingereihten Methode zuordnen und zeigen; False, solange der Stapel noch fehlt.</summary>
    function TryShow: Boolean;
    /// <summary>Stapel des angehaltenen Threads, Rahmen aufgelöst und eigener Code markiert.</summary>
    function StoppedFrames(out AThread: IOTAThread; out AFrames: TAtlasDebugFrames): TAtlasDebugStackRead;
    /// <summary>Halt von Thread AThreadId in der Methode von ASite: Einreihung zuordnen (FShown); True, wenn die
    /// Zuordnung neu ist.</summary>
    function Assign(AThreadId: Cardinal; ASite: Integer): Boolean;
    /// <summary>Neue Zuordnung melden: im Ergebnisfenster, wenn das Fenster Atlas-Aufrufstapel nicht offen ist.
    /// </summary>
    procedure Report;
    /// <summary>Ergänzung des Fensters Atlas-Aufrufstapel (TAtlasIdeDebugCallStack.SetOrigin).</summary>
    procedure AddOrigin(var AStack: TAtlasDebugStackView);
    /// <summary>Zeigt die Herkunft des aktuellen Eintrags als Liste im Ergebnisfenster.</summary>
    procedure Show;
    /// <summary>Öffnet den Rahmen zum Eintrag AItemId der Liste im Editor, wenn er Quelltext hat.</summary>
    procedure Open(const AItemId: string);
    /// <summary>Zeigt den Eintrag der Statusleiste, solange Halte gesetzt sind, sonst entfernt es ihn.</summary>
    procedure UpdateStatus;
    /// <summary>Gemerkte Stapel; beim ersten Zugriff angelegt.</summary>
    function Origins: IAtlasAsyncOrigins;
    /// <summary>Datei AFileName und Zeile ALine, an der AThread steht; False ohne Position.</summary>
    function CurrentPosition(const AThread: IOTAThread; out AFileName: string; out ALine: Integer): Boolean;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ACallStack: TAtlasIdeDebugCallStack;
      ACallStackWindow: TAtlasIdeDebugCallStackWindow; ARunTo: TAtlasIdeRunTo);
    /// <summary>Startet die Herkunft mit der Meldungsausgabe AMessage und der Statusleiste ARegistry.</summary>
    procedure Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
    /// <summary>Beendet die Herkunft: Filter und Empfänger abmelden, Halte entfernen.</summary>
    procedure Release;
    /// <summary>Ist die Herkunft gestartet?</summary>
    function Started: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Status.Registry,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Trace,
  Atlas.IDE.Debugger.Debug.Hosting.AsyncOriginView,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts;

/// <summary>Quelltexte (.pas, .dpr) des Projekts AProjectFile, sonst des aktiven Projekts.</summary>
function ProjectSources(ADebug: TAtlasDebugContext; const AProjectFile: string): TArray<string>;
var
  mProject: IOTAProject;
  mIndex: Integer;
  mFileName: string;
begin
  Result := nil;
  mProject := nil;
  if AProjectFile <> '' then
  begin
    mProject := TAtlasIdeFiles.GroupProject(AProjectFile);
  end;
  if mProject = nil then
  begin
    mProject := GetActiveProject;
  end;
  if mProject = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mProject.GetModuleCount - 1 do
  begin
    mFileName := mProject.GetModule(mIndex).FileName;
    if ADebug.StopLogic.AsyncOrigin.IsSource(mFileName) then
    begin
      Result := Result + [mFileName];
    end;
  end;
end;

{ TAtlasIdeDebugAsyncOrigin.TListener }

constructor TAtlasIdeDebugAsyncOrigin.TListener.Create(AOwner: TAtlasIdeDebugAsyncOrigin);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugAsyncOrigin.TListener.DebugStarted;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Arm);
end;

procedure TAtlasIdeDebugAsyncOrigin.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      FOwner.FRetries := 0;
      FOwner.FTimer.Enabled := not FOwner.TryShow;
    end);
end;

procedure TAtlasIdeDebugAsyncOrigin.TListener.DebugEnded;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Disarm);
end;

{ TAtlasIdeDebugAsyncOrigin.TTicker }

constructor TAtlasIdeDebugAsyncOrigin.TTicker.Create(AOwner: TAtlasIdeDebugAsyncOrigin);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugAsyncOrigin.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if FOwner.TryShow then
      begin
        FOwner.FTimer.Enabled := False;
      end;
    end);
end;

{ TAtlasIdeDebugAsyncOrigin }

constructor TAtlasIdeDebugAsyncOrigin.Create(ADebug: TAtlasDebugContext; ACallStack: TAtlasIdeDebugCallStack;
  ACallStackWindow: TAtlasIdeDebugCallStackWindow; ARunTo: TAtlasIdeRunTo);
begin
  inherited Create;
  FDebug := ADebug;
  FCallStack := ACallStack;
  FCallStackWindow := ACallStackWindow;
  FRunTo := ARunTo;
end;

procedure TAtlasIdeDebugAsyncOrigin.Arm;
var
  mFileName, mText: string;
  mIndex: Integer;
  mBreakpoint: IOTABreakpoint;
begin
  Disarm;
  Origins.MaxPerSite := TAtlasDebuggerSettings.Current.DebugAsyncOriginMaxPerSite;
  for mFileName in ProjectSources(FDebug, FDebug.Session.Launch.Project) do
  begin
    if TAtlasIdeFiles.SourceText(mFileName, mText) then
    begin
      FSites := FSites + FDebug.StopLogic.AsyncOrigin.FindSites(mFileName, mText);
    end;
  end;
  if FSites = nil then
  begin
    FMessage(TAtlasThreadsStrings.Text(TAtlasThreadsTextId.AsyncOriginNoSites));
    Exit;
  end;
  SetLength(FOwnBreak, Length(FSites));
  for mIndex := 0 to High(FSites) do
  begin
    // Haltepunkte zählen Zeilen ab 0.
    mBreakpoint := TAtlasIdeBreakpoints.Add(FSites[mIndex].FileName, FSites[mIndex].Line - 1, cBreakpointGroup);
    FOwnBreak[mIndex] := mBreakpoint <> nil;
    if mBreakpoint <> nil then
    begin
      FBreaks := FBreaks + [mBreakpoint];
    end;
  end;
  FMessage(TAtlasThreadsStrings.Fmt(TAtlasThreadsTextId.AsyncOriginArmed, [Length(FSites)]));
  UpdateStatus;
end;

procedure TAtlasIdeDebugAsyncOrigin.Disarm;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  TAtlasIdeBreakpoints.RemoveAll(FBreaks);
  FSites := nil;
  FOwnBreak := nil;
  if FOrigins <> nil then
  begin
    FOrigins.Clear;
  end;
  FShown := Default(TShown);
  UpdateStatus;
end;

function TAtlasIdeDebugAsyncOrigin.Remember(AStop: TAtlasDebugStop): Boolean;
var
  mThread: IOTAThread;
  mFileName: string;
  mLine, mSite: Integer;
  mFrames: TAtlasDebugFrames;
begin
  Result := False;
  if (FSites = nil) or (AStop <> TAtlasDebugStop.Paused) then
  begin
    Exit;
  end;
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if (mThread = nil) or not CurrentPosition(mThread, mFileName, mLine) then
  begin
    Exit;
  end;
  mSite := FDebug.StopLogic.AsyncOrigin.SiteOnLine(FSites, mFileName, mLine + 1);
  if mSite < 0 then
  begin
    Exit;
  end;
  // Liefert der Debugger den Stapel erst später (LLDB), bleibt die Einreihung ohne Stapel: Warten bremste das
  // Programm an jeder Stelle.
  mFrames := nil;
  if TAtlasIdeDebugSession.ReadStack(mThread, cMaxFrames, mFrames) = TAtlasDebugStackRead.Ready then
  begin
    FDebug.Sources.MarkFrames(mFrames);
  end;
  Origins.Add(mSite, mThread.OSThreadID, 0, mFrames);
  Result := FDebug.StopLogic.AsyncOrigin.ResumesAtSite(FOwnBreak[mSite],
    TAtlasIdeBreakpoints.ForeignAt(mFileName, mLine, cBreakpointGroup), FDebug.Session.AfterStep,
    FRunTo.IsTarget(mFileName, mLine)) and FDebug.Session.Resume;
end;

function TAtlasIdeDebugAsyncOrigin.TryShow: Boolean;
var
  mThread: IOTAThread;
  mFrames: TAtlasDebugFrames;
  mRead: TAtlasDebugStackRead;
  mSite: Integer;
begin
  Result := True;
  mRead := StoppedFrames(mThread, mFrames);
  if mRead = TAtlasDebugStackRead.Wait then
  begin
    Inc(FRetries);
    Result := FRetries > cRetries;
  end
  else if (mRead = TAtlasDebugStackRead.Ready) and (FDebug.StopLogic.AsyncOrigin.OriginFrame(FSites, mFrames,
    mSite) >= 0) and
    Assign(mThread.OSThreadID, mSite) then
  begin
    Report;
  end;
end;

function TAtlasIdeDebugAsyncOrigin.StoppedFrames(out AThread: IOTAThread;
  out AFrames: TAtlasDebugFrames): TAtlasDebugStackRead;
begin
  AFrames := nil;
  AThread := TAtlasIdeDebugSession.StoppedThread;
  if (FSites = nil) or (AThread = nil) then
  begin
    Exit(TAtlasDebugStackRead.None);
  end;
  Result := TAtlasIdeDebugSession.ReadStack(AThread, cAtlasDebugMaxFrames, AFrames);
  if Result = TAtlasDebugStackRead.Ready then
  begin
    FDebug.Sources.MarkFrames(AFrames);
  end;
end;

function TAtlasIdeDebugAsyncOrigin.Assign(AThreadId: Cardinal; ASite: Integer): Boolean;
begin
  // Weitere Halte desselben Threads in derselben Methode (Schritte): Zuordnung bleibt. Das Fenster
  // Atlas-Aufrufstapel und der Zuhörer fragen beim selben Halt beide; wer zuerst fragt, ordnet zu.
  Result := FDebug.StopLogic.AsyncOrigin.Reassigns(FShown.Has, FShown.ThreadId, FShown.Site, AThreadId, ASite);
  if not Result then
  begin
    Exit;
  end;
  FShown := Default(TShown);
  FShown.Has := True;
  FShown.ThreadId := AThreadId;
  FShown.Site := ASite;
  FShown.Found := Origins.Take(ASite, 0, FShown.Entry);
end;

procedure TAtlasIdeDebugAsyncOrigin.Report;
begin
  case FDebug.StopLogic.AsyncOrigin.ReportOf(FShown.Found, FCallStack.Started and
    FCallStackWindow.Visible) of
    TAtlasOriginReport.None:
      FMessage(TAtlasAsyncOriginTexts.NoneText(FDebug, FSites[FShown.Site].Kind));
    TAtlasOriginReport.Title:
      begin
        FDebug.Host.ReleaseResults(cOwner);
        FMessage(TAtlasAsyncOriginTexts.Title(FDebug, FShown.Entry, FSites[FShown.Site].Kind));
      end;
    TAtlasOriginReport.Results:
      Show;
  end;
end;

procedure TAtlasIdeDebugAsyncOrigin.AddOrigin(var AStack: TAtlasDebugStackView);
var
  mThread: IOTAThread;
  mFrame, mSite: Integer;
begin
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if (FSites = nil) or (mThread = nil) then
  begin
    Exit;
  end;
  mFrame := FDebug.StopLogic.AsyncOrigin.OriginFrame(FSites, FDebug.CallStackLogic.StackFrames(AStack), mSite);
  if (mFrame >= 0) and Assign(mThread.OSThreadID, mSite) then
  begin
    Report;
  end;
  if (mFrame >= 0) and FShown.Found then
  begin
    FDebug.CallStackLogic.InsertOrigin(AStack, mFrame, TAtlasAsyncOriginTexts.Title(FDebug, FShown.Entry,
      FSites[mSite].Kind),
      FShown.Entry.Frames);
  end;
end;

procedure TAtlasIdeDebugAsyncOrigin.Show;
var
  mList: TAtlasResultsItemList;
  mGroup: TAtlasResultsItemGroup;
  mItem: TAtlasResultsItem;
  mRows: TArray<string>;
  mFrameIndex: TArray<Integer>;
  mIndex: Integer;
begin
  mList := Default(TAtlasResultsItemList);
  mList.Owner := cOwner;
  mList.Title := TAtlasAsyncOriginTexts.Title(FDebug, FShown.Entry, FSites[FShown.Site].Kind);
  mList.OnOpen := Open;
  mGroup := Default(TAtlasResultsItemGroup);
  mGroup.Caption := mList.Title;
  mRows := TAtlasAsyncOriginTexts.Rows(FDebug, FShown.Entry.Frames, mFrameIndex);
  for mIndex := 0 to High(mRows) do
  begin
    mItem := Default(TAtlasResultsItem);
    mItem.Id := IntToStr(mFrameIndex[mIndex]);
    mItem.Caption := mRows[mIndex];
    mGroup.Items := mGroup.Items + [mItem];
  end;
  mList.Groups := [mGroup];
  FDebug.Host.ShowResults(mList);
  FMessage(mList.Title);
end;

procedure TAtlasIdeDebugAsyncOrigin.Open(const AItemId: string);
var
  mIndex: Integer;
  mFrame: TAtlasDebugFrame;
begin
  mIndex := FDebug.StopLogic.AsyncOrigin.FrameOf(FShown.Found, AItemId, Length(FShown.Entry.Frames));
  if mIndex < 0 then
  begin
    Exit;
  end;
  mFrame := FShown.Entry.Frames[mIndex];
  if mFrame.HasSource then
  begin
    TAtlasIdeNavigation.MarkLine(mFrame.FileName, mFrame.Line - 1);
  end;
end;

procedure TAtlasIdeDebugAsyncOrigin.UpdateStatus;
var
  mLine: TAtlasStatusLine;
begin
  if FRegistry = nil then
  begin
    Exit;
  end;
  if FBreaks = nil then
  begin
    if FStatusRef <> nil then
    begin
      FRegistry.Remove(cStatusId);
    end;
    FStatusRef := nil;
    Exit;
  end;
  if FStatusRef <> nil then
  begin
    FRegistry.Remove(cStatusId);
  end;
  mLine := TAtlasStatusLine.Create(FRegistry, cStatusId, cStatusOrder);
  FStatusRef := mLine;
  FRegistry.Add(FStatusRef);
  // Gelb: Das Anhalten an jeder Aufrufstelle bremst das Programm.
  mLine.Update(TAtlasAsyncOriginTexts.StatusText(Length(FSites)), TAtlasStatusState.Yellow,
    TAtlasThreadsStrings.Fmt(TAtlasThreadsTextId.AsyncOriginArmed, [Length(FSites)]));
end;

function TAtlasIdeDebugAsyncOrigin.CurrentPosition(const AThread: IOTAThread; out AFileName: string;
  out ALine: Integer): Boolean;
var
  mResolved: string;
begin
  Result := TAtlasIdeBreakpoints.Position(AThread, AFileName, ALine);
  // Die IDE nennt oft nur den Dateinamen; die Aufrufstellen tragen den vollen Pfad.
  mResolved := FDebug.Sources.Resolve(AFileName);
  if mResolved <> '' then
  begin
    AFileName := mResolved;
  end;
end;

procedure TAtlasIdeDebugAsyncOrigin.Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
begin
  FMessage := AMessage;
  FRegistry := ARegistry;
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
  FDebug.Session.SetStopFilter(
    function(AStop: TAtlasDebugStop): Boolean
    begin
      Result := Remember(AStop);
    end);
  // F7, F8 und F4 der IDE meldet die Open Tools API nicht; an ihrem Ziel darf das Programm nicht weiterlaufen.
  FDebug.Trace.AddStepHandler(cStepHandler, [Low(TAtlasTraceKind)..High(TAtlasTraceKind)],
    procedure(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin)
    begin
      FDebug.Session.StepStarted;
    end);
  FCallStack.SetOrigin(
    procedure(var AStack: TAtlasDebugStackView)
    begin
      AddOrigin(AStack);
    end);
  FStarted := True;
  // Eingeschaltet während einer Sitzung: gleich beobachten.
  if FDebug.Session.Active then
  begin
    Arm;
  end;
end;

procedure TAtlasIdeDebugAsyncOrigin.Release;
begin
  FStarted := False;
  FDebug.Trace.RemoveHandler(cStepHandler);
  FDebug.Session.SetStopFilter(nil);
  FCallStack.SetOrigin(nil);
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  Disarm;
  FOrigins := nil;
  FRegistry := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FMessage := nil;
  FDebug.Host.ReleaseResults(cOwner);
end;

function TAtlasIdeDebugAsyncOrigin.Origins: IAtlasAsyncOrigins;
begin
  if FOrigins = nil then
  begin
    FOrigins := FDebug.StopLogic.AsyncOrigin.NewOrigins();
  end;
  Result := FOrigins;
end;

function TAtlasIdeDebugAsyncOrigin.Started: Boolean;
begin
  Result := FStarted;
end;

end.
