unit Atlas.IDE.Analysis.Architecture.Providers.Grouping.Tests;

// Feinheit der Teilsysteme (architecture.grouping, #1366) in settings.json lesen und schreiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasArchitectureGroupingTests = class
  public
    [Test]
    procedure ReadsAndWrites;
  end;

implementation

uses
  Atlas.IDE.Analysis.Architecture.Contract,
  Atlas.IDE.Analysis.Architecture.Providers.Grouping;

{ TAtlasArchitectureGroupingTests }

procedure TAtlasArchitectureGroupingTests.ReadsAndWrites;
var
  mResolution: Double;
  mSlider: Boolean;
  mText: string;
  mGrouping: IAtlasArchitectureGrouping;
begin
  mGrouping := TAtlasArchitectureGroupingSettings.Create;
  mGrouping.Read('', mResolution, mSlider);
  Assert.AreEqual(Double(1), mResolution, 1E-9);
  Assert.IsTrue(mSlider);
  mGrouping.Read('{"architecture": {"grouping": {"resolution": 2.5, ' +
    '"showResolutionSlider": false}}}', mResolution, mSlider);
  Assert.AreEqual(Double(2.5), mResolution, 1E-9);
  Assert.IsFalse(mSlider);
  // Ungültiges wie die Vorgabe.
  mGrouping.Read('{"architecture": {"grouping": {"resolution": "fein"}}}', mResolution,
    mSlider);
  Assert.AreEqual(Double(1), mResolution, 1E-9);
  // Schreiben lässt den übrigen Text stehen und legt fehlende Objekte an.
  mText := mGrouping.WithResolution('{' + sLineBreak + '  "language": "de"' + sLineBreak +
    '}' + sLineBreak, 1.75);
  Assert.Contains(mText, '"language": "de"');
  mGrouping.Read(mText, mResolution, mSlider);
  Assert.AreEqual(Double(1.75), mResolution, 1E-9);
  mText := mGrouping.WithResolution(mText, 0.5);
  mGrouping.Read(mText, mResolution, mSlider);
  Assert.AreEqual(Double(0.5), mResolution, 1E-9);
  Assert.IsTrue(mSlider);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasArchitectureGroupingTests);

end.
