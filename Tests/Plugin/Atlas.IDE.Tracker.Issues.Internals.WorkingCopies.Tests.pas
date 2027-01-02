/// <summary>Tests zum Zwischenspeicher der Branches je Arbeitskopie (TAtlasIdeTrackerWorkingCopies.CreateHeads).
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.WorkingCopies.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Internals.WorkingCopies,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Null;

type
  /// <summary>Arbeitskopie auf einem festen Branch.</summary>
  TFixedBranchVcs = class(TAtlasNullVersionControl, IAtlasVersionControl)
  strict private
    /// <summary>Der Branch.</summary>
    FBranch: string;
  public
    /// <summary>Steht auf ABranch.</summary>
    constructor Create(const ABranch: string);
    /// <inheritdoc/>
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
  end;

  /// <summary>Dienst, dessen Abfragen erst auf Zuruf fertig werden.</summary>
  TSlowVcsService = class(TAtlasNullVcsService, IAtlasVcsService)
  strict private
    /// <summary>Ende jeder Abfrage, in der Reihenfolge des Starts.</summary>
    FDone: TArray<TProc>;
  public
    /// <summary>Branch, den die nächste Abfrage liest.</summary>
    Branch: string;
    /// <inheritdoc/>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <summary>Liest sofort; die Antwort kommt mit Answer.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Die Antwort der Abfrage AIndex kommt an.</summary>
    procedure Answer(AIndex: Integer);
    /// <summary>Zahl der bisherigen Abfragen.</summary>
    function Queries: Integer;
  end;

  /// <summary>Antworten, die ein „Vergessen“ überholt hat.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerWorkingHeadsTests = class
  private
    /// <summary>Der Dienst.</summary>
    FService: TSlowVcsService;
    /// <summary>Hält FService.</summary>
    FServiceRef: IAtlasVcsService;
    /// <summary>Prüfling.</summary>
    FHeads: IAtlasTrackerWorkingHeads;
    /// <summary>Gemeldete Änderungen.</summary>
    FChanged: Integer;
    /// <summary>Gemerkter Branch; '' ohne.</summary>
    function Branch: string;
  public
    /// <summary>Leerer Zwischenspeicher über dem Dienst.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Dienst und Zwischenspeicher lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>#4630: Eine Antwort von vor dem Verwerfen gilt nicht; gemeldet wird sie, damit jemand neu fragt.
    /// </summary>
    [Test]
    procedure ForgottenAnswerIsDropped;
    /// <summary>#4630: Kommt die alte Antwort nach der neuen, bleibt die neue.</summary>
    [Test]
    procedure LateAnswerKeepsTheNewBranch;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.Vcs;

const
  /// <summary>Arbeitskopie der Tests.</summary>
  cFolder = 'C:\Arbeit\Kasse';

{ TFixedBranchVcs }

constructor TFixedBranchVcs.Create(const ABranch: string);
begin
  inherited Create;
  FBranch := ABranch;
end;

function TFixedBranchVcs.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  AHead := Default(TAtlasVcsHead);
  AHead.Branch := FBranch;
  Result := TAtlasVcsOutcome.Ok;
end;

{ TSlowVcsService }

function TSlowVcsService.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := TFixedBranchVcs.Create(Branch);
end;

function TSlowVcsService.Run(const AWork, ADone: TProc): Boolean;
begin
  AWork();
  SetLength(FDone, Length(FDone) + 1);
  FDone[High(FDone)] := ADone;
  Result := True;
end;

procedure TSlowVcsService.Answer(AIndex: Integer);
var
  mDone: TProc;
begin
  mDone := FDone[AIndex];
  FDone[AIndex] := nil;
  mDone();
end;

function TSlowVcsService.Queries: Integer;
begin
  Result := Length(FDone);
end;

{ TAtlasTrackerWorkingHeadsTests }

procedure TAtlasTrackerWorkingHeadsTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FChanged := 0;
  FService := TSlowVcsService.Create;
  FServiceRef := FService;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.Vcs :=
    function: IAtlasVcsService
    begin
      Result := FServiceRef;
    end;
  TTrackerTestEnvironment.Use(mWindows);
  FHeads := TAtlasIdeTrackerWorkingCopies.CreateHeads(TAtlasTrackerVcs.Create(TTrackerTestEnvironment.Views),
    procedure
    begin
      Inc(FChanged);
    end);
  FService.Branch := 'alt';
end;

procedure TAtlasTrackerWorkingHeadsTests.TearDown;
begin
  FHeads.Stop;
  FHeads := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FService := nil;
  FServiceRef := nil;
end;

function TAtlasTrackerWorkingHeadsTests.Branch: string;
var
  mHead: TAtlasTrackerWorkingHead;
begin
  Result := '';
  if FHeads.HeadOf(cFolder, mHead) then
  begin
    Result := mHead.Branch;
  end;
end;

procedure TAtlasTrackerWorkingHeadsTests.ForgottenAnswerIsDropped;
begin
  Assert.AreEqual('', Branch, 'Abfrage läuft');
  FHeads.Forget(cFolder);
  FService.Branch := 'neu';
  FService.Answer(0);
  Assert.AreEqual(1, FChanged);
  Assert.AreEqual('', Branch, 'der alte Stand gilt nicht');
  Assert.AreEqual(2, FService.Queries);
  FService.Answer(1);
  Assert.AreEqual('neu', Branch);
  Assert.AreEqual(2, FService.Queries, 'gemerkt');
end;

procedure TAtlasTrackerWorkingHeadsTests.LateAnswerKeepsTheNewBranch;
begin
  Assert.AreEqual('', Branch);
  FHeads.Forget(cFolder);
  FService.Branch := 'neu';
  Assert.AreEqual('', Branch);
  FService.Answer(1);
  FService.Answer(0);
  Assert.AreEqual('neu', Branch);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerWorkingHeadsTests);

end.
