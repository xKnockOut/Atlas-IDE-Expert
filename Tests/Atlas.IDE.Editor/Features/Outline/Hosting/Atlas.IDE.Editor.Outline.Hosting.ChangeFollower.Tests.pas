unit Atlas.IDE.Editor.Outline.Hosting.ChangeFollower.Tests;

// Folgen des Vergleichsstands im Takt der Gliederung (#2576): wann ein neuer Stand übernommen wird, Ausrichten am Text
// und Vergessen bei anderer Datei oder ohne Quelle.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Outline.Contract.Changes,
  Atlas.IDE.Editor.Outline.Hosting.ChangeFollower,
  Atlas.IDE.Editor.Outline.TestSupport;

type
  /// <summary>Folgen des Vergleichsstands im Takt der Gliederung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineChangeFollowerTests = class
  private
    FFake: TFakeOutlineChanges;
    FSource: IAtlasLineChangesLookup;
    FPlan: IAtlasOutlineChangePlan;
    FFollower: TAtlasOutlineChangeFollower;
    /// <summary>Ein Takt für AFileName mit dem Text AText.</summary>
    function Follow(const AFileName, AText: string): Boolean;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TakesNewComparisonOnce;
    [Test]
    procedure MovesBlocksDown;
    [Test]
    procedure MovesBlocksAgainForNewText;
    [Test]
    procedure MovesBlocksAgainForOtherOldLines;
    [Test]
    procedure EmptyListOnlyAtSecondTick;
    [Test]
    procedure MissingComparisonOnlyAtSecondTick;
    [Test]
    procedure WaitsForTextOfComparison;
    [Test]
    procedure OtherFileForgetsAtOnce;
    [Test]
    procedure WithoutSourceForgetsAtOnce;
    [Test]
    procedure LookupWithoutMarks;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges;

{ TAtlasOutlineChangeFollowerTests }

type
  /// <summary>Quelle ohne angemeldete Marken.</summary>
  TNoMarksLookup = class(TInterfacedObject, IAtlasLineChangesLookup)
  public
    function Current: IAtlasLineChanges;
  end;

function TNoMarksLookup.Current: IAtlasLineChanges;
begin
  Result := nil;
end;

procedure TAtlasOutlineChangeFollowerTests.SetUp;
begin
  FFake := TFakeOutlineChanges.Create;
  FSource := FFake;
  FPlan := OutlinePlans.Changes;
  FFollower := Default(TAtlasOutlineChangeFollower);
end;

procedure TAtlasOutlineChangeFollowerTests.TearDown;
begin
  FFollower := Default(TAtlasOutlineChangeFollower);
  FPlan := nil;
  FSource := nil;
  FFake := nil;
end;

function TAtlasOutlineChangeFollowerTests.Follow(const AFileName, AText: string): Boolean;
begin
  Result := FFollower.Follow(FPlan, FSource, AFileName, AText);
end;

procedure TAtlasOutlineChangeFollowerTests.TakesNewComparisonOnce;
begin
  Assert.IsFalse(Follow('A.pas', 'a'#10'b'), 'noch kein Vergleich');
  Assert.IsFalse(FFollower.Known);
  FFake.Compare('A.pas', 'a', 'a'#10'b');
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
  Assert.IsTrue(FFollower.Known);
  Assert.AreEqual(1, Integer(Length(FFollower.Changes)));
  Assert.AreEqual(1, FFollower.Changes[0].Line);
  // Gleicher Stand, auch neu berechnet: nichts zu tun.
  Assert.IsFalse(Follow('A.pas', 'a'#10'b'));
  FFake.Compare('A.pas', 'a', 'a'#10'b');
  Assert.IsFalse(Follow('A.pas', 'a'#10'b'));
  // Andere Zeile, andere Art, andere Zahl gelöschter Zeilen: jeweils neu.
  FFake.Compare('A.pas', 'b', 'a'#10'b');
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
  FFake.Compare('A.pas', 'x'#10'b', 'a'#10'b');
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
  FFake.Compare('A.pas', 'x'#10'y'#10'b', 'a'#10'b');
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
end;

const
  /// <summary>Zwei neue Stellen: Den zweiten Block (q; und e;) meldet der Vergleich schon ab dem e; darüber.</summary>
  cTwoBlocksOld = 'd1;'#10'p;'#10'e;'#10'x';
  cTwoBlocksNew = 'd1;'#10'd2;'#10'p;'#10'e;'#10'q;'#10'e;'#10'x';

procedure TAtlasOutlineChangeFollowerTests.MovesBlocksDown;
begin
  Assert.AreEqual(3, TAtlasLineChanges.Compute(TTextLines.SplitLines(cTwoBlocksOld),
    TTextLines.SplitLines(cTwoBlocksNew))[1].Line, 'Voraussetzung: Block beginnt beim e; darüber');
  FFake.Compare('A.pas', cTwoBlocksOld, cTwoBlocksNew);
  Assert.IsTrue(Follow('A.pas', cTwoBlocksNew));
  Assert.AreEqual(2, Integer(Length(FFollower.Changes)));
  Assert.AreEqual(4, FFollower.Changes[1].Line, 'beginnt bei q;');
  Assert.AreEqual(2, FFollower.Changes[1].Count);
end;

procedure TAtlasOutlineChangeFollowerTests.MovesBlocksAgainForNewText;
begin
  // Das letzte e; steht schon im Vergleich, die Gliederung hat dort noch eine leere Zeile.
  FFake.Compare('A.pas', cTwoBlocksOld, cTwoBlocksNew);
  Assert.IsTrue(Follow('A.pas', 'd1;'#10'd2;'#10'p;'#10'e;'#10'q;'#10#10'x'));
  Assert.AreEqual(3, FFollower.Changes[1].Line, 'im alten Text nicht zu verschieben');
  // Der neue Text kommt, der Vergleich bleibt derselbe.
  Assert.IsTrue(Follow('A.pas', cTwoBlocksNew));
  Assert.AreEqual(4, FFollower.Changes[1].Line);
  Assert.IsFalse(Follow('A.pas', cTwoBlocksNew));
end;

procedure TAtlasOutlineChangeFollowerTests.MovesBlocksAgainForOtherOldLines;
const
  cNew = 'd1;'#10'd2;'#10'p;'#10'e;'#10'x';
begin
  // Andere Vergleichsbasis: Gelöscht ist an derselben Stelle gleich viel, aber etwas anderes.
  FFake.Compare('A.pas', 'd1;'#10'p;'#10'e;'#10'q;'#10'e;'#10'x', cNew);
  Assert.IsTrue(Follow('A.pas', cNew));
  Assert.AreEqual(4, FFollower.Changes[1].Line, 'hinter e;');
  FFake.Compare('A.pas', 'd1;'#10'p;'#10'r;'#10'q;'#10'e;'#10'x', cNew);
  Assert.IsTrue(Follow('A.pas', cNew));
  Assert.AreEqual(3, FFollower.Changes[1].Line, 'vor e;');
end;

procedure TAtlasOutlineChangeFollowerTests.EmptyListOnlyAtSecondTick;
begin
  // Zuerst ohne Unterschied: Der Vergleich gilt ab dem zweiten Takt.
  FFake.Compare('A.pas', 'a', 'a');
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Known);
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsTrue(Follow('A.pas', 'a'));
  // Kurz leer, weil der Stand der Vergleichsbasis neu geladen wird: Die Marken bleiben stehen.
  FFake.Compare('A.pas', 'a', 'a');
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.AreEqual(1, Integer(Length(FFollower.Changes)));
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsFalse(Follow('A.pas', 'a'));
  // Zurückgenommen: nach dem zweiten Takt in Folge leer.
  FFake.Compare('A.pas', 'a', 'a');
  Assert.IsFalse(Follow('A.pas', 'a'), 'zählt von vorn');
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Known);
  Assert.AreEqual(0, Integer(Length(FFollower.Changes)));
end;

procedure TAtlasOutlineChangeFollowerTests.MissingComparisonOnlyAtSecondTick;
begin
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsTrue(Follow('A.pas', 'a'));
  FFake.Forget;
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Known);
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
  Assert.AreEqual(0, Integer(Length(FFollower.Changes)));
  Assert.IsFalse(Follow('A.pas', 'a'));
end;

procedure TAtlasOutlineChangeFollowerTests.WaitsForTextOfComparison;
begin
  // Der Vergleich kennt schon die neue Zeile, die Gliederung wartet noch auf die Tipppause.
  FFake.Compare('A.pas', 'a', 'a'#10'b');
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
end;

procedure TAtlasOutlineChangeFollowerTests.OtherFileForgetsAtOnce;
begin
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsTrue(Follow('A.pas', 'a'));
  // Gleiche Datei in anderer Schreibweise.
  Assert.IsFalse(FFollower.Follow(FPlan, FSource, 'a.PAS', 'a'));
  // Andere Datei: nie die Marken der alten zeigen.
  Assert.IsTrue(Follow('B.pas', 'c'));
  Assert.IsFalse(FFollower.Known);
  Assert.AreEqual(0, Integer(Length(FFollower.Changes)));
  // Ist ihr Vergleich schon fertig, gilt er sofort.
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Known);
end;

procedure TAtlasOutlineChangeFollowerTests.WithoutSourceForgetsAtOnce;
begin
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Follow(FPlan, nil, 'A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
  Assert.IsFalse(FFollower.Follow(FPlan, nil, 'A.pas', 'a'));
  Assert.IsTrue(Follow('A.pas', 'a'), 'wieder eingeschaltet');
end;

procedure TAtlasOutlineChangeFollowerTests.LookupWithoutMarks;
begin
  FSource := TNoMarksLookup.Create;
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineChangeFollowerTests);

end.
