unit Atlas.IDE.Welcome.Shell.IdleWork.Tests;

// Arbeit der Willkommensseite im Leerlauf (#4720): nicht beim Beenden der IDE und nicht in modalen Dialogen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Shell.IdleWork;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasIdeWelcomeIdleWorkTests = class
  private
    FWork: TAtlasIdeWelcomeIdleWork;
    FRuns: Integer;
    /// <summary>Reiht einen Auftrag ein, der FRuns hochzählt.</summary>
    procedure PutCounter;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RunsOnceWhenIdle;
    [Test]
    procedure WaitsBehindModalDialog;
    [Test]
    procedure NothingWhenIdeEnds;
    [Test]
    procedure NothingAfterClear;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasIdeWelcomeIdleWorkTests }

procedure TAtlasIdeWelcomeIdleWorkTests.Setup;
begin
  FWork := TAtlasIdeWelcomeIdleWork.Create;
  FRuns := 0;
end;

procedure TAtlasIdeWelcomeIdleWorkTests.TearDown;
begin
  FreeAndNil(FWork);
end;

procedure TAtlasIdeWelcomeIdleWorkTests.PutCounter;
begin
  FWork.Put('sync',
    procedure
    begin
      Inc(FRuns);
    end);
end;

procedure TAtlasIdeWelcomeIdleWorkTests.RunsOnceWhenIdle;
begin
  PutCounter;
  Assert.AreEqual(0, FRuns, 'vor dem Leerlauf');
  FWork.Idle(False, 0);
  FWork.Idle(False, 0);
  Assert.AreEqual(1, FRuns);
end;

procedure TAtlasIdeWelcomeIdleWorkTests.WaitsBehindModalDialog;
begin
  PutCounter;
  FWork.Idle(False, 1);
  Assert.AreEqual(0, FRuns, 'Dialog offen');
  FWork.Idle(False, 0);
  Assert.AreEqual(1, FRuns, 'Dialog zu');
end;

procedure TAtlasIdeWelcomeIdleWorkTests.NothingWhenIdeEnds;
begin
  PutCounter;
  FWork.Idle(True, 0);
  Assert.AreEqual(0, FRuns);
end;

procedure TAtlasIdeWelcomeIdleWorkTests.NothingAfterClear;
begin
  PutCounter;
  FWork.Clear;
  FWork.Idle(False, 0);
  Assert.AreEqual(0, FRuns);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeWelcomeIdleWorkTests);

end.
