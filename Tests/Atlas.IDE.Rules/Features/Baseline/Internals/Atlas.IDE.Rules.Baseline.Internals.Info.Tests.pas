unit Atlas.IDE.Rules.Baseline.Internals.Info.Tests;

// Tests für TAtlasBaselineInfo (#227): Treffer der Baseline und Unterdrückungen je Regel.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasBaselineInfoTests = class
  public
    [Test]
    procedure CountsBaselineAndSuppressions;
  end;

implementation

uses
  Atlas.IDE.Rules.Baseline.Internals.Info;

procedure TAtlasBaselineInfoTests.CountsBaselineAndSuppressions;
var
  mEntries: Integer;
  mRows: TArray<TAtlasSuppressionRow>;
begin
  Assert.AreEqual(5, TAtlasBaselineInfo.Count('{"version": 1, "findings": [' +
    '{"path": "a.pas", "rule": "x", "fingerprint": "f", "count": 3},' +
    '{"path": "b.pas", "rule": "y", "fingerprint": "g", "count": 2}]}', mEntries));
  Assert.AreEqual(2, mEntries);
  Assert.AreEqual(-1, TAtlasBaselineInfo.Count('kaputt', mEntries));
  mRows := TAtlasBaselineInfo.Suppressions('{"suppressions":[{"rule":"no-with","total":4,"line":3,"file":1,' +
    '"unused":1,"files":2}],"files":10}');
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('no-with', mRows[0].Rule);
  Assert.AreEqual(4, mRows[0].Total);
  Assert.AreEqual(1, mRows[0].Unused);
  Assert.AreEqual(2, mRows[0].Files);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBaselineInfoTests);

end.
