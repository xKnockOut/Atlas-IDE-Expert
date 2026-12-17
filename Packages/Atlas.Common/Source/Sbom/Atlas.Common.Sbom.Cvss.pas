/// <summary>Berechnet den Grundwert und Schweregrad einer Sicherheitslücke aus ihrem CVSS-3-Vektor (#3616).</summary>
/// <remarks>
/// Schweregrad einer bekannten Sicherheitslücke aus ihrem CVSS-3-Vektor (#3616), z. B.
/// CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H = 9.8 = kritisch. Grundwert nach der Formel der Spezifikation 3.1
/// (gilt auch für 3.0); CVSS 2 und 4 ergeben keinen Wert, der Aufrufer nimmt dann die Angabe der Datenbank.</remarks>
unit Atlas.Common.Sbom.Cvss;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  TSbomCvss = class
  public
    /// <summary>Grundwert (0.0 bis 10.0) eines CVSS-3-Vektors; False bei einer anderen Fassung, fehlenden oder
    /// unbekannten Metriken.</summary>
    class function TryScore(const AVector: string; out AScore: Double): Boolean; static;
    /// <summary>Stufe eines Grundwerts: unter 4 Low, unter 7 Medium, unter 9 High, sonst Critical; 0 = Unknown.
    /// </summary>
    class function SeverityOfScore(AScore: Double): TSbomSeverity; static;
    /// <summary>Stufe eines CVSS-3-Vektors; Unknown, wenn er sich nicht lesen lässt.</summary>
    class function Severity(const AVector: string): TSbomSeverity; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

const
  // Gewichte der Metriken laut Spezifikation CVSS 3.1, Abschnitt 7.4.
  cVectorNetwork = 0.85;
  cVectorAdjacent = 0.62;
  cVectorLocal = 0.55;
  cVectorPhysical = 0.2;
  cComplexityLow = 0.77;
  cComplexityHigh = 0.44;
  cPrivilegesNone = 0.85;
  cPrivilegesLow = 0.62;
  cPrivilegesLowChanged = 0.68;
  cPrivilegesHigh = 0.27;
  cPrivilegesHighChanged = 0.5;
  cInteractionNone = 0.85;
  cInteractionRequired = 0.62;
  cImpactHigh = 0.56;
  cImpactLow = 0.22;
  cExploitabilityFactor = 8.22;
  cImpactUnchanged = 6.42;
  cImpactChanged = 7.52;
  cImpactChangedOffset = 0.029;
  cImpactChangedPenalty = 3.25;
  cImpactChangedBase = 0.02;
  cImpactChangedPower = 15;
  cChangedFactor = 1.08;
  cMaxScore = 10.0;
  cLowLimit = 4.0;
  cMediumLimit = 7.0;
  cHighLimit = 9.0;
  // Roundup nach Anhang A der Spezifikation: auf eine Nachkommastelle aufrunden, ohne Gleitkomma-Rest.
  cRoundScale = 100000;
  cRoundStep = 10000;
  cTenths = 10.0;

type
  /// <summary>Die acht Metriken des Grundwerts; Scope steht für S:C.</summary>
  TCvssBase = record
    AttackVector, Complexity, Privileges, Interaction, Confidentiality, Integrity, Availability: Double;
    Changed: Boolean;
  end;

function Roundup(AValue: Double): Double;
var
  mScaled: Int64;
begin
  mScaled := Round(AValue * cRoundScale);
  if mScaled mod cRoundStep = 0 then
  begin
    Result := mScaled / cRoundScale;
  end
  else
  begin
    Result := (Floor(mScaled / cRoundStep) + 1) / cTenths;
  end;
end;

/// <summary>Gewicht des Buchstabens AValue nach seiner Stelle in ALetters ("NALP": AWeights[0] bis [3]); False bei
/// einem anderen Wert.</summary>
function WeightOf(const AValue, ALetters: string; const AWeights: array of Double; out AWeight: Double): Boolean;
var
  mIndex: Integer;
begin
  AWeight := 0;
  mIndex := Pos(AValue, ALetters);
  Result := (Length(AValue) = 1) and (mIndex > 0);
  if Result then
  begin
    AWeight := AWeights[mIndex - 1];
  end;
end;

function ImpactWeight(const AValue: string; out AWeight: Double): Boolean;
begin
  Result := WeightOf(AValue, 'HLN', [cImpactHigh, cImpactLow, 0], AWeight);
end;

function PrivilegesWeight(const AValue: string; AChanged: Boolean; out AWeight: Double): Boolean;
begin
  if AChanged then
  begin
    Result := WeightOf(AValue, 'NLH', [cPrivilegesNone, cPrivilegesLowChanged, cPrivilegesHighChanged], AWeight);
  end
  else
  begin
    Result := WeightOf(AValue, 'NLH', [cPrivilegesNone, cPrivilegesLow, cPrivilegesHigh], AWeight);
  end;
end;

/// <summary>Wert der Metrik AName (AV, AC …) aus den Teilen "AV:N" des Vektors; '' ohne.</summary>
function Metric(const AParts: TArray<string>; const AName: string): string;
var
  mPart: string;
begin
  Result := '';
  for mPart in AParts do
  begin
    if mPart.StartsWith(AName + ':') then
    begin
      Exit(Copy(mPart, Length(AName) + 2, MaxInt));
    end;
  end;
end;

function TryBase(const AVector: string; out ABase: TCvssBase): Boolean;
var
  mParts: TArray<string>;
  mScope: string;
begin
  ABase := Default(TCvssBase);
  mParts := AVector.Split(['/']);
  if (Length(mParts) = 0) or not (SameText(mParts[0], 'CVSS:3.0') or SameText(mParts[0], 'CVSS:3.1')) then
  begin
    Exit(False);
  end;
  mScope := Metric(mParts, 'S');
  ABase.Changed := mScope = 'C';
  Result := ((mScope = 'U') or ABase.Changed) and
    WeightOf(Metric(mParts, 'AV'), 'NALP', [cVectorNetwork, cVectorAdjacent, cVectorLocal, cVectorPhysical],
      ABase.AttackVector) and
    WeightOf(Metric(mParts, 'AC'), 'LH', [cComplexityLow, cComplexityHigh], ABase.Complexity) and
    PrivilegesWeight(Metric(mParts, 'PR'), ABase.Changed, ABase.Privileges) and
    WeightOf(Metric(mParts, 'UI'), 'NR', [cInteractionNone, cInteractionRequired], ABase.Interaction) and
    ImpactWeight(Metric(mParts, 'C'), ABase.Confidentiality) and
    ImpactWeight(Metric(mParts, 'I'), ABase.Integrity) and
    ImpactWeight(Metric(mParts, 'A'), ABase.Availability);
end;

function ScoreOf(const ABase: TCvssBase): Double;
var
  mSubScore, mImpact, mExploitability: Double;
begin
  mSubScore := 1 - (1 - ABase.Confidentiality) * (1 - ABase.Integrity) * (1 - ABase.Availability);
  if ABase.Changed then
  begin
    mImpact := cImpactChanged * (mSubScore - cImpactChangedOffset) -
      cImpactChangedPenalty * Power(mSubScore - cImpactChangedBase, cImpactChangedPower);
  end
  else
  begin
    mImpact := cImpactUnchanged * mSubScore;
  end;
  if mImpact <= 0 then
  begin
    Exit(0);
  end;
  mExploitability := cExploitabilityFactor * ABase.AttackVector * ABase.Complexity * ABase.Privileges *
    ABase.Interaction;
  if ABase.Changed then
  begin
    Result := Roundup(Min(cChangedFactor * (mImpact + mExploitability), cMaxScore));
  end
  else
  begin
    Result := Roundup(Min(mImpact + mExploitability, cMaxScore));
  end;
end;

{ TSbomCvss }

class function TSbomCvss.TryScore(const AVector: string; out AScore: Double): Boolean;
var
  mBase: TCvssBase;
begin
  AScore := 0;
  Result := TryBase(Trim(AVector), mBase);
  if Result then
  begin
    AScore := ScoreOf(mBase);
  end;
end;

class function TSbomCvss.SeverityOfScore(AScore: Double): TSbomSeverity;
begin
  if AScore <= 0 then
  begin
    Result := TSbomSeverity.Unknown;
  end
  else if AScore < cLowLimit then
  begin
    Result := TSbomSeverity.Low;
  end
  else if AScore < cMediumLimit then
  begin
    Result := TSbomSeverity.Medium;
  end
  else if AScore < cHighLimit then
  begin
    Result := TSbomSeverity.High;
  end
  else
  begin
    Result := TSbomSeverity.Critical;
  end;
end;

class function TSbomCvss.Severity(const AVector: string): TSbomSeverity;
var
  mScore: Double;
begin
  if TryScore(AVector, mScore) then
  begin
    Result := SeverityOfScore(mScore);
  end
  else
  begin
    Result := TSbomSeverity.Unknown;
  end;
end;

end.
