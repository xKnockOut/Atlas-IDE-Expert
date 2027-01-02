unit Atlas.VersionControl.Repository.Providers.Svn.Internals.CommitSplit.Tests;

// Änderungen auf Änderungslisten verteilen und zurücknehmen mit echtem svn (#2589): Datei mit Blöcken für zwei Commits,
// umbenannte, nicht versionierte und schon eingeordnete Dateien, zweiter Lauf, Fehler mitten im Lauf. Fehlt svn, enden
// die Tests ohne Prüfung.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasSvnCommitSplitTests = class
  private
    FFolder: string;
    FWorkingCopy: string;
    FSvn: string;
    FRunner: IAtlasVcsRunner;
    FSplit: IAtlasVcsCommitSplit;
    FPlan: TAtlasVcsSplitPlan;
    function Svn(const AArguments: TArray<string>): string;
    procedure Write(const AName, AText: string);
    /// <summary>Nimmt AName mit je einem Block für die Commits ACommits in den Plan auf.</summary>
    procedure Plan(const AName, AOldName: string; const ACommits: TArray<Integer>);
    /// <summary>Überträgt vier Dateien und ändert sie; Notiz.txt ist neu und nicht versioniert.</summary>
    procedure ChangeFiles;
    /// <summary>Listen und ihre Dateien, je Zeile "Liste|Datei", sortiert: svn nennt sie in beliebiger Folge.
    /// </summary>
    function Lists: string;
    function Apply(AProblem: TAtlasVcsSplitProblem): TAtlasVcsSplitResult;
    /// <summary>Überträgt Ordner "alt" mit A.pas und B.pas und Kasse.pas und ändert Kasse.pas; der Plan legt sie in den
    /// ersten Commit.</summary>
    procedure ChangeBesideFolder;
    /// <summary>Legt die Listen an: AResult nennt ANeedFolder (relative Pfade) als nur mit Ordner übertragbar, für den
    /// zweiten Commit gibt es keine Liste, und die erste lässt sich übertragen.</summary>
    procedure ExpectNeedFolder(const ANeedFolder: TArray<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FilesGoToListsAndBack;
    /// <summary>Eine eigene Liste des Benutzers und eine nicht versionierte Datei bleiben, wie sie sind.</summary>
    [Test]
    procedure ForeignListsAndNewFilesStayOut;
    [Test]
    procedure SecondRunReplacesLists;
    [Test]
    procedure RevertedFileIsRefused;
    /// <summary>Eine geänderte Eigenschaft des Ordners darüber gilt nicht als Änderung der Datei.</summary>
    [Test]
    procedure RevertedFileIsRefusedBelowChangedFolder;
    /// <summary>Dateien aus einem neuen Ordner kommen in keine Liste und stehen im Ergebnis.</summary>
    [Test]
    procedure FilesOfNewFolderAreNamed;
    /// <summary>Dasselbe gilt für Dateien aus einem verschobenen Ordner.</summary>
    [Test]
    procedure FilesOfMovedFolderAreNamed;
    /// <summary>Dasselbe gilt für Dateien aus einem gelöschten Ordner.</summary>
    [Test]
    procedure FilesOfDeletedFolderAreNamed;
    /// <summary>Von Hand gelöschte Datei: svn überträgt sie erst nach svn delete.</summary>
    [Test]
    procedure MissingFileIsNamed;
    /// <summary>Antwortet svn nicht rechtzeitig, meldet es das Ergebnis.</summary>
    [Test]
    procedure TimeoutIsReported;
    [Test]
    procedure FailureRestoresFormerLists;
    /// <summary>Ein Dateiname mit „-“ am Anfang ist für svn keine Option.</summary>
    [Test]
    procedure LeadingHyphenIsNoOption;
    [Test]
    procedure ListNames;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Tests.VcsTools,
  Atlas.VersionControl.Repository.TestSupport,
  Atlas.VersionControl.Repository.Internals.SvnParser,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.VersionControl.Repository.Providers.Svn.Internals.CommitSplit,
  Core.VersionControl.TestSupport,
  Shell.Composition.Platform;

{ TAtlasSvnCommitSplitTests }

function TAtlasSvnCommitSplitTests.Svn(const AArguments: TArray<string>): string;
begin
  Result := Exec(FRunner, FSvn, AArguments, FWorkingCopy);
end;

procedure TAtlasSvnCommitSplitTests.Write(const AName, AText: string);
begin
  TFile.WriteAllBytes(TPath.Combine(FWorkingCopy, AName), TEncoding.UTF8.GetBytes(AText));
end;

procedure TAtlasSvnCommitSplitTests.Setup;
begin
  FPlan := Default(TAtlasVcsSplitPlan);
  FSvn := TNeededVcsTools.Svn('Atlas.VersionControl.Repository.Providers.Svn.Internals.CommitSplit.Tests');
  if SvnAdminOf(FSvn) = '' then
  begin
    FSvn := '';
    Exit;
  end;
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Split-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  FWorkingCopy := TPath.Combine(FFolder, 'wc');
  FRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  CreateSvnWorkingCopy(FRunner, FSvn, FFolder, TPath.Combine(FFolder, 'ablage'), FWorkingCopy);
  FSplit := TAtlasSvnVersionControl.Create(FWorkingCopy, FRunner, FSvn) as IAtlasVcsCommitSplit;
end;

procedure TAtlasSvnCommitSplitTests.TearDown;
begin
  FSplit := nil;
  FRunner := nil;
  if FFolder <> '' then
  begin
    RemoveFolder(FFolder);
  end;
  FFolder := '';
  FWorkingCopy := '';
  FSvn := '';
  FPlan := Default(TAtlasVcsSplitPlan);
end;

procedure TAtlasSvnCommitSplitTests.Plan(const AName, AOldName: string; const ACommits: TArray<Integer>);
var
  mFile: TAtlasVcsSplitFile;
  mIndex: Integer;
begin
  mFile := Default(TAtlasVcsSplitFile);
  mFile.Path := TPath.Combine(FWorkingCopy, AName);
  if AOldName <> '' then
  begin
    mFile.OldPath := TPath.Combine(FWorkingCopy, AOldName);
  end;
  SetLength(mFile.Blocks, Length(ACommits));
  for mIndex := 0 to High(ACommits) do
  begin
    mFile.Blocks[mIndex].Commit := ACommits[mIndex];
  end;
  FPlan.Files := FPlan.Files + [mFile];
end;

procedure TAtlasSvnCommitSplitTests.ChangeFiles;
begin
  Write('Kasse.pas', 'unit Kasse;'#10);
  Write('a@2.pas', 'unit a;'#10);
  Write('Alt.pas', 'unit Alt;'#10);
  Write('Eigen.pas', 'unit Eigen;'#10);
  Svn(['add', '-q', 'Kasse.pas', 'a@2.pas@', 'Alt.pas', 'Eigen.pas']);
  Svn(['commit', '-q', '-m', 'Start', '--username', 'atlas']);
  Svn(['update', '-q']);
  Write('Kasse.pas', 'unit KASSE;'#10);
  Write('a@2.pas', 'unit A;'#10);
  Write('Eigen.pas', 'unit EIGEN;'#10);
  Svn(['move', '-q', 'Alt.pas', 'Laden.pas']);
  Write('Notiz.txt', 'neu'#10);
  Svn(['changelist', '-q', 'Meine', 'Eigen.pas']);
  FPlan.Messages := ['Zweite zuerst'#10'Rest', 'Laden'];
  Plan('Kasse.pas', '', [1, 0]);
  Plan('a@2.pas', '', [1]);
  Plan('Laden.pas', 'Alt.pas', [1]);
end;

function TAtlasSvnCommitSplitTests.Lists: string;
var
  mPath: TAtlasSvnListedPath;
  mLines: TArray<string>;
begin
  mLines := nil;
  for mPath in TAtlasSvnParser.ParseChangeLists(Svn(['status', '--xml']), FWorkingCopy) do
  begin
    if mPath.ChangeList <> '' then
    begin
      mLines := mLines + [mPath.ChangeList + '|' + ExtractFileName(mPath.Path)];
    end;
  end;
  TArray.Sort<string>(mLines);
  Result := string.Join(#10, mLines);
end;

function TAtlasSvnCommitSplitTests.Apply(AProblem: TAtlasVcsSplitProblem): TAtlasVcsSplitResult;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FSplit.Apply(FPlan, Result));
  Assert.AreEqual<TAtlasVcsSplitProblem>(AProblem, Result.Problem, Result.Details);
end;

procedure TAtlasSvnCommitSplitTests.FilesGoToListsAndBack;
var
  mResult: TAtlasVcsSplitResult;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Nothing);
  ChangeFiles;
  mResult := Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('Atlas 1: Zweite zuerst,Atlas 2: Laden', string.Join(',', mResult.Commits));
  Assert.AreEqual('Atlas 1: Zweite zuerst|Kasse.pas'#10'Atlas 2: Laden|Alt.pas'#10'Atlas 2: Laden|Laden.pas'#10 +
    'Atlas 2: Laden|a@2.pas'#10'Meine|Eigen.pas', Lists);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual('Meine|Eigen.pas', Lists);
end;

procedure TAtlasSvnCommitSplitTests.ForeignListsAndNewFilesStayOut;
var
  mResult: TAtlasVcsSplitResult;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ChangeFiles;
  FPlan.Files := nil;
  FPlan.Messages := ['Alles', 'Laden'];
  ForceDirectories(TPath.Combine(FWorkingCopy, 'neu'));
  Write('neu/Tief.txt', 'neu'#10);
  Plan('Eigen.pas', '', [0]);
  Plan('Notiz.txt', '', [0]);
  Plan('neu' + PathDelim + 'Tief.txt', '', [0]);
  Plan('Kasse.pas', '', [TAtlasVcsSplitBlock.cNoCommit]);
  Plan('Laden.pas', '', [1]);
  mResult := Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual(3, Integer(Length(mResult.Skipped)));
  Assert.AreEqual('Tief.txt', ExtractFileName(mResult.Skipped[2]));
  Assert.AreEqual(',Atlas 2: Laden', string.Join(',', mResult.Commits), 'je Commit des Plans ein Eintrag');
  Assert.AreEqual('Atlas 2: Laden|Laden.pas'#10'Meine|Eigen.pas', Lists);
end;

procedure TAtlasSvnCommitSplitTests.SecondRunReplacesLists;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ChangeFiles;
  Apply(TAtlasVcsSplitProblem.None);
  FPlan.Files := nil;
  FPlan.Messages := ['Nur Kasse'];
  Plan('Kasse.pas', '', [0]);
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('Atlas 1: Nur Kasse|Kasse.pas'#10'Meine|Eigen.pas', Lists);
end;

procedure TAtlasSvnCommitSplitTests.RevertedFileIsRefused;
var
  mResult: TAtlasVcsSplitResult;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ChangeFiles;
  Svn(['revert', '-q', 'Kasse.pas']);
  mResult := Apply(TAtlasVcsSplitProblem.Changed);
  Assert.AreEqual(-1, mResult.FailedCommit);
  Assert.AreEqual('Meine|Eigen.pas', Lists);
end;

procedure TAtlasSvnCommitSplitTests.RevertedFileIsRefusedBelowChangedFolder;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ChangeFiles;
  Svn(['propset', '-q', 'svn:ignore', '*.dcu', '.']);
  Svn(['revert', '-q', 'Kasse.pas']);
  Assert.AreEqual(TPath.Combine(FWorkingCopy, 'Kasse.pas'), Apply(TAtlasVcsSplitProblem.Changed).Details);
  Assert.AreEqual('Meine|Eigen.pas', Lists);
end;

procedure TAtlasSvnCommitSplitTests.ChangeBesideFolder;
begin
  ForceDirectories(TPath.Combine(FWorkingCopy, 'alt'));
  Write('alt/A.pas', 'unit A;'#10);
  Write('alt/B.pas', 'unit B;'#10);
  Write('Kasse.pas', 'unit Kasse;'#10);
  Svn(['add', '-q', 'Kasse.pas', 'alt']);
  Svn(['commit', '-q', '-m', 'Start', '--username', 'atlas']);
  Svn(['update', '-q']);
  Write('Kasse.pas', 'unit KASSE;'#10);
  FPlan.Messages := ['Kasse', 'Ordner'];
  Plan('Kasse.pas', '', [0]);
end;

procedure TAtlasSvnCommitSplitTests.ExpectNeedFolder(const ANeedFolder: TArray<string>);
var
  mResult: TAtlasVcsSplitResult;
  mBefore, mIndex: Integer;
begin
  mResult := Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('Atlas 1: Kasse,', string.Join(',', mResult.Commits));
  Assert.AreEqual(0, Integer(Length(mResult.Skipped)));
  Assert.AreEqual(Integer(Length(ANeedFolder)), Integer(Length(mResult.NeedFolder)));
  for mIndex := 0 to High(ANeedFolder) do
  begin
    Assert.AreEqual(TPath.Combine(FWorkingCopy, ANeedFolder[mIndex].Replace('/', PathDelim)),
      mResult.NeedFolder[mIndex]);
  end;
  Assert.AreEqual('Atlas 1: Kasse|Kasse.pas', Lists);
  Svn(['update', '-q']);
  mBefore := Svn(['info', '--show-item', 'revision']).ToInteger;
  Svn(['commit', '-q', '-m', 'Liste', '--changelist', 'Atlas 1: Kasse', '--username', 'atlas']);
  Svn(['update', '-q']);
  Assert.AreEqual(mBefore + 1, Svn(['info', '--show-item', 'revision']).ToInteger);
end;

procedure TAtlasSvnCommitSplitTests.FilesOfNewFolderAreNamed;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ChangeBesideFolder;
  ForceDirectories(TPath.Combine(FWorkingCopy, 'neu'));
  Write('neu/N.pas', 'unit N;'#10);
  Svn(['add', '-q', 'neu']);
  Plan('neu' + PathDelim + 'N.pas', '', [1]);
  ExpectNeedFolder(['neu/N.pas']);
end;

procedure TAtlasSvnCommitSplitTests.FilesOfMovedFolderAreNamed;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ChangeBesideFolder;
  Svn(['move', '-q', 'alt', 'um']);
  Write('um/A.pas', 'unit AA;'#10);
  Plan('um' + PathDelim + 'A.pas', 'alt' + PathDelim + 'A.pas', [1]);
  ExpectNeedFolder(['um/A.pas', 'alt/A.pas']);
end;

procedure TAtlasSvnCommitSplitTests.FilesOfDeletedFolderAreNamed;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ChangeBesideFolder;
  Svn(['delete', '-q', 'alt']);
  Plan('alt' + PathDelim + 'A.pas', '', [1]);
  // svn status nennt nur den Ordner; ob er einer ist, steht nicht darin.
  Plan('alt', '', [1]);
  ExpectNeedFolder(['alt/A.pas', 'alt']);
end;

procedure TAtlasSvnCommitSplitTests.MissingFileIsNamed;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  ChangeBesideFolder;
  TFile.Delete(TPath.Combine(FWorkingCopy, 'alt/A.pas'));
  Plan('alt' + PathDelim + 'A.pas', '', [1]);
  ExpectNeedFolder(['alt/A.pas']);
end;

procedure TAtlasSvnCommitSplitTests.TimeoutIsReported;
var
  mRunner: TFakeRunner;
  mKeep: IAtlasVcsRunner;
  mSplit: IAtlasVcsCommitSplit;
  mResult: TAtlasVcsSplitResult;
begin
  mRunner := TFakeRunner.Create;
  mKeep := mRunner;
  mRunner.Outcome := TAtlasVcsOutcome.TimedOut;
  mSplit := TAtlasSvnVersionControl.Create(Root, mKeep, 'svn') as IAtlasVcsCommitSplit;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, mSplit.Apply(Default(TAtlasVcsSplitPlan), mResult));
  Assert.AreEqual(Cardinal(TAtlasVcsBranchStep.cLongTimeoutMs), mRunner.Timeouts[0]);
end;

procedure TAtlasSvnCommitSplitTests.FailureRestoresFormerLists;
const
  cStatus = '<status><target path="."><entry path="A.pas"><wc-status item="modified"/></entry></target>' +
    '<changelist name="Atlas 1: Vorher"><entry path="B.pas"><wc-status item="modified"/></entry></changelist></status>';
var
  mRunner: TVcsPartRunner;
  mKeep: IAtlasVcsRunner;
  mSplit: IAtlasVcsCommitSplit;
  mPlan: TAtlasVcsSplitPlan;
  mResult: TAtlasVcsSplitResult;
begin
  mRunner := TVcsPartRunner.Create;
  mKeep := mRunner;
  mRunner.Answer('status', cStatus);
  mRunner.Fail('Atlas 1: Neu');
  mPlan := Default(TAtlasVcsSplitPlan);
  mPlan.Messages := ['Neu'];
  SetLength(mPlan.Files, 1);
  mPlan.Files[0].Path := Under('A.pas');
  SetLength(mPlan.Files[0].Blocks, 1);
  mSplit := TAtlasSvnVersionControl.Create(Root, mKeep, 'svn') as IAtlasVcsCommitSplit;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mSplit.Apply(mPlan, mResult));
  Assert.AreEqual<TAtlasVcsSplitProblem>(TAtlasVcsSplitProblem.Rejected, mResult.Problem);
  Assert.AreEqual(0, mResult.FailedCommit);
  Assert.AreEqual(0, Integer(Length(mResult.Commits)));
  Assert.AreEqual(5, Integer(Length(mRunner.Calls)));
  Assert.EndsWith('--remove B.pas@', mRunner.Calls[1]);
  Assert.EndsWith('--remove A.pas@', mRunner.Calls[3]);
  Assert.EndsWith('Atlas 1: Vorher B.pas@', mRunner.Calls[4]);
end;

procedure TAtlasSvnCommitSplitTests.LeadingHyphenIsNoOption;
const
  cStatus = '<status><target path="."><entry path="-A.pas"><wc-status item="modified"/></entry></target></status>';
var
  mRunner: TVcsPartRunner;
  mKeep: IAtlasVcsRunner;
  mSplit: IAtlasVcsCommitSplit;
  mPlan: TAtlasVcsSplitPlan;
  mResult: TAtlasVcsSplitResult;
begin
  mRunner := TVcsPartRunner.Create;
  mKeep := mRunner;
  mRunner.Answer('status', cStatus);
  mPlan := Default(TAtlasVcsSplitPlan);
  mPlan.Messages := ['Neu'];
  SetLength(mPlan.Files, 1);
  mPlan.Files[0].Path := Under('-A.pas');
  SetLength(mPlan.Files[0].Blocks, 1);
  mSplit := TAtlasSvnVersionControl.Create(Root, mKeep, 'svn') as IAtlasVcsCommitSplit;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mSplit.Apply(mPlan, mResult));
  Assert.EndsWith('Atlas 1: Neu ./-A.pas@', mRunner.Calls[1]);
end;

procedure TAtlasSvnCommitSplitTests.ListNames;
begin
  Assert.AreEqual('Atlas 3: Titel', TAtlasSvnCommitSplitPart.ListName(2, 'Titel '#10#10'Text'));
  Assert.AreEqual('Atlas 1:', Trim(TAtlasSvnCommitSplitPart.ListName(0, '')));
  Assert.AreEqual(TAtlasSvnCommitSplitPart.cMaxTitle + Integer(Length('Atlas 1: ')),
    Integer(Length(TAtlasSvnCommitSplitPart.ListName(0, StringOfChar(Char('x'), 200)))));
  Assert.IsTrue(TAtlasSvnCommitSplitPart.IsOwnList('Atlas 12: Titel'));
  Assert.IsFalse(TAtlasSvnCommitSplitPart.IsOwnList('Atlas: Titel'));
  Assert.IsFalse(TAtlasSvnCommitSplitPart.IsOwnList('Atlas neu: Titel'));
  Assert.IsFalse(TAtlasSvnCommitSplitPart.IsOwnList('Meine'));
  Assert.IsFalse(TAtlasSvnCommitSplitPart.IsOwnList(''));
end;

end.
