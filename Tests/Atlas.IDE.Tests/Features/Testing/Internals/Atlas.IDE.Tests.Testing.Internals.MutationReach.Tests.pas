unit Atlas.IDE.Tests.Testing.Internals.MutationReach.Tests;

// Welche Tests ein Mutant braucht (#2399): Tests der Methode, lokale Routinen über die äußere, im Zweifel alle Tests
// (nicht in der Antwort, Testunit, Antwort mit Grenze, Durchläufe im Abdeckungsbericht, zu viele Namen für --run),
// keine Tests ohne Grenze und ohne Durchläufe, Überladungen, Entscheidung je Routine, Tiefe und Einstellung, gesparte
// Zeit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasMutationReachTests = class
  public
    [Test]
    procedure SelectsTheTestsOfTheMethod;
    [Test]
    procedure LocalRoutineUsesTheOuterMethod;
    [Test]
    procedure UnknownRoutineGetsAllTests;
    [Test]
    procedure TestUnitGetsAllTests;
    [Test]
    procedure NoTestAndNoHitMeansNone;
    [Test]
    procedure IncompleteAnswerKeepsAllTests;
    [Test]
    procedure CoverageReportKeepsAllTests;
    [Test]
    procedure OverloadsChooseTheLine;
    [Test]
    procedure TooManyNamesFallBackToAllTests;
    [Test]
    procedure DecidesOncePerRoutine;
    [Test]
    procedure NamesAndAtBeyondTheListAreAllTests;
    [Test]
    procedure DepthIsAtLeastThree;
    [Test]
    procedure SettingChoosesFiltering;
    [Test]
    procedure SavedTimeByKind;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.CoveredBy,
  Atlas.IDE.Tests.Testing.Internals.Mutants,
  Atlas.IDE.Tests.Testing.Internals.MutationPlan,
  Atlas.IDE.Tests.Testing.Internals.MutationReach;

/// <summary>Test mit vollem Namen AName (Unit.Fixture.Methode); der Name für --run ist derselbe.</summary>
function CoveredTest(const AName: string): TAtlasCoveredTest;
begin
  Result := Default(TAtlasCoveredTest);
  Result.Name := AName;
  Result.RunNames := TArray<string>.Create(AName);
end;

/// <summary>Methode AName am Kopf in Zeile ALine mit den Tests ATests.</summary>
function CoveredMethod(const AName: string; ALine: Integer; const ATests: TArray<TAtlasCoveredTest>):
  TAtlasCoveredMethod;
begin
  Result := Default(TAtlasCoveredMethod);
  Result.Name := AName;
  Result.Line := ALine;
  Result.Tests := ATests;
end;

function CoveredOf(const AMethods: TArray<TAtlasCoveredMethod>): TAtlasCoveredUnit;
begin
  Result := Default(TAtlasCoveredUnit);
  Result.UnitName := 'Atlas.Core.Durations';
  Result.HasTestUnit := True;
  Result.Methods := AMethods;
end;

function RoutineOf(const AName: string; ALine, AEndLine: Integer): TAtlasMutantRoutine;
begin
  Result := Default(TAtlasMutantRoutine);
  Result.Name := AName;
  Result.Line := ALine;
  Result.EndLine := AEndLine;
end;

/// <summary>Drei Tests in zwei Fixtures.</summary>
function ThreeTests: TArray<TAtlasCoveredTest>;
begin
  Result := TArray<TAtlasCoveredTest>.Create(CoveredTest('U.TFooTests.A'), CoveredTest('U.TFooTests.B'),
    CoveredTest('U.TOtherTests.C'));
end;

/// <summary>Bericht mit AHits Durchläufen an jeder Zeile.</summary>
function HitsOf(AHits: Integer): TAtlasMutationHits;
begin
  Result :=
    function(ALine: Integer): Integer
    begin
      Result := AHits;
    end;
end;

{ TAtlasMutationReachTests }

procedure TAtlasMutationReachTests.SelectsTheTestsOfTheMethod;
var
  mReach: TAtlasMutationReach;
begin
  mReach := TAtlasMutationReaches.ReachOf(CoveredOf(TArray<TAtlasCoveredMethod>.Create(
    CoveredMethod('TFoo.Bar', 10, ThreeTests))), RoutineOf('TFoo.Bar', 10, 20), nil);
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.Tests, mReach.Kind);
  Assert.AreEqual(3, Integer(Length(mReach.Names)));
  Assert.AreEqual('U.TFooTests.A', mReach.Names[0]);
  Assert.AreEqual(3, mReach.Tests);
  Assert.AreEqual(2, mReach.Fixtures, 'TFooTests und TOtherTests');
end;

procedure TAtlasMutationReachTests.LocalRoutineUsesTheOuterMethod;
var
  mCovered: TAtlasCoveredUnit;
  mReach: TAtlasMutationReach;
begin
  mCovered := CoveredOf(TArray<TAtlasCoveredMethod>.Create(CoveredMethod('TFoo.Bar', 10, ThreeTests),
    CoveredMethod('Slowest', 40, TArray<TAtlasCoveredTest>.Create(CoveredTest('U.TFooTests.D')))));
  mReach := TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Bar.Helper', 12, 15), nil);
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.Tests, mReach.Kind);
  Assert.AreEqual(3, mReach.Tests, 'die Tests der äußeren Methode');
  mReach := TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('Slowest.Inner.Deeper', 42, 44), nil);
  Assert.AreEqual(1, mReach.Tests, 'auch über zwei Ebenen');
  Assert.AreEqual('U.TFooTests.D', mReach.Names[0]);
end;

procedure TAtlasMutationReachTests.UnknownRoutineGetsAllTests;
var
  mReach: TAtlasMutationReach;
begin
  // Destruktoren und Routinen, die die Antwort nicht kennt, stehen nicht darin: nie „ohne Abdeckung“ raten.
  mReach := TAtlasMutationReaches.ReachOf(CoveredOf(TArray<TAtlasCoveredMethod>.Create(
    CoveredMethod('TFoo.Bar', 10, nil))), RoutineOf('TFoo.Destroy', 30, 35), nil);
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.All, mReach.Kind);
  Assert.AreEqual(0, Integer(Length(mReach.Names)));
end;

procedure TAtlasMutationReachTests.TestUnitGetsAllTests;
var
  mCovered: TAtlasCoveredUnit;
begin
  mCovered := CoveredOf(TArray<TAtlasCoveredMethod>.Create(CoveredMethod('TFoo.Bar', 10, ThreeTests)));
  mCovered.IsTestUnit := True;
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.All,
    TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Bar', 10, 20), nil).Kind);
end;

procedure TAtlasMutationReachTests.NoTestAndNoHitMeansNone;
var
  mCovered: TAtlasCoveredUnit;
begin
  mCovered := CoveredOf(TArray<TAtlasCoveredMethod>.Create(CoveredMethod('TFoo.Bar', 10, nil)));
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.None,
    TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Bar', 10, 20), nil).Kind, 'ohne Bericht');
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.None,
    TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Bar', 10, 20), HitsOf(-1)).Kind, 'Bericht ohne Datei');
end;

procedure TAtlasMutationReachTests.IncompleteAnswerKeepsAllTests;
var
  mCovered: TAtlasCoveredUnit;
begin
  // Der Server stieß an eine Grenze: Es können Tests fehlen.
  mCovered := CoveredOf(TArray<TAtlasCoveredMethod>.Create(CoveredMethod('TFoo.Bar', 10, nil)));
  mCovered.Incomplete := True;
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.All,
    TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Bar', 10, 20), nil).Kind);
end;

procedure TAtlasMutationReachTests.CoverageReportKeepsAllTests;
var
  mCovered: TAtlasCoveredUnit;
begin
  // Kein Test auf dem Aufrufweg, der Bericht zeigt aber Durchläufe (virtuell, Ereignis, RTTI): alle Tests.
  mCovered := CoveredOf(TArray<TAtlasCoveredMethod>.Create(CoveredMethod('TFoo.Bar', 10, nil)));
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.All,
    TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Bar', 10, 20), HitsOf(3)).Kind);
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.None,
    TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Bar', 10, 20), HitsOf(0)).Kind,
    'der Bericht bestätigt: nicht durchlaufen');
end;

procedure TAtlasMutationReachTests.OverloadsChooseTheLine;
var
  mCovered: TAtlasCoveredUnit;
  mReach: TAtlasMutationReach;
begin
  mCovered := CoveredOf(TArray<TAtlasCoveredMethod>.Create(
    CoveredMethod('TFoo.Add', 5, TArray<TAtlasCoveredTest>.Create(CoveredTest('U.TFooTests.A'),
    CoveredTest('U.TFooTests.B'))),
    CoveredMethod('TFoo.Add', 20, TArray<TAtlasCoveredTest>.Create(CoveredTest('U.TFooTests.B'),
    CoveredTest('U.TFooTests.C')))));
  mReach := TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Add', 20, 25), nil);
  Assert.AreEqual(2, mReach.Tests, 'die Überladung an der Zeile');
  Assert.AreEqual('U.TFooTests.C', mReach.Names[1]);
  // Keine Zeile trifft: beide, jeder Test einmal.
  mReach := TAtlasMutationReaches.ReachOf(mCovered, RoutineOf('TFoo.Add', 99, 105), nil);
  Assert.AreEqual(3, mReach.Tests, 'alle Überladungen, B nur einmal');
  Assert.AreEqual(3, Integer(Length(mReach.Names)));
end;

procedure TAtlasMutationReachTests.TooManyNamesFallBackToAllTests;
var
  mTests: TArray<TAtlasCoveredTest>;
  mIndex: Integer;
  mReach: TAtlasMutationReach;
begin
  // Über TDUnitXCommandLine.cMaxRunLength bekäme die Test-EXE ohnehin alle Tests.
  mTests := nil;
  for mIndex := 1 to 300 do
  begin
    mTests := mTests + [CoveredTest('U.TFooTests.' + StringOfChar(Char('A'), 90) + IntToStr(mIndex))];
  end;
  mReach := TAtlasMutationReaches.ReachOf(CoveredOf(TArray<TAtlasCoveredMethod>.Create(
    CoveredMethod('TFoo.Bar', 10, mTests))), RoutineOf('TFoo.Bar', 10, 20), nil);
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.All, mReach.Kind);
  Assert.AreEqual(0, Integer(Length(mReach.Names)));
end;

procedure TAtlasMutationReachTests.DecidesOncePerRoutine;
var
  mJobs: TArray<TAtlasMutationJob>;
  mReaches: TArray<TAtlasMutationReach>;
  mJob: TAtlasMutationJob;
begin
  mJobs := nil;
  mJob := Default(TAtlasMutationJob);
  mJob.Routine := RoutineOf('TFoo.Bar', 10, 20);
  mJobs := mJobs + [mJob, mJob];
  mJob.Routine := RoutineOf('TFoo.Baz', 30, 40);
  mJobs := mJobs + [mJob];
  mReaches := TAtlasMutationReaches.ForJobs(mJobs, CoveredOf(TArray<TAtlasCoveredMethod>.Create(
    CoveredMethod('TFoo.Bar', 10, ThreeTests), CoveredMethod('TFoo.Baz', 30, nil))), nil);
  Assert.AreEqual(3, Integer(Length(mReaches)));
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.Tests, mReaches[0].Kind);
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.Tests, mReaches[1].Kind, 'zweiter Mutant');
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.None, mReaches[2].Kind);
  Assert.AreEqual(2, TAtlasMutationReaches.CountOf(mReaches, TAtlasMutationReachKind.Tests));
  Assert.AreEqual(1, TAtlasMutationReaches.CountOf(mReaches, TAtlasMutationReachKind.None));
  Assert.AreEqual(0, TAtlasMutationReaches.CountOf(mReaches, TAtlasMutationReachKind.All));
end;

procedure TAtlasMutationReachTests.NamesAndAtBeyondTheListAreAllTests;
var
  mReaches: TArray<TAtlasMutationReach>;
begin
  mReaches := TAtlasMutationReaches.EveryTest(2);
  Assert.AreEqual(2, Integer(Length(mReaches)));
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.All, mReaches[1].Kind);
  Assert.IsTrue(TAtlasMutationReaches.NamesOf(mReaches, 0) = nil, 'alle Tests: kein Filter');
  // Der Lauf ohne Mutation hat die Stelle -1, Jobs ohne Eintrag stehen jenseits der Liste.
  Assert.IsTrue(TAtlasMutationReaches.NamesOf(nil, -1) = nil);
  Assert.AreEqual<TAtlasMutationReachKind>(TAtlasMutationReachKind.All, TAtlasMutationReaches.At(nil, 5).Kind);
  mReaches[0] := TAtlasMutationReaches.ReachOf(CoveredOf(TArray<TAtlasCoveredMethod>.Create(
    CoveredMethod('TFoo.Bar', 10, ThreeTests))), RoutineOf('TFoo.Bar', 10, 20), nil);
  Assert.AreEqual(3, Integer(Length(TAtlasMutationReaches.NamesOf(mReaches, 0))));
  Assert.IsTrue(TAtlasMutationReaches.NamesOf(mReaches, 1) = nil);
end;

procedure TAtlasMutationReachTests.DepthIsAtLeastThree;
begin
  Assert.AreEqual(3, TAtlasMutationReaches.DepthOf(1));
  Assert.AreEqual(3, TAtlasMutationReaches.DepthOf(3));
  Assert.AreEqual(5, TAtlasMutationReaches.DepthOf(5), 'eine tiefere Einstellung bleibt');
end;

procedure TAtlasMutationReachTests.SettingChoosesFiltering;
begin
  Assert.IsTrue(TAtlasMutationReaches.Filtering('reaching'));
  Assert.IsFalse(TAtlasMutationReaches.Filtering('all'));
  Assert.IsFalse(TAtlasMutationReaches.Filtering(' ALL '));
  Assert.IsTrue(TAtlasMutationReaches.Filtering(''), 'Unbekanntes ist die Vorgabe reaching');
end;

procedure TAtlasMutationReachTests.SavedTimeByKind;
begin
  // Ausgangslage: Bau und Tests zusammen 1000 ms, davon Tests 600 ms.
  Assert.AreEqual(1000, TAtlasMutationReaches.SavedMs(TAtlasMutationReachKind.None, 1000, 600, -1),
    'ohne Abdeckung: ein ganzer Durchgang');
  Assert.AreEqual(500, TAtlasMutationReaches.SavedMs(TAtlasMutationReachKind.Tests, 1000, 600, 100),
    'ausgewählte Tests: Abstand der Testzeit');
  Assert.AreEqual(0, TAtlasMutationReaches.SavedMs(TAtlasMutationReachKind.Tests, 1000, 600, 900),
    'langsamer als die Ausgangslage: nichts');
  Assert.AreEqual(0, TAtlasMutationReaches.SavedMs(TAtlasMutationReachKind.Tests, 1000, 600, -1),
    'Tests liefen nicht (Bau scheiterte)');
  Assert.AreEqual(0, TAtlasMutationReaches.SavedMs(TAtlasMutationReachKind.All, 1000, 600, 600));
end;

end.
