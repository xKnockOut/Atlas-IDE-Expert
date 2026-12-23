/// <summary>Tests der Aufträge hinter den Vorschlägen rund um den Commit (#2587, #2589).</summary>
unit Core.CommitJobs.Tests;

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.CommitMessage.Progress,
  Core.CommitJobs;

type
  /// <summary>Sofort fertig, Stand und Fortsetzen, Abbruch, Ablauf, Fehler, Zahl der Aufträge.</summary>
  [TestFixture]
  TCommitJobsTests = class
  private const
    /// <summary>So lange warten die Anfragen der Tests, wenn der Auftrag nicht fertig werden soll.</summary>
    cShortMs = 20;
    /// <summary>So lange darf etwas höchstens dauern, das bald geschehen soll.</summary>
    cSoonMs = 10000;
  private
    FJobs: ICommitJobs;
    /// <summary>Solange False, melden die Rechnungen der Tests weiter ihren Fortschritt.</summary>
    FRelease: Boolean;
    /// <summary>Zahl der abgebrochenen Rechnungen.</summary>
    FStopped: Integer;
    /// <summary>Rechnung, die bis FRelease Dateien „liest“ und dann {"name": Name aus dem Argument} antwortet.
    /// </summary>
    function WorkOf(const AName: string): TCommitJobWork;
    /// <summary>Antwort auf den Aufruf mit dem Argument AArgument; der Aufrufer gibt sie frei.</summary>
    function Ask(const AArgument: string): TJSONObject;
    /// <summary>Beginnt einen Auftrag, der nicht fertig wird; Result ist seine Kennung.</summary>
    function Begun(const AName: string): string;
    /// <summary>Wartet, bis nur noch ACount Aufträge rechnen; False, wenn das nicht bald geschieht.</summary>
    function SoonRunning(ACount: Integer): Boolean;
    /// <summary>Ist der Auftrag ARun abgebrochen oder unbekannt?</summary>
    function IsExpired(const ARun: string): Boolean;
  public
    /// <summary>Aufträge mit kurzer Wartezeit.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Beendet die Aufträge.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ist die Rechnung gleich fertig, kommt die Antwort wie ohne Auftrag.</summary>
    [Test]
    procedure QuickWorkAnswersAtOnce;
    /// <summary>Sonst nennt die Antwort den Stand, und die Kennung führt zur Antwort, einmal.</summary>
    [Test]
    procedure SlowWorkNamesItsProgress;
    /// <summary>Der Abbruch endet zwischen zwei Dateien; danach gibt es den Auftrag nicht mehr.</summary>
    [Test]
    procedure CancelStopsTheWork;
    /// <summary>Eine unbekannte Kennung bekommt den Grund, keinen neuen Auftrag.</summary>
    [Test]
    procedure UnknownRunNamesTheReason;
    /// <summary>Scheitert die Rechnung, scheitert die Anfrage mit ihrer Meldung.</summary>
    [Test]
    procedure FailedWorkFailsTheRequest;
    /// <summary>Ein weiterer Auftrag über der Höchstzahl bricht den ältesten ab.</summary>
    [Test]
    procedure OldestMakesRoom;
    /// <summary>Fragt niemand mehr, bricht der Auftrag von selbst ab.</summary>
    [Test]
    procedure ForgottenWorkStops;
    /// <summary>Beim Freigeben enden die Rechnungen, bevor es weitergeht.</summary>
    [Test]
    procedure ReleaseWaitsForTheWork;
    /// <summary>Abbrechen erreicht auch einen Aufruf von git, der gerade läuft.</summary>
    [Test]
    procedure CancelEndsTheRunningCall;
    /// <summary>Beim Freigeben wartet niemand das Zeitlimit eines solchen Aufrufs ab.</summary>
    [Test]
    procedure ReleaseEndsTheRunningCall;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Text.Json;

const
  /// <summary>Name der Rechnung, die in einem Aufruf von git steht.</summary>
  cCall = 'git';

{ TCommitJobsTests }

procedure TCommitJobsTests.Setup;
begin
  FRelease := False;
  FStopped := 0;
  FJobs := TCommitJobs.Create(cShortMs);
end;

procedure TCommitJobsTests.TearDown;
begin
  FJobs := nil;
end;

/// <summary>Wartet wie der Prozessläufer: bis der Thread enden soll, sonst bis zum Zeitlimit cSoonMs. True nach einem
/// Abbruch.</summary>
function CallIsCancelled: Boolean;
var
  mStart: UInt64;
begin
  mStart := TThread.GetTickCount64;
  while not TThread.CheckTerminated and (TThread.GetTickCount64 - mStart < TCommitJobsTests.cSoonMs) do
  begin
    TThread.Sleep(1);
  end;
  Result := TThread.CheckTerminated;
end;

function TCommitJobsTests.WorkOf(const AName: string): TCommitJobWork;
var
  mName: string;
begin
  mName := AName;
  Result :=
    function(const AStep: TCommitStep): TJSONObject
    var
      mDone: Boolean;
    begin
      if mName = cCall then
      begin
        if CallIsCancelled then
        begin
          TInterlocked.Increment(FStopped);
        end;
        Exit(nil);
      end;
      mDone := False;
      try
        repeat
          AStep(TCommitStage.Symbols, 3, 9);
          TThread.Sleep(1);
        until FRelease;
        mDone := True;
      finally
        if not mDone then
        begin
          TInterlocked.Increment(FStopped);
        end;
      end;
      if mName = 'kaputt' then
      begin
        raise EInvalidOpException.Create('Rechnung gescheitert');
      end;
      Result := TJSONObject.Create;
      Result.AddPair('name', mName);
    end;
end;

function TCommitJobsTests.Ask(const AArgument: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJsonRead.ParseArray('[' + AArgument + ']');
  try
    Result := TJsonRead.AsObject(FJobs.Execute(mArguments,
      function(AObject: TJSONObject): TCommitJobWork
      begin
        Result := WorkOf(TJsonRead.Text(AObject, 'name'));
      end));
  finally
    mArguments.Free;
  end;
end;

function TCommitJobsTests.Begun(const AName: string): string;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('{"name": "' + AName + '"}');
  try
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'pending'), AName);
    Result := TJsonRead.Text(mAnswer, 'run');
  finally
    mAnswer.Free;
  end;
end;

function TCommitJobsTests.SoonRunning(ACount: Integer): Boolean;
var
  mStart: UInt64;
begin
  mStart := TThread.GetTickCount64;
  while (FJobs.Running > ACount) and (TThread.GetTickCount64 - mStart < cSoonMs) do
  begin
    TThread.Sleep(1);
  end;
  Result := FJobs.Running = ACount;
end;

function TCommitJobsTests.IsExpired(const ARun: string): Boolean;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('{"run": "' + ARun + '"}');
  try
    Result := (TJsonRead.Items(mAnswer, 'pending') = nil) and not TJsonRead.Flag(mAnswer, 'pending') and
      not TJsonRead.Flag(mAnswer, 'vcs') and (TJsonRead.Text(mAnswer, 'message') <> '');
  finally
    mAnswer.Free;
  end;
end;

procedure TCommitJobsTests.QuickWorkAnswersAtOnce;
var
  mAnswer: TJSONObject;
begin
  FRelease := True;
  FJobs := TCommitJobs.Create(cSoonMs);
  mAnswer := Ask('{"name": "Kasse"}');
  try
    Assert.AreEqual('{"name":"Kasse"}', mAnswer.ToJSON([]));
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual(0, FJobs.Running);
end;

procedure TCommitJobsTests.SlowWorkNamesItsProgress;
var
  mAnswer: TJSONObject;
  mRun: string;
begin
  mRun := Begun('Kasse');
  mAnswer := Ask('{"run": "' + mRun + '"}');
  try
    Assert.AreEqual('{"pending":true,"run":"' + mRun + '","stage":"symbols","done":3,"total":9}',
      mAnswer.ToJSON([]));
  finally
    mAnswer.Free;
  end;
  FRelease := True;
  Assert.IsTrue(SoonRunning(0));
  mAnswer := Ask('{"run": "' + mRun + '"}');
  try
    Assert.AreEqual('{"name":"Kasse"}', mAnswer.ToJSON([]));
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(IsExpired(mRun), 'zweites Abholen');
end;

procedure TCommitJobsTests.CancelStopsTheWork;
var
  mAnswer: TJSONObject;
  mRun: string;
begin
  mRun := Begun('Kasse');
  mAnswer := Ask('{"run": "' + mRun + '", "cancel": true}');
  try
    Assert.AreEqual('{"cancelled":true}', mAnswer.ToJSON([]));
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(SoonRunning(0));
  Assert.AreEqual(1, FStopped);
  Assert.IsTrue(IsExpired(mRun));
end;

procedure TCommitJobsTests.UnknownRunNamesTheReason;
begin
  Assert.IsTrue(IsExpired('fremd'));
  Assert.AreEqual(0, FJobs.Running);
end;

procedure TCommitJobsTests.FailedWorkFailsTheRequest;
var
  mRun, mMessage: string;
begin
  mRun := Begun('kaputt');
  FRelease := True;
  Assert.IsTrue(SoonRunning(0));
  mMessage := '';
  try
    Ask('{"run": "' + mRun + '"}').Free;
  except
    on E: EJsonRpcError do
    begin
      mMessage := E.Message;
    end;
  end;
  Assert.IsTrue(mMessage.Contains('Rechnung gescheitert'), mMessage);
end;

procedure TCommitJobsTests.OldestMakesRoom;
var
  mFirst, mSecond, mThird: string;
begin
  mFirst := Begun('eins');
  mSecond := Begun('zwei');
  mThird := Begun('drei');
  Assert.IsTrue(SoonRunning(TCommitJobs.cMaxRunning));
  Assert.IsTrue(IsExpired(mFirst), 'eins');
  Assert.IsFalse(IsExpired(mSecond), 'zwei');
  Assert.IsFalse(IsExpired(mThird), 'drei');
end;

procedure TCommitJobsTests.ForgottenWorkStops;
var
  mRun: string;
begin
  FJobs := TCommitJobs.Create(cShortMs, 50);
  mRun := Begun('Kasse');
  Assert.IsTrue(SoonRunning(0));
  Assert.AreEqual(1, FStopped);
  Assert.IsTrue(IsExpired(mRun));
end;

procedure TCommitJobsTests.ReleaseWaitsForTheWork;
begin
  Begun('eins');
  Begun('zwei');
  FJobs := nil;
  Assert.AreEqual(2, FStopped);
end;

procedure TCommitJobsTests.CancelEndsTheRunningCall;
begin
  Ask('{"run": "' + Begun(cCall) + '", "cancel": true}').Free;
  Assert.IsTrue(SoonRunning(0));
  Assert.AreEqual(1, FStopped);
end;

procedure TCommitJobsTests.ReleaseEndsTheRunningCall;
begin
  Begun(cCall);
  FJobs := nil;
  Assert.AreEqual(1, FStopped);
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitJobsTests);

end.
