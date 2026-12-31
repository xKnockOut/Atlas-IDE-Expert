/// <summary>Kennungen von Schweregrad und Konfidenz für Ausgaben und Schnittstellen.</summary>
unit Atlas.Common.Severity.Names;

interface

uses
  Atlas.Common.Severity.Contract;

/// <summary>
///   Kennung der Konfidenz für Maschinen: "high", "medium", "low". Steht als
///   eigenes Feld neben der Meldung (LSP data.confidence, JSON, SARIF), nie im
///   Meldungstext (#144).
/// </summary>
function ConfidenceName(AConfidence: TRuleConfidence): string;
/// <summary>Kennung des Schweregrads für Ausgaben: "error", "warning", "info", "hint".</summary>
function SeverityName(ASeverity: TRuleSeverity): string;

implementation

function SeverityName(ASeverity: TRuleSeverity): string;
begin
  case ASeverity of
    TRuleSeverity.Error:
      Result := 'error';
    TRuleSeverity.Warning:
      Result := 'warning';
    TRuleSeverity.Information:
      Result := 'info';
  else
    Result := 'hint';
  end;
end;

function ConfidenceName(AConfidence: TRuleConfidence): string;
begin
  case AConfidence of
    TRuleConfidence.Low:
      Result := 'low';
    TRuleConfidence.Medium:
      Result := 'medium';
  else
    Result := 'high';
  end;
end;

end.
