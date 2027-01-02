unit Core.BackgroundBuild.Tests;

// Tests des Baus im Hintergrund (#2303): Wahl des Wegs, MSBuild je Projekt in Baureihenfolge, Tools/Build-Ide.ps1 als
// zweiter Weg, Gründe bei jedem Fehlschlag. Compiler, MSBuild und PowerShell sind nachgestellt.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Process.Contract,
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
    /// <summary>Auftrag für App.dproj in der zweiten IDE; das Skript liegt neben dem Projekt.</summary>
    procedure WantIde;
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
    /// <summary>Zeigt erst der echte Lauf, dass es nicht ohne IDE geht, baut die zweite IDE weiter.</summary>
    [Test]
    procedure LicenseTextSwitchesToTheIde;
    /// <summary>Ein zweiter Lauf desselben Auftrags schreibt nicht in dieselben Dateien.</summary>
    [Test]
    procedure SecondRunOfTheSameJobIsRefused;
    /// <summary>Aufruf und Protokoll jedes Projekts bleiben zum Nachlesen liegen.</summary>
    [Test]
    procedure EveryProjectKeepsItsLog;
    /// <summary>Lassen sich die Dateien eines Projekts nicht schreiben, baut das nächste trotzdem.</summary>
    [Test]
    procedure LockedFilesHitOnlyTheirProject;
    /// <summary>Kein Platz für die Dateien des Laufs: der Ordner und die Ursache, nicht „wird schon gebaut“.</summary>
    [Test]
    procedure MissingTempFolderIsNamed;
    /// <summary>C++-Projekte gehen ungelesen an MSBuild und stehen in der Reihenfolge der Gruppe.</summary>
    [Test]
    procedure CppProjectsAreBuilt;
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
    /// <summary>Auch nach einem Fehlschlag fällt auf, dass Projekte fehlen.</summary>
    [Test]
    procedure ScriptDyingAfterFailureIsAnAbort;
    /// <summary>Exit-Code 0, aber ein angekündigtes Projekt ohne Ergebnis: Abbruch statt „alles gebaut“.</summary>
    [Test]
    procedure ScriptWithoutAllResultsIsAnAbort;
    /// <summary>Ältere Fassungen des Skripts melden erst am Ende.</summary>
    [Test]
    procedure ScriptWithoutProgressIsRead;
    /// <summary>Das Skript läuft im Ordner des Projekts; ein relativer Pfad zeigte dort ins Leere.</summary>
    [Test]
    procedure RelativeScriptIsFound;
    /// <summary>Nur eine eingestellte Version geht an das Skript.</summary>
    [Test]
    procedure VersionReachesTheScript;
    [Test]
    procedure SilentScriptNamesItsLastWords;
    [Test]
    procedure WithoutPowerShellNamesIt;
    [Test]
    procedure WithoutAnyWayNamesTheReason;
    /// <summary>Fehlt Delphi ganz, nennt der Grund die Version, nicht Starter Edition oder zweite IDE.</summary>
    [Test]
    procedure MissingInstallationIsNamed;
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
  Atlas.Tests.TempFolder,
  Atlas.Common.Compiler.Settings;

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
    Last: TProcessRequest;
  end;

  /// <summary>Stellt Compiler, MSBuild und PowerShell nach GScene nach.</summary>
  TSceneProcess = class(TInterfacedObject, IProcessRunner)
  private
    function Build(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
  public
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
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

function TSceneProcess.Build(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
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

function TSceneProcess.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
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

function NewProcess: IProcessRunner;
begin
  Result := TSceneProcess.Create;
end;

function OneVersion: TArray<string>;
begin
  Result := [cVersion];
end;

/// <summary>Kein Delphi installiert.</summary>
function NoVersion: TArray<string>;
begin
  Result := nil;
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

procedure TCoreBackgroundBuildTests.WantIde;
begin
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FRequest.Script := PathOf('Build-Ide.ps1');
  FRequest.Wish := TTwinWish.SecondIde;
  TFile.WriteAllText(FRequest.Script, '#');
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
  Assert.IsTrue(TFile.Exists(TPath.Combine(GScene.Last.WorkingDir, TMsBuild.cScriptName)));
  Assert.Contains(GScene.Last.Arguments[3], 'rsvars.bat');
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
  Assert.AreNotEqual('', FReport.Error, 'einen anderen Weg gibt es hier nicht');
end;

procedure TCoreBackgroundBuildTests.LicenseTextSwitchesToTheIde;
begin
  AddCompiler;
  AddProject('App', '');
  AddProject('Tools', '');
  AddGroup('<Projects Include="App.dproj"/><Projects Include="Tools.dproj"/>');
  FRequest.Script := PathOf('Build-Ide.ps1');
  TFile.WriteAllText(FRequest.Script, '#');
  GScene.Logs.Add('App', '!CodeGear.Delphi.Targets(405,5): error F2044: ' + cLicense);
  GScene.Script := ['{"step":{"project":"App.dproj","ok":true,"seconds":4}}'];
  Run;
  Assert.AreEqual('probe App pwsh', string.Join(' ', GScene.Calls), 'Tools scheiterte ebenso');
  Assert.IsTrue(FReport.Ok, FEmitted);
  Assert.AreEqual(1, FReport.Count, 'der Fehlschlag des ersten Wegs zählt nicht');
  Assert.Contains(FReport.Json, '"way":"ide"');
end;

procedure TCoreBackgroundBuildTests.SecondRunOfTheSameJobIsRefused;
var
  mLock: TFileStream;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  Run;
  mLock := TFileStream.Create(TPath.Combine(ExtractFileDir(GScene.Last.WorkingDir), 'build.lock'),
    fmCreate or fmShareExclusive);
  try
    GScene.Calls := nil;
    Run;
    Assert.AreEqual('probe', string.Join(' ', GScene.Calls));
    Assert.Contains(FReport.Error, 'build.lock');
  finally
    mLock.Free;
  end;
  Run;
  Assert.AreEqual('', FReport.Error, 'danach geht es wieder');
end;

procedure TCoreBackgroundBuildTests.EveryProjectKeepsItsLog;
var
  mFiles: TArray<string>;
begin
  AddCompiler;
  AddProject('App', '');
  AddProject('Tools', '');
  AddGroup('<Projects Include="App.dproj"/><Projects Include="Tools.dproj"/>');
  Run;
  mFiles := TDirectory.GetFiles(ExtractFileDir(GScene.Last.WorkingDir), TMsBuild.cLogName,
    TSearchOption.soAllDirectories);
  Assert.AreEqual(2, Integer(Length(mFiles)));
end;

procedure TCoreBackgroundBuildTests.LockedFilesHitOnlyTheirProject;
var
  mScript: string;
begin
  AddCompiler;
  AddProject('App', '');
  AddProject('Tools', '');
  AddGroup('<Projects Include="Tools.dproj"/><Projects Include="App.dproj"/>');
  Run;
  // Ein Ordner anstelle der Batchdatei: Schreiben scheitert auf jedem System.
  mScript := TPath.Combine(TDirectory.GetDirectories(ExtractFileDir(GScene.Last.WorkingDir), 'Tools-*')[0],
    TMsBuild.cScriptName);
  TFile.Delete(mScript);
  TDirectory.CreateDirectory(mScript);
  GScene.Calls := nil;
  Run;
  Assert.AreEqual('probe App', string.Join(' ', GScene.Calls));
  Assert.AreEqual('', FReport.Error);
  Assert.AreEqual(2, FReport.Count);
  Assert.IsFalse(FReport.Ok);
  Assert.Contains(FReport.Text, ExtractFileDir(mScript), 'der Grund nennt den Ordner');
end;

procedure TCoreBackgroundBuildTests.MissingTempFolderIsNamed;
begin
  AddCompiler;
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  // Eine Datei anstelle des Ordners: Darunter lässt sich nirgends etwas anlegen.
  FHost.TempFolder := FRequest.Target;
  Run;
  Assert.AreEqual('probe', string.Join(' ', GScene.Calls));
  Assert.Contains(FReport.Error, TPath.Combine(FRequest.Target, 'Atlas'));
  Assert.DoesNotContain(FReport.Error, 'build.lock');
end;

procedure TCoreBackgroundBuildTests.CppProjectsAreBuilt;
var
  mResponse: string;
begin
  AddCompiler;
  AddProject('App', '');
  TFile.WriteAllText(PathOf('Kern.cbproj'), '<Project/>');
  AddGroup('<Projects Include="App.dproj"><Dependencies>Kern.cbproj</Dependencies></Projects>' +
    '<Projects Include="Kern.cbproj"/>');
  Run;
  Assert.AreEqual('probe Kern App', string.Join(' ', GScene.Calls));
  // Eine alte EXE neben dem Projekt ist nicht das, was dieser Lauf baute.
  TFile.WriteAllText(PathOf('Kern.exe'), 'MZ');
  FRequest.Target := PathOf('Kern.cbproj');
  FRequest.Platform := 'Win64x';
  GScene.Calls := nil;
  Run;
  Assert.AreEqual('probe Kern', string.Join(' ', GScene.Calls));
  mResponse := TFile.ReadAllText(TPath.Combine(GScene.Last.WorkingDir, TMsBuild.cResponseName), TEncoding.UTF8);
  Assert.Contains(mResponse, '"/p:Platform=Win64x"');
  Assert.DoesNotContain(mResponse, '/p:Config', 'ohne Angabe gilt die Vorgabe des Projekts');
  Assert.DoesNotContain(FReport.Json, '"output"');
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
  WantIde;
  Run;
  Assert.AreEqual('pwsh', string.Join(' ', GScene.Calls));
end;

procedure TCoreBackgroundBuildTests.ScriptGetsProjectAndTarget;
begin
  WantIde;
  FRequest.Platform := 'Win64';
  FRequest.Config := 'Debug';
  Run;
  Assert.AreEqual('-NoProfile|-ExecutionPolicy|Bypass|-File|' + FRequest.Script + '|-Project|' + FRequest.Target +
    '|-Platform|Win64|-Configuration|Debug|-Mode|make|-ContinueOnError|-Json',
    string.Join('|', GScene.Last.Arguments));
  Assert.IsTrue(GScene.Last.WholeTree, 'mit dem Server endet auch die zweite IDE');
  Assert.IsTrue(GScene.Last.LowPriority);
end;

procedure TCoreBackgroundBuildTests.ScriptErrorIsTheReason;
begin
  WantIde;
  GScene.Script := ['{"error":"Profil AtlasBuild fehlt"}', 'At line 1'];
  GScene.ScriptExit := 1;
  Run;
  Assert.AreEqual('Profil AtlasBuild fehlt', FReport.Error);
end;

procedure TCoreBackgroundBuildTests.ScriptDyingHalfwayIsNoSuccess;
begin
  WantIde;
  GScene.Script := ['{"step":{"project":"A.dproj","ok":true,"seconds":4}}', 'Prozess beendet'];
  GScene.ScriptExit := -1;
  Run;
  Assert.AreEqual('Prozess beendet', FReport.Error);
  Assert.IsFalse(FReport.Ok);
end;

procedure TCoreBackgroundBuildTests.ScriptDyingAfterFailureIsAnAbort;
begin
  WantIde;
  GScene.Script := ['{"projects":["A.dproj","B.dproj"]}', '{"step":{"project":"A.dproj","ok":false,"seconds":4}}',
    'Prozess beendet'];
  GScene.ScriptExit := 1;
  Run;
  Assert.AreEqual('Prozess beendet', FReport.Error);
end;

procedure TCoreBackgroundBuildTests.ScriptWithoutAllResultsIsAnAbort;
begin
  WantIde;
  GScene.Script := ['{"projects":["A.dproj","B.dproj"]}', '{"step":{"project":"A.dproj","ok":true,"seconds":4}}'];
  Run;
  Assert.IsFalse(FReport.Ok);
  Assert.Contains(FReport.Error, 'Build-Ide.ps1');
  GScene.Script := GScene.Script + ['{"step":{"project":"B.dproj","ok":true,"seconds":4}}'];
  Run;
  Assert.IsTrue(FReport.Ok, FReport.Error);
end;

procedure TCoreBackgroundBuildTests.ScriptWithoutProgressIsRead;
begin
  WantIde;
  GScene.Script := ['Starte IDE', '{', '  "ok": false,', '  "steps": [', '    {"project":"A.dproj","ok":false,' +
    '"seconds":4,"summary":{"errors":2}}', '  ]', '}'];
  GScene.ScriptExit := 1;
  Run;
  Assert.AreEqual('', FReport.Error);
  Assert.AreEqual(1, FReport.Count);
  Assert.Contains(FReport.Json, '"errors":2');
end;

procedure TCoreBackgroundBuildTests.RelativeScriptIsFound;
begin
  WantIde;
  FRequest.Script := ExtractRelativePath(IncludeTrailingPathDelimiter(GetCurrentDir), FRequest.Script);
  Run;
  Assert.AreEqual(PathOf('Build-Ide.ps1'), GScene.Last.Arguments[4]);
end;

procedure TCoreBackgroundBuildTests.VersionReachesTheScript;
begin
  WantIde;
  FSettings.DelphiVersion := cVersion;
  Run;
  Assert.Contains(string.Join(' ', GScene.Last.Arguments), '-Version ' + cVersion);
end;

procedure TCoreBackgroundBuildTests.SilentScriptNamesItsLastWords;
begin
  WantIde;
  GScene.ScriptExit := 64;
  Run;
  Assert.Contains(FReport.Error, '64');
  Assert.IsTrue(GScene.Last.ConsoleOutput, 'PowerShell schreibt in der Codepage der Konsole');
end;

procedure TCoreBackgroundBuildTests.WithoutPowerShellNamesIt;
begin
  WantIde;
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

procedure TCoreBackgroundBuildTests.MissingInstallationIsNamed;
var
  mCompiler: TCompilerSettings;
begin
  AddProject('App', '');
  FRequest.Target := PathOf('App.dproj');
  FHost.Factories.InstalledVersions := NoVersion;
  FSettings.DelphiVersion := '23.0';
  Run;
  Assert.Contains(FReport.Error, 'Delphi 12');
  Assert.DoesNotContain(FReport.Error, 'Starter');
  FRequest.Wish := TTwinWish.Compiler;
  Run;
  Assert.Contains(FReport.Error, 'Delphi 12');
  Assert.DoesNotContain(FReport.Error, 'build.twin.way', 'auch eine zweite IDE gibt es nicht');
  // Mit abgeschaltetem Compiler bleibt das der Grund.
  mCompiler := TCompilerSettings.From(FSettings);
  mCompiler.Backend := TCompilerBackendSetting.Off;
  mCompiler.StoreIn(FSettings);
  Run;
  Assert.Contains(FReport.Error, 'compiler.backend');
  Assert.AreEqual(0, Integer(Length(GScene.Calls)));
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
