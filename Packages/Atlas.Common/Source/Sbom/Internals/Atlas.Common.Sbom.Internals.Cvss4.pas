/// <summary>Berechnet den Wert einer Sicherheitslücke aus ihrem CVSS-4.0-Vektor.</summary>
/// <remarks>
/// CVSS 4.0 hat keine Formel wie CVSS 3: Sechs Gruppen von Metriken (EQ1 bis EQ6) ergeben einen Makrovektor, dessen
/// Wert in einer Tabelle steht. Davon geht ab, wie weit der Vektor unter dem schwersten seines Makrovektors liegt, im
/// Schnitt der Gruppen. Bedrohung (E) und Umgebung (CR, MAV …) zählen mit, wenn der Vektor sie nennt; ohne Angabe gilt
/// der schlimmste Fall. Tabellen, Rechenweg und Rundung folgen der Referenz von FIRST
/// (https://github.com/FIRSTdotorg/cvss-v4-calculator, BSD-2-Clause, Copyright (c) 2023 FIRST.ORG, Inc., Red Hat, and
/// contributors; Lizenztext in THIRD-PARTY-NOTICES.md).</remarks>
unit Atlas.Common.Sbom.Internals.Cvss4;

interface

type
  /// <summary>Wert eines CVSS-4.0-Vektors.</summary>
  TSbomCvss4 = class
  public
    /// <summary>Wert (0.0 bis 10.0) von AVector; False bei einer anderen Fassung, einer fehlenden Metrik des
    /// Grundwerts oder einem unbekannten Wert.</summary>
    class function TryScore(const AVector: string; out AScore: Double): Boolean; static;
  end;

implementation

uses
  System.Math,
  Atlas.Common.Sbom.Internals.CvssMetrics;

{$SCOPEDENUMS ON}

type
  /// <summary>Die Metriken, aus denen der Wert entsteht, in der Reihenfolge der Gruppen; Next steht für angeschlossene
  /// Systeme, Need für den Bedarf in der Umgebung. Ergänzende Metriken (S, AU, R …) ändern den Wert nicht.</summary>
  TMetric = (AttackVector, Privileges, Interaction, Complexity, Requirements, Confidentiality, Integrity, Availability,
    NeedConfidentiality, NeedIntegrity, NeedAvailability, NextConfidentiality, NextIntegrity, NextAvailability,
    Exploit);

  /// <summary>Der wirksame Buchstabe je Metrik.</summary>
  TMetricValues = array[TMetric] of Char;

  /// <summary>Kürzel einer Metrik und ihre Werte.</summary>
  TMetricRule = record
    /// <summary>Kürzel im Vektor (AV); mit M davor steht es für den Wert in der Umgebung (MAV).</summary>
    Name: string;
    /// <summary>Zulässige Werte.</summary>
    Letters: string;
    /// <summary>Zulässige Werte in der Umgebung; '' = Dort gibt es die Metrik nicht.</summary>
    Modified: string;
    /// <summary>Werte vom schwersten zum leichtesten; jede Stufe ist ein Zehntel.</summary>
    Levels: string;
    /// <summary>Wert ohne Angabe; #0 = Die Metrik ist Pflicht.</summary>
    Missing: Char;
  end;

  /// <summary>Makrovektor: Stufe je Gruppe, 0 ist die schwerste.</summary>
  TMacroVector = record
    /// <summary>Stufen von EQ1 bis EQ6.</summary>
    EQ1, EQ2, EQ3, EQ4, EQ5, EQ6: Integer;
  end;

  /// <summary>Abzug einer Gruppe.</summary>
  TGroupStep = record
    /// <summary>Abstand des Vektors vom schwersten seiner Stufe.</summary>
    Distance: Double;
    /// <summary>Größter Abstand innerhalb der Stufe, in Zehnteln und um eins erhöht.</summary>
    Depth: Integer;
    /// <summary>Wert des nächstleichteren Makrovektors in Zehnteln; cNone, wenn es keinen gibt.</summary>
    Lower: Integer;
  end;

{$SCOPEDENUMS OFF}

const
  cVersion = 'CVSS:4.0';
  /// <summary>Kein Makrovektor.</summary>
  cNone = -1;
  /// <summary>Höchster Wert in Zehnteln.</summary>
  cMaxTenths = 100;
  cHalf = 0.5;
  // Mit Typ: Eine Konstante ohne Typ rechnet je nach Ziel mit Extended und rundet Grenzfälle anders als die Referenz.
  cTenths: Double = 10.0;
  /// <summary>Eine Stufe innerhalb einer Metrik.</summary>
  cStep: Double = 0.1;
  cUndefined = 'X';
  /// <summary>Gefahr für Menschen; gibt es nur in der Umgebung (MSI, MSA).</summary>
  cSafety = 'S';
  cImpactLetters = 'HLN';
  cNextLevels = 'SHLN';
  cNeedLevels = 'HML';

  cMetrics: array[TMetric] of TMetricRule = (
    (Name: 'AV'; Letters: 'NALP'; Modified: 'NALP'; Levels: 'NALP'; Missing: #0),
    (Name: 'PR'; Letters: 'NLH'; Modified: 'NLH'; Levels: 'NLH'; Missing: #0),
    (Name: 'UI'; Letters: 'NPA'; Modified: 'NPA'; Levels: 'NPA'; Missing: #0),
    (Name: 'AC'; Letters: 'LH'; Modified: 'LH'; Levels: 'LH'; Missing: #0),
    (Name: 'AT'; Letters: 'NP'; Modified: 'NP'; Levels: 'NP'; Missing: #0),
    (Name: 'VC'; Letters: cImpactLetters; Modified: cImpactLetters; Levels: cImpactLetters; Missing: #0),
    (Name: 'VI'; Letters: cImpactLetters; Modified: cImpactLetters; Levels: cImpactLetters; Missing: #0),
    (Name: 'VA'; Letters: cImpactLetters; Modified: cImpactLetters; Levels: cImpactLetters; Missing: #0),
    (Name: 'CR'; Letters: cNeedLevels; Modified: ''; Levels: cNeedLevels; Missing: 'H'),
    (Name: 'IR'; Letters: cNeedLevels; Modified: ''; Levels: cNeedLevels; Missing: 'H'),
    (Name: 'AR'; Letters: cNeedLevels; Modified: ''; Levels: cNeedLevels; Missing: 'H'),
    (Name: 'SC'; Letters: cImpactLetters; Modified: cImpactLetters; Levels: cNextLevels; Missing: #0),
    (Name: 'SI'; Letters: cImpactLetters; Modified: cNextLevels; Levels: cNextLevels; Missing: #0),
    (Name: 'SA'; Letters: cImpactLetters; Modified: cNextLevels; Levels: cNextLevels; Missing: #0),
    (Name: 'E'; Letters: 'APU'; Modified: ''; Levels: 'APU'; Missing: 'A'));

  /// <summary>Abstand je Stufe einer Metrik. Ausgeschrieben statt gerechnet, damit die Rundung der Referenz gilt.
  /// </summary>
  cLevels: array[0..3] of Double = (0.0, 0.1, 0.2, 0.3);

  // Die schwersten Vektoren je Stufe, mit | getrennt: Buchstaben in der Reihenfolge von TMetric.
  cHighestEQ1: array[0..2] of string = ('NNN', 'ANN|NLN|NNP', 'PNN|ALP');
  cHighestEQ2: array[0..1] of string = ('LN', 'HN|LP');
  cHighestEQ3EQ6: array[0..2, 0..1] of string = (
    ('HHHHHH', 'HHLMMH|HHHMMM'),
    ('LHHHHH|HLHHHH', 'LHLHMH|LHHHMM|HLHMHM|HLLMHH|LLHHHM'),
    ('', 'LLLHHH'));
  cHighestEQ4: array[0..2] of string = ('HSS', 'HHH', 'LLL');

  // Größter Abstand je Stufe, um eins erhöht (max_severity.js der Referenz).
  cDepthEQ1: array[0..2] of Integer = (1, 4, 5);
  cDepthEQ2: array[0..1] of Integer = (1, 2);
  cDepthEQ3EQ6: array[0..2, 0..1] of Integer = ((7, 6), (8, 8), (0, 10));
  cDepthEQ4: array[0..2] of Integer = (6, 5, 4);
  cMaxEQ5 = 2;

  /// <summary>Wert je Makrovektor in Zehnteln (cvss_lookup.js der Referenz); EQ3 = 2 mit EQ6 = 0 gibt es nicht.
  /// </summary>
  cScores: array[0..2, 0..1, 0..2, 0..2, 0..2, 0..1] of Integer = (
    // EQ1 = 0
    (
      (
        (
          ((100, 99), (98, 95), (95, 92)),
          ((100, 96), (93, 87), (91, 81)),
          ((93, 90), (89, 80), (81, 68))
        ),
        (
          ((98, 95), (95, 92), (90, 84)),
          ((93, 92), (89, 81), (81, 65)),
          ((88, 80), (78, 70), (69, 48))
        ),
        (
          ((cNone, 92), (cNone, 82), (cNone, 72)),
          ((cNone, 79), (cNone, 69), (cNone, 50)),
          ((cNone, 69), (cNone, 55), (cNone, 27))
        )
      ),
      (
        (
          ((99, 97), (95, 92), (92, 85)),
          ((95, 91), (90, 83), (84, 71)),
          ((92, 81), (82, 71), (72, 53))
        ),
        (
          ((95, 93), (92, 85), (85, 73)),
          ((92, 82), (80, 72), (70, 59)),
          ((84, 70), (71, 52), (50, 30))
        ),
        (
          ((cNone, 86), (cNone, 75), (cNone, 52)),
          ((cNone, 71), (cNone, 52), (cNone, 29)),
          ((cNone, 63), (cNone, 29), (cNone, 17))
        )
      )
    ),
    // EQ1 = 1
    (
      (
        (
          ((98, 95), (94, 87), (91, 81)),
          ((94, 89), (86, 74), (77, 64)),
          ((87, 75), (74, 63), (63, 49))
        ),
        (
          ((94, 89), (88, 77), (76, 67)),
          ((86, 76), (74, 58), (59, 50)),
          ((72, 57), (57, 52), (52, 25))
        ),
        (
          ((cNone, 83), (cNone, 70), (cNone, 54)),
          ((cNone, 65), (cNone, 58), (cNone, 26)),
          ((cNone, 53), (cNone, 21), (cNone, 13))
        )
      ),
      (
        (
          ((95, 90), (88, 76), (76, 70)),
          ((90, 77), (75, 62), (61, 53)),
          ((77, 66), (68, 59), (52, 30))
        ),
        (
          ((89, 78), (76, 67), (62, 58)),
          ((74, 59), (57, 57), (47, 23)),
          ((61, 52), (57, 29), (24, 16))
        ),
        (
          ((cNone, 71), (cNone, 59), (cNone, 30)),
          ((cNone, 58), (cNone, 26), (cNone, 15)),
          ((cNone, 23), (cNone, 13), (cNone, 6))
        )
      )
    ),
    // EQ1 = 2
    (
      (
        (
          ((93, 87), (86, 72), (75, 58)),
          ((86, 74), (74, 61), (56, 34)),
          ((70, 54), (52, 40), (40, 22))
        ),
        (
          ((85, 75), (74, 55), (62, 51)),
          ((72, 57), (55, 41), (46, 19)),
          ((53, 36), (34, 19), (19, 8))
        ),
        (
          ((cNone, 64), (cNone, 51), (cNone, 20)),
          ((cNone, 47), (cNone, 21), (cNone, 11)),
          ((cNone, 24), (cNone, 9), (cNone, 4))
        )
      ),
      (
        (
          ((88, 75), (73, 53), (60, 50)),
          ((73, 55), (59, 40), (41, 20)),
          ((54, 43), (45, 22), (20, 11))
        ),
        (
          ((75, 55), (58, 45), (40, 21)),
          ((61, 51), (48, 18), (20, 9)),
          ((46, 18), (17, 7), (8, 2))
        ),
        (
          ((cNone, 53), (cNone, 24), (cNone, 14)),
          ((cNone, 24), (cNone, 12), (cNone, 5)),
          ((cNone, 10), (cNone, 3), (cNone, 1))
        )
      )
    )
  );

/// <summary>True, wenn AValue einer der Buchstaben ALetters ist.</summary>
function IsLetterOf(const AValue, ALetters: string): Boolean;
begin
  Result := (Length(AValue) = 1) and (Pos(AValue, ALetters) > 0);
end;

/// <summary>Liest den wirksamen Wert der Metrik ARule in ALetter: den der Umgebung (MAV), wenn er angegeben ist, sonst
/// AV; False bei einem unbekannten Wert oder wenn er fehlt und Pflicht ist.</summary>
function ReadMetric(const AMetrics: TSbomCvssMetrics; const ARule: TMetricRule; out ALetter: Char): Boolean;
var
  mValue, mModified: string;
begin
  ALetter := ARule.Missing;
  mValue := AMetrics.Value(ARule.Name);
  Result := (ALetter <> #0) and ((mValue = '') or (mValue = cUndefined));
  if Result then
  begin
    Exit;
  end;
  Result := IsLetterOf(mValue, ARule.Letters);
  mModified := AMetrics.Value('M' + ARule.Name);
  if Result and (ARule.Modified <> '') and (mModified <> '') and (mModified <> cUndefined) then
  begin
    mValue := mModified;
    Result := IsLetterOf(mValue, ARule.Modified);
  end;
  if Result then
  begin
    ALetter := mValue[1];
  end;
end;

/// <summary>Liest alle Metriken von AVector; False bei einer anderen Fassung oder einem unbekannten Wert.</summary>
function TryRead(const AVector: string; out AValues: TMetricValues): Boolean;
var
  mMetrics: TSbomCvssMetrics;
  mMetric: TMetric;
begin
  Result := TSbomCvssMetrics.TryParse(AVector, [cVersion], mMetrics);
  for mMetric := Low(TMetric) to High(TMetric) do
  begin
    AValues[mMetric] := #0;
    Result := Result and ReadMetric(mMetrics, cMetrics[mMetric], AValues[mMetric]);
  end;
end;

/// <summary>Stufe einer Gruppe: 0, wenn AHighest gilt, 1, wenn nur ASome gilt, sonst 2.</summary>
function GroupOf(AHighest, ASome: Boolean): Integer;
begin
  Result := 2;
  if AHighest then
  begin
    Result := 0;
  end
  else if ASome then
  begin
    Result := 1;
  end;
end;

/// <summary>True, wenn die Metrik AImpact hoch ist und der Bedarf ANeed dazu ebenso.</summary>
function IsNeededAndHigh(const AValues: TMetricValues; ANeed, AImpact: TMetric): Boolean;
begin
  Result := (AValues[ANeed] = 'H') and (AValues[AImpact] = 'H');
end;

/// <summary>Makrovektor zu AValues (Spezifikation 4.0, Tabellen 24 bis 29).</summary>
function MacroOf(const AValues: TMetricValues): TMacroVector;
var
  mNetwork, mNoPrivileges, mNoInteraction, mConfidentiality, mIntegrity: Boolean;
begin
  mNetwork := AValues[TMetric.AttackVector] = 'N';
  mNoPrivileges := AValues[TMetric.Privileges] = 'N';
  mNoInteraction := AValues[TMetric.Interaction] = 'N';
  Result.EQ1 := GroupOf(mNetwork and mNoPrivileges and mNoInteraction,
    (mNetwork or mNoPrivileges or mNoInteraction) and (AValues[TMetric.AttackVector] <> 'P'));
  Result.EQ2 := GroupOf((AValues[TMetric.Complexity] = 'L') and (AValues[TMetric.Requirements] = 'N'), True);
  mConfidentiality := AValues[TMetric.Confidentiality] = 'H';
  mIntegrity := AValues[TMetric.Integrity] = 'H';
  Result.EQ3 := GroupOf(mConfidentiality and mIntegrity,
    mConfidentiality or mIntegrity or (AValues[TMetric.Availability] = 'H'));
  Result.EQ4 := GroupOf((AValues[TMetric.NextIntegrity] = cSafety) or (AValues[TMetric.NextAvailability] = cSafety),
    (AValues[TMetric.NextConfidentiality] = 'H') or (AValues[TMetric.NextIntegrity] = 'H') or
    (AValues[TMetric.NextAvailability] = 'H'));
  Result.EQ5 := GroupOf(AValues[TMetric.Exploit] = 'A', AValues[TMetric.Exploit] = 'P');
  Result.EQ6 := GroupOf(IsNeededAndHigh(AValues, TMetric.NeedConfidentiality, TMetric.Confidentiality) or
    IsNeededAndHigh(AValues, TMetric.NeedIntegrity, TMetric.Integrity) or
    IsNeededAndHigh(AValues, TMetric.NeedAvailability, TMetric.Availability), True);
end;

/// <summary>Wert eines Makrovektors in Zehnteln; cNone, wenn es ihn nicht gibt.</summary>
function ScoreAt(AEQ1, AEQ2, AEQ3, AEQ4, AEQ5, AEQ6: Integer): Integer;
begin
  Result := cNone;
  if (AEQ1 <= High(cDepthEQ1)) and (AEQ2 <= High(cDepthEQ2)) and (AEQ3 <= High(cDepthEQ3EQ6)) and
    (AEQ4 <= High(cDepthEQ4)) and (AEQ5 <= cMaxEQ5) and (AEQ6 <= High(cDepthEQ3EQ6[0])) then
  begin
    Result := cScores[AEQ1, AEQ2, AEQ3, AEQ4, AEQ5, AEQ6];
  end;
end;

/// <summary>Wert des nächstleichteren Makrovektors nach EQ3 und EQ6, die zusammenhängen: Von zwei Wegen gilt der mit
/// dem höheren Wert.</summary>
function LowerImpact(const AMacro: TMacroVector): Integer;
begin
  if AMacro.EQ6 = 1 then
  begin
    Result := ScoreAt(AMacro.EQ1, AMacro.EQ2, AMacro.EQ3 + 1, AMacro.EQ4, AMacro.EQ5, AMacro.EQ6);
  end
  else
  begin
    Result := ScoreAt(AMacro.EQ1, AMacro.EQ2, AMacro.EQ3, AMacro.EQ4, AMacro.EQ5, 1);
    if AMacro.EQ3 = 0 then
    begin
      Result := Max(Result, ScoreAt(AMacro.EQ1, AMacro.EQ2, 1, AMacro.EQ4, AMacro.EQ5, 0));
    end;
  end;
end;

/// <summary>Abstand von AValues zu dem ersten Vektor aus AHighest, der in keiner Metrik leichter ist; AFirst ist die
/// Metrik des ersten Buchstabens.</summary>
function DistanceTo(const AValues: TMetricValues; const AHighest: string; AFirst: TMetric): Double;
var
  mMetric: TMetric;
  mIndex: Integer;
  mStep: Double;
  mFits: Boolean;
begin
  Result := 0;
  mFits := True;
  mMetric := AFirst;
  for mIndex := 1 to Length(AHighest) do
  begin
    if AHighest[mIndex] = '|' then
    begin
      if mFits then
      begin
        Exit;
      end;
      Result := 0;
      mFits := True;
      mMetric := AFirst;
      Continue;
    end;
    mStep := cLevels[Pos(AValues[mMetric], cMetrics[mMetric].Levels) - 1] -
      cLevels[Pos(AHighest[mIndex], cMetrics[mMetric].Levels) - 1];
    mFits := mFits and (mStep >= 0);
    Result := Result + mStep;
    mMetric := Succ(mMetric);
  end;
end;

/// <summary>Abzug der Gruppe AStep für einen Makrovektor mit dem Wert AScore; ACount zählt die Gruppen, die einen
/// leichteren Makrovektor haben.</summary>
function ReductionOf(const AStep: TGroupStep; AScore: Double; var ACount: Integer): Double;
var
  mAvailable, mDepth, mShare: Double;
begin
  Result := 0;
  if AStep.Lower = cNone then
  begin
    Exit;
  end;
  Inc(ACount);
  // Jeder Schritt in einer eigenen Variablen: So rechnen auch 32-Bit-Programme mit Double wie die Referenz.
  mAvailable := AStep.Lower / cTenths;
  mAvailable := AScore - mAvailable;
  mDepth := AStep.Depth * cStep;
  mShare := AStep.Distance / mDepth;
  Result := mAvailable * mShare;
end;

/// <summary>Eine Gruppe mit ihrem Abstand ADistance, ihrer Tiefe ADepth und dem leichteren Wert ALower.</summary>
function StepOf(ADistance: Double; ADepth, ALower: Integer): TGroupStep;
begin
  Result.Distance := ADistance;
  Result.Depth := ADepth;
  Result.Lower := ALower;
end;

/// <summary>Mittlerer Abzug aller Gruppen von AMacro. EQ5 hat keinen Abstand, zählt aber im Schnitt mit.</summary>
function MeanReduction(const AValues: TMetricValues; const AMacro: TMacroVector; AScore: Double): Double;
var
  mCount: Integer;
begin
  mCount := 0;
  Result := ReductionOf(StepOf(DistanceTo(AValues, cHighestEQ1[AMacro.EQ1], TMetric.AttackVector),
    cDepthEQ1[AMacro.EQ1], ScoreAt(AMacro.EQ1 + 1, AMacro.EQ2, AMacro.EQ3, AMacro.EQ4, AMacro.EQ5, AMacro.EQ6)),
    AScore, mCount);
  Result := Result + ReductionOf(StepOf(DistanceTo(AValues, cHighestEQ2[AMacro.EQ2], TMetric.Complexity),
    cDepthEQ2[AMacro.EQ2], ScoreAt(AMacro.EQ1, AMacro.EQ2 + 1, AMacro.EQ3, AMacro.EQ4, AMacro.EQ5, AMacro.EQ6)),
    AScore, mCount);
  Result := Result + ReductionOf(StepOf(DistanceTo(AValues, cHighestEQ3EQ6[AMacro.EQ3, AMacro.EQ6],
    TMetric.Confidentiality),
    cDepthEQ3EQ6[AMacro.EQ3, AMacro.EQ6], LowerImpact(AMacro)), AScore, mCount);
  Result := Result + ReductionOf(StepOf(DistanceTo(AValues, cHighestEQ4[AMacro.EQ4], TMetric.NextConfidentiality),
    cDepthEQ4[AMacro.EQ4], ScoreAt(AMacro.EQ1, AMacro.EQ2, AMacro.EQ3, AMacro.EQ4 + 1, AMacro.EQ5, AMacro.EQ6)),
    AScore, mCount);
  Result := Result + ReductionOf(StepOf(0, 1,
    ScoreAt(AMacro.EQ1, AMacro.EQ2, AMacro.EQ3, AMacro.EQ4, AMacro.EQ5 + 1, AMacro.EQ6)), AScore, mCount);
  if mCount > 0 then
  begin
    Result := Result / mCount;
  end;
end;

/// <summary>True, wenn AValues weder hier noch in angeschlossenen Systemen etwas bewirkt.</summary>
function HasNoImpact(const AValues: TMetricValues): Boolean;
var
  mMetric: TMetric;
begin
  Result := True;
  for mMetric in [TMetric.Confidentiality..TMetric.Availability,
    TMetric.NextConfidentiality..TMetric.NextAvailability] do
  begin
    Result := Result and (AValues[mMetric] = 'N');
  end;
end;

{ TSbomCvss4 }

class function TSbomCvss4.TryScore(const AVector: string; out AScore: Double): Boolean;
var
  mValues: TMetricValues;
  mMacro: TMacroVector;
  mReduction, mScaled: Double;
begin
  AScore := 0;
  Result := TryRead(AVector, mValues);
  if not Result or HasNoImpact(mValues) then
  begin
    Exit;
  end;
  mMacro := MacroOf(mValues);
  AScore := ScoreAt(mMacro.EQ1, mMacro.EQ2, mMacro.EQ3, mMacro.EQ4, mMacro.EQ5, mMacro.EQ6) / cTenths;
  mReduction := MeanReduction(mValues, mMacro, AScore);
  // Zwei Schritte, wie in ReductionOf.
  mScaled := AScore - mReduction;
  mScaled := mScaled * cTenths;
  AScore := EnsureRange(Floor(mScaled + cHalf), 0, cMaxTenths) / cTenths;
end;

end.
