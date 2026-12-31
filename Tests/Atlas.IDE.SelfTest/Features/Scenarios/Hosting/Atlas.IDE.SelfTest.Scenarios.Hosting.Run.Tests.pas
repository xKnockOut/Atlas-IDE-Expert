unit Atlas.IDE.SelfTest.Scenarios.Hosting.Run.Tests;

// Tests für einen Lauf des Selbsttests (#3638): Zuordnung der Szenarien eines Laufs zu den Plätzen im Satz,
// Rücksetzen, Ergebnisse an ihre Plätze, Stelle und Meldungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestRunTests = class
  public
    /// <summary>Gewählte Plätze laufen, die anderen bleiben ohne Ergebnis; Ergebnisse kommen an ihre Plätze.
    /// </summary>
    [Test]
    procedure ResultsLandOnTheirPlacesInTheSet;
    /// <summary>Plätze außerhalb des Satzes fallen weg.</summary>
    [Test]
    procedure PlacesOutsideTheSetAreDropped;
    /// <summary>Rücksetzen schreibt „nicht gelaufen“ mit der Kennung an die Plätze des Laufs, nur dort.</summary>
    [Test]
    procedure ResetClearsOnlyTheRunPlaces;
    /// <summary>Stelle und laufendes Szenario folgen dem Lauf; vor dem Start steht beides auf dem ersten.</summary>
    [Test]
    procedure PositionAndCurrentFollowTheRun;
    /// <summary>Beginn, Ergebnis und Ende werden gemeldet; Stop beendet den Lauf auch.</summary>
    [Test]
    procedure ChangedAndFinishedAreReported;
    /// <summary>Ist Atlas noch nicht bereit, wartet der Lauf mit Grund.</summary>
    [Test]
    procedure WaitsWithReasonUntilAtlasIsReady;
    /// <summary>Ein Lauf ohne Szenarien endet sofort, ohne Fehler.</summary>
    [Test]
    procedure EmptyRunFinishesImmediately;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.TestHost,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Run;

const
  cStepMs = 50;
  cMaxTicks = 2000;

/// <summary>Satz aus drei Szenarien a.0, a.1, a.2 ohne Schritte und Erwartungen (bestehen sofort).</summary>
function ThreeScenarios: TArray<TAtlasScenario>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, 3);
  for mIndex := 0 to 2 do
  begin
    Result[mIndex] := Default(TAtlasScenario);
    Result[mIndex].Id := 'a.' + IntToStr(mIndex);
    Result[mIndex].Title := 'Scenario ' + IntToStr(mIndex);
    Result[mIndex].Area := 'Area';
    Result[mIndex].FileName := 'x.pas';
    Result[mIndex].TimeoutMs := 1000;
  end;
end;

/// <summary>Ruft Advance, stellt die Uhr weiter, bis der Lauf zu Ende ist oder AMaxTicks erreicht sind.</summary>
procedure Pump(ARun: TAtlasSelfTestRun; AHost: TAtlasScenarioTestHost; var AFinished: Boolean);
var
  mTick: Integer;
begin
  mTick := 0;
  while (not AFinished) and (mTick < cMaxTicks) do
  begin
    Inc(AHost.Clock, cStepMs);
    ARun.Advance;
    Inc(mTick);
  end;
end;

{ TAtlasSelfTestRunTests }

procedure TAtlasSelfTestRunTests.ResultsLandOnTheirPlacesInTheSet;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRun: TAtlasSelfTestRun;
  mResults: TArray<TAtlasScenarioResult>;
  mFinished: Boolean;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFinished := False;
  mResults := nil;
  SetLength(mResults, 3);
  mRun := TAtlasSelfTestRun.Create(TestScenarioService, mHost, ThreeScenarios, TArray<Integer>.Create(2, 0));
  try
    mRun.OnFinished := procedure
      begin
        mFinished := True;
      end;
    mRun.Reset(mResults);
    mRun.Start;
    Pump(mRun, mFake, mFinished);
    mRun.CopyResults(mResults);
    Assert.IsTrue(mFinished);
    Assert.AreEqual(2, Integer(mRun.Count));
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mResults[2].Outcome));
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mResults[0].Outcome));
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.NotRun), Ord(mResults[1].Outcome), 'nicht gewählt, nicht gelaufen');
    Assert.AreEqual('', mResults[1].Id);
  finally
    mRun.Free;
  end;
end;

procedure TAtlasSelfTestRunTests.PlacesOutsideTheSetAreDropped;
var
  mHost: IAtlasScenarioHost;
  mRun: TAtlasSelfTestRun;
begin
  mHost := TAtlasScenarioTestHost.Create;
  mRun := TAtlasSelfTestRun.Create(TestScenarioService, mHost, ThreeScenarios, TArray<Integer>.Create(-1, 1, 3, 7));
  try
    Assert.AreEqual(1, Integer(mRun.Count));
    Assert.AreEqual('a.1', mRun.Current.Id);
  finally
    mRun.Free;
  end;
end;

procedure TAtlasSelfTestRunTests.ResetClearsOnlyTheRunPlaces;
var
  mHost: IAtlasScenarioHost;
  mRun: TAtlasSelfTestRun;
  mResults: TArray<TAtlasScenarioResult>;
begin
  mHost := TAtlasScenarioTestHost.Create;
  mResults := nil;
  SetLength(mResults, 3);
  mResults[0].Outcome := TAtlasScenarioOutcome.Failed;
  mResults[1].Outcome := TAtlasScenarioOutcome.Passed;
  mResults[1].DurationMs := 77;
  mRun := TAtlasSelfTestRun.Create(TestScenarioService, mHost, ThreeScenarios, TArray<Integer>.Create(0));
  try
    mRun.Reset(mResults);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.NotRun), Ord(mResults[0].Outcome));
    Assert.AreEqual('a.0', mResults[0].Id);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mResults[1].Outcome), 'andere Plätze bleiben');
    Assert.AreEqual(77, mResults[1].DurationMs);
  finally
    mRun.Free;
  end;
end;

procedure TAtlasSelfTestRunTests.PositionAndCurrentFollowTheRun;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRun: TAtlasSelfTestRun;
  mSeen: string;
  mDone: Boolean;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mSeen := '';
  mDone := False;
  mRun := TAtlasSelfTestRun.Create(TestScenarioService, mHost, ThreeScenarios, TArray<Integer>.Create(1, 2));
  try
    Assert.AreEqual(0, mRun.Position, 'vor dem Start das erste');
    Assert.AreEqual('a.1', mRun.Current.Id);
    mRun.OnChanged := procedure
      begin
        mSeen := mSeen + mRun.Current.Id + ' ';
      end;
    mRun.OnFinished := procedure
      begin
        mDone := True;
      end;
    mRun.Start;
    Pump(mRun, mFake, mDone);
    Assert.AreEqual('a.1 a.1 a.2 a.2 ', mSeen, 'Beginn und Ergebnis je Szenario, mit den Plätzen im Satz');
  finally
    mRun.Free;
  end;
end;

procedure TAtlasSelfTestRunTests.ChangedAndFinishedAreReported;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRun: TAtlasSelfTestRun;
  mChanged: Integer;
  mFinished: Integer;
  mDone: Boolean;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mChanged := 0;
  mFinished := 0;
  mDone := False;
  mRun := TAtlasSelfTestRun.Create(TestScenarioService, mHost, ThreeScenarios, TArray<Integer>.Create(0, 1));
  try
    mRun.OnChanged := procedure
      begin
        Inc(mChanged);
      end;
    mRun.OnFinished := procedure
      begin
        Inc(mFinished);
        mDone := True;
      end;
    mRun.Start;
    Pump(mRun, mFake, mDone);
    Assert.AreEqual(4, mChanged, 'je Szenario Beginn und Ergebnis');
    Assert.AreEqual(1, mFinished);
    mDone := False;
    mRun.Start;
    mRun.Stop;
    Assert.AreEqual(2, mFinished, 'Stop beendet den Lauf auch');
  finally
    mRun.Free;
  end;
end;

procedure TAtlasSelfTestRunTests.WaitsWithReasonUntilAtlasIsReady;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRun: TAtlasSelfTestRun;
  mDone: Boolean;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.ReadyAtMs := 500;
  mFake.ReadyReason := 'server is indexing';
  mDone := False;
  mRun := TAtlasSelfTestRun.Create(TestScenarioService, mHost, ThreeScenarios, TArray<Integer>.Create(0));
  try
    mRun.OnFinished := procedure
      begin
        mDone := True;
      end;
    mRun.Start;
    mRun.Advance;
    Assert.IsTrue(mRun.Waiting);
    Assert.AreEqual('server is indexing', mRun.WaitReason);
    Pump(mRun, mFake, mDone);
    Assert.IsFalse(mRun.Waiting);
    Assert.IsTrue(mDone);
  finally
    mRun.Free;
  end;
end;

procedure TAtlasSelfTestRunTests.EmptyRunFinishesImmediately;
var
  mHost: IAtlasScenarioHost;
  mRun: TAtlasSelfTestRun;
  mFinished: Boolean;
begin
  mHost := TAtlasScenarioTestHost.Create;
  mFinished := False;
  mRun := TAtlasSelfTestRun.Create(TestScenarioService, mHost, ThreeScenarios, nil);
  try
    mRun.OnFinished := procedure
      begin
        mFinished := True;
      end;
    mRun.Start;
    mRun.Advance;
    Assert.AreEqual(0, Integer(mRun.Count));
    Assert.IsTrue(mFinished);
    Assert.AreEqual('', mRun.Current.Id);
  finally
    mRun.Free;
  end;
end;

end.
