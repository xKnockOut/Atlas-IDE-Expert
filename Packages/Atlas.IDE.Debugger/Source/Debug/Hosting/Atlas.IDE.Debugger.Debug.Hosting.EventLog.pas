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
/// - Gemerkte Filter je Projekt in %LOCALAPPDATA%\Atlas\debug-eventlog-filters.json.
/// - Sprung: Datei mit Zeile über TAtlasIdeDebugSources.Resolve, Unit.Routine
///   über die Arbeitsbereichssymbole des Servers (nur, wenn er läuft).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLog;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame,
  Atlas.IDE.Debugger.Debug.Contract.EventLog;

type
  /// <summary>Dienste von Base für das Ereignisprotokoll (gesetzt von der Komposition).</summary>
  TAtlasEventLogServices = record
    Message: TProc<string>;
    Log: TProc<string>;
    Session: TFunc<TLspSession>;
  end;

  TAtlasIdeDebugEventLog = class
  public const
    cPollMs = 250;
    cFilterFileName = 'debug-eventlog-filters.json';
    cFiltersPerProject = 30;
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
    FFilters: IAtlasExpressionHistory;
    FFiltersKept: Boolean;
    FFiltersLoaded: Boolean;
    FTimer: TTimer;
    FTicker: TTicker;
    FStartTick: UInt64;
    FDirty: Boolean;
    FMerger: IAtlasLogpointMerger;
    /// <summary>Liest die neuen Zeilen aus dem Ereignisprotokoll der IDE und ordnet sie ein.</summary>
    class procedure Poll; static;
    /// <summary>Logpunkt-Zeilen zusammenführen; True, wenn die Zeile auf ihren Wert wartet (nicht anfügen).
    /// </summary>
    class function MergeLogpoint(var AKind: TAtlasEventKind; var AText: string): Boolean; static;
    /// <summary>Aktualisiert das Fenster, wenn sich etwas geändert hat; nach der Sitzung hält der Zeitgeber
    /// an.</summary>
    class procedure Refresh; static;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    class procedure WireFrame(AFrame: TAtlasDebugEventLogFrame); static;
    /// <summary>Springt zur Stelle des Eintrags AEntry: Datei und Zeile oder Methode.</summary>
    class procedure OpenEntry(const AEntry: TAtlasEventEntry); static;
    /// <summary>Speichert das Protokoll nach Rückfrage als Textdatei.</summary>
    class procedure SaveToFile; static;
    /// <summary>Gemerkte Filter des aktuellen Projekts; beim ersten Mal geladen.</summary>
    class function SavedFilters: TArray<string>; static;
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
    /// <summary>Weiter beobachten: Leiste zu und Halte neu setzen.</summary>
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
    /// <summary>Die letzten AMax Zeilen (Debug-Notiz #582); ohne laufendes Teil leer.</summary>
    class function LastLines(AMax: Integer): TArray<string>; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Winapi.Windows,
  System.IOUtils,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateStore,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogMirror,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts,
  Atlas.Text.AppData;

const
  cFiltersWhat = 'Event log filters';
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

function FilterFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TAtlasIdeDebugEventLog.cFilterFileName);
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
  TAtlasIdeDebugEventLog.AddEntry(TAtlasEventKind.Process, '',
    TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogSessionStarted,
    [ExtractFileName(TAtlasIdeDebugSession.LaunchProject)]));
  Watch;
  // Nur Zeilen ab jetzt; was das Fenster der IDE davor hatte, gehört zu früheren Läufen.
  GMirror.StartSession(TAtlasIdeDebugEventLog.FServices.Log);
  TAtlasIdeDebugEventLog.FTimer.Enabled := True;
end;

procedure TAtlasIdeDebugEventLog.TListener.DebugEnded;
begin
  TAtlasIdeDebugEventLog.Poll;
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

class function TAtlasIdeDebugEventLog.MergeLogpoint(var AKind: TAtlasEventKind; var AText: string): Boolean;
var
  mPrefix, mOutput: string;
begin
  Result := False;
  if not TAtlasSettings.Current.DebugLogpoints then
  begin
    Exit;
  end;
  mPrefix := TAtlasSettings.Current.DebugLogpointPrefix;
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
begin
  if not FDirty then
  begin
    if not TAtlasIdeDebugSession.Active and (FTimer <> nil) then
    begin
      FTimer.Enabled := False;
    end;
    Exit;
  end;
  FDirty := False;
  mFrame := TAtlasIdeDebugEventLogWindow.ExistingFrame;
  if (mFrame <> nil) and TAtlasIdeDebugEventLogWindow.Visible then
  begin
    mFrame.SetLog(FLog, TAtlasDebugEventLogSlot.Get.EventColorsParse(TAtlasSettings.Current.DebugEventLogColors),
      SavedFilters);
  end;
end;

class procedure TAtlasIdeDebugEventLog.WireFrame(AFrame: TAtlasDebugEventLogFrame);
begin
  AFrame.OnOpen :=
    procedure(AEntry: TAtlasEventEntry)
    begin
      OpenEntry(AEntry);
    end;
  AFrame.OnSave :=
    procedure
    begin
      SaveToFile;
    end;
  AFrame.OnClear :=
    procedure
    begin
      FLog.Clear;
      FDirty := True;
      Refresh;
    end;
  AFrame.OnRememberFilter :=
    procedure(AText: string)
    begin
      ChangeFilter(AText, True);
    end;
  AFrame.OnForgetFilter :=
    procedure(AText: string)
    begin
      ChangeFilter(AText, False);
    end;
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

class function TAtlasIdeDebugEventLog.SavedFilters: TArray<string>;
begin
  Result := nil;
  if FFilters = nil then
  begin
    Exit;
  end;
  if not FFiltersLoaded then
  begin
    FFiltersLoaded := True;
    // Gesperrt: leer beginnen und die Datei nicht überschreiben.
    FFiltersKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(FilterFile, cFiltersWhat,
      function(const AText: string): Boolean
      begin
        Result := FFilters.LoadFromText(AText);
      end));
  end;
  Result := FFilters.Items(TAtlasIdeEvaluateStore.CurrentProject);
end;

class procedure TAtlasIdeDebugEventLog.ChangeFilter(const AText: string; ARemember: Boolean);
var
  mChanged: Boolean;
  mFrame: TAtlasDebugEventLogFrame;
begin
  SavedFilters;
  if ARemember then
  begin
    mChanged := FFilters.Add(TAtlasIdeEvaluateStore.CurrentProject, AText);
  end
  else
  begin
    mChanged := FFilters.Remove(TAtlasIdeEvaluateStore.CurrentProject, AText);
  end;
  if mChanged and not FFiltersKept then
  begin
    try
      TAtlasDataFile.Write(FilterFile, FFilters.ToText);
    except
      on E: Exception do
        TAtlasDataFile.ReportNotWritten(cFiltersWhat, E);
    end;
  end;
  mFrame := TAtlasIdeDebugEventLogWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.SetLog(FLog, TAtlasDebugEventLogSlot.Get.EventColorsParse(TAtlasSettings.Current.DebugEventLogColors),
      SavedFilters);
  end;
end;

class procedure TAtlasIdeDebugEventLog.Start(const AServices: TAtlasEventLogServices);
begin
  FServices := AServices;
  if FLog = nil then
  begin
    FLog := TAtlasDebugEventLogSlot.Get.NewEventLog();
  end;
  if FFilters = nil then
  begin
    FFilters := TAtlasDebugDialogsSlot.Get.NewHistory(cFiltersPerProject);
    FFiltersLoaded := False;
  end;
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
  TAtlasIdeDebugEventLogWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugEventLogFrame)
    begin
      WireFrame(AFrame);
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
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FreeAndNil(GMirror);
  FFilters := nil;
  FLog := nil;
  FMerger := nil;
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
  if not TAtlasSettings.Current.DebugEventLog then
  begin
    TAtlasIdeDebugEventLogWindow.Hide;
    Exit;
  end;
  // debug.eventLogColors geändert: neu zeichnen.
  FDirty := True;
  Refresh;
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
    mFrame.SetLog(FLog, TAtlasDebugEventLogSlot.Get.EventColorsParse(TAtlasSettings.Current.DebugEventLogColors),
      SavedFilters);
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

class procedure TAtlasIdeDebugEventLog.OpenEntry(const AEntry: TAtlasEventEntry);
var
  mJump: TAtlasEventJump;
  mPath: string;
  mSession: TLspSession;
  mSymbol: TAtlasSymbol;
begin
  mJump := TAtlasDebugEventLogSlot.Get.EventJumpFind(AEntry.Text);
  case mJump.Kind of
    TAtlasEventJumpKind.None:
      Exit;
    TAtlasEventJumpKind.FileLine:
      begin
        mPath := TAtlasIdeDebugSources.Resolve(mJump.FileName.Replace('/', PathDelim));
        if mPath <> '' then
        begin
          TAtlasIdeNavigation.GoToLocation(mPath, mJump.Line - 1, 0);
          Exit;
        end;
      end;
    TAtlasEventJumpKind.Symbol:
      begin
        mSession := nil;
        if Assigned(FServices.Session) then
        begin
          mSession := FServices.Session();
        end;
        if (mSession <> nil) and TryFindSymbol(mSession, mJump.Symbol, mSymbol) then
        begin
          TAtlasIdeNavigation.GoToLocation(mSymbol.FileName, mSymbol.Line, mSymbol.Character);
          Exit;
        end;
      end;
  end;
  if Assigned(FServices.Message) then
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
