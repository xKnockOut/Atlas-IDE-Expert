/// <summary>Einzelnen DUnitX-Test im Debugger starten bzw. ohne Debugger ausführen: Ablauf in der IDE.</summary>
/// <remarks>
/// Einzelnen DUnitX-Test im Debugger starten bzw. ohne Debugger ausführen
/// (#585). Auswahl, Filter und Startparameter in Atlas.IDE.Tests.Testing.Debug.
/// Ablauf von „Test debuggen“ (Code Lens, Befehl „Test am Cursor debuggen“,
/// Kontextmenü, Willkommensseite #763):
/// 1. Testprojekt über den Läufer (#69): das Projekt der Testunit, sonst das
///    aktive bzw. das der Gruppe; bei mehreren fragt Atlas einmal und merkt
///    sich die Wahl.
/// 2. Bauen (make über den Build-Dienst #261; das Ende meldet der
///    Ereignisdienst #527). Ohne Build-Dienst baut „Start“ der IDE selbst.
/// 3. Aktives Projekt merken; Startparameter vorübergehend auf
///    --run:&lt;Namen&gt; --exitbehavior:Continue --xmlfile:&lt;temp&gt; setzen und „Start“
///    auslösen, beides über die Startprofile (#575, RunTemporary).
/// 4. Mit debug.testBreakAtStart: einmaliger Haltepunkt an der ersten
///    Anweisung der Methode (nur wenn dort noch keiner steht); beim ersten Halt
///    entfernt Atlas ihn wieder.
/// 5. Ein Zeitgeber wartet auf den Prozess und auf sein Ende; dann stellt Atlas
///    Startparameter und aktives Projekt wieder her und meldet das Ergebnis aus
///    dem XML-Bericht wie „Tests ausführen“. Startet kein Prozess innerhalb von
///    60 s, stellt Atlas ebenfalls zurück.
/// „Test ausführen“ läuft ohne Debugger über den Läufer (#69).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Tests.Testing.Debugger;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.Debug,
  Atlas.IDE.Tests.Testing.Runner;

type
  TAtlasIdeTestDebugger = class
  private type
    {$SCOPEDENUMS ON}
    TPhase = (Idle, Building, Starting, Running);
    {$SCOPEDENUMS OFF}
    /// <summary>Lebt, solange der Debugger-Teil lebt; Rückrufe prüfen es.</summary>
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
  private const
    cTickMs = 250;
  private
    FTests: TAtlasIdeTests;
    FAlive: TAlive;
    FAliveRef: IInterface;
    FTimer: IAtlasTestsTicker;
    FPhase: TPhase;
    FTarget: TAtlasTestTarget;
    FSelection: TAtlasTestSelection;
    FUnitFile: string;
    FPreviousProject: string;
    FXmlFile: string;
    FBreakpoint: IInterface;
    FStartedAt: UInt64;
    /// <summary>Seit wann der Prozess läuft (ohne Halt) und nach wie vielen Millisekunden Atlas ihn anhält (0 = nie,
    /// #2397); FPaused: Atlas hat schon angehalten.</summary>
    FRunningAt: UInt64;
    FPauseAfterMs: UInt64;
    FPaused: Boolean;
    /// <summary>Takt: je nach Phase den Start oder den laufenden Prozess verfolgen.</summary>
    procedure Tick;
    /// <summary>Takt beim Start: Prozess läuft im Debugger, ist schon fertig (Bericht da) oder die Wartezeit ist
    /// um.</summary>
    procedure TickStarting;
    /// <summary>Takt im Lauf: Endet der Prozess, ist der Lauf beendet.</summary>
    procedure TickRunning;
    /// <summary>Bauen bzw. starten; False mit Grund, wenn es nicht geht (beschäftigt, Plattform, Build abgelehnt).
    /// </summary>
    function Prepare(const AProject: string; out AReason: string): Boolean;
    /// <summary>Build anstossen; False mit Grund, wenn der Build-Dienst ablehnt.</summary>
    function StartBuild(out AReason: string): Boolean;
    /// <summary>Ende des Builds: bei Erfolg die EXE AOutputFile starten, sonst den Grund AError melden.</summary>
    procedure BuildDone(ASucceeded: Boolean; const AOutputFile, AError: string);
    /// <summary>Test-EXE AExecutable (leer = die bekannte) mit den Startparametern im Debugger starten.</summary>
    procedure Launch(const AExecutable: string);
    /// <summary>Lauf beenden: Haltepunkt entfernen, vorübergehende Parameter zurücksetzen und das aktive Projekt
    /// wiederherstellen.</summary>
    procedure Finish(AStarted: Boolean);
    /// <summary>Einmaligen Haltepunkt an der Zielzeile setzen (bei einer Ausnahme in deren Datei).</summary>
    procedure SetBreakpoint;
    /// <summary>Einmaligen Haltepunkt entfernen, wenn er gesetzt ist.</summary>
    procedure RemoveBreakpoint;
    /// <summary>Vorher aktives Projekt wieder aktivieren.</summary>
    procedure RestoreActiveProject;
    /// <summary>AText melden; liefert immer False (für Exit mit Meldung).</summary>
    function Say(const AText: string): Boolean;
    /// <summary>Läuft ein Prozess im Debugger?</summary>
    class function Debugging: Boolean; static;
  public
    /// <summary>ATests gehört dem Aufrufer und lebt länger als dieses Objekt.</summary>
    constructor Create(ATests: TAtlasIdeTests);
    destructor Destroy; override;
    /// <summary>Datei und Test am Cursor der oberen Editoransicht; False mit Meldung.</summary>
    function AtCursor(out AFileName: string; out ASelection: TAtlasTestSelection): Boolean;
    /// <summary>Test ASelection aus der Testunit AFileName im Debugger starten (Code Lens).</summary>
    procedure Debug(const AFileName: string; const ASelection: TAtlasTestSelection);
    /// <summary>Test ASelection aus AFileName ohne Debugger ausführen (Ergebnis wie #69).</summary>
    procedure Run(const AFileName: string; const ASelection: TAtlasTestSelection);
    /// <summary>Befehl und Kontextmenü: Test am Cursor im Debugger.</summary>
    procedure DebugAtCursor;
    /// <summary>Befehl und Kontextmenü: Test am Cursor ohne Debugger.</summary>
    procedure RunAtCursor;
    /// <summary>Für die Willkommensseite (#763, „Im Debugger“): Test AFullName (Unit.Fixture.Methode[.Fall]) des
    /// geöffneten Testprojekts AProject im Debugger starten. False mit Grund, wenn das Projekt nicht offen ist oder
    /// den Test nicht enthält.</summary>
    function DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
    /// <summary>Wie DebugByName; mit den Tests AAlso (volle Namen, #2400: Verursacher) im selben Lauf vor dem Test.
    /// Der Haltepunkt bleibt am Anfang von AFullName.</summary>
    function DebugByNameWith(const AProject, AFullName: string; const AAlso: TArray<string>;
      out AReason: string): Boolean;
    /// <summary>Wie DebugByName für einen hängenden Test (#2397): Läuft er nach ALimitSec Sekunden (0 = nie) noch,
    /// hält Atlas den Prozess an, damit der Stapel zeigt, worauf er wartet.</summary>
    function DebugHungTest(const AProject, AFullName: string; ALimitSec: Integer; out AReason: string): Boolean;
    /// <summary>Für die Willkommensseite (#763, Doppelklick auf einen Fehlschlag vom Build-Server): Datei und
    /// Zeile (ab 1, Methodenkopf) des Tests AFullName (Unit.Fixture.Methode[.Fall] bzw. Fixture.Methode) im
    /// Testprojekt AProject (offen oder neben der .dproj). False ohne Fundstelle.</summary>
    class function LocateByName(const AProject, AFullName: string; out AFileName: string;
      out ALine: Integer): Boolean; static;
    /// <summary>Eine Sitzung (Build, Start oder Lauf) ist im Gange.</summary>
    function Busy: Boolean;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tests.Testing.Settings,
  Atlas.IDE.Tests.Testing.Texts,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Host,
  Atlas.Text.Lines,
  Atlas.Text.DUnitX,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tests.Testing.Projects,
  Atlas.Text.Files;

function ProjectName(const AFileName: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AFileName), '');
end;

{ TAtlasIdeTestDebugger }

constructor TAtlasIdeTestDebugger.Create(ATests: TAtlasIdeTests);
begin
  inherited Create;
  FTests := ATests;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  FTimer := TAtlasTestsHost.Ide.NewTicker(cTickMs, Tick);
end;

destructor TAtlasIdeTestDebugger.Destroy;
var
  mChanged: Boolean;
begin
  FAlive.Alive := False;
  FTimer := nil;
  // Beim Entladen mitten in einer Sitzung: Haltepunkt weg, Startparameter zurück (sonst beim nächsten Mal über
  // den Eintrag in der lokalen Datei der Startprofile).
  if FPhase in [TPhase.Starting, TPhase.Running] then
  begin
    RemoveBreakpoint;
    if not Debugging then
    begin
      TAtlasTestsHost.EndTemporary(FTarget.Project, mChanged);
    end;
  end;
  if FPhase <> TPhase.Idle then
  begin
    FTests.Debugging := False;
  end;
  FAliveRef := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTestDebugger.Tick;
begin
  case FPhase of
    TPhase.Starting:
      TickStarting;
    TPhase.Running:
      TickRunning;
  else
    // Ruhend bzw. beim Bauen wartet der Takt.
  end;
end;

procedure TAtlasIdeTestDebugger.TickStarting;
var
  mProcesses: Integer;
begin
  mProcesses := 0;
  if Debugging then
  begin
    mProcesses := 1;
  end;
  case TAtlasTestDebug.WaitStep(mProcesses, (FXmlFile <> '') and FileExists(FXmlFile),
    TAtlasTicks.Since(FStartedAt)) of
    TAtlasTestDebugWait.Running:
      begin
        FPhase := TPhase.Running;
        FRunningAt := TAtlasTicks.Now;
      end;
    TAtlasTestDebugWait.Finished:
      Finish(True);
    TAtlasTestDebugWait.TimedOut:
      Finish(False);
  end;
end;

procedure TAtlasIdeTestDebugger.TickRunning;
var
  mStopped: Boolean;
begin
  if not Debugging then
  begin
    Finish(True);
    Exit;
  end;
  mStopped := TAtlasTestsHost.Ide.ProcessStopped;
  // Einmaliger Haltepunkt: nach dem ersten Halt entfernen.
  if (FBreakpoint <> nil) and mStopped then
  begin
    RemoveBreakpoint;
  end;
  // Die Zeitgrenze zählt nur, solange der Test läuft: ein Halt (Haltepunkt, Benutzer) beginnt sie neu.
  if mStopped then
  begin
    FRunningAt := TAtlasTicks.Now;
  end;
  if TAtlasTestDebug.PauseDue(FPauseAfterMs, TAtlasTicks.Since(FRunningAt), mStopped, FPaused) then
  begin
    FPaused := True;
    TAtlasTestsHost.Ide.PauseProcess;
    Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.HangDebugPaused,
      [FSelection.Caption, Integer(FPauseAfterMs div 1000)]));
  end;
end;

function TAtlasIdeTestDebugger.Prepare(const AProject: string; out AReason: string): Boolean;
begin
  AReason := '';
  Result := False;
  if Busy or FTests.Busy or Debugging then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsDebugBusy);
    Exit;
  end;
  FTarget := TAtlasIdeTests.TargetOf(AProject, FSelection.Names);
  if not TAtlasTestRun.CanRun(FTarget.Platform) then
  begin
    AReason := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsPlatform,
      [ProjectName(FTarget.Project), FTarget.Platform]);
    Exit;
  end;
  Result := True;
  FPreviousProject := TAtlasIdeFiles.ActiveProjectFile;
  FPhase := TPhase.Building;
  FTests.Debugging := True;
  // Ohne Build-Dienst baut „Start“ der IDE selbst.
  if not FTests.CanBuild then
  begin
    Launch('');
  end
  else if not StartBuild(AReason) then
  begin
    FPhase := TPhase.Idle;
    FTests.Debugging := False;
    Result := False;
  end;
end;

function TAtlasIdeTestDebugger.StartBuild(out AReason: string): Boolean;
var
  mAlive: TAlive;
  mKeep: IInterface;
  mReason: string;
begin
  AReason := '';
  mAlive := FAlive;
  mKeep := FAliveRef;
  Result := FTests.BuildProject(FTarget.Project,
    procedure(ASucceeded: Boolean; const AOutputFile, AError: string)
    begin
      if (mKeep <> nil) and mAlive.Alive and (FPhase = TPhase.Building) then
      begin
        BuildDone(ASucceeded, AOutputFile, AError);
      end;
    end, mReason);
  if not Result then
  begin
    AReason := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBuildRefused, [ProjectName(FTarget.Project), mReason]);
  end;
end;

procedure TAtlasIdeTestDebugger.BuildDone(ASucceeded: Boolean; const AOutputFile, AError: string);
var
  mOutputFile: string;
begin
  mOutputFile := AOutputFile;
  case TAtlasTestDebug.BuildStep(ASucceeded, AError) of
    TAtlasTestBuildStep.Refused:
      begin
        Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBuildRefused, [ProjectName(FTarget.Project), AError]));
        Finish(False);
      end;
    TAtlasTestBuildStep.Failed:
      begin
        Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBuildFailed, [ProjectName(FTarget.Project)]));
        Finish(False);
      end;
  else
    TAtlasGuard.Run(TAtlasFeature.Build,
      procedure
      begin
        Launch(mOutputFile);
      end);
  end;
end;

procedure TAtlasIdeTestDebugger.Launch(const AExecutable: string);
var
  mNames: TArray<string>;
  mXmlFile, mReason: string;
begin
  if AExecutable <> '' then
  begin
    FTarget.Executable := AExecutable;
  end;
  if Debugging then
  begin
    Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsDebugRunning));
    Finish(False);
    Exit;
  end;
  mNames := FSelection.Names;
  mXmlFile := TPath.Combine(TPath.GetTempPath, 'atlas-debug-' +
    TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '') + '.xml');
  FXmlFile := mXmlFile;
  if TAtlasTestDebug.BreakWanted(TAtlasTestingSettings.Current, FSelection) then
  begin
    SetBreakpoint;
  end;
  Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsDebugStarted, [ProjectName(FTarget.Project), FSelection.Caption,
    FTarget.Configuration, FTarget.Platform]));
  FPhase := TPhase.Starting;
  FStartedAt := TAtlasTicks.Now;
  if not TAtlasTestsHost.RunTemporary(FTarget.Project,
    function(AExisting: string): string
    begin
      Result := TAtlasTestDebug.Parameters(AExisting, mNames, mXmlFile);
    end, True, mReason) then
  begin
    Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsDebugFailed, [ProjectName(FTarget.Project), mReason]));
    // RunTemporary hat die Parameter schon zurückgestellt, das aktive Projekt aber vielleicht gewechselt.
    RestoreActiveProject;
    FPhase := TPhase.Building;
    Finish(False);
    Exit;
  end;
  FTimer.Start;
end;

/// <summary>Inhalt der Ergebnisdatei AFileName, die danach gelöscht wird; '' ohne Datei oder wenn sie nicht lesbar
/// ist. AFileName ist danach leer.</summary>
function TakeResultXml(var AFileName: string): string;
begin
  Result := '';
  if AFileName = '' then
  begin
    Exit;
  end;
  try
    if FileExists(AFileName) then
    begin
      Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
      TFile.Delete(AFileName);
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := '';
    end;
  end;
  AFileName := '';
end;

procedure TAtlasIdeTestDebugger.Finish(AStarted: Boolean);
var
  mChanged: Boolean;
  mXml, mProject: string;
begin
  FTimer.Stop;
  RemoveBreakpoint;
  mProject := FTarget.Project;
  // Nur nach „Start“ gibt es vorübergehende Parameter (Building: nichts gesetzt).
  if FPhase in [TPhase.Starting, TPhase.Running] then
  begin
    if TAtlasTestsHost.EndTemporary(mProject, mChanged) and mChanged then
    begin
      Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsDebugKeptParameters, [ProjectName(mProject)]));
    end;
    RestoreActiveProject;
    if AStarted then
    begin
      Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsDebugFinished, [ProjectName(mProject)]));
    end
    else
    begin
      Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsDebugNoProcess, [ProjectName(mProject)]));
    end;
  end;
  FPhase := TPhase.Idle;
  FPauseAfterMs := 0;
  FPaused := False;
  FTests.Debugging := False;
  mXml := TakeResultXml(FXmlFile);
  // Ergebnis wie nach „Tests ausführen“: Code Lens, Probleme, Meldungen, Projekt-Zusammenfassung.
  if AStarted and (mXml <> '') then
  begin
    FTests.ReportRun(FTarget, mXml);
  end;
end;

procedure TAtlasIdeTestDebugger.SetBreakpoint;
var
  mLine: Integer;
  mFile: string;
begin
  FBreakpoint := nil;
  // Die Zeile einer Ausnahme (#2403) kann in einer anderen Unit als der Test liegen.
  mFile := FSelection.BreakFile;
  if mFile = '' then
  begin
    mFile := FUnitFile;
  end;
  if (mFile = '') or (FSelection.BreakLine < 0) then
  begin
    Exit;
  end;
  mLine := FSelection.BreakLine + 1;
  FBreakpoint := TAtlasTestsHost.Ide.AddBreakpoint(mFile, mLine);
  if FBreakpoint = nil then
  begin
    Exit;
  end;
  if FSelection.BreakFile = '' then
  begin
    Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsDebugBreak, [mLine]));
  end
  else
  begin
    Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.FailureBreakIn, [ExtractFileName(mFile), mLine]));
  end;
end;

procedure TAtlasIdeTestDebugger.RemoveBreakpoint;
begin
  if FBreakpoint = nil then
  begin
    Exit;
  end;
  try
    TAtlasTestsHost.Ide.RemoveBreakpoint(FBreakpoint);
  finally
    FBreakpoint := nil;
  end;
end;

procedure TAtlasIdeTestDebugger.RestoreActiveProject;
begin
  TAtlasTestsHost.Ide.ActivateProject(FPreviousProject);
end;

function TAtlasIdeTestDebugger.Say(const AText: string): Boolean;
begin
  FTests.Say(AText);
  Result := False;
end;

class function TAtlasIdeTestDebugger.Debugging: Boolean;
begin
  Result := TAtlasTestsHost.Ide.Debugging;
end;

function TAtlasIdeTestDebugger.AtCursor(out AFileName: string; out ASelection: TAtlasTestSelection): Boolean;
var
  mLine: Integer;
begin
  ASelection := Default(TAtlasTestSelection);
  if not TAtlasTestsHost.Ide.TopEditor(AFileName, mLine) or not SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    AFileName := '';
    Exit(Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoTestAtCursor)));
  end;
  Result := TAtlasTestDebug.SelectAt(TDUnitXSource.Scan(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(AFileName))),
    mLine, ASelection) and (Length(ASelection.Names) > 0);
  if not Result then
  begin
    Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoTestAtCursor));
  end;
end;

procedure TAtlasIdeTestDebugger.Debug(const AFileName: string; const ASelection: TAtlasTestSelection);
var
  mAlive: TAlive;
  mKeep: IInterface;
begin
  if not TAtlasTestDebug.DebugWanted(TAtlasSettings.Current) or (Length(ASelection.Names) = 0) then
  begin
    Exit;
  end;
  if Busy then
  begin
    Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsDebugBusy));
    Exit;
  end;
  if FTests.Busy then
  begin
    Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy));
    Exit;
  end;
  if Debugging then
  begin
    Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsDebugRunning));
    Exit;
  end;
  FSelection := ASelection;
  FUnitFile := AFileName;
  mAlive := FAlive;
  mKeep := FAliveRef;
  FTests.ResolveProject(AFileName,
    procedure(const AProject: string)
    var
      Reason: string;
    begin
      if (mKeep = nil) or not mAlive.Alive then
      begin
        Exit;
      end;
      if not Prepare(AProject, Reason) then
      begin
        Say(Reason);
      end;
    end);
end;

procedure TAtlasIdeTestDebugger.Run(const AFileName: string; const ASelection: TAtlasTestSelection);
begin
  if not TAtlasTestDebug.RunWanted(TAtlasSettings.Current) or (Length(ASelection.Names) = 0) then
  begin
    Exit;
  end;
  FTests.RunTests(AFileName, ASelection.Names, False);
end;

procedure TAtlasIdeTestDebugger.DebugAtCursor;
var
  mFileName: string;
  mSelection: TAtlasTestSelection;
begin
  if not TAtlasTestDebug.DebugWanted(TAtlasSettings.Current) then
  begin
    Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsDebugOff));
    Exit;
  end;
  if AtCursor(mFileName, mSelection) then
  begin
    Debug(mFileName, mSelection);
  end;
end;

procedure TAtlasIdeTestDebugger.RunAtCursor;
var
  mFileName: string;
  mSelection: TAtlasTestSelection;
begin
  if not TAtlasTestDebug.RunWanted(TAtlasSettings.Current) then
  begin
    Say(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
    Exit;
  end;
  if AtCursor(mFileName, mSelection) then
  begin
    Run(mFileName, mSelection);
  end;
end;

function TAtlasIdeTestDebugger.DebugHungTest(const AProject, AFullName: string; ALimitSec: Integer;
  out AReason: string): Boolean;
begin
  FPauseAfterMs := 0;
  if ALimitSec > 0 then
  begin
    FPauseAfterMs := UInt64(ALimitSec) * 1000;
  end;
  FPaused := False;
  Result := DebugByName(AProject, AFullName, AReason);
  if not Result then
  begin
    FPauseAfterMs := 0;
  end;
end;

function TAtlasIdeTestDebugger.DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
begin
  Result := DebugByNameWith(AProject, AFullName, nil, AReason);
end;

function TAtlasIdeTestDebugger.DebugByNameWith(const AProject, AFullName: string; const AAlso: TArray<string>;
  out AReason: string): Boolean;
var
  mName, mUnitName, mFileName: string;
  mInfo: TAtlasTestProjectInfo;
  mLines: TArray<string>;
  mSelection: TAtlasTestSelection;
begin
  AReason := '';
  Result := False;
  if not TAtlasTestDebug.DebugWanted(TAtlasSettings.Current) then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsDebugOff);
    Exit;
  end;
  if not TAtlasTestsHost.Ide.ProjectInfo(AProject, mInfo) then
  begin
    AReason := TAtlasStrings.Fmt(TAtlasTextId.StartProfilesNotOpen, [ExtractFileName(AProject)]);
    Exit;
  end;
  // Der Unitname kann Punkte enthalten: jede Teilung von hinten versuchen (Unit.Fixture.Methode[.Fall]).
  mName := Trim(AFullName);
  for mUnitName in TAtlasTestDebug.UnitNamesOf(mName) do
  begin
    mFileName := TAtlasIdeTestProjects.UnitFileOf(AProject, mUnitName);
    if (mFileName = '') or not TAtlasIdeFiles.ReadLines(mFileName, mLines) then
    begin
      Continue;
    end;
    if TAtlasTestDebug.SelectByName(TDUnitXSource.Scan(mLines), mName, mSelection) and
      (Length(mSelection.Names) > 0) then
    begin
      if Busy or FTests.Busy or Debugging then
      begin
        AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsDebugBusy);
        Exit;
      end;
      FSelection := mSelection;
      FSelection.Names := AAlso + FSelection.Names;
      FUnitFile := mFileName;
      Exit(Prepare(AProject, AReason));
    end;
  end;
  AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoTestAtCursor);
end;

class function TAtlasIdeTestDebugger.LocateByName(const AProject, AFullName: string; out AFileName: string;
  out ALine: Integer): Boolean;
var
  mName, mUnitName, mFileName: string;
  mLine: Integer;
  mLines: TArray<string>;
  mFound: TDUnitXUnit;
  mSelection: TAtlasTestSelection;
begin
  AFileName := '';
  ALine := 0;
  Result := False;
  mName := Trim(AFullName);
  // Wie DebugByName: jede Teilung von hinten als Unitname versuchen.
  for mUnitName in TAtlasTestDebug.UnitNamesOf(mName) do
  begin
    mFileName := TAtlasIdeTestProjects.UnitFileOf(AProject, mUnitName);
    if (mFileName = '') or not TAtlasIdeFiles.ReadLines(mFileName, mLines) then
    begin
      Continue;
    end;
    mFound := TDUnitXSource.Scan(mLines);
    if not TAtlasTestDebug.SelectByName(mFound, mName, mSelection) then
    begin
      Continue;
    end;
    mLine := mFound.LineOf(mSelection.Fixture, mSelection.Method);
    AFileName := mFileName;
    if mLine >= 0 then
    begin
      ALine := mLine + 1;
    end;
    Exit(True);
  end;
end;

function TAtlasIdeTestDebugger.Busy: Boolean;
begin
  Result := FPhase <> TPhase.Idle;
end;

end.
