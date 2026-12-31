/// <summary>DUnitX-Tests aus der IDE ausführen: Testprojekt wählen, bauen, ausführen und das Ergebnis melden
/// (#69).</summary>
/// <remarks>
/// - Testprojekt: das Projekt einer Testunit (Code Lens), sonst das aktive,
///   wenn seine Hauptdatei DUnitX.TestFramework verwendet, sonst das einzige
///   solche Projekt der Projektgruppe. Gibt es mehrere Kandidaten (die
///   Testunit steht in mehreren Testprojekten, oder die Gruppe hat mehrere),
///   fragt Atlas einmal in einem Palettenfenster und merkt sich die Wahl für
///   genau diese Kandidaten (Atlas.IDE.Tests.Testing.Internals.ProjectChoice, #585).
///   Konfiguration, Plattform und Test-EXE (Zielname) kommen aus dem
///   Testprojekt; Atlas nimmt nicht Win32 an.
/// - Mit „Vor den Tests bauen“ (TestsBuildFirst) baut der Haken OnBuild das
///   Testprojekt vorher (make über IOTAProjectBuilder, #261); ohne ihn oder
///   ohne Einstellung läuft die vorhandene EXE ohne Compiler.
/// - Die EXE läuft unsichtbar in einem eigenen Thread (Atlas.IDE.Tests.Testing.Internals.ExeRun: Prozessläufer der
///   Versionsverwaltung mit Zeitlimit und Abbruch beim Entladen, Protokoll je Test #2168, Zeitgrenze je Test #2397)
///   mit --exitbehavior:Continue --xmlfile:&lt;temp&gt; [--run:…]; das Ergebnis kommt über TAtlasMainThread zurück.
/// - Das Ende des Laufs meldet der Bericht (Report, Testing.Internals.Report): fehlgeschlagene Tests als
///   Probleme (Haken Report.OnProblems), Zusammenfassung und Zeilen in der Meldungsansicht, Projekt-Zusammenfassung
///   (Report.OnFinished), Stand je Test für die Code Lens (Report.TallyOf), Lecks (#1774) und der Hänger nach der
///   Zeitgrenze je Test (Report.HungOf, #2397). Nach jedem gemeldeten Lauf ruft er Report.OnReported (Stand der Tests
///   für veraltete Ergebnisse, #1770, Testing.Internals.StaleTracker); das Ende geht an die Ausgabe (Ended,
///   #2467: Fenster „Atlas-Tests“ bei Fehlschlägen).
/// - Nach einem Build des Benutzers ruft die Composition BuildFinished mit der
///   Bewertung aus #530 (Atlas.Plugin.Build.Verdict); mit „Tests nach dem Build“
///   laufen dann die Tests des gebauten Testprojekts (ohne erneut zu bauen).
/// - Für „Test debuggen“ (#585, Atlas.IDE.Tests.Testing.Internals.Debugger): Projektwahl, Ziel,
///   Build vorab, Sperre während der Sitzung (Debugging) und das Ergebnis aus
///   dem XML-Bericht des Laufs im Debugger (ReportRun).
/// - Zuletzt rote Tests zuerst (tests.failedFirst, #2401): Bei „Alle Tests“ läuft erst ein kurzer Lauf nur mit den
///   zuletzt roten Tests, danach der Rest (Report.BeginAll, Report.RestNames, Testing.Internals.FailedFirst);
///   Report.CancelRest beendet den Rest. Läufe einzelner Tests, Serien und Tests beim Speichern bleiben ein Lauf.
/// - Hängt ein Test (#2397), führt RunRest alle Tests ohne ihn aus. Das gilt auch für Läufe aus Serie, Testlisten
///   und Tests beim Speichern.
/// - RunQuiet (#1775, Tests beim Speichern): Lauf im Hintergrund ohne Frage
///   nach dem Testprojekt und ohne Zeilen in der Meldungsansicht; die Ausgabe
///   (Atlas.IDE.Tests.Testing.Internals.Output) merkt sie und meldet das Ende.
/// Haken statt Imports: Der Build ist ein anderes Feature; die Composition verbindet es.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Runner;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.ExeRun,
  Atlas.IDE.Tests.Testing.Internals.Report,
  Atlas.IDE.Tests.Testing.Internals.Projects,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

type
  /// <summary>Ende des Builds vor den Tests: AError &lt;&gt; '' = nicht gebaut (Grund); sonst Erfolg und EXE.</summary>
  TAtlasTestsBuildDone = reference to procedure(ASucceeded: Boolean; const AOutputFile, AError: string);
  /// <summary>Baut AProject (make) für die Tests; False mit Grund, wenn nicht gebaut wird.</summary>
  TAtlasTestsBuildFunc = reference to function(const AProject: string; const ADone: TAtlasTestsBuildDone;
    out AReason: string): Boolean;
  /// <summary>Ein Lauf von ATarget mit gültigem Bericht ARun ist gemeldet (#1770); deklariert in
  /// Atlas.IDE.Tests.Testing.Internals.Report.</summary>
  TAtlasTestsReportedProc = Atlas.IDE.Tests.Testing.Internals.Report.TAtlasTestsReportedProc;
  /// <summary>Neuer Prozessläufer; ACancelled bricht ab; deklariert in Testing.Internals.ExeRun.</summary>
  TAtlasTestsRunnerFactory = Atlas.IDE.Tests.Testing.Internals.ExeRun.TAtlasTestsRunnerFactory;

  TAtlasIdeTests = class
  private type
    /// <summary>Lebt, solange der Läufer lebt; Rückrufe nach dem Freigeben prüfen es.</summary>
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
  private
    FAlive: TAlive;
    FAliveRef: IInterface;
    FNewRunner: TAtlasTestsRunnerFactory;
    FThread: TThread;
    FBusy: Boolean;
    FVersion: Integer;
    FOnBuild: TAtlasTestsBuildFunc;
    FDebugging: Boolean;
    FOutput: TAtlasIdeTestsOutput;
    /// <summary>Der Bericht der Läufe und ihr Stand in dieser Sitzung.</summary>
    FReport: TAtlasIdeTestReport;
    /// <summary>Debugger-Lauf an- bzw. abmelden; eine Änderung erhöht die Version des Stands.</summary>
    procedure SetDebugging(AValue: Boolean);
    /// <summary>Lauf der Tests ATests im Projekt AProject starten; ABuildFirst: vorher bauen.</summary>
    procedure Start(const AProject: string; const ATests: TArray<string>; ABuildFirst: Boolean);
    /// <summary>Lauf des Ziels ATarget starten; ABuildFirst: vorher bauen.</summary>
    procedure StartRun(const ATarget: TAtlasTestTarget; ABuildFirst: Boolean);
    /// <summary>Lauf im Hintergrund von RunQuiet bzw. RunSilent.</summary>
    function RunBackground(const AFileName: string; const ATests: TArray<string>; out AReason: string;
      ABuildFirst, ASilent: Boolean): Boolean;
    /// <summary>Alle Tests von AProject: mit tests.failedFirst erst die zuletzt roten, danach der Rest (#2401).
    /// </summary>
    procedure StartAll(const AProject: string; ABuildFirst: Boolean);
    /// <summary>Test-EXE von ATarget ausführen; fehlt sie, wird der Lauf abgelehnt.</summary>
    procedure Execute(const ATarget: TAtlasTestTarget);
    /// <summary>Lauf beenden und den Bericht auswerten; beim ersten Teil eines geteilten Laufs folgt der
    /// Rest.</summary>
    procedure Finish(const ATarget: TAtlasTestTarget; AOutcome: TAtlasVcsOutcome; AExitCode: Integer;
      const AExe: TAtlasTestsExeOutput);
  public
    /// <summary>AOutput gehört dem Aufrufer und lebt länger; AScans: gelesene Units, mit dem Fenster „Atlas-Tests“ und
    /// der Testliste geteilt.</summary>
    constructor Create(const ANewRunner: TAtlasTestsRunnerFactory; AOutput: TAtlasIdeTestsOutput;
      const AScans: IAtlasTestUnitScans);
    destructor Destroy; override;
    /// <summary>Alle Tests des Testprojekts.</summary>
    procedure RunAll;
    /// <summary>Die Tests ANames (Namen für --run, Atlas.IDE.Tests.Testing.Internals.RestRun) im Testprojekt AProject
    /// ohne die hängenden (#2397).</summary>
    procedure RunRest(const AProject: string; const ANames: TArray<string>);
    /// <summary>Die fehlgeschlagenen Tests des letzten Laufs (auch nach einem Neustart über Report.OnLastFailed).
    /// </summary>
    procedure RunFailed;
    /// <summary>Tests ATests (Namen für --run) im Testprojekt der Datei AFileName (Code Lens); mit AAlwaysBuild
    /// vorher gebaut, auch ohne „Vor den Tests bauen“ (Grenzfälle mit heutigem Ergebnis, #2173: die neuen Fälle
    /// stehen nur im Editor).</summary>
    procedure RunTests(const AFileName: string; const ATests: TArray<string>; AAlwaysBuild: Boolean);
    /// <summary>Alle Tests des geöffneten Testprojekts AProject (Schnellaktion „Tests“, #764), vorher gebaut.
    /// False mit AReason, wenn „Tests ausführen“ aus ist, schon ein Lauf läuft oder AProject nicht offen ist.
    /// </summary>
    function RunProject(const AProject: string; out AReason: string): Boolean;
    /// <summary>Wie RunProject; startet nichts, meldet es den Grund in der Meldungsansicht. Ohne AProject nichts.
    /// </summary>
    procedure RunProjectOrSay(const AProject: string);
    /// <summary>Tests ATests im Testprojekt der Datei AFileName im Hintergrund (#1775): ohne Frage nach dem
    /// Testprojekt (eines bzw. die gemerkte Wahl) und ohne Zeilen in der Meldungsansicht; gebaut wie mit „Vor den
    /// Tests bauen“ (mit ABuildFirst; ohne läuft die vorhandene EXE, Folgeläufe einer Serie #1782). Das Ende meldet
    /// die Ausgabe (OnQuietEnded). False mit AReason, wenn nichts startet.</summary>
    function RunQuiet(const AFileName: string; const ATests: TArray<string>; out AReason: string;
      ABuildFirst: Boolean): Boolean;
    /// <summary>Wie RunQuiet, aber ohne Spuren (#2400, Suche nach dem Verursacher): Der Bericht geht nur an das Ende
    /// im Hintergrund (Run), nicht in Ergebnisse, Verlauf, Probleme, Zusammenfassung und Fenster. Ein Lauf mit
    /// Teilmenge der Tests soll diese Stände nicht verfälschen.</summary>
    function RunSilent(const AFileName: string; const ATests: TArray<string>; out AReason: string;
      ABuildFirst: Boolean): Boolean;
    /// <summary>Ein Build ist fertig und bewertet (#530): mit „Tests nach dem Build“ laufen die Tests, wenn er als
    /// erfolgreich gilt (ASucceeded = TAtlasBuildVerdict.Effective).</summary>
    procedure BuildFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
    /// <summary>Testprojekt zur Datei AFileName (Testunit; '' = ohne): ihr Projekt, sonst das aktive Testprojekt,
    /// sonst die der Gruppe; bei mehreren fragt Atlas einmal und merkt sich die Wahl. Ruft AThen im Hauptthread,
    /// ohne Testprojekt eine Meldung statt dessen.</summary>
    procedure ResolveProject(const AFileName: string; const AThen: TAtlasTestsProjectProc);
    /// <summary>Konfiguration, Plattform und Test-EXE des Testprojekts; ATests als Filter.</summary>
    class function TargetOf(const AProject: string; const ATests: TArray<string>): TAtlasTestTarget; static;
    /// <summary>Testprojekt vorab bauen (make, Haken OnBuild). False ohne Haken (dann baut „Start“ der IDE selbst)
    /// oder wenn der Build abgelehnt wird (AReason); sonst kommt ADone nach dem Build.</summary>
    function BuildProject(const AProject: string; const ADone: TAtlasTestsBuildDone; out AReason: string): Boolean;
    /// <summary>Gibt es einen Weg, vorab zu bauen (Haken OnBuild)?</summary>
    function CanBuild: Boolean;
    /// <summary>Ergebnis eines Laufs außerhalb des Läufers (Debugger, #585) aus dem XML-Bericht AXml melden wie
    /// nach „Tests ausführen“; ohne Bericht nichts.</summary>
    procedure ReportRun(const ATarget: TAtlasTestTarget; const AXml: string);
    /// <summary>Zeile in der Meldungsansicht (Gruppe Atlas).</summary>
    procedure Say(const AText: string);
    /// <summary>Ein Test läuft im Debugger (#585): sperrt weitere Läufe, die Code Lens zeigt „Tests laufen …“.
    /// </summary>
    property Debugging: Boolean read FDebugging write SetDebugging;
    /// <summary>Ein Lauf (oder der Build davor) ist im Gange, auch im Debugger.</summary>
    function Busy: Boolean;
    /// <summary>Zählt jede Änderung von Busy und Ergebnissen (Neuzeichnen der Code Lens).</summary>
    property Version: Integer read FVersion;
    /// <summary>Haken: vor dem Lauf bauen.</summary>
    property OnBuild: TAtlasTestsBuildFunc read FOnBuild write FOnBuild;
    /// <summary>Der Bericht der Läufe: Haken zu Problemen, Zusammenfassung und Teststand sowie Stand der Läufe dieser
    /// Sitzung (Atlas.IDE.Tests.Testing.Internals.Report).</summary>
    property Report: TAtlasIdeTestReport read FReport;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Internals.Host;

const
  cMsPerSecond = 1000;

function ProjectName(const AFileName: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AFileName), '');
end;

/// <summary>Lebt der Läufer noch? Für Rückrufe nach einer Wahl in der Palette.</summary>
function AliveCheck(AAlive: TAtlasIdeTests.TAlive; const AKeep: IInterface): TFunc<Boolean>;
var
  mAlive: TAtlasIdeTests.TAlive;
  mKeep: IInterface;
begin
  mAlive := AAlive;
  mKeep := AKeep;
  Result :=
    function: Boolean
    begin
      Result := (mKeep <> nil) and mAlive.Alive;
    end;
end;

function SayProc(ATests: TAtlasIdeTests): TAtlasTestsSayProc;
var
  mTests: TAtlasIdeTests;
begin
  mTests := ATests;
  Result :=
    procedure(const AText: string)
    begin
      mTests.Say(AText);
    end;
end;

/// <summary>Soll der Rest nach „Zuletzt rote zuerst“ (#2401) abbrechen? Für den Prozessläufer im Thread des Laufs.
/// </summary>
function RestCancel(AReport: TAtlasIdeTestReport): TFunc<Boolean>;
var
  mReport: TAtlasIdeTestReport;
begin
  mReport := AReport;
  Result :=
    function: Boolean
    begin
      Result := mReport.RestCancelled;
    end;
end;

/// <summary>Grund, aus dem nach dem Build vor den Tests nichts läuft (AError: Build abgelehnt, sonst
/// fehlgeschlagen); '' nach einem erfolgreichen Build.</summary>
function BuildRefusal(const AProject: string; ASucceeded: Boolean; const AError: string): string;
begin
  case TAtlasTestDebug.BuildStep(ASucceeded, AError) of
    TAtlasTestBuildStep.Refused:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBuildRefused, [ProjectName(AProject), AError]);
    TAtlasTestBuildStep.Failed:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBuildFailed, [ProjectName(AProject)]);
  else
    Result := '';
  end;
end;

{ TAtlasIdeTests }

constructor TAtlasIdeTests.Create(const ANewRunner: TAtlasTestsRunnerFactory; AOutput: TAtlasIdeTestsOutput;
  const AScans: IAtlasTestUnitScans);
begin
  inherited Create;
  FNewRunner := ANewRunner;
  FOutput := AOutput;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  FReport := TAtlasIdeTestReport.Create(AOutput, AScans);
end;

destructor TAtlasIdeTests.Destroy;
begin
  FAlive.Alive := False;
  if FThread <> nil then
  begin
    // Der Prozessläufer beendet die Test-EXE, sobald sein Thread endet.
    FThread.Terminate;
    FThread.WaitFor;
    FreeAndNil(FThread);
  end;
  FReport.Free;
  FAliveRef := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTests.SetDebugging(AValue: Boolean);
begin
  if FDebugging = AValue then
  begin
    Exit;
  end;
  FDebugging := AValue;
  Inc(FVersion);
end;

procedure TAtlasIdeTests.Start(const AProject: string; const ATests: TArray<string>; ABuildFirst: Boolean);
begin
  StartRun(TargetOf(AProject, ATests), ABuildFirst);
end;

procedure TAtlasIdeTests.StartRun(const ATarget: TAtlasTestTarget; ABuildFirst: Boolean);
var
  mTarget: TAtlasTestTarget;
  mReason: string;
  mAlive: TAlive;
  mKeep: IInterface;
begin
  if Busy then
  begin
    // Ein laufender Lauf (auch ein geteilter, #2401) bleibt, wie er ist.
    FOutput.Refuse(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy));
    Exit;
  end;
  mTarget := ATarget;
  if not TAtlasTestRun.CanRun(mTarget.Platform) then
  begin
    FReport.Refuse(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsPlatform, [ProjectName(mTarget.Project),
      mTarget.Platform]));
    Exit;
  end;
  if not ABuildFirst or not Assigned(FOnBuild) then
  begin
    Execute(mTarget);
    Exit;
  end;
  FBusy := True;
  Inc(FVersion);
  mAlive := FAlive;
  mKeep := FAliveRef;
  if not FOnBuild(mTarget.Project,
    procedure(ASucceeded: Boolean; const AOutputFile, AError: string)
    begin
      // Keep hält den Merker am Leben, auch wenn der Läufer schon frei ist.
      if (mKeep = nil) or not mAlive.Alive then
      begin
        Exit;
      end;
      FBusy := False;
      Inc(FVersion);
      if BuildRefusal(mTarget.Project, ASucceeded, AError) <> '' then
      begin
        FReport.Refuse(BuildRefusal(mTarget.Project, ASucceeded, AError));
        Exit;
      end;
      if AOutputFile <> '' then
      begin
        mTarget.Executable := AOutputFile;
      end;
      Execute(mTarget);
    end, mReason) then
  begin
    FBusy := False;
    Inc(FVersion);
    FReport.Refuse(BuildRefusal(mTarget.Project, False, mReason));
    Exit;
  end;
  // Erst jetzt: Beim Start kann die IDE offene Dateien speichern, der Build enthält sie. War er schon fertig, gilt die
  // Zeit der EXE.
  mTarget.BuildUtc := TTimeZone.Local.ToUniversalTime(Now);
end;

procedure TAtlasIdeTests.Finish(const ATarget: TAtlasTestTarget; AOutcome: TAtlasVcsOutcome; AExitCode: Integer;
  const AExe: TAtlasTestsExeOutput);
begin
  FBusy := False;
  Inc(FVersion);
  if FReport.Finish(ATarget, AOutcome, AExitCode, AExe) then
  begin
    // Der erste Teil von „Zuletzt rote zuerst“ (#2401) ist gemeldet: Der Rest folgt mit derselben EXE, ohne erneut zu
    // bauen.
    StartRun(ATarget.WithTests(FReport.RestNames), False);
  end;
end;

procedure TAtlasIdeTests.StartAll(const AProject: string; ABuildFirst: Boolean);
var
  mFirst: TArray<string>;
begin
  mFirst := nil;
  // Läuft schon etwas, lehnt Start ab; der Stand eines laufenden geteilten Laufs bleibt unberührt.
  if not Busy then
  begin
    mFirst := FReport.BeginAll(AProject);
  end;
  Start(AProject, mFirst, ABuildFirst);
end;

procedure TAtlasIdeTests.RunRest(const AProject: string; const ANames: TArray<string>);
begin
  if not TAtlasSettings.Current.TestRun then
  begin
    Exit;
  end;
  if Length(FReport.HungOf(AProject)) = 0 then
  begin
    Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.HangRestNone));
    Exit;
  end;
  Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.HangRestStarted, [ProjectName(AProject)]));
  Start(AProject, ANames, TAtlasTestingSettings.Current.TestsBuildFirst);
end;

procedure TAtlasIdeTests.RunAll;
begin
  if not TAtlasSettings.Current.TestRun then
  begin
    Exit;
  end;
  ResolveProject('',
    procedure(const AProject: string)
    begin
      StartAll(AProject, TAtlasTestingSettings.Current.TestsBuildFirst);
    end);
end;

procedure TAtlasIdeTests.RunFailed;
begin
  if not TAtlasSettings.Current.TestRun then
  begin
    Exit;
  end;
  ResolveProject('',
    procedure(const AProject: string)
    var
      Tests: TArray<string>;
    begin
      Tests := FReport.FailedOf(AProject);
      if Length(Tests) = 0 then
      begin
        Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsNoFailed, [ProjectName(AProject)]));
        Exit;
      end;
      Start(AProject, Tests, TAtlasTestingSettings.Current.TestsBuildFirst);
    end);
end;

procedure TAtlasIdeTests.RunTests(const AFileName: string; const ATests: TArray<string>; AAlwaysBuild: Boolean);
var
  mTests: TArray<string>;
  mBuildFirst: Boolean;
begin
  if not TAtlasSettings.Current.TestRun then
  begin
    Exit;
  end;
  mTests := ATests;
  mBuildFirst := AAlwaysBuild or TAtlasTestingSettings.Current.TestsBuildFirst;
  ResolveProject(AFileName,
    procedure(const AProject: string)
    begin
      Start(AProject, mTests, mBuildFirst);
    end);
end;

function TAtlasIdeTests.RunProject(const AProject: string; out AReason: string): Boolean;
var
  mProject: string;
begin
  Result := False;
  AReason := '';
  if not TAtlasSettings.Current.TestRun then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.WelcomeQuickReasonTestsOff);
    Exit;
  end;
  if Busy then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy);
    Exit;
  end;
  mProject := TAtlasIdeTestProjects.ProjectByFile(AProject);
  if mProject = '' then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.WelcomeQuickReasonNotOpened);
    Exit;
  end;
  StartAll(mProject, True);
  Result := True;
end;

procedure TAtlasIdeTests.RunProjectOrSay(const AProject: string);
var
  mReason: string;
begin
  if (AProject <> '') and not RunProject(AProject, mReason) and (mReason <> '') then
  begin
    Say(mReason);
  end;
end;

function TAtlasIdeTests.RunQuiet(const AFileName: string; const ATests: TArray<string>; out AReason: string;
  ABuildFirst: Boolean): Boolean;
begin
  Result := RunBackground(AFileName, ATests, AReason, ABuildFirst, False);
end;

function TAtlasIdeTests.RunSilent(const AFileName: string; const ATests: TArray<string>; out AReason: string;
  ABuildFirst: Boolean): Boolean;
begin
  Result := RunBackground(AFileName, ATests, AReason, ABuildFirst, True);
end;

function TAtlasIdeTests.RunBackground(const AFileName: string; const ATests: TArray<string>; out AReason: string;
  ABuildFirst, ASilent: Boolean): Boolean;
var
  mProject: string;
  mTarget: TAtlasTestTarget;
begin
  Result := False;
  AReason := '';
  mProject := TAtlasIdeTestProjects.Known(AFileName);
  if Busy then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy);
  end
  else if mProject = '' then
  begin
    AReason := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsOnSaveNoProject, [ExtractFileName(AFileName)]);
  end
  else
  begin
    // Das Ende meldet die Ausgabe, auch wenn Start sofort abbricht (Plattform, Build abgelehnt).
    FOutput.BeginQuiet;
    mTarget := TargetOf(mProject, ATests);
    mTarget.Silent := ASilent;
    StartRun(mTarget, ABuildFirst and TAtlasTestingSettings.Current.TestsBuildFirst);
    Result := True;
  end;
end;

procedure TAtlasIdeTests.BuildFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mProject: string;
begin
  if Busy or (AProject.FileName = '') or AProject.Background or (AProject.RequestedBy <> '') then
  begin
    Exit;
  end;
  mProject := TAtlasIdeTestProjects.ProjectByFile(AProject.FileName);
  if not TAtlasTestRun.ShouldRunAfterBuild(TAtlasSettings.Current, ASucceeded, AProject.Background,
    AProject.RequestedBy, mProject <> '') then
  begin
    Exit;
  end;
  // Gerade gebaut: nicht noch einmal.
  StartAll(mProject, False);
end;

procedure TAtlasIdeTests.ResolveProject(const AFileName: string; const AThen: TAtlasTestsProjectProc);
var
  mFound: TArray<string>;
  mActive: string;
begin
  mFound := nil;
  // Testunit der Code Lens bzw. am Cursor: ihre Testprojekte.
  if AFileName <> '' then
  begin
    mFound := TAtlasIdeTestProjects.TestProjects(AFileName);
  end;
  if Length(mFound) = 0 then
  begin
    mActive := TAtlasIdeFiles.ActiveProjectFile;
    if TAtlasIdeTestProjects.IsTestProject(mActive) then
    begin
      AThen(mActive);
      Exit;
    end;
    mFound := TAtlasIdeTestProjects.TestProjects('');
  end;
  if Length(mFound) = 0 then
  begin
    Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoProject));
    Exit;
  end;
  TAtlasIdeTestProjects.Choose(mFound, AliveCheck(FAlive, FAliveRef), SayProc(Self), AThen);
end;

class function TAtlasIdeTests.TargetOf(const AProject: string; const ATests: TArray<string>): TAtlasTestTarget;
var
  mInfo: TAtlasTestProjectInfo;
begin
  Result := Default(TAtlasTestTarget);
  Result.Project := AProject;
  Result.Tests := ATests;
  if TAtlasTestsHost.Ide.ProjectInfo(AProject, mInfo) then
  begin
    Result.Configuration := mInfo.Configuration;
    Result.Platform := mInfo.Platform;
    Result.Executable := mInfo.Executable;
  end;
end;

function TAtlasIdeTests.BuildProject(const AProject: string; const ADone: TAtlasTestsBuildDone;
  out AReason: string): Boolean;
begin
  AReason := '';
  Result := Assigned(FOnBuild) and FOnBuild(AProject, ADone, AReason);
end;

function TAtlasIdeTests.CanBuild: Boolean;
begin
  Result := Assigned(FOnBuild);
end;

procedure TAtlasIdeTests.ReportRun(const ATarget: TAtlasTestTarget; const AXml: string);
var
  mExe: TAtlasTestsExeOutput;
begin
  if Trim(AXml) = '' then
  begin
    Exit;
  end;
  mExe := Default(TAtlasTestsExeOutput);
  mExe.Xml := AXml;
  Finish(ATarget, TAtlasVcsOutcome.Ok, 0, mExe);
end;

procedure TAtlasIdeTests.Execute(const ATarget: TAtlasTestTarget);
var
  mTarget: TAtlasTestTarget;
  mFactory: TAtlasTestsRunnerFactory;
  mAlive: TAlive;
  mKeep: IInterface;
  mLog: Boolean;
  mLimitMs: Int64;
  mCancel: TFunc<Boolean>;
begin
  if (ATarget.Executable = '') or not FileExists(ATarget.Executable) then
  begin
    FReport.Refuse(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsNoExe, [ProjectName(ATarget.Project),
      ATarget.Executable]));
    Exit;
  end;
  mTarget := ATarget;
  mFactory := FNewRunner;
  mAlive := FAlive;
  mKeep := FAliveRef;
  mLog := TAtlasTestingSettings.Current.TestsLog;
  mLimitMs := Int64(TAtlasTestingSettings.Current.TestsTestTimeoutSec) * cMsPerSecond;
  mCancel := RestCancel(FReport);
  FBusy := True;
  Inc(FVersion);
  FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsStarted, [ProjectName(mTarget.Project),
    mTarget.Configuration, mTarget.Platform]));
  // Ein Thread je Lauf; der vorige ist fertig (FBusy), sein Objekt wird hier frei.
  FreeAndNil(FThread);
  FThread := TThread.CreateAnonymousThread(
    procedure
    var
      mRun: TAtlasVcsRunResult;
      mExe: TAtlasTestsExeOutput;
    begin
      mRun := TAtlasTestExeRun.Run(mFactory, mTarget, mLog, mLimitMs, mCancel, mExe);
      TAtlasMainThread.Queue(TAtlasFeature.Build,
        procedure
        begin
          if (mKeep = nil) or not mAlive.Alive then
          begin
            Exit;
          end;
          TAtlasGuard.Run(TAtlasFeature.Build,
            procedure
            begin
              Finish(mTarget, mRun.Outcome, mRun.ExitCode, mExe);
            end);
        end);
    end);
  FThread.FreeOnTerminate := False;
  FThread.Start;
end;

procedure TAtlasIdeTests.Say(const AText: string);
begin
  FOutput.Say(AText);
end;

function TAtlasIdeTests.Busy: Boolean;
begin
  Result := FBusy or FDebugging;
end;

end.
