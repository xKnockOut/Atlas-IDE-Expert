/// <summary>Tests zu Atlas.IDE.Tracker.Issues.Hosting.VersionShares: Breiten im Balken einer Version.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionShares.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Breiten von erledigt, offen und blockiert.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasVersionSharesTests = class
  private
    /// <summary>Breiten des Balkens als „erledigt/offen/blockiert“.</summary>
    class function Bar(AOpen, ADone, ABlocked, AWidth: Integer): string; static;
  public
    /// <summary>Die Teile ergeben zusammen die Breite; blockiert ist von offen abgezogen.</summary>
    [Test]
    procedure SharesFillTheWidth;
    /// <summary>Ohne Zahlen und ohne Issues kein Balken; blockiert unbekannt: nur zwei Teile.</summary>
    [Test]
    procedure UnknownCountsHaveNoShares;
    /// <summary>Ein kleiner Anteil bleibt sichtbar.</summary>
    [Test]
    procedure SmallShareStaysVisible;
    /// <summary>Ist die Fläche zu schmal, geht nichts darüber hinaus.</summary>
    [Test]
    procedure NarrowBarStaysInside;
    /// <summary>Mehr blockierte als offene (zwei Zählungen nacheinander) machen keinen Teil negativ.</summary>
    [Test]
    procedure BlockedNeverExceedsOpen;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Hosting.VersionShares;

class function TAtlasVersionSharesTests.Bar(AOpen, ADone, ABlocked, AWidth: Integer): string;
var
  mCounts: TAtlasTrackerVersionCounts;
  mShares: TArray<Integer>;
begin
  mCounts := TAtlasTrackerVersionCounts.Unknown;
  mCounts.Open := AOpen;
  mCounts.Done := ADone;
  mCounts.Blocked := ABlocked;
  mShares := TAtlasVersionShares.Widths(mCounts, AWidth);
  Result := Format('%d/%d/%d', [mShares[0], mShares[1], mShares[2]]);
end;

procedure TAtlasVersionSharesTests.SharesFillTheWidth;
begin
  Assert.AreEqual('50/25/25', Bar(2, 2, 1, 100));
  Assert.AreEqual('34/33/33', Bar(2, 1, 1, 100));
  Assert.AreEqual('100/0/0', Bar(0, 5, 0, 100));
end;

procedure TAtlasVersionSharesTests.UnknownCountsHaveNoShares;
const
  cUnknown = TAtlasTrackerVersionCounts.cUnknown;
begin
  Assert.AreEqual('0/0/0', Bar(cUnknown, cUnknown, cUnknown, 100));
  Assert.AreEqual('0/0/0', Bar(3, cUnknown, 1, 100));
  Assert.AreEqual('0/0/0', Bar(0, 0, 0, 100));
  Assert.AreEqual('25/75/0', Bar(3, 1, cUnknown, 100));
end;

procedure TAtlasVersionSharesTests.SmallShareStaysVisible;
begin
  Assert.AreEqual('96/2/2', Bar(2, 5000, 1, 100));
  Assert.AreEqual('2/2/96', Bar(5001, 1, 5000, 100));
end;

procedure TAtlasVersionSharesTests.NarrowBarStaysInside;
begin
  Assert.AreEqual('0/0/0', Bar(2, 2, 1, 0));
  Assert.AreEqual('0/0/0', Bar(2, 2, 1, -5));
  Assert.AreEqual('1/0/0', Bar(2, 2, 1, 1));
  Assert.AreEqual('3/2/2', Bar(2, 2, 1, 7));
  Assert.AreEqual('3/2/0', Bar(2, 1000, 1, 5));
end;

procedure TAtlasVersionSharesTests.BlockedNeverExceedsOpen;
begin
  Assert.AreEqual('50/0/50', Bar(2, 2, 3, 100));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVersionSharesTests);

end.
