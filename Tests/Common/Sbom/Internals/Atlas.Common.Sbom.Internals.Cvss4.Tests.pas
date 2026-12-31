/// <summary>Tests des Werts eines CVSS-4.0-Vektors.</summary>
unit Atlas.Common.Sbom.Internals.Cvss4.Tests;

// Tests des Werts aus einem CVSS-4.0-Vektor (Atlas.Common.Sbom.Internals.Cvss4). Die erwarteten Werte stammen aus der Referenz
// von FIRST (https://github.com/FIRSTdotorg/cvss-v4-calculator), nicht aus der eigenen Rechnung.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TSbomCvss4.</summary>
  [TestFixture]
  TSbomCvss4Tests = class
  public
    /// <summary>Feste Vektoren aus allen Bereichen haben den Wert der Referenz: ohne Auswirkung 0, mit Bedrohung (E),
    /// Bedarf (CR), Umgebung (MAV) und Gefahr für Menschen (MSI:S), in anderer Reihenfolge.</summary>
    [Test]
    procedure VectorsScoreLikeTheReference;
    /// <summary>8.55 rundet die Referenz wegen der Gleitkommarechnung auf 8.5; Atlas ebenso.</summary>
    [Test]
    procedure BorderCaseIsRoundedLikeTheReference;
    /// <summary>Andere Fassung, fehlende Pflichtmetrik oder unbekannter Wert: kein Ergebnis. S gibt es nur in MSI und
    /// MSA.</summary>
    [Test]
    procedure BrokenVectorsHaveNoScore;
  end;

implementation

uses
  Atlas.Common.Sbom.Internals.Cvss4;

type
  /// <summary>Vektor mit dem Wert der Referenz.</summary>
  TReferenceCase = record
    /// <summary>Der Vektor.</summary>
    Vector: string;
    /// <summary>Sein Wert.</summary>
    Score: Double;
  end;

const
  cTolerance = 0.0001;

  cCases: array[0..14] of TReferenceCase = (
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:H/SI:H/SA:H'; Score: 10.0),
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N'; Score: 9.3),
    (Vector: 'CVSS:4.0/AV:L/AC:L/AT:N/PR:N/UI:P/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N'; Score: 8.5),
    (Vector: 'CVSS:4.0/AV:L/AC:L/AT:N/PR:N/UI:P/VC:N/VI:N/VA:H/SC:N/SI:N/SA:N'; Score: 6.8),
    (Vector: 'CVSS:4.0/AV:N/AC:H/AT:P/PR:L/UI:N/VC:L/VI:H/VA:L/SC:L/SI:H/SA:L/S:N/' +
      'AU:N/R:U/V:D/RE:L/U:Green'; Score: 7.2),
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:L/VI:L/VA:L/SC:L/SI:L/SA:L'; Score: 6.9),
    (Vector: 'CVSS:4.0/AV:L/AC:H/AT:P/PR:L/UI:N/VC:L/VI:N/VA:N/SC:N/SI:N/SA:N'; Score: 2.0),
    (Vector: 'CVSS:4.0/AV:P/AC:H/AT:P/PR:H/UI:A/VC:L/VI:N/VA:N/SC:N/SI:N/SA:N'; Score: 1.0),
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:N/VI:N/VA:N/SC:N/SI:N/SA:N'; Score: 0.0),
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N/E:U'; Score: 8.1),
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N/E:P'; Score: 8.9),
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N/MSI:S'; Score: 10.0),
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N/' +
      'MAV:L/MPR:H/CR:L/IR:L/AR:L'; Score: 6.9),
    (Vector: 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:N/VA:L/SC:N/SI:N/SA:N/' +
      'CR:M/E:X/MAC:X'; Score: 8.0),
    (Vector: 'CVSS:4.0/SA:L/SI:L/SC:H/VA:L/VI:H/VC:L/UI:A/PR:H/AT:P/AC:L/AV:A'; Score: 5.9));

/// <summary>Wert von AVector; der Test scheitert, wenn er keinen hat.</summary>
function ScoreOf(const AVector: string): Double;
begin
  Assert.IsTrue(TSbomCvss4.TryScore(AVector, Result), AVector);
end;

{ TSbomCvss4Tests }

procedure TSbomCvss4Tests.VectorsScoreLikeTheReference;
var
  mCase: TReferenceCase;
begin
  for mCase in cCases do
  begin
    Assert.AreEqual(mCase.Score, ScoreOf(mCase.Vector), cTolerance, mCase.Vector);
  end;
end;

procedure TSbomCvss4Tests.BorderCaseIsRoundedLikeTheReference;
begin
  Assert.AreEqual(8.5, ScoreOf('CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:P/VC:H/VI:L/VA:N/SC:H/SI:H/SA:H'), cTolerance);
end;

procedure TSbomCvss4Tests.BrokenVectorsHaveNoScore;
const
  cBase = 'CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H';
var
  mScore: Double;
begin
  Assert.IsFalse(TSbomCvss4.TryScore('', mScore), 'leer');
  Assert.IsFalse(TSbomCvss4.TryScore('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H', mScore), 'CVSS 3.1');
  Assert.IsFalse(TSbomCvss4.TryScore(cBase + '/SC:N/SI:N', mScore), 'ohne SA');
  Assert.IsFalse(TSbomCvss4.TryScore(cBase + '/SC:N/SI:N/SA:X', mScore), 'Pflichtmetrik ohne Wert');
  Assert.IsFalse(TSbomCvss4.TryScore(cBase + '/SC:N/SI:S/SA:N', mScore), 'S außerhalb der Umgebung');
  Assert.IsFalse(TSbomCvss4.TryScore(cBase + '/SC:N/SI:N/SA:N/MSC:S', mScore), 'S für MSC');
  Assert.IsFalse(TSbomCvss4.TryScore(cBase + '/SC:N/SI:N/SA:N/E:Z', mScore), 'unbekannte Bedrohung');
  Assert.IsFalse(TSbomCvss4.TryScore(cBase + '/SC:N/SI:N/SA:N/MAV:NN', mScore), 'zwei Buchstaben');
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomCvss4Tests);

end.
