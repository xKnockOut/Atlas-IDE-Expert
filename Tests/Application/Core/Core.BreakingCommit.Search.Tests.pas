unit Core.BreakingCommit.Search.Tests;

// Tests der Halbierung von find_breaking_commit (#3932): Verursacher in der Mitte, am Anfang und am Ende,
// übersprungene Stände (nicht baubar) samt Nachbarn, nur übersprungene Stände, Höchstzahl der Schritte, Abbruch und
// die Schätzung der Schritte.

interface

uses
  DUnitX.TestFramework,
  Core.BreakingCommit.Search;

type
  [TestFixture]
  TBreakingCommitSearchTests = class
  private
    FProbed: TArray<Integer>;
    FSkipped: TArray<Integer>;
    /// <summary>Probe: ab AFirstBad rot, die Stände in FSkipped nicht baubar; merkt sich die Reihenfolge.</summary>
    function ProbeFrom(AFirstBad: Integer): TBisectProbe;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Verursacher in der Mitte: wenige Schritte, Ergebnis mit letztem guten und erstem schlechten Stand.
    /// </summary>
    [Test]
    procedure FindsCulpritInTheMiddle;
    /// <summary>Der erste Kandidat ist der Verursacher: der gute Stand bleibt -1.</summary>
    [Test]
    procedure FindsFirstCandidate;
    /// <summary>Der letzte Kandidat (bad) ist der Verursacher, ohne ihn selbst zu bauen.</summary>
    [Test]
    procedure FindsLastCandidateWithoutBuildingIt;
    /// <summary>Ein einziger Kandidat: ohne Schritt gefunden.</summary>
    [Test]
    procedure SingleCandidateNeedsNoStep;
    /// <summary>Ein nicht baubarer Stand in der Mitte: der Nachbar wird gebaut, das Ergebnis bleibt eindeutig.
    /// </summary>
    [Test]
    procedure SkippedStateTriesNeighbour;
    /// <summary>Alle Stände zwischen gut und schlecht übersprungen: nicht eindeutig, mit Bereich.</summary>
    [Test]
    procedure OnlySkippedStatesAreAmbiguous;
    /// <summary>Die ersten Stände bauen nicht, ein späterer ist grün: Der Verursacher ist trotzdem eindeutig.</summary>
    [Test]
    procedure SkippedFirstStatesKeepCulpritUnique;
    /// <summary>maxSteps begrenzt die Schritte; das Ergebnis nennt den Bereich.</summary>
    [Test]
    procedure StopsAtStepLimit;
    /// <summary>Abbruch vor dem nächsten Schritt.</summary>
    [Test]
    procedure StopsWhenCancelled;
    /// <summary>Schätzung: 0 und 1 Kandidat ohne Schritt, 23 Kandidaten etwa 5.</summary>
    [Test]
    procedure EstimatesSteps;
  end;

implementation

uses
  System.SysUtils;

procedure TBreakingCommitSearchTests.Setup;
begin
  FProbed := nil;
  FSkipped := nil;
end;

procedure TBreakingCommitSearchTests.TearDown;
begin
  FProbed := nil;
  FSkipped := nil;
end;

function TBreakingCommitSearchTests.ProbeFrom(AFirstBad: Integer): TBisectProbe;
begin
  Result :=
    function(AIndex: Integer): TBreakingCommitOutcome
    var
      mSkipped: Integer;
    begin
      FProbed := FProbed + [AIndex];
      for mSkipped in FSkipped do
      begin
        if mSkipped = AIndex then
        begin
          Exit(TBreakingCommitOutcome.Skipped);
        end;
      end;
      if AIndex >= AFirstBad then
      begin
        Result := TBreakingCommitOutcome.Bad;
      end
      else
      begin
        Result := TBreakingCommitOutcome.Good;
      end;
    end;
end;

procedure TBreakingCommitSearchTests.FindsCulpritInTheMiddle;
var
  mResult: TBisectResult;
begin
  mResult := TBreakingCommitBisect.Run(10, 0, ProbeFrom(6), nil);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.Found, mResult.EndKind);
  Assert.AreEqual(5, mResult.LastGood);
  Assert.AreEqual(6, mResult.FirstBad);
  Assert.IsTrue(Length(FProbed) <= 4, 'höchstens log2(10) Schritte');
  Assert.AreEqual(Length(FProbed), Length(mResult.Steps));
  Assert.AreEqual(FProbed[0], mResult.Steps[0].Index);
end;

procedure TBreakingCommitSearchTests.FindsFirstCandidate;
var
  mResult: TBisectResult;
begin
  mResult := TBreakingCommitBisect.Run(5, 0, ProbeFrom(0), nil);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.Found, mResult.EndKind);
  Assert.AreEqual(-1, mResult.LastGood);
  Assert.AreEqual(0, mResult.FirstBad);
end;

procedure TBreakingCommitSearchTests.FindsLastCandidateWithoutBuildingIt;
var
  mResult: TBisectResult;
  mIndex: Integer;
begin
  mResult := TBreakingCommitBisect.Run(4, 0, ProbeFrom(3), nil);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.Found, mResult.EndKind);
  Assert.AreEqual(3, mResult.FirstBad);
  for mIndex in FProbed do
  begin
    Assert.AreNotEqual(3, mIndex, 'bad gilt als rot und wird nicht gebaut');
  end;
end;

procedure TBreakingCommitSearchTests.SingleCandidateNeedsNoStep;
var
  mResult: TBisectResult;
begin
  mResult := TBreakingCommitBisect.Run(1, 0, ProbeFrom(0), nil);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.Found, mResult.EndKind);
  Assert.AreEqual(0, mResult.FirstBad);
  Assert.AreEqual(0, Integer(Length(FProbed)));
end;

procedure TBreakingCommitSearchTests.SkippedStateTriesNeighbour;
var
  mResult: TBisectResult;
begin
  // Mitte von -1..9 ist 4; 4 baut nicht, also ein Nachbar.
  FSkipped := [4];
  mResult := TBreakingCommitBisect.Run(10, 0, ProbeFrom(7), nil);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.Found, mResult.EndKind);
  Assert.AreEqual(7, mResult.FirstBad);
  Assert.AreEqual(6, mResult.LastGood);
  Assert.AreEqual(4, FProbed[0]);
  Assert.AreEqual<TBreakingCommitOutcome>(TBreakingCommitOutcome.Skipped, mResult.Steps[0].Outcome);
  Assert.IsTrue((FProbed[1] = 3) or (FProbed[1] = 5), 'Nachbar der übersprungenen Mitte');
end;

procedure TBreakingCommitSearchTests.OnlySkippedStatesAreAmbiguous;
var
  mResult: TBisectResult;
begin
  FSkipped := [1, 2, 3];
  mResult := TBreakingCommitBisect.Run(5, 0, ProbeFrom(3), nil);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.Ambiguous, mResult.EndKind);
  Assert.AreEqual(0, mResult.LastGood);
  Assert.AreEqual(4, mResult.FirstBad);
end;

procedure TBreakingCommitSearchTests.SkippedFirstStatesKeepCulpritUnique;
var
  mResult: TBisectResult;
begin
  FSkipped := [0, 1];
  mResult := TBreakingCommitBisect.Run(5, 0, ProbeFrom(3), nil);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.Found, mResult.EndKind);
  Assert.AreEqual(3, mResult.FirstBad);
  Assert.AreEqual(2, mResult.LastGood);
end;

procedure TBreakingCommitSearchTests.StopsAtStepLimit;
var
  mResult: TBisectResult;
begin
  mResult := TBreakingCommitBisect.Run(100, 2, ProbeFrom(60), nil);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.StepLimit, mResult.EndKind);
  Assert.AreEqual(2, Integer(Length(FProbed)));
  Assert.IsTrue((mResult.LastGood < 60) and (mResult.FirstBad >= 60), 'Bereich enthält den Verursacher');
end;

procedure TBreakingCommitSearchTests.StopsWhenCancelled;
var
  mResult: TBisectResult;
begin
  mResult := TBreakingCommitBisect.Run(10, 0, ProbeFrom(6),
    function: Boolean
    begin
      Result := Length(FProbed) >= 1;
    end);
  Assert.AreEqual<TBisectEnd>(TBisectEnd.Cancelled, mResult.EndKind);
  Assert.AreEqual(1, Integer(Length(FProbed)));
end;

procedure TBreakingCommitSearchTests.EstimatesSteps;
begin
  Assert.AreEqual(0, TBreakingCommitBisect.EstimatedSteps(0));
  Assert.AreEqual(0, TBreakingCommitBisect.EstimatedSteps(1));
  Assert.AreEqual(1, TBreakingCommitBisect.EstimatedSteps(2));
  Assert.AreEqual(2, TBreakingCommitBisect.EstimatedSteps(3));
  Assert.AreEqual(5, TBreakingCommitBisect.EstimatedSteps(23));
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingCommitSearchTests);

end.
