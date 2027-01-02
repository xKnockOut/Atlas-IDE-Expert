/// <summary>SVN-Anbieter mit echtem svn: Umlaute und Leerzeichen im Pfad, Branches in Ordnern, Gesamt-Checkout,
/// Externals und Konflikte. Ohne svn und svnadmin prüft die Unit nichts.</summary>
unit Atlas.VersionControl.Repository.Providers.RealSvn.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison;

type
  /// <summary>Repository mit „Zubehör neu/trunk“ (Src/A.pas, Src/B.pas, External Basis) und „Basis/trunk“.</summary>
  [TestFixture]
  TAtlasVcsRealSvnTests = class
  private
    FSvn: string;
    FRunner: IAtlasVcsRunner;
    FFolder: string;
    FWork: string;
    /// <summary>svn AArguments in der Arbeitskopie; Ausgabe ohne Leerraum am Rand.</summary>
    function Svn(const AArguments: TArray<string>): string;
    /// <summary>Schreibt AText in die Datei AName der Arbeitskopie.</summary>
    procedure Put(const AName, AText: string);
    /// <summary>Überträgt die Arbeitskopie und bringt sie auf den neuen Stand.</summary>
    procedure Commit(const AMessage: string);
    /// <summary>Wechselt die Arbeitskopie zu APath im Projekt.</summary>
    procedure Switch(const APath: string);
    /// <summary>Anbieter für die Arbeitskopie; AScope ist der gefragte Ordner eines Gesamt-Checkouts.</summary>
    function Vcs(const AScope: string): IAtlasVersionControl;
    /// <summary>Vergleichsbasis AKind mit AName.</summary>
    function Stand(const AVcs: IAtlasVersionControl; AKind: TAtlasVcsBaseKind; const AName: string)
      : TAtlasVcsBaseStand;
    /// <summary>Checkt das ganze Repository aus; FWork ist danach dieser Ordner.</summary>
    procedure CheckoutAll;
  public
    /// <summary>Legt Repository und Arbeitskopie an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Entfernt beides wieder.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Umlaute in svn:externals überstehen das Festschreiben, auch an einem Ordner mit „@“.</summary>
    [Test]
    procedure ExternalsKeepUmlauts;
    /// <summary>Ursprung hinter einem Merge und Suche im Log bei einem Projekt mit Umlaut und Leerzeichen.</summary>
    [Test]
    procedure HistoryWorksUnderEncodedPath;
    /// <summary>Baum- und Eigenschaftskonflikt stehen als Konflikt in der Liste.</summary>
    [Test]
    procedure ListsTreeAndPropertyConflicts;
    /// <summary>Branch in einem Ordner: Abzweigpunkt und Inhalt aus trunk; ein einfacher Ordner zweigt nirgends ab.
    /// </summary>
    [Test]
    procedure ComparesNestedBranch;
    /// <summary>Gesamt-Checkout: Änderungen und Externals nur des gefragten Branches; Anlegen mit festgeschriebenem
    /// External gelingt.</summary>
    [Test]
    procedure WholeCheckoutKeepsBranchesApart;
    /// <summary>Eine Datei, die mit „-“ beginnt, ist lesbar.</summary>
    [Test]
    procedure ReadsFileStartingWithDash;
    /// <summary>„Server prüfen“ zählt auch bei einem External mit Leerzeichen.</summary>
    [Test]
    procedure CountsCommitsOfPathWithBlank;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.VersionControl.Repository.Contract.ChangedFiles,
  Atlas.VersionControl.Repository.Providers.Svn,
  Core.VersionControl.TestSupport,
  Shell.Composition.Platform;

const
  cProject = 'Zubehör neu';
  cText = 'eins'#10'zwei'#10;

{ TAtlasVcsRealSvnTests }

function TAtlasVcsRealSvnTests.Svn(const AArguments: TArray<string>): string;
begin
  Result := Exec(FRunner, FSvn, AArguments + ['--non-interactive'], FWork);
end;

procedure TAtlasVcsRealSvnTests.Put(const AName, AText: string);
var
  mFileName: string;
begin
  mFileName := TPath.Combine(FWork, AName.Replace('/', PathDelim));
  ForceDirectories(ExtractFileDir(mFileName));
  TFile.WriteAllBytes(mFileName, TEncoding.UTF8.GetBytes(AText));
end;

procedure TAtlasVcsRealSvnTests.Commit(const AMessage: string);
begin
  Svn(['commit', '-q', '-m', AMessage, '--username', 'atlas']);
  Svn(['update', '-q']);
end;

procedure TAtlasVcsRealSvnTests.Switch(const APath: string);
begin
  Svn(['switch', '-q', '--ignore-externals', '^/' + cProject + '/' + APath]);
end;

function TAtlasVcsRealSvnTests.Vcs(const AScope: string): IAtlasVersionControl;
begin
  Result := TAtlasSvnVersionControl.Create(FWork, FRunner, FSvn, 60000, AScope);
end;

function TAtlasVcsRealSvnTests.Stand(const AVcs: IAtlasVersionControl; AKind: TAtlasVcsBaseKind;
  const AName: string): TAtlasVcsBaseStand;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    (AVcs as IAtlasVcsComparison).ResolveBase(TAtlasVcsBase.Make(AKind, AName), '', Result));
end;

procedure TAtlasVcsRealSvnTests.CheckoutAll;
var
  mUrl: string;
begin
  mUrl := Svn(['info', '--show-item', 'repos-root-url', '.']);
  Svn(['checkout', '-q', mUrl, TPath.Combine(FFolder, 'alles')]);
  FWork := TPath.Combine(FFolder, 'alles');
end;

procedure TAtlasVcsRealSvnTests.Setup;
var
  mPath: string;
begin
  FSvn := TNeededVcsTools.Svn('Atlas.VersionControl.Repository.Providers.RealSvn.Tests');
  if SvnAdminOf(FSvn) = '' then
  begin
    FSvn := '';
    Exit;
  end;
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Svn-' + TGUID.NewGuid.ToString.Substring(1, 8));
  FWork := TPath.Combine(FFolder, 'wc');
  ForceDirectories(FFolder);
  FRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  CreateSvnWorkingCopy(FRunner, FSvn, FFolder, TPath.Combine(FFolder, 'ablage'), FWork);
  // Je Ordner eine Revision ab 2: Mit einem gemeinsamen neuen Ordner darüber lehnt svn mehrere Ziele ab.
  for mPath in TArray<string>.Create('Basis/trunk', 'Basis neu/trunk', cProject + '/trunk',
    cProject + '/branches/features') do
  begin
    Svn(['mkdir', '-q', '--parents', '-m', mPath, '^/' + mPath, '--username', 'atlas']);
  end;
  Svn(['switch', '-q', '--ignore-ancestry', '^/' + cProject + '/trunk']);
  Put('Src/A.pas', cText);
  Put('Src/B.pas', cText);
  Svn(['add', '-q', 'Src']);
  Svn(['propset', '-q', 'svn:externals', '^/Basis/trunk Basis', '.']);
  Commit('ATL-1 Start');
end;

procedure TAtlasVcsRealSvnTests.TearDown;
begin
  FRunner := nil;
  if FFolder <> '' then
  begin
    RemoveFolder(FFolder);
  end;
  FFolder := '';
  FWork := '';
  FSvn := '';
end;

procedure TAtlasVcsRealSvnTests.ExternalsKeepUmlauts;
const
  cLine = '^/B%C3%BCro/trunk Büro';
var
  mExternals: IAtlasVcsSvnExternals;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  Assert.IsTrue(Supports(Vcs(''), IAtlasVcsSvnExternals, mExternals));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mExternals.SetExternals('', cLine + #10));
  Assert.IsTrue(Svn(['propget', '--xml', 'svn:externals', '.']).Contains(cLine));
  Svn(['mkdir', '-q', 'Src/lib@2@']);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mExternals.SetExternals('Src/lib@2', cLine + #10));
  Assert.IsTrue(Svn(['propget', '--xml', 'svn:externals', 'Src/lib@2@']).Contains(cLine));
end;

procedure TAtlasVcsRealSvnTests.HistoryWorksUnderEncodedPath;
var
  mFile, mMerge: string;
  mOrigin: TAtlasVcsLineOrigin;
  mEntries: TArray<TAtlasVcsLogEntry>;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  Svn(['copy', '-q', '-m', 'Branch', '^/' + cProject + '/trunk', '^/' + cProject + '/branches/b']);
  Switch('branches/b');
  Put('Src/A.pas', cText.Replace('zwei', 'ZWEI'));
  Commit('ATL-7 zwei');
  Switch('trunk');
  Svn(['merge', '-q', '^/' + cProject + '/branches/b']);
  Commit('Merge b');
  mFile := TPath.Combine(TPath.Combine(FWork, 'Src'), 'A.pas');
  mMerge := Svn(['info', '--show-item', 'last-changed-revision', '.']);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    (Vcs('') as IAtlasVcsLineOrigin).LineOrigin(mFile, 2, mMerge, mOrigin));
  Assert.AreEqual(mMerge, mOrigin.Merge);
  Assert.AreEqual('ATL-7 zwei', mOrigin.Message);
  Assert.AreEqual('/' + cProject + '/branches/b/Src/A.pas', mOrigin.Path);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    (Vcs('') as IAtlasVcsHistory).SearchLog('ATL-1 Start', 10, mEntries));
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.AreEqual(mFile, mEntries[0].Files[Length(mEntries[0].Files) - 2].Path, 'liegt in der Arbeitskopie');
end;

procedure TAtlasVcsRealSvnTests.ListsTreeAndPropertyConflicts;
var
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
  mConflicts: string;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  Svn(['copy', '-q', '-m', 'Branch', '^/' + cProject + '/trunk', '^/' + cProject + '/branches/b']);
  Svn(['delete', '-q', 'Src/A.pas']);
  Svn(['propset', '-q', 'atlas:x', 'trunk', 'Src/B.pas']);
  Commit('trunk');
  Switch('branches/b');
  Put('Src/A.pas', cText + 'drei'#10);
  Put('Src/B.pas', 'null'#10 + cText);
  Svn(['propset', '-q', 'atlas:x', 'b', 'Src/B.pas']);
  Commit('b');
  Put('Src/B.pas', 'NULL'#10 + cText);
  Svn(['merge', '-q', '--accept', 'postpone', '^/' + cProject + '/trunk']);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, Vcs('').Changes(mChanges));
  mConflicts := '';
  for mChange in mChanges do
  begin
    if mChange.Kind = TAtlasVcsChangeKind.Conflicted then
    begin
      mConflicts := mConflicts + ExtractFileName(mChange.Path) + '|';
    end;
  end;
  Assert.AreEqual('A.pas|B.pas|', mConflicts);
end;

procedure TAtlasVcsRealSvnTests.ComparesNestedBranch;
var
  mVcs: IAtlasVersionControl;
  mContent: TBytes;
  mFound: Boolean;
  mFile, mTrunk: string;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  mTrunk := Svn(['info', '--show-item', 'revision', '-r', 'HEAD', '.']);
  Assert.AreEqual('', Stand(Vcs(''), TAtlasVcsBaseKind.BranchPoint, '').Revision, 'trunk');
  Svn(['copy', '-q', '-m', 'Branch', '^/' + cProject + '/trunk', '^/' + cProject + '/branches/features/x']);
  Switch('branches/features/x');
  mVcs := Vcs('');
  Assert.AreEqual(IntToStr(StrToInt(mTrunk) + 1), Stand(mVcs, TAtlasVcsBaseKind.BranchPoint, '').Revision);
  mFile := TPath.Combine(TPath.Combine(FWork, 'Src'), 'A.pas');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, (mVcs as IAtlasVcsComparison).ContentAt(mFile,
    Stand(mVcs, TAtlasVcsBaseKind.Branch, 'trunk'), mContent, mFound));
  Assert.IsTrue(mFound, 'trunk/Src/A.pas, nicht trunk/x/Src/A.pas');
  Assert.AreEqual(cText, TEncoding.UTF8.GetString(mContent));
  Svn(['mkdir', '-q', '-m', 'Ordner', '^/' + cProject + '/branches/leer']);
  Svn(['switch', '-q', '--ignore-externals', '--ignore-ancestry', '^/' + cProject + '/branches/leer']);
  Assert.AreEqual('', Stand(Vcs(''), TAtlasVcsBaseKind.BranchPoint, '').Revision, 'einfach angelegt');
end;

procedure TAtlasVcsRealSvnTests.WholeCheckoutKeepsBranchesApart;
var
  mVcs: IAtlasVersionControl;
  mChanges: TArray<TAtlasVcsChange>;
  mFacts: TAtlasVcsBranchFacts;
  mRequest: TAtlasVcsBranchRequest;
  mRun: TAtlasVcsBranchRun;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  Svn(['copy', '-q', '-m', 'Branch', '^/' + cProject + '/trunk', '^/' + cProject + '/branches/b']);
  CheckoutAll;
  Put(cProject + '/branches/b/Neu.pas', 'b');
  Put(cProject + '/trunk/Fremd.pas', 't');
  mVcs := Vcs(TPath.Combine(FWork, cProject + '/branches/b/Src'));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, (mVcs as IAtlasVcsChangedFiles).ChangesSince(
    Stand(mVcs, TAtlasVcsBaseKind.BranchPoint, '').Revision, mChanges));
  Assert.AreEqual(1, Integer(Length(mChanges)), 'nur Neu.pas des Branches');
  Assert.AreEqual('Neu.pas', ExtractFileName(mChanges[0].Path));
  mVcs := Vcs(TPath.Combine(FWork, cProject + '/trunk/Src'));
  mFacts := TAtlasVcsBranchPlan.Inspect(mVcs, TArray<string>.Create('trunk'));
  Assert.AreEqual(1, Integer(Length(mFacts.SvnExternals)), 'nur das von trunk');
  Assert.AreEqual('Basis/trunk', mFacts.SvnExternals[0].Source);
  // Ohne copy --pin-externals (svn vor 1.9) schreibt Atlas svn:externals im neuen Branch selbst um.
  mFacts.SvnVersion := '1.8.0';
  mFacts.SvnExternals[0].WorkingRevision := '2';
  Assert.IsTrue(TAtlasVcsBranchPlan.DefaultRequest(mFacts, 'neu', 'Neu', TAtlasVcsSvnBranchOptions.Default, mRequest));
  TAtlasVcsBranchPlan.ApplyExternals(mRequest, mFacts, TAtlasVcsSvnBranchOptions.Default,
    TArray<TAtlasVcsExternalAction>.Create(TAtlasVcsExternalAction.Pin));
  mRequest.After := TAtlasVcsSvnAfter.None;
  mRun := TAtlasVcsBranchPlan.Execute(mVcs as IAtlasVcsBranching, mRequest, TAtlasVcsBranchPlan.Steps(mRequest), nil);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mRun.Outcome, 'Schritt ' + IntToStr(mRun.Failed));
  Assert.IsTrue(Svn(['propget', 'svn:externals', '^/' + cProject + '/branches/neu']).Contains('-r 2 '));
end;

procedure TAtlasVcsRealSvnTests.ReadsFileStartingWithDash;
var
  mContent: TBytes;
  mFile: string;
  mLines: TArray<TAtlasVcsBlameLine>;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  Put('-x.pas', cText);
  Svn(['add', '-q', './-x.pas']);
  Commit('Strich');
  mFile := TPath.Combine(FWork, '-x.pas');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, Vcs('').FileAt(mFile, '', mContent));
  Assert.AreEqual(cText, TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, Vcs('').Blame(mFile, mLines));
  Assert.AreEqual(2, Integer(Length(mLines)));
end;

procedure TAtlasVcsRealSvnTests.CountsCommitsOfPathWithBlank;
var
  mExternals: IAtlasVcsSvnExternals;
  mCount: Integer;
begin
  if FSvn = '' then
  begin
    Exit;
  end;
  Svn(['mkdir', '-q', '-m', 'neu', '^/Basis neu/trunk/Lib']);
  Assert.IsTrue(Supports(Vcs(''), IAtlasVcsSvnExternals, mExternals));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mExternals.CommitsSince('Basis neu/trunk', '3', mCount));
  Assert.AreEqual(1, mCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsRealSvnTests);

end.
