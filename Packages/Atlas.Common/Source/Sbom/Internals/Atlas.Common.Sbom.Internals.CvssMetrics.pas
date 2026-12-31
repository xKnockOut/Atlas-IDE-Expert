/// <summary>Zerlegt einen CVSS-Vektor in seine Metriken.</summary>
/// <remarks>
/// Ein CVSS-Vektor besteht aus der Fassung und Metriken in beliebiger Reihenfolge: CVSS:3.1/AV:N/AC:L/… Die Bedeutung
/// der Werte kennen Atlas.Common.Sbom.Internals.Cvss (Fassung 3) und Atlas.Common.Sbom.Internals.Cvss4 (Fassung 4).</remarks>
unit Atlas.Common.Sbom.Internals.CvssMetrics;

interface

type
  /// <summary>Die Metriken eines CVSS-Vektors.</summary>
  TSbomCvssMetrics = record
  private
    /// <summary>Teile des Vektors ("AV:N"); der erste nennt die Fassung.</summary>
    FParts: TArray<string>;
  public
    /// <summary>Zerlegt AVector; False, wenn seine Fassung ("CVSS:3.1") nicht in AVersions steht.</summary>
    class function TryParse(const AVector: string; const AVersions: array of string;
      out AMetrics: TSbomCvssMetrics): Boolean; static;
    /// <summary>Wert der Metrik AName (AV, AC …); '' ohne sie.</summary>
    function Value(const AName: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

{ TSbomCvssMetrics }

class function TSbomCvssMetrics.TryParse(const AVector: string; const AVersions: array of string;
  out AMetrics: TSbomCvssMetrics): Boolean;
begin
  AMetrics.FParts := Trim(AVector).Split(['/']);
  Result := (Length(AMetrics.FParts) > 0) and MatchText(AMetrics.FParts[0], AVersions);
end;

function TSbomCvssMetrics.Value(const AName: string): string;
var
  mPart: string;
begin
  Result := '';
  for mPart in FParts do
  begin
    if mPart.StartsWith(AName + ':') then
    begin
      Exit(Copy(mPart, Length(AName) + 2, MaxInt));
    end;
  end;
end;

end.
