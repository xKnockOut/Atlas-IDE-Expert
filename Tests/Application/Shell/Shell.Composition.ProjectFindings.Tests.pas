unit Shell.Composition.ProjectFindings.Tests;

// Befund-Cache der Projektprüfung (#3957, Teil 5) auf echten Arbeitsbereichen: ein Projekt mit den Units A, B (benutzt
// A) und C in einem Testordner, Index und Einstellungen wie im Server. Geprüft wird, welche Units ein neuer Server ganz
// prüft: keine ohne Änderung, nur die betroffenen nach einer Änderung, alle nach anderen Einstellungen oder IDE-Typen.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Adapters.Checks.ProjectFindings,
  Core.Workspace,
  Core.Workspace.Registry;

type
  /// <summary>Server mit eigenem Index über die Projekte im Ordner AFolder.</summary>
  TFindingsServer = class
  private
    FFolder: string;
    FIndex: ISymbolIndex;
    FRegistry: TCoreWorkspaceRegistry;
    FIdeTypes: string;
    FSelected: string;
    /// <summary>Zahl der fertigen Indexaufbauten.</summary>
    FFinished: Integer;
    /// <summary>Units, die der letzte Lauf ganz geprüft hat.</summary>
    FChecked: string;
    /// <summary>Units, zu denen der letzte Lauf nur die Regeln über das Projekt gerechnet hat.</summary>
    FRechecked: string;
    function SelectedProject(const AOrigin: string): string;
    function NewStore: IProjectFindingsCache;
    /// <summary>Prüft AUnit mit der Endung AExtension zum geltenden Stand, ohne einen neuen zu bilden.</summary>
    procedure Check(const AStore: IProjectFindingsCache; const AUnit: string; const AExtension: string = '.pas');
  public
    /// <summary>Register und Index, noch ohne Projekt.</summary>
    constructor Create(const AFolder: string);
    destructor Destroy; override;
    /// <summary>Lädt das Projekt AProject (ohne Endung) und wartet auf seinen Index.</summary>
    procedure Load(const AProject: string);
    /// <summary>Ganzer Lauf über A, B und C; Ergebnis: die ganz geprüften Units.</summary>
    function Run: string;
    /// <summary>Wie Run, aber der Index liest B zwischen A und C mit einer anderen Fassung einer Include-Datei neu.
    /// </summary>
    function RunWithChangedInclude: string;
    /// <summary>Lauf über das Programm P und die Unit A; Ergebnis: was davon ganz geprüft wurde.</summary>
    function RunProgram: string;
    /// <summary>Kurztext zu den Typen der IDE.</summary>
    property IdeTypes: string read FIdeTypes write FIdeTypes;
    /// <summary>Units, zu denen der letzte Lauf nur die Regeln über das Projekt gerechnet hat.</summary>
    property Rechecked: string read FRechecked;
    /// <summary>Gewähltes Projekt mit Pfad; '' = keines.</summary>
    property Selected: string read FSelected write FSelected;
  end;

  [TestFixture]
  TShellProjectFindingsTests = class
  private
    FFolder: string;
    /// <summary>Units, zu denen der letzte Lauf aus RunNew nur die Regeln über das Projekt gerechnet hat.</summary>
    FRechecked: string;
    /// <summary>Schreibt AText in die Datei AName, jede Fassung mit neuerem Zeitstempel als die vorige.</summary>
    procedure Change(const AName, AText: string);
    /// <summary>Cache-Dateien der Projektprüfung im Testordner.</summary>
    function CacheFiles: TArray<string>;
    /// <summary>Lauf eines neuen Servers mit dem Projekt P und den IDE-Typen AIdeTypes.</summary>
    function RunNew(const AIdeTypes: string = ''): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der zweite Server prüft nichts neu; die Datei liegt im Cache-Ordner des Index.</summary>
    [Test]
    procedure NextServerTakesFindings;
    /// <summary>Ein geänderter Rumpf betrifft nur seine Unit.</summary>
    [Test]
    procedure ChangedBodyChecksItsUnit;
    /// <summary>Ein geänderter interface-Teil betrifft auch die Units, die ihn benutzen.</summary>
    [Test]
    procedure ChangedInterfaceChecksItsUsers;
    /// <summary>Andere Einstellungen in atlas.json prüfen alles neu.</summary>
    [Test]
    procedure OtherSettingsCheckEverything;
    /// <summary>Andere Projektoptionen prüfen alles neu.</summary>
    [Test]
    procedure OtherProjectOptionsCheckEverything;
    /// <summary>Andere Typen der IDE prüfen alles neu.</summary>
    [Test]
    procedure OtherIdeTypesCheckEverything;
    /// <summary>Eine übersetzte Unit ohne Quelltext im Suchpfad ist neu: uses-unit-not-found rechnet in allen Units
    /// neu, ihre übrigen Befunde bleiben.</summary>
    [Test]
    procedure CompiledUnitRechecksProjectRules;
    /// <summary>Liest der Index eine Unit mit einer anderen Include-Datei neu, gilt der Stand des Laufs nicht mehr,
    /// auch wenn der Text der Unit gleich ist.</summary>
    [Test]
    procedure ReindexedIncludeEndsTheState;
    /// <summary>Mit check.cache = false entsteht keine Datei, und jeder Lauf prüft alles.</summary>
    [Test]
    procedure SwitchedOffWritesNoFile;
    /// <summary>Gleicht ein Projekt seine Komponenten mit OSV.dev ab, prüft jeder Lauf das Programm neu (#3616): Seine
    /// Befunde hängen vom Netz ab. Units kommen weiter aus dem Cache.</summary>
    [Test]
    procedure ProgramIsCheckedAgainWhileComparingComponents;
    /// <summary>Ohne geladenes Projekt gibt es keinen Stand und keine Datei.</summary>
    [Test]
    procedure WithoutProjectNothingIsKept;
    /// <summary>Eine Unit in zwei Projekten hat je Projekt eigene Befunde; das Wechseln des gewählten Projekts verwirft
    /// die anderen nicht.</summary>
    [Test]
    procedure FindingsBelongToTheProject;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Atlas.Common.Logging.Providers.Logger,
  Core.Workspace.Listings,
  Core.Workspace.Setup,
  Shell.Composition.Platform,
  Shell.Composition.ProjectFindings,
  Atlas.Tests.TempFolder,
  Atlas.Tests.Wait,
  Core.ProjectFindings.Sources;

const
  cIndexMs = 10000;
  cUnits: array[0..2] of string = ('A', 'B', 'C');

function NoActive: string;
begin
  Result := '';
end;

function ReadFromDisk(const AFileName: string; out AText: string): Boolean;
begin
  Result := TFile.Exists(AFileName);
  AText := '';
  if Result then
  begin
    AText := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  end;
end;

/// <summary>Projektdatei mit den Units A, B und C und den Defines ADefines.</summary>
function ProjectText(const AMainSource, ADefines: string): string;
var
  mUnit: string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' +
    AMainSource + '</MainSource><DCC_Define>' + ADefines + '</DCC_Define></PropertyGroup><ItemGroup>';
  for mUnit in cUnits do
  begin
    Result := Result + '<DCCReference Include="' + mUnit + '.pas"/>';
  end;
  Result := Result + '</ItemGroup></Project>';
end;

/// <summary>Unit AName mit der uses-Klausel AUses, der Deklaration ADeclaration und dem Rumpf ABody von Run.</summary>
function UnitText(const AName, AUses, ADeclaration, ABody: string): string;
begin
  Result := 'unit ' + AName + ';'#13#10'interface'#13#10 + AUses + ADeclaration + #13#10'procedure Run' + AName +
    ';'#13#10'implementation'#13#10'procedure Run' + AName + ';'#13#10'begin'#13#10 + ABody + #13#10'end;'#13#10 +
    'end.'#13#10;
end;

{ TFindingsServer }

constructor TFindingsServer.Create(const AFolder: string);
var
  mServices: TCoreWorkspaceRegistryServices;
begin
  inherited Create;
  FFolder := AFolder;
  FIndex := TSymbolIndex.Create;
  mServices := Default(TCoreWorkspaceRegistryServices);
  mServices.Logger := TLogger.Create;
  mServices.SelectedProject := SelectedProject;
  mServices.ActiveProject := NoActive;
  mServices.ReadText := ReadFromDisk;
  FRegistry := TCoreWorkspaceRegistry.Create(mServices);
end;

destructor TFindingsServer.Destroy;
begin
  FRegistry.Free;
  FIndex := nil;
  inherited Destroy;
end;

function TFindingsServer.SelectedProject(const AOrigin: string): string;
begin
  Result := FSelected;
end;

procedure TFindingsServer.Load(const AProject: string);
var
  mWorkspace: TCoreWorkspace;
  mWanted: Integer;
begin
  mWorkspace := TCoreWorkspace.Create(FFolder, AProject, TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, FIndex, 'atlas-test-' + AProject,
    TShellPlatformAdapters.WorkspaceFactories(nil)));
  mWorkspace.Setup.ProjectFile := TPath.Combine(FFolder, AProject + '.dproj');
  mWorkspace.Setup.CacheRoot := TPath.Combine(FFolder, 'cache');
  mWorkspace.Events.OnIndexFinished :=
    procedure
    begin
      TInterlocked.Increment(FFinished);
    end;
  FRegistry.Add(mWorkspace);
  mWanted := FFinished + 1;
  mWorkspace.Load;
  Assert.IsTrue(TTestWait.Reached(
    function: Boolean
    begin
      Result := TInterlocked.CompareExchange(FFinished, 0, 0) = mWanted;
    end, cIndexMs), 'Index von ' + AProject);
end;

function TFindingsServer.NewStore: IProjectFindingsCache;
var
  mServices: TCoreProjectFindingsServices;
begin
  mServices := Default(TCoreProjectFindingsServices);
  mServices.Logger := TLogger.Create;
  mServices.Source := TCoreProjectFindingsSource.OfRegistry(FRegistry);
  mServices.Index :=
    function: ISymbolIndex
    begin
      Result := FIndex;
    end;
  mServices.IdeTypesKey :=
    function: string
    begin
      Result := FIdeTypes;
    end;
  mServices.ReadText := ReadFromDisk;
  Result := TShellProjectFindings.NewStore(mServices);
end;

procedure TFindingsServer.Check(const AStore: IProjectFindingsCache; const AUnit, AExtension: string);
var
  mFileName, mText: string;
  mRun: TFindingsRun;
begin
  mRun :=
    function(AHit: TFindingsCacheHit): TArray<TRuleFinding>
    begin
      if AHit = TFindingsCacheHit.None then
      begin
        FChecked := FChecked + AUnit;
      end
      else
      begin
        FRechecked := FRechecked + AUnit;
      end;
      Result := nil;
    end;
  mFileName := TPath.Combine(FFolder, AUnit + AExtension);
  Assert.IsTrue(ReadFromDisk(mFileName, mText), mFileName);
  AStore.Obtain(mFileName, mText, mRun);
end;

function TFindingsServer.Run: string;
var
  mStore: IProjectFindingsCache;
  mUnit: string;
begin
  FChecked := '';
  FRechecked := '';
  mStore := NewStore;
  mStore.BeginRun(1);
  for mUnit in cUnits do
  begin
    mStore.Prepare;
    Check(mStore, mUnit);
  end;
  mStore.EndRun(1);
  mStore.Close;
  Result := FChecked;
end;

function TFindingsServer.RunWithChangedInclude: string;
var
  mStore: IProjectFindingsCache;
  mUnit: TUnitIndex;
begin
  FChecked := '';
  mStore := NewStore;
  mStore.BeginRun(1);
  mStore.Prepare;
  Check(mStore, 'A');
  Assert.IsTrue(FIndex.FindUnit('B', mUnit), 'B im Index');
  mUnit.IncludeStamps := TArray<Int64>.Create(1);
  FIndex.AddUnit(mUnit);
  Check(mStore, 'C');
  mStore.EndRun(1);
  mStore.Close;
  Result := FChecked;
end;

function TFindingsServer.RunProgram: string;
var
  mStore: IProjectFindingsCache;
begin
  FChecked := '';
  mStore := NewStore;
  mStore.BeginRun(1);
  mStore.Prepare;
  Check(mStore, 'P', '.dpr');
  Check(mStore, 'A');
  mStore.EndRun(1);
  mStore.Close;
  Result := FChecked;
end;

{ TShellProjectFindingsTests }

procedure TShellProjectFindingsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-ShellFindings-' + Copy(TGUID.NewGuid.ToString, 2, 8));
  ForceDirectories(FFolder);
  Change('P.dproj', ProjectText('P.dpr', ''));
  Change('P.dpr', 'program P;'#13#10'uses A in ''A.pas'', B in ''B.pas'', C in ''C.pas'';'#13#10'begin'#13#10'end.');
  Change('A.pas', UnitText('A', '', '', ''));
  Change('B.pas', UnitText('B', 'uses A;'#13#10, '', '  RunA;'));
  Change('C.pas', UnitText('C', '', '', ''));
end;

procedure TShellProjectFindingsTests.TearDown;
begin
  // Die Ordnerlisten teilen alle Arbeitsbereiche des Prozesses.
  TSharedUnitListings.Clear;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FRechecked := '';
end;

procedure TShellProjectFindingsTests.Change(const AName, AText: string);
var
  mFileName: string;
  mStamp: TDateTime;
begin
  mFileName := TPath.Combine(FFolder, AName);
  mStamp := Now;
  if TFile.Exists(mFileName) then
  begin
    // Der Index erkennt Änderungen am Zeitstempel; manche Dateisysteme kennen nur Sekunden.
    mStamp := TFile.GetLastWriteTime(mFileName) + 2 / SecsPerDay;
  end;
  TFile.WriteAllText(mFileName, AText);
  TFile.SetLastWriteTime(mFileName, mStamp);
end;

function TShellProjectFindingsTests.CacheFiles: TArray<string>;
begin
  Result := TDirectory.GetFiles(FFolder, 'project-findings-*', TSearchOption.soAllDirectories);
end;

function TShellProjectFindingsTests.RunNew(const AIdeTypes: string): string;
var
  mServer: TFindingsServer;
begin
  mServer := TFindingsServer.Create(FFolder);
  try
    mServer.IdeTypes := AIdeTypes;
    mServer.Load('P');
    Result := mServer.Run;
    FRechecked := mServer.Rechecked;
  finally
    mServer.Free;
  end;
end;

procedure TShellProjectFindingsTests.NextServerTakesFindings;
begin
  Assert.AreEqual('ABC', RunNew);
  Assert.AreEqual(1, Integer(Length(CacheFiles)));
  Assert.AreEqual('', RunNew);
end;

procedure TShellProjectFindingsTests.ChangedBodyChecksItsUnit;
begin
  RunNew;
  Change('A.pas', UnitText('A', '', '', '  Exit;'));
  Assert.AreEqual('A', RunNew);
end;

procedure TShellProjectFindingsTests.ChangedInterfaceChecksItsUsers;
begin
  RunNew;
  Change('A.pas', UnitText('A', '', 'const cNew = 1;', ''));
  Assert.AreEqual('AB', RunNew);
end;

procedure TShellProjectFindingsTests.OtherSettingsCheckEverything;
begin
  RunNew;
  Change('atlas.json', '{"rules":{"with-statement":"off"}}');
  Assert.AreEqual('ABC', RunNew);
  Assert.AreEqual('', RunNew, 'danach wieder aus dem Cache');
end;

procedure TShellProjectFindingsTests.OtherProjectOptionsCheckEverything;
begin
  RunNew;
  Change('P.dproj', ProjectText('P.dpr', 'NEU'));
  Assert.AreEqual('ABC', RunNew);
end;

procedure TShellProjectFindingsTests.OtherIdeTypesCheckEverything;
begin
  RunNew;
  Assert.AreEqual('ABC', RunNew('typen'));
  Assert.AreEqual('', RunNew('typen'), 'gleiche Typen');
end;

procedure TShellProjectFindingsTests.CompiledUnitRechecksProjectRules;
begin
  Change('P.dproj', ProjectText('P.dpr', '').Replace('<DCC_Define>',
    '<DCC_UnitSearchPath>lib</DCC_UnitSearchPath><DCC_Define>'));
  ForceDirectories(TPath.Combine(FFolder, 'lib'));
  RunNew;
  Assert.AreEqual('', RunNew);
  Assert.AreEqual('', FRechecked, 'ohne Änderung');
  Change('lib/Fertig.dcu', 'dcu');
  Assert.AreEqual('', RunNew);
  Assert.AreEqual('ABC', FRechecked);
end;

procedure TShellProjectFindingsTests.ReindexedIncludeEndsTheState;
var
  mServer: TFindingsServer;
begin
  RunNew;
  mServer := TFindingsServer.Create(FFolder);
  try
    mServer.Load('P');
    Assert.AreEqual('C', mServer.RunWithChangedInclude, 'A noch aus dem Cache');
  finally
    mServer.Free;
  end;
end;

procedure TShellProjectFindingsTests.SwitchedOffWritesNoFile;
begin
  Change('atlas.json', '{"check":{"cache":false}}');
  Assert.AreEqual('ABC', RunNew);
  Assert.AreEqual(0, Integer(Length(CacheFiles)));
  Assert.AreEqual('ABC', RunNew);
end;

procedure TShellProjectFindingsTests.ProgramIsCheckedAgainWhileComparingComponents;
var
  mServer: TFindingsServer;
begin
  mServer := TFindingsServer.Create(FFolder);
  try
    mServer.Load('P');
    Assert.AreEqual('PA', mServer.RunProgram);
    Assert.AreEqual('', mServer.RunProgram, 'ohne Abgleich');
  finally
    mServer.Free;
  end;
  Change('atlas.json', '{"sbom":{"vulnerabilities":"osv"}}');
  mServer := TFindingsServer.Create(FFolder);
  try
    mServer.Load('P');
    Assert.AreEqual('PA', mServer.RunProgram, 'andere Einstellungen');
    Assert.AreEqual('P', mServer.RunProgram);
  finally
    mServer.Free;
  end;
end;

procedure TShellProjectFindingsTests.WithoutProjectNothingIsKept;
var
  mServer: TFindingsServer;
begin
  mServer := TFindingsServer.Create(FFolder);
  try
    Assert.AreEqual('ABC', mServer.Run);
  finally
    mServer.Free;
  end;
  Assert.AreEqual(0, Integer(Length(CacheFiles)));
end;

procedure TShellProjectFindingsTests.FindingsBelongToTheProject;
var
  mServer: TFindingsServer;
begin
  Change('Q.dproj', ProjectText('Q.dpr', ''));
  Change('Q.dpr', 'program Q;'#13#10'uses A in ''A.pas'', B in ''B.pas'', C in ''C.pas'';'#13#10'begin'#13#10'end.');
  mServer := TFindingsServer.Create(FFolder);
  try
    mServer.Load('P');
    mServer.Load('Q');
    mServer.Selected := TPath.Combine(FFolder, 'P.dproj');
    Assert.AreEqual('ABC', mServer.Run, 'P');
    mServer.Selected := TPath.Combine(FFolder, 'Q.dproj');
    Assert.AreEqual('ABC', mServer.Run, 'Q');
    mServer.Selected := TPath.Combine(FFolder, 'P.dproj');
    Assert.AreEqual('', mServer.Run, 'wieder P');
  finally
    mServer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellProjectFindingsTests);

end.
