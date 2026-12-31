unit Atlas.IDE.Editor.Adapters.ProblemFixes.Tests;

// Test der Anbindung für Korrekturen an Befunden (Atlas.IDE.Editor.Adapters.ProblemFixes): Der Bereich des Befunds
// und das Kennzeichen der Korrektur kommen bei der gegebenen Prozedur an.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorProblemFixesTests = class
  public
    /// <summary>Anfang und Ende des Befunds werden zum Bereich; das Kennzeichen geht unverändert mit.</summary>
    [Test]
    procedure RangeAndTagReachTheProcedure;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Adapters.ProblemFixes;

procedure TAtlasEditorProblemFixesTests.RangeAndTagReachTheProcedure;
var
  mFixes: IAtlasProblemFixes;
  mProblem: TAtlasProblem;
  mRange: TLspRange;
  mTag: string;
begin
  mRange := Default(TLspRange);
  mFixes := TAtlasProblemFixesAdapter.Create(
    procedure(const ARange: TLspRange; const ATag: string)
    begin
      mRange := ARange;
      mTag := ATag;
    end);
  mProblem := Default(TAtlasProblem);
  mProblem.StartLine := 3;
  mProblem.StartCharacter := 4;
  mProblem.EndLine := 5;
  mProblem.EndCharacter := 6;
  mFixes.ApplyTagged(mProblem, 'remove-unused');
  Assert.IsTrue(mRange.Same(TLspRange.Create(3, 4, 5, 6)));
  Assert.AreEqual('remove-unused', mTag);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorProblemFixesTests);

end.
