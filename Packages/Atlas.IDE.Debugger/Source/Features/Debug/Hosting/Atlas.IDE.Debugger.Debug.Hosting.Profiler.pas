/// <summary>Stichproben-Profiler (#2057) in der IDE: Der Server misst, das Plugin startet und beendet die Messung und
/// zeigt die Läufe.</summary>
/// <remarks>
/// Gemessen wird im Server (Win64, sieht auch 64-Bit-Programme); das Plugin startet und beendet die Messung und zeigt
/// die Läufe:
///   - „Mit Profil ausführen“ (RunWithProfile): aktives Projekt bei Bedarf
///     übersetzen, ohne Debugger mit seinen Startoptionen starten
///     (IAtlasDebugLaunchLogic.StartProgram) und atlas.server.profilerStart mit der Kennung.
///   - „Profil starten/beenden“ (Toggle): während eines Laufs
///     atlas.server.profilerStop, sonst atlas.server.profilerStart für das gerade debuggte
///     Programm.
///   - Solange ein Lauf geht, fragt ein Zeitgeber einmal je Sekunde
///     atlas.server.profilerStatus. Endet das Programm, schreibt der Server die Datei
///     selbst; das Fenster zeigt sie dann. Endet der Server (Neustart), hält er die
///     Messung als Erstes an und schreibt den Lauf; der neue Server kennt ihn nicht,
///     das Fenster zeigt dann den neuesten Lauf im Ordner.
///   - Fenster „Atlas: Profil“: die letzten fünf Läufe aus dem Ordner von
///     TAtlasProfileStore (die Datei liest das Plugin selbst), Methoden mit
///     Eigen- und Gesamtanteil, „Nur eigener Code“, Vergleich mit dem vorigen
///     Lauf, Doppelklick öffnet Datei und Zeile.
/// Antworten des Servers kommen über TAtlasDebugHost nur, solange der Scope des
/// Moduls offen ist (Regel 3). Nach Release misst ein laufendes Profil weiter,
/// bis das Programm endet; der Server schreibt die Datei dann selbst.
/// Gesichert über TAtlasFeature.Debugger. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Profiler;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Text.Profile,
  Atlas.IDE.Debugger.Debug.Contract.Profiler,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileFrame,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileWindow;

type
  TAtlasIdeDebugProfiler = class
  private
    FDebug: TAtlasDebugContext;
    FProfileWindow: TAtlasIdeDebugProfileWindow;
  public const
    cStatusIntervalMs = 1000;
    cRequestTimeoutMs = 15000;
  private type
    /// <summary>Besitzer des Zeitgebers (OnTimer braucht eine Methode eines Objekts).</summary>
    TTicker = class
    private
      FOwner: TAtlasIdeDebugProfiler;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugProfiler);
      /// <summary>Zeitgeber: fragt den Stand der Messung ab.</summary>
      procedure Tick(Sender: TObject);
    end;
    TRunState = record
      Running: Boolean;
      /// <summary>Eine Anfrage ist unterwegs; keine zweite.</summary>
      Busy: Boolean;
      ProcessId: Cardinal;
    end;
    TLoaded = record
      Path: string;
      Profile: TAtlasProfile;
    end;
  private
    FScopeOf: TFunc<IAtlasModuleScope>;
    FMessage: TProc<string>;
    FTicker: TTicker;
    FTimer: TTimer;
    FRun: TRunState;
    FRuns: TArray<string>;
    FCurrent: TLoaded;
    FPrevious: TLoaded;
    /// <summary>Schreibt AText in die Meldungsansicht.</summary>
    procedure Say(const AText: string);
    /// <summary>Schickt ACommand mit AArguments an den Server; ADone erhält die Antwort. False, wenn nichts gesendet
    /// wurde.</summary>
    function Request(const ACommand, AArguments: string; const ADone: TProc<string>): Boolean;
    /// <summary>Startet die Messung für ATarget.</summary>
    procedure StartFor(const ATarget: TAtlasProfilerTarget);
    /// <summary>Antwort auf den Start für den Prozess AProcessId: Messung läuft oder Meldung.</summary>
    procedure StartAnswered(const AJson: string; AProcessId: Cardinal);
    /// <summary>Beendet die Messung.</summary>
    procedure Stop;
    /// <summary>Antwort auf das Beenden: Datei melden und zeigen.</summary>
    procedure Stopped(const AJson: string);
    /// <summary>Fragt den Stand der Messung ab, wenn keine Anfrage offen ist.</summary>
    procedure PollStatus;
    /// <summary>Antwort auf die Standabfrage: Zwischenstand zeigen oder den beendeten Lauf übernehmen.</summary>
    procedure StatusArrived(const AJson: string);
    /// <summary>Lauf beendet: Fenster zeigen und AFile laden; ohne Datei den neuesten Lauf laden.</summary>
    procedure Finished(const AFile: string);
    /// <summary>Setzt den Zustand „Messung läuft“ in Zeitgeber und Fenster.</summary>
    procedure SetRunning(ARunning: Boolean);
    /// <summary>Ziel aus dem aktiven Projekt (Programm, Projekt, Plattform); False ohne Projekt.</summary>
    function TargetOfActiveProject(out ATarget: TAtlasProfilerTarget): Boolean;
    /// <summary>Aktives Projekt bei Bedarf übersetzen und ohne Debugger starten; False mit Meldung.</summary>
    function LaunchActiveProject(out ATarget: TAtlasProfilerTarget): Boolean;
    /// <summary>Lädt den Lauf APath in ALoaded, falls nicht schon geladen; sonst Meldung und False.</summary>
    function Load(const APath: string; var ALoaded: TLoaded): Boolean;
    /// <summary>Verbindet die Ereignisse des Fensters AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugProfileFrame);
    /// <summary>Zeigt den gewählten Lauf, auf Wunsch im Vergleich mit dem vorigen.</summary>
    procedure ShowRun;
    /// <summary>Öffnet die Quelle der Methode ARow; sonst Meldung.</summary>
    procedure OpenRow(const ARow: TAtlasProfileRow);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AProfileWindow: TAtlasIdeDebugProfileWindow);
    /// <summary>AScopeOf: Scope des Moduls für Antworten des Servers; AMessage: Zeile für die Meldungsansicht.
    /// </summary>
    procedure Start(const AScopeOf: TFunc<IAtlasModuleScope>; const AMessage: TProc<string>);
    /// <summary>Beendet den Teil: Zeitgeber freigeben, Ereignisse des Fensters lösen und Zustand vergessen.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>Verbirgt das Fenster, wenn der Profiler abgeschaltet ist.</summary>
    procedure ApplySettings;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    procedure ThemeChanged;
    /// <summary>Fenster „Atlas: Profil“ zeigen; ohne debug.profiler nur ein Hinweis.</summary>
    procedure ShowWindow;
    /// <summary>„Mit Profil ausführen“: startet das aktive Projekt mit Messung oder schaltet eine laufende Messung
    /// um.</summary>
    procedure RunWithProfile;
    /// <summary>Startet die Messung für den laufenden Prozess oder beendet sie.</summary>
    procedure Toggle;
    /// <summary>Läufe neu einlesen und ASelect (Pfad oder Dateiname; '' = neuester) zeigen.</summary>
    procedure Reload(const ASelect: string);
    /// <summary>Ordner der Profildateien (wie im Server: Atlas-Cache unter %LOCALAPPDATA%).</summary>
    class function Folder: string; static;
  end;

implementation

uses
  System.IOUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts,
  Atlas.Plugin.Calls.Optional;

{ TAtlasIdeDebugProfiler.TTicker }

constructor TAtlasIdeDebugProfiler.TTicker.Create(AOwner: TAtlasIdeDebugProfiler);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugProfiler.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.PollStatus);
end;

{ TAtlasIdeDebugProfiler }

constructor TAtlasIdeDebugProfiler.Create(ADebug: TAtlasDebugContext; AProfileWindow: TAtlasIdeDebugProfileWindow);
begin
  inherited Create;
  FDebug := ADebug;
  FProfileWindow := AProfileWindow;
end;

procedure TAtlasIdeDebugProfiler.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

function TAtlasIdeDebugProfiler.Request(const ACommand, AArguments: string;
  const ADone: TProc<string>): Boolean;
begin
  // Nebenläufig zu anderen Befehlen: Der Zeitgeber fragt den Status, während andere Fenster den Server fragen.
  Result := Assigned(FScopeOf) and FDebug.Host.RunServerCommand(FScopeOf(),
    ACommand, AArguments, cRequestTimeoutMs, ADone);
end;

procedure TAtlasIdeDebugProfiler.StartFor(const ATarget: TAtlasProfilerTarget);
var
  mPid: Cardinal;
begin
  // Der Server misst; läuft er noch nicht, startet ihn ActiveSession.
  if not FDebug.Host.StartSession() then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileServerFailed));
    Exit;
  end;
  mPid := ATarget.ProcessId;
  FRun.Busy := Request(cAtlasProfilerStartCommand, FDebug.RunLogic.Profiler.StartArguments(ATarget),
    procedure(AJson: string)
    begin
      StartAnswered(AJson, mPid);
    end);
  if not FRun.Busy then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileServerFailed));
  end;
end;

procedure TAtlasIdeDebugProfiler.StartAnswered(const AJson: string; AProcessId: Cardinal);
var
  mAnswer: TAtlasProfilerStartAnswer;
begin
  FRun.Busy := False;
  if not FDebug.RunLogic.Profiler.ReadStart(AJson, mAnswer) then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileServerFailed));
    Exit;
  end;
  FRun.ProcessId := AProcessId;
  Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileStarted, [AProcessId,
    TAtlasDebuggerSettings.Current.DebugProfilerIntervalMs]));
  if mAnswer.Routines = 0 then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileNoMap));
  end;
  SetRunning(True);
end;

procedure TAtlasIdeDebugProfiler.Stop;
begin
  FRun.Busy := Request(cAtlasProfilerStopCommand, cAtlasProfilerEmptyArguments,
    procedure(AJson: string)
    begin
      Stopped(AJson);
    end);
  if not FRun.Busy then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileServerFailed));
  end;
end;

procedure TAtlasIdeDebugProfiler.Stopped(const AJson: string);
var
  mAnswer: TAtlasProfilerStopAnswer;
begin
  FRun.Busy := False;
  if not FDebug.RunLogic.Profiler.ReadStop(AJson, mAnswer) then
  begin
    // Das Programm kann gerade geendet haben; dann kennt der Status die Datei.
    PollStatus;
    Exit;
  end;
  Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileStopped, [mAnswer.FileName, mAnswer.Samples]));
  SetRunning(False);
  Finished(FDebug.RunLogic.Profiler.ResultFile(mAnswer.Path, mAnswer.FileName));
end;

procedure TAtlasIdeDebugProfiler.PollStatus;
begin
  if FRun.Busy then
  begin
    Exit;
  end;
  FRun.Busy := Request(cAtlasProfilerStatusCommand, cAtlasProfilerEmptyArguments,
    procedure(AJson: string)
    begin
      StatusArrived(AJson);
    end);
end;

procedure TAtlasIdeDebugProfiler.StatusArrived(const AJson: string);
var
  mAnswer: TAtlasProfilerStatusAnswer;
  mFrame: TAtlasDebugProfileFrame;
begin
  FRun.Busy := False;
  if not FDebug.RunLogic.Profiler.ReadStatus(AJson, mAnswer) then
  begin
    Exit;
  end;
  if mAnswer.Running then
  begin
    mFrame := FProfileWindow.ExistingFrame;
    if mFrame <> nil then
    begin
      mFrame.SetSummary(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileRunning, [mAnswer.ProcessId,
        FormatFloat('0.0', mAnswer.ElapsedMs / 1000, FormatSettings), mAnswer.Samples]));
    end;
    Exit;
  end;
  // Das Programm ist geendet; der Server hat die Datei schon geschrieben. Ohne Datei hat ein neu gestarteter Server
  // geantwortet: Der vorige hat den Lauf beim Beenden geschrieben, Finished zeigt dann den neuesten.
  SetRunning(False);
  Finished(mAnswer.LastFile);
end;

procedure TAtlasIdeDebugProfiler.Finished(const AFile: string);
begin
  if AFile = '' then
  begin
    // Lauf über einen Neustart des Servers: Er liegt schon im Ordner, das offene Fenster zeigt den neuesten.
    Reload('');
    Exit;
  end;
  if TAtlasDebuggerSettings.Current.DebugProfiler then
  begin
    FProfileWindow.Show;
  end;
  Reload(AFile);
end;

procedure TAtlasIdeDebugProfiler.SetRunning(ARunning: Boolean);
var
  mFrame: TAtlasDebugProfileFrame;
begin
  FRun.Running := ARunning;
  if FTimer <> nil then
  begin
    FTimer.Enabled := ARunning;
  end;
  mFrame := FProfileWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.SetRunning(ARunning);
  end;
end;

{ Messung }

function TAtlasIdeDebugProfiler.TargetOfActiveProject(out ATarget: TAtlasProfilerTarget): Boolean;
var
  mProject: IOTAProject;
begin
  ATarget := Default(TAtlasProfilerTarget);
  ATarget.IntervalMs := TAtlasDebuggerSettings.Current.DebugProfilerIntervalMs;
  mProject := FDebug.Host.ActiveProject();
  Result := (mProject <> nil) and (mProject.ProjectOptions <> nil);
  if Result then
  begin
    ATarget.ProgramName := mProject.ProjectOptions.TargetName;
    ATarget.Project := mProject.FileName;
    ATarget.Platform := mProject.CurrentPlatform;
  end;
end;

function TAtlasIdeDebugProfiler.LaunchActiveProject(out ATarget: TAtlasProfilerTarget): Boolean;
var
  mProject: IOTAProject;
  mOptions: TAtlasStartOptions;
begin
  Result := False;
  if not TargetOfActiveProject(ATarget) then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileNoProject));
    Exit;
  end;
  mProject := FDebug.Host.ActiveProject();
  if (mProject.ProjectBuilder <> nil) and mProject.ProjectBuilder.ShouldBuild and
    not mProject.ProjectBuilder.BuildProject(cmOTAMake, True, True) then
  begin
    Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileBuildFailed, [ExtractFileName(ATarget.Project)]));
    Exit;
  end;
  if not FileExists(ATarget.ProgramName) then
  begin
    Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileNoExe, [ATarget.ProgramName]));
    Exit;
  end;
  // Ohne Konfiguration startet das Programm ohne Parameter im Ordner der EXE.
  if not FDebug.Host.ReadStartOptions(mProject, mOptions) then
  begin
    mOptions := Default(TAtlasStartOptions);
  end;
  ATarget.ProcessId := FDebug.RunLogic.Launch.StartProgram(ATarget.ProgramName, mOptions.Parameters,
    mOptions.WorkingDir, mOptions.Environment);
  Result := ATarget.ProcessId <> 0;
  if not Result then
  begin
    Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileStartFailed, [ExtractFileName(ATarget.ProgramName)]));
  end;
end;

function TAtlasIdeDebugProfiler.Load(const APath: string; var ALoaded: TLoaded): Boolean;
begin
  Result := FDebug.RunLogic.Profiler.IsLoaded(ALoaded.Path, APath);
  if Result then
  begin
    Exit;
  end;
  ALoaded := Default(TLoaded);
  Result := FileExists(APath) and TAtlasProfileJson.TryParse(TFile.ReadAllText(APath, TEncoding.UTF8),
    ALoaded.Profile);
  if Result then
  begin
    ALoaded.Path := APath;
  end
  else
  begin
    Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileUnreadable, [ExtractFileName(APath)]));
  end;
end;

procedure TAtlasIdeDebugProfiler.WireFrame(AFrame: TAtlasDebugProfileFrame);
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  AFrame.OnRunChange := ShowRun;
  AFrame.OnOptionsChange := ShowRun;
  AFrame.OnToggle := Toggle;
  AFrame.OnReload :=
    procedure
    begin
      Reload(FCurrent.Path);
    end;
  // Eigene anonyme Methode: OpenRow nimmt die Zeile als const, TProc<T> ohne (E2010 in Delphi).
  AFrame.OnOpen :=
    procedure(ARow: TAtlasProfileRow)
    begin
      OpenRow(ARow);
    end;
  AFrame.SetRunning(FRun.Running);
end;

procedure TAtlasIdeDebugProfiler.OpenRow(const ARow: TAtlasProfileRow);
var
  mPath: string;
begin
  if ARow.FileName = '' then
  begin
    Exit;
  end;
  mPath := FDebug.Sources.Resolve(ARow.FileName);
  if mPath = '' then
  begin
    Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileNoSource, [ARow.FileName]));
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(mPath, FDebug.RunLogic.Profiler.EditorLine(ARow.Line), 0);
end;

procedure TAtlasIdeDebugProfiler.Start(const AScopeOf: TFunc<IAtlasModuleScope>;
  const AMessage: TProc<string>);
begin
  FScopeOf := AScopeOf;
  FMessage := AMessage;
  if FTimer = nil then
  begin
    FTicker := TTicker.Create(Self);
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cStatusIntervalMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  FProfileWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugProfileFrame)
    begin
      WireFrame(AFrame);
    end;
  FProfileWindow.Prepare;
end;

procedure TAtlasIdeDebugProfiler.Release;
var
  mFrame: TAtlasDebugProfileFrame;
begin
  // Zuerst der Zeitgeber: Nach dem Abmelden darf keine Anfrage mehr gehen.
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  // Der Frame kann das Abmelden überleben (angedocktes Fenster): Ereignisse lösen.
  mFrame := FProfileWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnRunChange := nil;
    mFrame.OnOptionsChange := nil;
    mFrame.OnToggle := nil;
    mFrame.OnReload := nil;
    mFrame.OnOpen := nil;
  end;
  FProfileWindow.OnFrame := nil;
  FProfileWindow.Release;
  FRun := Default(TRunState);
  FRuns := nil;
  FCurrent := Default(TLoaded);
  FPrevious := Default(TLoaded);
  FScopeOf := nil;
  FMessage := nil;
end;

function TAtlasIdeDebugProfiler.Started: Boolean;
begin
  Result := FTimer <> nil;
end;

procedure TAtlasIdeDebugProfiler.ApplySettings;
begin
  if not TAtlasDebuggerSettings.Current.DebugProfiler then
  begin
    FProfileWindow.Hide;
  end;
end;

procedure TAtlasIdeDebugProfiler.ThemeChanged;
begin
  FProfileWindow.ApplyTheme;
end;

procedure TAtlasIdeDebugProfiler.ShowWindow;
begin
  if not (Started and TAtlasDebuggerSettings.Current.DebugProfiler) then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileOff));
    Exit;
  end;
  WireFrame(FProfileWindow.Show);
  Reload(FCurrent.Path);
end;

procedure TAtlasIdeDebugProfiler.RunWithProfile;
var
  mTarget: TAtlasProfilerTarget;
begin
  if FDebug.RunLogic.Profiler.ActsAsToggle(FRun.Busy, FRun.Running) then
  begin
    Toggle;
  end
  else if LaunchActiveProject(mTarget) then
  begin
    StartFor(mTarget);
  end;
end;

{ Anzeige }

procedure TAtlasIdeDebugProfiler.Toggle;
var
  mTarget: TAtlasProfilerTarget;
  mProcess: IOTAProcess;
  mPid: Cardinal;
begin
  mPid := 0;
  if not FRun.Busy and not FRun.Running and FDebug.Session.Active then
  begin
    mProcess := TAtlasIdeDebugSession.Process;
    if mProcess <> nil then
    begin
      mPid := mProcess.ProcessId;
    end;
  end;
  case FDebug.RunLogic.Profiler.Toggle(FRun.Busy, FRun.Running, mPid) of
    TAtlasProfilerToggle.Stop:
      Stop;
    TAtlasProfilerToggle.NoProcess:
      Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileNoProcess));
    TAtlasProfilerToggle.Start:
      begin
        TargetOfActiveProject(mTarget);
        mTarget.ProcessId := mPid;
        StartFor(mTarget);
      end;
  end;
end;

procedure TAtlasIdeDebugProfiler.Reload(const ASelect: string);
var
  mFrame: TAtlasDebugProfileFrame;
  mFiles, mTitles: TArray<string>;
  mIndex: Integer;
begin
  mFrame := FProfileWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mFiles := nil;
  if TDirectory.Exists(Folder) then
  begin
    mFiles := TDirectory.GetFiles(Folder, TAtlasProfileStore.cPrefix + '*.json');
  end;
  FRuns := TAtlasProfileStore.Newest(mFiles);
  SetLength(mTitles, Length(FRuns));
  for mIndex := 0 to High(FRuns) do
  begin
    mTitles[mIndex] := FDebug.RunLogic.Profiler.RunTitle(FRuns[mIndex]);
  end;
  mFrame.SetRuns(mTitles, FDebug.RunLogic.Profiler.SelectedRun(FRuns, ASelect));
  // Neu einlesen: Eine Datei gleichen Namens kann neu geschrieben sein.
  FCurrent := Default(TLoaded);
  FPrevious := Default(TLoaded);
  ShowRun;
end;

/// <summary>„App.exe · 980 Proben · 12,5 s · alle 10 ms“.</summary>
function SummaryOf(const AProfile: TAtlasProfile): string;
begin
  Result := TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileSummary, [ExtractFileName(AProfile.ProgramName),
    AProfile.Samples, FormatFloat('0.0', AProfile.DurationMs / 1000, FormatSettings), AProfile.IntervalMs]);
end;

{ TAtlasIdeDebugProfiler }

procedure TAtlasIdeDebugProfiler.ShowRun;
var
  mFrame: TAtlasDebugProfileFrame;
  mPrevious: string;
begin
  mFrame := FProfileWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if (mFrame.RunIndex < 0) or (mFrame.RunIndex > High(FRuns)) or not Load(FRuns[mFrame.RunIndex], FCurrent) then
  begin
    mFrame.ShowRows(nil, False);
    mFrame.SetSummary(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileEmpty));
    Exit;
  end;
  mPrevious := '';
  if mFrame.CompareWanted then
  begin
    mPrevious := FDebug.RunLogic.Profiler.PreviousRun(FRuns, FCurrent.Path);
  end;
  if (mPrevious <> '') and Load(mPrevious, FPrevious) then
  begin
    mFrame.ShowRows(FDebug.RunLogic.Profiler.CompareRows(FPrevious.Profile, FCurrent.Profile, mFrame.OwnOnly,
      FormatSettings), True);
    mFrame.SetSummary(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileCompareSummary,
      [FDebug.RunLogic.Profiler.RunTitle(FPrevious.Path), FDebug.RunLogic.Profiler.RunTitle(FCurrent.Path)]));
    Exit;
  end;
  mFrame.ShowRows(FDebug.RunLogic.Profiler.MethodRows(FCurrent.Profile, mFrame.OwnOnly, FormatSettings), False);
  if mFrame.CompareWanted then
  begin
    mFrame.SetSummary(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileNoPrevious));
  end
  else
  begin
    mFrame.SetSummary(SummaryOf(FCurrent.Profile));
  end;
end;

class function TAtlasIdeDebugProfiler.Folder: string;
begin
  Result := TAtlasProfileStore.Folder(TPath.Combine(TPath.GetCachePath, 'Atlas'));
end;

end.
