/// <summary>Tests zu „Zum Commit“ und „Vergleich“: Dateien und Unterschiede eines Commits aus Git.</summary>
unit Atlas.IDE.Tests.Testing.Internals.BreakingCommit.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.TestSupport,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tests.Testing.Internals.BreakingCommit;

type
  /// <summary>Lesen eines Commits über den Git-Anbieter mit aufgezeichneten Antworten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TBreakingCommitTests = class
  private
    /// <summary>Antworten von Git; gehört FRunnerRef.</summary>
    FRunner: TVcsPartRunner;
    /// <summary>Hält FRunner.</summary>
    FRunnerRef: IAtlasVcsRunner;
    /// <summary>Commit cHash1 lesen.</summary>
    function Read(AWithDiff: Boolean): TAtlasBreakingCommitContent;
  public
    /// <summary>Läufer mit drei geänderten Dateien anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Läufer freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Diff: volle Pfade, keine Abfrage der Inhalte.</summary>
    [Test]
    procedure FilesWithoutReadingContents;
    /// <summary>Geänderte, neue und gelöschte Datei im Diff.</summary>
    [Test]
    procedure DiffOfChangedNewAndDeletedFile;
    /// <summary>Binärdateien erscheinen nur mit ihrem Kopf.</summary>
    [Test]
    procedure BinaryFileOnlyWithHeader;
    /// <summary>Fehler von Git kommt als Ergebnis zurück, ohne halben Diff.</summary>
    [Test]
    procedure FailureOfGitIsReported;
    /// <summary>Geänderter Stand eines Submoduls: Der Diff nennt beide Commits, die übrigen Dateien bleiben.</summary>
    [Test]
    procedure SubmoduleShowsItsRevision;
    /// <summary>Ohne Versionsverwaltung: gescheitert statt Zugriffsverletzung.</summary>
    [Test]
    procedure WithoutVersionControlFailed;
    /// <summary>Mehr als cMaxFiles Dateien: Der Diff nennt, wie viele fehlen.</summary>
    [Test]
    procedure ManyFilesAreLimited;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Providers.Git;

const
  /// <summary>Teil der Befehlszeile, die die Dateien eines Commits liefert.</summary>
  cNames = '--name-status';

{ TBreakingCommitTests }

procedure TBreakingCommitTests.Setup;
begin
  FRunner := TVcsPartRunner.Create;
  FRunnerRef := FRunner;
end;

procedure TBreakingCommitTests.TearDown;
begin
  FRunner := nil;
  FRunnerRef := nil;
end;

function TBreakingCommitTests.Read(AWithDiff: Boolean): TAtlasBreakingCommitContent;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasGitVersionControl.Create(Root, FRunnerRef, 'git');
  Result := TAtlasIdeBreakingCommit.Read(mVcs, Root, cHash1, AWithDiff);
end;

procedure TBreakingCommitTests.FilesWithoutReadingContents;
var
  mContent: TAtlasBreakingCommitContent;
begin
  FRunner.Answer(cNames, 'M'#0'src/A.pas'#0'A'#0'Neu.pas'#0);
  mContent := Read(False);
  Assert.IsTrue(mContent.Outcome = TAtlasVcsOutcome.Ok);
  Assert.AreEqual(2, Integer(Length(mContent.Files)));
  Assert.AreEqual(Under('src/A.pas'), mContent.Files[0]);
  Assert.AreEqual(0, Integer(Length(mContent.Diff)));
  Assert.AreEqual(1, Integer(Length(FRunner.Calls)), 'nur die Liste');
end;

procedure TBreakingCommitTests.DiffOfChangedNewAndDeletedFile;
var
  mContent: TAtlasBreakingCommitContent;
begin
  FRunner.Answer(cNames, 'M'#0'src/A.pas'#0'A'#0'Neu.pas'#0'D'#0'Weg.pas'#0);
  FRunner.Answer(cHash1 + '^1:src/A.pas', 'eins'#10'zwei');
  FRunner.Answer(cHash1 + ':src/A.pas', 'eins'#10'drei');
  FRunner.Answer(cHash1 + ':Neu.pas', 'neu');
  FRunner.Answer(cHash1 + '^1:Weg.pas', 'weg');
  mContent := Read(True);
  Assert.IsTrue(mContent.Outcome = TAtlasVcsOutcome.Ok);
  Assert.AreEqual('--- a/src/A.pas|+++ b/src/A.pas|@@ -1,2 +1,2 @@| eins|-zwei|+drei||' +
    '--- a/Neu.pas|+++ b/Neu.pas|@@ -0,0 +1 @@|+neu||' +
    '--- a/Weg.pas|+++ b/Weg.pas|@@ -1 +0,0 @@|-weg|', string.Join('|', mContent.Diff));
end;

procedure TBreakingCommitTests.BinaryFileOnlyWithHeader;
var
  mContent: TAtlasBreakingCommitContent;
begin
  FRunner.Answer(cNames, 'M'#0'Bild.res'#0);
  FRunner.Answer(cHash1 + '^1:Bild.res', TBytes.Create(1, 0, 2));
  FRunner.Answer(cHash1 + ':Bild.res', TBytes.Create(1, 0, 3));
  mContent := Read(True);
  Assert.AreEqual('--- a/Bild.res|+++ b/Bild.res|', string.Join('|', mContent.Diff));
end;

procedure TBreakingCommitTests.FailureOfGitIsReported;
var
  mContent: TAtlasBreakingCommitContent;
begin
  FRunner.Answer(cNames, 'M'#0'A.pas'#0'M'#0'B.pas'#0);
  FRunner.Fail(cHash1 + ':B.pas');
  mContent := Read(True);
  Assert.IsTrue(mContent.Outcome = TAtlasVcsOutcome.Failed);
  Assert.AreEqual(0, Integer(Length(mContent.Diff)));
end;

procedure TBreakingCommitTests.SubmoduleShowsItsRevision;
const
  cOld = '1111111111111111111111111111111111111111';
  cNew = '2222222222222222222222222222222222222222';
var
  mContent: TAtlasBreakingCommitContent;
begin
  FRunner.Answer(cNames, 'M'#0'lib/sub'#0'M'#0'A.pas'#0);
  FRunner.FailWith(':lib/sub', 'fatal: bad object');
  FRunner.Answer(cHash1 + '^1 -- lib/sub', '160000 commit ' + cOld + #9'lib/sub'#0);
  FRunner.Answer(cHash1 + ' -- lib/sub', '160000 commit ' + cNew + #9'lib/sub'#0);
  FRunner.Answer(cHash1 + '^1:A.pas', 'alt');
  FRunner.Answer(cHash1 + ':A.pas', 'neu');
  mContent := Read(True);
  Assert.IsTrue(mContent.Outcome = TAtlasVcsOutcome.Ok);
  Assert.AreEqual('--- a/lib/sub|+++ b/lib/sub|@@ -1 +1 @@|-Subproject commit ' + cOld + '|+Subproject commit ' + cNew +
    '||--- a/A.pas|+++ b/A.pas|@@ -1 +1 @@|-alt|+neu|', string.Join('|', mContent.Diff));
end;

procedure TBreakingCommitTests.WithoutVersionControlFailed;
begin
  Assert.IsTrue(TAtlasIdeBreakingCommit.Read(nil, Root, cHash1, True).Outcome = TAtlasVcsOutcome.Failed);
end;

procedure TBreakingCommitTests.ManyFilesAreLimited;
var
  mNames: TStringBuilder;
  mIndex: Integer;
  mContent: TAtlasBreakingCommitContent;
begin
  mNames := TStringBuilder.Create;
  try
    for mIndex := 1 to TAtlasIdeBreakingCommit.cMaxFiles + 2 do
    begin
      mNames.Append('M'#0'F').Append(mIndex).Append('.pas'#0);
    end;
    FRunner.Answer(cNames, mNames.ToString);
  finally
    mNames.Free;
  end;
  mContent := Read(True);
  Assert.AreEqual(TAtlasIdeBreakingCommit.cMaxFiles + 2, Integer(Length(mContent.Files)));
  Assert.AreEqual(2 * TAtlasIdeBreakingCommit.cMaxFiles + 1, Integer(Length(FRunner.Calls)));
  Assert.IsTrue(mContent.Diff[High(mContent.Diff)].Contains(' 2 '), 'Zahl der übrigen');
end;

end.
