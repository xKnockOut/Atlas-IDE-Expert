/// <summary>Stückweiser Lauf der Suche im Verlauf (#2289): Treffer bis zu einer Grenze, mit der Zahl der geprüften
/// Commits.</summary>
/// <remarks>
/// Stückweiser Lauf der Suche im Verlauf (#2289). git log -S nennt nur Treffer; wie viele Commits es schon geprüft hat,
/// verrät es nicht, und am Zeitlimit wäre alles verloren. Deshalb zuerst die Liste der Commits, dann ihr Unterschied
/// in Stücken (git log --no-walk):
///
///   - Das erste Stück hat cFirstPart Commits, jedes weitere doppelt so viele bis cMaxPart (die Kennungen eines Stücks
///     passen damit in eine Befehlszeile von Windows). Der erste Treffer kommt früh, die Zahl der Prozesse bleibt
///     klein. Wer fortsetzt, gibt PartSize des Ergebnisses mit und beginnt nicht wieder klein.
///   - Zwischen den Stücken gelten Abbruch und Zeitgrenze. Ein Stück beginnt nur, wenn es nach der Dauer des letzten
///     noch in die Zeitgrenze passt; begonnen darf es das Zeitlimit des Prozesses nutzen (höchstens bis RequestLimitMs
///     der Anfrage), seine Arbeit geht also nicht am Rest der Zeitgrenze verloren. Kann niemand fortsetzen (Anfrage
///     ohne eigene Zeitgrenze), wird das letzte Stück auf die übrige Zeit gekürzt.
///   - Beendet das Zeitlimit einen Prozess, zählt sein Stück als nicht geprüft, und PartSize nennt die halbe Größe.
///   - Ist die Ausgabe eines Stücks zu groß für den Prozessläufer, wird es geteilt, bis der große Commit allein steht.
///     Von ihm werden nur die Dateien gelesen, die Vorkommen bleiben ungezählt; ebenso, wenn er allein mehr als die
///     halbe Zeit eines Aufrufs braucht. So bleibt die Suche an keinem Commit stehen.
///   - Scheitert git unterwegs, bleiben die bisherigen Treffer (TTextHistoryStop.Failed).
///   - Enthält der Suchtext Umlaute, sucht ein zweiter Aufruf je Stück danach auch in ANSI-Units
///     (TTextHistory.BytesArguments). Geht das nicht (AnsiMissed), gilt das Ergebnis des ersten allein.
///
/// Prozesse startet der Host (TTextHistoryHost.Run und RunBytes), das Feature selbst keine.</remarks>
unit Atlas.Common.History.TextScan;

interface

uses
  System.SysUtils,
  Atlas.Common.History.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Ende eines git-Aufrufs: Ok mit Ausgabe, am Zeitlimit beendet, abgebrochen, mehr Ausgabe als der
  /// Prozessläufer annimmt oder gescheitert.</summary>
  TTextHistoryRunOutcome = (Ok, TimedOut, Cancelled, TooLarge, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Führt git mit AArguments aus und liefert die Ausgabe in AText, bei Failed die Meldung von git.
  /// </summary>
  TTextHistoryRun = reference to function(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
    out AText: string): TTextHistoryRunOutcome;

  /// <summary>Was der Lauf vom Host braucht.</summary>
  TTextHistoryHost = record
    Run: TTextHistoryRun;
    /// <summary>Wie Run, git vergleicht dabei einzelne Bytes statt Zeichen (LC_ALL=C); nil, wenn der Host das nicht
    /// kann.</summary>
    RunBytes: TTextHistoryRun;
    /// <summary>Fortlaufende Zeit in ms (TThread.GetTickCount64).</summary>
    Clock: TFunc<UInt64>;
    /// <summary>Zeitlimit eines git-Aufrufs in ms; ohne Zeitgrenze in der Anfrage auch das der ganzen Suche.
    /// </summary>
    TimeoutMs: Cardinal;
  end;

  TTextHistoryScan = class
  public const
    /// <summary>Commits im ersten Stück.</summary>
    cFirstPart = 50;
    /// <summary>Höchstzahl der Commits eines Stücks: 400 Kennungen zu 40 Zeichen sind 16 KB, die Befehlszeile von
    /// Windows fasst 32 KB.</summary>
    cMaxPart = 400;
    /// <summary>Kleinstes Stück, für das sich am Ende der Zeit noch ein Aufruf lohnt.</summary>
    cLastPart = 10;
  public
    /// <summary>Sucht nach AQuery ab AQuery.Start hinter AQuery.Skip geprüften Commits. False bei ungültiger Anfrage
    /// oder wenn git scheitert, bevor ein Commit geprüft ist; dann nennt AResult nur den Grund (Error).</summary>
    class function Run(const AQuery: TTextHistoryQuery; const AHost: TTextHistoryHost;
      out AResult: TTextHistoryResult): Boolean; static;
  end;

implementation

uses
  System.Math,
  Atlas.Common.History.Commits,
  Atlas.Common.History.TextSearch;

type
  /// <summary>Ein Lauf: Zeit, Liste der Commits und das wachsende Ergebnis.</summary>
  TScanRun = class
  private
    FQuery: TTextHistoryQuery;
    FHost: TTextHistoryHost;
    FBegin: UInt64;
    FRevisions: TArray<TTextHistoryRevision>;
    FResult: TTextHistoryResult;
    /// <summary>Größe des nächsten Stücks, solange keins geteilt wird.</summary>
    FSize: Integer;
    /// <summary>Die Commits ab Checked bis hierhin haben zusammen zu viel Ausgabe; 0 ohne.</summary>
    FLargeEnd: Integer;
    /// <summary>In ANSI-Units lässt sich nach dem Suchtext nicht suchen: git oder der Host kann es nicht, oder er
    /// enthält keine Umlaute.</summary>
    FNoAnsi: Boolean;
    /// <summary>Vergangene Zeit in ms.</summary>
    function Elapsed: Int64;
    /// <summary>Rest der Zeitgrenze in ms; 0 oder weniger, wenn sie erreicht ist.</summary>
    function Remaining: Int64;
    /// <summary>Zeitlimit für den nächsten Aufruf von git in ms.</summary>
    function ProcessTimeout: Cardinal;
    function IsCancelled: Boolean;
    /// <summary>Hat das Repository noch keinen Commit? Dann fehlt HEAD, obwohl git da ist.</summary>
    function IsUnborn: Boolean;
    /// <summary>Hält HEAD in FQuery.Start fest, wenn die Anfrage keinen Commit nennt: Ein Merge an der Spitze fehlt in
    /// der Liste, ihr erster Eintrag stünde nur für einen der Zweige. Unverändert, wenn git HEAD nicht nennt.
    /// </summary>
    procedure ResolveStart;
    /// <summary>Liest die Liste der Commits und ob der Klon flach ist.</summary>
    function ReadRevisions: TTextHistoryRunOutcome;
    /// <summary>Commits im nächsten Stück, höchstens so viele wie noch ungeprüft.</summary>
    function PartCount: Integer;
    /// <summary>Treffer unter den Commits ARevisions in höchstens ATimeoutMs; ANamesOnly: nur die Dateien, ohne
    /// Zahlen.</summary>
    function ReadCommits(const ARevisions: TArray<TTextHistoryRevision>; ANamesOnly: Boolean; ATimeoutMs: Cardinal;
      out ACommits: TArray<TTextHistoryCommit>): TTextHistoryRunOutcome;
    /// <summary>Ergänzt ACommits um Treffer aus ANSI-Units unter den Commits ARevisions; nichts bei einem Suchtext ohne
    /// Umlaute. Mehr als ein Commit darf an Zeit oder Ausgabe scheitern, dann wird das Stück geteilt.</summary>
    function AddAnsiCommits(const ARevisions: TArray<TTextHistoryRevision>;
      var ACommits: TArray<TTextHistoryCommit>): TTextHistoryRunOutcome;
    /// <summary>Sucht in den ACount Commits ab Checked und nimmt die Treffer auf.</summary>
    function RunPart(ACount: Integer): TTextHistoryRunOutcome;
    /// <summary>Kürzt auf die Höchstzahl der Treffer. True, wenn der Lauf damit endet.</summary>
    function LimitReached: Boolean;
    /// <summary>Hat das nächste Stück noch Zeit, wenn das letzte mit ACount Commits ADuration ms brauchte?</summary>
    function HasTimeForNext(ACount: Integer; ADuration: Int64): Boolean;
    /// <summary>Stellt nach dem Stück mit ACount Commits und dem Ende AOutcome die Größe der nächsten ein. True, wenn
    /// der Lauf weitergeht.</summary>
    function Adjust(ACount: Integer; AOutcome: TTextHistoryRunOutcome): Boolean;
    /// <summary>Prüft Stück für Stück bis zum Ende oder bis zu einer Grenze.</summary>
    function RunParts: TTextHistoryRunOutcome;
    /// <summary>Hält das vorzeitige Ende AOutcome fest. False bei einem Fehler, bevor ein Commit geprüft ist.
    /// </summary>
    function Finish(AOutcome: TTextHistoryRunOutcome): Boolean;
  public
    constructor Create(const AQuery: TTextHistoryQuery; const AHost: TTextHistoryHost);
    /// <summary>Führt den Lauf aus. False, wenn git scheitert, bevor ein Commit geprüft ist.</summary>
    function Execute(out AResult: TTextHistoryResult): Boolean;
  end;

constructor TScanRun.Create(const AQuery: TTextHistoryQuery; const AHost: TTextHistoryHost);
begin
  inherited Create;
  FQuery := AQuery;
  FHost := AHost;
  FBegin := AHost.Clock();
  FSize := TTextHistoryScan.cFirstPart;
  if AQuery.PartSize > 0 then
  begin
    FSize := Min(AQuery.PartSize, TTextHistoryScan.cMaxPart);
  end;
end;

function TScanRun.Elapsed: Int64;
begin
  Result := Int64(FHost.Clock() - FBegin);
end;

function TScanRun.Remaining: Int64;
begin
  Result := FQuery.TimeLimitMs;
  if Result <= 0 then
  begin
    Result := FHost.TimeoutMs;
  end;
  if FQuery.RequestLimitMs > 0 then
  begin
    Result := Min(Result, Int64(FQuery.RequestLimitMs));
  end;
  Result := Result - Elapsed;
end;

function TScanRun.ProcessTimeout: Cardinal;
begin
  Result := FHost.TimeoutMs;
  if FQuery.RequestLimitMs > 0 then
  begin
    Result := Cardinal(EnsureRange(FQuery.RequestLimitMs - Elapsed, 1, Int64(FHost.TimeoutMs)));
  end;
end;

function TScanRun.IsCancelled: Boolean;
begin
  Result := Assigned(FQuery.Cancelled) and FQuery.Cancelled();
end;

function TScanRun.IsUnborn: Boolean;
var
  mText: string;
begin
  Result := (FHost.Run(TArray<string>.Create('rev-parse', '--verify', '--quiet', 'HEAD'), ProcessTimeout,
    mText) = TTextHistoryRunOutcome.Failed) and
    (FHost.Run(TArray<string>.Create('rev-parse', '--git-dir'), ProcessTimeout, mText) = TTextHistoryRunOutcome.Ok);
end;

procedure TScanRun.ResolveStart;
var
  mText: string;
begin
  if (FQuery.Start = '') and (FHost.Run(TArray<string>.Create('rev-parse', '--verify', '--quiet', 'HEAD'),
    ProcessTimeout, mText) = TTextHistoryRunOutcome.Ok) then
  begin
    FQuery.Start := Trim(mText);
  end;
end;

function TScanRun.ReadRevisions: TTextHistoryRunOutcome;
var
  mText: string;
begin
  ResolveStart;
  Result := FHost.Run(TTextHistory.RevisionArguments(FQuery), ProcessTimeout, mText);
  if Result <> TTextHistoryRunOutcome.Ok then
  begin
    FResult.Error := mText;
    if (Result = TTextHistoryRunOutcome.Failed) and (FQuery.Start = '') and IsUnborn then
    begin
      Result := TTextHistoryRunOutcome.Ok;
    end;
    Exit;
  end;
  FRevisions := TTextHistory.ParseRevisions(FQuery, mText);
  FResult.Total := Length(FRevisions);
  FResult.Checked := Min(FQuery.Skip, FResult.Total);
  if FResult.Total > 0 then
  begin
    FResult.Start := FQuery.Start;
    if FResult.Start = '' then
    begin
      FResult.Start := FRevisions[0].Id;
    end;
  end;
  Result := FHost.Run(TArray<string>.Create('rev-parse', '--is-shallow-repository'), ProcessTimeout, mText);
  FResult.Shallow := SameText(Trim(mText), 'true');
end;

function TScanRun.PartCount: Integer;
begin
  Result := FSize;
  if FLargeEnd > FResult.Checked then
  begin
    Result := Max(1, (FLargeEnd - FResult.Checked) div 2);
  end;
  Result := Min(Result, FResult.Total - FResult.Checked);
end;

function TScanRun.AddAnsiCommits(const ARevisions: TArray<TTextHistoryRevision>;
  var ACommits: TArray<TTextHistoryCommit>): TTextHistoryRunOutcome;
var
  mText: string;
  mArguments: TArray<string>;
  mFound: TArray<TTextHistoryCommit>;
begin
  Result := TTextHistoryRunOutcome.Ok;
  if FNoAnsi then
  begin
    Exit;
  end;
  mArguments := TTextHistory.BytesArguments(FQuery, ARevisions);
  if (mArguments = nil) or not Assigned(FHost.RunBytes) then
  begin
    FNoAnsi := True;
    FResult.AnsiMissed := TTextHistory.DependsOnEncoding(FQuery);
    Exit;
  end;
  Result := FHost.RunBytes(mArguments, ProcessTimeout, mText);
  if Result = TTextHistoryRunOutcome.Ok then
  begin
    mFound := TTextHistory.EvaluateBytes(TSymbolCommits.ParseLineLog(mText), FQuery);
    if FQuery.Path <> '' then
    begin
      mFound := TTextHistory.OfFile(mFound, ARevisions);
    end;
    ACommits := TTextHistory.AddMissing(ACommits, mFound, ARevisions);
  end
  else if (Result = TTextHistoryRunOutcome.Failed) or
    ((Result <> TTextHistoryRunOutcome.Cancelled) and (Length(ARevisions) = 1)) then
  begin
    // Das Ergebnis des ersten Aufrufs gilt trotzdem. An einem einzelnen großen Commit endet die Suche nicht.
    FNoAnsi := Result = TTextHistoryRunOutcome.Failed;
    FResult.AnsiMissed := True;
    Result := TTextHistoryRunOutcome.Ok;
  end;
end;

function TScanRun.ReadCommits(const ARevisions: TArray<TTextHistoryRevision>; ANamesOnly: Boolean;
  ATimeoutMs: Cardinal; out ACommits: TArray<TTextHistoryCommit>): TTextHistoryRunOutcome;
var
  mText: string;
  mLog: TArray<TSymbolLineCommit>;
begin
  ACommits := nil;
  Result := FHost.Run(TTextHistory.LogArguments(FQuery, ARevisions, ANamesOnly), ATimeoutMs, mText);
  if Result <> TTextHistoryRunOutcome.Ok then
  begin
    FResult.Error := mText;
    Exit;
  end;
  mLog := TSymbolCommits.ParseLineLog(mText);
  if ANamesOnly then
  begin
    ACommits := TTextHistory.EvaluateNames(mLog);
  end
  else
  begin
    ACommits := TTextHistory.Evaluate(mLog, FQuery);
  end;
  if FQuery.Path <> '' then
  begin
    ACommits := TTextHistory.OfFile(ACommits, ARevisions);
  end;
end;

function TScanRun.RunPart(ACount: Integer): TTextHistoryRunOutcome;
var
  mRevisions: TArray<TTextHistoryRevision>;
  mCommits: TArray<TTextHistoryCommit>;
  mTimeoutMs: Cardinal;
begin
  mRevisions := Copy(FRevisions, FResult.Checked, ACount);
  mTimeoutMs := ProcessTimeout;
  if ACount = 1 then
  begin
    // Kleiner geht es nicht: die andere Hälfte für die Dateien ohne Zahlen aufheben.
    mTimeoutMs := (mTimeoutMs + 1) div 2;
  end;
  Result := ReadCommits(mRevisions, False, mTimeoutMs, mCommits);
  if (ACount = 1) and (Result in [TTextHistoryRunOutcome.TooLarge, TTextHistoryRunOutcome.TimedOut]) then
  begin
    Result := ReadCommits(mRevisions, True, ProcessTimeout, mCommits);
    FResult.AnsiMissed := FResult.AnsiMissed or TTextHistory.DependsOnEncoding(FQuery);
  end
  else if Result = TTextHistoryRunOutcome.Ok then
  begin
    Result := AddAnsiCommits(mRevisions, mCommits);
  end;
  if Result = TTextHistoryRunOutcome.Ok then
  begin
    FResult.Commits := FResult.Commits + mCommits;
    Inc(FResult.Checked, ACount);
  end;
end;

/// <summary>Position des Commits AId in ARevisions; -1 ohne.</summary>
function RevisionIndex(const ARevisions: TArray<TTextHistoryRevision>; const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARevisions) do
  begin
    if SameText(ARevisions[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TScanRun.LimitReached: Boolean;
var
  mFound: Integer;
begin
  mFound := Length(FResult.Commits);
  Result := (mFound > FQuery.Limit) or ((mFound = FQuery.Limit) and (FResult.Checked < FResult.Total));
  if mFound > FQuery.Limit then
  begin
    SetLength(FResult.Commits, FQuery.Limit);
    // Geprüft gilt nur bis zum letzten gezeigten Treffer, sonst fehlten beim Fortsetzen die gekürzten.
    FResult.Checked := RevisionIndex(FRevisions, FResult.Commits[FQuery.Limit - 1].Revision) + 1;
  end;
end;

function TScanRun.HasTimeForNext(ACount: Integer; ADuration: Int64): Boolean;
var
  mRemaining: Int64;
begin
  mRemaining := Remaining;
  Result := (mRemaining > 0) and (ADuration * PartCount <= mRemaining * ACount);
  if Result or (mRemaining <= 0) or (FQuery.TimeLimitMs > 0) or (FLargeEnd > FResult.Checked) then
  begin
    Exit;
  end;
  // Kein Aufrufer setzt hier fort: die übrige Zeit noch nutzen.
  FSize := Integer(mRemaining * ACount div ADuration);
  Result := FSize >= TTextHistoryScan.cLastPart;
end;

function TScanRun.Adjust(ACount: Integer; AOutcome: TTextHistoryRunOutcome): Boolean;
begin
  Result := False;
  if AOutcome = TTextHistoryRunOutcome.Ok then
  begin
    // Nach einem geteilten Stück erst wachsen, wenn der große Commit vorbei ist.
    if ACount >= FSize then
    begin
      FSize := Min(ACount * 2, TTextHistoryScan.cMaxPart);
    end;
    Result := True;
  end
  else if AOutcome = TTextHistoryRunOutcome.TooLarge then
  begin
    if FLargeEnd <= FResult.Checked then
    begin
      FSize := Max(1, ACount div 2);
    end;
    FLargeEnd := FResult.Checked + ACount;
    Result := ACount > 1;
  end
  else if AOutcome = TTextHistoryRunOutcome.TimedOut then
  begin
    FLargeEnd := 0;
    FSize := Max(1, ACount div 2);
  end;
end;

function TScanRun.RunParts: TTextHistoryRunOutcome;
var
  mCount: Integer;
  mBegin: Int64;
begin
  Result := TTextHistoryRunOutcome.Ok;
  while FResult.Checked < FResult.Total do
  begin
    if IsCancelled then
    begin
      Exit(TTextHistoryRunOutcome.Cancelled);
    end;
    mCount := PartCount;
    mBegin := Elapsed;
    Result := RunPart(mCount);
    if not Adjust(mCount, Result) then
    begin
      Exit;
    end;
    if LimitReached then
    begin
      FResult.Stop := TTextHistoryStop.Limit;
      Exit;
    end;
    if (FResult.Checked < FResult.Total) and not HasTimeForNext(mCount, Elapsed - mBegin) then
    begin
      Exit(TTextHistoryRunOutcome.TimedOut);
    end;
  end;
end;

function TScanRun.Finish(AOutcome: TTextHistoryRunOutcome): Boolean;
begin
  Result := True;
  case AOutcome of
    TTextHistoryRunOutcome.Ok:
      ;
    TTextHistoryRunOutcome.TimedOut:
      FResult.Stop := TTextHistoryStop.TimeLimit;
    TTextHistoryRunOutcome.Cancelled:
      FResult.Stop := TTextHistoryStop.Cancelled;
  else
    FResult.Stop := TTextHistoryStop.Failed;
    Result := FResult.Checked > FQuery.Skip;
  end;
end;

function TScanRun.Execute(out AResult: TTextHistoryResult): Boolean;
var
  mOutcome: TTextHistoryRunOutcome;
begin
  AResult := Default(TTextHistoryResult);
  mOutcome := ReadRevisions;
  if mOutcome = TTextHistoryRunOutcome.Ok then
  begin
    mOutcome := RunParts;
  end;
  Result := Finish(mOutcome);
  if not Result then
  begin
    AResult.Error := FResult.Error;
    Exit;
  end;
  if FResult.Stop <> TTextHistoryStop.Failed then
  begin
    FResult.Error := '';
  end;
  FResult.PartSize := PartCount;
  FResult.ElapsedMs := Elapsed;
  AResult := FResult;
end;

{ TTextHistoryScan }

class function TTextHistoryScan.Run(const AQuery: TTextHistoryQuery; const AHost: TTextHistoryHost;
  out AResult: TTextHistoryResult): Boolean;
var
  mRun: TScanRun;
begin
  AResult := Default(TTextHistoryResult);
  AResult.Error := TTextHistory.Rejection(AQuery);
  if not TTextHistory.Valid(AQuery) or (AResult.Error <> '') then
  begin
    Exit(False);
  end;
  mRun := TScanRun.Create(AQuery, AHost);
  try
    Result := mRun.Execute(AResult);
  finally
    mRun.Free;
  end;
end;

end.
