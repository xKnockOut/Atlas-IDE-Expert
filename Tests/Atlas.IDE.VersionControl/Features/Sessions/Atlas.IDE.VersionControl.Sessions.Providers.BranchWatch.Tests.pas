unit Atlas.IDE.VersionControl.Sessions.Providers.BranchWatch.Tests;

// Beobachtung des Branchs für die Arbeitssitzung (#513): eine Frage je Takt, Wechsel und losgelöster HEAD, ohne
// Arbeitskopie, andere Projektgruppe, Antwort nach der Freigabe. Die Versionsverwaltung ist eine Attrappe.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Sessions.Contract.BranchWatch;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionWatchTests = class
  private
    FWatch: IAtlasBranchSessionWatch;
    FVcs: TObject;
    FVcsRef: IAtlasVersionControl;
    FGroup: string;
    FLog: string;
    FFolder: string;
    FRefuse: Boolean;
    FWork: TProc;
    FDone: TProc;
    /// <summary>Hintergrundauftrag ausführen und seine Antwort zustellen; ohne Auftrag nichts.</summary>
    procedure Answer;
    /// <summary>Die Arbeitskopie steht auf ABranch; '' heißt losgelöster HEAD.</summary>
    procedure CheckOut(const ABranch: string);
    /// <summary>Protokoll der Aufrufe seit dem letzten Mal.</summary>
    function TakeLog: string;
    /// <summary>Zugänge auf die Felder des Tests.</summary>
    function Services: TAtlasBranchWatchServices;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Der erste Takt nimmt den Stand auf, fragt und meldet den Branch.</summary>
    [Test]
    procedure FirstTickFindsTheBranch;
    /// <summary>Solange die Antwort aussteht, ruht der Takt.</summary>
    [Test]
    procedure NoSecondQuestionWhileOneIsOpen;
    /// <summary>Ein Wechsel kommt mit dem nächsten Takt an.</summary>
    [Test]
    procedure SwitchArrivesWithTheNextTick;
    /// <summary>Losgelöster HEAD: Arbeitskopie ja, Branch nein.</summary>
    [Test]
    procedure DetachedHeadHasNoBranch;
    /// <summary>Ohne Arbeitskopie einmal melden, danach weder aufnehmen noch fragen.</summary>
    [Test]
    procedure WithoutWorkingCopyItRests;
    /// <summary>Solange der Dienst fehlt, sucht jeder Takt erneut.</summary>
    [Test]
    procedure MissingServiceIsAskedAgain;
    /// <summary>Ohne Projekt nur aufnehmen lassen, dass keines da ist.</summary>
    [Test]
    procedure WithoutProjectNothingIsAsked;
    /// <summary>Eine andere Projektgruppe hat ihre eigene Arbeitskopie.</summary>
    [Test]
    procedure AnotherGroupIsExaminedAnew;
    /// <summary>Antwortet git nicht, erfährt der Ablauf nichts.</summary>
    [Test]
    procedure SilentToolReportsNothing;
    /// <summary>Auch später: Ohne Antwort ist der Branch ungewiss, der alte zählt nicht als bestätigt.</summary>
    [Test]
    procedure LaterSilenceReportsNothing;
    /// <summary>Startet der Hintergrundlauf nicht, fragt der nächste Takt wieder.</summary>
    [Test]
    procedure RefusedRunIsRepeated;
    /// <summary>SVN: Branches in einem Ordner heißen gekürzt gleich; ihre Sitzungen trennt der ganze Pfad.</summary>
    [Test]
    procedure NestedSvnBranchesAreDifferent;
    /// <summary>Auch zwischen ihnen wartet die Beobachtung auf das Ende von svn switch.</summary>
    [Test]
    procedure LockedNestedSvnBranchIsNotReported;
    /// <summary>Nach der Freigabe erreicht die Antwort niemanden.</summary>
    [Test]
    procedure AnswerAfterFreeIsDropped;
    /// <summary>svn switch läuft noch: weder den neuen noch den alten Branch melden, danach den neuen.</summary>
    [Test]
    procedure LockedWorkingCopyIsNotReported;
    /// <summary>Antwortet svn auf die Frage nach der Sperre nicht, gilt der neue Branch als ungewiss.</summary>
    [Test]
    procedure UnknownLockIsAskedAgain;
    /// <summary>Auf demselben Branch (svn update) stört die Sperre nicht und kostet keine Frage.</summary>
    [Test]
    procedure LockOnTheSameBranchIsNoSwitch;
    /// <summary>Nach dem Eintragen von git.exe findet der nächste Takt die Arbeitskopie.</summary>
    [Test]
    procedure ProviderSwitchedOnIsNoticed;
    /// <summary>Nach dem Ausschalten der Versionsverwaltung fragt nichts mehr.</summary>
    [Test]
    procedure ProviderSwitchedOffStopsAsking;
  end;

implementation

uses
  System.StrUtils,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.VersionControl.Sessions.Providers.BranchWatch,
  Atlas.Tests.Files;

type
  /// <summary>Arbeitskopie, deren Branch der Test setzt.</summary>
  TSwitchingVcs = class(TAtlasNullVersionControl, IAtlasVersionControl, IAtlasVcsSvnLock)
  private
    FBranch: string;
    FLocked: Boolean;
    FLockUnknown: Boolean;
    FLockAsked: Integer;
    FPath: string;
    FMarker: Integer;
    FSilent: Boolean;
  public
    function Kind: TAtlasVcsKind;
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    function ChangeMarker: string;
    function Locked(out ALocked: Boolean): TAtlasVcsOutcome;
  end;

{ TSwitchingVcs }

function TSwitchingVcs.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Git;
end;

function TSwitchingVcs.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  AHead := TAtlasVcsHead.Empty;
  Result := TAtlasVcsOutcome.Failed;
  if not FSilent then
  begin
    AHead.Branch := FBranch;
    AHead.Path := FPath;
    AHead.Revision := 'c0ffee';
    AHead.Detached := FBranch = '';
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

function TSwitchingVcs.ChangeMarker: string;
begin
  Result := IntToStr(FMarker);
end;

function TSwitchingVcs.Locked(out ALocked: Boolean): TAtlasVcsOutcome;
begin
  Inc(FLockAsked);
  ALocked := FLocked;
  Result := TAtlasVcsOutcome.Ok;
  if FLockUnknown then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

/// <summary>Projektgruppe, die der Test geöffnet hat.</summary>
function ShopGroup: string;
begin
  Result := TTestData.Native('C:\work\shop\Shop.groupproj');
end;

/// <summary>Projektgruppe einer anderen Arbeitskopie.</summary>
function TillGroup: string;
begin
  Result := TTestData.Native('C:\work\till\Till.groupproj');
end;

{ TAtlasBranchSessionWatchTests }

procedure TAtlasBranchSessionWatchTests.SetUp;
begin
  FVcs := TSwitchingVcs.Create;
  FVcsRef := TSwitchingVcs(FVcs);
  FGroup := ShopGroup;
  FLog := '';
  FFolder := '';
  FRefuse := False;
  CheckOut('main');
  FWatch := TAtlasBranchSessionWatch.Create(Services);
end;

procedure TAtlasBranchSessionWatchTests.TearDown;
begin
  FWatch := nil;
  FWork := nil;
  FDone := nil;
  FVcsRef := nil;
  FGroup := '';
  FLog := '';
  FFolder := '';
end;

function TAtlasBranchSessionWatchTests.Services: TAtlasBranchWatchServices;
begin
  Result.Group :=
    function: string
    begin
      Result := FGroup;
    end;
  Result.VcsFor :=
    function(AFolder: string): IAtlasVersionControl
    begin
      FFolder := AFolder;
      Result := FVcsRef;
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := not FRefuse;
      if Result then
      begin
        FWork := AWork;
        FDone := ADone;
      end;
    end;
  Result.Look :=
    procedure(AGroup: string)
    begin
      FLog := FLog + 'Look ' + ExtractFileName(AGroup) + ';';
    end;
  Result.Found :=
    procedure(const AGroup: string; AHasRepository: Boolean; const ABranch: string)
    begin
      FLog := FLog + IfThen(AHasRepository, 'Found ', 'None ') + ExtractFileName(AGroup) + ' ' + ABranch + ';';
    end;
end;

procedure TAtlasBranchSessionWatchTests.Answer;
var
  mWork, mDone: TProc;
begin
  mWork := FWork;
  mDone := FDone;
  FWork := nil;
  FDone := nil;
  if Assigned(mWork) then
  begin
    mWork();
    mDone();
  end;
end;

procedure TAtlasBranchSessionWatchTests.CheckOut(const ABranch: string);
begin
  TSwitchingVcs(FVcs).FBranch := ABranch;
  Inc(TSwitchingVcs(FVcs).FMarker);
end;

function TAtlasBranchSessionWatchTests.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

procedure TAtlasBranchSessionWatchTests.FirstTickFindsTheBranch;
begin
  FWatch.Tick;
  Assert.AreEqual('Look Shop.groupproj;', TakeLog, 'Stand vor der Frage');
  Answer;
  Assert.AreEqual('Found Shop.groupproj main;', TakeLog);
  Assert.AreEqual(ExtractFileDir(ShopGroup), FFolder, 'Ordner der Projektgruppe');
end;

procedure TAtlasBranchSessionWatchTests.NoSecondQuestionWhileOneIsOpen;
begin
  FWatch.Tick;
  FWatch.Tick;
  Assert.AreEqual('Look Shop.groupproj;', TakeLog);
  Answer;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Found Shop.groupproj main;Look Shop.groupproj;Found Shop.groupproj main;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.SwitchArrivesWithTheNextTick;
begin
  FWatch.Tick;
  Answer;
  TakeLog;
  CheckOut('feature/7');
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj feature/7;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.DetachedHeadHasNoBranch;
begin
  CheckOut('');
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj ;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.WithoutWorkingCopyItRests;
begin
  FVcsRef := TAtlasNullVersionControl.Create;
  FWatch.Tick;
  Assert.IsFalse(Assigned(FWork), 'keine Frage im Hintergrund');
  Assert.AreEqual('Look Shop.groupproj;None Shop.groupproj ;', TakeLog);
  FWatch.Tick;
  Assert.AreEqual('', TakeLog, 'ruht');
end;

procedure TAtlasBranchSessionWatchTests.MissingServiceIsAskedAgain;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := FVcsRef;
  FVcsRef := nil;
  FWatch.Tick;
  Assert.IsFalse(Assigned(FWork));
  FVcsRef := mVcs;
  FWatch.Tick;
  Answer;
  Assert.EndsWith('Found Shop.groupproj main;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.WithoutProjectNothingIsAsked;
begin
  FWatch.Tick;
  Answer;
  TakeLog;
  FGroup := '';
  FWatch.Tick;
  Assert.IsFalse(Assigned(FWork));
  Assert.AreEqual('Look ;', TakeLog, 'der Ablauf erfährt, dass das Projekt zu ist');
  FWatch.Tick;
  Assert.AreEqual('', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.AnotherGroupIsExaminedAnew;
begin
  FWatch.Tick;
  Answer;
  TakeLog;
  FGroup := TillGroup;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Till.groupproj;Found Till.groupproj main;', TakeLog);
  Assert.AreEqual(ExtractFileDir(TillGroup), FFolder);
end;

procedure TAtlasBranchSessionWatchTests.SilentToolReportsNothing;
begin
  TSwitchingVcs(FVcs).FSilent := True;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;', TakeLog);
  TSwitchingVcs(FVcs).FSilent := False;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj main;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.LaterSilenceReportsNothing;
begin
  FWatch.Tick;
  Answer;
  TakeLog;
  CheckOut('feature/7');
  TSwitchingVcs(FVcs).FSilent := True;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;', TakeLog);
  TSwitchingVcs(FVcs).FSilent := False;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj feature/7;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.NestedSvnBranchesAreDifferent;
begin
  TSwitchingVcs(FVcs).FPath := 'Kasse/branches/features/x';
  CheckOut('branches/features');
  FWatch.Tick;
  Answer;
  TSwitchingVcs(FVcs).FPath := 'Kasse/branches/features/%C3%BC';
  CheckOut('branches/features');
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj Kasse/branches/features/x;' +
    'Look Shop.groupproj;Found Shop.groupproj Kasse/branches/features/ü;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.LockedNestedSvnBranchIsNotReported;
begin
  TSwitchingVcs(FVcs).FPath := 'Kasse/branches/features/x';
  CheckOut('branches/features');
  FWatch.Tick;
  Answer;
  TakeLog;
  TSwitchingVcs(FVcs).FPath := 'Kasse/branches/features/y';
  CheckOut('branches/features');
  TSwitchingVcs(FVcs).FLocked := True;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;', TakeLog, 'svn switch läuft noch');
  TSwitchingVcs(FVcs).FLocked := False;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj Kasse/branches/features/y;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.RefusedRunIsRepeated;
begin
  FRefuse := True;
  FWatch.Tick;
  FRefuse := False;
  TakeLog;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj main;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.AnswerAfterFreeIsDropped;
begin
  FWatch.Tick;
  TakeLog;
  FWatch := nil;
  Answer;
  Assert.AreEqual('', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.LockedWorkingCopyIsNotReported;
begin
  FWatch.Tick;
  Answer;
  TakeLog;
  CheckOut('branches/x');
  TSwitchingVcs(FVcs).FLocked := True;
  FWatch.Tick;
  Answer;
  // Die Marke bleibt über mehrere Takte gleich, während eine große Datei kommt.
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Look Shop.groupproj;', TakeLog);
  TSwitchingVcs(FVcs).FLocked := False;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj branches/x;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.UnknownLockIsAskedAgain;
begin
  TSwitchingVcs(FVcs).FLockUnknown := True;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;', TakeLog);
  TSwitchingVcs(FVcs).FLockUnknown := False;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj main;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.LockOnTheSameBranchIsNoSwitch;
begin
  FWatch.Tick;
  Answer;
  TakeLog;
  TSwitchingVcs(FVcs).FLocked := True;
  CheckOut('main');
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj main;', TakeLog);
  Assert.AreEqual(1, TSwitchingVcs(FVcs).FLockAsked, 'nur beim ersten Mal');
end;

procedure TAtlasBranchSessionWatchTests.ProviderSwitchedOnIsNoticed;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := FVcsRef;
  FVcsRef := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.ToolMissing);
  FWatch.Tick;
  TakeLog;
  FVcsRef := mVcs;
  FWatch.Reset;
  FWatch.Tick;
  Answer;
  Assert.AreEqual('Look Shop.groupproj;Found Shop.groupproj main;', TakeLog);
end;

procedure TAtlasBranchSessionWatchTests.ProviderSwitchedOffStopsAsking;
begin
  FWatch.Tick;
  Answer;
  TakeLog;
  FVcsRef := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Disabled);
  FWatch.Reset;
  FWatch.Tick;
  Assert.IsFalse(Assigned(FWork), 'keine Frage im Hintergrund');
  FWatch.Tick;
  Assert.AreEqual('Look Shop.groupproj;None Shop.groupproj ;', TakeLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionWatchTests);

end.
