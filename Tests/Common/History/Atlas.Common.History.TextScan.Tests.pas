unit Atlas.Common.History.TextScan.Tests;

// Tests des stückweisen Laufs der Suche im Verlauf (#2289) mit einem git im Speicher und einer Uhr, die der Test
// stellt: alle Commits geprüft, Grenze der Treffer, Zeitgrenze mit Teilergebnis, Fortsetzen, zu große Ausgabe,
// Abbruch, Fehler und flacher Klon.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.Contract,
  Atlas.Common.History.TextScan;

type
  /// <summary>git im Speicher: FTotal Commits, neueste zuerst mit den Kennungen aus CommitId; jeder FHitEvery-te
  /// fügt ein Vorkommen von "Foo" hinzu. Jeder Aufruf von git log stellt die Uhr um StepMs und je Commit um
  /// CommitUs weiter; dauert er länger als sein Zeitlimit, endet er damit.</summary>
  TTextScanFakeGit = class
  private
    FTotal: Integer;
    FHitEvery: Integer;
    FStepMs: Integer;
    FCommitUs: Integer;
    FLargeCommit: Integer;
    FFailAfter: Integer;
    FUnborn: Boolean;
    FCalls: Integer;
    FClock: UInt64;
    FLogCalls: Integer;
    FTimeouts: TArray<Cardinal>;
    FShallow: Boolean;
    FMergedBranch: Integer;
    FLogOutcome: TTextHistoryRunOutcome;
    FBytesOutcome: TTextHistoryRunOutcome;
    FBytesCalls: Integer;
    FBytesLimit: Integer;
    function RevisionList(const AArguments: TArray<string>): string;
    function LogText(const AArguments: TArray<string>): string;
    /// <summary>Ende des git log AArguments: gesetzter Fehler, Zeitlimit ATimeoutMs oder zu viel Ausgabe.</summary>
    function LogEnd(const AArguments: TArray<string>; ATimeoutMs: Cardinal): TTextHistoryRunOutcome;
  public
    /// <summary>ATotal Commits, jeder AHitEvery-te (ab dem ersten) ist ein Treffer.</summary>
    constructor Create(ATotal, AHitEvery: Integer);
    /// <summary>Kennung des Commits AIndex (0 = neuester).</summary>
    class function CommitId(AIndex: Integer): string; static;
    /// <summary>Beantwortet rev-list, rev-parse und log.</summary>
    function Run(const AArguments: TArray<string>; ATimeoutMs: Cardinal; out AText: string): TTextHistoryRunOutcome;
    /// <summary>Beantwortet das zweite git log der Suche nach Umlauten: „Größe“ kommt im Commit hinter jedem Treffer
    /// von Run dazu.</summary>
    function RunBytes(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
      out AText: string): TTextHistoryRunOutcome;
    /// <summary>Zugang für TTextHistoryScan mit einem Zeitlimit von 30 Sekunden je Aufruf.</summary>
    function Host: TTextHistoryHost;
    /// <summary>HEAD ist ein Merge (cMerge): Die ersten so vielen Commits gehören dem einen Zweig, die übrigen dem
    /// anderen; 0 = gerader Verlauf, HEAD ist der erste Commit.</summary>
    property MergedBranch: Integer read FMergedBranch write FMergedBranch;
    property StepMs: Integer read FStepMs write FStepMs;
    /// <summary>Dauer je Commit in Mikrosekunden.</summary>
    property CommitUs: Integer read FCommitUs write FCommitUs;
    /// <summary>Der Unterschied dieses Commits ist zu groß für den Prozessläufer; -1 ohne.</summary>
    property LargeCommit: Integer read FLargeCommit write FLargeCommit;
    /// <summary>So viele Aufrufe von git log gelingen, der nächste scheitert; 0 = alle gelingen.</summary>
    property FailAfter: Integer read FFailAfter write FFailAfter;
    /// <summary>Repository ohne Commit: rev-list und HEAD scheitern.</summary>
    property Unborn: Boolean read FUnborn write FUnborn;
    /// <summary>Alle Aufrufe von git.</summary>
    property Calls: Integer read FCalls;
    property Shallow: Boolean read FShallow write FShallow;
    property LogOutcome: TTextHistoryRunOutcome read FLogOutcome write FLogOutcome;
    property LogCalls: Integer read FLogCalls;
    /// <summary>Ende von RunBytes, wenn der Aufruf mehr als BytesLimit Commits nennt.</summary>
    property BytesOutcome: TTextHistoryRunOutcome read FBytesOutcome write FBytesOutcome;
    property BytesLimit: Integer read FBytesLimit write FBytesLimit;
    property BytesCalls: Integer read FBytesCalls;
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
    /// <summary>Ist HEAD ein Merge, fehlt er in der Liste: Fortgesetzt wird trotzdem über beide Zweige.</summary>
    [Test]
    procedure ContinuesBehindMerge;
    /// <summary>Ein begonnenes Stück darf das Zeitlimit des Prozesses nutzen: Seine Arbeit geht nicht am Rest der
    /// Zeitgrenze verloren.</summary>
    [Test]
    procedure StartedPartHasProcessTimeout;
    /// <summary>Zeitscheiben wie in der Suchleiste: Kein git wird abgebrochen, und wer PartSize mitgibt, beginnt nicht
    /// wieder klein.</summary>
    [Test]
    procedure SlicesLoseNoWork;
    /// <summary>Kein Aufruf läuft über das Ende der Anfrage hinaus.</summary>
    [Test]
    procedure RequestLimitBoundsProcesses;
    /// <summary>Wird git am Zeitlimit beendet, schlägt das Ergebnis ein halbes Stück vor.</summary>
    [Test]
    procedure KilledPartIsHalved;
    /// <summary>Zu viel Ausgabe: Das Stück wird geteilt, kein Commit fällt aus.</summary>
    [Test]
    procedure TooLargePartIsSplit;
    /// <summary>Ein einzelner zu großer Commit ist ein Treffer ohne Zahlen, kein Fehler.</summary>
    [Test]
    procedure TooLargeCommitIsUncounted;
    /// <summary>Auch an einem Commit, dessen Unterschied nicht in die Zeit passt, bleibt die Suche nicht stehen.
    /// </summary>
    [Test]
    procedure TooSlowCommitIsUncounted;
    /// <summary>Bricht git am Zeitlimit ab, ist das ein Teilergebnis und kein Fehler.</summary>
    [Test]
    procedure KilledProcessIsTimeLimit;
    [Test]
    procedure CancelledBetweenParts;
    [Test]
    procedure FailedGitFails;
    /// <summary>Scheitert git nach dem ersten Stück, bleiben dessen Treffer.</summary>
    [Test]
    procedure FailureKeepsResult;
    /// <summary>Muster, das git nicht kennt: Meldung ohne einen Aufruf von git.</summary>
    [Test]
    procedure RejectedPatternRunsNoGit;
    /// <summary>Repository ohne Commit: nichts zu prüfen statt gescheitert.</summary>
    [Test]
    procedure UnbornRepositoryIsEmpty;
    /// <summary>Flacher Klon: ältere Commits fehlen, das Ergebnis nennt es.</summary>
    [Test]
    procedure NamesShallowClone;
    /// <summary>Ohne Commit zum Pfad endet der Lauf ohne git log.</summary>
    [Test]
    procedure NoRevisionsNoLog;
    /// <summary>Umlaute im Suchtext: Treffer beider Aufrufe in der Reihenfolge der Commits.</summary>
    [Test]
    procedure UmlautsAddAnsiCommits;
    /// <summary>Ohne Umlaute bleibt es bei einem Aufruf.</summary>
    [Test]
    procedure AsciiRunsOnce;
    /// <summary>Scheitert der zweite Aufruf, gelten die Treffer des ersten, und das Ergebnis nennt es.</summary>
    [Test]
    procedure FailedBytesKeepResult;
    /// <summary>Host ohne RunBytes: wie ein gescheiterter zweiter Aufruf.</summary>
    [Test]
    procedure HostWithoutBytesIsNamed;
    /// <summary>Zu viel Ausgabe im zweiten Aufruf: kleinere Stücke, kein Commit fällt aus.</summary>
    [Test]
    procedure TooLargeBytesAreSplit;
    /// <summary>Auch ein einzelner Commit ist zu groß: Die Suche geht weiter und nennt es.</summary>
    [Test]
    procedure TooLargeBytesOfOneCommit;
    [Test]
    procedure CancelledInBytes;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Kennung des Merges an der Spitze.</summary>
  cMerge = 'bead0001';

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
  FLargeCommit := -1;
end;

class function TTextScanFakeGit.CommitId(AIndex: Integer): string;
begin
  Result := LowerCase(IntToHex($A000000 + AIndex, 8));
end;

function TTextScanFakeGit.RevisionList(const AArguments: TArray<string>): string;
var
  mIndex, mLast: Integer;
begin
  Result := '';
  mLast := FTotal - 1;
  if (FMergedBranch > 0) and (AArguments[High(AArguments)] = CommitId(0)) then
  begin
    mLast := FMergedBranch - 1;
  end;
  for mIndex := 0 to mLast do
  begin
    Result := Result + CommitId(mIndex) + #10;
  end;
end;

function TTextScanFakeGit.LogEnd(const AArguments: TArray<string>; ATimeoutMs: Cardinal): TTextHistoryRunOutcome;
var
  mArgument: string;
  mCount: Integer;
  mDuration: Cardinal;
begin
  mCount := 0;
  for mArgument in AArguments do
  begin
    if StartsStr('0a', mArgument) then
    begin
      Inc(mCount);
    end;
  end;
  mDuration := Cardinal(FStepMs + mCount * FCommitUs div 1000);
  if MatchStr('--name-status', AArguments) then
  begin
    mDuration := Cardinal(FStepMs);
  end;
  Result := FLogOutcome;
  if (FFailAfter > 0) and (FLogCalls > FFailAfter) then
  begin
    Result := TTextHistoryRunOutcome.Failed;
  end
  else if mDuration > ATimeoutMs then
  begin
    mDuration := ATimeoutMs;
    Result := TTextHistoryRunOutcome.TimedOut;
  end
  else if (FLargeCommit >= 0) and MatchStr(CommitId(FLargeCommit), AArguments) and
    not MatchStr('--name-status', AArguments) then
  begin
    Result := TTextHistoryRunOutcome.TooLarge;
  end;
  Inc(FClock, mDuration);
end;

function TTextScanFakeGit.LogText(const AArguments: TArray<string>): string;
var
  mArgument: string;
  mIndex: Integer;
begin
  Result := '';
  if MatchStr('--name-status', AArguments) then
  begin
    Exit(#$1E + CommitId(FLargeCommit) + #$1F'anna'#$1F'1793786400'#$1F'Riesig'#$1F#10#10'M'#9'A.pas'#10);
  end;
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
  Inc(FCalls);
  Result := TTextHistoryRunOutcome.Ok;
  if FUnborn and ((AArguments[0] = 'rev-list') or MatchStr('--verify', AArguments)) then
  begin
    AText := 'fatal: bad revision ''HEAD''';
    Result := TTextHistoryRunOutcome.Failed;
  end
  else if AArguments[0] = 'rev-list' then
  begin
    AText := RevisionList(AArguments);
  end
  else if MatchStr('--verify', AArguments) then
  begin
    AText := IfThen(FMergedBranch > 0, cMerge, CommitId(0)) + #10;
  end
  else if AArguments[0] = 'rev-parse' then
  begin
    AText := IfThen(FShallow, 'true', 'false') + #10;
  end
  else
  begin
    Inc(FLogCalls);
    FTimeouts := FTimeouts + [ATimeoutMs];
    Result := LogEnd(AArguments, ATimeoutMs);
    case Result of
      TTextHistoryRunOutcome.Ok:
        AText := LogText(AArguments);
      TTextHistoryRunOutcome.Failed:
        AText := 'fatal: Absicht';
    end;
  end;
end;

function TTextScanFakeGit.RunBytes(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
  out AText: string): TTextHistoryRunOutcome;
var
  mArgument: string;
  mIndex, mCount: Integer;
begin
  AText := '';
  Inc(FBytesCalls);
  mCount := 0;
  for mArgument in AArguments do
  begin
    if StartsStr('0a', mArgument) then
    begin
      Inc(mCount);
      mIndex := StrToInt('$' + mArgument) - $A000000;
      if mIndex mod FHitEvery = 1 then
      begin
        AText := AText + #$1E + mArgument + #$1F'anna'#$1F'1793786400'#$1F'Commit ' + IntToStr(mIndex) + #$1F#10#10 +
          'diff --git a/Ansi.pas b/Ansi.pas'#10'--- a/Ansi.pas'#10'+++ b/Ansi.pas'#10'@@ -0,0 +1 @@'#10'+Größe'#10;
      end;
    end;
  end;
  Result := TTextHistoryRunOutcome.Ok;
  if mCount > FBytesLimit then
  begin
    Result := FBytesOutcome;
  end;
  if Result <> TTextHistoryRunOutcome.Ok then
  begin
    AText := 'fatal: Absicht';
  end;
end;

function TTextScanFakeGit.Host: TTextHistoryHost;
begin
  Result := Default(TTextHistoryHost);
  Result.Run := Run;
  Result.RunBytes := RunBytes;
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
  Assert.AreEqual(1, FGit.LogCalls, 'das doppelte Stück dauerte länger als der Rest');
  Assert.AreEqual(TTextHistoryScan.cFirstPart, mResult.Checked);
  Assert.AreEqual(1000, mResult.Total);
  Assert.AreEqual(mResult.Checked, Integer(Length(mResult.Commits)));
  Assert.AreEqual(Int64(400), mResult.ElapsedMs);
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

procedure TTextHistoryScanTests.ContinuesBehindMerge;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(40, 10);
  FGit.MergedBranch := 15;
  mQuery := Query;
  mQuery.Limit := 2;
  mResult := Scan(mQuery);
  Assert.AreEqual(cMerge, mResult.Start);
  Assert.AreEqual(11, mResult.Checked);
  mQuery.Start := mResult.Start;
  mQuery.Skip := mResult.Checked;
  mResult := Scan(mQuery);
  Assert.AreEqual(2, Integer(Length(mResult.Commits)));
  Assert.AreEqual('Commit 20', mResult.Commits[0].Summary, 'auch der andere Zweig');
  Assert.AreEqual(40, mResult.Total);
  Assert.AreEqual(cMerge, mResult.Start);
end;

procedure TTextHistoryScanTests.StartedPartHasProcessTimeout;
var
  mQuery: TTextHistoryQuery;
begin
  FGit := TTextScanFakeGit.Create(1000, 1000);
  FGit.StepMs := 300;
  mQuery := Query;
  mQuery.TimeLimitMs := 1000;
  Scan(mQuery);
  Assert.AreEqual(2, FGit.LogCalls);
  Assert.AreEqual(Cardinal(30000), FGit.Timeouts[0], 'erstes Stück');
  Assert.AreEqual(Cardinal(30000), FGit.Timeouts[1], 'und jedes weitere');
end;

procedure TTextHistoryScanTests.SlicesLoseNoWork;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
  mFound: Integer;
begin
  FGit := TTextScanFakeGit.Create(700, 7);
  FGit.StepMs := 100;
  FGit.CommitUs := 5000;
  mQuery := Query;
  mQuery.TimeLimitMs := 1500;
  mFound := 0;
  repeat
    mResult := Scan(mQuery);
    Assert.IsTrue(mResult.Checked > mQuery.Skip, 'jede Zeitscheibe kommt voran');
    Inc(mFound, Length(mResult.Commits));
    mQuery.Start := mResult.Start;
    mQuery.Skip := mResult.Checked;
    mQuery.PartSize := mResult.PartSize;
  until mResult.Stop = TTextHistoryStop.None;
  Assert.AreEqual(100, mFound);
  Assert.IsTrue(FGit.LogCalls <= 5, Format('%d Aufrufe', [FGit.LogCalls]));
end;

procedure TTextHistoryScanTests.RequestLimitBoundsProcesses;
var
  mQuery: TTextHistoryQuery;
  mTimeout: Cardinal;
  mUsed: Cardinal;
begin
  FGit := TTextScanFakeGit.Create(1000, 1000);
  FGit.StepMs := 3000;
  mQuery := Query;
  mQuery.RequestLimitMs := 8000;
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.TimeLimit, Scan(mQuery).Stop);
  mUsed := 0;
  for mTimeout in FGit.Timeouts do
  begin
    Assert.IsTrue(mUsed + mTimeout <= 8000, Format('%d ms nach %d ms', [mTimeout, mUsed]));
    Inc(mUsed, 3000);
  end;
end;

procedure TTextHistoryScanTests.KilledPartIsHalved;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(200, 10);
  FGit.CommitUs := 300000;
  mQuery := Query;
  mQuery.TimeLimitMs := 1500;
  mQuery.RequestLimitMs := 8000;
  mResult := Scan(mQuery);
  Assert.AreEqual(0, mResult.Checked, '50 Commits dauern 15 s');
  Assert.AreEqual(TTextHistoryScan.cFirstPart div 2, mResult.PartSize);
  mQuery.PartSize := mResult.PartSize;
  Assert.AreEqual(TTextHistoryScan.cFirstPart div 2, Scan(mQuery).Checked, 'das halbe Stück passt');
end;

procedure TTextHistoryScanTests.TooLargePartIsSplit;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(400, 60);
  FGit.LargeCommit := 120;
  mResult := Scan(Query);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.None, mResult.Stop);
  Assert.AreEqual(400, mResult.Checked);
  Assert.AreEqual(7, Integer(Length(mResult.Commits)), 'Commits 0, 60 … 360');
  Assert.AreEqual('Commit 60', mResult.Commits[1].Summary);
  Assert.AreEqual('Riesig', mResult.Commits[2].Summary);
  Assert.AreEqual('Commit 180', mResult.Commits[3].Summary);
end;

procedure TTextHistoryScanTests.TooLargeCommitIsUncounted;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(1, 1);
  FGit.LargeCommit := 0;
  mResult := Scan(Query);
  Assert.AreEqual(1, mResult.Checked);
  Assert.IsTrue(mResult.Commits[0].Uncounted);
  Assert.AreEqual(0, mResult.Commits[0].Added);
  Assert.AreEqual('A.pas', mResult.Commits[0].Files[0].Path);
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

procedure TTextHistoryScanTests.TooSlowCommitIsUncounted;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(1, 1);
  FGit.LargeCommit := 0;
  FGit.CommitUs := 20000000;
  mQuery := Query;
  mQuery.TimeLimitMs := 1500;
  mQuery.RequestLimitMs := 8000;
  mResult := Scan(mQuery);
  Assert.AreEqual(1, mResult.Checked);
  Assert.IsTrue(mResult.Commits[0].Uncounted);
  Assert.AreEqual(Cardinal(4000), FGit.Timeouts[0], 'die Hälfte bleibt für die Dateien');
  Assert.AreEqual(Int64(4000), mResult.ElapsedMs);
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
  Assert.AreEqual('fatal: Absicht', mResult.Error);
  mQuery := Query;
  mQuery.Text := '';
  Assert.IsFalse(TTextHistoryScan.Run(mQuery, FGit.Host, mResult), 'ungültige Anfrage');
end;

procedure TTextHistoryScanTests.FailureKeepsResult;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(200, 10);
  FGit.FailAfter := 1;
  mResult := Scan(Query);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.Failed, mResult.Stop);
  Assert.AreEqual(5, Integer(Length(mResult.Commits)));
  Assert.AreEqual(TTextHistoryScan.cFirstPart, mResult.Checked);
  Assert.AreEqual('fatal: Absicht', mResult.Error);
end;

procedure TTextHistoryScanTests.RejectedPatternRunsNoGit;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(10, 1);
  mQuery := Query;
  mQuery.Mode := TTextHistoryMode.Regex;
  mQuery.Text := 'Foo(?!Bar)';
  Assert.IsFalse(TTextHistoryScan.Run(mQuery, FGit.Host, mResult));
  Assert.IsTrue(mResult.Error.Contains('(?!'), mResult.Error);
  Assert.AreEqual(0, FGit.Calls);
end;

procedure TTextHistoryScanTests.UnbornRepositoryIsEmpty;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(0, 1);
  FGit.Unborn := True;
  mResult := Scan(Query);
  Assert.AreEqual(0, mResult.Total);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.None, mResult.Stop);
  Assert.AreEqual('', mResult.Error);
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

/// <summary>Titel der Treffer in AResult ohne „Commit “.</summary>
function Numbers(const AResult: TTextHistoryResult): string;
var
  mCommit: TTextHistoryCommit;
begin
  Result := '';
  for mCommit in AResult.Commits do
  begin
    Result := Result + mCommit.Summary.Substring(7) + ' ';
  end;
end;

/// <summary>Suche nach „Größe“.</summary>
function UmlautQuery: TTextHistoryQuery;
begin
  Result := Query;
  Result.Text := 'Größe';
end;

procedure TTextHistoryScanTests.UmlautsAddAnsiCommits;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(130, 60);
  mResult := Scan(UmlautQuery);
  Assert.AreEqual('0 1 60 61 120 121 ', Numbers(mResult));
  Assert.AreEqual('Ansi.pas', mResult.Commits[1].Files[0].Path);
  Assert.AreEqual(1, mResult.Commits[1].Added);
  Assert.AreEqual(FGit.LogCalls, FGit.BytesCalls, 'je Stück ein zweiter Aufruf');
  Assert.IsFalse(mResult.AnsiMissed);
  Assert.AreEqual(130, mResult.Checked);
end;

procedure TTextHistoryScanTests.AsciiRunsOnce;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(130, 60);
  mResult := Scan(Query);
  Assert.AreEqual(0, FGit.BytesCalls);
  Assert.IsFalse(mResult.AnsiMissed);
end;

procedure TTextHistoryScanTests.FailedBytesKeepResult;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(130, 60);
  FGit.BytesOutcome := TTextHistoryRunOutcome.Failed;
  mResult := Scan(UmlautQuery);
  Assert.AreEqual('0 60 120 ', Numbers(mResult));
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.None, mResult.Stop);
  Assert.IsTrue(mResult.AnsiMissed);
  Assert.AreEqual(1, FGit.BytesCalls, 'was git nicht kann, wird nicht wiederholt');
  Assert.AreEqual('', mResult.Error);
end;

procedure TTextHistoryScanTests.HostWithoutBytesIsNamed;
var
  mQuery: TTextHistoryQuery;
  mHost: TTextHistoryHost;
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(130, 60);
  mHost := FGit.Host;
  mHost.RunBytes := nil;
  Assert.IsTrue(TTextHistoryScan.Run(UmlautQuery, mHost, mResult));
  Assert.AreEqual('0 60 120 ', Numbers(mResult));
  Assert.IsTrue(mResult.AnsiMissed);
  Assert.IsTrue(TTextHistoryScan.Run(Query, mHost, mResult));
  Assert.IsFalse(mResult.AnsiMissed, 'ohne Umlaute fehlt nichts');
  mQuery := Query;
  mQuery.Text := 'Gr.ße';
  mQuery.Mode := TTextHistoryMode.Regex;
  Assert.IsTrue(TTextHistoryScan.Run(mQuery, mHost, mResult));
  Assert.IsTrue(mResult.AnsiMissed);
end;

procedure TTextHistoryScanTests.TooLargeBytesAreSplit;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(130, 60);
  FGit.BytesOutcome := TTextHistoryRunOutcome.TooLarge;
  FGit.BytesLimit := 10;
  mResult := Scan(UmlautQuery);
  Assert.AreEqual('0 1 60 61 120 121 ', Numbers(mResult));
  Assert.IsFalse(mResult.AnsiMissed);
  Assert.AreEqual(130, mResult.Checked);
end;

procedure TTextHistoryScanTests.TooLargeBytesOfOneCommit;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(20, 60);
  FGit.BytesOutcome := TTextHistoryRunOutcome.TooLarge;
  mResult := Scan(UmlautQuery);
  Assert.AreEqual('0 ', Numbers(mResult));
  Assert.IsTrue(mResult.AnsiMissed);
  Assert.AreEqual(20, mResult.Checked);
end;

procedure TTextHistoryScanTests.CancelledInBytes;
var
  mResult: TTextHistoryResult;
begin
  FGit := TTextScanFakeGit.Create(130, 60);
  FGit.BytesOutcome := TTextHistoryRunOutcome.Cancelled;
  mResult := Scan(UmlautQuery);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.Cancelled, mResult.Stop);
  Assert.AreEqual(0, mResult.Checked);
end;

initialization
  TDUnitX.RegisterTestFixture(TTextHistoryScanTests);

end.
