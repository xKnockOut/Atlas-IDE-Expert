unit Atlas.IDE.Base.Core.VersionControl.Tests;

// Zugang zur Versionsverwaltung (#1891): Ohne Modul antwortet TAtlasIdeVcs mit
// dem Null-Objekt (keine Arbeitskopie, nichts im Hintergrund, keine Dialoge);
// nach Provide gehen die Aufrufe an die Dienste des Moduls, nach dem Lösen wieder an
// das Null-Objekt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  TAtlasIdeVcsAccessTests = class
  private
    /// <summary>Anmeldung des Dienstes im laufenden Test; nil ohne.</summary>
    FBound: IAtlasRegistration;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutModuleThereIsNoWorkingCopy;
    [Test]
    procedure WithoutModuleNothingRunsInBackground;
    [Test]
    procedure WithoutModuleDialogsAskNothing;
    [Test]
    procedure BoundServiceAnswersUntilRevoked;
    [Test]
    procedure AtLeastKeepsTheLargerTimeout;
    /// <summary>Ohne Modul: Standard-Zeitlimit, keine Projekte, keine Prüfung im Hintergrund (ADone läuft nie),
    /// leerer Serverzustand, kein Anmeldefenster; Locate sucht das Programm selbst.</summary>
    [Test]
    procedure WithoutModuleEveryQueryAnswersEmpty;
    /// <summary>Ohne Modul öffnen die Dialoge nichts und rufen ADone nicht; Optionen sind die Vorgaben.</summary>
    [Test]
    procedure WithoutModuleDialogsOfferNothing;
    /// <summary>Mit Bind geht jeder Aufruf mit seinen Argumenten an den Dienst des Moduls.</summary>
    [Test]
    procedure BoundServiceReceivesEveryCall;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.IDE.VersionControl.Framework.Projects.Mappings,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Core.VersionControl;

type
  /// <summary>Dienst eines gedachten Moduls: zählt Aufrufe, Hauptbranch „main“, Zeitlimit 5 s.</summary>
  TFakeVcsService = class(TAtlasNullVcsService, IAtlasVcsService)
  public
    Runs: Integer;
    function TimeoutMs: Cardinal;
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    function Run(const AWork, ADone: TProc): Boolean;
  end;

  /// <summary>Dienst, der jeden Aufruf mit seinen Argumenten protokolliert und eigene Werte liefert.</summary>
  TRecordingVcsService = class(TAtlasNullVcsService, IAtlasVcsService)
  private
    procedure Add(const AEntry: string);
  public
    Log: string;
    procedure Report(const AText: string);
    function Provider: TAtlasVcsProvider;
    procedure Reload;
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    function Projects: TArray<TAtlasVcsProjectMapping>;
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    function CheckTool(AKind: TAtlasVcsKind; const APath: string; const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    function QueryProject(const AProjectFile, AGroupFile: string; const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
    function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
  end;

{ TRecordingVcsService }

procedure TRecordingVcsService.Add(const AEntry: string);
begin
  Log := Log + AEntry + ';';
end;

procedure TRecordingVcsService.Report(const AText: string);
begin
  Add('report:' + AText);
end;

function TRecordingVcsService.Provider: TAtlasVcsProvider;
begin
  Result := TAtlasVcsProvider.Svn;
end;

procedure TRecordingVcsService.Reload;
begin
  Add('reload');
end;

function TRecordingVcsService.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Add('folder:' + AFolder + ':' + UIntToStr(ATimeoutMs));
  Result := inherited ForFolder(AFolder, ATimeoutMs);
end;

function TRecordingVcsService.Projects: TArray<TAtlasVcsProjectMapping>;
begin
  SetLength(Result, 1);
  Result[0] := Default(TAtlasVcsProjectMapping);
  Result[0].Match := 'A.dproj';
end;

function TRecordingVcsService.Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
begin
  Add('locate:' + APath);
  Result := TAtlasVcsToolLocation.Empty;
  Result.Executable := 'svn-bin';
end;

function TRecordingVcsService.CheckTool(AKind: TAtlasVcsKind; const APath: string;
  const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
begin
  Add('tool:' + APath);
  Result := True;
end;

function TRecordingVcsService.QueryProject(const AProjectFile, AGroupFile: string;
  const ADone: TProc<TAtlasVcsProjectState>): Boolean;
begin
  Add('query:' + AProjectFile + ':' + AGroupFile);
  Result := True;
end;

function TRecordingVcsService.CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
begin
  Add('server:' + AFolder);
  Result := True;
end;

function TRecordingVcsService.ServerState(const AFolder: string): TAtlasVcsServerCheck;
begin
  Result := Default(TAtlasVcsServerCheck);
  Result.Root := AFolder;
end;

function TRecordingVcsService.OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
begin
  Add('login:' + ACheck.Root);
  Result := True;
end;

{ TFakeVcsService }

function TFakeVcsService.TimeoutMs: Cardinal;
begin
  Result := 5000;
end;

function TFakeVcsService.MainBranchOf(const AProjectFile, AGroupFile: string): string;
begin
  Result := 'main';
end;

function TFakeVcsService.Run(const AWork, ADone: TProc): Boolean;
begin
  Inc(Runs);
  Result := True;
end;

{ TAtlasIdeVcsAccessTests }

procedure TAtlasIdeVcsAccessTests.TearDown;
begin
  if FBound <> nil then
  begin
    FBound.Revoke;
  end;
  FBound := nil;
end;

procedure TAtlasIdeVcsAccessTests.WithoutModuleThereIsNoWorkingCopy;
var
  mVcs: IAtlasVersionControl;
  mHead: TAtlasVcsHead;
begin
  Assert.IsFalse(TAtlasIdeVcs.Available);
  mVcs := TAtlasIdeVcs.ForFolder('C:\Projekt');
  Assert.IsNotNull(mVcs, 'Null-Objekt statt nil');
  Assert.AreNotEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mVcs.Head(mHead));
  Assert.AreEqual('', TAtlasIdeVcs.MainBranchOf('C:\Projekt\A.dproj', ''));
  Assert.AreEqual<TAtlasVcsProvider>(TAtlasVcsProvider.Off, TAtlasIdeVcs.Provider);
end;

procedure TAtlasIdeVcsAccessTests.WithoutModuleNothingRunsInBackground;
var
  mRan: Boolean;
begin
  mRan := False;
  Assert.IsFalse(TAtlasIdeVcs.Run(
    procedure
    begin
      mRan := True;
    end, nil));
  Assert.IsFalse(mRan);
end;

procedure TAtlasIdeVcsAccessTests.WithoutModuleDialogsAskNothing;
var
  mRequest: TAtlasVcsBranchRequest;
  mNeverAsk, mStash: Boolean;
  mAsk: TAtlasVcsBranchAsk;
begin
  mAsk.Folder := 'C:\Projekt';
  mAsk.Facts := TAtlasVcsBranchFacts.Empty;
  mAsk.Name := 'feature/1';
  mAsk.Message := '';
  mAsk.Key := '1';
  mAsk.Svn := TAtlasVcsSvnBranchOptions.Default;
  mAsk.OfferNeverAsk := True;
  Assert.IsFalse(TAtlasIdeVcs.Dialogs.AskBranch(mAsk, mRequest, mNeverAsk));
  Assert.IsFalse(mNeverAsk);
  Assert.IsFalse(TAtlasIdeVcs.Dialogs.AskUncommitted(3, 'feature/1', mStash));
  Assert.AreEqual('', TAtlasIdeVcs.Dialogs.WorktreeProject('A.dproj', 'C:\', 'C:\B'));
end;

procedure TAtlasIdeVcsAccessTests.BoundServiceAnswersUntilRevoked;
var
  mFake: TFakeVcsService;
  mService: IAtlasVcsService;
begin
  mFake := TFakeVcsService.Create;
  mService := mFake;
  FBound := TAtlasIdeVcs.Provide(nil, mService, nil);
  Assert.IsTrue(TAtlasIdeVcs.Available);
  Assert.AreEqual('main', TAtlasIdeVcs.MainBranchOf('A.dproj', ''));
  Assert.IsTrue(TAtlasIdeVcs.Run(nil, nil));
  Assert.AreEqual(1, mFake.Runs);
  // Ohne Dialoge des Moduls antworten die Dialoge des Null-Objekts.
  Assert.AreEqual('', TAtlasIdeVcs.Dialogs.FailureText(TAtlasVcsKind.Git, nil, Default(TAtlasVcsBranchRun)));
  FBound.Revoke;
  Assert.IsFalse(TAtlasIdeVcs.Available);
  Assert.AreEqual('', TAtlasIdeVcs.MainBranchOf('A.dproj', ''));
  Assert.IsFalse(TAtlasIdeVcs.Run(nil, nil));
  Assert.AreEqual(1, mFake.Runs, 'nach dem Lösen erreicht nichts mehr das Modul');
end;

procedure TAtlasIdeVcsAccessTests.AtLeastKeepsTheLargerTimeout;
begin
  Assert.AreEqual(Cardinal(TAtlasIdeVcs.cDefaultTimeoutMs), TAtlasIdeVcs.AtLeast(1000));
  Assert.AreEqual(Cardinal(90000), TAtlasIdeVcs.AtLeast(90000));
end;

procedure TAtlasIdeVcsAccessTests.WithoutModuleEveryQueryAnswersEmpty;
var
  mDone: Boolean;
  mHead: TAtlasVcsHead;
begin
  mDone := False;
  TAtlasIdeVcs.Report('nichts');
  TAtlasIdeVcs.Reload;
  Assert.AreEqual(Cardinal(TAtlasIdeVcs.cDefaultTimeoutMs), TAtlasIdeVcs.TimeoutMs);
  Assert.AreEqual(0, Integer(Length(TAtlasIdeVcs.Projects)));
  Assert.AreNotEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, TAtlasIdeVcs.ForFolder('Projekt', 1000).Head(mHead));
  Assert.AreEqual(TAtlasVcsTools.Probe(TAtlasVcsKind.Git, 'fehlt-3990').Executable,
    TAtlasIdeVcs.Locate(TAtlasVcsKind.Git, 'fehlt-3990').Executable, 'sucht wie TAtlasVcsTools');
  Assert.IsFalse(TAtlasIdeVcs.CheckTool(TAtlasVcsKind.Git, '',
    procedure(ACheck: TAtlasVcsToolCheck)
    begin
      mDone := True;
    end));
  Assert.IsFalse(TAtlasIdeVcs.QueryProject('A.dproj', '',
    procedure(AState: TAtlasVcsProjectState)
    begin
      mDone := True;
    end));
  Assert.IsFalse(TAtlasIdeVcs.CheckServer('Projekt',
    procedure(ACheck: TAtlasVcsServerCheck)
    begin
      mDone := True;
    end));
  Assert.IsFalse(mDone, 'ohne Modul kein Rückruf');
  Assert.AreEqual('', TAtlasIdeVcs.ServerState('Projekt').Root);
  Assert.IsFalse(TAtlasIdeVcs.OpenServerLogin(Default(TAtlasVcsServerCheck),
    procedure
    begin
      mDone := True;
    end));
  Assert.IsFalse(mDone);
end;

procedure TAtlasIdeVcsAccessTests.WithoutModuleDialogsOfferNothing;
var
  mDone: Boolean;
  mFallback: TAtlasVcsBranchRequest;
  mDialogs: IAtlasVcsDialogs;
begin
  mDone := False;
  mDialogs := TAtlasIdeVcs.Dialogs;
  mDialogs.CreateBranchFor('A.dproj',
    procedure
    begin
      mDone := True;
    end);
  mDialogs.ShowWorkingCopies('A.dproj',
    procedure
    begin
      mDone := True;
    end);
  Assert.IsFalse(mDone, 'kein Dialog, kein Rückruf');
  Assert.AreEqual(TAtlasVcsSvnBranchOptions.Default.Location, mDialogs.SvnOptions('A.dproj').Location);
  Assert.IsFalse(mDialogs.GitOptions.PushNow);
  Assert.AreEqual('', mDialogs.ServerState(TAtlasVcsOutcome.LoginNeeded));
  Assert.IsFalse(mDialogs.AskLocal(TAtlasVcsBranchFacts.Empty, Default(TAtlasVcsBranchRequest), nil,
    Default(TAtlasVcsBranchRun), mFallback));
  Assert.IsFalse(mDialogs.OfferWorktree('feature/1', 'A', 'B'));
  Assert.IsFalse(Assigned(mDialogs.Progress(TAtlasVcsKind.Git)));
  mDialogs.OfferOpen('A.dproj', 'A', 'B');
  mDialogs.StopAsking;
  mDialogs.RebuildIndex;
end;

procedure TAtlasIdeVcsAccessTests.BoundServiceReceivesEveryCall;
var
  mFake: TRecordingVcsService;
  mService: IAtlasVcsService;
  mCheck: TAtlasVcsServerCheck;
begin
  mFake := TRecordingVcsService.Create;
  mService := mFake;
  FBound := TAtlasIdeVcs.Provide(nil, mService, nil);
  TAtlasIdeVcs.Report('x');
  TAtlasIdeVcs.Reload;
  Assert.AreEqual<TAtlasVcsProvider>(TAtlasVcsProvider.Svn, TAtlasIdeVcs.Provider);
  TAtlasIdeVcs.ForFolder('P');
  TAtlasIdeVcs.ForFolder('Q', 7);
  Assert.AreEqual('A.dproj', TAtlasIdeVcs.Projects[0].Match);
  Assert.AreEqual('svn-bin', TAtlasIdeVcs.Locate(TAtlasVcsKind.Svn, 'L').Executable);
  Assert.IsTrue(TAtlasIdeVcs.CheckTool(TAtlasVcsKind.Svn, 'T', nil));
  Assert.IsTrue(TAtlasIdeVcs.QueryProject('A.dproj', 'G.groupproj', nil));
  Assert.IsTrue(TAtlasIdeVcs.CheckServer('S', nil));
  mCheck := TAtlasIdeVcs.ServerState('R');
  Assert.AreEqual('R', mCheck.Root);
  Assert.IsTrue(TAtlasIdeVcs.OpenServerLogin(mCheck, nil));
  Assert.AreEqual('report:x;reload;folder:P:0;folder:Q:7;locate:L;tool:T;query:A.dproj:G.groupproj;server:S;login:R;',
    mFake.Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeVcsAccessTests);

end.
