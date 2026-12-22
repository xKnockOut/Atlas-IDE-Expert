unit Core.BackgroundBuild.Tests;

// Tests des Baus im Hintergrund (#2303): Wahl des Wegs, MSBuild je Projekt in Baureihenfolge, Tools/Build-Ide.ps1 als
// zweiter Weg, Gründe bei jedem Fehlschlag. Compiler, MSBuild und PowerShell sind nachgestellt.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Compiler.TwinReport,
  Core.BackgroundBuild;

type
  [TestFixture]
  TCoreBackgroundBuildTests = class
  private
    FFolder: string;
    FHost: TCoreBuildHost;
    FRequest: TCoreBuildRequest;
    FSettings: TServerSettings;
    FReport: TTwinReport;
    FEmitted: string;
    procedure AddProject(const AName, AExtra: string);
    procedure AddGroup(const AItems: string);
    procedure AddCompiler;
    function PathOf(const AName: string): string;
    procedure Run;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildsGroupInDependencyOrder;
    [Test]
    procedure PassesConfigPlatformAndTarget;
    [Test]
    procedure FailedProjectSkipsOnlyItsUsers;
    [Test]
    procedure ReportsWarningsAsBuilt;
    [Test]
    procedure MissingPlatformIsAReason;
    [Test]
    procedure MissingProjectFileIsAReason;
    [Test]
    procedure SilentFailureNamesConsole;
    [Test]
    procedure FailureBesideWarningsIsAnError;
    [Test]
    procedure OldLogIsNotReadAgain;
    [Test]
    procedure NamesTheBuiltProgram;
    [Test]
    procedure LicenseTextIsRemembered;
    [Test]
    procedure WithoutCompilerTheScriptBuilds;
    [Test]
    procedure WishForIdeAsksNoCompiler;
    [Test]
    procedure ScriptGetsProjectAndTarget;
    [Test]
    procedure ScriptErrorIsTheReason;
    [Test]
    procedure ScriptDyingHalfwayIsNoSuccess;
    [Test]
    procedure SilentScriptNamesItsLastWords;
    [Test]
    procedure WithoutPowerShellNamesIt;
    [Test]
    procedure WithoutAnyWayNamesTheReason;
    [Test]
    procedure OtherFilesAreRefused;
    [Test]
    procedure EmptyGroupIsRefused;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Compiler.MsBuild,
  Atlas.Common.Compiler.TwinPlan,
  Core.Workspace.Setup,
  Atlas.Tests.TempFolder;

const
  cVersion = '37.0';
  cLicense = 'This version of the product does not support command line compiling.';

type
  /// <summary>Installation mit der Wurzel ARoot.</summary>
  TFixedInstallation = class(TInterfacedObject, ILibraryPathProvider)
  private
    FRoot: string;
  public
    constructor Create(const ARoot: string);
    function LibraryPaths(const APlatform: string): TArray<string>;
    function BrowsingPaths(const APlatform: string): TArray<string>;
    function Variables: TArray<TPair<string, string>>;
  end;

  /// <summary>Was die nachgestellten Programme tun und was sie bekamen.</summary>
  TScene = record
    /// <summary>Aufrufe: Programmname, bei MSBuild gefolgt von der Antwortdatei.</summary>
    Calls: TArray<string>;
    /// <summary>Protokoll je Projektname; ohne Eintrag baut es ohne Meldung.</summary>
    Logs: TDictionary<string, string>;
    /// <summary>Ausgabe des Compilers ohne Argumente.</summary>
    Probe: string;
    /// <summary>Zeilen von MSBuild auf der Konsole, wenn das Projekt scheitert.</summary>
    Console: TArray<string>;
    /// <summary>MSBuild schreibt kein Protokoll.</summary>
    NoLog: Boolean;
    /// <summary>Zeilen des Skripts.</summary>
    Script: TArray<string>;
    /// <summary>Exit-Code des Skripts.</summary>
    ScriptExit: Integer;
    /// <summary>Letzter Aufruf.</summary>
    Last: TCompilerRequest;
  end;

  /// <summary>Stellt Compiler, MSBuild und PowerShell nach GScene nach.</summary>
  TSceneProcess = class(TInterfacedObject, ICompilerProcess)
  private
    function Build(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
  public
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    procedure Cancel;
  end;

var
  GScene: TScene;

{ TFixedInstallation }

constructor TFixedInstallation.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
end;

function TFixedInstallation.LibraryPaths(const APlatform: string): TArray<string>;
begin
  Result := nil;
end;

function TFixedInstallation.BrowsingPaths(const APlatform: string): TArray<string>;
begin
  Result := nil;
end;

function TFixedInstallation.Variables: TArray<TPair<string, string>>;
begin
  Result := [TPair<string, string>.Create('BDS', FRoot)];
end;

{ TSceneProcess }

function TSceneProcess.Build(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
var
  mResponse, mProject, mLog, mLine: string;
begin
  mResponse := TFile.ReadAllText(TPath.Combine(ARequest.WorkingDir, TMsBuild.cResponseName), TEncoding.UTF8);
  mProject := mResponse.Split([#13#10])[0].Trim(['"']);
  mProject := ChangeFileExt(ExtractFileName(mProject), '');
  GScene.Calls := GScene.Calls + [mProject];
  Result := 0;
  if not GScene.Logs.TryGetValue(mProject, mLog) then
  begin
    mLog := '';
  end;
  if mLog.StartsWith('!') then
  begin
    Result := 1;
    Delete(mLog, 1, 1);
    for mLine in GScene.Console do
    begin
      AOnLine(mLine);
    end;
  end;
  if not GScene.NoLog then
  begin
    TFile.WriteAllText(TPath.Combine(ARequest.WorkingDir, TMsBuild.cLogName), mLog, TEncoding.UTF8);
  end;
end;

function TSceneProcess.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
var
  mLine: string;
begin
  GScene.Last := ARequest;
  Result := 0;
  if ARequest.Executable = 'cmd.exe' then
  begin
    Result := Build(ARequest, AOnLine);
  end
  else if ARequest.Executable = 'pwsh' then
  begin
    GScene.Calls := GScene.Calls + ['pwsh'];
    for mLine in GScene.Script do
    begin
      AOnLine(mLine);
    end;
    Result := GScene.ScriptExit;
  end
  else
  begin
    GScene.Calls := GScene.Calls + ['probe'];
    AOnLine(GScene.Probe);
  end;
end;

procedure TSceneProcess.Cancel;
begin
end;

function NewProcess: ICompilerProcess;
begin
  Result := TSceneProcess.Create;
end;

function OneVersion: TArray<string>;
begin
  Result := [cVersion];
end;

/// <summary>Erzeuger der Installation unter ARoot.</summary>
function InstallationAt(const ARoot: string): TCoreInstallationFactory;
begin
  Result :=
    function(const AVersion: string): ILibraryPathProvider
    begin
      Result := TFixedInstallation.Create(ARoot);
    end;
end;

{ TCoreBackgroundBuildTests }

procedure TCoreBackgroundBuildTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBackgroundBuild' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  GScene := Default(TScene);
  GScene.Logs := TDictionary<string, string>.Create;
  GScene.Probe := 'Embarcadero Delphi for Win32 compiler version 37.0';
  FHost := Default(TCoreBuildHost);
  FHost.Factories.InstalledVersions := OneVersion;
  FHost.Factories.Installation := InstallationAt(TPath.Combine(FFolder, 'Studio'));
  FHost.NewProcess := NewProcess;
  FHost.Logger := TLogger.Create;
  FHost.CommandShell := 'cmd.exe';
  FHost.PowerShell := 'pwsh';
  FHost.TempFolder := FFolder;
  FRequest := Default(TCoreBuildRequest);
  FSettings := TServerSettings.Default;
  FReport := TTwinReport.Create(TTwinReportFormat.Json,
    procedure(const ALine: string)
    begin
      FEmitted := FEmitted + ALine + #10;
    end);
end;

procedure TCoreBackgroundBuildTests.TearDown;
begin
  FreeAndNil(FReport);
  FreeAndNil(GScene.Logs);
  GScene := Default(TScene);
  FHost := Default(TCoreBuildHost);
  FRequest := Default(TCoreBuildRequest);
  FSettings := Default(TServerSettings);
  FEmitted := '';
  TTestTempFolder.Remove(FFolder);
end;

function TCoreBackgroundBuildTests.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

procedure TCoreBackgroundBuildTests.AddProject(const AName, AExtra: string);
begin
  TFile.WriteAllText(PathOf(AName + '.dproj'), '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' +
    '<PropertyGroup><MainSource>' + AName + '.dpr</MainSource><ProjectVersion>20.3</ProjectVersion>' +
    '<Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win32' +
    '</Platform>' + AExtra + '</PropertyGroup><ItemGroup><DelphiCompile Include="$(MainSource)"/>' +
    '<BuildConfiguration Include="Debug"/><BuildConfiguration Include="Release"/></ItemGroup><ProjectExtensions>' +
    '<BorlandProject><Platforms><Platform value="Win32">True</Platform></Platforms></BorlandProject>' +
    '</ProjectExtensions></Project>');
end;

procedure TCoreBackgroundBuildTests.AddGroup(const AItems: string);
begin
  FRequest.Target := PathOf('Alles.groupproj');
  TFile.WriteAllText(FRequest.Target, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' +
    '<ItemGroup>' + AItems + '</ItemGroup></Project>');
end;

procedure TCoreBackgroundBuildTests.AddCompiler;
var
  mFolder: string;
begin
  mFolder := TPath.Combine(TPath.Combine(FFolder, 'Studio'), 'bin');
  TDirectory.CreateDirectory(mFolder);
  TFile.WriteAllText(TPath.Combine(mFolder, 'dcc32.exe'), 'MZ');
end;

procedure TCoreBackgroundBuildTests.Run;
begin
  TCoreBackgroundBuild.Run(FRequest, FSettings, FHost, FReport);
end;

procedure TCoreBackgroundBuildTests.BuildsGroupInDependencyOrder;
begin
  AddCompiler;
  AddProject('App', '');
  AddProject('Common', '');
  AddProject('Tools', '');
  AddGroup('<Projects Include="App.dproj"><Dependencies>Common.dproj</Dependencies></Projects>' +
    '<Projects Include="Tools.dproj"/><Projects Include="Common.dproj"/>');
  Run;
  Assert.AreEqual('probe Common App Tools', string.Join(' ', GScene.Calls));
  Assert.IsTrue(FReport.Ok, FEmitted);
  Assert.AreEqual(3, FReport.Count);
  Assert.AreEqual('{"way":"compiler"}', FEmitted.Split([#10])[0]);
  Assert.IsTrue(FEmitted.Split([#10])[1].StartsWith('{"projects":['), FEmitted);
  Assert.IsTrue(GScene.Last.LowPriority);
end;

procedure TCoreBackgroundBuildTests.PassesConfigPlatformAndTarget;
var
  mResponse: string;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Config := 'Release';
  FRequest.Rebuild := True;
  Run;
  mResponse := TFile.ReadAllText(TPath.Combine(GScene.Last.WorkingDir, TMsBuild.cResponseName), TEncoding.UTF8);
  Assert.Contains(mResponse, '"/p:Config=Release"');
  // Ausdrücklich: Eine Umgebungsvariable PLATFORM (manche Hersteller setzen sie) gälte sonst.
  Assert.Contains(mResponse, '"/p:Platform=Win32"');
  Assert.Contains(mResponse, '/t:Build');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(GScene.Last.WorkingDir, TMsBuild.cScriptName)), 'rsvars.bat');
  // MSBuild liest eine Antwortdatei ohne BOM in der ANSI-Codepage.
  Assert.AreEqual($EF, Integer(TFile.ReadAllBytes(TPath.Combine(GScene.Last.WorkingDir, TMsBuild.cResponseName))[0]));
end;

procedure TCoreBackgroundBuildTests.FailedProjectSkipsOnlyItsUsers;
begin
  AddCompiler;
  AddProject('App', '');
  AddProject('Common', '');
  AddProject('Tools', '');
  AddGroup('<Projects Include="Common.dproj"/><Projects Include="App.dproj"><Dependencies>Common.dproj' +
    '</Dependencies></Projects><Projects Include="Tools.dproj"/>');
  GScene.Logs.Add('Common', '!U.pas(3): error E2003: E2003 Undeclared identifier: ''x'' [' +
    PathOf('Common.dproj') + ']');
  Run;
  Assert.AreEqual('probe Common Tools', string.Join(' ', GScene.Calls));
  Assert.IsFalse(FReport.Ok);
  Assert.AreEqual('', FReport.Error);
  Assert.AreEqual(3, FReport.Count);
  Assert.Contains(FEmitted, '"skipped"');
  Assert.Contains(FReport.Text, 'U.pas(3): E2003 Undeclared identifier: ''x''');
end;

procedure TCoreBackgroundBuildTests.ReportsWarningsAsBuilt;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  GScene.Logs.Add('App', 'U.pas(3): warning W1000: W1000 Symbol ''x'' is deprecated [' + FRequest.Target + ']');
  Run;
  Assert.IsTrue(FReport.Ok, FEmitted);
  Assert.Contains(FReport.Json, '"warnings":1');
end;

procedure TCoreBackgroundBuildTests.MissingPlatformIsAReason;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Platform := 'Linux64';
  Run;
  Assert.AreEqual('probe', string.Join(' ', GScene.Calls), 'MSBuild läuft nicht erst');
  Assert.IsFalse(FReport.Ok);
  Assert.Contains(FEmitted, '"reason"');
  Assert.Contains(FReport.Text, 'Linux64');
end;

procedure TCoreBackgroundBuildTests.MissingProjectFileIsAReason;
begin
  AddCompiler;
  AddProject('App', '');
  AddGroup('<Projects Include="Weg.dproj"/><Projects Include="App.dproj"/>');
  Run;
  Assert.AreEqual('probe App', string.Join(' ', GScene.Calls));
  Assert.Contains(FReport.Text, 'Weg.dproj');
end;

procedure TCoreBackgroundBuildTests.SilentFailureNamesConsole;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  GScene.Logs.Add('App', '!');
  GScene.Console := ['Das System kann den angegebenen Pfad nicht finden.'];
  GScene.NoLog := True;
  Run;
  Assert.Contains(FReport.Text, 'Das System kann den angegebenen Pfad nicht finden.');
  Assert.Contains(FEmitted, '"reason"');
end;

procedure TCoreBackgroundBuildTests.FailureBesideWarningsIsAnError;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  GScene.Logs.Add('App', '!U.pas(3): warning W1000: W1000 a'#13#10'Zu wenig Speicher');
  Run;
  Assert.IsFalse(FReport.Ok);
  Assert.Contains(FReport.Json, '"errors":1,"warnings":1');
  Assert.Contains(FReport.Text, 'Zu wenig Speicher');
end;

procedure TCoreBackgroundBuildTests.OldLogIsNotReadAgain;
begin
  AddCompiler;
  AddProject('Common', '');
  AddProject('App', '');
  AddGroup('<Projects Include="Common.dproj"/><Projects Include="App.dproj"/>');
  GScene.Logs.Add('Common', '!U.pas(3): error E2003: E2003 x');
  Run;
  FreeAndNil(FReport);
  FReport := TTwinReport.Create(TTwinReportFormat.Text,
    procedure(const ALine: string)
    begin
    end);
  GScene.NoLog := True;
  GScene.Console := ['kein MSBuild'];
  Run;
  Assert.DoesNotContain(FReport.Text, 'E2003');
  Assert.Contains(FReport.Text, 'kein MSBuild');
end;

procedure TCoreBackgroundBuildTests.NamesTheBuiltProgram;
var
  mProgram: string;
begin
  AddCompiler;
  AddProject('App', '<DCC_ExeOutput>Bin' + PathDelim + '$(Platform)</DCC_ExeOutput>');
  FRequest.Target := PathOf('App.dproj');
  mProgram := TPath.Combine(TPath.Combine(PathOf('Bin'), 'Win32'), 'App.exe');
  Run;
  Assert.DoesNotContain(FReport.Json, '"output"', 'ohne Datei keine Angabe');
  FreeAndNil(FReport);
  FReport := TTwinReport.Create(TTwinReportFormat.Text,
    procedure(const ALine: string)
    begin
    end);
  TDirectory.CreateDirectory(ExtractFileDir(mProgram));
  TFile.WriteAllText(mProgram, 'MZ');
  Run;
  Assert.Contains(FReport.Json, '"output"');
  Assert.Contains(FReport.Json, 'App.exe');
end;

procedure TCoreBackgroundBuildTests.LicenseTextIsRemembered;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FHost.EditionsFile := PathOf('editions.json');
  GScene.Logs.Add('App', '!CodeGear.Delphi.Targets(405,5): error F2044: ' + cLicense);
  Run;
  Assert.IsFalse(FReport.Ok);
  Assert.Contains(FEmitted, '"reason"');
  Assert.Contains(TFile.ReadAllText(FHost.EditionsFile), 'noCommandLine');
end;

procedure TCoreBackgroundBuildTests.WithoutCompilerTheScriptBuilds;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Script := PathOf('Build-Ide.ps1');
  TFile.WriteAllText(FRequest.Script, '#');
  GScene.Probe := cLicense;
  GScene.Script := ['{"projects":["App.dproj"]}', '{"building":"App.dproj"}',
    '{"step":{"project":"App.dproj","ok":true,"seconds":4,"summary":{"warnings":2}}}', '{', '  "ok":  true', '}'];
  Run;
  Assert.AreEqual('probe pwsh', string.Join(' ', GScene.Calls));
  Assert.IsTrue(FReport.Ok, FEmitted);
  Assert.AreEqual('{"way":"ide"}', FEmitted.Split([#10])[0]);
  Assert.Contains(FReport.Json, '"warnings":2');
end;

procedure TCoreBackgroundBuildTests.WishForIdeAsksNoCompiler;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Script := PathOf('Build-Ide.ps1');
  FRequest.Wish := TTwinWish.SecondIde;
  TFile.WriteAllText(FRequest.Script, '#');
  Run;
  Assert.AreEqual('pwsh', string.Join(' ', GScene.Calls));
end;

procedure TCoreBackgroundBuildTests.ScriptGetsProjectAndTarget;
begin
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Script := PathOf('Build-Ide.ps1');
  FRequest.Platform := 'Win64';
  FRequest.Config := 'Debug';
  FRequest.Wish := TTwinWish.SecondIde;
  TFile.WriteAllText(FRequest.Script, '#');
  Run;
  Assert.AreEqual('-NoProfile|-ExecutionPolicy|Bypass|-File|' + FRequest.Script + '|-Project|' + FRequest.Target +
    '|-Platform|Win64|-Configuration|Debug|-Mode|make|-ContinueOnError|-Json',
    string.Join('|', GScene.Last.Arguments));
  Assert.IsTrue(GScene.Last.WholeTree, 'mit dem Server endet auch die zweite IDE');
  Assert.IsTrue(GScene.Last.LowPriority);
end;

procedure TCoreBackgroundBuildTests.ScriptErrorIsTheReason;
begin
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Script := PathOf('Build-Ide.ps1');
  FRequest.Wish := TTwinWish.SecondIde;
  TFile.WriteAllText(FRequest.Script, '#');
  GScene.Script := ['{"error":"Profil AtlasBuild fehlt"}', 'At line 1'];
  GScene.ScriptExit := 1;
  Run;
  Assert.AreEqual('Profil AtlasBuild fehlt', FReport.Error);
end;

procedure TCoreBackgroundBuildTests.ScriptDyingHalfwayIsNoSuccess;
begin
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Script := PathOf('Build-Ide.ps1');
  FRequest.Wish := TTwinWish.SecondIde;
  TFile.WriteAllText(FRequest.Script, '#');
  GScene.Script := ['{"step":{"project":"A.dproj","ok":true,"seconds":4}}', 'Prozess beendet'];
  GScene.ScriptExit := -1;
  Run;
  Assert.AreEqual('Prozess beendet', FReport.Error);
  Assert.IsFalse(FReport.Ok);
end;

procedure TCoreBackgroundBuildTests.SilentScriptNamesItsLastWords;
begin
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Script := PathOf('Build-Ide.ps1');
  FRequest.Wish := TTwinWish.SecondIde;
  TFile.WriteAllText(FRequest.Script, '#');
  GScene.ScriptExit := 64;
  Run;
  Assert.Contains(FReport.Error, '64');
end;

procedure TCoreBackgroundBuildTests.WithoutPowerShellNamesIt;
begin
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Script := PathOf('Build-Ide.ps1');
  FRequest.Wish := TTwinWish.SecondIde;
  TFile.WriteAllText(FRequest.Script, '#');
  FHost.PowerShell := '';
  Run;
  Assert.Contains(FReport.Error, 'PowerShell');
  Assert.AreEqual(0, Integer(Length(GScene.Calls)));
end;

procedure TCoreBackgroundBuildTests.WithoutAnyWayNamesTheReason;
begin
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  Run;
  Assert.Contains(FReport.Error, 'Build-Ide.ps1');
  Assert.AreEqual(0, Integer(Length(GScene.Calls)), 'ohne dcc32.exe auch kein Probelauf');
  Assert.Contains(FEmitted, '{"error":');
end;

procedure TCoreBackgroundBuildTests.OtherFilesAreRefused;
begin
  FRequest.Target := PathOf('App.dpr');
  TFile.WriteAllText(FRequest.Target, 'program App;');
  Run;
  Assert.Contains(FReport.Error, 'App.dpr');
end;

procedure TCoreBackgroundBuildTests.EmptyGroupIsRefused;
begin
  AddGroup('');
  Run;
  Assert.Contains(FReport.Error, 'Alles.groupproj');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreBackgroundBuildTests);

end.
