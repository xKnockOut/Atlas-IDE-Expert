unit Atlas.Common.Hotspots.Keys.Tests;

// Tests der Kennungen von Versionsverwaltung, Trend und Ebene der Hotspots (#1354).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  THotspotsKeysTests = class
  public
    /// <summary>Jeder Trend kommt über seine Kennung zurück.</summary>
    [Test]
    procedure EveryTrendReadsBack;
    /// <summary>Ohne Angabe gilt die Unit; Unbekanntes meldet False.</summary>
    [Test]
    procedure LevelKeys;
    /// <summary>Nur Git und SVN haben einen Namen.</summary>
    [Test]
    procedure KindNames;
  end;

implementation

uses
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Hotspots.Keys;

{ THotspotsKeysTests }

procedure THotspotsKeysTests.EveryTrendReadsBack;
var
  mTrend: THotspotTrend;
begin
  for mTrend := Low(THotspotTrend) to High(THotspotTrend) do
  begin
    Assert.IsTrue(mTrend = THotspots.TrendOf(THotspots.TrendKey(mTrend)), THotspots.TrendKey(mTrend));
  end;
  Assert.IsTrue(THotspotTrend.Unknown = THotspots.TrendOf('x'));
end;

procedure THotspotsKeysTests.LevelKeys;
var
  mLevel: THotspotLevel;
begin
  Assert.IsTrue(THotspots.TryLevelOf(THotspots.LevelKey(THotspotLevel.Methods), mLevel));
  Assert.IsTrue(THotspotLevel.Methods = mLevel);
  Assert.IsTrue(THotspots.TryLevelOf('', mLevel));
  Assert.IsTrue(THotspotLevel.Units = mLevel);
  Assert.IsFalse(THotspots.TryLevelOf('class', mLevel));
  Assert.IsTrue(THotspotLevel.Units = mLevel);
end;

procedure THotspotsKeysTests.KindNames;
begin
  Assert.AreEqual('git', THotspots.KindName(THotspotVcsKind.Git));
  Assert.AreEqual('svn', THotspots.KindName(THotspotVcsKind.Svn));
end;

initialization
  TDUnitX.RegisterTestFixture(THotspotsKeysTests);

end.
