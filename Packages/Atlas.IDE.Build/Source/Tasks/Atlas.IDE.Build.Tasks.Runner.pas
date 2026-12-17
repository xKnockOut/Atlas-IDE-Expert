/// <summary>Projektaufgaben ohne IDE: Definitionen laden, Läufe starten, Tasten, Statuszeilen und Verlauf
/// pflegen.</summary>
/// <remarks>
/// Projektaufgaben (#900), Ablauf ohne IDE:
/// - Definitionen aus dem Abschnitt „tasks“ von atlas.json neben der .dproj, neben der .groupproj der geöffneten
///   Projektgruppe (#2297) und der globalen %APPDATA%\Atlas\settings.json (Projekt vor Gruppe vor global). Der
///   Takt der Shell (Tick) merkt Projektwechsel und geänderte Dateien und lädt neu; dann
///   werden Tasten und Statuszeilen neu angelegt. Verworfene Einträge stehen
///   einmal in der Meldungsansicht (Gruppe Atlas).
/// - Start über Befehlspalette (Choose), Menü Atlas › Aufgaben (MenuItems,
///   RunFromMenu; das Modul Build baut daraus Einträge ohne Befehl, #1455),
///   Taste je Aufgabe (key; Konflikte meldet TAtlasIdeKeyBinding), „Alle
///   Prüfungen ausführen“ (Gruppe check nacheinander bzw. mit
///   tasks.runChecksParallel gleichzeitig), „Letzte Aufgabe wiederholen“,
///   Statuszeile und Schnellaktion der Willkommensseite (RunInProject).
///   Vorher speichert tasks.saveBeforeRun geänderte Dateien.
/// - Läufe und Reihen führt TAtlasTaskFlow (Kern); jeder Lauf ist ein
///   eigener Thread mit eigenem Prozess (IAtlasTaskLauncher aus der Fabrik
///   der Shell, dort TAtlasTaskThreadLauncher mit TAtlasTaskProcess:
///   Job-Objekt, Zeitlimit, Abbruch). Zeilen und erkannte
///   Fundstellen kommen gesammelt alle 100 ms über TAtlasMainThread ins
///   Register „Atlas-Aufgaben“ (IAtlasTaskOutput).
/// - Ende eines Laufs: Kopfzeile grün/rot, letzter Lauf in tasks.json
///   (%APPDATA%\Atlas) und im Statusfeld, mit tasks.problemsFromOutput die
///   Befunde im Problemspeicher (Quelle = Aufgabenname; ein Abbruch lässt die
///   vorigen stehen). Ausgeblendete Aufgaben (ChooseFindings) merkt sich
///   tasks.json je Projekt.
/// - Vor dem Build (BeforeCompile, über CreateParticipant an den
///   Compile-Ereignissen #527): Entscheidung in TAtlasTaskPreBuild des
///   Ablaufs. Mit block
///   bricht Atlas den Build ab, lässt die Prüfungen im Hintergrund laufen
///   (die IDE bleibt bedienbar) und baut nach bestandenem Lauf über OnRebuild
///   neu; ein Verstoß meldet „Name: n Fehler, Build abgebrochen“ in der Gruppe
///   Atlas, wie der Release-Wächter (#529). Mit warn läuft der Build sofort.
/// - Aufgaben nach dem Speichern (#2299, runOn "save"): Entscheidung und Entprellen in
///   Atlas.IDE.Build.Tasks.SaveTrigger (TAtlasTaskSaveRuns, von der Shell geführt); der Läufer startet sie mit
///   RunInProject und dem Auslöser. Läuft die Aufgabe schon, wird sie abgebrochen und neu gestartet
///   (TAtlasTaskFlow.RunTriggered); tasks.saveBeforeRun greift dann nicht.
/// - Destroy bricht laufende Aufgaben ab und wartet auf ihre Threads; was sie
///   danach noch einreihen, prüft den Merker TAlive und tut nichts.
/// Nur im Hauptthread.
/// Projekte und Dateien: Atlas.IDE.Build.Tasks.Projects; Tasten und Statuszeilen:
/// Atlas.IDE.Build.Tasks.Shortcuts. Was nur die IDE kann (Ausgabe, Palette, Meldungen, Speichern, Tasten,
/// Problemspeicher) reicht die Shell im TAtlasTaskRunnerHost (Atlas.IDE.Build.Shell.Tasks).</remarks>
unit Atlas.IDE.Build.Tasks.Runner;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Runs,
  Atlas.IDE.Build.Tasks.RunFlow,
  Atlas.IDE.Build.Tasks.Projects,
  Atlas.IDE.Build.Tasks.Shortcuts,
  Atlas.IDE.Build.Tasks.Trust;

type
  /// <summary>Eintrag im Untermenü Atlas › Aufgaben.</summary>
  TAtlasTaskMenuItem = record
    Name: string;
    Caption: string;
  end;

  /// <summary>Build nach bestandener Prüfung neu starten; False mit Grund.</summary>
  TAtlasTasksRebuildFunc = reference to function(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
  /// <summary>Ein Lauf ist fertig (Projekt-.dproj, '' ohne Projekt).</summary>
  TAtlasTasksFinishedProc = reference to procedure(const AProject: string; const ARun: TAtlasTaskRun);
  /// <summary>Zeile in der Meldungsansicht (Gruppe Atlas); AShow holt die Ansicht nach vorn.</summary>
  TAtlasTaskSay = reference to procedure(const AText: string; AShow: Boolean);
  /// <summary>Geöffnete .groupproj, die das Projekt AProject enthält; '' ohne.</summary>
  TAtlasTaskGroupFileOf = reference to function(const AProject: string): string;
  /// <summary>Zeilen einer Datei (Puffer vor Platte); False, wenn sie nicht zu lesen ist.</summary>
  TAtlasTaskReadLines = reference to function(const AFileName: string; out ALines: TArray<string>): Boolean;

  /// <summary>Was der Läufer von der IDE braucht; setzt die Shell.</summary>
  TAtlasTaskRunnerHost = record
    /// <summary>Register „Atlas-Aufgaben“.</summary>
    Output: IAtlasTaskOutput;
    NewLauncher: TAtlasTaskLauncherFactory;
    BindKey: TAtlasTaskBindKey;
    ShowPalette: TAtlasTaskShowPalette;
    Say: TAtlasTaskSay;
    /// <summary>Geänderte Dateien speichern (ohne Projekte und Gruppen).</summary>
    SaveModified: TProc;
    /// <summary>Problemspeicher; nil ohne.</summary>
    ProblemStore: TFunc<TAtlasProblemStore>;
    /// <summary>.dproj des aktiven Projekts, '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Gespeicherte .groupproj der geöffneten Projektgruppe, wenn sie das Projekt AProject (.dproj) enthält;
    /// sonst ''. Fehlt die Funktion, gibt es keine Gruppe.</summary>
    GroupFileOf: TAtlasTaskGroupFileOf;
    ReadLines: TAtlasTaskReadLines;
    /// <summary>Zustimmungen für selbst startende Aufgaben (F-13), gehört dem Aufrufer; nil: nichts startet von
    /// selbst.</summary>
    Trust: TAtlasTaskTrust;
  end;

  TAtlasTaskRunner = class
  private type
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;

    /// <summary>Merker, ob der Läufer noch lebt, und eine Referenz, die ihn für eingereihte Einträge hält.</summary>
    TKeepAlive = record
      Flag: TAlive;
      Ref: IInterface;
    end;

    /// <summary>Geladene Aufgaben des aktiven Projekts; der Takt merkt Änderungen.</summary>
    TLoaded = record
      Project: string;
      Signature: string;
      Tasks: TAtlasTaskDefinitions;
      IssuesShown: string;
      /// <summary>TaskNamesOf: Namen je Projekt, damit die Willkommensseite nicht bei jedem Neuaufbau die
      /// atlas.json liest.</summary>
      Names: TAtlasTaskNames;
    end;

    /// <summary>Verlauf in tasks.json; Kept = gesperrt gelesen, nicht überschreiben.</summary>
    THistory = record
      Data: TAtlasTaskHistory;
      Kept: Boolean;
    end;

    THandlers = record
      OnRebuild: TAtlasTasksRebuildFunc;
      OnFinished: TAtlasTasksFinishedProc;
    end;
  private
    FAlive: TKeepAlive;
    FHost: TAtlasTaskRunnerHost;
    FOutput: IAtlasTaskOutput;
    FHistory: THistory;
    FFlow: TAtlasTaskFlow;
    /// <summary>Starter der Läufe, auch für die Frage, ob eine Aufgabe hier laufen kann.</summary>
    FLauncher: IAtlasTaskLauncher;
    FShortcuts: TAtlasTaskShortcuts;
    FLoaded: TLoaded;
    FHandlers: THandlers;
    /// <summary>Lädt die Aufgaben des aktiven Projekts neu, wenn sich etwas geändert hat oder AForce gesetzt
    /// ist.</summary>
    procedure Refresh(AForce: Boolean);
    /// <summary>Die .groupproj, aus der AProject Aufgaben bekommt; '' ohne.</summary>
    function GroupFileOf(const AProject: string): string;
    /// <summary>Aktualisiert die Statuszeile der Aufgabe AName mit dem letzten Lauf.</summary>
    procedure UpdateStatus(const AName: string);
    /// <summary>Startet die Aufgaben ATasks von AProject als Reihe mit den Einstellungen AModes; APreBuild: Reihe vor
    /// dem Build.</summary>
    procedure StartBatch(const AProject: string; const ATasks: TAtlasTaskDefinitions;
      const AModes: TArray<TAtlasTaskBeforeBuild>; APreBuild: Boolean);
    /// <summary>Meldung des Ablaufs: Status, Texte, Ende eines Laufs, Neubau.</summary>
    procedure Noted(const ANote: TAtlasTaskFlowNote);
    /// <summary>Lauf AId im Projekt AKey ist fertig: Ausgabe, Verlauf, Probleme, Status, OnFinished.</summary>
    procedure RunEnded(AId: Integer; const AKey: string; const ARun: TAtlasTaskRun);
    /// <summary>Kurztext zum letzten Lauf von AName im Projekt AProject („läuft“ oder Ergebnis).</summary>
    function LastText(const AProject, AName: string): string;
  public
    /// <summary>AHost.NewLauncher legt den Starter der Läufe an (Shell: TAtlasTaskThreadLauncher).</summary>
    constructor Create(const AHost: TAtlasTaskRunnerHost);
    destructor Destroy; override;
    /// <summary>Takt der Shell (alle 2 s): Projektwechsel und geänderte Dateien merken.</summary>
    procedure Tick;

    /// <summary>Aufgaben des aktiven Projekts (lädt neu, wenn sich etwas geändert hat).</summary>
    function Definitions: TAtlasTaskDefinitions;
    /// <summary>Namen der Aufgaben von AProject (Schnellaktion „Aufgaben ▾“); neu gelesen nur nach Änderung der
    /// atlas.json bzw. der globalen Datei.</summary>
    function TaskNamesOf(const AProject: string): TArray<string>;
    /// <summary>Palettenfenster „Aufgabe ausführen …“.</summary>
    procedure Choose;
    /// <summary>Aufgabe AName des aktiven Projekts; False mit Grund.</summary>
    function RunByName(const AName: string; out AReason: string): Boolean;
    /// <summary>Aufgabe AName des Projekts AProject (Schnellaktion, auch nicht geöffnete Projekte). ATrigger: Auslöser
    /// für die Kopfzeile (z. B. „nach Speichern von A.pas“, #2299); mit Auslöser startet eine laufende Aufgabe neu,
    /// statt zu scheitern, und die zuletzt gestartete Aufgabe bleibt, wie sie ist.
    /// AKind: Auslöser; außer Manual startet die Aufgabe von selbst und nur mit Zustimmung des Benutzers (F-13,
    /// TAtlasTaskTrust), sonst AReason.</summary>
    function RunInProject(const AProject, AName, ATrigger: string; out AReason: string;
      AKind: TAtlasTaskTrustKind): Boolean;
    /// <summary>Startet alle Prüfungen (Gruppe check) des aktiven Projekts.</summary>
    procedure RunChecks;
    /// <summary>Startet die zuletzt einzeln gestartete Aufgabe erneut.</summary>
    procedure RepeatLast;
    /// <summary>Bricht alle laufenden Aufgaben ab und meldet, wie viele es waren.</summary>
    procedure CancelAll;
    /// <summary>„nur Befunde“ / „ganze Ausgabe“ umschalten (tasks.onlyFindings).</summary>
    procedure ToggleOutput;
    /// <summary>Palette: Befunde je Aufgabe ein- oder ausblenden.</summary>
    procedure ChooseFindings;
    /// <summary>Einträge des Untermenüs Atlas › Aufgaben für das aktive Projekt: Name und Text („Gruppe: Name
    /// (letzter Lauf)“ mit Taste).</summary>
    function MenuItems: TArray<TAtlasTaskMenuItem>;
    /// <summary>Aufgabe AName aus dem Menü starten; ein Grund für „nicht gestartet“ erscheint in der
    /// Meldungsansicht.</summary>
    procedure RunFromMenu(const AName: string);
    /// <summary>Vor einem Compile (Compile-Ereignisse): True bricht ab, AReason für das Meldungsfenster. AStep ist
    /// der Schritt für die Schrittübersicht (#2302), was der Build mit den Aufgaben tat; Id leer ohne Aufgaben.
    /// ADecide = False entscheidet nichts und startet nichts (ein Teilnehmer davor hat abgebrochen): AStep ist dann
    /// „nicht gelaufen“, wenn die Aufgaben vor dem Build etwas bewirkt hätten.</summary>
    function BeforeCompile(const AProject: TAtlasCompileProject; ADecide: Boolean; out AReason: string;
      out AStep: TAtlasBuildStep): Boolean;
    /// <summary>Einstellungen übernehmen (tasks.onlyFindings, Tasten).</summary>
    procedure ApplySettings;
    /// <summary>Läuft eine Aufgabe?</summary>
    function Busy: Boolean;
    /// <summary>Teilnehmer der Compile-Ereignisse, der an AGet() weitergibt (nil = nichts).</summary>
    class function CreateParticipant(const AGet: TFunc<TAtlasTaskRunner>): TAtlasCompileParticipant; static;
    /// <summary>Neubau des Projekts, den eine Aufgabe anfordert.</summary>
    property OnRebuild: TAtlasTasksRebuildFunc read FHandlers.OnRebuild write FHandlers.OnRebuild;
    /// <summary>Wird nach dem Ende jedes Laufs mit Projekt und Ergebnis gerufen.</summary>
    property OnFinished: TAtlasTasksFinishedProc read FHandlers.OnFinished write FHandlers.OnFinished;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Build.Tasks.Definitions,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Build.Tasks.Plan,
  Atlas.IDE.Build.Tasks.PreBuild,
  Atlas.IDE.Build.Tasks.Steps,
  Atlas.IDE.Build.Tasks.Reports,
  Atlas.IDE.Build.Tasks.Texts,
  Atlas.Plugin.Settings.Access;

const
  cHistoryWhat = 'Verlauf der Projektaufgaben';

type
  /// <summary>Gibt CancelCompile an die Aufgaben weiter (die Ereignisse besitzen den Teilnehmer) und merkt deren
  /// Schritt für StepReport (#2302).</summary>
  TParticipant = class(TAtlasCompileParticipant)
  private
    FGet: TFunc<TAtlasTaskRunner>;
    FStep: TAtlasBuildStep;
  public
    constructor Create(const AGet: TFunc<TAtlasTaskRunner>);
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
  end;

{ TParticipant }

constructor TParticipant.Create(const AGet: TFunc<TAtlasTaskRunner>);
begin
  inherited Create;
  FGet := AGet;
end;

function TParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
var
  mTasks: TAtlasTaskRunner;
begin
  AReason := '';
  FStep := Default(TAtlasBuildStep);
  mTasks := FGet();
  Result := (mTasks <> nil) and mTasks.BeforeCompile(AProject, True, AReason, FStep);
end;

function TParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
var
  mTasks: TAtlasTaskRunner;
  mReason: string;
begin
  AStep := FStep;
  FStep := Default(TAtlasBuildStep);
  mTasks := FGet();
  if not ARan and (mTasks <> nil) then
  begin
    mTasks.BeforeCompile(AProject, False, mReason, AStep);
  end;
  Result := AStep.Id <> '';
end;

/// <summary>Lebt der Läufer noch? Hält nur den Merker, nicht den Läufer.</summary>
function AliveCheck(const AKeep: TAtlasTaskRunner.TKeepAlive): TFunc<Boolean>;
var
  mFlag: TAtlasTaskRunner.TAlive;
  mRef: IInterface;
begin
  mFlag := AKeep.Flag;
  mRef := AKeep.Ref;
  Result :=
    function: Boolean
    begin
      Result := (mRef <> nil) and mFlag.Alive;
    end;
end;

/// <summary>Aufgabe nach Namen starten; ein Grund für „nicht gestartet“ erscheint in der Meldungsansicht.</summary>
function RunFromMenuOf(AOwner: TAtlasTaskRunner): TProc<string>;
begin
  Result :=
    procedure(AName: string)
    begin
      AOwner.RunFromMenu(AName);
    end;
end;

/// <summary>Wahl an APick weitergeben, solange der Läufer lebt (unter dem Schutz des Features).</summary>
function GuardedPick(const AAlive: TFunc<Boolean>; const APick: TProc<string>): TProc<string>;
begin
  Result :=
    procedure(AId: string)
    begin
      if not AAlive() then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.Tasks,
        procedure
        begin
          APick(AId);
        end);
    end;
end;

procedure LoadHistory(var AHistory: TAtlasTaskRunner.THistory);
var
  mData: TAtlasTaskHistory;
begin
  mData := AHistory.Data;
  AHistory.Kept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(TAtlasTaskProjects.HistoryFile, cHistoryWhat,
    function(const AText: string): Boolean
    begin
      Result := mData.FromJson(AText);
    end));
end;

procedure SaveHistory(const AHistory: TAtlasTaskRunner.THistory);
begin
  // Gesperrt gelesene Datei nicht mit dem Stand dieser Sitzung überschreiben.
  if AHistory.Kept then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(TAtlasTaskProjects.HistoryFile, AHistory.Data.ToJson);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cHistoryWhat, E);
  end;
end;

{ TAtlasTaskRunner }

/// <summary>Ende eines Laufs an den Ablauf; eigene Routine, damit die Referenz nur AOwner einfängt.</summary>
function EndedOf(AOwner: TAtlasTaskRunner): TAtlasTaskRunEnded;
begin
  Result :=
    procedure(AId: Integer; const ARun: TAtlasTaskRun)
    begin
      AOwner.FFlow.Finished(AId, ARun);
    end;
end;

function NotedOf(AOwner: TAtlasTaskRunner): TAtlasTaskFlowNoted;
begin
  Result :=
    procedure(const ANote: TAtlasTaskFlowNote)
    begin
      AOwner.Noted(ANote);
    end;
end;

constructor TAtlasTaskRunner.Create(const AHost: TAtlasTaskRunnerHost);
begin
  inherited Create;
  FHost := AHost;
  FAlive.Flag := TAlive.Create;
  FAlive.Flag.Alive := True;
  FAlive.Ref := FAlive.Flag;
  FOutput := AHost.Output;
  FOutput.OnlyFindings := TAtlasSettings.Current.TasksOnlyFindings;
  FHistory.Data := TAtlasTaskHistory.Create;
  FLauncher := AHost.NewLauncher(FOutput, EndedOf(Self), AliveCheck(FAlive));
  FFlow := TAtlasTaskFlow.Create(FLauncher, NotedOf(Self));
  FShortcuts := TAtlasTaskShortcuts.Create(AHost.BindKey);
  FLoaded.Names := TAtlasTaskNames.Create;
  LoadHistory(FHistory);
  Refresh(True);
end;

destructor TAtlasTaskRunner.Destroy;
begin
  FAlive.Flag.Alive := False;
  // Laufende Aufgaben beenden (Job-Objekt) und auf ihre Threads warten; der Starter gehört dem Ablauf.
  FreeAndNil(FFlow);
  FLauncher := nil;
  FreeAndNil(FShortcuts);
  FreeAndNil(FLoaded.Names);
  FreeAndNil(FHistory.Data);
  // Schutznetz: Scheitert das Leeren des Registers, wird der Läufer trotzdem ganz abgebaut.
  try
    if FOutput <> nil then
    begin
      FOutput.Clear;
    end;
  finally
    FOutput := nil;
    FHost := Default(TAtlasTaskRunnerHost);
    FAlive.Ref := nil;
    inherited Destroy;
  end;
end;

procedure TAtlasTaskRunner.Tick;
begin
  TAtlasGuard.Run(TAtlasFeature.Tasks,
    procedure
    begin
      Refresh(False);
    end);
end;

function TAtlasTaskRunner.GroupFileOf(const AProject: string): string;
begin
  Result := '';
  if Assigned(FHost.GroupFileOf) then
  begin
    Result := FHost.GroupFileOf(AProject);
  end;
end;

procedure TAtlasTaskRunner.Refresh(AForce: Boolean);
var
  mProject, mGroup, mSignature, mShown, mIssue: string;
  mIssues: TArray<string>;
  mTask: TAtlasTaskDefinition;
begin
  mProject := FHost.ActiveProject();
  mGroup := GroupFileOf(mProject);
  mSignature := TAtlasTaskProjects.SignatureOf(mProject, mGroup);
  if not AForce and (mSignature = FLoaded.Signature) then
  begin
    Exit;
  end;
  FLoaded.Signature := mSignature;
  FLoaded.Project := mProject;
  FLoaded.Tasks := TAtlasTaskProjects.DefinitionsOf(mProject, mGroup, mIssues);
  // Verworfene Einträge (mit ihrer Datei) einmal je Stand melden.
  mShown := string.Join(#10, mIssues);
  if (mShown <> '') and (mShown <> FLoaded.IssuesShown) then
  begin
    for mIssue in mIssues do
    begin
      FHost.Say(mIssue, False);
    end;
  end;
  FLoaded.IssuesShown := mShown;
  FShortcuts.Rebuild(FLoaded.Tasks, RunFromMenuOf(Self), AliveCheck(FAlive));
  for mTask in FLoaded.Tasks do
  begin
    UpdateStatus(mTask.Name);
  end;
end;

procedure TAtlasTaskRunner.UpdateStatus(const AName: string);
var
  mLast: TAtlasTaskLastRun;
  mState: TAtlasStatusState;
  mKey: string;
  mRunning: Boolean;
begin
  mKey := TAtlasTaskProjects.KeyOf(FLoaded.Project);
  mLast := Default(TAtlasTaskLastRun);
  mRunning := FFlow.IsRunning(mKey, AName);
  mState := TAtlasTaskPlan.StatusState(mRunning, not mRunning and FHistory.Data.LastRun(mKey, AName, mLast), mLast);
  FShortcuts.Update(AName, AName + ': ' + LastText(mKey, AName), mState, LastText(mKey, AName));
end;

/// <summary>Projekt AProject mit seinem Schlüssel für Verlauf und „läuft schon“.</summary>
function TargetOf(const AProject: string): TAtlasTaskTarget;
begin
  Result := TAtlasTaskTarget.Create(AProject, TAtlasTaskProjects.KeyOf(AProject));
end;

procedure TAtlasTaskRunner.StartBatch(const AProject: string; const ATasks: TAtlasTaskDefinitions;
  const AModes: TArray<TAtlasTaskBeforeBuild>; APreBuild: Boolean);
begin
  FFlow.RunBatch(TargetOf(AProject), ATasks, AModes, APreBuild, TAtlasSettings.Current.TasksRunChecksParallel);
end;

function TAtlasTaskRunner.LastText(const AProject, AName: string): string;
var
  mLast: TAtlasTaskLastRun;
  mHas: Boolean;
begin
  if FFlow.IsRunning(AProject, AName) then
  begin
    Exit(TAtlasTasksTexts.Text(TAtlasTasksTextId.RunningShort));
  end;
  mHas := FHistory.Data.LastRun(AProject, AName, mLast);
  Result := TAtlasTaskTexts.LastResult(mLast, mHas);
end;

function TAtlasTaskRunner.Definitions: TAtlasTaskDefinitions;
begin
  Refresh(False);
  Result := FLoaded.Tasks;
end;

function TAtlasTaskRunner.TaskNamesOf(const AProject: string): TArray<string>;
begin
  Result := FLoaded.Names.NamesOf(AProject, GroupFileOf(AProject));
end;

procedure TAtlasTaskRunner.Choose;
var
  mTasks: TAtlasTaskDefinitions;
  mTask: TAtlasTaskDefinition;
  mCommands: TArray<TAtlasCommand>;
  mCommand: TAtlasCommand;
  mKey: string;
begin
  mTasks := Definitions;
  if Length(mTasks) = 0 then
  begin
    FHost.Say(TAtlasTasksTexts.Text(TAtlasTasksTextId.None), True);
    Exit;
  end;
  mKey := TAtlasTaskProjects.KeyOf(FLoaded.Project);
  mCommands := nil;
  for mTask in mTasks do
  begin
    mCommand := Default(TAtlasCommand);
    mCommand.Id := mTask.Name;
    mCommand.Caption := mTask.Name;
    mCommand.Path := TAtlasTaskTexts.GroupName(mTask.Group);
    mCommand.ShortCut := mTask.KeyText;
    mCommand.Description := TAtlasTaskTexts.Description(mTask, LastText(mKey, mTask.Name));
    mCommands := mCommands + [mCommand];
  end;
  FHost.ShowPalette(mCommands, TAtlasTasksTexts.Text(TAtlasTasksTextId.ChoosePrompt),
    GuardedPick(AliveCheck(FAlive), RunFromMenuOf(Self)));
end;

function TAtlasTaskRunner.RunByName(const AName: string; out AReason: string): Boolean;
begin
  Refresh(False);
  Result := RunInProject(FLoaded.Project, AName, '', AReason, TAtlasTaskTrustKind.Manual);
end;

/// <summary>tasks.saveBeforeRun: geänderte Dateien über ASave speichern.</summary>
procedure SaveBeforeRun(const ASave: TProc);
begin
  if TAtlasSettings.Current.TasksSaveBeforeRun and Assigned(ASave) then
  begin
    ASave();
  end;
end;

/// <summary>Darf ATask nicht starten? Selbst startend (AKind nicht Manual) ohne Zustimmung über ATrust (F-13)
/// oder vom Starter abgelehnt; AReason nennt den Grund.</summary>
function Refused(ATrust: TAtlasTaskTrust; const ALauncher: IAtlasTaskLauncher; const AProject: string;
  const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind; out AReason: string): Boolean;
begin
  AReason := '';
  Result := (AKind <> TAtlasTaskTrustKind.Manual) and not TAtlasTaskTrust.Allows(ATrust, AProject, ATask, AKind);
  if Result then
  begin
    AReason := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustRefused, [ATask.Name]);
  end
  else
  begin
    Result := ALauncher.Refuses(ATask, AReason);
  end;
end;

/// <summary>Die Aufgaben von ATasks mit Zustimmung für den Start vor dem Build (F-13); abgelehnte nennt ASay mit
/// AReport leise in der Meldungsansicht. AAsk: fragen, sonst zählt nur die gemerkte Zustimmung.</summary>
function TrustedBeforeBuild(ATrust: TAtlasTaskTrust; const ASay: TAtlasTaskSay; const AProject: string;
  const ATasks: TAtlasTaskDefinitions; AAsk, AReport: Boolean): TAtlasTaskDefinitions;
var
  mRefused: TArray<string>;
  mName: string;
begin
  Result := TAtlasTaskTrust.Filter(ATrust, AProject, ATasks, AAsk, mRefused);
  if AReport and Assigned(ASay) then
  begin
    for mName in mRefused do
    begin
      ASay(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustRefused, [mName]), False);
    end;
  end;
end;

function TAtlasTaskRunner.RunInProject(const AProject, AName, ATrigger: string; out AReason: string;
  AKind: TAtlasTaskTrustKind): Boolean;
var
  mTasks: TAtlasTaskDefinitions;
  mIssues: TArray<string>;
  mIndex: Integer;
begin
  AReason := '';
  Result := False;
  if not TAtlasSettings.Current.TasksEnabled then
  begin
    AReason := TAtlasTasksTexts.Text(TAtlasTasksTextId.WelcomeQuickReasonOff);
    Exit;
  end;
  if SameText(AProject, FLoaded.Project) then
  begin
    mTasks := Definitions;
  end
  else
  begin
    mTasks := TAtlasTaskProjects.DefinitionsOf(AProject, GroupFileOf(AProject), mIssues);
  end;
  mIndex := TAtlasTasks.IndexOf(mTasks, AName);
  if mIndex < 0 then
  begin
    AReason := TAtlasTasksTexts.Text(TAtlasTasksTextId.None);
    Exit;
  end;
  if Refused(FHost.Trust, FLauncher, AProject, mTasks[mIndex], AKind, AReason) then
  begin
    Exit;
  end;
  if ATrigger <> '' then
  begin
    // Nach dem Speichern (#2299): gerade gespeichert, also nicht noch einmal speichern; Neustart statt Stapeln.
    FFlow.RunTriggered(TargetOf(AProject), mTasks[mIndex], ATrigger);
    Exit(True);
  end;
  SaveBeforeRun(FHost.SaveModified);
  Result := FFlow.Run(TargetOf(AProject), mTasks[mIndex]);
  if not Result then
  begin
    AReason := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.AlreadyRunning, [AName]);
  end;
end;

procedure TAtlasTaskRunner.RunChecks;
var
  mChecks: TAtlasTaskDefinitions;
begin
  if not TAtlasSettings.Current.TasksEnabled then
  begin
    Exit;
  end;
  mChecks := TAtlasTasks.OfGroup(Definitions, TAtlasTaskGroup.Check);
  if Length(mChecks) = 0 then
  begin
    FHost.Say(TAtlasTasksTexts.Text(TAtlasTasksTextId.NoChecks), True);
    Exit;
  end;
  SaveBeforeRun(FHost.SaveModified);
  StartBatch(FLoaded.Project, mChecks, TAtlasTaskPlan.OffModes(Length(mChecks)), False);
end;

procedure TAtlasTaskRunner.RepeatLast;
var
  mReason: string;
begin
  if FFlow.LastName = '' then
  begin
    FHost.Say(TAtlasTasksTexts.Text(TAtlasTasksTextId.NoLast), True);
    Exit;
  end;
  if not RunInProject(FFlow.LastTarget.Project, FFlow.LastName, '', mReason, TAtlasTaskTrustKind.Manual) and
    (mReason <> '') then
  begin
    FHost.Say(mReason, True);
  end;
end;

procedure TAtlasTaskRunner.ToggleOutput;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  mSettings.TasksOnlyFindings := not FOutput.OnlyFindings;
  TAtlasSettings.Update(mSettings);
  FOutput.OnlyFindings := mSettings.TasksOnlyFindings;
  if FOutput.OnlyFindings then
  begin
    FHost.Say(TAtlasTasksTexts.Text(TAtlasTasksTextId.OutputOnlyFindings), False);
  end
  else
  begin
    FHost.Say(TAtlasTasksTexts.Text(TAtlasTasksTextId.OutputAll), False);
  end;
end;

function TAtlasTaskRunner.MenuItems: TArray<TAtlasTaskMenuItem>;
var
  mTasks: TAtlasTaskDefinitions;
  mTask: TAtlasTaskDefinition;
  mItem: TAtlasTaskMenuItem;
  mKey: string;
begin
  Result := nil;
  mTasks := Definitions;
  mKey := TAtlasTaskProjects.KeyOf(FLoaded.Project);
  for mTask in mTasks do
  begin
    // Ohne ShortCut am Eintrag: Die Taste belegt TAtlasIdeKeyBinding (Konfliktmeldung), hier steht sie nur.
    mItem.Name := mTask.Name;
    mItem.Caption := TAtlasTaskPlan.MenuCaption(TAtlasTaskTexts.GroupName(mTask.Group), mTask.Name,
      LastText(mKey, mTask.Name), mTask.KeyText);
    Result := Result + [mItem];
  end;
end;

/// <summary>F-16: Keine modale Frage im Compile-Ereignis. Fehlt die Zustimmung zu Aufgaben vor dem Build noch,
/// bricht der Build ab (Ergebnis: Grund für das Meldungsfenster, sonst ''; ohne ADecide immer ''). Gefragt wird
/// über TAtlasMainThread nach dem Ereignis, und nach jeder Antwort baut ARebuild neu: Abgelehnt ist die Aufgabe,
/// nicht der Build; BeforeCompile lässt sie dann aus, meldet sie und fragt nicht noch einmal. Wie die Rückfrage
/// des Neubau-Dienstes (Atlas.IDE.Build.Rebuild.Contract).</summary>
function DeferTrust(const AHost: TAtlasTaskRunnerHost; const AProject: TAtlasCompileProject;
  const ATasks: TAtlasTaskDefinitions; const ARebuild: TAtlasTasksRebuildFunc; const AAlive: TFunc<Boolean>;
  ADecide: Boolean): string;
var
  mTrust: TAtlasTaskTrust;
  mSay: TAtlasTaskSay;
  mPending: TAtlasTaskDefinitions;
  mNames: TArray<string>;
  mTask: TAtlasTaskDefinition;
begin
  Result := '';
  mTrust := AHost.Trust;
  mSay := AHost.Say;
  // Ohne Neubau nicht zurückstellen: Der Build bliebe abgebrochen, ohne dass Atlas ihn wieder anstößt.
  mPending := nil;
  if ADecide and Assigned(ARebuild) and Assigned(mSay) then
  begin
    mPending := TAtlasTaskTrust.Pending(mTrust, AProject.FileName, ATasks);
  end;
  if mPending = nil then
  begin
    Exit;
  end;
  mNames := nil;
  for mTask in mPending do
  begin
    mNames := mNames + [mTask.Name];
  end;
  Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustPending, [string.Join(', ', mNames)]);
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tasks,
    procedure
    var
      mReason: string;
    begin
      if not AAlive() then
      begin
        Exit;
      end;
      TrustedBeforeBuild(mTrust, mSay, AProject.FileName, mPending, True, False);
      if not AAlive() then
      begin
        Exit;
      end;
      mSay(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustRebuild, [ExtractFileName(AProject.FileName)]), False);
      if not ARebuild(AProject, mReason) then
      begin
        mSay(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateRebuild, [mReason]), True);
      end;
    end);
end;

/// <summary>Bestanden: neu bauen, nicht aus dem laufenden Rückruf heraus.</summary>
procedure QueueRebuild(const AProject: TAtlasCompileProject; const ARebuild: TAtlasTasksRebuildFunc;
  const AAlive: TFunc<Boolean>; const ASay: TAtlasTaskSay);
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tasks,
    procedure
    var
      mReason: string;
    begin
      if not AAlive() then
      begin
        Exit;
      end;
      ASay(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GatePassed,
        [ExtractFileName(AProject.FileName)]), False);
      if not ARebuild(AProject, mReason) then
      begin
        ASay(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateRebuild, [mReason]), True);
      end;
    end);
end;

procedure TAtlasTaskRunner.Noted(const ANote: TAtlasTaskFlowNote);
begin
  case ANote.Kind of
    TAtlasTaskFlowNoteKind.Started:
      UpdateStatus(ANote.Name);
    TAtlasTaskFlowNoteKind.Skipped:
      FHost.Say(ANote.Text, ANote.Loud);
    TAtlasTaskFlowNoteKind.Ended:
      RunEnded(ANote.Id, ANote.Key, ANote.Run);
    TAtlasTaskFlowNoteKind.Blocked:
      FHost.Say(TAtlasTaskTexts.Blocked(ANote.Run), True);
    TAtlasTaskFlowNoteKind.Warned:
      FHost.Say(TAtlasTaskTexts.Header(ANote.Run, 0), False);
    TAtlasTaskFlowNoteKind.Passed:
      if Assigned(FHandlers.OnRebuild) then
      begin
        QueueRebuild(ANote.Compile, FHandlers.OnRebuild, AliveCheck(FAlive), FHost.Say);
      end
      else
      begin
        FHost.Say(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateRebuild,
          [ExtractFileName(ANote.Compile.FileName)]), True);
      end;
  end;
end;

/// <summary>Zeilen der Dateien für die Bereiche der Befunde, je Datei einmal gelesen.</summary>
function CachedReadLine(ACache: TDictionary<string, TArray<string>>; const ARead: TAtlasTaskReadLines):
  TAtlasTaskReadLine;
begin
  Result :=
    function(const AFileName: string; ALine: Integer; out AText: string): Boolean
    var
      mLines: TArray<string>;
      mKey: string;
    begin
      AText := '';
      mKey := AnsiLowerCase(AFileName);
      if not ACache.TryGetValue(mKey, mLines) then
      begin
        if not ARead(AFileName, mLines) then
        begin
          mLines := nil;
        end;
        ACache.Add(mKey, mLines);
      end;
      Result := (ALine >= 0) and (ALine <= High(mLines));
      if Result then
      begin
        AText := mLines[ALine];
      end;
    end;
end;

/// <summary>Befunde des Laufs in AStore (tasks.problemsFromOutput); ARead liest die Zeilen der Dateien.</summary>
procedure ApplyProblems(AStore: TAtlasProblemStore; const ARead: TAtlasTaskReadLines; const ARun: TAtlasTaskRun;
  AHidden: Boolean);
var
  mStore: TAtlasProblemStore;
  mCache: TDictionary<string, TArray<string>>;
begin
  mStore := AStore;
  if mStore = nil then
  begin
    Exit;
  end;
  if not TAtlasSettings.Current.TasksProblemsFromOutput then
  begin
    mStore.ClearTask(ARun.Name);
    Exit;
  end;
  // Abgebrochen: die Befunde des vorigen Laufs bleiben stehen.
  if ARun.Outcome = TAtlasTaskOutcome.Cancelled then
  begin
    Exit;
  end;
  mCache := TDictionary<string, TArray<string>>.Create;
  try
    mStore.SetTaskProblems(ARun.Name, TAtlasTaskReports.Problems(ARun.Name, ARun.Findings,
      CachedReadLine(mCache, ARead)));
    mStore.SetTaskHidden(ARun.Name, AHidden);
  finally
    mCache.Free;
  end;
end;

procedure TAtlasTaskRunner.RunEnded(AId: Integer; const AKey: string; const ARun: TAtlasTaskRun);
begin
  FOutput.Finished(AId, ARun);
  FHistory.Data.Remember(AKey, ARun);
  SaveHistory(FHistory);
  ApplyProblems(FHost.ProblemStore(), FHost.ReadLines, ARun, FHistory.Data.IsHidden(AKey, ARun.Name));
  if TAtlasTaskPlan.IsLoadedProject(AKey, FLoaded.Project, TAtlasTaskProjects.cNoProject) then
  begin
    UpdateStatus(ARun.Name);
  end;
  if Assigned(FHandlers.OnFinished) then
  begin
    FHandlers.OnFinished(TAtlasTaskPlan.ReportedProject(AKey, TAtlasTaskProjects.cNoProject), ARun);
  end;
end;

procedure TAtlasTaskRunner.RunFromMenu(const AName: string);
var
  mReason: string;
begin
  if not RunByName(AName, mReason) and (mReason <> '') then
  begin
    FHost.Say(mReason, True);
  end;
end;

procedure TAtlasTaskRunner.CancelAll;
var
  mCount: Integer;
begin
  mCount := FFlow.CancelAll;
  if mCount = 0 then
  begin
    FHost.Say(TAtlasTasksTexts.Text(TAtlasTasksTextId.NothingRunning), True);
  end
  else
  begin
    FHost.Say(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.CancelledAll, [mCount]), False);
  end;
end;

function TAtlasTaskRunner.BeforeCompile(const AProject: TAtlasCompileProject; ADecide: Boolean;
  out AReason: string; out AStep: TAtlasBuildStep): Boolean;
var
  mGlobal: TAtlasTaskBeforeBuild;
  mTasks: TAtlasTaskDefinitions;
  mIssues: TArray<string>;
  mPlan: TAtlasTaskPreBuildPlan;
  mAction: TAtlasTaskPreBuildAction;
begin
  AReason := '';
  AStep := Default(TAtlasBuildStep);
  Result := False;
  if not TAtlasSettings.Current.TasksEnabled or not TAtlasTaskPreBuild.Applies(AProject) then
  begin
    Exit;
  end;
  TAtlasTasks.TryBeforeBuild(TAtlasSettings.Current.TasksBeforeBuild, mGlobal);
  if SameText(AProject.FileName, FLoaded.Project) then
  begin
    mTasks := TAtlasTasks.BeforeBuild(Definitions, mGlobal);
  end
  else
  begin
    mTasks := TAtlasTasks.BeforeBuild(TAtlasTaskProjects.DefinitionsOf(AProject.FileName,
      GroupFileOf(AProject.FileName), mIssues), mGlobal);
  end;
  // F-13: Nur Aufgaben mit Zustimmung des Benutzers starten vor dem Build; F-16: gefragt wird nach dem Ereignis.
  AReason := DeferTrust(FHost, AProject, mTasks, FHandlers.OnRebuild, AliveCheck(FAlive), ADecide);
  if AReason <> '' then
  begin
    Exit(True);
  end;
  mTasks := TrustedBeforeBuild(FHost.Trust, FHost.Say, AProject.FileName, mTasks, False, ADecide);
  mPlan := TAtlasTaskPlan.PreBuild(mTasks, mGlobal);
  if not ADecide then
  begin
    if mPlan.HasBlock or mPlan.HasWarn then
    begin
      AStep := TAtlasTaskSteps.NotRun;
    end;
    Exit;
  end;
  mAction := FFlow.PreBuild.Decide(AProject, mPlan.HasBlock, mPlan.HasWarn, TThread.GetTickCount64);
  if not TAtlasTaskSteps.Decision(mAction, mPlan.Names, AStep) then
  begin
    AStep := Default(TAtlasBuildStep);
  end;
  case mAction of
    TAtlasTaskPreBuildAction.StartAndCancel:
      AReason := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateRunning, [mPlan.Names]);
    TAtlasTaskPreBuildAction.Busy:
      AReason := TAtlasTasksTexts.Text(TAtlasTasksTextId.GateBusy);
    TAtlasTaskPreBuildAction.None, TAtlasTaskPreBuildAction.StartWarn, TAtlasTaskPreBuildAction.Passed: ;
  end;
  Result := TAtlasTaskPlan.CancelsCompile(mAction);
  if TAtlasTaskPlan.StartsRun(mAction) then
  begin
    SaveBeforeRun(FHost.SaveModified);
    StartBatch(AProject.FileName, mTasks, mPlan.Modes, True);
  end;
end;

procedure TAtlasTaskRunner.ApplySettings;
begin
  FOutput.OnlyFindings := TAtlasSettings.Current.TasksOnlyFindings;
  Refresh(True);
end;

/// <summary>Befunde der Aufgabe AName im Projekt AKey ein- bzw. ausblenden und merken.</summary>
function FindingsToggle(AOwner: TAtlasTaskRunner; const AKey: string): TProc<string>;
begin
  Result :=
    procedure(AName: string)
    var
      mHidden: Boolean;
      mStore: TAtlasProblemStore;
    begin
      mHidden := not AOwner.FHistory.Data.IsHidden(AKey, AName);
      AOwner.FHistory.Data.SetHidden(AKey, AName, mHidden);
      SaveHistory(AOwner.FHistory);
      mStore := AOwner.FHost.ProblemStore();
      if mStore <> nil then
      begin
        mStore.SetTaskHidden(AName, mHidden);
      end;
    end;
end;

procedure TAtlasTaskRunner.ChooseFindings;
var
  mTasks: TAtlasTaskDefinitions;
  mTask: TAtlasTaskDefinition;
  mCommands: TArray<TAtlasCommand>;
  mCommand: TAtlasCommand;
  mKey: string;
begin
  mTasks := Definitions;
  if Length(mTasks) = 0 then
  begin
    FHost.Say(TAtlasTasksTexts.Text(TAtlasTasksTextId.None), True);
    Exit;
  end;
  mKey := TAtlasTaskProjects.KeyOf(FLoaded.Project);
  mCommands := nil;
  for mTask in mTasks do
  begin
    mCommand := Default(TAtlasCommand);
    mCommand.Id := mTask.Name;
    if FHistory.Data.IsHidden(mKey, mTask.Name) then
    begin
      mCommand.Caption := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.FindingsHidden, [mTask.Name]);
    end
    else
    begin
      mCommand.Caption := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.FindingsShown, [mTask.Name]);
    end;
    mCommand.Path := TAtlasTaskTexts.GroupName(mTask.Group);
    mCommands := mCommands + [mCommand];
  end;
  FHost.ShowPalette(mCommands, TAtlasTasksTexts.Text(TAtlasTasksTextId.FindingsPrompt),
    GuardedPick(AliveCheck(FAlive), FindingsToggle(Self, mKey)));
end;

function TAtlasTaskRunner.Busy: Boolean;
begin
  Result := FFlow.Busy;
end;

class function TAtlasTaskRunner.CreateParticipant(const AGet: TFunc<TAtlasTaskRunner>): TAtlasCompileParticipant;
begin
  Result := TParticipant.Create(AGet);
end;

end.
