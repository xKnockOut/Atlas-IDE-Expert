/// <summary>Stände für „Atlas-Vergleich“ (#2055) aus Git und SVN lesen.</summary>
unit Atlas.IDE.VersionControl.UnitCompare.Providers.Stands.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.VersionControl.Repository.TestSupport;

type
  /// <summary>TAtlasUnitCompareStands mit aufgezeichneten Antworten von git und svn.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasUnitCompareStandsTests = class
  private
    FRunner: TVcsPartRunner;
    FStands: IAtlasUnitCompareStands;
    /// <summary>Stände über Git bzw. SVN mit dem Aufrufer FRunner.</summary>
    procedure Open(ASvn: Boolean);
    /// <summary>Anfrage ASource zu src/Foo.pas.</summary>
    function Query(ASource: TAtlasCompareSource): TAtlasCompareQuery;
  public
    /// <summary>Stände freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zwei fertige Texte brauchen keine Versionsverwaltung.</summary>
    [Test]
    procedure TextsNeedNoRepository;
    /// <summary>Letzter Commit gegen den Text im Editor.</summary>
    [Test]
    procedure LastCommitAgainstEditor;
    /// <summary>Kennt HEAD die Unit nicht, ist sie neu.</summary>
    [Test]
    procedure UnknownUnitIsNew;
    /// <summary>Anders geschrieben als im Index, aber dieselbe Datei: nicht neu.</summary>
    [Test]
    procedure OtherSpellingIsNotNew;
    /// <summary>Commit gegen seinen ersten Vorgänger, unter SVN gegen die Revision davor.</summary>
    [Test]
    procedure CommitAgainstPrevious;
    /// <summary>Git: In einem Commit vor der Umbenennung steht die Unit unter ihrem damaligen Namen.</summary>
    [Test]
    procedure CommitBeforeRenameReadsNameOfCommit;
    /// <summary>SVN hinter einem Merge: Beide Seiten kommen aus dem Branch, der die Zeile geändert hat.</summary>
    [Test]
    procedure MergedRevisionReadsItsBranch;
    /// <summary>SVN hinter einem Merge: neu im Branch, und nichts, wenn der Server nicht antwortet.</summary>
    [Test]
    procedure MergedRevisionWithoutOldSide;
    /// <summary>Im ersten Commit ist die Unit neu.</summary>
    [Test]
    procedure FirstCommitHasNewUnit;
    /// <summary>Im flachen Klon fehlt der Vorgänger nur: keine neue Unit.</summary>
    [Test]
    procedure ShallowCloneHasNoNewUnit;
    /// <summary>Branch: nur Units, sortiert, neu, entfernt und umbenannt; Texte noch nicht.</summary>
    [Test]
    procedure BranchListsUnits;
    /// <summary>Die alte Seite einer umbenannten Unit steht unter ihrem früheren Namen.</summary>
    [Test]
    procedure RenamedUnitReadsOldName;
    /// <summary>Eine neue Unit fragt nicht nach dem alten Stand; eine Datei, die von der Platte gelöscht wurde, ist
    /// entfernt.</summary>
    [Test]
    procedure MissingSides;
    /// <summary>Fehlt eine Seite, die es laut der Liste geben muss, ist die Unit unlesbar statt neu oder
    /// entfernt.</summary>
    [Test]
    procedure KnownSidesMustBeReadable;
    /// <summary>Umbenannt und noch nicht übertragen bzw. im Commit selbst: Die alte Seite steht unter dem früheren
    /// Namen.</summary>
    [Test]
    procedure RenamedUnitIsNotNew;
    /// <summary>Ohne Arbeitskopie, ohne Abzweigpunkt und auf dem Trunk gibt es keinen Vergleich.</summary>
    [Test]
    procedure NoStandNoUnits;
    /// <summary>Ein geändertes vcs.timeoutSeconds gilt beim nächsten Öffnen, der Mindestwert bleibt.</summary>
    [Test]
    procedure TimeoutIsReadAtEachOpen;
    /// <summary>Ein Zeitlimit beim Vorgänger macht aus der Unit keine neue.</summary>
    [Test]
    procedure PreviousTimedOutIsNoNewUnit;
    /// <summary>Warum sich eine Unit nicht lesen ließ, bleibt am Ergebnis stehen.</summary>
    [Test]
    procedure ReadingFailureKeepsReason;
    /// <summary>Eine Datei, die ein anderes Programm zum Schreiben offen hält, ist lesbar.</summary>
    [Test]
    procedure ReadsFileOpenForWriting;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.IDE.VersionControl.UnitCompare.Providers.Stands;

const
  cPoint = 'a41f09c0000000000000000000000000000000aa';
  cCommit = '7be210d0000000000000000000000000000000bb';

{ TAtlasUnitCompareStandsTests }

procedure TAtlasUnitCompareStandsTests.TearDown;
begin
  FStands := nil;
end;

procedure TAtlasUnitCompareStandsTests.Open(ASvn: Boolean);
var
  mVcs: IAtlasVersionControl;
begin
  FRunner := TVcsPartRunner.Create;
  if ASvn then
  begin
    mVcs := TAtlasSvnVersionControl.Create(Root, FRunner, 'svn.exe');
  end
  else
  begin
    mVcs := TAtlasGitVersionControl.Create(Root, FRunner, 'git.exe');
  end;
  FStands := TAtlasUnitCompareStands.Create(
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := mVcs;
    end);
end;

function TAtlasUnitCompareStandsTests.Query(ASource: TAtlasCompareSource): TAtlasCompareQuery;
begin
  Result := Default(TAtlasCompareQuery);
  Result.Source := ASource;
  Result.FileName := Under('src/Foo.pas');
end;

procedure TAtlasUnitCompareStandsTests.TextsNeedNoRepository;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  FStands := TAtlasUnitCompareStands.Create(
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := nil;
    end);
  mQuery := Query(TAtlasCompareSource.Texts);
  mQuery.OldText := 'alt';
  mQuery.NewText := 'neu';
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mReading.Outcome);
  Assert.AreEqual<Integer>(1, Length(mReading.Units));
  Assert.AreEqual('alt/neu', mReading.Units[0].OldText + '/' + mReading.Units[0].NewText);
  mReading := FStands.Read(Query(TAtlasCompareSource.LastCommit));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy, mReading.Outcome);
end;

procedure TAtlasUnitCompareStandsTests.LastCommitAgainstEditor;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(False);
  FRunner.Answer('show', 'unit Foo; // früher');
  mQuery := Query(TAtlasCompareSource.LastCommit);
  mQuery.NewText := 'unit Foo; // jetzt';
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mReading.Outcome);
  Assert.AreEqual<TAtlasVcsKind>(TAtlasVcsKind.Git, mReading.Kind);
  Assert.AreEqual('unit Foo; // früher', mReading.Units[0].OldText);
  Assert.AreEqual('unit Foo; // jetzt', mReading.Units[0].NewText);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.Both), Ord(mReading.Units[0].Kind));
  Assert.AreEqual(Ord(TAtlasCompareProgress.Waiting), Ord(mReading.Units[0].Progress));
end;

procedure TAtlasUnitCompareStandsTests.UnknownUnitIsNew;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(False);
  FRunner.Fail('show');
  mQuery := Query(TAtlasCompareSource.LastCommit);
  mQuery.NewText := 'unit Foo;';
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mReading.Outcome);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.NewUnit), Ord(mReading.Units[0].Kind));
end;

procedure TAtlasUnitCompareStandsTests.OtherSpellingIsNotNew;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(False);
  FRunner.Answer('show HEAD:src/foo.pas', 'alt');
  FRunner.Fail('show');
  FRunner.Answer('ls-files', 'src/foo.pas'#0);
  FRunner.Answer('core.ignorecase', 'true'#10);
  mQuery := Query(TAtlasCompareSource.LastCommit);
  mQuery.NewText := 'unit Foo;';
  mReading := FStands.Read(mQuery);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.Both), Ord(mReading.Units[0].Kind));
  Assert.AreEqual('alt', mReading.Units[0].OldText);
end;

procedure TAtlasUnitCompareStandsTests.CommitAgainstPrevious;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(False);
  FRunner.Answer('^1', cPoint + #10);
  FRunner.Answer('rev-parse', cCommit + #10);
  FRunner.Answer('show ' + cPoint, 'davor');
  FRunner.Answer('show ' + cCommit, 'danach');
  mQuery := Query(TAtlasCompareSource.Commit);
  mQuery.Revision := cCommit;
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mReading.Outcome);
  Assert.AreEqual('davor > danach', mReading.Units[0].OldText + ' > ' + mReading.Units[0].NewText);
  Assert.AreEqual('a41f09c', mReading.OldRevision);
  Open(True);
  FRunner.Answer('-r 41', 'davor');
  FRunner.Answer('-r 42', 'danach');
  mQuery.Revision := 'r42';
  mReading := FStands.Read(mQuery);
  Assert.AreEqual('davor > danach', mReading.Units[0].OldText + ' > ' + mReading.Units[0].NewText);
  Assert.AreEqual('r41', mReading.OldRevision);
end;

procedure TAtlasUnitCompareStandsTests.CommitBeforeRenameReadsNameOfCommit;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(False);
  FRunner.Answer('^1', cPoint + #10);
  FRunner.Answer('rev-parse', cCommit + #10);
  FRunner.Fail('src/Foo.pas');
  FRunner.Answer(cPoint + ':src/Alt.pas', 'davor');
  FRunner.Answer(cCommit + ':src/Alt.pas', 'danach');
  mQuery := Query(TAtlasCompareSource.Commit);
  mQuery.Revision := cCommit;
  mQuery.RepositoryPath := 'src/Alt.pas';
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mReading.Outcome);
  Assert.AreEqual('davor > danach', mReading.Units[0].OldText + ' > ' + mReading.Units[0].NewText);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.Both), Ord(mReading.Units[0].Kind));
  Assert.AreEqual(Under('src/Foo.pas'), mReading.Units[0].FileName, 'Zeile und Sprung nennen die heutige Datei');
end;

procedure TAtlasUnitCompareStandsTests.MergedRevisionReadsItsBranch;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(True);
  FRunner.Answer('^/branches/x/src/Foo.pas@41', 'davor');
  FRunner.Answer('^/branches/x/src/Foo.pas@42', 'danach');
  mQuery := Query(TAtlasCompareSource.Commit);
  mQuery.Revision := '42';
  mQuery.RepositoryPath := '/branches/x/src/Foo.pas';
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mReading.Outcome);
  Assert.AreEqual('davor > danach', mReading.Units[0].OldText + ' > ' + mReading.Units[0].NewText);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.Both), Ord(mReading.Units[0].Kind));
  Assert.AreEqual('r41', mReading.OldRevision);
  Assert.AreEqual(Under('src/Foo.pas'), mReading.Units[0].FileName);
end;

procedure TAtlasUnitCompareStandsTests.MergedRevisionWithoutOldSide;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(True);
  FRunner.Fail('@41');
  FRunner.Answer('@42', 'danach');
  mQuery := Query(TAtlasCompareSource.Commit);
  mQuery.Revision := 'r42';
  mQuery.RepositoryPath := '/branches/x/src/Foo.pas';
  mReading := FStands.Read(mQuery);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.NewUnit), Ord(mReading.Units[0].Kind));
  Assert.AreEqual('danach', mReading.Units[0].NewText);
  Open(True);
  FRunner.Fail('@42');
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mReading.Outcome);
  Assert.AreEqual<Integer>(0, Length(mReading.Units));
end;

procedure TAtlasUnitCompareStandsTests.FirstCommitHasNewUnit;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(False);
  FRunner.Fail('^1');
  FRunner.Answer('rev-parse', cCommit + #10);
  FRunner.Answer('show', 'erster Stand');
  mQuery := Query(TAtlasCompareSource.Commit);
  mQuery.Revision := cCommit;
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mReading.Outcome);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.NewUnit), Ord(mReading.Units[0].Kind));
  Assert.AreEqual('erster Stand', mReading.Units[0].NewText);
end;

procedure TAtlasUnitCompareStandsTests.ShallowCloneHasNoNewUnit;
var
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  Open(False);
  FRunner.Answer('cat-file -p ' + cCommit, 'tree ' + cPoint + #10'parent ' + cPoint + #10#10'Text'#10);
  FRunner.Fail('^1');
  FRunner.Answer('rev-parse', cCommit + #10);
  FRunner.Answer('show', 'Stand');
  mQuery := Query(TAtlasCompareSource.Commit);
  mQuery.Revision := cCommit;
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mReading.Outcome);
  Assert.IsTrue(mReading.Stand.Shallow);
  Assert.AreEqual(0, Integer(Length(mReading.Units)));
  Open(False);
  // Der erste Commit: „parent“ steht nur in seiner Nachricht.
  FRunner.Answer('cat-file -p ' + cCommit, 'tree ' + cPoint + #10#10'parent '#10);
  FRunner.Fail('^1');
  FRunner.Answer('rev-parse', cCommit + #10);
  FRunner.Answer('show', 'Stand');
  mReading := FStands.Read(mQuery);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.NewUnit), Ord(mReading.Units[0].Kind));
end;

procedure TAtlasUnitCompareStandsTests.BranchListsUnits;
var
  mReading: TAtlasCompareReading;
  mUnit: TAtlasCompareUnit;
  mText: string;
begin
  Open(False);
  FRunner.Answer('for-each-ref', cCommit + ':refs/heads/main'#10);
  FRunner.Answer('merge-base', cPoint + #10);
  FRunner.Answer('diff', 'M'#0'src/Foo.pas'#0'D'#0'src/Weg.pas'#0'R090'#0'src/Alt.pas'#0'src/Bar.pas'#0 +
    'M'#0'readme.md'#0);
  FRunner.Answer('ls-files', 'src/Neu.pas'#0'notiz.txt'#0);
  mReading := FStands.Read(Query(TAtlasCompareSource.BranchPoint));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mReading.Outcome);
  Assert.AreEqual('a41f09c', mReading.OldRevision);
  mText := '';
  for mUnit in mReading.Units do
  begin
    mText := mText + ExtractFileName(mUnit.FileName) + ' ' + IntToStr(Ord(mUnit.Kind)) + ' ' +
      ExtractFileName(mUnit.OldFileName) + '|';
  end;
  Assert.AreEqual('Bar.pas 0 Alt.pas|Foo.pas 0 |Neu.pas 1 |Weg.pas 2 |', mText);
end;

procedure TAtlasUnitCompareStandsTests.RenamedUnitReadsOldName;
var
  mReading: TAtlasCompareReading;
  mUnit: TAtlasCompareUnit;
begin
  Open(False);
  FRunner.Answer('src/Alt.pas', 'unit Alt;');
  mReading := Default(TAtlasCompareReading);
  mReading.Stand := TAtlasVcsBaseStand.Make(cPoint, '');
  mUnit := Default(TAtlasCompareUnit);
  mUnit.FileName := Under('src/Bar.pas');
  mUnit.OldFileName := Under('src/Alt.pas');
  mUnit := FStands.ReadUnit(mReading, mUnit, 'unit Bar;');
  Assert.AreEqual('unit Alt; > unit Bar;', mUnit.OldText + ' > ' + mUnit.NewText);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.Both), Ord(mUnit.Kind));
end;

procedure TAtlasUnitCompareStandsTests.MissingSides;
var
  mUnit: TAtlasCompareUnit;
begin
  Open(False);
  mUnit := Default(TAtlasCompareUnit);
  mUnit.FileName := Under('src/Foo.pas');
  mUnit.Kind := TAtlasCompareUnitKind.NewUnit;
  mUnit := FStands.ReadUnit(Default(TAtlasCompareReading), mUnit, 'unit Foo;');
  Assert.AreEqual<Integer>(0, Length(FRunner.Calls), 'neu: kein Aufruf');
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.NewUnit), Ord(mUnit.Kind));
  FRunner.Answer('show', 'unit Foo;');
  mUnit := FStands.Read(Query(TAtlasCompareSource.LastCommit)).Units[0];
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.RemovedUnit), Ord(mUnit.Kind), 'nicht auf der Platte');
  mUnit.Kind := TAtlasCompareUnitKind.NewUnit;
  mUnit := FStands.ReadUnit(Default(TAtlasCompareReading), mUnit, '');
  Assert.AreEqual(Ord(TAtlasCompareProgress.Unreadable), Ord(mUnit.Progress), 'weder alt noch neu');
end;

procedure TAtlasUnitCompareStandsTests.KnownSidesMustBeReadable;
var
  mUnit, mRead: TAtlasCompareUnit;
begin
  Open(False);
  mUnit := Default(TAtlasCompareUnit);
  mUnit.FileName := Under('src/Foo.pas');
  FRunner.Answer('show', 'unit Foo;');
  mRead := FStands.ReadUnit(Default(TAtlasCompareReading), mUnit, '');
  Assert.AreEqual(Ord(TAtlasCompareProgress.Unreadable), Ord(mRead.Progress), 'nicht auf der Platte');
  Open(False);
  FRunner.Fail('show');
  mRead := FStands.ReadUnit(Default(TAtlasCompareReading), mUnit, 'unit Foo;');
  Assert.AreEqual(Ord(TAtlasCompareProgress.Unreadable), Ord(mRead.Progress), 'kein alter Stand');
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.Both), Ord(mRead.Kind));
  mUnit.Kind := TAtlasCompareUnitKind.RemovedUnit;
  mRead := FStands.ReadUnit(Default(TAtlasCompareReading), mUnit, '');
  Assert.AreEqual(Ord(TAtlasCompareProgress.Unreadable), Ord(mRead.Progress), 'entfernt');
end;

procedure TAtlasUnitCompareStandsTests.RenamedUnitIsNotNew;
const
  cRenamed = 'R097'#0'src/Alt.pas'#0'src/Foo.pas'#0;
var
  mQuery: TAtlasCompareQuery;
  mUnit: TAtlasCompareUnit;
begin
  Open(False);
  FRunner.Fail('HEAD:src/Foo.pas');
  FRunner.Answer('HEAD:src/Alt.pas', 'unit Alt;');
  FRunner.Answer('diff', cRenamed);
  mQuery := Query(TAtlasCompareSource.LastCommit);
  mQuery.NewText := 'unit Foo;';
  mUnit := FStands.Read(mQuery).Units[0];
  Assert.AreEqual('unit Alt; > unit Foo;', mUnit.OldText + ' > ' + mUnit.NewText);
  Assert.AreEqual(Ord(TAtlasCompareUnitKind.Both), Ord(mUnit.Kind));
  Assert.AreEqual(Under('src/Alt.pas'), mUnit.OldFileName);
  Open(False);
  FRunner.Answer('^1', cPoint + #10);
  FRunner.Answer('rev-parse', cCommit + #10);
  FRunner.Fail(cPoint + ':src/Foo.pas');
  FRunner.Answer(cPoint + ':src/Alt.pas', 'davor');
  FRunner.Answer('--diff-filter=R ' + cPoint + ' ' + cCommit, cRenamed);
  FRunner.Answer('show ' + cCommit, 'danach');
  mQuery := Query(TAtlasCompareSource.Commit);
  mQuery.Revision := cCommit;
  mUnit := FStands.Read(mQuery).Units[0];
  Assert.AreEqual('davor > danach', mUnit.OldText + ' > ' + mUnit.NewText);
  Assert.AreEqual(Under('src/Alt.pas'), mUnit.OldFileName);
end;

procedure TAtlasUnitCompareStandsTests.NoStandNoUnits;
var
  mReading: TAtlasCompareReading;
begin
  Open(False);
  FRunner.Fail('for-each-ref');
  mReading := FStands.Read(Query(TAtlasCompareSource.BranchPoint));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mReading.Outcome);
  Open(True);
  FRunner.Answer('relative-url', '^/trunk'#10);
  mReading := FStands.Read(Query(TAtlasCompareSource.BranchPoint));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mReading.Outcome, 'Trunk');
  Assert.AreEqual<Integer>(0, Length(mReading.Units));
end;

procedure TAtlasUnitCompareStandsTests.TimeoutIsReadAtEachOpen;
var
  mSettingMs, mUsedMs: Cardinal;
  mFolder: string;
  mOpen: TAtlasCompareOpen;
begin
  mSettingMs := 15000;
  mUsedMs := 0;
  mFolder := '';
  mOpen := TAtlasUnitCompareStands.Opener(
    function(AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl
    begin
      mFolder := AFolder;
      mUsedMs := ATimeoutMs;
      Result := nil;
    end,
    function(AMinimumMs: Cardinal): Cardinal
    begin
      Result := AMinimumMs;
      if mSettingMs > Result then
      begin
        Result := mSettingMs;
      end;
    end, 60000);
  Assert.IsNull(mOpen('Repo'));
  Assert.AreEqual('Repo', mFolder);
  Assert.AreEqual<Cardinal>(60000, mUsedMs);
  mSettingMs := 120000;
  mOpen('Repo');
  Assert.AreEqual<Cardinal>(120000, mUsedMs);
end;

/// <summary>Stände über Git mit dem Aufrufer ARunner; Wurzel der Arbeitskopie ist ARoot.</summary>
function GitStands(const ARoot: string; const ARunner: IAtlasVcsRunner): IAtlasUnitCompareStands;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasGitVersionControl.Create(ARoot, ARunner, 'git.exe');
  Result := TAtlasUnitCompareStands.Create(
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := mVcs;
    end);
end;

procedure TAtlasUnitCompareStandsTests.PreviousTimedOutIsNoNewUnit;
var
  mRunner: TFakeRunner;
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
begin
  mRunner := TFakeRunner.Create;
  FStands := GitStands(Root, mRunner);
  mRunner.Answer('rev-parse', cCommit + #10);
  mRunner.Fail('rev-parse ' + cCommit + '^1^{commit}', TAtlasVcsOutcome.TimedOut);
  mRunner.Answer('show', 'Stand');
  mQuery := Query(TAtlasCompareSource.Commit);
  mQuery.Revision := cCommit;
  mReading := FStands.Read(mQuery);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, mReading.Outcome, string.Join('|', mRunner.Calls));
  Assert.AreEqual(0, Integer(Length(mReading.Units)));
end;

procedure TAtlasUnitCompareStandsTests.ReadingFailureKeepsReason;
var
  mRunner: TFakeRunner;
  mReading: TAtlasCompareReading;
  mUnit: TAtlasCompareUnit;
begin
  mRunner := TFakeRunner.Create;
  FStands := GitStands(Root, mRunner);
  mRunner.Fail('show', TAtlasVcsOutcome.TimedOut);
  mReading := FStands.Read(Query(TAtlasCompareSource.LastCommit));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, mReading.Outcome);
  Assert.AreEqual(0, Integer(Length(mReading.Units)));
  mUnit := Default(TAtlasCompareUnit);
  mUnit.FileName := Under('src/Foo.pas');
  mUnit := FStands.ReadUnit(Default(TAtlasCompareReading), mUnit, 'unit Foo;');
  Assert.AreEqual(Ord(TAtlasCompareProgress.Unreadable), Ord(mUnit.Progress));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, mUnit.Outcome);
end;

procedure TAtlasUnitCompareStandsTests.ReadsFileOpenForWriting;
var
  mFolder, mFile: string;
  mUnit: TAtlasCompareUnit;
  mWriter: TFileStream;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-compare-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(mFolder);
  try
    mFile := TPath.Combine(mFolder, 'Foo.pas');
    TFile.WriteAllText(mFile, 'unit Foo;');
    mUnit := Default(TAtlasCompareUnit);
    mUnit.FileName := mFile;
    mUnit.Kind := TAtlasCompareUnitKind.NewUnit;
    Open(False);
    mWriter := TFileStream.Create(mFile, fmOpenReadWrite or fmShareDenyNone);
    try
      mUnit := FStands.ReadUnit(Default(TAtlasCompareReading), mUnit, '');
    finally
      mWriter.Free;
    end;
    Assert.AreEqual(Ord(TAtlasCompareProgress.Waiting), Ord(mUnit.Progress));
    Assert.AreEqual('unit Foo;', mUnit.NewText);
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitCompareStandsTests);

end.
