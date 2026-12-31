/// <summary>Entscheidungen der Versionsverwaltung in der IDE ohne VCL und Open Tools API: Zeitlimits und
/// Projektzustand ohne Prozess (#571).</summary>
/// <remarks>
/// Atlas.IDE.VersionControl.Repository.Internals.Service fragt hier: Zeitlimit für Aufrufe, die länger dauern dürfen,
/// und der Zustand eines Projekts ohne Prozess (aus, keine Arbeitskopie, Programm fehlt, bereit). Was „Branch anlegen“
/// entscheidet, steht in Atlas.IDE.VersionControl.Branching.Internals.Plan.</remarks>
unit Atlas.IDE.VersionControl.Repository.Internals.Plan;

{$SCOPEDENUMS ON}

interface

uses
  Atlas.VersionControl.Repository.Contract;

type
  TAtlasVcsPlan = record
  public
    /// <summary>Das größere aus AMinimumMs und ATimeoutMs.</summary>
    class function AtLeast(ATimeoutMs, AMinimumMs: Cardinal): Cardinal; static;
    /// <summary>Zustand ohne Prozess: AProvider aus, Arbeitskopie der Art ACopyKind, Umsetzung der Art AVcsKind
    /// (None ohne Programm).</summary>
    class function LocalOutcome(AProvider: TAtlasVcsProvider; ACopyKind, AVcsKind: TAtlasVcsKind): TAtlasVcsOutcome;
      static;
  end;

implementation

{ TAtlasVcsPlan }

class function TAtlasVcsPlan.AtLeast(ATimeoutMs, AMinimumMs: Cardinal): Cardinal;
begin
  Result := ATimeoutMs;
  if AMinimumMs > Result then
  begin
    Result := AMinimumMs;
  end;
end;

class function TAtlasVcsPlan.LocalOutcome(AProvider: TAtlasVcsProvider; ACopyKind,
  AVcsKind: TAtlasVcsKind): TAtlasVcsOutcome;
begin
  if AProvider = TAtlasVcsProvider.Off then
  begin
    Result := TAtlasVcsOutcome.Disabled;
  end
  else if ACopyKind = TAtlasVcsKind.None then
  begin
    Result := TAtlasVcsOutcome.NoWorkingCopy;
  end
  else if AVcsKind = TAtlasVcsKind.None then
  begin
    Result := TAtlasVcsOutcome.ToolMissing;
  end
  else
  begin
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

end.
