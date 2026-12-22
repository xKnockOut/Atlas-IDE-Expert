unit Atlas.Common.History.TextScan.Tests;

// Tests des stückweisen Laufs der Suche im Verlauf (#2289) mit einem git im Speicher und einer Uhr, die der Test
// stellt: alle Commits geprüft, Grenze der Treffer, Zeitgrenze mit Teilergebnis, Fortsetzen, Abbruch, Fehler und
// flacher Klon.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.Contract,
  Atlas.Common.History.TextScan;

type
  /// <summary>git im Speicher: FTotal Commits, neueste zuerst mit den Kennungen aus CommitId; jeder FHitEvery-te
  /// fügt ein Vorkommen von "Foo" hinzu. Jeder Aufruf von git log stellt die Uhr um FStepMs weiter.</summary>
  TTextScanFakeGit = class
  private
    FTotal: Integer;
    FHitEvery: Integer;
    FStepMs: Integer;
    FClock: UInt64;
    FLogCalls: Integer;
    FTimeouts: TArray<Cardinal>;
    FShallow: Boolean;
    FLogOutcome: TTextHistoryRunOutcome;
    function RevisionList(const AArguments: TArray<string>): string;
    function LogText(const AArguments: TArray<string>): string;
  public
    /// <summary>ATotal Commits, jeder AHitEvery-te (ab dem ersten) ist ein Treffer.</summary>
    constructor Create(ATotal, AHitEvery: Integer);
    /// <summary>Kennung des Commits AIndex (0 = neuester).</summary>
    class function CommitId(AIndex: Integer): string; static;
    /// <summary>Beantwortet rev-list, rev-parse und log.</summary>
    function Run(const AArguments: TArray<string>; ATimeoutMs: Cardinal; out AText: string): TTextHistoryRunOutcome;
    /// <summary>Zugang für TTextHistoryScan mit einem Zeitlimit von 30 Sekunden je Aufruf.</summary>
    function Host: TTextHistoryHost;
    property StepMs: Integer read FStepMs write FStepMs;
    property Shallow: Boolean read FShallow write FShallow;
    property LogOutcome: TTextHistoryRunOutcome read FLogOutcome write FLogOutcome;
    property LogCalls: Integer read FLogCalls;
    /// <summary>Zeitlimits der Aufrufe von git log.</summary>
    property Timeouts: TArray<Cardinal> read FTimeouts;
  end;

  [TestFixture]
  TTextHistoryScanTests = class
  private
    FGit: TTextScanFakeGit;
    /// <summary>Lauf über FGit; er muss gelingen.</summary>
    function Scan(const AQuery: TTextHistoryQuery): TTextHistoryResult;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Alle Commits geprüft: Zahl, Beginn und kein Grund für ein Ende.</summary>
    [Test]
    procedure ChecksEveryCommit;
    /// <summary>Kleine Stücke zuerst, damit der erste Treffer früh kommt.</summary>
    [Test]
    procedure GrowsTheParts;
    /// <summary>Mehr Treffer als erlaubt: Die Zahl der geprüften Commits endet am letzten gezeigten.</summary>
    [Test]
    procedure StopsAtLimit;
    /// <summary>Genau so viele Treffer wie erlaubt sind kein Grund für ein Ende.</summary>
    [Test]
    procedure ExactLimitIsComplete;
    /// <summary>Zeitgrenze: bisherige Treffer bleiben, geprüft ist nur, was fertig wurde.</summary>
    [Test]
    procedure TimeLimitKeepsPartialResult;
    /// <summary>Fortsetzen nach der Zeitgrenze liefert zusammen dieselben Treffer wie ein Lauf ohne Grenze.</summary>
    [Test]
    procedure ContinuesAfterTimeLimit;
    /// <summary>Das erste Stück darf das Zeitlimit des Prozesses nutzen: Jeder Aufruf kommt voran.</summary>
    [Test]
    procedure FirstPartHasProcessTimeout;
    /// <summary>Bricht git am Zeitlimit ab, ist das ein Teilergebnis und kein Fehler.</summary>
    [Test]
    procedure KilledProcessIsTimeLimit;
    [Test]
    procedure CancelledBetweenParts;
    [Test]
    procedure FailedGitFails;
    /// <summary>Flacher Klon: ältere Commits fehlen, das Ergebnis nennt es.</summary>
    [Test]
    procedure NamesShallowClone;
    /// <summary>Ohne Commit zum Pfad endet der Lauf ohne git log.</summary>
    [Test]
    procedure NoRevisionsNoLog;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

function Query: TTextHistoryQuery;
begin
  Result := Default(TTextHistoryQuery);
  Result.Text := 'Foo';
  Result.Limit := 200;
end;

{ TTextScanFakeGit }

constructor TTextScanFakeGit.Create(ATotal, AHitEvery: Integer);
begin
  inherited Create;
  FTotal := ATotal;
  FHitEvery := AHitEvery;
end;

class function TTextScanFakeGit.CommitId(AIndex: Integer): string;
begin
  Result := LowerCase(IntToHex($A000000 + AIndex, 8));
end;

function TTextScanFakeGit.RevisionList(const AArguments: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to FTotal - 1 do
  begin
    Result := Result + CommitId(mIndex) + #10;
  end;
end;

function TTextScanFakeGit.LogText(const AArguments: TArray<string>): string;
var
  mArgument: string;
  mIndex: Integer;
begin
  Result := '';
  for mArgument in AArguments do
  begin
    if not StartsStr('0a', mArgument) then
    begin
      Continue;
    end;
    mIndex := StrToInt('$' + mArgument) - $A000000;
    if mIndex mod FHitEvery = 0 then
    begin
      Result := Result + #$1E + mArgument + #$1F'anna'#$1F'1793786400'#$1F'Commit ' + IntToStr(mIndex) + #$1F#10#10 +
        'diff --git a/A.pas b/A.pas'#10'--- a/A.pas'#10'+++ b/A.pas'#10'@@ -0,0 +1 @@'#10'+Foo'#10;
    end;
  end;
end;

function TTextScanFakeGit.Run(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
  out AText: string): TTextHistoryRunOutcome;
begin
  AText := '';
  Result := TTextHistoryRunOutcome.Ok;
  if AArguments[0] = 'rev-list' then
  begin
    AText := RevisionList(AArguments);
  end
  else if AArguments[0] = 'rev-parse' then
  begin
    AText := IfThen(FShallow, 'true', 'false') + #10;
  end
  else
  begin
    Inc(FLogCalls);
    Inc(FClock, FStepMs);
    FTimeouts := FTimeouts + [ATimeoutMs];
    Result := FLogOutcome;
    if Result = TTextHistoryRunOutcome.Ok then
    begin
      AText := LogText(AArguments);
    end;
  end;
end;

function TTextScanFakeGit.Host: TTextHistoryHost;
begin
  Result := Default(TTextHistoryHost);
  Result.Run := Run;
  Result.Clock :=
    function: UInt64
    begin
      Result := FClock;
    end;
  Result.TimeoutMs := 30000;
end;

{ TTextHistoryScanTests }

procedure TTextHistoryScanTests.TearDown;
begin
  FreeAndNil(FGit);
end;

function TTextHistoryScanTests.Scan(const AQuery: TTextHistoryQuery): TTextHistoryResult;
begin
  Assert.IsTrue(TTextHistoryScan.Run(AQuery, FGit.Host, Result));
end;

procedure TTextHistoryScanTests.ChecksEveryCommit;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(130, 60);
  mResult := Scan(Query);
  Assert.AreEqual(3, Integer(Length(mResult.Commits)));
  Assert.AreEqual('Commit 120', mResult.Commits[2].Summary);
  Assert.AreEqual(1, mResult.Commits[2].Added);
  Assert.AreEqual(130, mResult.Checked);
  Assert.AreEqual(130, mResult.Total);
  Assert.AreEqual(TTextScanFakeGit.CommitId(0), mResult.Start);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.None, mResult.Stop);
  Assert.IsFalse(mResult.Shallow);
end;

procedure TTextHistoryScanTests.GrowsTheParts;
begin
  FGit := TTextScanFakeGit.Create(TTextHistoryScan.cFirstPart * 7, 1000);
  Scan(Query);
  Assert.AreEqual(3, FGit.LogCalls, '1 + 2 + 4 Teile');
end;

procedure TTextHistoryScanTests.StopsAtLimit;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(100, 10);
  mQuery := Query;
  mQuery.Limit := 3;
  mResult := Scan(mQuery);
  Assert.AreEqual(3, Integer(Length(mResult.Commits)));
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.Limit, mResult.Stop);
  Assert.AreEqual(21, mResult.Checked, 'bis zum dritten Treffer (Commit 20)');
  mQuery.Skip := mResult.Checked;
  mResult := Scan(mQuery);
  Assert.AreEqual('Commit 30', mResult.Commits[0].Summary, 'Fortsetzung ohne Lücke');
end;

procedure TTextHistoryScanTests.ExactLimitIsComplete;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(30, 10);
  mQuery := Query;
  mQuery.Limit := 3;
  mResult := Scan(mQuery);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.None, mResult.Stop);
  Assert.AreEqual(30, mResult.Checked);
end;

procedure TTextHistoryScanTests.TimeLimitKeepsPartialResult;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(1000, 1);
  FGit.StepMs := 400;
  mQuery := Query;
  mQuery.TimeLimitMs := 700;
  mResult := Scan(mQuery);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.TimeLimit, mResult.Stop);
  Assert.AreEqual(2, FGit.LogCalls);
  Assert.AreEqual(TTextHistoryScan.cFirstPart * 3, mResult.Checked);
  Assert.AreEqual(1000, mResult.Total);
  Assert.AreEqual(mResult.Checked, Integer(Length(mResult.Commits)));
  Assert.AreEqual(Int64(800), mResult.ElapsedMs);
end;

procedure TTextHistoryScanTests.ContinuesAfterTimeLimit;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
  mFound: string;
  mCommit: TTextHistoryCommit;
begin
  FGit := TTextScanFakeGit.Create(300, 70);
  FGit.StepMs := 100;
  mQuery := Query;
  mQuery.TimeLimitMs := 1;
  mFound := '';
  repeat
    mResult := Scan(mQuery);
    Assert.IsTrue(mResult.Checked > mQuery.Skip, 'jeder Aufruf kommt voran');
    for mCommit in mResult.Commits do
    begin
      mFound := mFound + mCommit.Summary.Substring(7) + ' ';
    end;
    mQuery.Start := mResult.Start;
    mQuery.Skip := mResult.Checked;
  until mResult.Stop = TTextHistoryStop.None;
  Assert.AreEqual('0 70 140 210 280 ', mFound);
  Assert.AreEqual(300, mResult.Checked);
end;

procedure TTextHistoryScanTests.FirstPartHasProcessTimeout;
var
  mQuery: TTextHistoryQuery;
begin
  FGit := TTextScanFakeGit.Create(1000, 1000);
  FGit.StepMs := 300;
  mQuery := Query;
  mQuery.TimeLimitMs := 1000;
  Scan(mQuery);
  Assert.AreEqual(Cardinal(30000), FGit.Timeouts[0], 'erstes Stück: Zeitlimit des Prozesses');
  Assert.AreEqual(Cardinal(700), FGit.Timeouts[1], 'danach: Rest der Zeitgrenze');
end;

procedure TTextHistoryScanTests.KilledProcessIsTimeLimit;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(100, 10);
  FGit.LogOutcome := TTextHistoryRunOutcome.TimedOut;
  mResult := Scan(Query);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.TimeLimit, mResult.Stop);
  Assert.AreEqual(0, mResult.Checked);
  Assert.AreEqual(100, mResult.Total);
end;

procedure TTextHistoryScanTests.CancelledBetweenParts;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
  mGit: TTextScanFakeGit;
begin
  FGit := TTextScanFakeGit.Create(1000, 1);
  mGit := FGit;
  mQuery := Query;
  mQuery.Cancelled :=
    function: Boolean
    begin
      Result := mGit.LogCalls = 1;
    end;
  mResult := Scan(mQuery);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.Cancelled, mResult.Stop);
  Assert.AreEqual(TTextHistoryScan.cFirstPart, mResult.Checked);
end;

procedure TTextHistoryScanTests.FailedGitFails;
var
  mResult: TTextHistoryResult;
  mQuery: TTextHistoryQuery;
begin
  FGit := TTextScanFakeGit.Create(10, 1);
  FGit.LogOutcome := TTextHistoryRunOutcome.Failed;
  Assert.IsFalse(TTextHistoryScan.Run(Query, FGit.Host, mResult));
  Assert.AreEqual(0, Integer(Length(mResult.Commits)));
  mQuery := Query;
  mQuery.Text := '';
  Assert.IsFalse(TTextHistoryScan.Run(mQuery, FGit.Host, mResult), 'ungültige Anfrage');
end;

procedure TTextHistoryScanTests.NamesShallowClone;
begin
  FGit := TTextScanFakeGit.Create(10, 1);
  FGit.Shallow := True;
  Assert.IsTrue(Scan(Query).Shallow);
end;

procedure TTextHistoryScanTests.NoRevisionsNoLog;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(0, 1);
  mResult := Scan(Query);
  Assert.AreEqual(0, FGit.LogCalls);
  Assert.AreEqual(0, mResult.Total);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.None, mResult.Stop);
end;

initialization
  TDUnitX.RegisterTestFixture(TTextHistoryScanTests);

end.
