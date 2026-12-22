/// <summary>Halbierung von find_breaking_commit wie git bisect über die Commits, die Quelltext ändern.</summary>
/// <remarks>
/// Host-Rolle Core: Halbierung von find_breaking_commit (#3932) wie git bisect, ohne Git und ohne Bau. Die Kandidaten
/// sind die Commits zwischen dem guten und dem schlechten Stand, die Quelltext ändern, ältester zuerst; der gute Stand
/// (Index -1) gilt als grün, der letzte Kandidat als rot und wird nicht gebaut. Jeder Schritt baut die Mitte des
/// offenen Bereichs und lässt die Tests laufen (Probe). Baut ein Stand nicht, ist er übersprungen, nicht schlecht:
/// Dann kommt der nächstgelegene nicht übersprungene Stand im Bereich dran. Bleiben nur übersprungene Stände, ist das
/// Ergebnis ein Bereich (nicht eindeutig).</remarks>
unit Core.BreakingCommit.Search;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis eines Stands: Tests grün, rot oder Stand nicht baubar.</summary>
  TBreakingCommitOutcome = (Good, Bad, Skipped);
  /// <summary>Wie die Halbierung endet: Verursacher gefunden, nur übersprungene Stände offen, Höchstzahl der
  /// Schritte erreicht, abgebrochen.</summary>
  TBisectEnd = (Found, Ambiguous, StepLimit, Cancelled);
{$SCOPEDENUMS OFF}

  /// <summary>Baut den Kandidaten AIndex und lässt die Tests laufen.</summary>
  TBisectProbe = reference to function(AIndex: Integer): TBreakingCommitOutcome;

  /// <summary>Ein gebauter Stand.</summary>
  TBisectStep = record
    /// <summary>Gebauter Kandidat (0-basiert).</summary>
    Index: Integer;
    /// <summary>Ergebnis des Testlaufs.</summary>
    Outcome: TBreakingCommitOutcome;
  end;

  /// <summary>Ergebnis der Halbierung.</summary>
  TBisectResult = record
    /// <summary>Wie sie endete.</summary>
    EndKind: TBisectEnd;
    /// <summary>Letzter grüner Kandidat; -1 = der gute Stand.</summary>
    LastGood: Integer;
    /// <summary>Erster roter Kandidat; bei Found der Verursacher.</summary>
    FirstBad: Integer;
    /// <summary>Gebaute Kandidaten der Reihe nach.</summary>
    Steps: TArray<TBisectStep>;
  end;

  /// <summary>Halbierung über Kandidaten, die auch übersprungen werden können.</summary>
  TBreakingCommitBisect = class
  public
    /// <summary>Halbiert über ACount Kandidaten; AMaxSteps 0 = ohne Grenze; ACancelled nil = ohne Abbruch.
    /// </summary>
    class function Run(ACount, AMaxSteps: Integer; const AProbe: TBisectProbe; const ACancelled: TFunc<Boolean>):
      TBisectResult; static;
    /// <summary>Schritte, die die Halbierung über ACount Kandidaten etwa braucht (ohne den guten Stand).</summary>
    class function EstimatedSteps(ACount: Integer): Integer; static;
  end;

implementation

/// <summary>Nächster Kandidat im offenen Bereich ALow+1..AHigh-1: die Mitte, sonst der nächstgelegene nicht
/// übersprungene Nachbar (erst darunter, dann darüber); -1, wenn alle übersprungen sind.</summary>
function NextProbe(ALow, AHigh: Integer; const ASkipped: TArray<Boolean>): Integer;
var
  mMiddle, mDistance: Integer;
begin
  mMiddle := (ALow + AHigh) div 2;
  for mDistance := 0 to AHigh - ALow do
  begin
    if (mMiddle - mDistance > ALow) and not ASkipped[mMiddle - mDistance] then
    begin
      Exit(mMiddle - mDistance);
    end;
    if (mMiddle + mDistance < AHigh) and not ASkipped[mMiddle + mDistance] then
    begin
      Exit(mMiddle + mDistance);
    end;
  end;
  Result := -1;
end;

/// <summary>Ende vor dem nächsten Schritt: Abbruch, kein Kandidat mehr (Ambiguous) oder Höchstzahl erreicht; False,
/// wenn weitergebaut wird. Der Abbruch zählt zuerst: Der abgebrochene Stand gilt der Halbierung als übersprungen und
/// könnte der letzte Kandidat sein.</summary>
function Stops(ANext, AStepCount, AMaxSteps: Integer; const ACancelled: TFunc<Boolean>;
  out AEnd: TBisectEnd): Boolean;
begin
  Result := True;
  if Assigned(ACancelled) and ACancelled() then
  begin
    AEnd := TBisectEnd.Cancelled;
  end
  else if ANext < 0 then
  begin
    AEnd := TBisectEnd.Ambiguous;
  end
  else if (AMaxSteps > 0) and (AStepCount >= AMaxSteps) then
  begin
    AEnd := TBisectEnd.StepLimit;
  end
  else
  begin
    Result := False;
  end;
end;

class function TBreakingCommitBisect.Run(ACount, AMaxSteps: Integer; const AProbe: TBisectProbe;
  const ACancelled: TFunc<Boolean>): TBisectResult;
var
  mSkipped: TArray<Boolean>;
  mStep: TBisectStep;
begin
  Result := Default(TBisectResult);
  Result.EndKind := TBisectEnd.Found;
  Result.LastGood := -1;
  Result.FirstBad := ACount - 1;
  SetLength(mSkipped, ACount);
  while Result.FirstBad - Result.LastGood > 1 do
  begin
    mStep.Index := NextProbe(Result.LastGood, Result.FirstBad, mSkipped);
    if Stops(mStep.Index, Length(Result.Steps), AMaxSteps, ACancelled, Result.EndKind) then
    begin
      Exit;
    end;
    mStep.Outcome := AProbe(mStep.Index);
    Result.Steps := Result.Steps + [mStep];
    case mStep.Outcome of
      TBreakingCommitOutcome.Good:
        Result.LastGood := mStep.Index;
      TBreakingCommitOutcome.Bad:
        Result.FirstBad := mStep.Index;
      TBreakingCommitOutcome.Skipped:
        mSkipped[mStep.Index] := True;
    end;
  end;
end;

class function TBreakingCommitBisect.EstimatedSteps(ACount: Integer): Integer;
var
  mOpen: Integer;
begin
  Result := 0;
  mOpen := ACount;
  while mOpen > 1 do
  begin
    mOpen := (mOpen + 1) div 2;
    Inc(Result);
  end;
end;

end.
