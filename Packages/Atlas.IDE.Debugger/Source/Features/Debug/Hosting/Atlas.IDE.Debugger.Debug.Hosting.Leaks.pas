/// <summary>Leckbericht am Ende einer Debug-Sitzung: Bericht mitlesen, mit dem letzten Lauf vergleichen und
/// zeigen.</summary>
/// <remarks>
/// Leckbericht am Ende einer Debug-Sitzung (#1875):
///   - Beim Start merkt Atlas Zeit, Prozess und EXE. Solange das Programm läuft,
///     sieht ein Zeitgeber (cIntervalMs) nach Dialogfenstern des Prozesses und
///     liest ihre Texte (IAtlasDebugLeaksLogic.WindowTexts, kein Klick).
///     Steht darin ein Leckbericht (Meldungsfenster von
///     ReportMemoryLeaksOnShutdown), merkt Atlas ihn.
///   - Am Ende liest Atlas die FastMM-Logdatei neben der EXE, wenn sie nach dem
///     Start geschrieben wurde, und wählt (über TAtlasDebugLogic.RunLogic.Leaks).
///   - Vergleich mit dem letzten Lauf (debug.leakReport.compare): Stand in
///     .atlas-local neben der .dproj je Konfiguration und Plattform; „bekannt“
///     bleibt erhalten.
///   - Ohne Aufrufstapel fragt Atlas den Server nach Kandidaten
///     (atlas.server.leakCandidates); mit Stapeln zeigt es die Gruppen des
///     Berichts mit ihrer Erzeugungsstelle.
///   - Fenster „Atlas-Lecks“ öffnet sich bei Lecks (debug.leakReport.window),
///     sonst eine Zeile im Meldungsfenster.
/// Teil „DebugLeakReport“ (debug.leakReport); Release meldet den Zuhörer ab und
/// gibt Zeitgeber und Fenster frei (Regel 3). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Leaks;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksWindow,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReport;

type
  TAtlasIdeDebugLeaks = class
  private
    FDebug: TAtlasDebugContext;
    FLeaksWindow: TAtlasIdeDebugLeaksWindow;
    FRuntimeReport: TAtlasIdeRuntimeReport;
  public const
    cIntervalMs = 500;
    cTimeoutMs = 30000;
    cLocalFolder = '.atlas-local';
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugLeaks;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugLeaks);
      procedure DebugStarted; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    private
      FOwner: TAtlasIdeDebugLeaks;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugLeaks);
      /// <summary>Zeitgeber: sieht nach Dialogfenstern mit Leckbericht.</summary>
      procedure Tick(Sender: TObject);
    end;
  private
    FScope: IAtlasModuleScope;
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FMessage: TProc<string>;
    FStarted: TDateTime;
    FProcessId: Cardinal;
    FExeFile: string;
    FProject: string;
    FConfiguration: string;
    FPlatform: string;
    FBox: TAtlasLeakCapture;
    /// <summary>Gezeigter Bericht und sein Projekt; FProject gehört schon zur nächsten Sitzung.</summary>
    FCapture: TAtlasLeakCapture;
    FCaptureProject: string;
    FEntries: TArray<TAtlasLeakEntry>;
    FPlaces: TArray<TAtlasLeakPlace>;
    FHistory: TAtlasLeakHistory;
    FStatus: string;
    /// <summary>Sitzung beginnt: merkt Zeit, Prozess und EXE und beginnt das Mitlesen.</summary>
    procedure Began;
    /// <summary>Sitzung endet: wählt den Bericht aus Fenster oder Protokolldatei und zeigt ihn.</summary>
    procedure Ended;
    /// <summary>Liest die Texte der Fenster des Prozesses und merkt einen Leckbericht.</summary>
    procedure ScanWindows;
    /// <summary>Bericht aus der Protokolldatei der EXE, wenn sie in dieser Sitzung geschrieben wurde.</summary>
    function ReadLogFile: TAtlasLeakCapture;
    /// <summary>Datei des Verlaufs für Projekt, Konfiguration und Plattform der endenden Sitzung.</summary>
    function HistoryFile: string;
    /// <summary>Vergleicht den Bericht mit dem letzten Lauf, speichert den Verlauf und zeigt das Fenster.</summary>
    procedure Present;
    /// <summary>Fragt den Server nach Erzeugungsstellen der Klassen im Bericht.</summary>
    procedure RequestCandidates;
    /// <summary>Füllt das Fenster neu.</summary>
    procedure Refresh;
    /// <summary>Springt zur Stelle der Zeile ARow.</summary>
    procedure Open(const ARow: TAtlasLeakRow);
    /// <summary>Markiert den Namen AName als bekannt oder hebt das auf und speichert.</summary>
    procedure ToggleKnown(const AName: string);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ALeaksWindow: TAtlasIdeDebugLeaksWindow;
      ARuntimeReport: TAtlasIdeRuntimeReport);
    /// <summary>Zuhörer anmelden; Antworten des Servers über AScope, Meldungen über AMessage.</summary>
    procedure Start(const AScope: IAtlasModuleScope; const AMessage: TProc<string>);
    /// <summary>Meldet ab und gibt Zeitgeber frei.</summary>
    procedure Release;
    /// <summary>Ist der Leckbericht gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl Atlas.DebugLeaks: Fenster mit dem letzten Bericht zeigen.</summary>
    procedure ShowWindow;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  System.IOUtils,
  ToolsAPI,
  Atlas.Text.LeakReport,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksFrame,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksView,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

/// <summary>Datei mit dem Namen AFileName (ohne Pfad) im Projekt AProject; '' ohne.</summary>
function ProjectFileNamed(ADebug: TAtlasDebugContext; const AProject, AFileName: string): string;
var
  mModule: IOTAModule;
  mProject: IOTAProject;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  Result := '';
  mModule := (BorlandIDEServices as IOTAModuleServices).FindModule(AProject);
  if not Supports(mModule, IOTAProject, mProject) then
  begin
    Exit;
  end;
  SetLength(mFiles, mProject.GetModuleCount);
  for mIndex := 0 to High(mFiles) do
  begin
    mFiles[mIndex] := mProject.GetModule(mIndex).FileName;
  end;
  Result := ADebug.RunLogic.Leaks.FileNamed(mFiles, AFileName);
end;

{ TAtlasIdeDebugLeaks.TListener }

constructor TAtlasIdeDebugLeaks.TListener.Create(AOwner: TAtlasIdeDebugLeaks);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugLeaks.TListener.DebugStarted;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Began);
end;

procedure TAtlasIdeDebugLeaks.TListener.DebugEnded;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Ended);
end;

{ TAtlasIdeDebugLeaks.TTicker }

constructor TAtlasIdeDebugLeaks.TTicker.Create(AOwner: TAtlasIdeDebugLeaks);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugLeaks.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.ScanWindows);
end;

{ TAtlasIdeDebugLeaks }

constructor TAtlasIdeDebugLeaks.Create(ADebug: TAtlasDebugContext; ALeaksWindow: TAtlasIdeDebugLeaksWindow;
  ARuntimeReport: TAtlasIdeRuntimeReport);
begin
  inherited Create;
  FDebug := ADebug;
  FLeaksWindow := ALeaksWindow;
  FRuntimeReport := ARuntimeReport;
end;

procedure TAtlasIdeDebugLeaks.Began;
var
  mProcess: IOTAProcess;
begin
  FStarted := Now;
  FBox := Default(TAtlasLeakCapture);
  FProcessId := 0;
  FExeFile := '';
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    FProcessId := mProcess.ProcessId;
    FExeFile := FDebug.RunLogic.Reattach.PathOf(FProcessId);
  end;
  FProject := FDebug.Session.Launch.Project;
  FConfiguration := FDebug.Session.Launch.Configuration;
  FPlatform := FDebug.Session.Launch.Target;
  FTimer.Enabled := FProcessId <> 0;
end;

procedure TAtlasIdeDebugLeaks.Ended;
var
  mCapture: TAtlasLeakCapture;
begin
  FTimer.Enabled := False;
  // Letzter Blick: Das Meldungsfenster steht bis zum Klick, das Ende kommt danach.
  mCapture := FDebug.RunLogic.Leaks.Choose(FBox, ReadLogFile);
  FBox := Default(TAtlasLeakCapture);
  if mCapture.IsEmpty then
  begin
    Exit;
  end;
  FCapture := mCapture;
  FCaptureProject := FProject;
  Present;
end;

procedure TAtlasIdeDebugLeaks.ScanWindows;
var
  mCapture: TAtlasLeakCapture;
begin
  if FProcessId = 0 then
  begin
    Exit;
  end;
  if FDebug.RunLogic.Leaks.FromWindowTexts(FDebug.RunLogic.Leaks.WindowTexts(FProcessId), mCapture) then
  begin
    FBox := mCapture;
  end;
end;

function TAtlasIdeDebugLeaks.ReadLogFile: TAtlasLeakCapture;
var
  mFile: string;
  mWritten: TDateTime;
begin
  Result := Default(TAtlasLeakCapture);
  if FExeFile = '' then
  begin
    Exit;
  end;
  mFile := FDebug.RunLogic.Leaks.LogFileOf(FExeFile);
  if not FileAge(mFile, mWritten) then
  begin
    Exit;
  end;
  try
    FDebug.RunLogic.Leaks.FromLogFile(mFile, TFile.ReadAllText(mFile, TEncoding.ANSI), mWritten, FStarted, Result);
  except
    on EInOutError do
    begin
      Result := Default(TAtlasLeakCapture);
    end;
    on EFileStreamError do
    begin
      Result := Default(TAtlasLeakCapture);
    end;
  end;
end;

function TAtlasIdeDebugLeaks.HistoryFile: string;
begin
  Result := FDebug.RunLogic.Leaks.HistoryPath(FProject, cLocalFolder,
    FDebug.RunLogic.Leaks.HistoryFileName(FConfiguration, FPlatform));
end;

procedure TAtlasIdeDebugLeaks.RequestCandidates;
var
  mDone: TProc<string>;
begin
  if FCaptureProject = '' then
  begin
    Exit;
  end;
  mDone :=
    procedure(AAnswer: string)
    begin
      FPlaces := FDebug.RunLogic.Leaks.PlacesFromJson(AAnswer);
      FStatus := TAtlasLeakTexts.Summary(FCapture);
      Refresh;
    end;
  FStatus := FDebug.RunLogic.Leaks.StatusWith(TAtlasLeakTexts.Summary(FCapture),
    TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksSearching));
  if not FDebug.Host.StartSession() or not FDebug.Host.RunServerCommand(FScope,
    cAtlasLeakCandidatesCommand, FDebug.RunLogic.Leaks.CandidateArguments(FCaptureProject, FCapture.Text),
    cTimeoutMs, mDone) then
  begin
    FStatus := FDebug.RunLogic.Leaks.StatusWith(TAtlasLeakTexts.Summary(FCapture),
      TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksNoServer));
  end;
  Refresh;
end;

procedure TAtlasIdeDebugLeaks.Refresh;
var
  mFrame: TAtlasDebugLeaksFrame;
begin
  mFrame := FLeaksWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if FStatus = '' then
  begin
    FStatus := TAtlasLeakTexts.Summary(FCapture);
  end;
  mFrame.SetRows(FDebug.RunLogic.Leaks.Rows(FEntries, FPlaces, FCapture.Report.Groups, mFrame.HideKnown), FStatus);
end;

procedure TAtlasIdeDebugLeaks.Open(const ARow: TAtlasLeakRow);
var
  mOpen: TAtlasLeakOpen;
  mFrame: TLeakFrame;
  mFile: string;
begin
  mOpen := FDebug.RunLogic.Leaks.OpenOf(ARow);
  if mOpen = TAtlasLeakOpen.Place then
  begin
    TAtlasIdeNavigation.GoToLocation(ARow.Place.FileName, ARow.Place.Line, ARow.Place.Character);
    Exit;
  end;
  if mOpen <> TAtlasLeakOpen.Site then
  begin
    Exit;
  end;
  mFrame := FDebug.RunLogic.Leaks.SiteOf(ARow);
  mFile := mFrame.FileName;
  if not FileExists(mFile) then
  begin
    mFile := ProjectFileNamed(FDebug, FCaptureProject, mFrame.FileName);
  end;
  if mFile <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(mFile, mFrame.Line - 1, 0);
  end;
end;

procedure TAtlasIdeDebugLeaks.Present;
var
  mPrevious: TAtlasLeakHistory;
begin
  mPrevious := FDebug.RunLogic.Leaks.ReadHistory(HistoryFile);
  FHistory := FDebug.RunLogic.Leaks.Compared(mPrevious, TAtlasDebuggerSettings.Current.DebugLeakReportCompare);
  FEntries := FDebug.RunLogic.Leaks.Compare(FCapture.Report, FHistory);
  FHistory := FDebug.RunLogic.Leaks.NextHistory(FCapture.Report, mPrevious);
  FDebug.RunLogic.Leaks.WriteHistory(FHistory);
  FPlaces := nil;
  FStatus := TAtlasLeakTexts.Summary(FCapture);
  if Assigned(FMessage) then
  begin
    FMessage(TAtlasLeaksStrings.Fmt(TAtlasLeaksTextId.LeaksFound, [TAtlasLeakTexts.LeakCount(FCapture)]));
  end;
  if TAtlasDebuggerSettings.Current.DebugLeakReportWindow then
  begin
    FLeaksWindow.Show;
  end;
  Refresh;
  if FCapture.Report.HasStacks then
  begin
    // Mit Stapeln markiert der Server die Erzeugungsstellen im Editor (#74); Kandidaten braucht es nicht.
    FRuntimeReport.Mark(FScope, FCaptureProject, FCapture.Text);
  end
  else
  begin
    RequestCandidates;
  end;
end;

procedure TAtlasIdeDebugLeaks.ToggleKnown(const AName: string);
begin
  FHistory := FDebug.RunLogic.Leaks.MarkKnown(FHistory, AName, not FHistory.IsKnown(AName));
  FDebug.RunLogic.Leaks.WriteHistory(FHistory);
  FDebug.RunLogic.Leaks.ApplyKnown(FEntries, FHistory);
  Refresh;
end;

procedure TAtlasIdeDebugLeaks.Start(const AScope: IAtlasModuleScope; const AMessage: TProc<string>);
begin
  FScope := AScope;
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
  FLeaksWindow.Prepare;
  FLeaksWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugLeaksFrame)
    begin
      AFrame.OnOpen :=
        procedure(ARow: TAtlasLeakRow)
        begin
          Open(ARow);
        end;
      AFrame.OnMarkKnown :=
        procedure(AName: string)
        begin
          ToggleKnown(AName);
        end;
      AFrame.OnFilter :=
        procedure
        begin
          Refresh;
        end;
      Refresh;
    end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugLeaks.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
    FListener := nil;
  end;
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FLeaksWindow.Release;
  FScope := nil;
  FMessage := nil;
  FBox := Default(TAtlasLeakCapture);
  FCapture := Default(TAtlasLeakCapture);
  FCaptureProject := '';
  // Sonst stünde beim nächsten Start noch die alte Zahl über dem leeren Baum (Refresh setzt nur einen leeren neu).
  FStatus := '';
  FEntries := nil;
  FPlaces := nil;
  FHistory := Default(TAtlasLeakHistory);
end;

function TAtlasIdeDebugLeaks.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugLeaks.ShowWindow;
begin
  FLeaksWindow.Show;
  Refresh;
end;

procedure TAtlasIdeDebugLeaks.ThemeChanged;
begin
  FLeaksWindow.ApplyTheme;
end;

end.
