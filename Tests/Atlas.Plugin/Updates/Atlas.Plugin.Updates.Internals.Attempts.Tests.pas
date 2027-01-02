/// <summary>Tests zu den Versuchen der Update-Prüfung: wann wiederholt wird, Frist, Abbruch und gemeldeter
/// Grund.</summary>
unit Atlas.Plugin.Updates.Internals.Attempts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Updates.Internals.Attempts;

type
  [TestFixture]
  TAtlasUpdateAttemptsTests = class
  private
    FNow: UInt64;
    FTries: Integer;
    FPauses: Integer;
    FStopInPause: Boolean;
    /// <summary>Führt die Versuche mit den Ergebnissen AEnds der Reihe nach aus; jeder dauert ATryMs, die Frist ist
    /// zehn Sekunden.</summary>
    function RunWith(const AEnds: TArray<TAtlasUpdateAttemptEnd>; ATryMs: Cardinal): TAtlasUpdateAttempt;
  public
    /// <summary>Uhr der Tests einsetzen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Echte Uhr wiederherstellen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gelingt der erste Versuch, gibt es keinen zweiten.</summary>
    [Test]
    procedure SuccessNeedsOneTry;
    /// <summary>Nach einem Verbindungsfehler folgt nach einer Pause ein neuer Versuch.</summary>
    [Test]
    procedure LostConnectionIsRetried;
    /// <summary>Nach drei Versuchen ist Schluss; gemeldet wird der letzte Grund.</summary>
    [Test]
    procedure GivesUpAfterThreeTries;
    /// <summary>Eine Antwort des Servers wird nicht wiederholt.</summary>
    [Test]
    procedure RefusalIsFinal;
    /// <summary>Reicht die Frist nicht mehr für Pause und Versuch, folgt keiner.</summary>
    [Test]
    procedure DeadlineEndsTries;
    /// <summary>Das Abbruchsignal in der Pause beendet die Versuche.</summary>
    [Test]
    procedure StopInPauseEndsTries;
    /// <summary>Endet ein späterer Versuch durch Frist oder Abbruch, bleibt der Verbindungsfehler davor der
    /// Grund.</summary>
    [Test]
    procedure InterruptedRetryKeepsReason;
    /// <summary>Ein unterbrochener erster Versuch meldet den eigenen Grund.</summary>
    [Test]
    procedure InterruptedFirstTryReportsItself;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Deadline;

const
  cLimitMs = 10000;

{ TAtlasUpdateAttemptsTests }

procedure TAtlasUpdateAttemptsTests.Setup;
begin
  FNow := 1000;
  FTries := 0;
  FPauses := 0;
  FStopInPause := False;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
end;

procedure TAtlasUpdateAttemptsTests.TearDown;
begin
  TAtlasTicks.SetClock(nil);
end;

function TAtlasUpdateAttemptsTests.RunWith(const AEnds: TArray<TAtlasUpdateAttemptEnd>;
  ATryMs: Cardinal): TAtlasUpdateAttempt;
begin
  Result := TAtlasUpdateAttempts.Run(
    function: TAtlasUpdateAttempt
    begin
      Result.Ended := AEnds[FTries];
      Inc(FTries);
      Result.Error := 'Grund ' + IntToStr(FTries);
      FNow := FNow + ATryMs;
    end,
    function(AMs: Cardinal): Boolean
    begin
      Inc(FPauses);
      FNow := FNow + AMs;
      Result := FStopInPause;
    end, TAtlasDeadline.After(cLimitMs));
end;

procedure TAtlasUpdateAttemptsTests.SuccessNeedsOneTry;
begin
  Assert.IsTrue(RunWith([TAtlasUpdateAttemptEnd.Done], 100).Ended = TAtlasUpdateAttemptEnd.Done);
  Assert.AreEqual(1, FTries);
  Assert.AreEqual(0, FPauses);
end;

procedure TAtlasUpdateAttemptsTests.LostConnectionIsRetried;
begin
  Assert.IsTrue(RunWith([TAtlasUpdateAttemptEnd.Lost, TAtlasUpdateAttemptEnd.Done], 100).Ended =
    TAtlasUpdateAttemptEnd.Done);
  Assert.AreEqual(2, FTries);
  Assert.AreEqual(1, FPauses);
end;

procedure TAtlasUpdateAttemptsTests.GivesUpAfterThreeTries;
var
  mLast: TAtlasUpdateAttempt;
begin
  mLast := RunWith([TAtlasUpdateAttemptEnd.Lost, TAtlasUpdateAttemptEnd.Lost, TAtlasUpdateAttemptEnd.Lost,
    TAtlasUpdateAttemptEnd.Done], 100);
  Assert.IsTrue(mLast.Ended = TAtlasUpdateAttemptEnd.Lost);
  Assert.AreEqual('Grund 3', mLast.Error);
  Assert.AreEqual(3, FTries);
  Assert.AreEqual(2, FPauses, 'keine Pause nach dem letzten Versuch');
end;

procedure TAtlasUpdateAttemptsTests.RefusalIsFinal;
begin
  Assert.AreEqual('Grund 1', RunWith([TAtlasUpdateAttemptEnd.Refused, TAtlasUpdateAttemptEnd.Done], 100).Error);
  Assert.AreEqual(1, FTries);
end;

procedure TAtlasUpdateAttemptsTests.DeadlineEndsTries;
begin
  Assert.AreEqual('Grund 1', RunWith([TAtlasUpdateAttemptEnd.Lost, TAtlasUpdateAttemptEnd.Done], cLimitMs - 500).Error);
  Assert.AreEqual(1, FTries);
  Assert.AreEqual(0, FPauses);
end;

procedure TAtlasUpdateAttemptsTests.StopInPauseEndsTries;
begin
  FStopInPause := True;
  Assert.AreEqual('Grund 1', RunWith([TAtlasUpdateAttemptEnd.Lost, TAtlasUpdateAttemptEnd.Done], 100).Error);
  Assert.AreEqual(1, FTries);
end;

procedure TAtlasUpdateAttemptsTests.InterruptedRetryKeepsReason;
var
  mLast: TAtlasUpdateAttempt;
begin
  mLast := RunWith([TAtlasUpdateAttemptEnd.Lost, TAtlasUpdateAttemptEnd.Interrupted], 100);
  Assert.AreEqual('Grund 1', mLast.Error);
  Assert.IsTrue(mLast.Ended = TAtlasUpdateAttemptEnd.Lost);
  Assert.AreEqual(2, FTries);
end;

procedure TAtlasUpdateAttemptsTests.InterruptedFirstTryReportsItself;
begin
  Assert.AreEqual('Grund 1', RunWith([TAtlasUpdateAttemptEnd.Interrupted, TAtlasUpdateAttemptEnd.Done], 100).Error);
  Assert.AreEqual(1, FTries);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUpdateAttemptsTests);

end.
