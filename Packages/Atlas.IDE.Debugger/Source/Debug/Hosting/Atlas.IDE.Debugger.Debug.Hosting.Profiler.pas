/// <summary>Stichproben-Profiler (#2057) in der IDE: Der Server misst, das Plugin startet und beendet die Messung und
/// zeigt die Läufe.</summary>
/// <remarks>
/// Stichproben-Profiler (#2057) in der IDE. Gemessen wird im Server (Win64,
/// sieht auch 64-Bit-Programme); das Plugin startet und beendet die Messung
/// und zeigt die Läufe:
///   - „Mit Profil ausführen“ (RunWithProfile): aktives Projekt bei Bedarf
///     übersetzen, ohne Debugger mit seinen Startoptionen starten
///     (TAtlasIdeLaunchProcesses) und atlas.server.profilerStart mit der Kennung.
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
  Atlas.IDE.Debugger.Debug.Hosting.ProfileFrame;

type
  TAtlasIdeDebugProfiler = class
  public const
    cStatusIntervalMs = 1000;
    cRequestTimeoutMs = 15000;
  private type
    /// <summary>Besitzer des Zeitgebers (OnTimer braucht eine Methode eines Objekts).</summary>
    TTicker = class
    public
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
  private class var
    FScopeOf: TFunc<IAtlasModuleScope>;
    FMessage: TProc<string>;
    FTicker: TTicker;
    FTimer: TTimer;
    FRun: TRunState;
    FRuns: TArray<string>;
    FCurrent: TLoaded;
    FPrevious: TLoaded;
    /// <summary>Schreibt AText in die Meldungsansicht.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Schickt ACommand mit AArguments an den Server; ADone erhält die Antwort. False, wenn nichts gesendet
    /// wurde.</summary>
    class function Request(const ACommand, AArguments: string; const ADone: TProc<string>): Boolean; static;
    /// <summary>Startet die Messung für ATarget.</summary>
    class procedure StartFor(const ATarget: TAtlasProfilerTarget); static;
    /// <summary>Antwort auf den Start für den Prozess AProcessId: Messung läuft oder Meldung.</summary>
    class procedure StartAnswered(const AJson: string; AProcessId: Cardinal); static;
    /// <summary>Beendet die Messung.</summary>
    class procedure Stop; static;
    /// <summary>Antwort auf das Beenden: Datei melden und zeigen.</summary>
    class procedure Stopped(const AJson: string); static;
    /// <summary>Fragt den Stand der Messung ab, wenn keine Anfrage offen ist.</summary>
    class procedure PollStatus; static;
    /// <summary>Antwort auf die Standabfrage: Zwischenstand zeigen oder den beendeten Lauf übernehmen.</summary>
    class procedure StatusArrived(const AJson: string); static;
    /// <summary>Lauf beendet: Fenster zeigen und AFile laden; ohne Datei den neuesten Lauf laden.</summary>
    class procedure Finished(const AFile: string); static;
    /// <summary>Setzt den Zustand „Messung läuft“ in Zeitgeber und Fenster.</summary>
    class procedure SetRunning(ARunning: Boolean); static;
    /// <summary>Ziel aus dem aktiven Projekt (Programm, Projekt, Plattform); False ohne Projekt.</summary>
    class function TargetOfActiveProject(out ATarget: TAtlasProfilerTarget): Boolean; static;
    /// <summary>Aktives Projekt bei Bedarf übersetzen und ohne Debugger starten; False mit Meldung.</summary>
    class function LaunchActiveProject(out ATarget: TAtlasProfilerTarget): Boolean; static;
    /// <summary>Lädt den Lauf APath in ALoaded, falls nicht schon geladen; sonst Meldung und False.</summary>
    class function Load(const APath: string; var ALoaded: TLoaded): Boolean; static;
    /// <summary>Verbindet die Ereignisse des Fensters AFrame.</summary>
    class procedure WireFrame(AFrame: TAtlasDebugProfileFrame); static;
    /// <summary>Zeigt den gewählten Lauf, auf Wunsch im Vergleich mit dem vorigen.</summary>
    class procedure ShowRun; static;
    /// <summary>Öffnet die Quelle der Methode ARow; sonst Meldung.</summary>
    class procedure OpenRow(const ARow: TAtlasProfileRow); static;
  public
    /// <summary>AScopeOf: Scope des Moduls für Antworten des Servers; AMessage: Zeile für die Meldungsansicht.
    /// </summary>
    class procedure Start(const AScopeOf: TFunc<IAtlasModuleScope>; const AMessage: TProc<string>); static;
    /// <summary>Beendet den Teil: Zeitgeber freigeben, Ereignisse des Fensters lösen und Zustand vergessen.</summary>
    class procedure Release; static;
    /// <summary>Teil gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Verbirgt das Fenster, wenn der Profiler abgeschaltet ist.</summary>
    class procedure ApplySettings; static;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Fenster „Atlas: Profil“ zeigen; ohne debug.profiler nur ein Hinweis.</summary>
    class procedure ShowWindow; static;
    /// <summary>„Mit Profil ausführen“: startet das aktive Projekt mit Messung oder schaltet eine laufende Messung
    /// um.</summary>
    class procedure RunWithProfile; static;
    /// <summary>Startet die Messung für den laufenden Prozess oder beendet sie.</summary>
    class procedure Toggle; static;
    /// <summary>Läufe neu einlesen und ASelect (Pfad oder Dateiname; '' = neuester) zeigen.</summary>
    class procedure Reload(const ASelect: string); static;
    /// <summary>Ordner der Profildateien (wie im Server: Atlas-Cache unter %LOCALAPPDATA%).</summary>
    class function Folder: string; static;
  end;

implementation

uses
  System.IOUtils,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.LaunchProbe,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

{ TAtlasIdeDebugProfiler.TTicker }

procedure TAtlasIdeDebugProfiler.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugProfiler.PollStatus);
end;

{ TAtlasIdeDebugProfiler }

class procedure TAtlasIdeDebugProfiler.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

class function TAtlasIdeDebugProfiler.Request(const ACommand, AArguments: string;
  const ADone: TProc<string>): Boolean;
begin
  // Nebenläufig zu anderen Befehlen: Der Zeitgeber fragt den Status, während andere Fenster den Server fragen.
  Result := Assigned(FScopeOf) and TAtlasDebugHostSlot.Get.RunServerCommand(FScopeOf(),
    ACommand, AArguments, cRequestTimeoutMs, ADone);
end;

class procedure TAtlasIdeDebugProfiler.StartFor(const ATarget: TAtlasProfilerTarget);
var
  mPid: Cardinal;
begin
  // Der Server misst; läuft er noch nicht, startet ihn ActiveSession.
  if not TAtlasDebugHostSlot.Get.StartSession() then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileServerFailed));
    Exit;
  end;
  mPid := ATarget.ProcessId;
  FRun.Busy := Request(cAtlasProfilerStartCommand, TAtlasDebugProfilerSlot.Get.StartArguments(ATarget),
    procedure(AJson: string)
    begin
      StartAnswered(AJson, mPid);
    end);
  if not FRun.Busy then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileServerFailed));
  end;
end;

class procedure TAtlasIdeDebugProfiler.StartAnswered(const AJson: string; AProcessId: Cardinal);
var
  mAnswer: TAtlasProfilerStartAnswer;
begin
  FRun.Busy := False;
  if not TAtlasDebugProfilerSlot.Get.ReadStart(AJson, mAnswer) then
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

class procedure TAtlasIdeDebugProfiler.Stop;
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

class procedure TAtlasIdeDebugProfiler.Stopped(const AJson: string);
var
  mAnswer: TAtlasProfilerStopAnswer;
begin
  FRun.Busy := False;
  if not TAtlasDebugProfilerSlot.Get.ReadStop(AJson, mAnswer) then
  begin
    // Das Programm kann gerade geendet haben; dann kennt der Status die Datei.
    PollStatus;
    Exit;
  end;
  Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileStopped, [mAnswer.FileName, mAnswer.Samples]));
  SetRunning(False);
  Finished(TAtlasDebugProfilerSlot.Get.ResultFile(mAnswer.Path, mAnswer.FileName));
end;

class procedure TAtlasIdeDebugProfiler.PollStatus;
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

class procedure TAtlasIdeDebugProfiler.StatusArrived(const AJson: string);
var
  mAnswer: TAtlasProfilerStatusAnswer;
  mFrame: TAtlasDebugProfileFrame;
begin
  FRun.Busy := False;
  if not TAtlasDebugProfilerSlot.Get.ReadStatus(AJson, mAnswer) then
  begin
    Exit;
  end;
  if mAnswer.Running then
  begin
    mFrame := TAtlasIdeDebugProfileWindow.ExistingFrame;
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

class procedure TAtlasIdeDebugProfiler.Finished(const AFile: string);
begin
  if AFile = '' then
  begin
    // Lauf über einen Neustart des Servers: Er liegt schon im Ordner, das offene Fenster zeigt den neuesten.
    Reload('');
    Exit;
  end;
  if TAtlasDebuggerSettings.Current.DebugProfiler then
  begin
    TAtlasIdeDebugProfileWindow.Show;
  end;
  Reload(AFile);
end;

class procedure TAtlasIdeDebugProfiler.SetRunning(ARunning: Boolean);
var
  mFrame: TAtlasDebugProfileFrame;
begin
  FRun.Running := ARunning;
  if FTimer <> nil then
  begin
    FTimer.Enabled := ARunning;
  end;
  mFrame := TAtlasIdeDebugProfileWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.SetRunning(ARunning);
  end;
end;

{ Messung }

class function TAtlasIdeDebugProfiler.TargetOfActiveProject(out ATarget: TAtlasProfilerTarget): Boolean;
var
  mProject: IOTAProject;
begin
  ATarget := Default(TAtlasProfilerTarget);
  ATarget.IntervalMs := TAtlasDebuggerSettings.Current.DebugProfilerIntervalMs;
  mProject := TAtlasDebugHostSlot.Get.ActiveProject();
  Result := (mProject <> nil) and (mProject.ProjectOptions <> nil);
  if Result then
  begin
    ATarget.ProgramName := mProject.ProjectOptions.TargetName;
    ATarget.Project := mProject.FileName;
    ATarget.Platform := mProject.CurrentPlatform;
  end;
end;

class function TAtlasIdeDebugProfiler.LaunchActiveProject(out ATarget: TAtlasProfilerTarget): Boolean;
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
  mProject := TAtlasDebugHostSlot.Get.ActiveProject();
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
  if not TAtlasDebugHostSlot.Get.ReadStartOptions(mProject, mOptions) then
  begin
    mOptions := Default(TAtlasStartOptions);
  end;
  ATarget.ProcessId := TAtlasIdeLaunchProcesses.Start(ATarget.ProgramName, mOptions.Parameters, mOptions.WorkingDir,
    TAtlasStartProfiles.DecodeEnvironment(mOptions.Environment));
  Result := ATarget.ProcessId <> 0;
  if not Result then
  begin
    Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileStartFailed, [ExtractFileName(ATarget.ProgramName)]));
  end;
end;

class function TAtlasIdeDebugProfiler.Load(const APath: string; var ALoaded: TLoaded): Boolean;
begin
  Result := TAtlasDebugProfilerSlot.Get.IsLoaded(ALoaded.Path, APath);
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

class procedure TAtlasIdeDebugProfiler.WireFrame(AFrame: TAtlasDebugProfileFrame);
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

class procedure TAtlasIdeDebugProfiler.OpenRow(const ARow: TAtlasProfileRow);
var
  mPath: string;
begin
  if ARow.FileName = '' then
  begin
    Exit;
  end;
  mPath := TAtlasIdeDebugSources.Resolve(ARow.FileName);
  if mPath = '' then
  begin
    Say(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileNoSource, [ARow.FileName]));
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(mPath, TAtlasDebugProfilerSlot.Get.EditorLine(ARow.Line), 0);
end;

class procedure TAtlasIdeDebugProfiler.Start(const AScopeOf: TFunc<IAtlasModuleScope>;
  const AMessage: TProc<string>);
begin
  FScopeOf := AScopeOf;
  FMessage := AMessage;
  if FTimer = nil then
  begin
    FTicker := TTicker.Create;
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cStatusIntervalMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  TAtlasIdeDebugProfileWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugProfileFrame)
    begin
      WireFrame(AFrame);
    end;
  TAtlasIdeDebugProfileWindow.Prepare;
end;

class procedure TAtlasIdeDebugProfiler.Release;
var
  mFrame: TAtlasDebugProfileFrame;
begin
  // Zuerst der Zeitgeber: Nach dem Abmelden darf keine Anfrage mehr gehen.
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  // Der Frame kann das Abmelden überleben (angedocktes Fenster): Ereignisse lösen.
  mFrame := TAtlasIdeDebugProfileWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnRunChange := nil;
    mFrame.OnOptionsChange := nil;
    mFrame.OnToggle := nil;
    mFrame.OnReload := nil;
    mFrame.OnOpen := nil;
  end;
  TAtlasIdeDebugProfileWindow.OnFrame := nil;
  TAtlasIdeDebugProfileWindow.Release;
  FRun := Default(TRunState);
  FRuns := nil;
  FCurrent := Default(TLoaded);
  FPrevious := Default(TLoaded);
  FScopeOf := nil;
  FMessage := nil;
end;

class function TAtlasIdeDebugProfiler.Started: Boolean;
begin
  Result := FTimer <> nil;
end;

class procedure TAtlasIdeDebugProfiler.ApplySettings;
begin
  if not TAtlasDebuggerSettings.Current.DebugProfiler then
  begin
    TAtlasIdeDebugProfileWindow.Hide;
  end;
end;

class procedure TAtlasIdeDebugProfiler.ThemeChanged;
begin
  TAtlasIdeDebugProfileWindow.ApplyTheme;
end;

class procedure TAtlasIdeDebugProfiler.ShowWindow;
begin
  if not (Started and TAtlasDebuggerSettings.Current.DebugProfiler) then
  begin
    Say(TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileOff));
    Exit;
  end;
  WireFrame(TAtlasIdeDebugProfileWindow.Show);
  Reload(FCurrent.Path);
end;

class procedure TAtlasIdeDebugProfiler.RunWithProfile;
var
  mTarget: TAtlasProfilerTarget;
begin
  if TAtlasDebugProfilerSlot.Get.ActsAsToggle(FRun.Busy, FRun.Running) then
  begin
    Toggle;
  end
  else if LaunchActiveProject(mTarget) then
  begin
    StartFor(mTarget);
  end;
end;

{ Anzeige }

class procedure TAtlasIdeDebugProfiler.Toggle;
var
  mTarget: TAtlasProfilerTarget;
  mProcess: IOTAProcess;
  mPid: Cardinal;
begin
  mPid := 0;
  if not FRun.Busy and not FRun.Running and TAtlasIdeDebugSession.Active then
  begin
    mProcess := TAtlasIdeDebugSession.Process;
    if mProcess <> nil then
    begin
      mPid := mProcess.ProcessId;
    end;
  end;
  case TAtlasDebugProfilerSlot.Get.Toggle(FRun.Busy, FRun.Running, mPid) of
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

class procedure TAtlasIdeDebugProfiler.Reload(const ASelect: string);
var
  mFrame: TAtlasDebugProfileFrame;
  mFiles, mTitles: TArray<string>;
  mIndex: Integer;
begin
  mFrame := TAtlasIdeDebugProfileWindow.ExistingFrame;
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
    mTitles[mIndex] := TAtlasDebugProfilerSlot.Get.RunTitle(FRuns[mIndex]);
  end;
  mFrame.SetRuns(mTitles, TAtlasDebugProfilerSlot.Get.SelectedRun(FRuns, ASelect));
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

class procedure TAtlasIdeDebugProfiler.ShowRun;
var
  mFrame: TAtlasDebugProfileFrame;
  mPrevious: string;
begin
  mFrame := TAtlasIdeDebugProfileWindow.ExistingFrame;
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
    mPrevious := TAtlasDebugProfilerSlot.Get.PreviousRun(FRuns, FCurrent.Path);
  end;
  if (mPrevious <> '') and Load(mPrevious, FPrevious) then
  begin
    mFrame.ShowRows(TAtlasDebugProfilerSlot.Get.CompareRows(FPrevious.Profile, FCurrent.Profile, mFrame.OwnOnly,
      FormatSettings), True);
    mFrame.SetSummary(TAtlasProfileStrings.Fmt(TAtlasProfileTextId.ProfileCompareSummary,
      [TAtlasDebugProfilerSlot.Get.RunTitle(FPrevious.Path), TAtlasDebugProfilerSlot.Get.RunTitle(FCurrent.Path)]));
    Exit;
  end;
  mFrame.ShowRows(TAtlasDebugProfilerSlot.Get.MethodRows(FCurrent.Profile, mFrame.OwnOnly, FormatSettings), False);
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
