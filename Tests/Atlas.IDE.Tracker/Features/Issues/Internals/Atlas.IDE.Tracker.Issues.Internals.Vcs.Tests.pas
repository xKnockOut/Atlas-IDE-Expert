unit Atlas.IDE.Tracker.Issues.Internals.Vcs.Tests;

// Versionsverwaltung der Tracker-Steuerung (#3093): Ohne Dienst der Shell liefert TAtlasTrackerVcs eine leere
// Arbeitskopie (nie nil), startet nichts und kennt keinen Hauptzweig; mit Dienst gehen die Aufrufe dorthin.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVcsTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutServiceThereIsAnEmptyWorkingCopy;
    [Test]
    procedure WithoutServiceNothingRuns;
    [Test]
    procedure ServiceAnswersAndTimeoutIsAtLeastTheMinimum;
    /// <summary>Ungespeicherte Dateien zählen nur unter der Wurzel der Arbeitskopie; ohne Dienst keine (#4304).
    /// </summary>
    [Test]
    procedure UnsavedCountsOnlyInWorkingCopy;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Internals.Vcs,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport,
  Atlas.Tests.Files;

type
  TFakeVcsService = class(TInterfacedObject, IAtlasVcsService)
  public
    Runs: Integer;
    LastTimeoutMs: Cardinal;
    procedure Report(const AText: string);
    function Provider: TAtlasVcsProvider;
    function TimeoutMs: Cardinal;
    procedure Reload;
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    function Projects: TArray<TAtlasVcsProjectMapping>;
    function Run(const AWork, ADone: TProc): Boolean;
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    function CheckTool(AKind: TAtlasVcsKind; const APath: string; const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    function QueryProject(const AProjectFile, AGroupFile: string; const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
    function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
  end;

{ TFakeVcsService }

procedure TFakeVcsService.Report(const AText: string);
begin
end;

function TFakeVcsService.Provider: TAtlasVcsProvider;
begin
  Result := Default(TAtlasVcsProvider);
end;

function TFakeVcsService.TimeoutMs: Cardinal;
begin
  Result := 5000;
end;

procedure TFakeVcsService.Reload;
begin
end;

function TFakeVcsService.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  LastTimeoutMs := ATimeoutMs;
  Result := nil;
end;

function TFakeVcsService.MainBranchOf(const AProjectFile, AGroupFile: string): string;
begin
  Result := 'main';
end;

function TFakeVcsService.Projects: TArray<TAtlasVcsProjectMapping>;
begin
  Result := nil;
end;

function TFakeVcsService.Run(const AWork, ADone: TProc): Boolean;
begin
  Inc(Runs);
  Result := True;
end;

function TFakeVcsService.Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
begin
  Result := Default(TAtlasVcsToolLocation);
end;

function TFakeVcsService.CheckTool(AKind: TAtlasVcsKind; const APath: string;
  const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
begin
  Result := False;
end;

function TFakeVcsService.QueryProject(const AProjectFile, AGroupFile: string;
  const ADone: TProc<TAtlasVcsProjectState>): Boolean;
begin
  Result := False;
end;

function TFakeVcsService.CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
begin
  Result := False;
end;

function TFakeVcsService.ServerState(const AFolder: string): TAtlasVcsServerCheck;
begin
  Result := Default(TAtlasVcsServerCheck);
end;

function TFakeVcsService.OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
begin
  Result := False;
end;

/// <summary>Dienst als Feld der Shell; eigene Routine, damit nur AService eingefangen wird.</summary>
function ServiceOf(const AService: IAtlasVcsService): TFunc<IAtlasVcsService>;
begin
  Result :=
    function: IAtlasVcsService
    begin
      Result := AService;
    end;
end;

{ TAtlasTrackerVcsTests }

procedure TAtlasTrackerVcsTests.UnsavedCountsOnlyInWorkingCopy;
var
  mWindows: TAtlasTrackerWindows;
begin
  Assert.IsFalse(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).HasUnsaved(TTestData.Native('C:\Projekt')));
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create(TTestData.Native('C:\Projekt\Src\A.pas'));
    end;
  TTrackerTestEnvironment.Use(mWindows);
  Assert.IsTrue(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).HasUnsaved(TTestData.Native('C:\Projekt')));
  Assert.IsFalse(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).HasUnsaved(TTestData.Native('C:\Anderes')));
  Assert.IsFalse(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).HasUnsaved(''), 'keine Arbeitskopie');
end;

procedure TAtlasTrackerVcsTests.TearDown;
begin
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
end;

procedure TAtlasTrackerVcsTests.WithoutServiceThereIsAnEmptyWorkingCopy;
var
  mVcs: IAtlasVersionControl;
  mHead: TAtlasVcsHead;
begin
  Assert.IsNull(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).Service);
  Assert.IsNull(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).Dialogs);
  mVcs := TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).ForFolder('C:\Projekt');
  Assert.IsNotNull(mVcs, 'leere Arbeitskopie statt nil');
  Assert.IsTrue(mVcs.Head(mHead) <> TAtlasVcsOutcome.Ok);
  Assert.AreEqual('', TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).MainBranchOf('C:\Projekt\A.dproj', ''));
  Assert.AreEqual(Cardinal(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).cDefaultTimeoutMs),
    TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).TimeoutMs);
  mVcs := nil;
end;

procedure TAtlasTrackerVcsTests.WithoutServiceNothingRuns;
var
  mRan: Boolean;
begin
  mRan := False;
  Assert.IsFalse(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).Run(
    procedure
    begin
      mRan := True;
    end, nil));
  Assert.IsFalse(mRan);
end;

procedure TAtlasTrackerVcsTests.ServiceAnswersAndTimeoutIsAtLeastTheMinimum;
var
  mFake: TFakeVcsService;
  mService: IAtlasVcsService;
  mWindows: TAtlasTrackerWindows;
begin
  mFake := TFakeVcsService.Create;
  mService := mFake;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.Vcs := ServiceOf(mService);
  TTrackerTestEnvironment.Use(mWindows);
  Assert.AreEqual('main', TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).MainBranchOf('C:\Projekt\A.dproj',
    ''));
  Assert.IsNotNull(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).ForFolderAtLeast('C:\Projekt', 1000));
  Assert.AreEqual(Cardinal(5000), mFake.LastTimeoutMs);
  Assert.IsNotNull(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).ForFolderAtLeast('C:\Projekt', 60000));
  Assert.AreEqual(Cardinal(60000), mFake.LastTimeoutMs);
  Assert.IsTrue(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).Run(nil, nil));
  Assert.AreEqual(1, mFake.Runs);
  Assert.IsNotNull(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views).ForFolder('C:\Projekt'),
    'Dienst ohne Arbeitskopie: leere');
  mWindows := Default(TAtlasTrackerWindows);
  TTrackerTestEnvironment.Use(mWindows);
  mService := nil;
end;

end.
