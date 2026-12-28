/// <summary>Tests von Core.ProjectBuild und Adapters.Mcp.CommandLineBuild: Bau mit dem Kommandozeilen-Compiler (#3932).
/// </summary>
/// <remarks>
/// Eine Attrappe spielt dcc: Ohne Argumente antwortet sie auf den Probelauf, sonst baut sie. Die Installation liegt mit
/// einer leeren dcc32.exe im Temp-Ordner.</remarks>
unit Core.ProjectBuild.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract,
  Core.ProjectBuild,
  Mcp.Contract.TestStates;

type
  /// <summary>Tests der Klasse TProjectBuilds und ihres Adapters.</summary>
  [TestFixture]
  TProjectBuildTests = class
  private
    /// <summary>Ordner des Tests: Installation und Testprojekt.</summary>
    FFolder: string;
    /// <summary>Installierte Delphi-Versionen.</summary>
    FVersions: TArray<string>;
    /// <summary>compiler.backend der Einstellungen.</summary>
    FBackend: string;
    /// <summary>Antwort von dcc ohne Argumente.</summary>
    FProbeAnswer: string;
    /// <summary>Ausgabe eines Baus.</summary>
    FOutput: TArray<string>;
    /// <summary>Exit-Code von dcc.</summary>
    FExitCode: Integer;
    /// <summary>Argumente je Aufruf.</summary>
    FCalls: TArray<string>;
    /// <summary>Sperrdatei; '' = keine.</summary>
    FLockFile: string;
    /// <summary>Bibliothekspfad der Installation; '' = ihre Wurzel.</summary>
    FLibrary: string;
    /// <summary>Wie oft der Bau nach dem Abbruchwunsch fragte.</summary>
    FAsked: Integer;
    /// <summary>Einträge im Protokoll, die die Sperrdatei nennen.</summary>
    FLogged: TArray<string>;
    /// <summary>Nachgestelltes dcc.</summary>
    function Compile(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    /// <summary>Compiler, der Compile aufruft; eigene Routine, sonst hielte sich der Rahmen von Host selbst fest.
    /// </summary>
    function NewCompiler: ICompilerProcess;
    /// <summary>Merkt den Protokolleintrag AText, wenn er die Sperrdatei nennt.</summary>
    procedure TakeLog(const AText: string);
    /// <summary>Zugang zu dcc, Installation und Einstellungen des Tests.</summary>
    function Host: TProjectBuildHost;
    /// <summary>Auftrag für das Testprojekt; ACancelled: Abbruchwunsch.</summary>
    function PlainRequest(const ACancelled: TFunc<Boolean>): TProjectBuildRequest;
    /// <summary>Auftrag für das Testprojekt in der Arbeitskopie „copy“ des Repositorys „repo“, mit den Quelltexten
    /// Src/Lager.pas im Repository und dem Suchpfad ASearchPath.</summary>
    function CopyRequest(const ASearchPath: string): TProjectBuildRequest;
    /// <summary>Baut das Testprojekt über den Adapter für APlatform.</summary>
    function Build(const APlatform: string): TMcpCommandLineBuild;
  public
    /// <summary>Installation mit Testprojekt, dcc baut ohne Meldung.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt den Ordner weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Aufruf mit eigenem Ausgabeordner; Erfolg nach dem Exit-Code.</summary>
    [Test]
    procedure BuildsIntoOutputFolder;
    /// <summary>Meldungen von dcc mit Datei und Zeile; nicht gebaut.</summary>
    [Test]
    procedure CompilerErrorsAreReported;
    /// <summary>Starter Edition: nach dem Probelauf nicht gebaut; ebenso, wenn erst der echte Lauf den Lizenztext
    /// zeigt.</summary>
    [Test]
    procedure StarterEditionIsNotUsable;
    /// <summary>Keine Installation, andere Plattform oder compiler.backend off: nicht nutzbar, kein Prozess, auch kein
    /// Probelauf.</summary>
    [Test]
    procedure WithoutCompilerNothingRuns;
    /// <summary>Läuft schon ein Bau, wartet der nächste und meldet das einmal; danach baut er und gibt die Sperre
    /// wieder frei.</summary>
    [Test]
    procedure WaitsForRunningBuild;
    /// <summary>Lässt sich die Sperrdatei nie öffnen, baut er gleich ohne Sperre und meldet den Grund, statt ohne Ende
    /// zu warten.</summary>
    [Test]
    procedure UnusableLockFileDoesNotBlock;
    /// <summary>Abbruch beim Warten: nicht gebaut.</summary>
    [Test]
    procedure CancelWhileWaiting;
    /// <summary>Suchpfade ins Repository gelten in der Arbeitskopie, auch wenn der Ordner dort fehlt; das Repository
    /// selbst ist die Arbeitskopie selbst.</summary>
    [Test]
    procedure PathsIntoRepositoryMoveToCopy;
    /// <summary>„..\Nachbar“ fehlt neben der Arbeitskopie: gilt neben dem Repository; ebenso ein nicht versionierter
    /// Ordner mit fertigen DCUs.</summary>
    [Test]
    procedure PathsMissingBesideCopyComeFromOrigin;
    /// <summary>Ein Quelltextordner, den es in diesem Stand nicht gibt, kommt nicht aus dem Repository.</summary>
    [Test]
    procedure SourcesNeverComeFromOrigin;
    /// <summary>Der Aufruf von dcc nimmt die umgelenkten Pfade, auch die der Bibliothek.</summary>
    [Test]
    procedure CompilerGetsPathsOfCopy;
    /// <summary>Ordner mit Quelltexten, die in Arbeitskopien immer fehlen (ignoriert, Submodul), gelten beim
    /// Repository, auch wenn der Worktree dafür einen leeren Ordner hat.</summary>
    [Test]
    procedure LackingSourcesComeFromOrigin;
    /// <summary>Full baut alles neu statt nur Geändertes.</summary>
    [Test]
    [TestCase('Geaendertes', 'False,-M,-B')]
    [TestCase('Alles', 'True,-B,-M')]
    procedure FullBuildsEverything(AFull: Boolean; const AWanted, AUnwanted: string);
    /// <summary>Ein Bibliothekspfad mit Quelltexten des Repositorys wird gemeldet, auch ohne nutzbaren Compiler;
    /// nicht, wenn ein Suchpfad dieselbe Stelle der Arbeitskopie nennt.</summary>
    [Test]
    procedure ReportsLibraryPathsIntoRepository;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Projects.Contract,
  Atlas.Tests.FakeTestProject,
  Atlas.Tests.TempFolder,
  Adapters.Mcp.CommandLineBuild,
  Atlas.Common.Compiler.Settings;

const
  /// <summary>Ausgabe der Edition ohne Kommandozeilen-Compiler.</summary>
  cLicense = 'This version of the product does not support command line compiling.';
  /// <summary>Ausgabe eines nutzbaren dcc ohne Argumente.</summary>
  cBanner = 'Embarcadero Delphi for Win32 compiler version 36.0';

type
  /// <summary>Ein Lauf des nachgestellten dcc.</summary>
  TCompileFunc = reference to function(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;

  /// <summary>Prozess, der jeden Lauf an eine Routine gibt.</summary>
  TFakeCompiler = class(TInterfacedObject, ICompilerProcess)
  private
    /// <summary>Beantwortet den Lauf.</summary>
    FOnRun: TCompileFunc;
  public
    /// <summary>Prozess, der AOnRun ruft.</summary>
    constructor Create(const AOnRun: TCompileFunc);
    /// <summary>Gibt den Lauf weiter.</summary>
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    /// <summary>Nichts abzubrechen.</summary>
    procedure Cancel;
  end;

  /// <summary>Protokoll, das jeden Eintrag an eine Routine gibt.</summary>
  TFakeSink = class(TInterfacedObject, ILogSink)
  private
    /// <summary>Bekommt den Text jedes Eintrags.</summary>
    FOnWrite: TCompilerLineEvent;
  public
    /// <summary>Protokoll, das AOnWrite ruft.</summary>
    constructor Create(const AOnWrite: TCompilerLineEvent);
    /// <summary>Gibt den Text weiter.</summary>
    procedure Write(const AEntry: TLogEntry);
  end;

  /// <summary>Installation in einem Ordner mit einem Bibliothekspfad.</summary>
  TFolderInstallation = class(TInterfacedObject, ILibraryPathProvider)
  private
    /// <summary>Wurzel der Installation.</summary>
    FRoot: string;
    /// <summary>Einziger Bibliothekspfad.</summary>
    FLibrary: string;
  public
    /// <summary>Installation mit der Wurzel ARoot und dem Bibliothekspfad ALibrary ('' = ARoot).</summary>
    constructor Create(const ARoot, ALibrary: string);
    /// <inheritdoc/>
    function LibraryPaths(const APlatform: string): TArray<string>;
    /// <inheritdoc/>
    function BrowsingPaths(const APlatform: string): TArray<string>;
    /// <inheritdoc/>
    function Variables: TArray<TPair<string, string>>;
  end;

constructor TFakeCompiler.Create(const AOnRun: TCompileFunc);
begin
  inherited Create;
  FOnRun := AOnRun;
end;

function TFakeCompiler.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
begin
  Result := FOnRun(ARequest, AOnLine);
end;

procedure TFakeCompiler.Cancel;
begin
end;

constructor TFakeSink.Create(const AOnWrite: TCompilerLineEvent);
begin
  inherited Create;
  FOnWrite := AOnWrite;
end;

procedure TFakeSink.Write(const AEntry: TLogEntry);
begin
  FOnWrite(AEntry.Text);
end;

constructor TFolderInstallation.Create(const ARoot, ALibrary: string);
begin
  inherited Create;
  FRoot := ARoot;
  FLibrary := ALibrary;
  if FLibrary = '' then
  begin
    FLibrary := ARoot;
  end;
end;

function TFolderInstallation.LibraryPaths(const APlatform: string): TArray<string>;
begin
  Result := TArray<string>.Create(FLibrary);
end;

function TFolderInstallation.BrowsingPaths(const APlatform: string): TArray<string>;
begin
  Result := nil;
end;

function TFolderInstallation.Variables: TArray<TPair<string, string>>;
begin
  Result := TArray<TPair<string, string>>.Create(TPair<string, string>.Create('BDS', FRoot));
end;

{ TProjectBuildTests }

procedure TProjectBuildTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-build-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TFakeTestProject.Write(FFolder, TFakeTestProject.cExeOutput);
  ForceDirectories(TPath.Combine(FFolder, 'bin'));
  TFile.WriteAllText(TPath.Combine(FFolder, TPath.Combine('bin', 'dcc32.exe')), 'kein Programm');
  FVersions := ['23.0'];
  FBackend := 'auto';
  FProbeAnswer := cBanner;
  FOutput := nil;
  FExitCode := 0;
  FCalls := nil;
  FLockFile := '';
  FLibrary := '';
  FAsked := 0;
  FLogged := nil;
end;

procedure TProjectBuildTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FVersions := nil;
  FBackend := '';
  FProbeAnswer := '';
  FOutput := nil;
  FCalls := nil;
  FLockFile := '';
  FLibrary := '';
  FLogged := nil;
end;

procedure TProjectBuildTests.TakeLog(const AText: string);
begin
  if (FLockFile <> '') and AText.Contains(FLockFile) then
  begin
    FLogged := FLogged + [AText];
  end;
end;

function TProjectBuildTests.Compile(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
var
  mLine: string;
begin
  FCalls := FCalls + [string.Join(' ', ARequest.Arguments)];
  Result := FExitCode;
  if ARequest.Arguments = nil then
  begin
    AOnLine(FProbeAnswer);
    Exit;
  end;
  for mLine in FOutput do
  begin
    AOnLine(mLine);
  end;
end;

function TProjectBuildTests.NewCompiler: ICompilerProcess;
begin
  Result := TFakeCompiler.Create(Compile);
end;

function TProjectBuildTests.Host: TProjectBuildHost;
var
  mTake: TCompilerLineEvent;
  mLogger: TLogger;
  mSink: ILogSink;
begin
  mTake := TakeLog;
  Result := Default(TProjectBuildHost);
  Result.NewProcess :=
    function: ICompilerProcess
    begin
      Result := NewCompiler;
    end;
  Result.Factories.InstalledVersions :=
    function: TArray<string>
    begin
      Result := FVersions;
    end;
  Result.Factories.Installation :=
    function(const AVersion: string): ILibraryPathProvider
    begin
      Result := TFolderInstallation.Create(FFolder, FLibrary);
    end;
  Result.Settings :=
    function: TServerSettings
    var
      mCompiler: TCompilerSettings;
    begin
      Result := TServerSettings.Default;
      if FBackend = 'off' then
      begin
        mCompiler := TCompilerSettings.From(Result);
        mCompiler.Backend := TCompilerBackendSetting.Off;
        mCompiler.StoreIn(Result);
      end;
    end;
  mLogger := TLogger.Create;
  Result.Logger := mLogger;
  mSink := TFakeSink.Create(mTake);
  mLogger.AddSink(mSink, TLogLevel.Info);
  Result.LockFile := FLockFile;
end;

function TProjectBuildTests.PlainRequest(const ACancelled: TFunc<Boolean>): TProjectBuildRequest;
begin
  Result := Default(TProjectBuildRequest);
  Result.Project := TPath.Combine(FFolder, TFakeTestProject.cProject.Replace('/', PathDelim));
  Result.OutputDir := TPath.Combine(FFolder, 'aus');
  Result.Cancelled := ACancelled;
end;

function TProjectBuildTests.Build(const APlatform: string): TMcpCommandLineBuild;
var
  mRequest: TMcpCommandLineBuildRequest;
begin
  mRequest := Default(TMcpCommandLineBuildRequest);
  mRequest.Project := TPath.Combine(FFolder, TFakeTestProject.cProject.Replace('/', PathDelim));
  mRequest.Platform := APlatform;
  mRequest.OutputDir := TPath.Combine(FFolder, 'aus');
  Result := TMcpCommandLineBuildAdapter.New(Host).Build(mRequest);
end;

procedure TProjectBuildTests.BuildsIntoOutputFolder;
var
  mBuild: TMcpCommandLineBuild;
begin
  mBuild := Build('');
  Assert.IsTrue(mBuild.Usable);
  Assert.IsTrue(mBuild.Success);
  Assert.AreEqual(2, Integer(Length(FCalls)), 'Probelauf und Bau');
  Assert.Contains(FCalls[1], '-E' + TPath.Combine(FFolder, 'aus'));
  Assert.Contains(FCalls[1], 'Pruefung.dpr');
  Assert.IsTrue(TDirectory.Exists(TPath.Combine(FFolder, 'aus')));
end;

procedure TProjectBuildTests.CompilerErrorsAreReported;
var
  mBuild: TMcpCommandLineBuild;
begin
  FOutput := ['Lager.pas(12) Error: E2003 Undeclared identifier: ''Menge'' fehlt'];
  FExitCode := 1;
  mBuild := Build('Win32');
  Assert.IsTrue(mBuild.Usable);
  Assert.IsFalse(mBuild.Success);
  Assert.AreEqual(1, Integer(Length(mBuild.Messages)));
  Assert.AreEqual('E2003', mBuild.Messages[0].Code);
  Assert.AreEqual(11, mBuild.Messages[0].Line);
end;

procedure TProjectBuildTests.StarterEditionIsNotUsable;
begin
  FProbeAnswer := cLicense;
  Assert.IsFalse(Build('').Usable);
  Assert.AreEqual(1, Integer(Length(FCalls)), 'nur der Probelauf');
  FProbeAnswer := '';
  FOutput := [cLicense];
  Assert.IsFalse(Build('').Usable);
end;

procedure TProjectBuildTests.WaitsForRunningBuild;
var
  mRequest: TProjectBuildRequest;
  mOther: TStream;
begin
  FLockFile := TPath.Combine(FFolder, 'bau');
  mOther := TIndexCacheDirectory.TryLock(FLockFile);
  Assert.IsNotNull(mOther);
  mRequest := PlainRequest(
    function: Boolean
    begin
      // Der andere Bau endet, während dieser wartet.
      Inc(FAsked);
      if FAsked > 1 then
      begin
        FreeAndNil(mOther);
      end;
      Result := False;
    end);
  Assert.IsTrue(TProjectBuilds.Run(mRequest, Host).Success);
  Assert.IsTrue(FAsked > 1);
  Assert.AreEqual(1, Integer(Length(FLogged)), 'Warten steht einmal im Protokoll');
  Assert.IsFalse(TIndexCacheDirectory.IsLocked(FLockFile), 'Sperre wieder frei');
end;

procedure TProjectBuildTests.UnusableLockFileDoesNotBlock;
var
  mRequest: TProjectBuildRequest;
begin
  FLockFile := TPath.Combine(FFolder, 'bau');
  // Ein Ordner anstelle der Sperrdatei: Öffnen scheitert auf jedem System und bei jedem Versuch.
  ForceDirectories(FLockFile + TIndexCacheDirectory.cLockExtension);
  mRequest := PlainRequest(
    function: Boolean
    begin
      // Sonst wartete ein Rückfall ohne Ende.
      Inc(FAsked);
      Result := FAsked > 3;
    end);
  Assert.IsTrue(TProjectBuilds.Run(mRequest, Host).Success);
  Assert.AreEqual(1, Integer(Length(FLogged)), 'der Grund steht im Protokoll');
end;

procedure TProjectBuildTests.CancelWhileWaiting;
var
  mRequest: TProjectBuildRequest;
  mResult: TProjectBuildResult;
  mOther: TStream;
begin
  FLockFile := TPath.Combine(FFolder, 'bau');
  mOther := TIndexCacheDirectory.TryLock(FLockFile);
  try
    mRequest := Default(TProjectBuildRequest);
    mRequest.Project := TPath.Combine(FFolder, TFakeTestProject.cProject.Replace('/', PathDelim));
    mRequest.OutputDir := TPath.Combine(FFolder, 'aus');
    mRequest.Cancelled :=
      function: Boolean
      begin
        Result := True;
      end;
    mResult := TProjectBuilds.Run(mRequest, Host);
  finally
    mOther.Free;
  end;
  Assert.IsTrue(mResult.Usable);
  Assert.IsFalse(mResult.Success);
  Assert.AreEqual(1, Integer(Length(FCalls)), 'nur der Probelauf');
end;

procedure TProjectBuildTests.WithoutCompilerNothingRuns;
begin
  Assert.IsFalse(Build('Linux64').Usable, 'dcc32/dcc64 bauen nur für Windows');
  FBackend := 'off';
  Assert.IsFalse(Build('').Usable);
  FVersions := nil;
  Assert.IsFalse(Build('').Usable);
  Assert.AreEqual(0, Integer(Length(FCalls)), 'weder Probelauf noch Bau');
end;

/// <summary>Legt AFolder an, bei AFileName <> '' mit dieser (leeren) Datei; Ergebnis AFolder.</summary>
function MakeFolder(const AFolder, AFileName: string): string;
begin
  ForceDirectories(AFolder);
  if AFileName <> '' then
  begin
    TFile.WriteAllText(TPath.Combine(AFolder, AFileName), '');
  end;
  Result := AFolder;
end;

procedure TProjectBuildTests.PathsIntoRepositoryMoveToCopy;
var
  mRepo, mCopy: string;
  mPaths: TArray<string>;
begin
  mRepo := MakeFolder(TPath.Combine(FFolder, 'repo'), '');
  mCopy := MakeFolder(TPath.Combine(FFolder, 'copy'), '');
  MakeFolder(TPath.Combine(mRepo, 'Src'), 'Lager.pas');
  MakeFolder(TPath.Combine(mCopy, 'Src'), 'Lager.pas');
  MakeFolder(TPath.Combine(mRepo, 'Neu'), 'Kasse.pas');
  mPaths := TProjectBuilds.PathsInCopy([TPath.Combine(mRepo, 'Src'), TPath.Combine(mRepo, 'Neu'), mRepo,
    TPath.Combine(FFolder, 'bin')], mCopy, mRepo, nil);
  Assert.AreEqual(TPath.Combine(mCopy, 'Src'), mPaths[0]);
  Assert.AreEqual(TPath.Combine(mCopy, 'Neu'), mPaths[1], 'nie die Units des Benutzers');
  Assert.AreEqual(mCopy, mPaths[2]);
  Assert.AreEqual(TPath.Combine(FFolder, 'bin'), mPaths[3], 'gehört nicht zum Repository');
  Assert.AreEqual(mRepo, TProjectBuilds.PathsInCopy([mRepo], '', '', nil)[0], 'keine Arbeitskopie');
end;

procedure TProjectBuildTests.PathsMissingBesideCopyComeFromOrigin;
var
  mRepo, mCopy, mNeighbour, mReady: string;
  mPaths: TArray<string>;
begin
  mRepo := MakeFolder(TPath.Combine(TPath.Combine(FFolder, 'quellen'), 'repo'), '');
  mCopy := MakeFolder(TPath.Combine(TPath.Combine(FFolder, 'temp'), 'copy'), '');
  mNeighbour := MakeFolder(TPath.Combine(TPath.Combine(FFolder, 'quellen'), 'DUnitX'), 'DUnitX.pas');
  mReady := MakeFolder(TPath.Combine(mRepo, 'lib'), 'Fertig.dcu');
  mPaths := TProjectBuilds.PathsInCopy([TPath.Combine(TPath.Combine(FFolder, 'temp'), 'DUnitX'),
    TPath.Combine(mCopy, 'lib'), mReady], mCopy, mRepo, nil);
  Assert.AreEqual(mNeighbour, mPaths[0]);
  Assert.AreEqual(mReady, mPaths[1], 'relativ angegeben');
  Assert.AreEqual(mReady, mPaths[2], 'absolut angegeben');
end;

procedure TProjectBuildTests.SourcesNeverComeFromOrigin;
var
  mRepo, mCopy, mMissing: string;
begin
  mRepo := MakeFolder(TPath.Combine(FFolder, 'repo'), '');
  mCopy := MakeFolder(TPath.Combine(FFolder, 'copy'), '');
  MakeFolder(TPath.Combine(mRepo, 'Neu'), 'Kasse.pas');
  mMissing := TPath.Combine(mCopy, 'Neu');
  Assert.AreEqual(mMissing, TProjectBuilds.PathsInCopy([mMissing], mCopy, mRepo, nil)[0]);
end;

function TProjectBuildTests.CopyRequest(const ASearchPath: string): TProjectBuildRequest;
begin
  Result := Default(TProjectBuildRequest);
  Result.Folder := TPath.Combine(FFolder, 'copy');
  Result.Origin := TPath.Combine(FFolder, 'repo');
  MakeFolder(TPath.Combine(Result.Origin, 'Src'), 'Lager.pas');
  TFakeTestProject.WriteWith(Result.Folder, TFakeTestProject.cExeOutput,
    '<DCC_UnitSearchPath>' + ASearchPath + '</DCC_UnitSearchPath>');
  Result.Project := TPath.Combine(Result.Folder, TFakeTestProject.cProject.Replace('/', PathDelim));
  Result.OutputDir := TPath.Combine(Result.Folder, 'aus');
end;

procedure TProjectBuildTests.CompilerGetsPathsOfCopy;
var
  mSource: string;
  mRequest: TProjectBuildRequest;
begin
  mSource := TPath.Combine(TPath.Combine(FFolder, 'repo'), 'Src');
  mRequest := CopyRequest(mSource);
  Assert.IsTrue(TProjectBuilds.Run(mRequest, Host).Success);
  Assert.Contains(FCalls[1], TPath.Combine(mRequest.Folder, 'Src'));
  Assert.DoesNotContain(FCalls[1], mSource);
end;

procedure TProjectBuildTests.LackingSourcesComeFromOrigin;
var
  mRepo, mCopy, mVendor, mLibs: string;
  mAsked: string;
  mLacking: TProjectPathLacking;
  mPaths: TArray<string>;
begin
  mRepo := MakeFolder(TPath.Combine(FFolder, 'repo'), '');
  mCopy := MakeFolder(TPath.Combine(FFolder, 'copy'), '');
  mVendor := MakeFolder(TPath.Combine(mRepo, 'vendor'), 'Spring.pas');
  mLibs := MakeFolder(TPath.Combine(mRepo, 'libs'), 'Indy.pas');
  MakeFolder(TPath.Combine(mCopy, 'libs'), '');
  mAsked := '';
  mLacking :=
    function(const ARoot, APath: string): Boolean
    begin
      mAsked := mAsked + ARoot;
      Result := True;
    end;
  mPaths := TProjectBuilds.PathsInCopy([mVendor, TPath.Combine(mCopy, 'vendor'), mLibs, TPath.Combine(mCopy, 'libs')],
    mCopy, mRepo, mLacking);
  Assert.AreEqual(mVendor, mPaths[0], 'absolut angegeben');
  Assert.AreEqual(mVendor, mPaths[1], 'relativ angegeben');
  Assert.AreEqual(mLibs, mPaths[2], 'leerer Ordner eines Submoduls, absolut');
  Assert.AreEqual(mLibs, mPaths[3], 'leerer Ordner eines Submoduls, relativ');
  Assert.Contains(mAsked, mRepo);
end;

procedure TProjectBuildTests.FullBuildsEverything(AFull: Boolean; const AWanted, AUnwanted: string);
var
  mRequest: TProjectBuildRequest;
begin
  mRequest := CopyRequest('');
  mRequest.Full := AFull;
  Assert.IsTrue(TProjectBuilds.Run(mRequest, Host).Success);
  Assert.IsTrue((' ' + FCalls[1] + ' ').Contains(' ' + AWanted + ' '));
  Assert.IsFalse((' ' + FCalls[1] + ' ').Contains(' ' + AUnwanted + ' '));
end;

procedure TProjectBuildTests.ReportsLibraryPathsIntoRepository;
var
  mRequest: TProjectBuildRequest;
  mResult: TProjectBuildResult;
begin
  FBackend := 'off';
  FLibrary := TPath.Combine(TPath.Combine(FFolder, 'repo'), 'Src');
  mRequest := CopyRequest('');
  mResult := TProjectBuilds.Run(mRequest, Host);
  Assert.IsFalse(mResult.Usable);
  Assert.AreEqual(FLibrary, string.Join(';', mResult.RepositorySources));
  MakeFolder(TPath.Combine(mRequest.Folder, 'Src'), 'Lager.pas');
  mRequest := CopyRequest(TPath.Combine(mRequest.Folder, 'Src'));
  Assert.AreEqual('', string.Join(';', TProjectBuilds.Run(mRequest, Host).RepositorySources), 'überdeckt');
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectBuildTests);

end.
