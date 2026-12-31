unit Atlas.IDE.Build.Tasks.Internals.Setup.Selection.Tests;

// Tests für die Auswahl beim Einrichten der Projektaufgaben (#2298): Aufteilen nach neuen und vorhandenen Namen und
// die Vorschau als JSON.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract.Setup;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupSelectionTests = class
  private
    function Candidates: TAtlasTaskCandidates;
  public
    /// <summary>Vorhandene Namen zählen ohne Groß-/Kleinschreibung; die Reihenfolge der Auswahl bleibt.</summary>
    [Test]
    procedure SplitKeepsOrderAndIgnoresCase;
    [Test]
    procedure PreviewShowsOnlyNewEntries;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Internals.Setup.Selection;

{ TAtlasTaskSetupSelectionTests }

function TAtlasTaskSetupSelectionTests.Candidates: TAtlasTaskCandidates;
begin
  SetLength(Result, 3);
  Result[0] := Default(TAtlasTaskCandidate);
  Result[0].Name := 'Check-B';
  Result[1] := Default(TAtlasTaskCandidate);
  Result[1].Name := 'Check-A';
  Result[2] := Default(TAtlasTaskCandidate);
  Result[2].Name := 'Test-C';
end;

procedure TAtlasTaskSetupSelectionTests.SplitKeepsOrderAndIgnoresCase;
var
  mNew: TAtlasTaskCandidates;
  mSkipped: TArray<string>;
begin
  TAtlasTaskSetupSelection.Split(Candidates, TArray<string>.Create('CHECK-A'), mNew, mSkipped);
  Assert.AreEqual(2, Integer(Length(mNew)));
  Assert.AreEqual('Check-B', mNew[0].Name);
  Assert.AreEqual('Test-C', mNew[1].Name);
  Assert.AreEqual('Check-A', string.Join(',', mSkipped));
  TAtlasTaskSetupSelection.Split(Candidates, nil, mNew, mSkipped);
  Assert.AreEqual(3, Integer(Length(mNew)));
  Assert.AreEqual(0, Integer(Length(mSkipped)));
end;

procedure TAtlasTaskSetupSelectionTests.PreviewShowsOnlyNewEntries;
var
  mPlan: TAtlasTaskSetupPlan;
  mText: string;
begin
  mPlan := Default(TAtlasTaskSetupPlan);
  mPlan.Candidates := Candidates;
  mPlan.Existing := TArray<string>.Create('Check-A');
  mText := TAtlasTaskSetupSelection.Preview(mPlan, mPlan.Candidates, False);
  Assert.IsTrue(Pos('"name": "Check-B"', mText) > 0);
  Assert.IsFalse(Pos('"name": "Check-A"', mText) > 0);
  Assert.IsFalse(Pos(#13, mText) > 0, 'Vorschau mit LF');
end;

end.
