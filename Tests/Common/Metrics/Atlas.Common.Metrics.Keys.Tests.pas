unit Atlas.Common.Metrics.Keys.Tests;

// Tests der Kennungen der Metriken (#66).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMetricsKeysTests = class
  public
    /// <summary>Jede Kennzahl kommt über ihre Kennung zurück.</summary>
    [Test]
    procedure EveryKeyReadsBack;
    /// <summary>Eine unbekannte Kennung liefert False.</summary>
    [Test]
    procedure UnknownKeyFails;
  end;

implementation

uses
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Metrics.Keys;

{ TMetricsKeysTests }

procedure TMetricsKeysTests.EveryKeyReadsBack;
var
  mKind, mRead: TMetricKind;
begin
  for mKind := Low(TMetricKind) to High(TMetricKind) do
  begin
    Assert.IsTrue(TMetrics.TryKindOf(' ' + TMetrics.Key(mKind) + ' ', mRead), TMetrics.Key(mKind));
    Assert.IsTrue(mKind = mRead, TMetrics.Key(mKind));
  end;
  Assert.AreEqual('cognitive', TMetrics.Key(TMetricKind.Cognitive));
end;

procedure TMetricsKeysTests.UnknownKeyFails;
var
  mRead: TMetricKind;
begin
  Assert.IsFalse(TMetrics.TryKindOf('size', mRead));
  Assert.IsFalse(TMetrics.TryKindOf('', mRead));
end;

initialization
  TDUnitX.RegisterTestFixture(TMetricsKeysTests);

end.
