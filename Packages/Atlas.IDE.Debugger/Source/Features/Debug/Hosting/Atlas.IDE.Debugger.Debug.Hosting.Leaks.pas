/// <summary>Leckbericht am Ende einer Debug-Sitzung: Bericht mitlesen, mit dem letzten Lauf vergleichen und
/// zeigen.</summary>
/// <remarks>
/// Leckbericht am Ende einer Debug-Sitzung (#1875):
///   - Beim Start merkt Atlas Zeit, Prozess und EXE. Solange das Programm läuft,
///     sieht ein Zeitgeber (cIntervalMs) nach Dialogfenstern des Prozesses und
///     liest ihre Texte (Fenster und Kindfenster über GetWindowText, kein Klick).
///     Steht darin ein Leckbericht (Meldungsfenster von
///     ReportMemoryLeaksOnShutdown), merkt Atlas ihn.
///   - Am Ende liest Atlas die FastMM-Logdatei neben der EXE, wenn sie nach dem
///     Start geschrieben wurde, und wählt (über TAtlasDebugLeaksSlot).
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
  Atlas.IDE.Debugger.Debug.Hosting.Session;

type
  TAtlasIdeDebugLeaks = class
  public const
    cIntervalMs = 500;
    cTimeoutMs = 30000;
    cLocalFolder = '.atlas-local';
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStarted; override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    public
      /// <summary>Zeitgeber: sieht nach Dialogfenstern mit Leckbericht.</summary>
      procedure Tick(Sender: TObject);
    end;
  private class var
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
    FCapture: TAtlasLeakCapture;
    FEntries: TArray<TAtlasLeakEntry>;
    FPlaces: TArray<TAtlasLeakPlace>;
    FHistory: TAtlasLeakHistory;
    FStatus: string;
    /// <summary>Sitzung beginnt: merkt Zeit, Prozess und EXE und beginnt das Mitlesen.</summary>
    class procedure Began; static;
    /// <summary>Sitzung endet: wählt den Bericht aus Fenster oder Protokolldatei und zeigt ihn.</summary>
    class procedure Ended; static;
    /// <summary>Liest die Texte der Fenster des Prozesses und merkt einen Leckbericht.</summary>
    class procedure ScanWindows; static;
    /// <summary>Bericht aus der Protokolldatei der EXE, wenn sie in dieser Sitzung geschrieben wurde.</summary>
    class function ReadLogFile: TAtlasLeakCapture; static;
    /// <summary>Datei des Verlaufs für Projekt, Konfiguration und Plattform.</summary>
    class function HistoryFile: string; static;
    /// <summary>Vergleicht den Bericht mit dem letzten Lauf, speichert den Verlauf und zeigt das Fenster.</summary>
    class procedure Present; static;
    /// <summary>Fragt den Server nach Erzeugungsstellen der Klassen im Bericht.</summary>
    class procedure RequestCandidates; static;
    /// <summary>Füllt das Fenster neu.</summary>
    class procedure Refresh; static;
    /// <summary>Springt zur Stelle der Zeile ARow.</summary>
    class procedure Open(const ARow: TAtlasLeakRow); static;
    /// <summary>Markiert den Namen AName als bekannt oder hebt das auf und speichert.</summary>
    class procedure ToggleKnown(const AName: string); static;
  public
    /// <summary>Zuhörer anmelden; Antworten des Servers über AScope, Meldungen über AMessage.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AMessage: TProc<string>); static;
    /// <summary>Meldet ab und gibt Zeitgeber frei.</summary>
    class procedure Release; static;
    /// <summary>Ist der Leckbericht gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl Atlas.DebugLeaks: Fenster mit dem letzten Bericht zeigen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.IOUtils,
  ToolsAPI,
  Atlas.Text.LeakReport,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksWindow,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksFrame,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksView,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  cDialogClass = '#32770';
  cMaxText = 8192;
  // Fehlt in Delphis Winapi.Windows (FPC kennt sie): selbst deklariert.
  cPROCESS_QUERY_LIMITED_INFORMATION = $1000;

function QueryFullProcessImageNameW(AProcess: THandle; AFlags: DWORD; AExeName: PWideChar;
  var ASize: DWORD): BOOL; stdcall; external kernel32 name 'QueryFullProcessImageNameW';

type
  /// <summary>Sammelt die Texte der Dialogfenster eines Prozesses.</summary>
  TWindowTexts = record
    ProcessId: Cardinal;
    Texts: TArray<string>;
  end;
  PWindowTexts = ^TWindowTexts;

function WindowText(AWindow: HWND): string;
var
  mLength: Integer;
begin
  mLength := GetWindowTextLength(AWindow);
  if mLength <= 0 then
  begin
    Exit('');
  end;
  SetLength(Result, Min(mLength, cMaxText) + 1);
  SetLength(Result, GetWindowText(AWindow, PChar(Result), Length(Result)));
end;

function CollectChild(AWindow: HWND; AData: LPARAM): BOOL; stdcall;
var
  mText: string;
begin
  mText := WindowText(AWindow);
  if mText <> '' then
  begin
    PWindowTexts(AData).Texts := PWindowTexts(AData).Texts + [mText];
  end;
  Result := True;
end;

function CollectWindow(AWindow: HWND; AData: LPARAM): BOOL; stdcall;
var
  mProcessId: DWORD;
  mClass: array[0..255] of Char;
begin
  Result := True;
  mProcessId := 0;
  GetWindowThreadProcessId(AWindow, @mProcessId);
  if (mProcessId <> PWindowTexts(AData).ProcessId) or not IsWindowVisible(AWindow) then
  begin
    Exit;
  end;
  GetClassName(AWindow, mClass, Length(mClass));
  if string(mClass) = cDialogClass then
  begin
    EnumChildWindows(AWindow, @CollectChild, AData);
  end;
end;

function ExeOfProcess(AProcessId: Cardinal): string;
var
  mProcess: THandle;
  mSize: DWORD;
begin
  Result := '';
  mProcess := OpenProcess(cPROCESS_QUERY_LIMITED_INFORMATION, False, AProcessId);
  if mProcess = 0 then
  begin
    Exit;
  end;
  try
    mSize := MAX_PATH;
    SetLength(Result, mSize);
    if QueryFullProcessImageNameW(mProcess, 0, PWideChar(Result), mSize) then
    begin
      SetLength(Result, mSize);
    end
    else
    begin
      Result := '';
    end;
  finally
    CloseHandle(mProcess);
  end;
end;

/// <summary>Datei mit dem Namen AFileName (ohne Pfad) im Projekt AProject; '' ohne.</summary>
function ProjectFileNamed(const AProject, AFileName: string): string;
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
  Result := TAtlasDebugLeaksSlot.Get.FileNamed(mFiles, AFileName);
end;

{ TAtlasIdeDebugLeaks.TListener }

procedure TAtlasIdeDebugLeaks.TListener.DebugStarted;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugLeaks.Began);
end;

procedure TAtlasIdeDebugLeaks.TListener.DebugEnded;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugLeaks.Ended);
end;

{ TAtlasIdeDebugLeaks.TTicker }

procedure TAtlasIdeDebugLeaks.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugLeaks.ScanWindows);
end;

{ TAtlasIdeDebugLeaks }

class procedure TAtlasIdeDebugLeaks.Began;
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
    FExeFile := ExeOfProcess(FProcessId);
  end;
  FProject := TAtlasIdeDebugSession.LaunchProject;
  FConfiguration := TAtlasIdeDebugSession.LaunchConfiguration;
  FPlatform := TAtlasIdeDebugSession.LaunchPlatform;
  FTimer.Enabled := FProcessId <> 0;
end;

class procedure TAtlasIdeDebugLeaks.Ended;
var
  mCapture: TAtlasLeakCapture;
begin
  FTimer.Enabled := False;
  // Letzter Blick: Das Meldungsfenster steht bis zum Klick, das Ende kommt danach.
  mCapture := TAtlasDebugLeaksSlot.Get.Choose(FBox, ReadLogFile);
  FBox := Default(TAtlasLeakCapture);
  if mCapture.IsEmpty then
  begin
    Exit;
  end;
  FCapture := mCapture;
  Present;
end;

class procedure TAtlasIdeDebugLeaks.ScanWindows;
var
  mTexts: TWindowTexts;
  mCapture: TAtlasLeakCapture;
begin
  if FProcessId = 0 then
  begin
    Exit;
  end;
  mTexts := Default(TWindowTexts);
  mTexts.ProcessId := FProcessId;
  EnumWindows(@CollectWindow, LPARAM(@mTexts));
  if TAtlasDebugLeaksSlot.Get.FromWindowTexts(mTexts.Texts, mCapture) then
  begin
    FBox := mCapture;
  end;
end;

class function TAtlasIdeDebugLeaks.ReadLogFile: TAtlasLeakCapture;
var
  mFile: string;
  mWritten: TDateTime;
begin
  Result := Default(TAtlasLeakCapture);
  if FExeFile = '' then
  begin
    Exit;
  end;
  mFile := TAtlasDebugLeaksSlot.Get.LogFileOf(FExeFile);
  if not FileAge(mFile, mWritten) then
  begin
    Exit;
  end;
  try
    TAtlasDebugLeaksSlot.Get.FromLogFile(mFile, TFile.ReadAllText(mFile, TEncoding.ANSI), mWritten, FStarted, Result);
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

class function TAtlasIdeDebugLeaks.HistoryFile: string;
begin
  Result := TAtlasDebugLeaksSlot.Get.HistoryPath(FProject, cLocalFolder,
    TAtlasDebugLeaksSlot.Get.HistoryFileName(FConfiguration, FPlatform));
end;

class procedure TAtlasIdeDebugLeaks.RequestCandidates;
var
  mDone: TProc<string>;
begin
  if FProject = '' then
  begin
    Exit;
  end;
  mDone :=
    procedure(AAnswer: string)
    begin
      FPlaces := TAtlasDebugLeaksSlot.Get.PlacesFromJson(AAnswer);
      FStatus := TAtlasLeakTexts.Summary(FCapture);
      Refresh;
    end;
  FStatus := TAtlasDebugLeaksSlot.Get.StatusWith(TAtlasLeakTexts.Summary(FCapture),
    TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksSearching));
  if not TAtlasDebugHostSlot.Get.StartSession() or not TAtlasDebugHostSlot.Get.RunServerCommand(FScope,
    cAtlasLeakCandidatesCommand, TAtlasDebugLeaksSlot.Get.CandidateArguments(FProject, FCapture.Text), cTimeoutMs,
    mDone) then
  begin
    FStatus := TAtlasDebugLeaksSlot.Get.StatusWith(TAtlasLeakTexts.Summary(FCapture),
      TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksNoServer));
  end;
  Refresh;
end;

class procedure TAtlasIdeDebugLeaks.Refresh;
var
  mFrame: TAtlasDebugLeaksFrame;
begin
  mFrame := TAtlasIdeDebugLeaksWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if FStatus = '' then
  begin
    FStatus := TAtlasLeakTexts.Summary(FCapture);
  end;
  mFrame.SetRows(TAtlasDebugLeaksSlot.Get.Rows(FEntries, FPlaces, FCapture.Report.Groups, mFrame.HideKnown), FStatus);
end;

class procedure TAtlasIdeDebugLeaks.Open(const ARow: TAtlasLeakRow);
var
  mOpen: TAtlasLeakOpen;
  mFrame: TLeakFrame;
  mFile: string;
begin
  mOpen := TAtlasDebugLeaksSlot.Get.OpenOf(ARow);
  if mOpen = TAtlasLeakOpen.Place then
  begin
    TAtlasIdeNavigation.GoToLocation(ARow.Place.FileName, ARow.Place.Line, ARow.Place.Character);
    Exit;
  end;
  if mOpen <> TAtlasLeakOpen.Site then
  begin
    Exit;
  end;
  mFrame := TAtlasDebugLeaksSlot.Get.SiteOf(ARow);
  mFile := mFrame.FileName;
  if not FileExists(mFile) then
  begin
    mFile := ProjectFileNamed(FProject, mFrame.FileName);
  end;
  if mFile <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(mFile, mFrame.Line - 1, 0);
  end;
end;

function ReadHistory(const AFileName: string): TAtlasLeakHistory;
begin
  Result := Default(TAtlasLeakHistory);
  if (AFileName <> '') and FileExists(AFileName) then
  begin
    try
      Result := TAtlasDebugLeaksSlot.Get.HistoryFromText(TFile.ReadAllText(AFileName, TEncoding.UTF8));
    except
      on EInOutError do
      begin
        Result := Default(TAtlasLeakHistory);
      end;
      on EFileStreamError do
      begin
        Result := Default(TAtlasLeakHistory);
      end;
    end;
  end;
end;

procedure WriteHistory(const AFileName: string; const AHistory: TAtlasLeakHistory);
begin
  if AFileName = '' then
  begin
    Exit;
  end;
  try
    ForceDirectories(ExtractFileDir(AFileName));
    TFile.WriteAllText(AFileName, TAtlasDebugLeaksSlot.Get.HistoryToText(AHistory), TEncoding.UTF8);
  except
    // Ohne schreibbaren Ordner gibt es keinen Vergleich; der Bericht bleibt sichtbar.
    on EInOutError do
    begin
      Exit;
    end;
    on EFileStreamError do
    begin
      Exit;
    end;
  end;
end;

class procedure TAtlasIdeDebugLeaks.Present;
var
  mPrevious: TAtlasLeakHistory;
begin
  mPrevious := ReadHistory(HistoryFile);
  FHistory := TAtlasDebugLeaksSlot.Get.Compared(mPrevious, TAtlasDebuggerSettings.Current.DebugLeakReportCompare);
  FEntries := TAtlasDebugLeaksSlot.Get.Compare(FCapture.Report, FHistory);
  FHistory := TAtlasDebugLeaksSlot.Get.NextHistory(FCapture.Report, mPrevious);
  WriteHistory(HistoryFile, FHistory);
  FPlaces := nil;
  FStatus := TAtlasLeakTexts.Summary(FCapture);
  if Assigned(FMessage) then
  begin
    FMessage(TAtlasLeaksStrings.Fmt(TAtlasLeaksTextId.LeaksFound, [TAtlasLeakTexts.LeakCount(FCapture)]));
  end;
  if TAtlasDebuggerSettings.Current.DebugLeakReportWindow then
  begin
    TAtlasIdeDebugLeaksWindow.Show;
  end;
  Refresh;
  if FCapture.Report.HasStacks then
  begin
    // Mit Stapeln markiert der Server die Erzeugungsstellen im Editor (#74); Kandidaten braucht es nicht.
    TAtlasIdeRuntimeReport.Mark(FScope, FProject, FCapture.Text);
  end
  else
  begin
    RequestCandidates;
  end;
end;

class procedure TAtlasIdeDebugLeaks.ToggleKnown(const AName: string);
begin
  FHistory := TAtlasDebugLeaksSlot.Get.MarkKnown(FHistory, AName, not FHistory.IsKnown(AName));
  WriteHistory(HistoryFile, FHistory);
  TAtlasDebugLeaksSlot.Get.ApplyKnown(FEntries, FHistory);
  Refresh;
end;

class procedure TAtlasIdeDebugLeaks.Start(const AScope: IAtlasModuleScope; const AMessage: TProc<string>);
begin
  FScope := AScope;
  FMessage := AMessage;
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
  TAtlasIdeDebugLeaksWindow.Prepare;
  TAtlasIdeDebugLeaksWindow.OnFrame :=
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
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugLeaks.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
    FListener := nil;
  end;
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  TAtlasIdeDebugLeaksWindow.Release;
  FScope := nil;
  FMessage := nil;
  FBox := Default(TAtlasLeakCapture);
  FCapture := Default(TAtlasLeakCapture);
  FEntries := nil;
  FPlaces := nil;
  FHistory := Default(TAtlasLeakHistory);
end;

class function TAtlasIdeDebugLeaks.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeDebugLeaks.ShowWindow;
begin
  TAtlasIdeDebugLeaksWindow.Show;
  Refresh;
end;

class procedure TAtlasIdeDebugLeaks.ThemeChanged;
begin
  TAtlasIdeDebugLeaksWindow.ApplyTheme;
end;

end.
