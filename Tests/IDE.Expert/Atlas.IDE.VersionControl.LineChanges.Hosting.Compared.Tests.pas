/// Tests für den letzten Vergleich der Änderungsmarken (#507, #898):
/// Atlas.IDE.VersionControl.LineChanges.Hosting.Compared.
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Compared.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Compared;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasComparedLinesTests = class
  private
    FCompared: TAtlasComparedLines;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StaleTextIsNotUsable;
    /// <summary>Nach dem Speichern liest Atlas blame neu; der Text und damit die Blöcke bleiben.</summary>
    [Test]
    procedure PendingOnlyForTheSameText;
    [Test]
    procedure StagingPerChange;
    [Test]
    procedure WithoutIndexNothingIsStageable;
    [Test]
    procedure DiffHasBothSides;
    [Test]
    procedure ComputeComparesTextAndIndex;
    /// <summary>Kommt während des Vergleichs ein neuer Stand, gilt das Ergebnis nur bis zum nächsten Takt.</summary>
    [Test]
    procedure ResultOvertakenByANewStandIsStale;
    /// <summary>„Block stagen“ fehlt unter SVN und ohne Arbeitskopie, ohne Marken und ausgeschaltet.</summary>
    [Test]
    procedure StageOnlyUnderGit;
  end;

implementation

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.VersionControl.Repository.Contract;

{ TAtlasComparedLinesTests }

procedure TAtlasComparedLinesTests.Setup;
begin
  FCompared := Default(TAtlasComparedLines);
  FCompared.Text := 'neu';
  FCompared.Old := ['alt'];
  FCompared.Lines := ['neu'];
  SetLength(FCompared.Changes, 2);
  FCompared.Staged := [True, False];
end;

procedure TAtlasComparedLinesTests.TearDown;
begin
  FCompared := Default(TAtlasComparedLines);
end;

procedure TAtlasComparedLinesTests.StaleTextIsNotUsable;
begin
  Assert.AreEqual('neu', FCompared.UsableText);
  FCompared.Stale := True;
  Assert.AreEqual('', FCompared.UsableText);
end;

procedure TAtlasComparedLinesTests.PendingOnlyForTheSameText;
begin
  Assert.IsFalse(FCompared.Pending('neu'), 'Vergleich ist fertig');
  FCompared.Stale := True;
  Assert.IsTrue(FCompared.Pending('neu'));
  Assert.IsFalse(FCompared.Pending('neu und mehr'));
end;

procedure TAtlasComparedLinesTests.StagingPerChange;
begin
  Assert.IsTrue(FCompared.InIndex(0));
  Assert.IsFalse(FCompared.Stageable(0));
  Assert.IsFalse(FCompared.InIndex(1));
  Assert.IsTrue(FCompared.Stageable(1));
end;

procedure TAtlasComparedLinesTests.WithoutIndexNothingIsStageable;
begin
  Assert.IsFalse(FCompared.Stageable(-1));
  Assert.IsFalse(FCompared.Stageable(2));
  FCompared.Staged := nil;
  Assert.IsFalse(FCompared.Stageable(1));
  Assert.IsFalse(FCompared.InIndex(0));
end;

procedure TAtlasComparedLinesTests.DiffHasBothSides;
var
  mDiff: TAtlasLineDiff;
begin
  mDiff := FCompared.Diff;
  Assert.AreEqual('alt', mDiff.Old[0]);
  Assert.AreEqual('neu', mDiff.New[0]);
  Assert.AreEqual(2, Integer(Length(mDiff.Changes)));
end;

procedure TAtlasComparedLinesTests.ComputeComparesTextAndIndex;
begin
  FCompared := TAtlasComparedLines.Compute('a'#10'neu'#10'c'#10'd', ['a', 'b', 'c'], ['a', 'neu', 'c'], True);
  Assert.AreEqual(#10, FCompared.LineBreak);
  Assert.AreEqual(2, Integer(Length(FCompared.Changes)));
  Assert.IsTrue(FCompared.InIndex(0), 'schon aufgenommen');
  Assert.IsTrue(FCompared.Stageable(1));
  Assert.IsTrue(FCompared.Shown);
  Assert.AreEqual('a'#10'neu'#10'c'#10'd', FCompared.UsableText);
  // Ohne Staging-Bereich (SVN, andere Vergleichsbasis) und ohne Zeilenende im Text.
  FCompared := TAtlasComparedLines.Compute('neu', ['alt'], nil, False);
  Assert.AreEqual(string(sLineBreak), FCompared.LineBreak);
  Assert.IsFalse(FCompared.Stageable(0));
end;

procedure TAtlasComparedLinesTests.ResultOvertakenByANewStandIsStale;
var
  mDone: TAtlasComparedLines;
begin
  mDone := TAtlasComparedLines.Compute('neu', ['alt'], nil, False);
  FCompared.Expire;
  FCompared.Busy := True;
  FCompared.Take(mDone);
  Assert.AreEqual('neu', FCompared.UsableText, 'der Vergleich begann nach dem neuen Stand');
  Assert.IsFalse(FCompared.Busy);
  FCompared.Busy := True;
  FCompared.Expire;
  FCompared.Take(mDone);
  Assert.IsTrue(FCompared.Pending('neu'));
  FCompared.Busy := True;
  FCompared.Take(mDone);
  Assert.IsFalse(FCompared.Pending('neu'), 'nur einmal wiederholt');
end;

procedure TAtlasComparedLinesTests.StageOnlyUnderGit;
begin
  Assert.IsTrue(TAtlasComparedLines.StageOffered(True, True, TAtlasVcsKind.Git));
  Assert.IsFalse(TAtlasComparedLines.StageOffered(True, True, TAtlasVcsKind.Svn));
  Assert.IsFalse(TAtlasComparedLines.StageOffered(True, True, TAtlasVcsKind.None));
  Assert.IsFalse(TAtlasComparedLines.StageOffered(False, True, TAtlasVcsKind.Git));
  Assert.IsFalse(TAtlasComparedLines.StageOffered(True, False, TAtlasVcsKind.Git));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComparedLinesTests);

end.
