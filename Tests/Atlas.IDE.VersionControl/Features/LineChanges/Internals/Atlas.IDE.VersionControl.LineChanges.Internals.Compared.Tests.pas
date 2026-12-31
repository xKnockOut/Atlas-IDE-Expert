/// <summary>Tests für den Vergleich der Änderungsmarken mit Vergleichsbasis und Staging-Bereich (#507, #898).</summary>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Compared.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasLineComparer.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineComparerTests = class
  public
    /// <summary>Änderungen, Zeilenende und je Änderung, ob sie schon im Staging-Bereich steht.</summary>
    [Test]
    procedure ComputeComparesTextAndIndex;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LineChanges.Contract.Compared,
  Atlas.IDE.VersionControl.LineChanges.Internals.Compared;

{ TAtlasLineComparerTests }

procedure TAtlasLineComparerTests.ComputeComparesTextAndIndex;
var
  mCompared: TAtlasComparedLines;
begin
  mCompared := TAtlasLineComparer.Compute('a'#10'neu'#10'c'#10'd', ['a', 'b', 'c'], ['a', 'neu', 'c'], True);
  Assert.AreEqual(#10, mCompared.LineBreak);
  Assert.AreEqual(2, Integer(Length(mCompared.Changes)));
  Assert.IsTrue(mCompared.InIndex(0), 'schon aufgenommen');
  Assert.IsTrue(mCompared.Stageable(1));
  Assert.IsTrue(mCompared.Shown);
  Assert.AreEqual('a'#10'neu'#10'c'#10'd', mCompared.UsableText);
  // Ohne Staging-Bereich (SVN, andere Vergleichsbasis) und ohne Zeilenende im Text.
  mCompared := TAtlasLineComparer.Compute('neu', ['alt'], nil, False);
  Assert.AreEqual(string(sLineBreak), mCompared.LineBreak);
  Assert.IsFalse(mCompared.Stageable(0));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineComparerTests);

end.
