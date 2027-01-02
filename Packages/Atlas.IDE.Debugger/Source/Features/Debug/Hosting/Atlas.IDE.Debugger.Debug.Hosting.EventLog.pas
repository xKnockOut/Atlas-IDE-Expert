/// <summary>Ereignisprotokoll beim Debuggen in der IDE: Zeilen aus dem Fenster der IDE mitlesen und eigenes Fenster
/// füllen.</summary>
/// <remarks>
/// Ereignisprotokoll beim Debuggen (#580), IDE-Schicht:
/// - Quelle (vorher geprüft): Die Open Tools API meldet Ausgaben von
///   OutputDebugString und Haltepunkt-Meldungen nicht. Atlas liest sie deshalb
///   aus dem Fenster „Ereignisprotokoll“ der IDE mit: Formular, dessen Name
///   oder Klasse „EventLog“ enthält, darin die erste Liste (TCustomListBox bzw.
///   TCustomListView); neue Zeilen holt ein Zeitgeber alle cPollMs. Was Atlas
///   findet (oder nicht), steht einmal je Sitzung im Diagnoseprotokoll.
///   Module und Threads meldet ein IOTAProcessNotifier am Prozess der Sitzung;
///   gleiche Zeilen aus dem Fenster der IDE fallen dann weg.
/// - Start und Ende der Sitzung (TAtlasIdeDebugSession) als Zeile „Prozess“;
///   die Zeit zählt ab dem Start. Der Inhalt bleibt bis „Leeren“.
/// - Logpunkte (#583) und andere Teile schreiben über AddEntry; den Werteverlauf
///   (#2552) meldet OnLogpoint, ShowEntry springt zu einem Treffer.
/// - Logdateien des Startprofils liest TAtlasIdeDebugLogFiles mit (#4002); ihre
///   Zeilen kommen als Art „Log“ dazu. Ein Startverbund sagt vor jedem Programm Bescheid (ProgramLaunching).
/// - Ein verdecktes Fenster füllt sich, sobald es zu sehen ist: Eine Meldung
///   beim Wechsel des Reiters gibt es nicht, also fragt der Zeitgeber weiter.
/// - Gemerkte Filter je Projekt in TAtlasIdeEventLogFilters.
/// - Sprung: Datei mit Zeile über TAtlasIdeDebugSources.Resolve, Unit.Routine
///   über die Arbeitsbereichssymbole des Servers (nur, wenn er läuft), sonst
///   die Ausgabestelle zum Text (TAtlasIdeEventLogSites, #4002).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLog;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogSites,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow,
  Atlas.IDE.Debugger.Debug.Hosting.LogFiles,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFilters,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogMirror;

type
  /// <summary>Dienste von Base für das Ereignisprotokoll (gesetzt von der Komposition).</summary>
  TAtlasEventLogServices = record
    Message: TProc<string>;
    Log: TProc<string>;
    Session: TFunc<TLspSession>;
    /// <summary>Serverbefehl für die Spalte „Stelle“ (#4002).</summary>
    Ask: TAtlasEventLogAsk;
  end;

  TAtlasIdeDebugEventLog = class
  private
    FDebug: TAtlasDebugContext;
    FEventLogWindow: TAtlasIdeDebugEventLogWindow;
    FLogFiles: TAtlasIdeDebugLogFiles;
    FEventLogFilters: TAtlasIdeEventLogFilters;
    FEventLogSites: TAtlasIdeEventLogSites;
    FMirror: TAtlasIdeEventLogMirror;
  public const
    cPollMs = 250;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugEventLog;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugEventLog);
      procedure DebugStarted; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    private
      FOwner: TAtlasIdeDebugEventLog;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugEventLog);
      /// <summary>Zeitgeber: liest neue Zeilen während der Sitzung und aktualisiert das Fenster.</summary>
      procedure Tick(Sender: TObject);
    end;
    /// <summary>Anmeldung bei dem Prozess, dessen Ereignisse das Protokoll zeigt.</summary>
    TWatch = class
    private
      FOwner: TAtlasIdeDebugEventLog;
      FProcess: IOTAProcess;
      FIndex: Integer;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugEventLog);
      /// <summary>Meldet sich vom Prozess ab.</summary>
      destructor Destroy; override;
      /// <summary>Hört auf die Ereignisse des laufenden Prozesses.</summary>
      procedure Start;
      /// <summary>Meldet sich vom beobachteten Prozess ab.</summary>
      procedure Stop;
      /// <summary>Der Prozess ist abgebaut; abmelden geht nicht mehr.</summary>
      procedure Forget;
      /// <summary>Kommen die Ereignisse des Prozesses an?</summary>
      function Active: Boolean;
    end;
  private
    FWatch: TWatch;
    FServices: TAtlasEventLogServices;
    FListener: IAtlasDebugListener;
    FLog: IAtlasEventLog;
    FTimer: TTimer;
    FTicker: TTicker;
    FStartTick: UInt64;
    /// <summary>Seit dem letzten Füllen des Fensters hat sich etwas geändert.</summary>
    FDirty: Boolean;
    /// <summary>debug.eventLog wurde abgeschaltet, während Logdateien liefen; wieder eingeschaltet, liest die Sitzung
    /// weiter.</summary>
    FLogFilesPaused: Boolean;
    FMerger: IAtlasLogpointMerger;
    /// <summary>Liest die neuen Zeilen aus dem Ereignisprotokoll der IDE und ordnet sie ein.</summary>
    procedure Poll;
    /// <summary>Logpunkt-Zeilen zusammenführen; True, wenn die Zeile auf ihren Wert wartet (nicht anfügen).
    /// </summary>
    function MergeLogpoint(var AKind: TAtlasEventKind; var AText: string): Boolean;
    /// <summary>Beginnt die Logdateien der Programme mitzulesen, die in der Sitzung neu sind, und trägt ein, welche das
    /// sind.</summary>
    procedure FollowLogFiles;
    /// <summary>Bearbeitet die Logdateien des Startprofils („Logdatei mitlesen …“).</summary>
    procedure EditLogFiles;
    /// <summary>Aktualisiert das Fenster, wenn sich etwas geändert hat und es zu sehen ist; nach der Sitzung hält der
    /// Zeitgeber an, sobald auch die Logdateien zu Ende gelesen sind und kein verdecktes Fenster mehr wartet.</summary>
    procedure Refresh;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugEventLogFrame);
    /// <summary>Zeigt Protokoll, Farben, gemerkte Filter und die Spalte „Stelle“ in AFrame.</summary>
    procedure FillFrame(AFrame: TAtlasDebugEventLogFrame);
    /// <summary>Springt zur Stelle des Eintrags AEntry: Datei und Zeile oder Methode.</summary>
    procedure OpenEntry(const AEntry: TAtlasEventEntry);
    /// <summary>Speichert das Protokoll nach Rückfrage als Textdatei.</summary>
    procedure SaveToFile;
    /// <summary>Merkt den Filter AText (ARemember) oder vergisst ihn und speichert.</summary>
    procedure ChangeFilter(const AText: string; ARemember: Boolean);
  private
    FOnLogpoint: TProc<TAtlasEventEntry>;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AEventLogWindow: TAtlasIdeDebugEventLogWindow;
      ALogFiles: TAtlasIdeDebugLogFiles; AEventLogFilters: TAtlasIdeEventLogFilters;
      AEventLogSites: TAtlasIdeEventLogSites);
    /// <summary>Jeder neue Logpunkt-Eintrag; setzt der Logpunkt-Verlauf (#2552).</summary>
    property OnLogpoint: TProc<TAtlasEventEntry> read FOnLogpoint write FOnLogpoint;
    /// <summary>Startet das Protokoll mit den Diensten AServices.</summary>
    procedure Start(const AServices: TAtlasEventLogServices);
    /// <summary>Meldet ab, beendet das Mitlesen und gibt das Fenster frei.</summary>
    procedure Release;
    /// <summary>Läuft das Protokoll?</summary>
    function Started: Boolean;
    /// <summary>Wendet die Einstellungen an; abgeschaltet, verbirgt es das Fenster und liest keine Logdateien mehr.
    /// </summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>Zeigt das Fenster und verdrahtet es.</summary>
    procedure ShowWindow;
    /// <summary>Eintrag anfügen (Logpunkte #583 und andere); ohne laufendes Teil nichts.</summary>
    procedure AddEntry(AKind: TAtlasEventKind; const AThread, AText: string);
    /// <summary>Fenster zeigen und den Eintrag mit Zeit AElapsedMs und Text AText wählen (Logpunkt-Verlauf #2552);
    /// False, wenn der Filter ihn ausblendet oder es ihn nicht mehr gibt.</summary>
    function ShowEntry(AElapsedMs: Int64; const AText: string): Boolean;
    /// <summary>Ein Startverbund startet das Projekt AProject gleich mit Debugger und dem Startprofil AProfile ('' =
    /// Startoptionen des Projekts): Seine Logdateien liest das Protokoll mit, auch neben schon laufenden
    /// Programmen.</summary>
    procedure ProgramLaunching(const AProject, AProfile: string);
    /// <summary>Der Startverbund startet nichts mehr.</summary>
    procedure LaunchingDone;
    /// <summary>Die letzten AMax Zeilen (Debug-Notiz #582); ohne laufendes Teil leer.</summary>
    function LastLines(AMax: Integer): TArray<string>;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Winapi.Windows,
  System.IOUtils,
  Vcl.Dialogs,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts;

const
  cSymbolTimeoutMs = 1500;

type
  /// <summary>Module und Threads des Prozesses der Sitzung.</summary>
  TProcessWatch = class(TNotifierObject, IOTAProcessNotifier)
  private
    FOwner: TAtlasIdeDebugEventLog;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeDebugEventLog);
    procedure ThreadCreated(const Thread: IOTAThread);
    procedure ThreadDestroyed(const Thread: IOTAThread);
    procedure ProcessModuleCreated(const ProcessModule: IOTAProcessModule);
    procedure ProcessModuleDestroyed(const ProcessModule: IOTAProcessModule);
    procedure Destroyed;
  end;

function ThreadText(const AThread: IOTAThread): string;
begin
  Result := '';
  if AThread <> nil then
  begin
    Result := IntToStr(AThread.OSThreadID);
  end;
end;

{ TProcessWatch }

constructor TProcessWatch.Create(AOwner: TAtlasIdeDebugEventLog);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TProcessWatch.ThreadCreated(const Thread: IOTAThread);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      FOwner.AddEntry(TAtlasEventKind.Thread, ThreadText(Thread),
        TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogThreadStarted));
    end);
end;

procedure TProcessWatch.ThreadDestroyed(const Thread: IOTAThread);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      FOwner.AddEntry(TAtlasEventKind.Thread, ThreadText(Thread),
        TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogThreadEnded));
    end);
end;

procedure TProcessWatch.ProcessModuleCreated(const ProcessModule: IOTAProcessModule);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      FOwner.AddEntry(TAtlasEventKind.Module, '',
        TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogModuleLoaded, [ProcessModule.GetModuleFileName]));
    end);
end;

procedure TProcessWatch.ProcessModuleDestroyed(const ProcessModule: IOTAProcessModule);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      FOwner.AddEntry(TAtlasEventKind.Module, '',
        TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogModuleUnloaded, [ProcessModule.GetModuleFileName]));
    end);
end;

procedure TProcessWatch.Destroyed;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if FOwner.FWatch <> nil then
      begin
        FOwner.FWatch.Forget;
      end;
    end);
end;

{ TAtlasIdeDebugEventLog }

constructor TAtlasIdeDebugEventLog.Create(ADebug: TAtlasDebugContext; AEventLogWindow: TAtlasIdeDebugEventLogWindow;
  ALogFiles: TAtlasIdeDebugLogFiles; AEventLogFilters: TAtlasIdeEventLogFilters;
  AEventLogSites: TAtlasIdeEventLogSites);
begin
  inherited Create;
  FDebug := ADebug;
  FEventLogWindow := AEventLogWindow;
  FLogFiles := ALogFiles;
  FEventLogFilters := AEventLogFilters;
  FEventLogSites := AEventLogSites;
end;

{ TAtlasIdeDebugEventLog.TWatch }

constructor TAtlasIdeDebugEventLog.TWatch.Create(AOwner: TAtlasIdeDebugEventLog);
begin
  inherited Create;
  FOwner := AOwner;
  FIndex := -1;
end;

destructor TAtlasIdeDebugEventLog.TWatch.Destroy;
begin
  Stop;
  inherited Destroy;
end;

procedure TAtlasIdeDebugEventLog.TWatch.Start;
begin
  Stop;
  FProcess := TAtlasIdeDebugSession.Process;
  if FProcess <> nil then
  begin
    FIndex := FProcess.AddNotifier(TProcessWatch.Create(FOwner));
  end;
end;

procedure TAtlasIdeDebugEventLog.TWatch.Stop;
begin
  if Active then
  begin
    FProcess.RemoveNotifier(FIndex);
  end;
  Forget;
end;

procedure TAtlasIdeDebugEventLog.TWatch.Forget;
begin
  FIndex := -1;
  FProcess := nil;
end;

function TAtlasIdeDebugEventLog.TWatch.Active: Boolean;
begin
  Result := (FProcess <> nil) and (FIndex >= 0);
end;

{ TAtlasIdeDebugEventLog.TListener }

constructor TAtlasIdeDebugEventLog.TListener.Create(AOwner: TAtlasIdeDebugEventLog);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugEventLog.TListener.DebugStarted;
begin
  FOwner.FStartTick := GetTickCount64;
  // Seit der letzten Sitzung kann sich der Quelltext geändert haben (#4002).
  FOwner.FEventLogSites.Clear;
  FOwner.AddEntry(TAtlasEventKind.Process, '',
    TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogSessionStarted,
    [ExtractFileName(FOwner.FDebug.Session.Launch.Project)]));
  FOwner.FWatch.Start;
  // Nur Zeilen ab jetzt; was das Fenster der IDE davor hatte, gehört zu früheren Läufen.
  FOwner.FMirror.StartSession(FOwner.FServices.Log);
  FOwner.FTimer.Enabled := True;
  FOwner.FLogFiles.StartSession;
  // Zuletzt: Scheitert es (Profildatei, Makros), läuft das übrige Protokoll trotzdem.
  FOwner.FollowLogFiles;
end;

procedure TAtlasIdeDebugEventLog.TListener.DebugEnded;
begin
  FOwner.Poll;
  FOwner.FLogFiles.EndSession;
  FOwner.FWatch.Stop;
  FOwner.AddEntry(TAtlasEventKind.Process, '',
    TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogSessionEnded));
end;

{ TAtlasIdeDebugEventLog.TTicker }

constructor TAtlasIdeDebugEventLog.TTicker.Create(AOwner: TAtlasIdeDebugEventLog);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugEventLog.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    var
      mLine: string;
    begin
      if FOwner.FDebug.Session.Active then
      begin
        FOwner.Poll;
      end;
      // Neue Zeilen der mitgelesenen Logdateien.
      for mLine in FOwner.FLogFiles.NewLines do
      begin
        FOwner.AddEntry(TAtlasEventKind.Log, '', mLine);
      end;
      FOwner.Refresh;
    end);
end;

{ TAtlasIdeDebugEventLog }

procedure TAtlasIdeDebugEventLog.Poll;
var
  mLine, mText, mThread: string;
  mKind: TAtlasEventKind;
begin
  if FMirror = nil then
  begin
    Exit;
  end;
  for mLine in FMirror.NewLines do
  begin
    mKind := FDebug.StopLogic.EventLog.EventClassify(mLine, mText, mThread);
    // Module, Threads und Prozess meldet der Notifier; aus dem Fenster nur, wenn er fehlt.
    if FDebug.StopLogic.EventLog.EventSkipFromWindow(FWatch.Active, mKind) then
    begin
      Continue;
    end;
    if not MergeLogpoint(mKind, mText) then
    begin
      AddEntry(mKind, mThread, mText);
    end;
  end;
end;

function TAtlasIdeDebugEventLog.MergeLogpoint(var AKind: TAtlasEventKind; var AText: string): Boolean;
var
  mPrefix, mOutput: string;
begin
  Result := False;
  if not TAtlasDebuggerSettings.Current.DebugLogpoints then
  begin
    Exit;
  end;
  mPrefix := TAtlasDebuggerSettings.Current.DebugLogpointPrefix;
  if FDebug.StopLogic.EventLog.EventNeedsMerger(FMerger, mPrefix) then
  begin
    FMerger := FDebug.BreakpointLogic.Logpoint.NewMerger(mPrefix);
  end;
  case FDebug.StopLogic.EventLog.EventLogpointStep(FMerger, AKind, AText, mOutput) of
    TAtlasLogpointStep.Merged:
      begin
        AKind := TAtlasEventKind.Logpoint;
        AText := mOutput;
      end;
    TAtlasLogpointStep.Drop:
      Result := True;
    TAtlasLogpointStep.Keep:
      Result := False;
  end;
end;

procedure TAtlasIdeDebugEventLog.Refresh;
var
  mFrame: TAtlasDebugEventLogFrame;
  mStep: TAtlasEventLogRefresh;
begin
  mFrame := FEventLogWindow.ExistingFrame;
  // Abgeschaltet wartet kein Fenster; beim Einschalten füllt ApplySettings.
  mStep := FDebug.StopLogic.EventLog.EventRefreshStep(FDirty,
    (mFrame <> nil) and TAtlasDebuggerSettings.Current.DebugEventLog, FEventLogWindow.Visible,
    FDebug.Session.Active or FLogFiles.Busy);
  if mStep = TAtlasEventLogRefresh.Fill then
  begin
    FillFrame(mFrame);
  end;
  if FTimer <> nil then
  begin
    FTimer.Enabled := mStep <> TAtlasEventLogRefresh.Stop;
  end;
end;

procedure TAtlasIdeDebugEventLog.FillFrame(AFrame: TAtlasDebugEventLogFrame);
begin
  FDirty := False;
  AFrame.ShowSites(FEventLogSites.Enabled);
  AFrame.SetLog(FLog, FDebug.StopLogic.EventLog.EventColorsParse(TAtlasDebuggerSettings.Current.DebugEventLogColors),
    FEventLogFilters.Items);
end;

procedure TAtlasIdeDebugEventLog.WireFrame(AFrame: TAtlasDebugEventLogFrame);
var
  mEvents: TAtlasEventLogEvents;
begin
  mEvents := Default(TAtlasEventLogEvents);
  mEvents.Open :=
    procedure(AEntry: TAtlasEventEntry)
    begin
      OpenEntry(AEntry);
    end;
  mEvents.Save :=
    procedure
    begin
      SaveToFile;
    end;
  mEvents.Clear :=
    procedure
    begin
      FLog.Clear;
      FEventLogSites.Clear;
      FDirty := True;
      Refresh;
    end;
  mEvents.RememberFilter :=
    procedure(AText: string)
    begin
      ChangeFilter(AText, True);
    end;
  mEvents.ForgetFilter :=
    procedure(AText: string)
    begin
      ChangeFilter(AText, False);
    end;
  mEvents.SiteText :=
    function(AEntry: TAtlasEventEntry): string
    begin
      Result := FEventLogSites.CellText(AEntry);
    end;
  mEvents.EditLogFiles :=
    procedure
    begin
      EditLogFiles;
    end;
  AFrame.Events := mEvents;
end;

procedure TAtlasIdeDebugEventLog.SaveToFile;
var
  mDialog: TSaveDialog;
begin
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.Filter := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogFileTypes);
    mDialog.DefaultExt := 'txt';
    mDialog.FileName := FDebug.StopLogic.EventLog.EventSaveName(FDebug.CurrentProject.FileName);
    mDialog.Options := mDialog.Options + [ofOverwritePrompt];
    if not mDialog.Execute then
    begin
      Exit;
    end;
    TFile.WriteAllText(mDialog.FileName, FLog.ToText, TEncoding.UTF8);
    if Assigned(FServices.Message) then
    begin
      FServices.Message(TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogSaved, [mDialog.FileName]));
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasIdeDebugEventLog.ChangeFilter(const AText: string; ARemember: Boolean);
var
  mFrame: TAtlasDebugEventLogFrame;
begin
  FEventLogFilters.Change(AText, ARemember);
  mFrame := FEventLogWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    FillFrame(mFrame);
  end;
end;

procedure TAtlasIdeDebugEventLog.FollowLogFiles;
var
  mText: string;
begin
  // Ohne Fenster „Ereignisprotokoll“ (debug.eventLog) liest auch niemand Logdateien.
  if not TAtlasDebuggerSettings.Current.DebugEventLog then
  begin
    Exit;
  end;
  for mText in FLogFiles.FollowNew do
  begin
    AddEntry(TAtlasEventKind.Process, '', mText);
  end;
end;

procedure TAtlasIdeDebugEventLog.EditLogFiles;
begin
  // Während einer Sitzung gilt die neue Liste sofort.
  if FLogFiles.Edit(FServices.Message) and FDebug.Session.Active then
  begin
    FLogFiles.Restart;
    FollowLogFiles;
  end;
end;

procedure TAtlasIdeDebugEventLog.Start(const AServices: TAtlasEventLogServices);
begin
  FServices := AServices;
  if FLog = nil then
  begin
    FLog := FDebug.StopLogic.EventLog.NewEventLog();
  end;
  FEventLogFilters.Start;
  if FMirror = nil then
  begin
    FMirror := TAtlasIdeEventLogMirror.Create(FDebug, nil);
  end;
  if FTicker = nil then
  begin
    FTicker := TTicker.Create(Self);
  end;
  if FWatch = nil then
  begin
    FWatch := TWatch.Create(Self);
  end;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Interval := cPollMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  FTimer.Enabled := FDebug.Session.Active;
  if FDebug.Session.Active then
  begin
    // Mitten in einer Sitzung eingeschaltet: Ihr Start kam hier nicht an.
    FLogFiles.StartSession;
  end;
  FEventLogSites.Start(FServices.Ask, FServices.Message);
  FEventLogWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugEventLogFrame)
    begin
      WireFrame(AFrame);
      // Der Frame ist leer, auch einer, den die IDE mit dem Desktop anlegt: Der nächste Takt füllt ihn.
      FDirty := True;
      FTimer.Enabled := True;
    end;
  FEventLogWindow.Prepare;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugEventLog.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FreeAndNil(FWatch);
  FEventLogWindow.Release;
  FEventLogSites.Release;
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FreeAndNil(FMirror);
  FLogFiles.Release;
  FEventLogFilters.Release;
  FLog := nil;
  FMerger := nil;
  FLogFilesPaused := False;
  FServices := Default(TAtlasEventLogServices);
end;

function TAtlasIdeDebugEventLog.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugEventLog.ApplySettings;
begin
  if not Started then
  begin
    Exit;
  end;
  if not TAtlasDebuggerSettings.Current.DebugEventLog then
  begin
    FEventLogWindow.Hide;
    FLogFilesPaused := FLogFilesPaused or FLogFiles.Busy;
    FLogFiles.EndSession;
    Exit;
  end;
  FEventLogSites.ApplySettings;
  // debug.eventLogColors oder debug.eventLog.findOutputSite geändert: neu zeichnen.
  FDirty := True;
  Refresh;
  if FDebug.Session.Active then
  begin
    if FLogFilesPaused then
    begin
      FLogFiles.Restart;
    end;
    // Auch ohne Pause: War debug.eventLog beim Start der Sitzung aus, liest noch niemand ihre Logdateien. Was schon
    // gelesen wird, beginnt dabei nicht von vorn. Zuletzt und gesichert wie in DebugStarted: Scheitert es
    // (Profildatei, Makros), gelten die übrigen Einstellungen trotzdem.
    TAtlasGuard.Run(TAtlasFeature.Debugger, FollowLogFiles);
  end;
  FLogFilesPaused := False;
end;

procedure TAtlasIdeDebugEventLog.ThemeChanged;
begin
  FEventLogWindow.ApplyTheme;
end;

procedure TAtlasIdeDebugEventLog.ShowWindow;
var
  mFrame: TAtlasDebugEventLogFrame;
begin
  if not Started then
  begin
    Exit;
  end;
  mFrame := FEventLogWindow.Show;
  if mFrame <> nil then
  begin
    WireFrame(mFrame);
    FillFrame(mFrame);
  end;
end;

/// <summary>Symbol, dessen Name und Container zu ASymbol ("Unit.Routine", "Klasse.Methode") passen.</summary>
function TryFindSymbol(ADebug: TAtlasDebugContext; const ASession: TLspSession; const ASymbol: string;
  out AFound: TAtlasSymbol): Boolean;
var
  mSymbols: TArray<TAtlasSymbol>;
begin
  Result := False;
  AFound := Default(TAtlasSymbol);
  try
    mSymbols := ASession.WorkspaceSymbols(ADebug.StopLogic.EventLog.EventSymbolName(ASymbol), cSymbolTimeoutMs);
  except
    on ELspClientError do
      Exit;
  end;
  Result := ADebug.StopLogic.EventLog.EventFindSymbol(mSymbols, ASymbol, AFound);
end;

/// <summary>Springt zu AJump: Datei und Zeile bzw. Symbol über ASession (nil = Server läuft nicht); False, wenn es das
/// Ziel nicht gibt.</summary>
function TryOpenTarget(ADebug: TAtlasDebugContext; const AJump: TAtlasEventJump; const ASession: TLspSession): Boolean;
var
  mPath: string;
  mSymbol: TAtlasSymbol;
begin
  Result := False;
  case AJump.Kind of
    TAtlasEventJumpKind.FileLine:
      begin
        mPath := ADebug.Sources.Resolve(AJump.FileName.Replace('/', PathDelim));
        Result := mPath <> '';
        if Result then
        begin
          TAtlasIdeNavigation.GoToLocation(mPath, AJump.Line - 1, 0);
        end;
      end;
    TAtlasEventJumpKind.Symbol:
      begin
        Result := (ASession <> nil) and TryFindSymbol(ADebug, ASession, AJump.Symbol, mSymbol);
        if Result then
        begin
          TAtlasIdeNavigation.GoToLocation(mSymbol.FileName, mSymbol.Line, mSymbol.Character);
        end;
      end;
    TAtlasEventJumpKind.None:
      Result := False;
  end;
end;

{ TAtlasIdeDebugEventLog }

procedure TAtlasIdeDebugEventLog.OpenEntry(const AEntry: TAtlasEventEntry);
var
  mJump: TAtlasEventJump;
  mSession: TLspSession;
begin
  mJump := FDebug.StopLogic.EventLog.EventJumpFind(AEntry.Text);
  // „Datei.pas(123)“ nennt die Stelle selbst; „Unit.Routine“ im Text ist nur eine Vermutung.
  if (mJump.Kind = TAtlasEventJumpKind.Symbol) and FEventLogSites.Shown(AEntry) then
  begin
    FEventLogSites.Open(AEntry);
    Exit;
  end;
  mSession := nil;
  if (mJump.Kind = TAtlasEventJumpKind.Symbol) and Assigned(FServices.Session) then
  begin
    mSession := FServices.Session();
  end;
  if TryOpenTarget(FDebug, mJump, mSession) then
  begin
    Exit;
  end;
  if (mJump.Kind <> TAtlasEventJumpKind.FileLine) and FEventLogSites.CanOpen(AEntry) then
  begin
    FEventLogSites.Open(AEntry);
  end
  else if (mJump.Kind <> TAtlasEventJumpKind.None) and Assigned(FServices.Message) then
  begin
    FServices.Message(TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogNotFound,
      [mJump.FileName + mJump.Symbol]));
  end;
end;

procedure TAtlasIdeDebugEventLog.AddEntry(AKind: TAtlasEventKind; const AThread, AText: string);
var
  mEntry: TAtlasEventEntry;
begin
  if FLog = nil then
  begin
    Exit;
  end;
  mEntry := TAtlasEventEntry.Create(FDebug.StopLogic.EventLog.EventElapsed(FStartTick, GetTickCount64), AKind,
    AThread, AText);
  FLog.Add(mEntry);
  if (AKind = TAtlasEventKind.Logpoint) and Assigned(OnLogpoint) then
  begin
    OnLogpoint(mEntry);
  end;
  FDirty := True;
  if (FTimer <> nil) and not FTimer.Enabled then
  begin
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeDebugEventLog.ProgramLaunching(const AProject, AProfile: string);
begin
  if not Started then
  begin
    Exit;
  end;
  FLogFiles.Announce(AProject, AProfile);
  // Ohne Sitzung liest DebugStarted die Dateien aller angekündigten Programme.
  if FDebug.Session.Active then
  begin
    // Gesichert: Scheitert es (Profildatei, Makros), startet das Programm trotzdem.
    TAtlasGuard.Run(TAtlasFeature.Debugger, FollowLogFiles);
  end;
end;

procedure TAtlasIdeDebugEventLog.LaunchingDone;
begin
  FLogFiles.Withdraw;
end;

function TAtlasIdeDebugEventLog.ShowEntry(AElapsedMs: Int64; const AText: string): Boolean;
var
  mFrame: TAtlasDebugEventLogFrame;
begin
  Result := False;
  if not Started then
  begin
    Exit;
  end;
  ShowWindow;
  mFrame := FEventLogWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    Result := mFrame.SelectEntry(AElapsedMs, AText);
  end;
end;

function TAtlasIdeDebugEventLog.LastLines(AMax: Integer): TArray<string>;
begin
  Result := nil;
  if FLog <> nil then
  begin
    Result := FLog.LastLines(AMax);
  end;
end;

end.
