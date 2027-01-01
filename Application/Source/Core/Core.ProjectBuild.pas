/// <summary>Baut ein Projekt mit dem Kommandozeilen-Compiler in einen eigenen Ausgabeordner.</summary>
/// <remarks>
/// Host-Rolle Core: Bau eines Projekts außerhalb des geladenen Arbeitsbereichs mit dcc32/dcc64 (#3932), etwa das
/// Testprojekt in der Arbeitskopie von find_breaking_commit: Installation zum Projekt (Core.ProjectInstallation),
/// Prüfung, ob der Kommandozeilen-Compiler nutzbar ist (compiler.backend, Starter Edition), und der Lauf (nur
/// Geändertes oder alles) mit Abbruch. Ohne nutzbaren Compiler (Usable False) baut der Aufrufer auf einem anderen Weg.</remarks>
unit Core.ProjectBuild;

interface

uses
  System.SysUtils,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Process.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Contract,
  Core.Workspace.Setup;

type
  /// <summary>Was gebaut wird.</summary>
  TProjectBuildRequest = record
    /// <summary>Projektdatei (.dproj, voller Pfad).</summary>
    Project: string;
    /// <summary>Konfiguration; '' = Vorgabe der Projektdatei.</summary>
    Configuration: string;
    /// <summary>Plattform; '' = Vorgabe der Projektdatei.</summary>
    Platform: string;
    /// <summary>Ordner für EXE und DCUs; entsteht bei Bedarf.</summary>
    OutputDir: string;
    /// <summary>Wurzel der Arbeitskopie, in der Project liegt; '' = Project liegt im Repository selbst. Siehe
    /// TProjectBuilds.PathsInCopy.</summary>
    Folder: string;
    /// <summary>Wurzel des Repositorys, zu dem Folder gehört.</summary>
    Origin: string;
    /// <summary>Alles neu bauen statt nur Geändertes, etwa nach anderen Projektoptionen: dcc vergleicht nur die
    /// Zeitstempel der Quelltexte.</summary>
    Full: Boolean;
    /// <summary>Abbruchwunsch; nil = kein Abbruch.</summary>
    Cancelled: TFunc<Boolean>;
  end;

  /// <summary>Was aus dem Bau wurde.</summary>
  TProjectBuildResult = record
    /// <summary>False: kein nutzbarer Kommandozeilen-Compiler, es wurde nicht gebaut.</summary>
    Usable: Boolean;
    /// <summary>Ohne Fehler gebaut.</summary>
    Success: Boolean;
    /// <summary>Meldungen des Compilers.</summary>
    Messages: TArray<TCompilerMessage>;
    /// <summary>Bibliothekspfade der Installation mit Quelltexten des Repositorys Origin, die kein Suchpfad des
    /// Projekts überdeckt: Wer die Bibliothekspfade nicht umlenken kann (die IDE), baute damit die Units des
    /// Benutzers. Auch ohne nutzbaren Compiler gefüllt.</summary>
    RepositorySources: TArray<string>;
  end;

  /// <summary>Fehlt APath aus dem Repository ARoot in jeder Arbeitskopie, weil die Versionsverwaltung ihn nicht
  /// führt (geholte Abhängigkeiten, Submodul)?</summary>
  TProjectPathLacking = reference to function(const ARoot, APath: string): Boolean;

  /// <summary>Was der Bau vom Host braucht.</summary>
  TProjectBuildHost = record
    /// <summary>Neuer Prozess je Lauf.</summary>
    NewProcess: TFunc<IProcessRunner>;
    /// <summary>Installierte Delphi-Versionen und ihre Pfade.</summary>
    Factories: TCoreWorkspaceFactories;
    /// <summary>Einstellungen für delphiVersion und compiler.backend, beim Bau gelesen.</summary>
    Settings: TFunc<TServerSettings>;
    /// <summary>Ordner, die in Arbeitskopien immer fehlen; nil = keine.</summary>
    Lacking: TProjectPathLacking;
    /// <summary>Protokoll der Suche nach der Installation und des Wartens auf einen anderen Bau.</summary>
    Logger: ILogger;
    /// <summary>Ablage der erkannten Ausgaben (TCoreCompilerEditions.DefaultFile); '' = nicht merken.</summary>
    EditionsFile: string;
    /// <summary>Datei, deren Sperre (Endung .lock) Bauten aller Atlas-Prozesse aufeinander warten lässt
    /// (TProjectBuilds.DefaultLockFile); '' = nicht warten.</summary>
    LockFile: string;
  end;

  /// <summary>Baut Projekte mit dcc32/dcc64.</summary>
  TProjectBuilds = class
  public
    /// <summary>Gemeinsame Sperrdatei aller Atlas-Prozesse des Benutzers.</summary>
    class function DefaultLockFile: string; static;
    /// <summary>Suchpfade APaths für den Bau in der Arbeitskopie AFolder des Repositorys AOrigin. Zeigt ein Pfad ins
    /// Repository, gilt dieselbe Stelle der Arbeitskopie, sonst fände der Compiler die Units des Benutzers statt der
    /// des gebauten Stands. Fehlt ein Pfad in oder neben der Arbeitskopie (Nachbar-Repository, Ordner mit fertigen
    /// DCUs, die nicht versioniert sind, Ordner nach ALacking), gilt die Stelle beim Repository. AOrigin '' =
    /// unverändert.</summary>
    class function PathsInCopy(const APaths: TArray<string>; const AFolder, AOrigin: string;
      const ALacking: TProjectPathLacking): TArray<string>; static;
    /// <summary>Baut ARequest und wartet auf das Ende; läuft schon ein Bau mit derselben Sperrdatei, erst danach.
    /// </summary>
    class function Run(const ARequest: TProjectBuildRequest; const AHost: TProjectBuildHost): TProjectBuildResult;
      static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Compiler.CommandLine,
  Atlas.Common.Compiler.Edition,
  Atlas.Common.Process.LimitedRun,
  Atlas.Common.Compiler.OutputParser,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Text.Files,
  Atlas.Text.LogMarks,
  Core.Compiler,
  Core.ProjectInstallation,
  Atlas.Common.Compiler.Settings;

/// <summary>Liegt APath in AFolder oder ist es AFolder? ARelative dann relativ dazu ('' = AFolder selbst).</summary>
function RelativeIn(const AFolder, APath: string; out ARelative: string): Boolean;
begin
  ARelative := '';
  if TProjectPaths.Same(AFolder, APath) then
  begin
    Exit(True);
  end;
  ARelative := TProjectPaths.RelativeTo(AFolder, APath);
  Result := not TProjectPaths.IsAbsolute(ARelative);
end;

/// <summary>Die Stelle beim Repository AOrigin, die APath in oder neben der Arbeitskopie AFolder entspricht
/// („..\Nachbar“ des einen ist „..\Nachbar“ des anderen); '' ohne gemeinsamen Ordner.</summary>
function BesideOrigin(const APath, AFolder, AOrigin: string): string;
var
  mFolder, mOrigin, mRelative, mParent: string;
begin
  mFolder := TProjectPaths.Normalize(AFolder);
  mOrigin := TProjectPaths.Normalize(AOrigin);
  while (mFolder <> '') and (mOrigin <> '') do
  begin
    if RelativeIn(mFolder, APath, mRelative) then
    begin
      Exit(TProjectPaths.Combine(mOrigin, mRelative));
    end;
    mParent := TProjectPaths.DirectoryOf(mFolder);
    if mParent = mFolder then
    begin
      Break;
    end;
    mFolder := mParent;
    mOrigin := TProjectPaths.DirectoryOf(mOrigin);
  end;
  Result := '';
end;

/// <summary>Liegen Quelltexte direkt in AFolder?</summary>
function HasSources(const AFolder: string): Boolean;
begin
  Result := TDirectory.Exists(AFolder) and (Length(TDirectory.GetFiles(AFolder, '*.pas')) > 0);
end;

/// <summary>Steht etwas in AFolder? Ein Worktree legt für ein Submodul einen leeren Ordner an.</summary>
function HasContent(const AFolder: string): Boolean;
begin
  Result := TDirectory.Exists(AFolder) and not TDirectory.IsEmpty(AFolder);
end;

/// <summary>Gehören die Quelltexte in APath zum Stand des Repositorys ARoot? Dann gilt nur die Fassung der
/// Arbeitskopie, auch wenn der Ordner dort fehlt.</summary>
function BelongsToState(const ARoot, APath: string; const ALacking: TProjectPathLacking): Boolean;
begin
  Result := HasSources(APath) and not (Assigned(ALacking) and ALacking(ARoot, APath));
end;

/// <summary>Ein Pfad aus PathsInCopy.</summary>
function PathInCopy(const APath, AFolder, AOrigin: string; const ALacking: TProjectPathLacking): string;
var
  mRelative, mOther: string;
begin
  Result := APath;
  if RelativeIn(AOrigin, APath, mRelative) then
  begin
    mOther := TProjectPaths.Combine(AFolder, mRelative);
    // Nur fertige DCUs: nicht versioniert, in der Arbeitskopie also nie da.
    if HasContent(mOther) or BelongsToState(AOrigin, APath, ALacking) then
    begin
      Result := mOther;
    end;
  end
  else if not HasContent(APath) then
  begin
    mOther := BesideOrigin(APath, AFolder, AOrigin);
    // Quelltexte des Repositorys gehören zu seinem Stand, nicht zu dem der Arbeitskopie.
    if (mOther <> '') and HasContent(mOther) and
      not (RelativeIn(AOrigin, mOther, mRelative) and BelongsToState(AOrigin, mOther, ALacking)) then
    begin
      Result := mOther;
    end;
  end;
end;

/// <summary>Enthält APaths den Ordner APath?</summary>
function HasPath(const APaths: TArray<string>; const APath: string): Boolean;
var
  mPath: string;
begin
  for mPath in APaths do
  begin
    if TProjectPaths.Same(mPath, APath) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Siehe TProjectBuildResult.RepositorySources: aus den Bibliothekspfaden ALibrary, ohne die, deren Stelle in
/// der Arbeitskopie unter ASearchPaths steht.</summary>
function RepositorySourcesOf(const ARequest: TProjectBuildRequest; const ALibrary, ASearchPaths: TArray<string>):
  TArray<string>;
var
  mPath, mRelative: string;
begin
  Result := nil;
  if ARequest.Origin = '' then
  begin
    Exit;
  end;
  for mPath in ALibrary do
  begin
    if RelativeIn(ARequest.Origin, mPath, mRelative) and HasSources(mPath) and
      not HasPath(ASearchPaths, TProjectPaths.Combine(ARequest.Folder, mRelative)) then
    begin
      Result := Result + [mPath];
    end;
  end;
end;

/// <summary>ACommand baut alles neu statt nur Geändertes.</summary>
procedure BuildAll(var ACommand: TProcessRequest);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ACommand.Arguments) do
  begin
    if ACommand.Arguments[mIndex] = '-M' then
    begin
      ACommand.Arguments[mIndex] := '-B';
    end;
  end;
end;

/// <summary>Aufruf von dcc für ARequest mit der Installation AInstallation; False ohne Installation oder wenn sie die
/// Plattform nicht kennt. ASources: siehe TProjectBuildResult.RepositorySources.</summary>
function CommandOf(const ARequest: TProjectBuildRequest; const AInstallation: TProjectInstallation;
  const ALacking: TProjectPathLacking; out ACommand: TProcessRequest; out ASources: TArray<string>): Boolean;
var
  mProject: TProjectInfo;
  mLibrary: TArray<string>;
begin
  ASources := nil;
  ACommand := Default(TProcessRequest);
  Result := AInstallation.BdsRoot <> '';
  if not Result then
  begin
    Exit;
  end;
  try
    mProject := AInstallation.ReadProject(ARequest.Project, ARequest.Configuration, ARequest.Platform);
    mProject.SearchPaths := TProjectBuilds.PathsInCopy(mProject.SearchPaths, ARequest.Folder, ARequest.Origin,
      ALacking);
    mLibrary := AInstallation.Paths.LibraryPaths(mProject.Platform);
    ASources := RepositorySourcesOf(ARequest, mLibrary, mProject.SearchPaths);
    ACommand := TCompilerCommandLine.Build(mProject,
      TProjectBuilds.PathsInCopy(mLibrary, ARequest.Folder, ARequest.Origin, ALacking), AInstallation.BdsRoot,
      ARequest.OutputDir);
    if ARequest.Full then
    begin
      BuildAll(ACommand);
    end;
  except
    on EProjectError do
    begin
      Result := False;
    end;
    on EProcessError do
    begin
      Result := False;
    end;
  end;
end;

/// <summary>Versucht, AFileName zu öffnen, bis kein anderer sie mehr sperrt oder ACancelled True liefert (Ergebnis dann
/// Locked). ALock nur bei Opened; AError: Grund bei Failed.</summary>
function PollLock(const AFileName: string; const ACancelled: TFunc<Boolean>; out ALock: TStream; out AError: string):
  TTextExclusiveOpen;
const
  /// <summary>Pause zwischen zwei Versuchen.</summary>
  cPollMs = 250;
begin
  Result := TTextFiles.OpenExclusive(AFileName, True, ALock, AError);
  while (Result = TTextExclusiveOpen.Locked) and not (Assigned(ACancelled) and ACancelled()) do
  begin
    TThread.Sleep(cPollMs);
    Result := TTextFiles.OpenExclusive(AFileName, True, ALock, AError);
  end;
end;

/// <summary>Wartet, bis kein anderer Bau die Sperrdatei von AHost hält, und sperrt sie dann (ALock); ohne Sperrdatei
/// gleich. Lässt sie sich nie öffnen (Rechte, Ordner), baut er ohne Sperre: Zwei Bauten zugleich sind langsam, Warten
/// endete nie. Beides steht im Protokoll. False nach einem Abbruch.</summary>
function WaitForTurn(const AHost: TProjectBuildHost; const ACancelled: TFunc<Boolean>; out ALock: TStream): Boolean;
var
  mFile, mError: string;
  mOpened: TTextExclusiveOpen;
begin
  ALock := nil;
  Result := True;
  if AHost.LockFile = '' then
  begin
    Exit;
  end;
  mFile := AHost.LockFile + TIndexCacheDirectory.cLockExtension;
  ForceDirectories(ExtractFileDir(mFile));
  mOpened := TTextFiles.OpenExclusive(mFile, True, ALock, mError);
  if mOpened = TTextExclusiveOpen.Locked then
  begin
    AHost.Logger.Info(Format(
      'Wartet auf einen anderen Bau mit dem Kommandozeilen-Compiler (%s ist gesperrt)', // german-ok: Diagnoseprotokoll
      [TLogMarks.Path(mFile)]));
    mOpened := PollLock(mFile, ACancelled, ALock, mError);
    Result := mOpened <> TTextExclusiveOpen.Locked;
  end;
  if mOpened = TTextExclusiveOpen.Failed then
  begin
    AHost.Logger.Warning(Format('Baut ohne Sperre, %s lässt sich nicht öffnen: %s', // german-ok: Diagnoseprotokoll
      [TLogMarks.Path(mFile), TLogMarks.Text(mError)]));
  end;
end;

/// <summary>Führt ACommand aus, sobald kein anderer Bau läuft; EndKind Cancelled nach einem Abbruch, auch beim Warten.
/// </summary>
function RunInTurn(const ACommand: TProcessRequest; const ACancelled: TFunc<Boolean>;
  const AHost: TProjectBuildHost): TLimitedRun;
var
  mLimits: TRunLimits;
  mLock: TStream;
begin
  Result := Default(TLimitedRun);
  Result.EndKind := TLimitedRunEnd.Cancelled;
  if not WaitForTurn(AHost, ACancelled, mLock) then
  begin
    Exit;
  end;
  try
    mLimits := TRunLimits.Make(0, ACancelled);
    mLimits.KeepLines := 0;
    Result := TLimitedRuns.Run(AHost.NewProcess(), ACommand, mLimits);
  finally
    mLock.Free;
  end;
end;

class function TProjectBuilds.DefaultLockFile: string;
begin
  Result := TPath.Combine(TIndexCacheDirectory.DefaultRoot, 'command-line-build');
end;

class function TProjectBuilds.PathsInCopy(const APaths: TArray<string>; const AFolder, AOrigin: string;
  const ALacking: TProjectPathLacking): TArray<string>;
var
  mIndex: Integer;
begin
  Result := Copy(APaths);
  if (AFolder = '') or (AOrigin = '') then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := PathInCopy(Result[mIndex], AFolder, AOrigin, ALacking);
  end;
end;

class function TProjectBuilds.Run(const ARequest: TProjectBuildRequest; const AHost: TProjectBuildHost):
  TProjectBuildResult;
var
  mSettings: TServerSettings;
  mInstallation: TProjectInstallation;
  mEditions: TCoreCompilerEditions;
  mCommand: TProcessRequest;
  mRun: TLimitedRun;
begin
  Result := Default(TProjectBuildResult);
  mSettings := AHost.Settings();
  mInstallation := TProjectInstallation.Choose(ARequest.Project, mSettings.DelphiVersion, AHost.Factories);
  // compiler.backend "off": auch kein Probelauf des Compilers.
  if not CommandOf(ARequest, mInstallation, AHost.Lacking, mCommand, Result.RepositorySources) or
    (TCompilerSettings.From(mSettings).Backend = TCompilerBackendSetting.Off) then
  begin
    Exit;
  end;
  mEditions := TCoreCompilerEditions.Create(AHost.NewProcess(), AHost.Logger, AHost.EditionsFile);
  try
    if not TCompilerBackends.Choose(TCompilerSettings.From(mSettings).Backend,
      mEditions.Resolve(mInstallation.BdsRoot, mInstallation.Version, mCommand.Executable)).Usable then
    begin
      Exit;
    end;
    ForceDirectories(ARequest.OutputDir);
    mRun := RunInTurn(mCommand, ARequest.Cancelled, AHost);
    // Der Probelauf sagte nichts (unklar), der echte Lauf nennt die Ausgabe ohne Kommandozeilen-Compiler.
    if TCompilerEditions.HasLicenseText(mRun.Output) then
    begin
      mEditions.Remember(mInstallation.BdsRoot, mInstallation.Version, mCommand.Executable,
        TCompilerEdition.NoCommandLine);
      Exit;
    end;
  finally
    mEditions.Free;
  end;
  Result.Usable := True;
  Result.Success := (mRun.EndKind = TLimitedRunEnd.Finished) and (mRun.ExitCode = 0);
  Result.Messages := TCompilerOutputParser.Parse(mRun.Output, mCommand.WorkingDir);
end;

end.
