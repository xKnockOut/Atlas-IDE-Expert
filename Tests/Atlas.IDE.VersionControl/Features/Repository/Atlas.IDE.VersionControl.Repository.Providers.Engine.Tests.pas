/// <summary>Tests des Dienstes der Versionsverwaltung ohne IDE und ohne git: Beginn, Ende, Zeitlimits und Auflösung je
/// Ordner.</summary>
unit Atlas.IDE.VersionControl.Repository.Providers.Engine.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Repository.Contract;

type
  /// <summary>Hält fest, was der Dienst beim Kern anfragt.</summary>
  TVcsBackendProbe = class
  public
    /// <summary>„Ordner Art Zeitlimit“ je Aufruf von Open.</summary>
    Opened: string;
    /// <summary>Zahl der erzeugten Prozessläufer mit und ohne Abbruch.</summary>
    Runners: string;
    /// <summary>Meldung „git bzw. svn fehlt“; nil nach Stop.</summary>
    ToolMissing: TProc<TAtlasVcsKind>;
    /// <summary>Ordner und Befehlszeile der geöffneten Konsolen.</summary>
    Logins: string;
    /// <summary>Läufer aus dem letzten Aufruf von Open, so lange gehalten wie von einer Umsetzung in einem anderen Modul.
    /// </summary>
    Held: IAtlasVcsRunner;
    /// <summary>Lebende Prozessläufer des Moduls.</summary>
    AliveRunners: Integer;
    /// <summary>Gilt die .atlas?</summary>
    TeamWanted: Boolean;
    /// <summary>Zugänge des Kerns, die hierher melden; AFolder enthält settings.json.</summary>
    function Backend(AFolder: string): TAtlasIdeVcsBackend;
  end;

  /// <summary>Eine Instanz hält ihren Zustand selbst; vor Start und nach Stop startet sie nichts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsEngineTests = class
  private
    FFolder: string;
    FProbe: TVcsBackendProbe;
    FEngine: IAtlasVcsEngine;
    /// <summary>Schreibt AText in AFileName im Testordner.</summary>
    procedure Put(const AFileName, AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Vor Start gibt es keine Umsetzung, keinen Läufer und keinen Hintergrundlauf.</summary>
    [Test]
    procedure NothingBeforeStart;
    /// <summary>Der Ordner wird mit Art und Zeitlimit aus settings.json geöffnet, ein eigenes Zeitlimit gilt vor.
    /// </summary>
    [Test]
    procedure OpensWithSettings;
    /// <summary>Die .atlas geht vor vcs.provider, solange die Einstellung TeamFile sie zulässt (Reload).</summary>
    [Test]
    procedure TeamFileFollowsTheSwitch;
    /// <summary>Hauptbranch aus vcs.projects; ohne Projekt leer.</summary>
    [Test]
    procedure MainBranchFromProjects;
    /// <summary>AtLeast nimmt das größere Zeitlimit.</summary>
    [Test]
    procedure AtLeastTakesTheLarger;
    /// <summary>Stop nimmt die Meldung zurück; danach startet nichts mehr, Ordner lassen sich weiter öffnen.</summary>
    [Test]
    procedure StopReleasesTheBackend;
    /// <summary>Stop gibt den Läufer des Moduls frei, auch wenn ein anderes Modul die Umsetzung noch hält: Nach dem
    /// Entladen ergab ihre Freigabe eine Zugriffsverletzung.</summary>
    [Test]
    procedure StopTakesBackTheRunner;
    /// <summary>Freigeben nimmt auch einen Läufer zurück, der erst nach Stop verliehen wurde.</summary>
    [Test]
    procedure FreeingTakesBackALateRunner;
    /// <summary>Nach Stop läuft der Dienst mit Start wieder an.</summary>
    [Test]
    procedure StartsAgainAfterStop;
    /// <summary>Freigeben hält an wie Stop.</summary>
    [Test]
    procedure FreeingStops;
    /// <summary>„Aktuelles Projekt“ ohne Projekt antwortet sofort mit vcs.provider.</summary>
    [Test]
    procedure QueryWithoutProjectAnswersAtOnce;
    /// <summary>Ein Ordner ohne Arbeitskopie antwortet sofort mit „kein Server“; den Zustand behält die Instanz über
    /// Stop hinaus, eine zweite kennt ihn nicht.</summary>
    [Test]
    procedure ServerStateBelongsToTheInstance;
    /// <summary>„Anmelden …“ öffnet die Konsole im Wurzelordner mit dem Remote, aber nur nach Start und wenn eine
    /// Anmeldung nötig ist.</summary>
    [Test]
    procedure LoginOpensTheConsole;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Tests.LifeToken,
  Atlas.Tests.TempFolder,
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Tools,
  Atlas.IDE.VersionControl.Repository.Providers.Engine;

type
  /// <summary>Prozessläufer, der nichts startet.</summary>
  TIdleRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FToken: IInterface;
  public
    /// <summary>AToken lebt so lange wie der Läufer.</summary>
    constructor Create(const AToken: IInterface);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

{ TIdleRunner }

constructor TIdleRunner.Create(const AToken: IInterface);
begin
  inherited Create;
  FToken := AToken;
end;

function TIdleRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Default(TAtlasVcsRunResult);
end;

{ TVcsBackendProbe }

function TVcsBackendProbe.Backend(AFolder: string): TAtlasIdeVcsBackend;
begin
  Result := Default(TAtlasIdeVcsBackend);
  Result.NewRunner :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      if Assigned(ACancelled) then
      begin
        Runners := Runners + 'Abbruch;';
      end
      else
      begin
        Runners := Runners + 'ohne;';
      end;
      Result := TIdleRunner.Create(TLifeToken.New(@AliveRunners));
    end;
  Result.Open :=
    function(const APath: string; AProvider: TAtlasVcsProvider; const ARunner: IAtlasVcsRunner;
      ATimeoutMs: Cardinal): IAtlasVersionControl
    begin
      Opened := Opened + Format('%s %d %d;', [ExtractFileName(APath), Ord(AProvider), ATimeoutMs]);
      Held := ARunner;
      // Leere Umsetzung: keine Arbeitskopie, kein Prozess.
      Result := TAtlasVersionControl.Open(APath, TAtlasVcsProvider.Off, ARunner);
    end;
  Result.SetToolMissing :=
    procedure(AHandler: TProc<TAtlasVcsKind>)
    begin
      ToolMissing := AHandler;
    end;
  Result.TeamFileWanted :=
    function: Boolean
    begin
      Result := TeamWanted;
    end;
  Result.OpenLogin :=
    function(const ACommandLine, APath: string; const AClosed: TProc): Boolean
    begin
      Logins := Logins + APath + '|' + ACommandLine + ';';
      Result := True;
    end;
  Result.SettingsFile :=
    function: string
    begin
      Result := TPath.Combine(AFolder, 'settings.json');
    end;
end;

{ TAtlasVcsEngineTests }

procedure TAtlasVcsEngineTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-vcsengine-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Kasse'));
  FProbe := TVcsBackendProbe.Create;
  FEngine := TAtlasVcsEngine.Create(FProbe.Backend(FFolder));
end;

procedure TAtlasVcsEngineTests.TearDown;
begin
  FEngine := nil;
  FreeAndNil(FProbe);
  TAtlasVcsTools.Configure(TAtlasVcsKind.Git, '');
  TAtlasVcsTools.Configure(TAtlasVcsKind.Svn, '');
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasVcsEngineTests.Put(const AFileName, AText: string);
begin
  TFile.WriteAllText(FFolder + PathDelim + AFileName, AText, TEncoding.UTF8);
end;

procedure TAtlasVcsEngineTests.NothingBeforeStart;
begin
  FProbe.TeamWanted := True;
  FEngine.Reload;
  Assert.IsTrue(FEngine.ForFolder(FFolder, 0) = nil);
  Assert.AreEqual('', FProbe.Opened + FProbe.Runners);
  Assert.IsFalse(FEngine.Run(nil, nil), 'kein Hintergrundlauf');
  Assert.IsFalse(FEngine.CheckTool(TAtlasVcsKind.Git, '', nil));
  Assert.IsFalse(FEngine.CheckServer(FFolder, nil));
end;

procedure TAtlasVcsEngineTests.OpensWithSettings;
begin
  Put('settings.json', '{"vcs": {"provider": "svn", "timeoutSeconds": 42}}');
  FEngine.Start(nil);
  FEngine.ForFolder(TPath.Combine(FFolder, 'Kasse'), 0);
  FEngine.ForFolder(TPath.Combine(FFolder, 'Kasse'), 1000);
  Assert.AreEqual(Format('Kasse %0:d 42000;Kasse %0:d 1000;', [Ord(TAtlasVcsProvider.Svn)]), FProbe.Opened);
  Assert.AreEqual('Abbruch;', FProbe.Runners, 'ein Läufer für alle Aufrufe');
end;

procedure TAtlasVcsEngineTests.TeamFileFollowsTheSwitch;
var
  mFolder: string;
begin
  // TAtlasTeamFile setzt Pfade mit „\“ zusammen: nur unter Windows eine echte Datei.
  if PathDelim <> '\' then
  begin
    Exit;
  end;
  mFolder := TPath.Combine(FFolder, 'Kasse');
  Put('settings.json', '{"vcs": {"provider": "svn", "timeoutSeconds": 1}}');
  Put('Kasse\.atlas', '{"version": 1, "vcs": {"provider": "git"}}');
  FEngine.Start(nil);
  FEngine.ForFolder(mFolder, 0);
  FProbe.TeamWanted := True;
  FEngine.ForFolder(mFolder, 0);
  FEngine.Reload;
  FEngine.ForFolder(mFolder, 0);
  Assert.AreEqual(Format('Kasse %0:d 1000;Kasse %0:d 1000;Kasse %1:d 1000;', [Ord(TAtlasVcsProvider.Svn),
    Ord(TAtlasVcsProvider.Git)]), FProbe.Opened);
end;

procedure TAtlasVcsEngineTests.MainBranchFromProjects;
var
  mProject: string;
begin
  mProject := TPath.Combine(TPath.Combine(FFolder, 'Kasse'), 'Kasse.dproj');
  Put('settings.json', Format('{"vcs": {"projects": [{"match": "%s", "mainBranch": "develop"}]}}',
    [mProject.Replace('\', '\\')]));
  Assert.AreEqual('develop', FEngine.MainBranchOf(mProject, ''));
  Assert.AreEqual('', FEngine.MainBranchOf('', ''));
  Assert.AreEqual(1, Integer(Length(FEngine.Projects)));
end;

procedure TAtlasVcsEngineTests.AtLeastTakesTheLarger;
begin
  Put('settings.json', '{"vcs": {"timeoutSeconds": 42}}');
  Assert.AreEqual(Cardinal(42000), FEngine.AtLeast(1000));
  Assert.AreEqual(Cardinal(90000), FEngine.AtLeast(90000));
end;

procedure TAtlasVcsEngineTests.StopReleasesTheBackend;
begin
  FEngine.Start(nil);
  Assert.IsTrue(Assigned(FProbe.ToolMissing), 'Meldung eingesetzt');
  FEngine.Stop;
  Assert.IsFalse(Assigned(FProbe.ToolMissing), 'Meldung zurückgenommen');
  Assert.IsFalse(FEngine.Run(nil, nil));
  FEngine.ForFolder(FFolder, 1000);
  Assert.AreEqual('Abbruch;ohne;', FProbe.Runners);
end;

procedure TAtlasVcsEngineTests.StopTakesBackTheRunner;
begin
  FEngine.Start(nil);
  FEngine.ForFolder(FFolder, 1000);
  Assert.AreEqual(1, FProbe.AliveRunners, 'verliehen');
  FEngine.Stop;
  Assert.AreEqual(0, FProbe.AliveRunners, 'zurückgenommen');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Cancelled, FProbe.Held.Run('git', nil, FFolder, 1000).Outcome);
end;

procedure TAtlasVcsEngineTests.FreeingTakesBackALateRunner;
begin
  FEngine.Start(nil);
  FEngine.Stop;
  FEngine.ForFolder(FFolder, 1000);
  Assert.AreEqual(1, FProbe.AliveRunners, 'verliehen');
  FEngine := nil;
  Assert.AreEqual(0, FProbe.AliveRunners, 'zurückgenommen');
end;

procedure TAtlasVcsEngineTests.StartsAgainAfterStop;
begin
  FEngine.Start(nil);
  FEngine.Stop;
  FEngine.Start(nil);
  Assert.IsTrue(Assigned(FProbe.ToolMissing));
  Assert.AreEqual('Abbruch;Abbruch;', FProbe.Runners);
end;

procedure TAtlasVcsEngineTests.FreeingStops;
begin
  FEngine.Start(nil);
  FEngine := nil;
  Assert.IsFalse(Assigned(FProbe.ToolMissing));
end;

procedure TAtlasVcsEngineTests.QueryWithoutProjectAnswersAtOnce;
var
  mAnswers: Integer;
  mProvider: TAtlasVcsProvider;
begin
  Put('settings.json', '{"vcs": {"provider": "svn"}}');
  mAnswers := 0;
  mProvider := TAtlasVcsProvider.Auto;
  Assert.IsTrue(FEngine.QueryProject('', '',
    procedure(AState: TAtlasVcsProjectState)
    begin
      Inc(mAnswers);
      mProvider := AState.Provider;
    end));
  Assert.AreEqual(1, mAnswers);
  Assert.IsTrue(mProvider = TAtlasVcsProvider.Svn);
end;

procedure TAtlasVcsEngineTests.ServerStateBelongsToTheInstance;
var
  mOther: IAtlasVcsEngine;
  mAnswered: TAtlasVcsServerState;
begin
  mAnswered := TAtlasVcsServerState.Unknown;
  FEngine.Start(nil);
  Assert.IsTrue(FEngine.ServerState(FFolder).State = TAtlasVcsServerState.Unknown, 'noch nicht geprüft');
  Assert.IsTrue(FEngine.CheckServer(FFolder,
    procedure(ACheck: TAtlasVcsServerCheck)
    begin
      mAnswered := ACheck.State;
    end));
  Assert.IsTrue(mAnswered = TAtlasVcsServerState.NoServer, 'Antwort');
  FEngine.Stop;
  Assert.IsTrue(FEngine.ServerState(FFolder).State = TAtlasVcsServerState.NoServer, 'gemerkt');
  mOther := TAtlasVcsEngine.Create(FProbe.Backend(FFolder));
  Assert.IsTrue(mOther.ServerState(FFolder).State = TAtlasVcsServerState.Unknown);
end;

procedure TAtlasVcsEngineTests.LoginOpensTheConsole;
var
  mCheck: TAtlasVcsServerCheck;
begin
  // Ohne Programm keine Befehlszeile: ein vorhandener Pfad reicht, gestartet wird nichts.
  Put('git.exe', '');
  Put('settings.json', Format('{"vcs": {"git": {"path": "%s"}}}',
    [TPath.Combine(FFolder, 'git.exe').Replace('\', '\\')]));
  mCheck := TAtlasVcsServerCheck.Empty;
  mCheck.Kind := TAtlasVcsKind.Git;
  mCheck.Root := FFolder;
  mCheck.Remote := 'upstream';
  mCheck.Url := 'https://server/kasse.git';
  mCheck.State := TAtlasVcsServerState.LoginNeeded;
  Assert.IsFalse(FEngine.OpenServerLogin(mCheck, nil), 'vor Start');
  FEngine.Start(nil);
  FEngine.Reload;
  Assert.IsTrue(FEngine.OpenServerLogin(mCheck, nil));
  Assert.StartsWith(FFolder + '|', FProbe.Logins);
  Assert.Contains(FProbe.Logins, 'fetch');
  Assert.Contains(FProbe.Logins, 'upstream');
  FProbe.Logins := '';
  mCheck.State := TAtlasVcsServerState.Reachable;
  Assert.IsFalse(FEngine.OpenServerLogin(mCheck, nil), 'keine Anmeldung nötig');
  Assert.AreEqual('', FProbe.Logins);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsEngineTests);

end.
