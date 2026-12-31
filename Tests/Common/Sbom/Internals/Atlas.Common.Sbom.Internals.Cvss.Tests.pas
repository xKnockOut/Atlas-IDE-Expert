unit Atlas.Common.Sbom.Internals.Cvss.Tests;

// Tests des Schweregrads aus einem CVSS-Vektor (#3616, Atlas.Common.Sbom.Internals.Cvss): Grundwert nach der Formel der
// Spezifikation 3.1, CVSS 4.0 und die Stufen niedrig, mittel, hoch und kritisch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomCvssTests = class
  public
    /// <summary>Netz, keine Hürden, alles hoch: 9.8.</summary>
    [Test]
    procedure NetworkWithoutBarriersIs98;
    /// <summary>Mit geändertem Bereich (S:C) gilt der Faktor 1.08, gedeckelt bei 10.</summary>
    [Test]
    procedure ChangedScopeIsCappedAt10;
    /// <summary>Werte aus echten Einträgen: 5.9, 7.5 und 5.5.</summary>
    [Test]
    procedure KnownVectorsGiveTheirScores;
    /// <summary>Ohne Auswirkung auf C, I und A ist der Wert 0.</summary>
    [Test]
    procedure NoImpactIsZero;
    /// <summary>Stufen: unter 4 niedrig, unter 7 mittel, unter 9 hoch, sonst kritisch.</summary>
    [Test]
    procedure ScoresMapToSeverities;
    /// <summary>Ein Vektor von CVSS 4.0 hat Wert und Stufe.</summary>
    [Test]
    procedure Cvss4HasAScoreToo;
    /// <summary>CVSS 2, fehlende Metriken und Unsinn ergeben Unknown.</summary>
    [Test]
    procedure OtherVectorsAreUnknown;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Internals.Cvss;

const
  cTolerance = 0.0001;

function Level(ASeverity: TSbomSeverity): Integer;
begin
  Result := Ord(ASeverity);
end;

function ScoreOf(const AVector: string): Double;
begin
  Assert.IsTrue(TSbomCvss.TryScore(AVector, Result), AVector);
end;

{ TSbomCvssTests }

procedure TSbomCvssTests.NetworkWithoutBarriersIs98;
begin
  Assert.AreEqual(9.8, ScoreOf('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H'), cTolerance);
end;

procedure TSbomCvssTests.ChangedScopeIsCappedAt10;
begin
  Assert.AreEqual(10.0, ScoreOf('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:C/C:H/I:H/A:H'), cTolerance);
end;

procedure TSbomCvssTests.KnownVectorsGiveTheirScores;
begin
  Assert.AreEqual(5.9, ScoreOf('CVSS:3.1/AV:N/AC:H/PR:N/UI:N/S:U/C:H/I:N/A:N'), cTolerance);
  Assert.AreEqual(7.5, ScoreOf('CVSS:3.0/AV:N/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:H'), cTolerance);
  Assert.AreEqual(5.5, ScoreOf('CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:N/A:N'), cTolerance);
  Assert.AreEqual(6.1, ScoreOf('CVSS:3.1/AV:N/AC:L/PR:N/UI:R/S:C/C:L/I:L/A:N'), cTolerance);
end;

procedure TSbomCvssTests.NoImpactIsZero;
begin
  Assert.AreEqual(0.0, ScoreOf('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:N'), cTolerance);
end;

procedure TSbomCvssTests.ScoresMapToSeverities;
begin
  Assert.AreEqual(Level(TSbomSeverity.Unknown), Level(TSbomCvss.SeverityOfScore(0)));
  Assert.AreEqual(Level(TSbomSeverity.Low), Level(TSbomCvss.SeverityOfScore(3.9)));
  Assert.AreEqual(Level(TSbomSeverity.Medium), Level(TSbomCvss.SeverityOfScore(4.0)));
  Assert.AreEqual(Level(TSbomSeverity.High), Level(TSbomCvss.SeverityOfScore(7.0)));
  Assert.AreEqual(Level(TSbomSeverity.High), Level(TSbomCvss.SeverityOfScore(8.9)));
  Assert.AreEqual(Level(TSbomSeverity.Critical), Level(TSbomCvss.SeverityOfScore(9.0)));
  Assert.AreEqual(Level(TSbomSeverity.Critical), Level(TSbomCvss.Severity('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H')));
end;

procedure TSbomCvssTests.Cvss4HasAScoreToo;
const
  cVector = 'CVSS:4.0/AV:L/AC:L/AT:N/PR:N/UI:P/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N';
begin
  Assert.AreEqual(8.5, ScoreOf(cVector), cTolerance);
  Assert.AreEqual(Level(TSbomSeverity.High), Level(TSbomCvss.Severity(cVector)));
end;

procedure TSbomCvssTests.OtherVectorsAreUnknown;
var
  mScore: Double;
begin
  Assert.IsFalse(TSbomCvss.TryScore('CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N', mScore));
  Assert.IsFalse(TSbomCvss.TryScore('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H', mScore));
  Assert.IsFalse(TSbomCvss.TryScore('CVSS:3.1/AV:X/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H', mScore));
  Assert.IsFalse(TSbomCvss.TryScore('', mScore));
  Assert.AreEqual(Level(TSbomSeverity.Unknown), Level(TSbomCvss.Severity('AV:N/AC:L/Au:N/C:P/I:P/A:P')));
end;

end.
