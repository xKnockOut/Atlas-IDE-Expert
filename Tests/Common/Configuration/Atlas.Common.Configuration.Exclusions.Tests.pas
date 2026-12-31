unit Atlas.Common.Configuration.Exclusions.Tests;

// Ausschlussmuster der Konfiguration auf Pfade anwenden.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TExclusionsTests = class
  public
    [Test]
    procedure AnyPatternExcludes;
    [Test]
    procedure WithoutPatternsNothingIsExcluded;
  end;

implementation

uses
  Atlas.Common.Configuration.Exclusions;

{ TExclusionsTests }

procedure TExclusionsTests.AnyPatternExcludes;
var
  mPatterns: TArray<string>;
begin
  mPatterns := TArray<string>.Create('Vendor/**', 'Gen/*.pas');
  Assert.IsTrue(TExclusions.Contains(mPatterns, 'Vendor\Lib\A.pas'));
  Assert.IsTrue(TExclusions.Contains(mPatterns, './gen/B.PAS'));
  Assert.IsFalse(TExclusions.Contains(mPatterns, 'Gen/Sub/B.pas'));
  Assert.IsFalse(TExclusions.Contains(mPatterns, 'Source/Vendor.pas'));
end;

procedure TExclusionsTests.WithoutPatternsNothingIsExcluded;
begin
  Assert.IsFalse(TExclusions.Contains(nil, 'Vendor/A.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TExclusionsTests);

end.
