/// <summary>Bau eines Projekts oder einer Projektgruppe im Hintergrund, für --build (#2303).</summary>
/// <remarks>
/// Host-Rolle Core. Zwei Wege, die Wahl trifft TTwinWays.ChooseWished nach dem Wunsch, compiler.backend und der
/// erkannten Ausgabe von Delphi:
/// - MSBuild mit dem Kommandozeilen-Compiler: je Projekt ein Lauf, was andere brauchen zuerst (TGroupOrder). Scheitert
///   eines, entfallen die Projekte, die es brauchen; die übrigen werden trotzdem gebaut.
/// - Zweite IDE: Tools/Build-Ide.ps1 als Kindprozess; der Bericht übernimmt dessen Fortschritt.
/// Beide laufen mit niedriger Priorität und enden mit diesem Prozess (Job unter Windows; nur dort gibt es Delphi). Die
/// Dateien für MSBuild und sein Protokoll liegen je Auftrag und Projekt in einem festen Ordner unter dem Temp-Ordner
/// und bleiben zum Nachlesen bis zum nächsten Lauf; eine Sperrdatei hält einen zweiten Lauf desselben Auftrags fern.
/// Gründe aus der Konsole liest der Prozessläufer je Zeile als UTF-8, sonst in der OEM-Codepage (ConsoleOutput).
/// Die Delphi-Installation gilt wie beim Index: delphiVersion, sonst die Version des Projekts, sonst die neueste.
/// Prozesse, Programme und Ordner reicht die Shell herein (TCoreBuildHost).</remarks>
unit Core.BackgroundBuild;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Process.Contract,
  Atlas.Common.Compiler.TwinPlan,
  Atlas.Common.Compiler.TwinReport,
  Core.Workspace.Setup;

type
  /// <summary>Was der Bau vom Host braucht, als Core aber nicht selbst erzeugt (docs/Architektur.md,
  /// „Importregeln“).</summary>
  TCoreBuildHost = record
    /// <summary>Installierte Delphi-Versionen und ihre Pfade.</summary>
    Factories: TCoreWorkspaceFactories;
    /// <summary>Prozessläufer.</summary>
    NewProcess: TFunc<IProcessRunner>;
    /// <summary>Protokoll für die Erkennung der Ausgabe von Delphi.</summary>
    Logger: ILogger;
    /// <summary>Kommandoprozessor (cmd.exe) mit vollem Pfad.</summary>
    CommandShell: string;
    /// <summary>PowerShell mit vollem Pfad; leer, wenn es keine gibt.</summary>
    PowerShell: string;
    /// <summary>Ordner für die Dateien eines Laufs.</summary>
    TempFolder: string;
    /// <summary>Datei mit den erkannten Ausgaben (TCoreCompilerEditions); leer = nicht merken.</summary>
    EditionsFile: string;
  end;

  /// <summary>Auftrag aus --build.</summary>
  TCoreBuildRequest = record
    /// <summary>.dproj, .cbproj oder .groupproj.</summary>
    Target: string;
    /// <summary>Konfiguration; leer: die eingestellte je Projekt.</summary>
    Config: string;
    /// <summary>Plattform; leer: die eingestellte je Projekt.</summary>
    Platform: string;
    /// <summary>Alles neu übersetzen statt nur Geändertes.</summary>
    Rebuild: Boolean;
    /// <summary>Gewünschter Weg.</summary>
    Wish: TTwinWish;
    /// <summary>Tools/Build-Ide.ps1; leer oder fehlend: keine zweite IDE.</summary>
    Script: string;
  end;

  /// <summary>Führt einen Auftrag aus.</summary>
  TCoreBackgroundBuild = class
  public
    /// <summary>Baut ARequest und meldet jeden Schritt an AReport. Ohne Weg oder bei einem Abbruch steht der Grund in
    /// AReport.Error.</summary>
    class procedure Run(const ARequest: TCoreBuildRequest; const ASettings: TServerSettings;
      const AHost: TCoreBuildHost; AReport: TTwinReport); static;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.Generics.Collections,
  System.IOUtils,
  System.StrUtils,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Compiler.CommandLine,
  Atlas.Common.Compiler.Edition,
  Atlas.Common.Compiler.MsBuild,
  Atlas.Common.Compiler.OutputParser,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.DelphiVersions,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.GroupOrder,
  Atlas.Common.Projects.Paths,
  Atlas.Text.Files,
  Core.Bootstrap,
  Core.Compiler,
  Core.ProjectInstallation,
  Atlas.Common.Compiler.Settings,
  Atlas.Common.Documents.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TBackgroundBuildText = (NotAProject, EmptyGroup, ProjectMissing, ExitCode, NoPowerShell, Locked, NoFolder,
    NoInstallation, ResultsMissing);

{$SCOPEDENUMS OFF}

const
  /// <summary>Gründe, aus denen ein Projekt oder der ganze Lauf scheitert.</summary>
  cTexts: array[TBackgroundBuildText] of TAtlasText = (
    (De: '%s ist kein Projekt (.dproj, .cbproj) und keine Projektgruppe (.groupproj)';
    En: '%s is neither a project (.dproj, .cbproj) nor a project group (.groupproj)'),
    (De: 'Die Projektgruppe %s enthält kein Projekt'; En: 'The project group %s contains no project'),
    (De: 'Projektdatei fehlt: %s'; En: 'Project file missing: %s'),
    (De: 'Der Bau endete ohne Meldung mit dem Exit-Code %d'; En: 'The build ended without a message, exit code %d'),
    (De: 'Keine PowerShell gefunden; die zweite IDE startet Tools\Build-Ide.ps1';
    En: 'No PowerShell found; Tools\Build-Ide.ps1 starts the second IDE'),
    (De: '%s wird gerade schon gebaut (%s ist gesperrt)'; En: '%s is already being built (%s is locked)'),
    (De: 'Der Ordner %s lässt sich nicht beschreiben: %s'; En: 'The folder %s cannot be written: %s'),
    (De: 'Keine nutzbare Installation von %s gefunden (Version aus delphiVersion, sonst aus dem Projekt)';
    En: 'No usable installation of %s found (version from delphiVersion, otherwise from the project)'),
    (De: '%s meldete Ergebnisse für nur %d Projekte, angekündigt waren mehr';
    En: '%s reported results for only %d projects but had announced more'));

  /// <summary>Endung einer Projektgruppe.</summary>
  cGroupExtension = '.groupproj';
  /// <summary>Endung eines Projekts.</summary>
  cProjectExtension = '.dproj';
  /// <summary>Endung eines C++-Projekts; MSBuild baut es wie ein anderes, gelesen wird es nicht.</summary>
  cCppExtension = '.cbproj';
  /// <summary>Sperrdatei eines Auftrags.</summary>
  cLockName = 'build.lock';
  /// <summary>Plattformen mit eigenem Compiler in bin; für andere steht dcc32 stellvertretend: Fehlt er, fehlt der
  /// Kommandozeilen-Compiler der Installation.</summary>
  cWin32 = 'Win32';
  /// <summary>Plattform mit dcc64.</summary>
  cWin64 = 'Win64';

type
  /// <summary>Ein Lauf von --build.</summary>
  TBuildJob = class
  private
    /// <summary>Auftrag.</summary>
    FRequest: TCoreBuildRequest;
    /// <summary>Einstellungen des Ordners.</summary>
    FSettings: TServerSettings;
    /// <summary>Zugänge der Shell.</summary>
    FHost: TCoreBuildHost;
    /// <summary>Empfänger der Schritte; gehört dem Aufrufer.</summary>
    FReport: TTwinReport;
    /// <summary>Prozessläufer dieses Laufs.</summary>
    FProcess: IProcessRunner;
    /// <summary>Erkannte Ausgaben von Delphi.</summary>
    FEditions: TCoreCompilerEditions;
    /// <summary>Installation, mit der gebaut wird.</summary>
    FInstallation: TProjectInstallation;
    /// <summary>Projekte in Bau-Reihenfolge.</summary>
    FProjects: TArray<string>;
    /// <summary>Projekte der Gruppe mit ihren Abhängigkeiten; leer bei einem einzelnen Projekt.</summary>
    FMembers: TArray<TGroupMember>;
    /// <summary>Schon ermittelte Projekte, die ein Projekt unmittelbar braucht.</summary>
    FNeeded: TDictionary<string, TArray<string>>;
    /// <summary>Ordner des Auftrags.</summary>
    FJobFolder: string;
    /// <summary>Ordner mit den Dateien für MSBuild zum laufenden Projekt.</summary>
    FFolder: string;
    /// <summary>Offene Sperrdatei des Auftrags; nil, solange MSBuild nicht läuft.</summary>
    FLock: TStream;
    /// <summary>Erst der echte Lauf zeigte, dass diese Ausgabe nicht ohne IDE übersetzt; es gibt einen anderen Weg oder
    /// keinen.</summary>
    FRefused: Boolean;
    /// <summary>Ausgabe des laufenden Prozesses, soweit sie kein Fortschritt ist.</summary>
    FConsole: TArray<string>;
    /// <summary>Liest Projekt oder Gruppe; False, wenn es nichts zu bauen gibt (Grund im Bericht).</summary>
    function LoadProjects: Boolean;
    /// <summary>Compiler, an dem sich zeigt, ob die Installation ohne IDE übersetzen darf.</summary>
    function CompilerFile: string;
    /// <summary>Kann die Installation ohne IDE übersetzen?</summary>
    function Edition: TCompilerEdition;
    /// <summary>Weg nach Wunsch, Einstellung und Ausgabe.</summary>
    function ChooseWay: TTwinWayChoice;
    /// <summary>Projekte der Gruppe, die AProject unmittelbar braucht.</summary>
    function Needed(const AProject: string): TArray<string>;
    /// <summary>Baut auf dem Weg AChoice; ohne Weg steht der Grund im Bericht.</summary>
    procedure Follow(const AChoice: TTwinWayChoice);
    /// <summary>Legt den Ordner des Auftrags an und sperrt ihn; False mit Grund im Bericht, wenn ihn ein anderer Lauf
    /// hält oder er sich nicht anlegen lässt.</summary>
    function LockJob: Boolean;
    /// <summary>Weg 1: MSBuild je Projekt, bis alle fertig sind oder FRefused gilt.</summary>
    procedure BuildWithCompiler;
    /// <summary>Baut AProject mit MSBuild.</summary>
    function BuildProject(const AProject: string): TTwinStepResult;
    /// <summary>Liest AProject für das Ziel des Auftrags; False mit AReason, wenn es dafür nicht gebaut werden
    /// kann.</summary>
    function ReadProject(const AProject: string; out AInfo: TProjectInfo; out AReason: string): Boolean;
    /// <summary>Schreibt Batch und Antwortdatei für AInfo und löscht das Protokoll des vorigen Projekts.</summary>
    procedure WriteBuildFiles(const AInfo: TProjectInfo);
    /// <summary>Zeilen des Protokolls; leer, wenn MSBuild keines schrieb.</summary>
    function ReadLog: TArray<string>;
    /// <summary>Trägt Ergebnis und Meldungen eines Laufs mit dem Exit-Code AExitCode in AResult ein.</summary>
    procedure Judge(const AInfo: TProjectInfo; AExitCode: Integer; var AResult: TTwinStepResult);
    /// <summary>Warum der Prozess mit AExitCode scheiterte: seine letzten Worte, sonst der Exit-Code.</summary>
    function LastWords(const ALog: TArray<string>; AExitCode: Integer): string;
    /// <summary>Weg 2: Tools/Build-Ide.ps1.</summary>
    procedure BuildInSecondIde;
    /// <summary>Bricht ab, wenn das Skript mit dem Exit-Code AExitCode endete, ohne dass die gemeldeten Schritte den
    /// ganzen Lauf zeigen; ohne Grund sähe er vollständig aus.</summary>
    procedure JudgeScript(AExitCode: Integer);
    /// <summary>Aufruf des Skripts.</summary>
    function ScriptRequest: TProcessRequest;
    /// <summary>Merkt eine Zeile der Konsole.</summary>
    procedure TakeConsole(const ALine: string);
    /// <summary>Gibt Fortschritt des Skripts an den Bericht, andere Zeilen an TakeConsole.</summary>
    procedure TakeScript(const ALine: string);
  public
    /// <summary>Lauf für ARequest.</summary>
    constructor Create(const ARequest: TCoreBuildRequest; const ASettings: TServerSettings;
      const AHost: TCoreBuildHost; AReport: TTwinReport);
    destructor Destroy; override;
    /// <summary>Wählt den Weg und baut.</summary>
    procedure Run;
  end;

/// <summary>Mitglieder der Projektgruppe AGroupFile mit ihren Abhängigkeiten.</summary>
function MembersOf(const AGroupFile: string; const AEncodings: IFileEncodings): TArray<TGroupMember>;
begin
  // Als anonyme Methode: Free Pascal (Linux-Bau) wandelt eine überladene Klassenmethode nicht um.
  Result := TGroupOrder.Load(AGroupFile,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TCoreBootstrap.ReadSourceText(AFileName, AEncodings, AText);
    end, True);
end;

/// <summary>AName mit einer Prüfzahl aus AKey: gut lesbar und je AKey anders.</summary>
function FolderName(const AName, AKey: string): string;
begin
  Result := Format('%s-%.8x', [AName, Cardinal(LowerCase(AKey).GetHashCode)]);
end;

/// <summary>Lassen sich Quellen, Ziele und Ausgabe aus der Projektdatei AProject lesen? Bei C++ nicht.</summary>
function IsReadable(const AProject: string): Boolean;
begin
  Result := not SameText(TProjectPaths.Extension(AProject), cCppExtension);
end;

/// <summary>Enthält AItems einen Fehler?</summary>
function HasErrors(const AItems: TArray<TCompilerMessage>): Boolean;
var
  mItem: TCompilerMessage;
begin
  Result := False;
  for mItem in AItems do
  begin
    Result := Result or (mItem.Severity >= TCompilerSeverity.Error);
  end;
end;

/// <summary>AReason als Fehler des Projekts AProject, ohne Stelle und Nummer.</summary>
function ErrorOf(const AProject, AReason: string): TCompilerMessage;
begin
  Result := Default(TCompilerMessage);
  Result.FileName := AProject;
  Result.Line := -1;
  Result.Column := -1;
  Result.Severity := TCompilerSeverity.Error;
  Result.Text := AReason;
end;

{ TBuildJob }

constructor TBuildJob.Create(const ARequest: TCoreBuildRequest; const ASettings: TServerSettings;
  const AHost: TCoreBuildHost; AReport: TTwinReport);
begin
  inherited Create;
  FRequest := ARequest;
  FRequest.Target := TPath.GetFullPath(ARequest.Target);
  if FRequest.Script <> '' then
  begin
    // Das Skript läuft im Ordner des Projekts.
    FRequest.Script := TPath.GetFullPath(FRequest.Script);
  end;
  FNeeded := TDictionary<string, TArray<string>>.Create;
  FSettings := ASettings;
  FHost := AHost;
  FReport := AReport;
  FProcess := AHost.NewProcess();
  FEditions := TCoreCompilerEditions.Create(FProcess, AHost.Logger, AHost.EditionsFile);
end;

destructor TBuildJob.Destroy;
begin
  FLock.Free;
  FEditions.Free;
  FNeeded.Free;
  inherited;
end;

procedure TBuildJob.Run;
begin
  if not LoadProjects then
  begin
    Exit;
  end;
  FInstallation := TProjectInstallation.Choose(FProjects[0], FSettings.DelphiVersion, FHost.Factories);
  Follow(ChooseWay);
  if FRefused then
  begin
    Follow(ChooseWay);
  end;
end;

procedure TBuildJob.Follow(const AChoice: TTwinWayChoice);
begin
  case AChoice.Way of
    TTwinWay.Dcc:
    begin
      FReport.Way(AChoice.Way);
      if LockJob then
      begin
        BuildWithCompiler;
      end;
    end;
    TTwinWay.SecondIde:
    begin
      FReport.Way(AChoice.Way);
      BuildInSecondIde;
    end;
  else
    FReport.Fail(AChoice.Reason);
  end;
end;

function TBuildJob.LockJob: Boolean;
var
  mFile, mError: string;
  mOpened: TTextExclusiveOpen;
begin
  FJobFolder := TPath.Combine(TPath.Combine(FHost.TempFolder, 'Atlas'), FolderName('build',
    FRequest.Target + '|' + FRequest.Platform + '|' + FRequest.Config));
  ForceDirectories(FJobFolder);
  mFile := TPath.Combine(FJobFolder, cLockName);
  mOpened := TTextFiles.OpenExclusive(mFile, True, FLock, mError);
  Result := mOpened = TTextExclusiveOpen.Opened;
  if mOpened = TTextExclusiveOpen.Locked then
  begin
    FReport.Fail(cTexts[TBackgroundBuildText.Locked].Fmt([FRequest.Target, mFile]));
  end
  else if not Result then
  begin
    FReport.Fail(cTexts[TBackgroundBuildText.NoFolder].Fmt([FJobFolder, mError]));
  end;
end;

function TBuildJob.LoadProjects: Boolean;
var
  mExtension: string;
begin
  mExtension := TProjectPaths.Extension(FRequest.Target);
  Result := MatchText(mExtension, [cProjectExtension, cCppExtension, cGroupExtension]);
  if not Result then
  begin
    FReport.Fail(cTexts[TBackgroundBuildText.NotAProject].Fmt([FRequest.Target]));
    Exit;
  end;
  FProjects := [FRequest.Target];
  if SameText(mExtension, cGroupExtension) then
  begin
    FMembers := MembersOf(FRequest.Target, FHost.Factories.Encodings);
    FProjects := TGroupOrder.BuildOrder(FMembers);
  end;
  Result := Length(FProjects) > 0;
  if not Result then
  begin
    FReport.Fail(cTexts[TBackgroundBuildText.EmptyGroup].Fmt([FRequest.Target]));
  end;
end;

function TBuildJob.CompilerFile: string;
var
  mPlatform: string;
begin
  mPlatform := cWin32;
  if SameText(FRequest.Platform, cWin64) then
  begin
    mPlatform := cWin64;
  end;
  Result := TCompilerCommandLine.ExecutableFor(FInstallation.BdsRoot, mPlatform);
end;

function TBuildJob.Edition: TCompilerEdition;
begin
  Result := TCompilerEdition.Missing;
  if FInstallation.BdsRoot <> '' then
  begin
    Result := FEditions.Resolve(FInstallation.BdsRoot, FInstallation.Version, CompilerFile);
  end;
end;

function TBuildJob.ChooseWay: TTwinWayChoice;
var
  mEdition: TCompilerEdition;
  mNeedsCompiler: Boolean;
begin
  // Wer die zweite IDE oder gar keinen Compiler will, braucht keinen Probelauf.
  mEdition := TCompilerEdition.Unknown;
  mNeedsCompiler := (FRequest.Wish <> TTwinWish.SecondIde) and
    (TCompilerSettings.From(FSettings).Backend <> TCompilerBackendSetting.Off);
  if mNeedsCompiler then
  begin
    mEdition := Edition;
  end;
  Result := TTwinWays.ChooseWished(FRequest.Wish,
    TCompilerBackends.Choose(TCompilerSettings.From(FSettings).Backend, mEdition),
    mEdition, (FRequest.Script <> '') and TFile.Exists(FRequest.Script));
  if mNeedsCompiler and (Result.Way = TTwinWay.None) and (FInstallation.BdsRoot = '') then
  begin
    // Der Grund zu Missing nennte die Starter Edition und riete zur zweiten IDE; ohne Delphi hilft beides nicht.
    Result.Reason := cTexts[TBackgroundBuildText.NoInstallation].Fmt([
      TDelphiVersions.ProductName(FInstallation.Version)]);
  end;
end;

function TBuildJob.Needed(const AProject: string): TArray<string>;
begin
  if not FNeeded.TryGetValue(AProject, Result) then
  begin
    Result := TGroupOrder.NeededProjects(FMembers, AProject);
    FNeeded.Add(AProject, Result);
  end;
end;

procedure TBuildJob.BuildWithCompiler;
var
  mPlan: TTwinPlan;
  mTarget: TTwinTarget;
  mIndex: Integer;
  mResult: TTwinStepResult;
begin
  FReport.Projects(FProjects);
  mTarget.Platform := FRequest.Platform;
  mTarget.Configuration := FRequest.Config;
  mPlan := TTwinPlan.Create(FProjects, TArray<TTwinTarget>.Create(mTarget), '', Needed);
  try
    mIndex := 0;
    while (mIndex < mPlan.Count) and not FRefused do
    begin
      mResult := Default(TTwinStepResult);
      mResult.Project := mPlan.Step(mIndex).Project;
      mResult.Skipped := mPlan.Step(mIndex).SkippedBecause;
      if mResult.Skipped = '' then
      begin
        FReport.Building(mResult.Project);
        mResult := BuildProject(mResult.Project);
        mPlan.Report(mIndex, Ord(not mResult.Ok), 0, 0, 0);
      end;
      FReport.Done(mResult);
      Inc(mIndex);
    end;
  finally
    mPlan.Free;
  end;
end;

function TBuildJob.ReadProject(const AProject: string; out AInfo: TProjectInfo; out AReason: string): Boolean;
begin
  AInfo := Default(TProjectInfo);
  AReason := '';
  if not TFile.Exists(AProject) then
  begin
    AReason := cTexts[TBackgroundBuildText.ProjectMissing].Fmt([AProject]);
    Exit(False);
  end;
  if not IsReadable(AProject) then
  begin
    AInfo.FileName := AProject;
    AInfo.Config := FRequest.Config;
    AInfo.Platform := FRequest.Platform;
    Exit(True);
  end;
  try
    AInfo := FInstallation.ReadProject(AProject, FRequest.Config, FRequest.Platform);
    AReason := TDprojReader.CheckTarget(AInfo, FRequest.Config, FRequest.Platform);
  except
    on E: EProjectError do
      AReason := E.Message;
  end;
  Result := AReason = '';
end;

procedure TBuildJob.WriteBuildFiles(const AInfo: TProjectInfo);
var
  mCall: TMsBuildCall;
  mLog: string;
begin
  FFolder := TPath.Combine(FJobFolder, FolderName(TProjectPaths.BaseName(AInfo.FileName), AInfo.FileName));
  ForceDirectories(FFolder);
  mCall.ProjectFile := AInfo.FileName;
  // Immer ausdrücklich, auch die eingestellten: Eine Umgebungsvariable PLATFORM oder CONFIG gälte sonst.
  mCall.Config := AInfo.Config;
  mCall.Platform := AInfo.Platform;
  mCall.Rebuild := FRequest.Rebuild;
  TAtomicFile.WriteText(TPath.Combine(FFolder, TMsBuild.cScriptName), TMsBuild.Script, TEncoding.ASCII);
  TAtomicFile.WriteText(TPath.Combine(FFolder, TMsBuild.cResponseName), TMsBuild.ResponseFile(mCall), TEncoding.UTF8);
  mLog := TPath.Combine(FFolder, TMsBuild.cLogName);
  if TFile.Exists(mLog) then
  begin
    TFile.Delete(mLog);
  end;
end;

function TBuildJob.BuildProject(const AProject: string): TTwinStepResult;
var
  mInfo: TProjectInfo;
  mWatch: TStopwatch;
  mExitCode: Integer;
begin
  Result := Default(TTwinStepResult);
  Result.Project := AProject;
  mWatch := TStopwatch.StartNew;
  FConsole := nil;
  try
    if not ReadProject(AProject, mInfo, Result.Reason) then
    begin
      Exit;
    end;
    WriteBuildFiles(mInfo);
    mExitCode := FProcess.Run(TMsBuild.Request(FFolder, FHost.CommandShell, FInstallation.BdsRoot), TakeConsole);
    Result.Seconds := Round(mWatch.Elapsed.TotalSeconds);
    Judge(mInfo, mExitCode, Result);
  except
    // Eine gesperrte Datei oder ein Programm, das nicht startet, trifft nur dieses Projekt.
    on E: EAtomicFileError do
    begin
      Result.Reason := cTexts[TBackgroundBuildText.NoFolder].Fmt([FFolder, E.Message]);
    end;
    on E: Exception do
    begin
      Result.Reason := E.Message;
    end;
  end;
end;

function TBuildJob.ReadLog: TArray<string>;
var
  mLog: string;
begin
  Result := nil;
  mLog := TPath.Combine(FFolder, TMsBuild.cLogName);
  if TFile.Exists(mLog) then
  begin
    Result := TFile.ReadAllLines(mLog, TEncoding.UTF8);
  end;
end;

procedure TBuildJob.Judge(const AInfo: TProjectInfo; AExitCode: Integer; var AResult: TTwinStepResult);
var
  mLog: TArray<string>;
  mProgram: string;
begin
  mLog := ReadLog;
  AResult.Messages := TMsBuild.Messages(mLog, AInfo.FileName);
  AResult.Ok := (AExitCode = 0) and not HasErrors(AResult.Messages);
  if AResult.Ok then
  begin
    mProgram := TProjectPaths.ExecutableOf(AInfo);
    // Wohin ein C++-Projekt schreibt, steht nur in ihm selbst.
    if IsReadable(AInfo.FileName) and TFile.Exists(mProgram) then
    begin
      AResult.Output := mProgram;
    end;
  end
  else if TCompilerEditions.HasLicenseText(mLog) or TCompilerEditions.HasLicenseText(FConsole) then
  begin
    // Der Probelauf hielt den Compiler für nutzbar; der nächste Lauf weiß es besser.
    FEditions.Remember(FInstallation.BdsRoot, FInstallation.Version, CompilerFile, TCompilerEdition.NoCommandLine);
    FRefused := ChooseWay.Way <> TTwinWay.Dcc;
    AResult.Messages := nil;
    AResult.Reason := TCompilerEditions.Describe(TCompilerEdition.NoCommandLine);
  end
  else if Length(AResult.Messages) = 0 then
  begin
    AResult.Reason := LastWords(mLog, AExitCode);
  end
  else if not HasErrors(AResult.Messages) then
  begin
    AResult.Messages := AResult.Messages + [ErrorOf(AInfo.FileName, LastWords(mLog, AExitCode))];
  end;
end;

function TBuildJob.LastWords(const ALog: TArray<string>; AExitCode: Integer): string;
begin
  Result := TCompilerOutputParser.ReasonOf(ALog, FConsole);
  if Result = '' then
  begin
    Result := cTexts[TBackgroundBuildText.ExitCode].Fmt([AExitCode]);
  end;
end;

function TBuildJob.ScriptRequest: TProcessRequest;
begin
  Result := Default(TProcessRequest);
  Result.Executable := FHost.PowerShell;
  Result.Arguments := ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', FRequest.Script, '-Project',
    FRequest.Target];
  if FRequest.Platform <> '' then
  begin
    Result.Arguments := Result.Arguments + ['-Platform', FRequest.Platform];
  end;
  if FRequest.Config <> '' then
  begin
    Result.Arguments := Result.Arguments + ['-Configuration', FRequest.Config];
  end;
  if FSettings.DelphiVersion <> '' then
  begin
    // Ohne Vorgabe gilt die Version, für die das Skript eingerichtet ist.
    Result.Arguments := Result.Arguments + ['-Version', FInstallation.Version];
  end;
  if FRequest.Rebuild then
  begin
    Result.Arguments := Result.Arguments + ['-Mode', 'build'];
  end
  else
  begin
    Result.Arguments := Result.Arguments + ['-Mode', 'make'];
  end;
  Result.Arguments := Result.Arguments + ['-ContinueOnError', '-Json'];
  Result.WorkingDir := ExtractFileDir(FRequest.Target);
  Result.ConsoleOutput := True;
  Result.WholeTree := True;
  Result.LowPriority := True;
end;

procedure TBuildJob.BuildInSecondIde;
var
  mExitCode: Integer;
begin
  if FHost.PowerShell = '' then
  begin
    FReport.Fail(cTexts[TBackgroundBuildText.NoPowerShell].Text);
    Exit;
  end;
  FConsole := nil;
  try
    mExitCode := FProcess.Run(ScriptRequest, TakeScript);
  except
    on E: EProcessError do
    begin
      FReport.Fail(E.Message);
      Exit;
    end;
  end;
  if (FReport.Error = '') and (FReport.Count = 0) then
  begin
    FReport.TakeResult(string.Join(#10, FConsole));
  end;
  if FReport.Error = '' then
  begin
    JudgeScript(mExitCode);
  end;
end;

procedure TBuildJob.JudgeScript(AExitCode: Integer);
begin
  // Ein Lauf, der mittendrin stirbt, meldet nur seine fertigen Projekte.
  if (FReport.Count = 0) or ((AExitCode <> 0) and (FReport.Ok or not FReport.Complete)) then
  begin
    FReport.Fail(LastWords(nil, AExitCode));
  end
  else if not FReport.Complete then
  begin
    // Ein eigenes Skript kann mit 0 enden, obwohl angekündigte Projekte fehlen.
    FReport.Fail(cTexts[TBackgroundBuildText.ResultsMissing].Fmt([FRequest.Script, FReport.Count]));
  end;
end;

procedure TBuildJob.TakeConsole(const ALine: string);
begin
  FConsole := FConsole + [ALine];
end;

procedure TBuildJob.TakeScript(const ALine: string);
begin
  if not FReport.Take(ALine) then
  begin
    TakeConsole(ALine);
  end;
end;

{ TCoreBackgroundBuild }

class procedure TCoreBackgroundBuild.Run(const ARequest: TCoreBuildRequest; const ASettings: TServerSettings;
  const AHost: TCoreBuildHost; AReport: TTwinReport);
var
  mJob: TBuildJob;
begin
  mJob := TBuildJob.Create(ARequest, ASettings, AHost, AReport);
  try
    mJob.Run;
  finally
    mJob.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.BackgroundBuild', cTexts);

end.
