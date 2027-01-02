/// <summary>Führt einen Prozess mit Zeitlimit und Abbruch aus und behält seine letzten Zeilen.</summary>
/// <remarks>
/// Prozesslauf mit Zeitlimit und Abbruch (#3932), gemeinsam für Testläufe (run_tests) und Compilerläufe je Stand
/// (find_breaking_commit): IProcessRunner.Run wartet bis zum Ende; ein Wächter im eigenen Thread fragt alle cPollMs
/// nach dem Abbruchwunsch und dem Zeitlimit und beendet den Prozess mit Cancel. Ein Läufer lässt sich danach nicht
/// wiederverwenden (siehe IProcessRunner.Cancel): je Lauf einen neuen übergeben.</remarks>
unit Atlas.Common.Process.LimitedRun;

interface

uses
  System.SysUtils,
  Atlas.Common.Process.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie ein Lauf endete: von selbst, durch das Zeitlimit oder durch den Abbruchwunsch.</summary>
  TLimitedRunEnd = (Finished, TimedOut, Cancelled);
{$SCOPEDENUMS OFF}

  /// <summary>Grenzen eines Laufs.</summary>
  TRunLimits = record
  public const
    /// <summary>Vorgabe von KeepLines.</summary>
    cKeptLines = 40;
  public
    /// <summary>Zeitlimit in Millisekunden; 0 = keines.</summary>
    TimeoutMs: Int64;
    /// <summary>Abbruchwunsch, aus dem Wächter-Thread gefragt; nil = kein Abbruch. Löst die Frage eine Ausnahme aus,
    /// endet der Lauf wie abgebrochen, und ihre Meldung steht als letzte Zeile in der Ausgabe.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>So viele letzte Zeilen der Ausgabe bleiben; 0 = alle.</summary>
    KeepLines: Integer;
    /// <summary>Grenzen mit den letzten cKeptLines Zeilen.</summary>
    class function Make(ATimeoutMs: Int64; const ACancelled: TFunc<Boolean>): TRunLimits; static;
  end;

  /// <summary>Ergebnis eines Laufs.</summary>
  TLimitedRun = record
  public const
    /// <summary>ExitCode eines beendeten Prozesses.</summary>
    cNoExitCode = -1;
  public
    /// <summary>Wie der Lauf endete.</summary>
    EndKind: TLimitedRunEnd;
    /// <summary>Exit-Code; cNoExitCode, wenn der Prozess beendet wurde.</summary>
    ExitCode: Integer;
    /// <summary>Letzte Zeilen von stdout und stderr (TRunLimits.KeepLines).</summary>
    Output: TArray<string>;
  end;

  /// <summary>Führt Prozesse mit Zeitlimit und Abbruch aus.</summary>
  TLimitedRuns = class
  public
    /// <summary>Führt ARequest mit AProcess aus und wartet auf das Ende oder die Grenzen ALimits. Mit dem Prozess endet
    /// immer auch, was er gestartet hat (TProcessRequest.WholeTree): Ein Kindprozess hielte sonst die Ausgabe offen,
    /// und das Zeitlimit griffe erst mit ihm. AProcess ist nach einem Abbruch verbraucht.</summary>
    class function Run(const AProcess: IProcessRunner; const ARequest: TProcessRequest;
      const ALimits: TRunLimits): TLimitedRun; static;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.Generics.Collections,
  System.SyncObjs;

const
  /// <summary>So oft fragt der Wächter nach Abbruchwunsch und Zeitlimit.</summary>
  cPollMs = 100;

type
  /// <summary>Wächter eines Laufs: beendet den Prozess bei Abbruchwunsch oder Zeitlimit.</summary>
  TRunWatch = class(TThread)
  private
    /// <summary>Überwachter Prozess.</summary>
    FProcess: IProcessRunner;
    /// <summary>Zeitlimit und Abbruchwunsch.</summary>
    FLimits: TRunLimits;
    /// <summary>Gesetzt, sobald der Lauf zu Ende ist.</summary>
    FDone: TEvent;
    /// <summary>Grund, aus dem der Wächter den Prozess beendet hat.</summary>
    FEndKind: TLimitedRunEnd;
    /// <summary>Meldung der Ausnahme, an der die Abbruchfrage oder das Beenden scheiterte; '' = keine.</summary>
    FError: string;
    /// <summary>Hat der Benutzer abgebrochen? Scheitert die Frage, gilt es als Ja: Ohne Antwort hätte der Lauf keine
    /// Grenze mehr.</summary>
    function IsCancelled: Boolean;
    /// <summary>Grund, den Prozess nach AElapsedMs zu beenden; Finished = weiterlaufen lassen.</summary>
    function Reason(AElapsedMs: Int64): TLimitedRunEnd;
    /// <summary>Wartet auf das Ende des Laufs oder einen Grund, ihn zu beenden.</summary>
    procedure Watch;
  protected
    /// <inheritdoc/>
    procedure Execute; override;
  public
    /// <summary>Wächter für AProcess mit den Grenzen ALimits; läuft sofort an.</summary>
    constructor Create(const AProcess: IProcessRunner; const ALimits: TRunLimits);
    /// <summary>Hält den Wächter an, falls er noch läuft.</summary>
    destructor Destroy; override;
    /// <summary>Der Lauf ist zu Ende: Wächter anhalten; liefert, warum er den Prozess beendet hat.</summary>
    function Finish: TLimitedRunEnd;
    /// <summary>Meldung der Ausnahme, an der die Abbruchfrage oder das Beenden scheiterte; '' = keine. Erst nach Finish
    /// lesen.</summary>
    property Error: string read FError;
  end;

{ TRunLimits }

class function TRunLimits.Make(ATimeoutMs: Int64; const ACancelled: TFunc<Boolean>): TRunLimits;
begin
  Result.TimeoutMs := ATimeoutMs;
  Result.Cancelled := ACancelled;
  Result.KeepLines := cKeptLines;
end;

{ TRunWatch }

constructor TRunWatch.Create(const AProcess: IProcessRunner; const ALimits: TRunLimits);
begin
  FProcess := AProcess;
  FLimits := ALimits;
  FDone := TEvent.Create(nil, True, False, '');
  FEndKind := TLimitedRunEnd.Finished;
  inherited Create(False);
end;

destructor TRunWatch.Destroy;
begin
  FDone.SetEvent;
  inherited Destroy;
  FDone.Free;
end;

function TRunWatch.IsCancelled: Boolean;
begin
  try
    Result := Assigned(FLimits.Cancelled) and FLimits.Cancelled();
  except
    on E: Exception do
    begin
      FError := E.Message;
      Result := True;
    end;
  end;
end;

function TRunWatch.Reason(AElapsedMs: Int64): TLimitedRunEnd;
begin
  Result := TLimitedRunEnd.Finished;
  if IsCancelled then
  begin
    Result := TLimitedRunEnd.Cancelled;
  end
  else if (FLimits.TimeoutMs > 0) and (AElapsedMs >= FLimits.TimeoutMs) then
  begin
    Result := TLimitedRunEnd.TimedOut;
  end;
end;

procedure TRunWatch.Watch;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  while not Terminated and (FEndKind = TLimitedRunEnd.Finished) and (FDone.WaitFor(cPollMs) = wrTimeout) do
  begin
    FEndKind := Reason(mWatch.ElapsedMilliseconds);
  end;
end;

procedure TRunWatch.Execute;
begin
  try
    Watch;
    if FEndKind <> TLimitedRunEnd.Finished then
    begin
      FProcess.Cancel;
    end;
  except
    on E: Exception do
    begin
      FError := E.Message;
    end;
  end;
end;

function TRunWatch.Finish: TLimitedRunEnd;
begin
  FDone.SetEvent;
  WaitFor;
  Result := FEndKind;
end;

{ TLimitedRuns }

/// <summary>Sammelt die Ausgabe in ALines und behält die letzten AKeep Zeilen (0 = alle).</summary>
function KeepInto(ALines: TList<string>; AKeep: Integer): TProcessLineEvent;
begin
  Result :=
    procedure(const ALine: string)
    begin
      ALines.Add(ALine);
      if (AKeep > 0) and (ALines.Count > AKeep) then
      begin
        ALines.Delete(0);
      end;
    end;
end;

class function TLimitedRuns.Run(const AProcess: IProcessRunner; const ARequest: TProcessRequest;
  const ALimits: TRunLimits): TLimitedRun;
var
  mWatch: TRunWatch;
  mLines: TList<string>;
  mRequest: TProcessRequest;
begin
  mRequest := ARequest;
  mRequest.WholeTree := True;
  // Endet der Prozess von selbst, gilt sein Ergebnis, auch wenn der Wächter ihn gerade beenden wollte.
  Result := Default(TLimitedRun);
  mLines := TList<string>.Create;
  try
    mWatch := TRunWatch.Create(AProcess, ALimits);
    try
      try
        Result.ExitCode := AProcess.Run(mRequest, KeepInto(mLines, ALimits.KeepLines));
      except
        on EProcessCancelled do
        begin
          Result.ExitCode := TLimitedRun.cNoExitCode;
          Result.EndKind := mWatch.Finish;
          if Result.EndKind = TLimitedRunEnd.Finished then
          begin
            // Nicht der Wächter, jemand anderes hat den Prozess beendet.
            Result.EndKind := TLimitedRunEnd.Cancelled;
          end;
          if mWatch.Error <> '' then
          begin
            mLines.Add(mWatch.Error);
          end;
        end;
      end;
    finally
      mWatch.Free;
    end;
    Result.Output := mLines.ToArray;
  finally
    mLines.Free;
  end;
end;

end.
