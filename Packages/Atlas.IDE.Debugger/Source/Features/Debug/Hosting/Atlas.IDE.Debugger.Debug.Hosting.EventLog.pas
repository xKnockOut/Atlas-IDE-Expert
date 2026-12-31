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
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogSites,
  Atlas.IDE.Debugger.Debug.Contract.EventLog;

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
  public const
    cPollMs = 250;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStarted; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    public
      /// <summary>Zeitgeber: liest neue Zeilen während der Sitzung und aktualisiert das Fenster.</summary>
      procedure Tick(Sender: TObject);
    end;
  private class var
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
    class procedure Poll; static;
    /// <summary>Logpunkt-Zeilen zusammenführen; True, wenn die Zeile auf ihren Wert wartet (nicht anfügen).
    /// </summary>
    class function MergeLogpoint(var AKind: TAtlasEventKind; var AText: string): Boolean; static;
    /// <summary>Trägt neue Zeilen der mitgelesenen Logdateien ein.</summary>
    class procedure PollLogFiles; static;
    /// <summary>Beginnt die Logdateien der Programme mitzulesen, die in der Sitzung neu sind, und trägt ein, welche das
    /// sind.</summary>
    class procedure FollowLogFiles; static;
    /// <summary>Bearbeitet die Logdateien des Startprofils („Logdatei mitlesen …“).</summary>
    class procedure EditLogFiles; static;
    /// <summary>Aktualisiert das Fenster, wenn sich etwas geändert hat und es zu sehen ist; nach der Sitzung hält der
    /// Zeitgeber an, sobald auch die Logdateien zu Ende gelesen sind und kein verdecktes Fenster mehr wartet.</summary>
    class procedure Refresh; static;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    class procedure WireFrame(AFrame: TAtlasDebugEventLogFrame); static;
    /// <summary>Zeigt Protokoll, Farben, gemerkte Filter und die Spalte „Stelle“ in AFrame.</summary>
    class procedure FillFrame(AFrame: TAtlasDebugEventLogFrame); static;
    /// <summary>Springt zur Stelle des Eintrags AEntry: Datei und Zeile oder Methode.</summary>
    class procedure OpenEntry(const AEntry: TAtlasEventEntry); static;
    /// <summary>Speichert das Protokoll nach Rückfrage als Textdatei.</summary>
    class procedure SaveToFile; static;
    /// <summary>Merkt den Filter AText (ARemember) oder vergisst ihn und speichert.</summary>
    class procedure ChangeFilter(const AText: string; ARemember: Boolean); static;
  public class var
    /// <summary>Jeder neue Logpunkt-Eintrag; setzt der Logpunkt-Verlauf (#2552).</summary>
    OnLogpoint: TProc<TAtlasEventEntry>;
  public
    /// <summary>Startet das Protokoll mit den Diensten AServices.</summary>
    class procedure Start(const AServices: TAtlasEventLogServices); static;
    /// <summary>Meldet ab, beendet das Mitlesen und gibt das Fenster frei.</summary>
    class procedure Release; static;
    /// <summary>Halt im Prozess AProcess: entfernt die Halte und zeigt die Leiste, wenn er an einer der Stellen
    /// steht.</summary>
    class function Started: Boolean; static;
    /// <summary>Wendet die Einstellungen an; abgeschaltet, verbirgt es das Fenster und liest keine Logdateien mehr.
    /// </summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Zeigt das Fenster und verdrahtet es.</summary>
    class procedure ShowWindow; static;
    /// <summary>Eintrag anfügen (Logpunkte #583 und andere); ohne laufendes Teil nichts.</summary>
    class procedure AddEntry(AKind: TAtlasEventKind; const AThread, AText: string); static;
    /// <summary>Fenster zeigen und den Eintrag mit Zeit AElapsedMs und Text AText wählen (Logpunkt-Verlauf #2552);
    /// False, wenn der Filter ihn ausblendet oder es ihn nicht mehr gibt.</summary>
    class function ShowEntry(AElapsedMs: Int64; const AText: string): Boolean; static;
    /// <summary>Ein Startverbund startet das Projekt AProject gleich mit Debugger und dem Startprofil AProfile ('' =
    /// Startoptionen des Projekts): Seine Logdateien liest das Protokoll mit, auch neben schon laufenden
    /// Programmen.</summary>
    class procedure ProgramLaunching(const AProject, AProfile: string); static;
    /// <summary>Der Startverbund startet nichts mehr.</summary>
    class procedure LaunchingDone; static;
    /// <summary>Die letzten AMax Zeilen (Debug-Notiz #582); ohne laufendes Teil leer.</summary>
    class function LastLines(AMax: Integer): TArray<string>; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Winapi.Windows,
  System.IOUtils,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateStore,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFilters,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogMirror,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow,
  Atlas.IDE.Debugger.Debug.Hosting.LogFiles,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts;

const
  cSymbolTimeoutMs = 1500;

type
  /// <summary>Module und Threads des Prozesses der Sitzung.</summary>
  TProcessWatch = class(TNotifierObject, IOTAProcessNotifier)
  public
    procedure ThreadCreated(const Thread: IOTAThread);
    procedure ThreadDestroyed(const Thread: IOTAThread);
    procedure ProcessModuleCreated(const ProcessModule: IOTAProcessModule);
    procedure ProcessModuleDestroyed(const ProcessModule: IOTAProcessModule);
    procedure Destroyed;
  end;

var
  GWatchProcess: IOTAProcess;
  GWatchIndex: Integer = -1;
  GMirror: TAtlasIdeEventLogMirror;

function ThreadText(const AThread: IOTAThread): string;
begin
  Result := '';
  if AThread <> nil then
  begin
    Result := IntToStr(AThread.OSThreadID);
  end;
end;

{ TProcessWatch }

procedure TProcessWatch.ThreadCreated(const Thread: IOTAThread);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      TAtlasIdeDebugEventLog.AddEntry(TAtlasEventKind.Thread, ThreadText(Thread),
        TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogThreadStarted));
    end);
end;

procedure TProcessWatch.ThreadDestroyed(const Thread: IOTAThread);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      TAtlasIdeDebugEventLog.AddEntry(TAtlasEventKind.Thread, ThreadText(Thread),
        TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogThreadEnded));
    end);
end;

procedure TProcessWatch.ProcessModuleCreated(const ProcessModule: IOTAProcessModule);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      TAtlasIdeDebugEventLog.AddEntry(TAtlasEventKind.Module, '',
        TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogModuleLoaded, [ProcessModule.GetModuleFileName]));
    end);
end;

procedure TProcessWatch.ProcessModuleDestroyed(const ProcessModule: IOTAProcessModule);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      TAtlasIdeDebugEventLog.AddEntry(TAtlasEventKind.Module, '',
        TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogModuleUnloaded, [ProcessModule.GetModuleFileName]));
    end);
end;

procedure TProcessWatch.Destroyed;
begin
  // Der Prozess ist abgebaut; abmelden geht nicht mehr.
  GWatchIndex := -1;
  GWatchProcess := nil;
end;

procedure Unwatch;
begin
  if (GWatchProcess <> nil) and (GWatchIndex >= 0) then
  begin
    GWatchProcess.RemoveNotifier(GWatchIndex);
  end;
  GWatchIndex := -1;
  GWatchProcess := nil;
end;

procedure Watch;
begin
  Unwatch;
  GWatchProcess := TAtlasIdeDebugSession.Process;
  if GWatchProcess <> nil then
  begin
    GWatchIndex := GWatchProcess.AddNotifier(TProcessWatch.Create);
  end;
end;

{ TAtlasIdeDebugEventLog.TListener }

procedure TAtlasIdeDebugEventLog.TListener.DebugStarted;
begin
  TAtlasIdeDebugEventLog.FStartTick := GetTickCount64;
  // Seit der letzten Sitzung kann sich der Quelltext geändert haben (#4002).
  TAtlasIdeEventLogSites.Clear;
  TAtlasIdeDebugEventLog.AddEntry(TAtlasEventKind.Process, '',
    TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogSessionStarted,
    [ExtractFileName(TAtlasIdeDebugSession.LaunchProject)]));
  Watch;
  // Nur Zeilen ab jetzt; was das Fenster der IDE davor hatte, gehört zu früheren Läufen.
  GMirror.StartSession(TAtlasIdeDebugEventLog.FServices.Log);
  TAtlasIdeDebugEventLog.FTimer.Enabled := True;
  TAtlasIdeDebugLogFiles.StartSession;
  // Zuletzt: Scheitert es (Profildatei, Makros), läuft das übrige Protokoll trotzdem.
  TAtlasIdeDebugEventLog.FollowLogFiles;
end;

procedure TAtlasIdeDebugEventLog.TListener.DebugEnded;
begin
  TAtlasIdeDebugEventLog.Poll;
  TAtlasIdeDebugLogFiles.EndSession;
  Unwatch;
  TAtlasIdeDebugEventLog.AddEntry(TAtlasEventKind.Process, '',
    TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogSessionEnded));
end;

{ TAtlasIdeDebugEventLog.TTicker }

procedure TAtlasIdeDebugEventLog.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if TAtlasIdeDebugSession.Active then
      begin
        TAtlasIdeDebugEventLog.Poll;
      end;
      TAtlasIdeDebugEventLog.PollLogFiles;
      TAtlasIdeDebugEventLog.Refresh;
    end);
end;

{ TAtlasIdeDebugEventLog }

class procedure TAtlasIdeDebugEventLog.Poll;
var
  mLine, mText, mThread: string;
  mKind: TAtlasEventKind;
begin
  if GMirror = nil then
  begin
    Exit;
  end;
  for mLine in GMirror.NewLines do
  begin
    mKind := TAtlasDebugEventLogSlot.Get.EventClassify(mLine, mText, mThread);
    // Module, Threads und Prozess meldet der Notifier; aus dem Fenster nur, wenn er fehlt.
    if TAtlasDebugEventLogSlot.Get.EventSkipFromWindow(GWatchIndex >= 0, mKind) then
    begin
      Continue;
    end;
    if not MergeLogpoint(mKind, mText) then
    begin
      AddEntry(mKind, mThread, mText);
    end;
  end;
end;

class procedure TAtlasIdeDebugEventLog.PollLogFiles;
var
  mLine: string;
begin
  for mLine in TAtlasIdeDebugLogFiles.NewLines do
  begin
    AddEntry(TAtlasEventKind.Log, '', mLine);
  end;
end;

class function TAtlasIdeDebugEventLog.MergeLogpoint(var AKind: TAtlasEventKind; var AText: string): Boolean;
var
  mPrefix, mOutput: string;
begin
  Result := False;
  if not TAtlasDebuggerSettings.Current.DebugLogpoints then
  begin
    Exit;
  end;
  mPrefix := TAtlasDebuggerSettings.Current.DebugLogpointPrefix;
  if TAtlasDebugEventLogSlot.Get.EventNeedsMerger(FMerger, mPrefix) then
  begin
    FMerger := TAtlasDebugLogpointSlot.Get.NewMerger(mPrefix);
  end;
  case TAtlasDebugEventLogSlot.Get.EventLogpointStep(FMerger, AKind, AText, mOutput) of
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

class procedure TAtlasIdeDebugEventLog.Refresh;
var
  mFrame: TAtlasDebugEventLogFrame;
  mStep: TAtlasEventLogRefresh;
begin
  mFrame := TAtlasIdeDebugEventLogWindow.ExistingFrame;
  // Abgeschaltet wartet kein Fenster; beim Einschalten füllt ApplySettings.
  mStep := TAtlasDebugEventLogSlot.Get.EventRefreshStep(FDirty,
    (mFrame <> nil) and TAtlasDebuggerSettings.Current.DebugEventLog, TAtlasIdeDebugEventLogWindow.Visible,
    TAtlasIdeDebugSession.Active or TAtlasIdeDebugLogFiles.Busy);
  if mStep = TAtlasEventLogRefresh.Fill then
  begin
    FillFrame(mFrame);
  end;
  if FTimer <> nil then
  begin
    FTimer.Enabled := mStep <> TAtlasEventLogRefresh.Stop;
  end;
end;

class procedure TAtlasIdeDebugEventLog.FillFrame(AFrame: TAtlasDebugEventLogFrame);
begin
  FDirty := False;
  AFrame.ShowSites(TAtlasIdeEventLogSites.Enabled);
  AFrame.SetLog(FLog, TAtlasDebugEventLogSlot.Get.EventColorsParse(TAtlasDebuggerSettings.Current.DebugEventLogColors),
    TAtlasIdeEventLogFilters.Items);
end;

class procedure TAtlasIdeDebugEventLog.WireFrame(AFrame: TAtlasDebugEventLogFrame);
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
      TAtlasIdeEventLogSites.Clear;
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
      Result := TAtlasIdeEventLogSites.CellText(AEntry);
    end;
  mEvents.EditLogFiles :=
    procedure
    begin
      EditLogFiles;
    end;
  AFrame.Events := mEvents;
end;

class procedure TAtlasIdeDebugEventLog.SaveToFile;
var
  mDialog: TSaveDialog;
begin
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.Filter := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogFileTypes);
    mDialog.DefaultExt := 'txt';
    mDialog.FileName := TAtlasDebugEventLogSlot.Get.EventSaveName(TAtlasIdeEvaluateStore.CurrentProject);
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

class procedure TAtlasIdeDebugEventLog.ChangeFilter(const AText: string; ARemember: Boolean);
var
  mFrame: TAtlasDebugEventLogFrame;
begin
  TAtlasIdeEventLogFilters.Change(AText, ARemember);
  mFrame := TAtlasIdeDebugEventLogWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    FillFrame(mFrame);
  end;
end;

class procedure TAtlasIdeDebugEventLog.FollowLogFiles;
var
  mText: string;
begin
  // Ohne Fenster „Ereignisprotokoll“ (debug.eventLog) liest auch niemand Logdateien.
  if not TAtlasDebuggerSettings.Current.DebugEventLog then
  begin
    Exit;
  end;
  for mText in TAtlasIdeDebugLogFiles.FollowNew do
  begin
    AddEntry(TAtlasEventKind.Process, '', mText);
  end;
end;

class procedure TAtlasIdeDebugEventLog.EditLogFiles;
begin
  // Während einer Sitzung gilt die neue Liste sofort.
  if TAtlasIdeDebugLogFiles.Edit(FServices.Message) and TAtlasIdeDebugSession.Active then
  begin
    TAtlasIdeDebugLogFiles.Restart;
    FollowLogFiles;
  end;
end;

class procedure TAtlasIdeDebugEventLog.Start(const AServices: TAtlasEventLogServices);
begin
  FServices := AServices;
  if FLog = nil then
  begin
    FLog := TAtlasDebugEventLogSlot.Get.NewEventLog();
  end;
  TAtlasIdeEventLogFilters.Start;
  if GMirror = nil then
  begin
    GMirror := TAtlasIdeEventLogMirror.Create(nil);
  end;
  if FTicker = nil then
  begin
    FTicker := TTicker.Create;
  end;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Interval := cPollMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  FTimer.Enabled := TAtlasIdeDebugSession.Active;
  if TAtlasIdeDebugSession.Active then
  begin
    // Mitten in einer Sitzung eingeschaltet: Ihr Start kam hier nicht an.
    TAtlasIdeDebugLogFiles.StartSession;
  end;
  TAtlasIdeEventLogSites.Start(FServices.Ask, FServices.Message);
  TAtlasIdeDebugEventLogWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugEventLogFrame)
    begin
      WireFrame(AFrame);
      // Der Frame ist leer, auch einer, den die IDE mit dem Desktop anlegt: Der nächste Takt füllt ihn.
      FDirty := True;
      FTimer.Enabled := True;
    end;
  TAtlasIdeDebugEventLogWindow.Prepare;
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugEventLog.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  Unwatch;
  TAtlasIdeDebugEventLogWindow.Release;
  TAtlasIdeEventLogSites.Release;
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FreeAndNil(GMirror);
  TAtlasIdeDebugLogFiles.Release;
  TAtlasIdeEventLogFilters.Release;
  FLog := nil;
  FMerger := nil;
  FLogFilesPaused := False;
  FServices := Default(TAtlasEventLogServices);
end;

class function TAtlasIdeDebugEventLog.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeDebugEventLog.ApplySettings;
begin
  if not Started then
  begin
    Exit;
  end;
  if not TAtlasDebuggerSettings.Current.DebugEventLog then
  begin
    TAtlasIdeDebugEventLogWindow.Hide;
    FLogFilesPaused := FLogFilesPaused or TAtlasIdeDebugLogFiles.Busy;
    TAtlasIdeDebugLogFiles.EndSession;
    Exit;
  end;
  TAtlasIdeEventLogSites.ApplySettings;
  // debug.eventLogColors oder debug.eventLog.findOutputSite geändert: neu zeichnen.
  FDirty := True;
  Refresh;
  if FLogFilesPaused then
  begin
    FLogFilesPaused := False;
    if TAtlasIdeDebugSession.Active then
    begin
      TAtlasIdeDebugLogFiles.Restart;
      // Zuletzt und gesichert wie in DebugStarted: Scheitert es (Profildatei, Makros), gelten die übrigen
      // Einstellungen trotzdem.
      TAtlasGuard.Run(TAtlasFeature.Debugger, FollowLogFiles);
    end;
  end;
end;

class procedure TAtlasIdeDebugEventLog.ThemeChanged;
begin
  TAtlasIdeDebugEventLogWindow.ApplyTheme;
end;

class procedure TAtlasIdeDebugEventLog.ShowWindow;
var
  mFrame: TAtlasDebugEventLogFrame;
begin
  if not Started then
  begin
    Exit;
  end;
  mFrame := TAtlasIdeDebugEventLogWindow.Show;
  if mFrame <> nil then
  begin
    WireFrame(mFrame);
    FillFrame(mFrame);
  end;
end;

/// <summary>Symbol, dessen Name und Container zu ASymbol ("Unit.Routine", "Klasse.Methode") passen.</summary>
function TryFindSymbol(const ASession: TLspSession; const ASymbol: string; out AFound: TAtlasSymbol): Boolean;
var
  mSymbols: TArray<TAtlasSymbol>;
begin
  Result := False;
  AFound := Default(TAtlasSymbol);
  try
    mSymbols := ASession.WorkspaceSymbols(TAtlasDebugEventLogSlot.Get.EventSymbolName(ASymbol), cSymbolTimeoutMs);
  except
    on ELspClientError do
      Exit;
  end;
  Result := TAtlasDebugEventLogSlot.Get.EventFindSymbol(mSymbols, ASymbol, AFound);
end;

/// <summary>Springt zu AJump: Datei und Zeile bzw. Symbol über ASession (nil = Server läuft nicht); False, wenn es das
/// Ziel nicht gibt.</summary>
function TryOpenTarget(const AJump: TAtlasEventJump; const ASession: TLspSession): Boolean;
var
  mPath: string;
  mSymbol: TAtlasSymbol;
begin
  Result := False;
  case AJump.Kind of
    TAtlasEventJumpKind.FileLine:
      begin
        mPath := TAtlasIdeDebugSources.Resolve(AJump.FileName.Replace('/', PathDelim));
        Result := mPath <> '';
        if Result then
        begin
          TAtlasIdeNavigation.GoToLocation(mPath, AJump.Line - 1, 0);
        end;
      end;
    TAtlasEventJumpKind.Symbol:
      begin
        Result := (ASession <> nil) and TryFindSymbol(ASession, AJump.Symbol, mSymbol);
        if Result then
        begin
          TAtlasIdeNavigation.GoToLocation(mSymbol.FileName, mSymbol.Line, mSymbol.Character);
        end;
      end;
    TAtlasEventJumpKind.None:
      Result := False;
  end;
end;

class procedure TAtlasIdeDebugEventLog.OpenEntry(const AEntry: TAtlasEventEntry);
var
  mJump: TAtlasEventJump;
  mSession: TLspSession;
begin
  mJump := TAtlasDebugEventLogSlot.Get.EventJumpFind(AEntry.Text);
  // „Datei.pas(123)“ nennt die Stelle selbst; „Unit.Routine“ im Text ist nur eine Vermutung.
  if (mJump.Kind = TAtlasEventJumpKind.Symbol) and TAtlasIdeEventLogSites.Shown(AEntry) then
  begin
    TAtlasIdeEventLogSites.Open(AEntry);
    Exit;
  end;
  mSession := nil;
  if (mJump.Kind = TAtlasEventJumpKind.Symbol) and Assigned(FServices.Session) then
  begin
    mSession := FServices.Session();
  end;
  if TryOpenTarget(mJump, mSession) then
  begin
    Exit;
  end;
  if (mJump.Kind <> TAtlasEventJumpKind.FileLine) and TAtlasIdeEventLogSites.CanOpen(AEntry) then
  begin
    TAtlasIdeEventLogSites.Open(AEntry);
  end
  else if (mJump.Kind <> TAtlasEventJumpKind.None) and Assigned(FServices.Message) then
  begin
    FServices.Message(TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogNotFound,
      [mJump.FileName + mJump.Symbol]));
  end;
end;

class procedure TAtlasIdeDebugEventLog.AddEntry(AKind: TAtlasEventKind; const AThread, AText: string);
var
  mEntry: TAtlasEventEntry;
begin
  if FLog = nil then
  begin
    Exit;
  end;
  mEntry := TAtlasEventEntry.Create(TAtlasDebugEventLogSlot.Get.EventElapsed(FStartTick, GetTickCount64), AKind,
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

class procedure TAtlasIdeDebugEventLog.ProgramLaunching(const AProject, AProfile: string);
begin
  if not Started then
  begin
    Exit;
  end;
  TAtlasIdeDebugLogFiles.Announce(AProject, AProfile);
  // Ohne Sitzung liest DebugStarted die Dateien aller angekündigten Programme.
  if TAtlasIdeDebugSession.Active then
  begin
    // Gesichert: Scheitert es (Profildatei, Makros), startet das Programm trotzdem.
    TAtlasGuard.Run(TAtlasFeature.Debugger, FollowLogFiles);
  end;
end;

class procedure TAtlasIdeDebugEventLog.LaunchingDone;
begin
  TAtlasIdeDebugLogFiles.Withdraw;
end;

class function TAtlasIdeDebugEventLog.ShowEntry(AElapsedMs: Int64; const AText: string): Boolean;
var
  mFrame: TAtlasDebugEventLogFrame;
begin
  Result := False;
  if not Started then
  begin
    Exit;
  end;
  ShowWindow;
  mFrame := TAtlasIdeDebugEventLogWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    Result := mFrame.SelectEntry(AElapsedMs, AText);
  end;
end;

class function TAtlasIdeDebugEventLog.LastLines(AMax: Integer): TArray<string>;
begin
  Result := nil;
  if FLog <> nil then
  begin
    Result := FLog.LastLines(AMax);
  end;
end;

end.
