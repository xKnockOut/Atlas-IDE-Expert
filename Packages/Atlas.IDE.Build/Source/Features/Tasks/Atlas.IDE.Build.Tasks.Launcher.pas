/// <summary>Starter der Projektaufgaben: ein Thread je Lauf, Ausgabe und Fundstellen gesammelt an die Ausgabe, Ende im
/// Hauptthread.</summary>
/// <remarks>
/// IAtlasTaskLauncher (Atlas.IDE.Build.Tasks.Contract): ein Thread je Lauf. Er setzt die Variablen des
/// Projekts ein, liest die Ausgabe Zeile für Zeile, erkennt Fundstellen und
/// gibt beides gesammelt (alle 100 ms) an die Ausgabeansicht (IAtlasTaskOutput); das Ende geht
/// über TAtlasMainThread an den Rückruf. Beim Freigeben werden alle Läufe
/// abgebrochen und ihre Threads abgewartet. Was die IDE über Projekte und die Edition weiß, reicht die Shell im
/// TAtlasTaskLauncherHost; die Aufgaben (Atlas.IDE.Build.Tasks.Runner) bekommen den Starter über
/// TAtlasTaskLauncherFactory.</remarks>
unit Atlas.IDE.Build.Tasks.Launcher;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Definitions,
  Atlas.IDE.Build.Tasks.Internals.Matchers;

type
  /// <summary>Dateien des geladenen Projekts AProject und sein Suchpfad.</summary>
  TAtlasTaskProjectFiles = reference to function(const AProject: string; out ASearchPath: TArray<string>):
    TArray<string>;

  /// <summary>Was der Starter von der IDE braucht; setzt die Shell.</summary>
  TAtlasTaskLauncherHost = record
    /// <summary>Variablen ${…} des Projekts.</summary>
    VariablesOf: TFunc<string, TAtlasTaskVariables>;
    ProjectFilesOf: TAtlasTaskProjectFiles;
    /// <summary>Fehlt dieser Edition der Kommandozeilen-Compiler (#1822)?</summary>
    CommandLineMissing: TFunc<Boolean>;
  end;

  TAtlasTaskThreadLauncher = class(TInterfacedObject, IAtlasTaskLauncher)
  private type
    /// <summary>Abbruch eines Laufs; der Thread fragt Cancelled im Takt.</summary>
    TFlag = class(TInterfacedObject)
    public
      Cancelled: Boolean;
    end;

    /// <summary>Was ein Lauf an die Hauptseite gibt: Ausgabe, Ende, und ob der Empfänger noch lebt.</summary>
    TSink = record
      Output: IAtlasTaskOutput;
      OnEnded: TAtlasTaskRunEnded;
      Alive: TFunc<Boolean>;
    end;

    TWorker = class(TThread)
    private
      FSink: TSink;
      FFlag: TFlag;
      FFlagRef: IInterface;
      FId: Integer;
      FTask: TAtlasTaskDefinition;
      FProcess: IAtlasTaskProcess;
      FProjectFiles: TArray<string>;
      FSearchPath: TArray<string>;
      FPendingLines: TArray<string>;
      FPendingFindings: TAtlasTaskFindings;
      // Stand des Laufs im Thread.
      FRun: TAtlasTaskRun;
      FLineCount: Integer;
      FLastFlush: UInt64;
      FExists: TAtlasTaskFileExists;
      /// <summary>Gibt die gesammelten Zeilen und Fundstellen im Hauptthread an die Ausgabe.</summary>
      procedure Deliver;
      /// <summary>Meldet das Ende ARun im Hauptthread an den Rückruf, solange der Starter lebt.</summary>
      procedure Finish(const ARun: TAtlasTaskRun);
      /// <summary>Zeile der Ausgabe: Fundstelle erkennen, merken und gesammelt weitergeben.</summary>
      procedure TakeLine(AMatcher: TAtlasTaskLineMatcher; const ALine: string);
      /// <summary>Startet den Prozess der Aufgabe und liest seine Zeilen mit Fundstellen; bricht ab, wenn der Lauf
      /// abgebrochen wird oder Atlas endet.</summary>
      function RunProcess: TAtlasTaskProcessResult;
    protected
      procedure Execute; override;
    public
      /// <summary>Legt den Thread für den Lauf AId der Aufgabe ATask angehalten an.</summary>
      constructor Create(const ASink: TSink; const AProcess: IAtlasTaskProcess; AId: Integer;
        const ATask: TAtlasTaskDefinition; const AProjectFiles, ASearchPath: TArray<string>);
      destructor Destroy; override;
      /// <summary>Bricht den Lauf ab.</summary>
      procedure Cancel;
    end;
  private
    FProcess: IAtlasTaskProcess;
    FHost: TAtlasTaskLauncherHost;
    FSink: TSink;
    FWorkers: TObjectDictionary<Integer, TWorker>;
  public
    /// <summary>AProcess startet den Prozess; AOutput zeigt die Ausgabe; AOnEnded bekommt das Ende, solange AAlive
    /// True liefert.</summary>
    constructor Create(const AProcess: IAtlasTaskProcess; const AHost: TAtlasTaskLauncherHost;
      const AOutput: IAtlasTaskOutput; const AOnEnded: TAtlasTaskRunEnded; const AAlive: TFunc<Boolean>);
    /// <summary>Bricht alle Läufe ab und wartet auf ihre Threads.</summary>
    destructor Destroy; override;
    /// <summary>Erzeuger für den Läufer der Projektaufgaben: jeder Starter nutzt AProcess (ohne const, damit ein
    /// direkt übergebenes TAtlasTaskProcess.Create freigegeben wird).</summary>
    class function Factory(AProcess: IAtlasTaskProcess; const AHost: TAtlasTaskLauncherHost):
      TAtlasTaskLauncherFactory; static;
    { IAtlasTaskLauncher }
    /// <summary>Braucht ATask einen Kommandozeilen-Compiler, den diese Edition nicht hat (#1822)? AReason nennt den
    /// Grund. Aufgaben, die dcc über ein Skript starten, erkennt das nicht.</summary>
    function Refuses(const ATask: TAtlasTaskDefinition; out AReason: string): Boolean;
    /// <inheritdoc/>
    procedure Launch(AId: Integer; const AProject: string; const ATask: TAtlasTaskDefinition; AShow: Boolean);
    /// <inheritdoc/>
    procedure Cancel(AId: Integer);
    /// <inheritdoc/>
    procedure Release(AId: Integer);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Edition,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Build.Tasks.Texts;

const
  cFlushMs = 100;

{ TAtlasTaskThreadLauncher.TWorker }

constructor TAtlasTaskThreadLauncher.TWorker.Create(const ASink: TSink; const AProcess: IAtlasTaskProcess;
  AId: Integer; const ATask: TAtlasTaskDefinition; const AProjectFiles, ASearchPath: TArray<string>);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FSink := ASink;
  FFlag := TFlag.Create;
  FFlagRef := FFlag;
  FId := AId;
  FTask := ATask;
  FProcess := AProcess;
  FProjectFiles := AProjectFiles;
  FSearchPath := ASearchPath;
end;

destructor TAtlasTaskThreadLauncher.TWorker.Destroy;
begin
  FFlagRef := nil;
  FSink := Default(TSink);
  FProcess := nil;
  FExists := nil;
  inherited Destroy;
end;

procedure TAtlasTaskThreadLauncher.TWorker.Execute;
var
  mOutcome: TAtlasTaskProcessResult;
  mStarted: UInt64;
begin
  try
    FRun := Default(TAtlasTaskRun);
    FRun.Name := FTask.Name;
    FRun.CommandLine := FTask.CommandLine;
    FRun.Cwd := FTask.Cwd;
    mStarted := TThread.GetTickCount64;
    FLastFlush := mStarted;
    FExists := TAtlasTaskPaths.OnDisk();
    FLineCount := 0;
    try
      mOutcome := RunProcess;
      Deliver;
      FRun.Outcome := mOutcome.Outcome;
      FRun.ExitCode := mOutcome.ExitCode;
      FRun.Error := mOutcome.Error;
    except
      on E: Exception do
      begin
        FRun.Outcome := TAtlasTaskOutcome.StartFailed;
        FRun.ExitCode := -1;
        FRun.Error := E.Message;
      end;
    end;
    FRun.DurationMs := Int64(TThread.GetTickCount64 - mStarted);
    FRun.FinishedAt := Now;
    Finish(FRun);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Tasks, E);
    end;
  end;
end;

procedure TAtlasTaskThreadLauncher.TWorker.Deliver;
var
  mLines: TArray<string>;
  mFindings: TAtlasTaskFindings;
  mSink: TSink;
  mId: Integer;
begin
  if (Length(FPendingLines) = 0) and (Length(FPendingFindings) = 0) then
  begin
    Exit;
  end;
  mLines := FPendingLines;
  mFindings := FPendingFindings;
  FPendingLines := nil;
  FPendingFindings := nil;
  mSink := FSink;
  mId := FId;
  TAtlasMainThread.Queue(TAtlasFeature.Tasks,
    procedure
    begin
      if mSink.Alive() then
      begin
        mSink.Output.Lines(mId, mLines, mFindings);
      end;
    end);
end;

procedure TAtlasTaskThreadLauncher.TWorker.Finish(const ARun: TAtlasTaskRun);
var
  mRun: TAtlasTaskRun;
  mSink: TSink;
  mId: Integer;
begin
  mRun := ARun;
  mSink := FSink;
  mId := FId;
  TAtlasMainThread.Queue(TAtlasFeature.Tasks,
    procedure
    begin
      if mSink.Alive() then
      begin
        mSink.OnEnded(mId, mRun);
      end;
    end);
end;

procedure TAtlasTaskThreadLauncher.TWorker.TakeLine(AMatcher: TAtlasTaskLineMatcher; const ALine: string);
var
  mFinding: TAtlasTaskFinding;
begin
  if AMatcher.Match(ALine, mFinding) then
  begin
    mFinding.OutputLine := FLineCount;
    if mFinding.FileName <> '' then
    begin
      mFinding.FileName := TAtlasTaskPaths.Resolve(mFinding.FileName, FTask.Cwd, FProjectFiles, FSearchPath,
        FExists);
    end;
    FRun.Findings := FRun.Findings + [mFinding];
    FPendingFindings := FPendingFindings + [mFinding];
  end;
  // Die Anzeige kappt selbst; gemerkt werden höchstens so viele Zeilen wie dort.
  if FLineCount < cAtlasTaskMaxLines then
  begin
    FRun.Lines := FRun.Lines + [ALine];
  end;
  Inc(FLineCount);
  FPendingLines := FPendingLines + [ALine];
  if TThread.GetTickCount64 - FLastFlush >= cFlushMs then
  begin
    Deliver;
    FLastFlush := TThread.GetTickCount64;
  end;
end;

function TAtlasTaskThreadLauncher.TWorker.RunProcess: TAtlasTaskProcessResult;
var
  mMatcher: TAtlasTaskLineMatcher;
  mFlag: TFlag;
begin
  mFlag := FFlag;
  mMatcher := TAtlasTaskLineMatcher.Create(FTask.Matcher);
  try
    Result := FProcess.Run(FTask, 0,
      function: Boolean
      begin
        Result := mFlag.Cancelled or TAtlasShutdown.Signalled;
      end,
      procedure(const ALine: string)
      begin
        TakeLine(mMatcher, ALine);
      end);
    // Ungültiges eigenes Muster: Die Ausgabe läuft ohne Befunde, der Grund steht darunter.
    if mMatcher.Error <> '' then
    begin
      FPendingLines := FPendingLines + [mMatcher.Error];
    end;
  finally
    mMatcher.Free;
  end;
end;

procedure TAtlasTaskThreadLauncher.TWorker.Cancel;
begin
  FFlag.Cancelled := True;
  Terminate;
end;

{ TAtlasTaskThreadLauncher }

constructor TAtlasTaskThreadLauncher.Create(const AProcess: IAtlasTaskProcess; const AHost: TAtlasTaskLauncherHost;
  const AOutput: IAtlasTaskOutput; const AOnEnded: TAtlasTaskRunEnded; const AAlive: TFunc<Boolean>);
begin
  inherited Create;
  FProcess := AProcess;
  FHost := AHost;
  FSink.Output := AOutput;
  FSink.OnEnded := AOnEnded;
  FSink.Alive := AAlive;
  FWorkers := TObjectDictionary<Integer, TWorker>.Create([doOwnsValues]);
end;

class function TAtlasTaskThreadLauncher.Factory(AProcess: IAtlasTaskProcess; const AHost: TAtlasTaskLauncherHost):
  TAtlasTaskLauncherFactory;
var
  mHost: TAtlasTaskLauncherHost;
begin
  mHost := AHost;
  Result :=
    function(const AOutput: IAtlasTaskOutput; const AOnEnded: TAtlasTaskRunEnded;
      const AAlive: TFunc<Boolean>): IAtlasTaskLauncher
    begin
      Result := TAtlasTaskThreadLauncher.Create(AProcess, mHost, AOutput, AOnEnded, AAlive);
    end;
end;

destructor TAtlasTaskThreadLauncher.Destroy;
var
  mWorker: TWorker;
begin
  if FWorkers <> nil then
  begin
    for mWorker in FWorkers.Values do
    begin
      mWorker.Cancel;
    end;
    for mWorker in FWorkers.Values do
    begin
      mWorker.WaitFor;
    end;
  end;
  FreeAndNil(FWorkers);
  FSink := Default(TSink);
  FHost := Default(TAtlasTaskLauncherHost);
  FProcess := nil;
  inherited Destroy;
end;

function TAtlasTaskThreadLauncher.Refuses(const ATask: TAtlasTaskDefinition; out AReason: string): Boolean;
begin
  AReason := '';
  Result := TAtlasEdition.NeedsCommandLine(ATask.Command) and Assigned(FHost.CommandLineMissing) and
    FHost.CommandLineMissing();
  if Result then
  begin
    AReason := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.NeedsCommandLine,
      [ATask.Name, ExtractFileName(ATask.Command)]);
  end;
end;

procedure TAtlasTaskThreadLauncher.Launch(AId: Integer; const AProject: string; const ATask: TAtlasTaskDefinition;
  AShow: Boolean);
var
  mTask: TAtlasTaskDefinition;
  mProjectFiles, mSearchPath: TArray<string>;
  mWorker: TWorker;
begin
  mTask := TAtlasTasks.Expand(ATask, FHost.VariablesOf(AProject));
  mProjectFiles := FHost.ProjectFilesOf(AProject, mSearchPath);
  FSink.Output.Started(AId, mTask.Name, mTask.CommandLine, mTask.TimeoutSec, AShow);
  // Wirft Launch, beendet der Ablauf den Lauf als nicht gestartet: Kein angelegter Thread darf dann stehen bleiben.
  // Ein nie gestarteter Thread führt beim Freigeben Execute nicht mehr aus.
  mWorker := TWorker.Create(FSink, FProcess, AId, mTask, mProjectFiles, mSearchPath);
  try
    FWorkers.Add(AId, mWorker);
  except
    mWorker.Free;
    raise;
  end;
  try
    mWorker.Start;
  except
    FWorkers.Remove(AId);
    raise;
  end;
end;

procedure TAtlasTaskThreadLauncher.Cancel(AId: Integer);
var
  mWorker: TWorker;
begin
  if FWorkers.TryGetValue(AId, mWorker) then
  begin
    mWorker.Cancel;
  end;
end;

procedure TAtlasTaskThreadLauncher.Release(AId: Integer);
var
  mWorker: TWorker;
begin
  // Der Thread hat nach seinem Ende-Eintrag nichts mehr zu tun.
  if FWorkers.TryGetValue(AId, mWorker) then
  begin
    mWorker.WaitFor;
    FWorkers.Remove(AId);
  end;
end;

end.
