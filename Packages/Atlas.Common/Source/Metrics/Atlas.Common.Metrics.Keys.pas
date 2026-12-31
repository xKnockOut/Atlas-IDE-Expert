/// <summary>Kennungen der Metriken in JSON und Bericht, in beiden Richtungen (#66).</summary>
unit Atlas.Common.Metrics.Keys;

interface

uses
  Atlas.Common.Metrics.Contract;

type
  /// <summary>Kennungen der Metriken in JSON und Bericht, in beiden Richtungen (#66).</summary>
  TMetrics = class abstract
  public
    /// <summary>Kennung in JSON und Bericht: length, nesting, cyclomatic, cognitive, parameters, operands, locals,
    /// exits.</summary>
    class function Key(AKind: TMetricKind): string; static;
    /// <summary>Kennzahl zur Kennung aus Key; False bei unbekannter Kennung.</summary>
    class function TryKindOf(const AKey: string; out AKind: TMetricKind): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TMetrics }

class function TMetrics.Key(AKind: TMetricKind): string;
begin
  case AKind of
    TMetricKind.MethodLength:
      Result := 'length';
    TMetricKind.NestingDepth:
      Result := 'nesting';
    TMetricKind.Cyclomatic:
      Result := 'cyclomatic';
    TMetricKind.Cognitive:
      Result := 'cognitive';
    TMetricKind.ParameterCount:
      Result := 'parameters';
    TMetricKind.BooleanOperands:
      Result := 'operands';
    TMetricKind.LocalCount:
      Result := 'locals';
  else
    Result := 'exits';
  end;
end;

class function TMetrics.TryKindOf(const AKey: string; out AKind: TMetricKind): Boolean;
var
  mKind: TMetricKind;
begin
  for mKind := Low(TMetricKind) to High(TMetricKind) do
  begin
    if SameText(Key(mKind), Trim(AKey)) then
    begin
      AKind := mKind;
      Exit(True);
    end;
  end;
  AKind := TMetricKind.MethodLength;
  Result := False;
end;

end.
