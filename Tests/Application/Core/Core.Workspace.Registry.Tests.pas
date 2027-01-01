unit Core.Workspace.Registry.Tests;

// Register der Arbeitsbereiche: Aufnehmen und Herausnehmen nach Herkunft, Projekte der Gruppen, Ordner der
// Packages, Zuordnung einer Datei zum Ordner, Nutzer außerhalb der Sperre und leere Prüfprojekte.

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Core.Workspace,
  Core.Workspace.Registry;

type
  [TestFixture]
  TCoreWorkspaceRegistryTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FVisited: Integer;
    /// <summary>Stand des Registers bei den Ereignissen des Index.</summary>
    FStages: string;
    FIndexed: Boolean;
    function NewWorkspace(const ARoot, AName, AProjectFile, AOrigin: string): TCoreWorkspace;
    procedure CountVisited(const AWorkspaces: TArray<TCoreWorkspace>);
    /// <summary>True, wenn AWork in einem anderen Thread erst nach dem Lösen der Sperre fertig wird.</summary>
    function WaitsForLock(const AWork: TThreadProcedure): Boolean;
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
    /// <summary>Projekt und Einstellungen einer Datei kommen nur unter der Sperre heraus: Sonst entfernt die
    /// Nachrichtenschleife den Arbeitsbereich, während ein Anfrage-Thread ihn liest (#4514).</summary>
    [Test]
    procedure CopiesAreReadUnderTheLock;
    /// <summary>Projekt und Einstellungen gehören zum Ordner der Datei; PickProject nimmt sonst den einzigen.</summary>
    [Test]
    procedure CopiesOfTheWorkspaceOfAFile;
    /// <summary>Solange VisitHeld läuft, wartet das Freigeben eines entfernten Arbeitsbereichs; die Sperre ist dabei
    /// frei (#4514).</summary>
    [Test]
    procedure VisitHeldDelaysFreeing;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  System.IOUtils,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.Contract,
  Core.Workspace.State,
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

{ TCoreWorkspaceRegistryTests }

function TCoreWorkspaceRegistryTests.NewWorkspace(const ARoot, AName, AProjectFile,
  AOrigin: string): TCoreWorkspace;
begin
  Result := TCoreWorkspace.Create(ARoot, AName, TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories(nil)));
  Result.Setup.ProjectFile := AProjectFile;
  Result.Setup.Origin := AOrigin;
end;

procedure TCoreWorkspaceRegistryTests.CountVisited(const AWorkspaces: TArray<TCoreWorkspace>);
begin
  FVisited := Length(AWorkspaces);
end;

procedure TCoreWorkspaceRegistryTests.Setup;
var
  mServices: TCoreWorkspaceRegistryServices;
begin
  mServices := Default(TCoreWorkspaceRegistryServices);
  mServices.Logger := TLogger.Create;
  mServices.SelectedProject := NoSelection;
  mServices.ActiveProject := NoActive;
  mServices.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mServices);
  FVisited := 0;
  FStages := '';
  FIndexed := False;
end;

procedure TCoreWorkspaceRegistryTests.TearDown;
begin
  FreeAndNil(FRegistry);
  FStages := '';
end;

procedure TCoreWorkspaceRegistryTests.NoteStage(const AStage: string);
begin
  FStages := FStages + AStage + ' ' + BoolToStr(FRegistry.ProjectIndexPending, True) + ' ' +
    BoolToStr(FRegistry.IndexPending, True) + ';';
end;

procedure TCoreWorkspaceRegistryTests.EmptyRegistry;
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

procedure TCoreWorkspaceRegistryTests.GroupProjectsAndPackageFolders;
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

procedure TCoreWorkspaceRegistryTests.WorkspaceOfFolder;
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

procedure TCoreWorkspaceRegistryTests.PreferredWithoutChoiceIsTheFirst;
var
  mFirst: TCoreWorkspace;
begin
  Assert.IsNull(FRegistry.Preferred);
  mFirst := NewWorkspace('eins', 'eins', '', 'o');
  FRegistry.Add(mFirst);
  FRegistry.Add(NewWorkspace('zwei', 'zwei', '', 'o'));
  Assert.AreSame(mFirst, FRegistry.Preferred);
end;

procedure TCoreWorkspaceRegistryTests.ExtractByOrigin;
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

procedure TCoreWorkspaceRegistryTests.HoldReleaseAndVisit;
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

procedure TCoreWorkspaceRegistryTests.IndexPendingUntilTheEndOfTheBuild;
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

function TCoreWorkspaceRegistryTests.WaitsForLock(const AWork: TThreadProcedure): Boolean;
var
  mWork: TThreadProcedure;
  mThread: TThread;
  mStarted, mDone: TEvent;
begin
  mWork := AWork;
  mStarted := nil;
  mDone := nil;
  mThread := nil;
  try
    mStarted := TEvent.Create(nil, True, False, '');
    mDone := TEvent.Create(nil, True, False, '');
    mThread := TThread.CreateAnonymousThread(
      procedure
      begin
        mStarted.SetEvent;
        mWork();
        mDone.SetEvent;
      end);
    mThread.FreeOnTerminate := False;
    System.TMonitor.Enter(FRegistry.Lock);
    try
      mThread.Start;
      Assert.AreEqual(Ord(wrSignaled), Ord(mStarted.WaitFor(10000)), 'Thread läuft');
      Result := mDone.WaitFor(200) = wrTimeout;
    finally
      System.TMonitor.Exit(FRegistry.Lock);
    end;
    Assert.AreEqual(Ord(wrSignaled), Ord(mDone.WaitFor(10000)), 'ohne Sperre fertig');
  finally
    mThread.Free;
    mDone.Free;
    mStarted.Free;
  end;
end;

procedure TCoreWorkspaceRegistryTests.CopiesAreReadUnderTheLock;
begin
  FRegistry.Add(NewWorkspace('eins', 'eins', '', 'o'));
  Assert.IsTrue(WaitsForLock(
    procedure
    var
      mProject: TProjectInfo;
    begin
      FRegistry.ProjectOf('a.pas', mProject);
    end), 'ProjectOf');
  Assert.IsTrue(WaitsForLock(
    procedure
    var
      mProject: TProjectInfo;
    begin
      FRegistry.PickProject('a.pas', mProject);
    end), 'PickProject');
  Assert.IsTrue(WaitsForLock(
    procedure
    var
      mSettings: TServerSettings;
    begin
      FRegistry.SettingsOf('a.pas', mSettings);
    end), 'SettingsOf');
end;

procedure TCoreWorkspaceRegistryTests.CopiesOfTheWorkspaceOfAFile;
var
  mWorkspace: TCoreWorkspace;
  mRoot, mInside, mOutside: string;
  mInfo, mProject: TProjectInfo;
  mSettings: TServerSettings;
begin
  mRoot := TPath.Combine(TPath.GetTempPath, 'atlas-registry');
  mInside := TPath.Combine(TPath.Combine(mRoot, 'eins'), 'a.pas');
  mOutside := TPath.Combine(mRoot, 'fremd.pas');
  Assert.IsFalse(FRegistry.PickProject(mInside, mProject), 'ohne Arbeitsbereich');
  Assert.IsFalse(FRegistry.SettingsOf(mInside, mSettings), 'ohne Arbeitsbereich');
  mWorkspace := NewWorkspace(TPath.Combine(mRoot, 'eins'), 'eins', '', 'o');
  FRegistry.Add(mWorkspace);
  Assert.IsFalse(FRegistry.ProjectOf(mInside, mProject), 'noch nicht geladen');
  mInfo := Default(TProjectInfo);
  mInfo.FileName := TPath.Combine(mRoot, 'P.dproj');
  mWorkspace.State.SetProject(mInfo, Default(TCoreInstallInfo));
  Assert.IsTrue(FRegistry.ProjectOf(mInside, mProject));
  Assert.AreEqual(mInfo.FileName, mProject.FileName);
  Assert.IsTrue(FRegistry.SettingsOf(mInside, mSettings));
  Assert.IsFalse(FRegistry.ProjectOf(mOutside, mProject), 'gehört zu keinem Ordner');
  Assert.IsFalse(FRegistry.SettingsOf(mOutside, mSettings), 'gehört zu keinem Ordner');
  Assert.IsTrue(FRegistry.PickProject(mOutside, mProject), 'der einzige');
end;

procedure TCoreWorkspaceRegistryTests.VisitHeldDelaysFreeing;
var
  mRemaining: TArray<TCoreWorkspace>;
  mRemoved: TCoreWorkspace;
  mFreed: TEvent;
  mThread: TThread;
begin
  FRegistry.Add(NewWorkspace('a', 'a', '', 'o'));
  mThread := nil;
  mFreed := TEvent.Create(nil, True, False, '');
  try
    FRegistry.VisitHeld(
      procedure(const AWorkspaces: TArray<TCoreWorkspace>)
      begin
        Assert.AreEqual(1, Integer(Length(AWorkspaces)));
        mRemoved := FRegistry.Extract('o', mRemaining)[0];
        mThread := TThread.CreateAnonymousThread(
          procedure
          begin
            FRegistry.FreeWhenUnused(mRemoved);
            mFreed.SetEvent;
          end);
        mThread.FreeOnTerminate := False;
        mThread.Start;
        Assert.AreEqual(Ord(wrTimeout), Ord(mFreed.WaitFor(200)), 'freigegeben, während der Besucher noch liest');
      end);
    Assert.AreEqual(Ord(wrSignaled), Ord(mFreed.WaitFor(10000)), 'danach freigegeben');
  finally
    mThread.Free;
    mFreed.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreWorkspaceRegistryTests);

end.
