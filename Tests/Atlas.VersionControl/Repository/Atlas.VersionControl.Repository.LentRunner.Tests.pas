/// <summary>Tests des verliehenen Prozessläufers: weiterreichen, zurücknehmen, loslassen.</summary>
unit Atlas.VersionControl.Repository.LentRunner.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.LentRunner;

type
  /// <summary>Der Besitzer nimmt den Läufer zurück, während ihn andere noch halten.</summary>
  [TestFixture]
  TAtlasVcsLentRunnerTests = class
  private
    /// <summary>Prüfling.</summary>
    FLent: IAtlasVcsLentRunner;
    /// <summary>Lebende eigentliche Läufer.</summary>
    FAlive: Integer;
  public
    /// <summary>Verleiht einen Läufer, den sonst niemand hält.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Hülle frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Aufrufe gehen samt Argumenten an den eigentlichen Läufer.</summary>
    [Test]
    procedure RunsThroughTheOwner;
    /// <summary>TakeBack gibt den eigentlichen Läufer sofort frei, auch zweimal gerufen.</summary>
    [Test]
    procedure TakeBackReleasesTheRunner;
    /// <summary>Danach startet nichts mehr, der Aufrufer bekommt Cancelled.</summary>
    [Test]
    procedure RunAfterTakeBackIsCancelled;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Tests.LifeToken;

type
  /// <summary>Läufer, der seine Argumente als Ausgabe zurückgibt und seine Lebensdauer zählt.</summary>
  TEchoRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FToken: IInterface;
  public
    /// <summary>AToken lebt so lange wie der Läufer.</summary>
    constructor Create(const AToken: IInterface);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

{ TEchoRunner }

constructor TEchoRunner.Create(const AToken: IInterface);
begin
  inherited Create;
  FToken := AToken;
end;

function TEchoRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, TEncoding.UTF8.GetBytes(Format('%s %s %s %d',
    [AExecutable, string.Join(' ', AArguments), AWorkingDir, ATimeoutMs])));
end;

{ TAtlasVcsLentRunnerTests }

procedure TAtlasVcsLentRunnerTests.Setup;
var
  mRunner: IAtlasVcsRunner;
begin
  FAlive := 0;
  mRunner := TEchoRunner.Create(TLifeToken.New(@FAlive));
  FLent := TAtlasVcsLentRunner.Create(mRunner);
end;

procedure TAtlasVcsLentRunnerTests.TearDown;
begin
  FLent := nil;
end;

procedure TAtlasVcsLentRunnerTests.RunsThroughTheOwner;
var
  mResult: TAtlasVcsRunResult;
begin
  mResult := FLent.Run('git', TArray<string>.Create('status', '-s'), 'Kasse', 42);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mResult.Outcome);
  Assert.AreEqual('git status -s Kasse 42', TEncoding.UTF8.GetString(mResult.Output));
end;

procedure TAtlasVcsLentRunnerTests.TakeBackReleasesTheRunner;
begin
  Assert.AreEqual(1, FAlive, 'verliehen');
  FLent.TakeBack;
  Assert.AreEqual(0, FAlive, 'zurückgenommen');
  FLent.TakeBack;
  Assert.AreEqual(0, FAlive, 'zweimal');
end;

procedure TAtlasVcsLentRunnerTests.RunAfterTakeBackIsCancelled;
var
  mResult: TAtlasVcsRunResult;
begin
  FLent.TakeBack;
  mResult := FLent.Run('git', nil, '', 42);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Cancelled, mResult.Outcome);
  Assert.AreEqual(0, Integer(Length(mResult.Output)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsLentRunnerTests);

end.
