/// <summary>Server für den Selbsttest hart beenden (#4013): nur mit angemeldetem Störvorrat, jedes Mal mit einem
/// anderen Exit-Code.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.ServerFault.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.FaultInjection;

type
  [TestFixture]
  TServerFaultTests = class
  private
    /// <summary>Exit-Codes der Aufrufe, in ihrer Reihenfolge.</summary>
    FCodes: TArray<Cardinal>;
    FRunning: Boolean;
    /// <summary>So oft wurde der Server neu gestartet.</summary>
    FRestarts: Integer;
    FFault: IAtlasServerFault;
    /// <summary>Meldet den Einhängepunkten eine Quelle ohne Störungen.</summary>
    procedure Arm;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RefusesWithoutInjection;
    [Test]
    procedure SaysWhenNoServerRuns;
    /// <summary>Zweimal derselbe Code hieße für Base „Absturz in Folge, nicht mehr neu starten“.</summary>
    [Test]
    procedure EveryKillHasItsOwnExitCode;
    /// <summary>Neu gestartet heißt: seit dem letzten Beenden, nicht irgendwann. Der Wert bleibt, bis der Server wieder
    /// beendet wird; ein kurzes „läuft nicht“ kann niemand verpassen.</summary>
    [Test]
    procedure RestartedCountsFromTheLastKill;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Lsp.Crashes,
  Atlas.IDE.Base.Core.Diagnostics.ServerFault;

{ TServerFaultTests }

procedure TServerFaultTests.Setup;
begin
  FCodes := nil;
  FRunning := True;
  FRestarts := 2;
  FFault := TAtlasServerFault.Create(
    function(AExitCode: Cardinal): Boolean
    begin
      SetLength(FCodes, Length(FCodes) + 1);
      FCodes[High(FCodes)] := AExitCode;
      Result := FRunning;
    end,
    function: Integer
    begin
      Result := FRestarts;
    end);
end;

procedure TServerFaultTests.TearDown;
begin
  TAtlasFaultPoints.Use(nil);
  FFault := nil;
  FCodes := nil;
end;

procedure TServerFaultTests.Arm;
begin
  TAtlasFaultPoints.Use(
    function(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean
    begin
      AFault := Default(TAtlasFault);
      Result := False;
    end);
end;

procedure TServerFaultTests.RefusesWithoutInjection;
var
  mError: string;
begin
  Assert.IsFalse(FFault.KillServer(mError));
  Assert.Contains(mError, 'self-test');
  Assert.AreEqual(0, Integer(Length(FCodes)), 'der Server bleibt unberührt');
end;

procedure TServerFaultTests.SaysWhenNoServerRuns;
var
  mError: string;
begin
  Arm;
  FRunning := False;
  Assert.IsFalse(FFault.KillServer(mError));
  Assert.Contains(mError, 'not running');
end;

procedure TServerFaultTests.EveryKillHasItsOwnExitCode;
var
  mError: string;
  mCrashes: TAtlasServerCrashes;
begin
  Arm;
  Assert.IsTrue(FFault.KillServer(mError));
  Assert.AreEqual('', mError);
  Assert.IsTrue(FFault.KillServer(mError));
  Assert.AreEqual(2, Integer(Length(FCodes)));
  mCrashes := TAtlasServerCrashes.Create(nil);
  try
    Assert.IsTrue(mCrashes.Crashed(FCodes[0]));
    Assert.IsTrue(mCrashes.Crashed(FCodes[1]), 'startet weiter neu');
    Assert.IsFalse(mCrashes.Held);
  finally
    mCrashes.Free;
  end;
end;

procedure TServerFaultTests.RestartedCountsFromTheLastKill;
var
  mError: string;
begin
  Assert.IsFalse(FFault.Restarted, 'nie beendet');
  Arm;
  FFault.KillServer(mError);
  Assert.IsFalse(FFault.Restarted, 'noch nicht');
  FRestarts := 3;
  Assert.IsTrue(FFault.Restarted);
  FFault.KillServer(mError);
  Assert.IsFalse(FFault.Restarted, 'wieder beendet');
end;

end.
