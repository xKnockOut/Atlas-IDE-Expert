/// <summary>Stückweiser Lauf der Suche im Verlauf (#2289): Treffer bis zu einer Grenze, mit der Zahl der geprüften
/// Commits.</summary>
/// <remarks>
/// Stückweiser Lauf der Suche im Verlauf (#2289). git log -S nennt nur Treffer; wie viele Commits es schon geprüft hat,
/// verrät es nicht, und am Zeitlimit wäre alles verloren. Deshalb zuerst die Liste der Commits (git rev-list), dann
/// ihr Unterschied in Stücken (git log --no-walk):
///
///   - Das erste Stück hat cFirstPart Commits, jedes weitere doppelt so viele bis cMaxPart (die Kennungen eines Stücks
///     passen damit in eine Befehlszeile von Windows). Der erste Treffer kommt früh, die Zahl der Prozesse bleibt
///     klein.
///   - Zwischen den Stücken gelten Abbruch und Zeitgrenze. Das erste Stück darf das Zeitlimit des Prozesses ganz
///     nutzen, jeder Aufruf kommt also voran; wer mit Start und Checked des Ergebnisses fortsetzt, erhält zusammen
///     dieselben Treffer wie ein Lauf ohne Grenze.
///   - Beendet das Zeitlimit einen Prozess, zählt sein Stück als nicht geprüft.
///
/// Prozesse startet der Host (TTextHistoryHost.Run), das Feature selbst keine.</remarks>
unit Atlas.Common.History.TextScan;

interface

uses
  System.SysUtils,
  Atlas.Common.History.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Ende eines git-Aufrufs: Ok mit Ausgabe, am Zeitlimit beendet, abgebrochen oder gescheitert.</summary>
  TTextHistoryRunOutcome = (Ok, TimedOut, Cancelled, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Führt git mit AArguments aus und liefert die Ausgabe in AText.</summary>
  TTextHistoryRun = reference to function(const AArguments: TArray<string>; ATimeoutMs: Cardinal;
    out AText: string): TTextHistoryRunOutcome;

  /// <summary>Was der Lauf vom Host braucht.</summary>
  TTextHistoryHost = record
    Run: TTextHistoryRun;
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
  public
    /// <summary>Sucht nach AQuery ab AQuery.Start hinter AQuery.Skip geprüften Commits. False bei ungültiger Anfrage
    /// oder wenn git scheitert; dann ist AResult leer.</summary>
    class function Run(const AQuery: TTextHistoryQuery; const AHost: TTextHistoryHost;
      out AResult: TTextHistoryResult): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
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
    FRevisions: TArray<string>;
    FResult: TTextHistoryResult;
    /// <summary>Vergangene Zeit in ms.</summary>
    function Elapsed: Int64;
    /// <summary>Rest der Zeitgrenze in ms; 0 oder weniger, wenn sie erreicht ist.</summary>
    function Remaining: Int64;
    function IsCancelled: Boolean;
    /// <summary>Liest die Liste der Commits und ob der Klon flach ist.</summary>
    function ReadRevisions: TTextHistoryRunOutcome;
    /// <summary>Sucht in den ACount Commits ab Checked und nimmt die Treffer auf.</summary>
    function RunPart(ACount: Integer; ATimeoutMs: Cardinal): TTextHistoryRunOutcome;
    /// <summary>Kürzt auf die Höchstzahl der Treffer. True, wenn der Lauf damit endet.</summary>
    function LimitReached: Boolean;
    /// <summary>Prüft Stück für Stück bis zum Ende oder bis zu einer Grenze.</summary>
    function RunParts: TTextHistoryRunOutcome;
    /// <summary>Hält das vorzeitige Ende AOutcome fest. False bei einem Fehler.</summary>
    function Finish(AOutcome: TTextHistoryRunOutcome): Boolean;
  public
    constructor Create(const AQuery: TTextHistoryQuery; const AHost: TTextHistoryHost);
    /// <summary>Führt den Lauf aus. False, wenn git scheitert.</summary>
    function Execute(out AResult: TTextHistoryResult): Boolean;
  end;

constructor TScanRun.Create(const AQuery: TTextHistoryQuery; const AHost: TTextHistoryHost);
begin
  inherited Create;
  FQuery := AQuery;
  FHost := AHost;
  FBegin := AHost.Clock();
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
  Result := Result - Elapsed;
end;

function TScanRun.IsCancelled: Boolean;
begin
  Result := Assigned(FQuery.Cancelled) and FQuery.Cancelled();
end;

function TScanRun.ReadRevisions: TTextHistoryRunOutcome;
var
  mText: string;
begin
  Result := FHost.Run(TTextHistory.RevisionArguments(FQuery), FHost.TimeoutMs, mText);
  if Result <> TTextHistoryRunOutcome.Ok then
  begin
    Exit;
  end;
  FRevisions := mText.Split([#13, #10], TStringSplitOptions.ExcludeEmpty);
  FResult.Total := Length(FRevisions);
  FResult.Checked := Min(FQuery.Skip, FResult.Total);
  if FResult.Total > 0 then
  begin
    FResult.Start := FRevisions[0];
  end;
  Result := FHost.Run(TArray<string>.Create('rev-parse', '--is-shallow-repository'), FHost.TimeoutMs, mText);
  FResult.Shallow := SameText(Trim(mText), 'true');
end;

function TScanRun.RunPart(ACount: Integer; ATimeoutMs: Cardinal): TTextHistoryRunOutcome;
var
  mText: string;
  mRevisions: TArray<string>;
begin
  mRevisions := Copy(FRevisions, FResult.Checked, ACount);
  Result := FHost.Run(TTextHistory.LogArguments(FQuery, mRevisions), ATimeoutMs, mText);
  if Result = TTextHistoryRunOutcome.Ok then
  begin
    FResult.Commits := FResult.Commits + TTextHistory.Evaluate(TSymbolCommits.ParseLineLog(mText), FQuery);
    Inc(FResult.Checked, Length(mRevisions));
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
    FResult.Checked := IndexText(FResult.Commits[FQuery.Limit - 1].Revision, FRevisions) + 1;
  end;
end;

function TScanRun.RunParts: TTextHistoryRunOutcome;
var
  mCount: Integer;
  mTimeout: Cardinal;
begin
  Result := TTextHistoryRunOutcome.Ok;
  mCount := TTextHistoryScan.cFirstPart;
  mTimeout := FHost.TimeoutMs;
  while FResult.Checked < FResult.Total do
  begin
    if IsCancelled then
    begin
      Exit(TTextHistoryRunOutcome.Cancelled);
    end;
    Result := RunPart(mCount, mTimeout);
    if Result <> TTextHistoryRunOutcome.Ok then
    begin
      Exit;
    end;
    if LimitReached then
    begin
      FResult.Stop := TTextHistoryStop.Limit;
      Exit;
    end;
    if (FResult.Checked < FResult.Total) and (Remaining <= 0) then
    begin
      Exit(TTextHistoryRunOutcome.TimedOut);
    end;
    mTimeout := Cardinal(EnsureRange(Remaining, 1, Int64(FHost.TimeoutMs)));
    mCount := Min(mCount * 2, TTextHistoryScan.cMaxPart);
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
    Result := False;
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
  if Result then
  begin
    FResult.ElapsedMs := Elapsed;
    AResult := FResult;
  end;
end;

{ TTextHistoryScan }

class function TTextHistoryScan.Run(const AQuery: TTextHistoryQuery; const AHost: TTextHistoryHost;
  out AResult: TTextHistoryResult): Boolean;
var
  mRun: TScanRun;
begin
  AResult := Default(TTextHistoryResult);
  if not TTextHistory.Valid(AQuery) then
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
