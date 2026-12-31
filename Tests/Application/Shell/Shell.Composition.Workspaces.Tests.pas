unit Shell.Composition.Workspaces.Tests;

// Register der Arbeitsbereiche: Aufnehmen und Herausnehmen nach Herkunft, Projekte der Gruppen, Ordner der
// Packages, Zuordnung einer Datei zum Ordner, Nutzer außerhalb der Sperre und leere Prüfprojekte.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace,
  Shell.Composition.Workspaces;

type
  [TestFixture]
  TShellWorkspaceRegistryTests = class
  private
    FRegistry: TShellWorkspaceRegistry;
    FVisited: Integer;
    /// <summary>Stand des Registers bei den Ereignissen des Index.</summary>
    FStages: string;
    FIndexed: Boolean;
    function NewWorkspace(const ARoot, AName, AProjectFile, AOrigin: string): TCoreWorkspace;
    procedure CountVisited(const AWorkspaces: TArray<TCoreWorkspace>);
    /// <summary>Hängt AStage mit ProjectIndexPending und IndexPending an FStages.</summary>
    procedure NoteStage(const AStage: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Arbeitsbereich: kein Treffer, kein Aufbau, Prüfprojekte vollständig und leer.</summary>
    [Test]
    procedure EmptyRegistry;
    /// <summary>Gruppenprojekte stehen vor den Projekten der Arbeitsbereiche; Packages kommen aus deren Ordnern.
    /// </summary>
    [Test]
    procedure GroupProjectsAndPackageFolders;
    /// <summary>Eine Datei gehört zum Ordner, der sie enthält; ohne Treffer wählt Pick den einzigen.</summary>
    [Test]
    procedure WorkspaceOfFolder;
    /// <summary>Ohne Datei gilt ohne Auswahl und ohne aktives Projekt der erste Arbeitsbereich.</summary>
    [Test]
    procedure PreferredWithoutChoiceIsTheFirst;
    /// <summary>Extract nimmt nur die Arbeitsbereiche der Herkunft heraus, die übrigen bleiben.</summary>
    [Test]
    procedure ExtractByOrigin;
    /// <summary>Nach Hold und Release gibt FreeWhenUnused sofort frei; Visit sieht alle.</summary>
    [Test]
    procedure HoldReleaseAndVisit;
    /// <summary>Nach der Projektstufe ist der Index noch nicht fertig: Die Regeln prüfen bis zum Ende des Aufbaus ohne
    /// ihn, so lange wartet auch die Projektprüfung.</summary>
    [Test]
    procedure IndexPendingUntilTheEndOfTheBuild;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Core.Workspace.Setup,
  Atlas.Tests.TempFolder,
  Atlas.Tests.Wait,
  Shell.Composition.Platform;

const
  cProjectText = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>P.dpr</MainSource></PropertyGroup></Project>';

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

{ TShellWorkspaceRegistryTests }

function TShellWorkspaceRegistryTests.NewWorkspace(const ARoot, AName, AProjectFile,
  AOrigin: string): TCoreWorkspace;
begin
  Result := TCoreWorkspace.Create(ARoot, AName, TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories));
  Result.Setup.ProjectFile := AProjectFile;
  Result.Setup.Origin := AOrigin;
end;

procedure TShellWorkspaceRegistryTests.CountVisited(const AWorkspaces: TArray<TCoreWorkspace>);
begin
  FVisited := Length(AWorkspaces);
end;

procedure TShellWorkspaceRegistryTests.Setup;
var
  mServices: TShellWorkspaceRegistryServices;
begin
  mServices := Default(TShellWorkspaceRegistryServices);
  mServices.Logger := TLogger.Create;
  mServices.SelectedProject := NoSelection;
  mServices.ActiveProject := NoActive;
  mServices.ReadText := NoText;
  FRegistry := TShellWorkspaceRegistry.Create(mServices);
  FVisited := 0;
  FStages := '';
  FIndexed := False;
end;

procedure TShellWorkspaceRegistryTests.TearDown;
begin
  FreeAndNil(FRegistry);
  FStages := '';
end;

procedure TShellWorkspaceRegistryTests.NoteStage(const AStage: string);
begin
  FStages := FStages + AStage + ' ' + BoolToStr(FRegistry.ProjectIndexPending, True) + ' ' +
    BoolToStr(FRegistry.IndexPending, True) + ';';
end;

procedure TShellWorkspaceRegistryTests.EmptyRegistry;
var
  mReason: string;
  mRemaining: TArray<TCoreWorkspace>;
begin
  Assert.IsNull(FRegistry.WorkspaceOf(TPath.Combine('ordner', 'a.pas')));
  Assert.IsNull(FRegistry.Pick('a.pas'));
  Assert.IsFalse(FRegistry.HasProject('a.dproj'));
  Assert.AreEqual(-1, FRegistry.IndexLoading);
  Assert.IsFalse(FRegistry.ProjectIndexPending);
  Assert.IsTrue(FRegistry.RuleProjectsComplete(mReason));
  Assert.AreEqual('', mReason);
  Assert.AreEqual(0, Integer(Length(FRegistry.RuleProjects)));
  Assert.AreEqual(0, Integer(Length(FRegistry.Extract('x', mRemaining))));
  Assert.AreEqual(0, Integer(Length(mRemaining)));
end;

procedure TShellWorkspaceRegistryTests.GroupProjectsAndPackageFolders;
var
  mProject: string;
begin
  Assert.IsFalse(FRegistry.AddGroupProjects(TArray<string>.Create('g.dproj')));
  mProject := TPath.Combine('pkg', 'p.dproj');
  FRegistry.Add(NewWorkspace('pkg', 'p', mProject, 'o'));
  Assert.IsTrue(FRegistry.AddGroupProjects(TArray<string>.Create('h.dproj')));
  Assert.IsTrue(FRegistry.HasProject(mProject));
  Assert.AreEqual('g.dproj,h.dproj,' + mProject, string.Join(',', FRegistry.GroupProjectFiles));
  Assert.AreEqual('pkg', string.Join(',', FRegistry.PackageFolders));
end;

procedure TShellWorkspaceRegistryTests.WorkspaceOfFolder;
var
  mFirst, mSecond: TCoreWorkspace;
  mRoot: string;
begin
  mRoot := TPath.Combine(TPath.GetTempPath, 'atlas-registry');
  mFirst := NewWorkspace(TPath.Combine(mRoot, 'eins'), 'eins', '', 'o');
  FRegistry.Add(mFirst);
  Assert.AreSame(mFirst, FRegistry.Pick(TPath.Combine(mRoot, 'fremd.pas')));
  mSecond := NewWorkspace(TPath.Combine(mRoot, 'zwei'), 'zwei', '', 'o');
  FRegistry.Add(mSecond);
  Assert.AreSame(mSecond, FRegistry.WorkspaceOf(TPath.Combine(TPath.Combine(mRoot, 'zwei'), 'a.pas')));
  Assert.IsNull(FRegistry.Pick(TPath.Combine(mRoot, 'fremd.pas')));
end;

procedure TShellWorkspaceRegistryTests.PreferredWithoutChoiceIsTheFirst;
var
  mFirst: TCoreWorkspace;
begin
  Assert.IsNull(FRegistry.Preferred);
  mFirst := NewWorkspace('eins', 'eins', '', 'o');
  FRegistry.Add(mFirst);
  FRegistry.Add(NewWorkspace('zwei', 'zwei', '', 'o'));
  Assert.AreSame(mFirst, FRegistry.Preferred);
end;

procedure TShellWorkspaceRegistryTests.ExtractByOrigin;
var
  mRemoved, mRemaining: TArray<TCoreWorkspace>;
  mKept: TCoreWorkspace;
  mWorkspace: TCoreWorkspace;
begin
  FRegistry.Add(NewWorkspace('a', 'a', '', 'weg'));
  mKept := NewWorkspace('b', 'b', '', 'bleibt');
  FRegistry.Add(mKept);
  mRemoved := FRegistry.Extract('WEG', mRemaining);
  try
    Assert.AreEqual(1, Integer(Length(mRemoved)));
    Assert.AreEqual(1, Integer(Length(mRemaining)));
    Assert.AreSame(mKept, mRemaining[0]);
    Assert.AreEqual(1, Integer(FRegistry.Items.Count));
  finally
    for mWorkspace in mRemoved do
    begin
      FRegistry.FreeWhenUnused(mWorkspace);
    end;
  end;
end;

procedure TShellWorkspaceRegistryTests.HoldReleaseAndVisit;
var
  mWorkspace: TCoreWorkspace;
  mRemaining: TArray<TCoreWorkspace>;
begin
  mWorkspace := NewWorkspace('a', 'a', '', 'o');
  FRegistry.Add(mWorkspace);
  FRegistry.Add(NewWorkspace('b', 'b', '', 'p'));
  FRegistry.Visit(CountVisited);
  Assert.AreEqual(2, FVisited);
  System.TMonitor.Enter(FRegistry.Lock);
  try
    FRegistry.Hold(TArray<TCoreWorkspace>.Create(mWorkspace));
  finally
    System.TMonitor.Exit(FRegistry.Lock);
  end;
  FRegistry.Release(TArray<TCoreWorkspace>.Create(mWorkspace));
  Assert.AreEqual(1, Integer(Length(FRegistry.Extract('o', mRemaining))));
  FRegistry.FreeWhenUnused(mWorkspace);
  Assert.AreEqual(1, Integer(Length(mRemaining)));
end;

procedure TShellWorkspaceRegistryTests.IndexPendingUntilTheEndOfTheBuild;
var
  mFolder: string;
  mWorkspace: TCoreWorkspace;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Registry-' + Copy(TGUID.NewGuid.ToString, 2, 8));
  ForceDirectories(mFolder);
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'P.dproj'), cProjectText);
    TFile.WriteAllText(TPath.Combine(mFolder, 'P.dpr'), 'program P; begin end.');
    mWorkspace := NewWorkspace(mFolder, 'p', TPath.Combine(mFolder, 'P.dproj'), '');
    mWorkspace.Setup.CacheRoot := TPath.Combine(mFolder, 'cache');
    FRegistry.Add(mWorkspace);
    mWorkspace.Events.OnProjectReady :=
      procedure
      begin
        NoteStage('Projekt');
      end;
    mWorkspace.Events.OnIndexFinished :=
      procedure
      begin
        NoteStage('Ende');
        FIndexed := True;
      end;
    mWorkspace.Load;
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := FIndexed;
      end, 10000), 'Index fertig');
    Assert.AreEqual('Projekt False True;Ende False False;', FStages);
  finally
    FreeAndNil(FRegistry);
    TTestTempFolder.Remove(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellWorkspaceRegistryTests);

end.
