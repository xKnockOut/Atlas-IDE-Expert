/// <summary>Tests der Zerlegung eines CVSS-Vektors.</summary>
unit Atlas.Common.Sbom.Internals.CvssMetrics.Tests;

// Tests der Zerlegung eines CVSS-Vektors in seine Metriken (Atlas.Common.Sbom.Internals.CvssMetrics).

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TSbomCvssMetrics.</summary>
  [TestFixture]
  TSbomCvssMetricsTests = class
  public
    /// <summary>Metriken sind in jeder Reihenfolge lesbar; eine Metrik passt nur mit ihrem ganzen Namen.</summary>
    [Test]
    procedure ReadsMetricsInAnyOrder;
    /// <summary>Nur die genannten Fassungen zählen, ohne Rücksicht auf Groß- und Kleinschreibung.</summary>
    [Test]
    procedure OnlyTheGivenVersionsCount;
  end;

implementation

uses
  Atlas.Common.Sbom.Internals.CvssMetrics;

{ TSbomCvssMetricsTests }

procedure TSbomCvssMetricsTests.ReadsMetricsInAnyOrder;
var
  mMetrics: TSbomCvssMetrics;
begin
  Assert.IsTrue(TSbomCvssMetrics.TryParse(' CVSS:4.0/MAV:L/AV:N/U:Green ', ['CVSS:4.0'], mMetrics));
  Assert.AreEqual('N', mMetrics.Value('AV'));
  Assert.AreEqual('L', mMetrics.Value('MAV'));
  Assert.AreEqual('Green', mMetrics.Value('U'));
  Assert.AreEqual('', mMetrics.Value('A'), 'A ist nicht AV');
end;

procedure TSbomCvssMetricsTests.OnlyTheGivenVersionsCount;
var
  mMetrics: TSbomCvssMetrics;
begin
  Assert.IsTrue(TSbomCvssMetrics.TryParse('cvss:3.1/AV:N', ['CVSS:3.0', 'CVSS:3.1'], mMetrics));
  Assert.IsFalse(TSbomCvssMetrics.TryParse('CVSS:4.0/AV:N', ['CVSS:3.0', 'CVSS:3.1'], mMetrics));
  Assert.IsFalse(TSbomCvssMetrics.TryParse('AV:N/AC:L/Au:N/C:P/I:P/A:P', ['CVSS:3.1'], mMetrics), 'CVSS 2');
  Assert.IsFalse(TSbomCvssMetrics.TryParse('', ['CVSS:3.1'], mMetrics));
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomCvssMetricsTests);

end.
