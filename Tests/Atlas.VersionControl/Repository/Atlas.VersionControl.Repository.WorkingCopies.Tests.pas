unit Atlas.VersionControl.Repository.WorkingCopies.Tests;

// Arbeitskopien samt Externals und Submodulen (#1292): Sammeln aus
// svn:externals und svn status --xml (Fixture Tests\Data\Svn\
// status-externals.xml), geänderte Dateien je Arbeitskopie, Submodule aus
// git submodule status, Aufteilen der Änderungen auf die Ordner (Folders),
// vcs.externals.update, Festschreiben einer Zeile und „Neu auf dem Server“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsWorkingCopiesTests = class
  public
    /// <summary>Wurzel, drei Externals aus svn:externals (Datei-External ohne Zeile), verschachteltes External
    /// nur aus dem Status; Reihenfolge, Einrückung, „fest“, geänderte Dateien je Arbeitskopie.</summary>
    [Test]
    procedure CollectsSvnExternalsWithChanges;
    [Test]
    procedure ParsesSubmoduleStatus;
    /// <summary>Änderungen der Wurzel je Arbeitskopie (tiefste gewinnt); svn status der Fixture über den
    /// Parser des Providers (Einträge item="external" sind keine Änderung); Folders ohne svn:externals.</summary>
    [Test]
    procedure SplitsChangesPerWorkingCopy;
    [Test]
    procedure ParsesUpdateSetting;
    /// <summary>Nur die eine Zeile im definierenden Ordner wird festgeschrieben; fest und unbekannt nicht.
    /// </summary>
    [Test]
    procedure PinsOneLine;
    /// <summary>„../“ in den Externals gilt ab dem ganzen Pfad der Arbeitskopie, nicht ab dem gekürzten Branch.
    /// </summary>
    [Test]
    procedure CollectUsesFullRepositoryPath;
    /// <summary>Collect und CheckServer über eine Umsetzung mit festen Antworten.</summary>
    [Test]
    procedure CollectAndCheckServerThroughVcs;
    /// <summary>„Server prüfen“, bevor die Revision da ist: CheckServer lädt sie zuerst.</summary>
    [Test]
    procedure CheckServerLoadsMissingRevision;
    /// <summary>#3990: FillRevision/FillChanges ohne Zeile oder Umsetzung lassen die Liste stehen bzw. nennen den
    /// Grund; Änderungen zählen ohne unversionierte Dateien.</summary>
    [Test]
    procedure FillRevisionAndChangesGuardTheRow;
    /// <summary>#3990: Pfad einer Zeile ohne "./", ohne "/" am Ende, "." ist die Wurzel.</summary>
    [Test]
    procedure RowPathIsCleaned;
    /// <summary>Externals auf einem SVN-Branch zählen wie Worktrees, die eigene Wurzel nicht.</summary>
    [Test]
    procedure MarksBranchesUsedByExternals;
    /// <summary>svn info schreibt Umlaute und Leerzeichen als %XX, die Branch-Liste nicht.</summary>
    [Test]
    procedure MarksBranchesWithEncodedNames;
    /// <summary>Klammern im Ordnernamen gehören zum Pfad; nur ausgecheckte Submodule haben eine Beschreibung.</summary>
    [Test]
    procedure SubmodulePathMayContainBraces;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.VersionControl.Repository.Internals.SvnExternals,
  Atlas.VersionControl.Repository.Internals.SvnParser,
  Atlas.VersionControl.Repository.WorkingCopies,
  Atlas.Tests.Files;

const
  cRepository = 'https://svn.firma.local/repo';
  cDefinition = '# Packages'#10'^/Packages/Basis/trunk Packages/Basis'#10 +
    '^/Packages/Drucken/trunk Packages/Drucken'#10'-r 4711 ^/Packages/Kunden/trunk Packages/Kunden'#10 +
    '^/Vorlagen/trunk/Bon.txt Bon.txt'#10;

type
  /// <summary>SVN-Umsetzung mit festen Antworten für Collect und CheckServer.</summary>
  TFakeSvn = class(TInterfacedObject, IAtlasVersionControl, IAtlasVcsSvnWorkingCopy, IAtlasVcsSvnExternals)
  public
    /// <summary>Branch und ganzer Pfad in Head.</summary>
    HeadBranch: string;
    HeadPath: string;
    StatusText: string;
    ExternalsText: string;
    Calls: TArray<string>;
    Commits: Integer;
    /// <summary>Antwort von Changes (#3990).</summary>
    ChangeList: TArray<TAtlasVcsChange>;
    ChangesOutcome: TAtlasVcsOutcome;
    { IAtlasVersionControl }
    function Kind: TAtlasVcsKind;
    function WorkingCopy: TAtlasVcsWorkingCopy;
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    function ChangeMarker: string;
    { IAtlasVcsSvnWorkingCopy }
    function WorkingRevisions(out AText: string): TAtlasVcsOutcome; overload;
    function WorkingRevisions(const AFolder: string; out AText: string): TAtlasVcsOutcome; overload;
    function ExternalsXml(out AText: string): TAtlasVcsOutcome;
    function RepositoryRoot(out AUrl: string): TAtlasVcsOutcome;
    function ToolVersion(out AVersion: string): TAtlasVcsOutcome;
    { IAtlasVcsSvnExternals }
    function StatusXml(out AText: string): TAtlasVcsOutcome;
    function Update(AIgnoreExternals: Boolean): TAtlasVcsOutcome;
    function CommitsSince(const APath, ARevision: string; out ACount: Integer): TAtlasVcsOutcome;
    function SetExternals(const AOwner, AText: string): TAtlasVcsOutcome;
  end;

/// <summary>Wurzel der Arbeitskopie passend zum System (Pfade wie unter Windows bzw. Linux).</summary>
function Root: string;
begin
  if PathDelim = '\' then
  begin
    Result := 'C:\Projekte\Kasse';
  end
  else
  begin
    Result := '/home/projekte/kasse';
  end;
end;

function Under(const ARelative: string): string;
begin
  Result := Root + PathDelim + StringReplace(ARelative, '/', PathDelim, [rfReplaceAll]);
end;

function Externals: TArray<TAtlasVcsSvnExternal>;
begin
  Result := TAtlasSvnExternals.ParseAll(TArray<TAtlasVcsSvnExternalDefinition>.Create(
    TAtlasVcsSvnExternalDefinition.Make('', cDefinition)), cRepository + '/Kasse/trunk', cRepository);
  // Bon.txt ist ein Datei-External (Collect erkennt das am Dateisystem).
  Result[3].IsFile := True;
end;

function Change(const APath: string; AKind: TAtlasVcsChangeKind): TAtlasVcsChange;
begin
  Result := Default(TAtlasVcsChange);
  Result.Path := APath;
  Result.Kind := AKind;
end;

{ TFakeSvn }

function TFakeSvn.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Svn;
end;

function TFakeSvn.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result := Default(TAtlasVcsWorkingCopy);
  Result.Kind := TAtlasVcsKind.Svn;
  Result.Root := Root;
end;

function TFakeSvn.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  AHead := TAtlasVcsHead.Empty;
  AHead.Branch := 'Kasse/trunk';
  if HeadPath <> '' then
  begin
    AHead.Branch := HeadBranch;
    AHead.Path := HeadPath;
  end;
  AHead.Revision := '48231';
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeSvn.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := ChangeList;
  Result := ChangesOutcome;
end;

function TFakeSvn.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeSvn.Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
begin
  ALines := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeSvn.ChangeMarker: string;
begin
  Result := '';
end;

function TFakeSvn.WorkingRevisions(out AText: string): TAtlasVcsOutcome;
begin
  Result := WorkingRevisions('.', AText);
end;

function TFakeSvn.WorkingRevisions(const AFolder: string; out AText: string): TAtlasVcsOutcome;
begin
  Calls := Calls + ['svnversion ' + AFolder];
  AText := '48190:48211M';
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeSvn.ExternalsXml(out AText: string): TAtlasVcsOutcome;
begin
  AText := ExternalsText;
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeSvn.RepositoryRoot(out AUrl: string): TAtlasVcsOutcome;
begin
  AUrl := cRepository;
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeSvn.ToolVersion(out AVersion: string): TAtlasVcsOutcome;
begin
  AVersion := '1.14.3';
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeSvn.StatusXml(out AText: string): TAtlasVcsOutcome;
begin
  AText := StatusText;
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeSvn.Update(AIgnoreExternals: Boolean): TAtlasVcsOutcome;
begin
  Calls := Calls + ['update ' + BoolToStr(AIgnoreExternals, True)];
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeSvn.CommitsSince(const APath, ARevision: string; out ACount: Integer): TAtlasVcsOutcome;
begin
  Calls := Calls + ['log ' + APath + ' ' + ARevision];
  ACount := Commits;
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeSvn.SetExternals(const AOwner, AText: string): TAtlasVcsOutcome;
begin
  Calls := Calls + ['propset [' + AOwner + '] ' + AText];
  Result := TAtlasVcsOutcome.Ok;
end;

{ TAtlasVcsWorkingCopiesTests }

procedure TAtlasVcsWorkingCopiesTests.CollectsSvnExternalsWithChanges;
var
  mRows: TArray<TAtlasVcsWorkingCopyRow>;
begin
  mRows := TAtlasVcsWorkingCopies.FromSvn(Root, 'Kasse/trunk', '48231', Externals,
    TTestData.Fixture('Svn', 'status-externals.xml'));
  Assert.AreEqual(5, Integer(Length(mRows)), 'Wurzel, Basis, Drucken, Drucken/Lib, Kunden; ohne Datei-External');
  Assert.AreEqual('', mRows[0].Path);
  Assert.AreEqual('Kasse', mRows[0].Caption('Kasse'));
  Assert.AreEqual('Kasse/trunk', mRows[0].RepositoryPath);
  Assert.AreEqual('48231', mRows[0].Revision);
  Assert.AreEqual(2, mRows[0].Changed, 'Kasse.dpr und die Eigenschaft der Wurzel, nicht Neu.txt');
  Assert.AreEqual('Packages/Basis', mRows[1].Path);
  Assert.AreEqual('Packages\Basis', mRows[1].Caption('Kasse'));
  Assert.AreEqual(1, mRows[1].Depth);
  Assert.AreEqual(0, mRows[1].Changed);
  Assert.AreEqual('Packages/Basis/trunk', mRows[1].RepositoryPath);
  Assert.AreEqual(0, mRows[1].ExternalIndex);
  Assert.IsFalse(mRows[1].Loaded, 'Revision kommt mit FillRevision');
  Assert.AreEqual('Packages/Drucken', mRows[2].Path);
  Assert.AreEqual(2, mRows[2].Changed);
  // Nur aus dem Status: External in einem External, eine Stufe tiefer, ohne Quelle.
  Assert.AreEqual('Packages/Drucken/Lib', mRows[3].Path);
  Assert.AreEqual(2, mRows[3].Depth);
  Assert.AreEqual(1, mRows[3].Changed, 'Konflikt zählt');
  Assert.AreEqual(-1, mRows[3].ExternalIndex);
  Assert.AreEqual('', mRows[3].RepositoryPath);
  Assert.AreEqual('Packages/Kunden', mRows[4].Path);
  Assert.IsTrue(mRows[4].Fixed);
  Assert.AreEqual('4711', mRows[4].FixedRevision);
  Assert.AreEqual<TAtlasVcsWorkingCopyKind>(TAtlasVcsWorkingCopyKind.External, mRows[4].Kind);
  // Ohne Status: Zeilen aus svn:externals, Änderungen unbekannt.
  mRows := TAtlasVcsWorkingCopies.FromSvn(Root, 'Kasse/trunk', '48231', Externals, '');
  Assert.AreEqual(4, Integer(Length(mRows)));
  Assert.AreEqual(-1, mRows[1].Changed);
  Assert.AreEqual(4, Integer(Length(TAtlasVcsWorkingCopies.StatusExternals(TTestData.Fixture('Svn',
    'status-externals.xml')))), 'drei in der Wurzel, eins in Drucken');
  mRows := nil;
end;

procedure TAtlasVcsWorkingCopiesTests.ParsesSubmoduleStatus;
var
  mRows: TArray<TAtlasVcsWorkingCopyRow>;
begin
  mRows := TAtlasVcsWorkingCopies.FromSubmodules(Root, 'main', '1a2b3c4',
    ' 0123456789abcdef0123456789abcdef01234567 Libs/Json (v1.2)'#10 +
    '+fedcba9876543210fedcba9876543210fedcba98 Libs/Zip'#13#10 +
    '-1111111111111111111111111111111111111111 Vendor/Alt'#10'kaputt'#10);
  Assert.AreEqual(4, Integer(Length(mRows)));
  Assert.AreEqual('main', mRows[0].RepositoryPath);
  Assert.AreEqual('Libs/Json', mRows[1].Path);
  Assert.AreEqual('0123456', mRows[1].Revision);
  Assert.AreEqual<TAtlasVcsWorkingCopyKind>(TAtlasVcsWorkingCopyKind.Submodule, mRows[1].Kind);
  Assert.AreEqual(-1, mRows[1].Changed, 'kommt mit FillChanges');
  Assert.AreEqual('Libs/Zip', mRows[2].Path);
  Assert.AreEqual('Vendor/Alt', mRows[3].Path);
  Assert.AreEqual('', mRows[3].Revision, 'nicht ausgecheckt');
  Assert.AreEqual(1, Integer(Length(TAtlasVcsWorkingCopies.FromSubmodules(Root, 'main', '1a2b3c4', ''))));
  mRows := nil;
end;

procedure TAtlasVcsWorkingCopiesTests.SplitsChangesPerWorkingCopy;
var
  mRows: TArray<TAtlasVcsWorkingCopyRow>;
  mCounts: TArray<Integer>;
  mFake: TFakeSvn;
  mVcs: IAtlasVersionControl;
  mChanges: TArray<TAtlasVcsChange>;
begin
  mRows := TAtlasVcsWorkingCopies.FromSvn(Root, 'Kasse/trunk', '48231', Externals, '');
  mCounts := TAtlasVcsWorkingCopies.Split(TArray<TAtlasVcsChange>.Create(
    Change(Under('Kasse.dpr'), TAtlasVcsChangeKind.Modified),
    Change(Under('Packages/Drucken/Drucken.pas'), TAtlasVcsChangeKind.Modified),
    Change(Under('Packages/Drucken/Bon.pas'), TAtlasVcsChangeKind.Added),
    Change(Under('Packages/Drucken/Neu.pas'), TAtlasVcsChangeKind.Untracked),
    Change(Under('Packages/DruckenAlt/X.pas'), TAtlasVcsChangeKind.Modified)), mRows);
  Assert.AreEqual(4, Integer(Length(mCounts)));
  Assert.AreEqual(2, mCounts[0], 'Kasse.dpr und DruckenAlt (kein External)');
  Assert.AreEqual(0, mCounts[1]);
  Assert.AreEqual(3, mCounts[2], 'alle Arten, der Aufrufer filtert');
  // Wie im Plugin: svn status der Wurzel über den Parser des Providers, Ordner aus demselben Status.
  mFake := TFakeSvn.Create;
  mVcs := mFake;
  mFake.StatusText := TTestData.Fixture('Svn', 'status-externals.xml');
  mRows := TAtlasVcsWorkingCopies.Folders(mVcs);
  Assert.AreEqual(5, Integer(Length(mRows)), 'Wurzel, Basis, Drucken, Drucken/Lib, Kunden');
  Assert.AreEqual('Packages/Drucken/Lib', mRows[3].Path);
  mChanges := TAtlasSvnParser.ParseStatus(mFake.StatusText, Root);
  mCounts := TAtlasVcsWorkingCopies.Split(mChanges, mRows);
  // Kasse.dpr, Neu.txt, Eigenschaft der Wurzel | Drucken.pas, Bon.pas | Json.pas.
  Assert.AreEqual(3, mCounts[0]);
  Assert.AreEqual(0, mCounts[1]);
  Assert.AreEqual(2, mCounts[2]);
  Assert.AreEqual(1, mCounts[3]);
  Assert.AreEqual(0, mCounts[4]);
  Assert.AreEqual(0, Integer(Length(TAtlasVcsWorkingCopies.Folders(nil))));
  mFake.StatusText := '';
  mRows := nil;
  mCounts := nil;
  mChanges := nil;
end;

procedure TAtlasVcsWorkingCopiesTests.ParsesUpdateSetting;
begin
  Assert.AreEqual<TAtlasVcsExternalsUpdate>(TAtlasVcsExternalsUpdate.WithoutExternals,
    AtlasVcsExternalsUpdateOf('without'));
  Assert.AreEqual<TAtlasVcsExternalsUpdate>(TAtlasVcsExternalsUpdate.Ask, AtlasVcsExternalsUpdateOf('ASK'));
  Assert.AreEqual<TAtlasVcsExternalsUpdate>(TAtlasVcsExternalsUpdate.WithExternals, AtlasVcsExternalsUpdateOf(''));
end;

procedure TAtlasVcsWorkingCopiesTests.PinsOneLine;
var
  mList: TAtlasVcsWorkingCopyList;
  mOwner, mText: string;
begin
  mList := TAtlasVcsWorkingCopyList.Empty;
  mList.Kind := TAtlasVcsKind.Svn;
  mList.Root := Root;
  mList.Definitions := TArray<TAtlasVcsSvnExternalDefinition>.Create(TAtlasVcsSvnExternalDefinition.Make('',
    cDefinition));
  mList.Externals := Externals;
  mList.Rows := TAtlasVcsWorkingCopies.FromSvn(Root, 'Kasse/trunk', '48231', mList.Externals, '');
  Assert.IsFalse(mList.Rows[1].CanPin, 'Revision noch unbekannt');
  mList.Rows[2].Revision := '48211';
  Assert.IsTrue(mList.Rows[2].CanPin);
  Assert.IsTrue(TAtlasVcsWorkingCopies.PinnedText(mList, 2, mOwner, mText));
  Assert.AreEqual('', mOwner);
  Assert.AreEqual('# Packages'#10'^/Packages/Basis/trunk Packages/Basis'#10 +
    '-r 48211 ^/Packages/Drucken/trunk Packages/Drucken'#10'-r 4711 ^/Packages/Kunden/trunk Packages/Kunden'#10 +
    '^/Vorlagen/trunk/Bon.txt Bon.txt'#10, mText);
  // Fest: nichts festzuschreiben; Wurzel ebenso.
  mList.Rows[3].Revision := '4711';
  Assert.IsFalse(TAtlasVcsWorkingCopies.PinnedText(mList, 3, mOwner, mText));
  Assert.IsFalse(TAtlasVcsWorkingCopies.PinnedText(mList, 0, mOwner, mText));
  Assert.IsFalse(TAtlasVcsWorkingCopies.PinnedText(mList, 9, mOwner, mText));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, TAtlasVcsWorkingCopies.Pin(mList, 3, nil));
  mList := TAtlasVcsWorkingCopyList.Empty;
  mText := '';
end;

procedure TAtlasVcsWorkingCopiesTests.CollectUsesFullRepositoryPath;
var
  mFake: TFakeSvn;
  mVcs: IAtlasVersionControl;
  mList: TAtlasVcsWorkingCopyList;
begin
  mFake := TFakeSvn.Create;
  mVcs := mFake;
  mFake.HeadBranch := 'trunk';
  mFake.HeadPath := 'B%C3%BCro%20neu/trunk';
  mFake.StatusText := '<?xml version="1.0"?><status><target path="."></target></status>';
  mFake.ExternalsText := '<?xml version="1.0"?><properties><target path="."><property name="svn:externals">' +
    '../../Basis/trunk Basis'#10'../lib Lib'#10'</property></target></properties>';
  mList := TAtlasVcsWorkingCopies.Collect(mVcs);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mList.Outcome);
  Assert.AreEqual(3, Integer(Length(mList.Rows)));
  Assert.AreEqual('Büro neu/trunk', mList.Rows[0].RepositoryPath);
  Assert.AreEqual('Basis/trunk', mList.Rows[1].RepositoryPath);
  Assert.AreEqual('Büro neu/lib', mList.Rows[2].RepositoryPath);
end;

procedure TAtlasVcsWorkingCopiesTests.CollectAndCheckServerThroughVcs;
var
  mFake: TFakeSvn;
  mVcs: IAtlasVersionControl;
  mSvn: IAtlasVcsSvnWorkingCopy;
  mExternals: IAtlasVcsSvnExternals;
  mList: TAtlasVcsWorkingCopyList;
begin
  mFake := TFakeSvn.Create;
  mVcs := mFake;
  mFake.StatusText := TTestData.Fixture('Svn', 'status-externals.xml');
  mFake.ExternalsText := '<?xml version="1.0"?><properties><target path="' + Root +
    '"><property name="svn:externals">^/Packages/Basis/trunk Packages/Basis'#10 +
    '-r 4711 ^/Packages/Kunden/trunk Packages/Kunden'#10'</property></target></properties>';
  mList := TAtlasVcsWorkingCopies.Collect(mVcs);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mList.Outcome);
  Assert.IsTrue(mList.Several);
  // Basis und Kunden aus svn:externals, Drucken und Lib nur aus dem Status.
  Assert.AreEqual(5, Integer(Length(mList.Rows)));
  Assert.AreEqual('Packages/Basis/trunk', mList.Rows[1].RepositoryPath);
  Assert.AreEqual(0, Integer(Length(mFake.Calls)), 'Revisionen erst mit FillRevision');
  Assert.IsTrue(Supports(mVcs, IAtlasVcsSvnWorkingCopy, mSvn));
  TAtlasVcsWorkingCopies.FillRevision(mList, 1, mSvn);
  Assert.AreEqual('48211', mList.Rows[1].Revision, 'höchste Revision');
  Assert.AreEqual('svnversion Packages/Basis', mFake.Calls[0]);
  TAtlasVcsWorkingCopies.FillRevision(mList, 1, mSvn);
  Assert.AreEqual(1, Integer(Length(mFake.Calls)), 'nur einmal');
  // Server prüfen: fest nach der festen Revision, sonst nach der Revision der Arbeitskopie; ohne Pfad nicht.
  Assert.IsTrue(Supports(mVcs, IAtlasVcsSvnExternals, mExternals));
  mFake.Commits := 3;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, TAtlasVcsWorkingCopies.CheckServer(mList, 4, mExternals));
  Assert.AreEqual(3, mList.Rows[4].Incoming);
  Assert.AreEqual('svnversion Packages/Kunden', mFake.Calls[1], 'noch nicht geladen');
  Assert.AreEqual('log Packages/Kunden/trunk 4711', mFake.Calls[2]);
  mFake.Commits := 0;
  TAtlasVcsWorkingCopies.CheckServer(mList, 1, mExternals);
  Assert.AreEqual('log Packages/Basis/trunk 48211', mFake.Calls[3]);
  Assert.AreEqual(0, mList.Rows[1].Incoming);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, TAtlasVcsWorkingCopies.CheckServer(mList, 3, mExternals));
  Assert.AreEqual(-1, mList.Rows[3].Incoming);
  // Festschreiben: propset im definierenden Ordner, kein Commit.
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, TAtlasVcsWorkingCopies.Pin(mList, 1, mExternals));
  Assert.AreEqual('propset [] -r 48211 ^/Packages/Basis/trunk Packages/Basis'#10 +
    '-r 4711 ^/Packages/Kunden/trunk Packages/Kunden'#10, mFake.Calls[4]);
  Assert.AreEqual(5, Integer(Length(mFake.Calls)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy, TAtlasVcsWorkingCopies.Collect(nil).Outcome);
  mFake.Calls := nil;
  mFake.StatusText := '';
  mFake.ExternalsText := '';
  mList := TAtlasVcsWorkingCopyList.Empty;
end;

procedure TAtlasVcsWorkingCopiesTests.CheckServerLoadsMissingRevision;
var
  mFake: TFakeSvn;
  mExternals: IAtlasVcsSvnExternals;
  mList: TAtlasVcsWorkingCopyList;
begin
  mFake := TFakeSvn.Create;
  mExternals := mFake;
  mFake.Commits := 2;
  mList := TAtlasVcsWorkingCopyList.Empty;
  mList.Kind := TAtlasVcsKind.Svn;
  mList.Rows := TAtlasVcsWorkingCopies.FromSvn(Root, 'Kasse/trunk', '48231', Externals, '');
  Assert.IsFalse(mList.Rows[1].Loaded);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, TAtlasVcsWorkingCopies.CheckServer(mList, 1, mExternals));
  Assert.AreEqual('svnversion Packages/Basis|log Packages/Basis/trunk 48211', string.Join('|', mFake.Calls));
  Assert.IsTrue(mList.Rows[1].Loaded);
  Assert.AreEqual('48211', mList.Rows[1].Revision);
  Assert.AreEqual(2, mList.Rows[1].Incoming);
  mFake.Calls := nil;
  mList := TAtlasVcsWorkingCopyList.Empty;
end;

procedure TAtlasVcsWorkingCopiesTests.FillRevisionAndChangesGuardTheRow;
var
  mFake: TFakeSvn;
  mVcs: IAtlasVersionControl;
  mSvn: IAtlasVcsSvnWorkingCopy;
  mList: TAtlasVcsWorkingCopyList;
begin
  mFake := TFakeSvn.Create;
  mVcs := mFake;
  Assert.IsTrue(Supports(mVcs, IAtlasVcsSvnWorkingCopy, mSvn));
  mList := TAtlasVcsWorkingCopyList.Empty;
  mList.Kind := TAtlasVcsKind.Svn;
  mList.Rows := [TAtlasVcsWorkingCopyRow.Make(TAtlasVcsWorkingCopyKind.External, Root, 'Packages/Basis')];
  TAtlasVcsWorkingCopies.FillRevision(mList, 1, mSvn);
  TAtlasVcsWorkingCopies.FillRevision(mList, -1, mSvn);
  Assert.AreEqual(0, Integer(Length(mFake.Calls)), 'keine Zeile: nicht fragen');
  TAtlasVcsWorkingCopies.FillRevision(mList, 0, nil);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mList.Rows[0].Outcome, 'ohne SVN');
  Assert.IsTrue(mList.Rows[0].Loaded);
  Assert.AreEqual('', mList.Rows[0].Revision);
  TAtlasVcsWorkingCopies.FillChanges(mList, 1, mVcs);
  Assert.AreEqual(-1, mList.Rows[0].Changed, 'keine Zeile');
  TAtlasVcsWorkingCopies.FillChanges(mList, 0, nil);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy, mList.Rows[0].Outcome);
  mFake.ChangeList := [Change('A.pas', TAtlasVcsChangeKind.Modified), Change('Neu.pas', TAtlasVcsChangeKind.Untracked),
    Change('B.pas', TAtlasVcsChangeKind.Added)];
  mFake.ChangesOutcome := TAtlasVcsOutcome.Ok;
  TAtlasVcsWorkingCopies.FillChanges(mList, 0, mVcs);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mList.Rows[0].Outcome);
  Assert.AreEqual(2, mList.Rows[0].Changed, 'ohne unversionierte');
  mFake.ChangesOutcome := TAtlasVcsOutcome.TimedOut;
  TAtlasVcsWorkingCopies.FillChanges(mList, 0, mVcs);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, mList.Rows[0].Outcome);
  Assert.AreEqual(2, mList.Rows[0].Changed, 'Fehler: Zahl bleibt');
  mFake.ChangeList := nil;
  mList := TAtlasVcsWorkingCopyList.Empty;
end;

procedure TAtlasVcsWorkingCopiesTests.RowPathIsCleaned;
var
  mRow: TAtlasVcsWorkingCopyRow;
begin
  mRow := TAtlasVcsWorkingCopyRow.Make(TAtlasVcsWorkingCopyKind.External, Root, ' ./.\Packages\Basis// ');
  Assert.AreEqual('Packages/Basis', mRow.Path);
  Assert.IsTrue(mRow.Folder.EndsWith('Packages' + PathDelim + 'Basis'), mRow.Folder);
  mRow := TAtlasVcsWorkingCopyRow.Make(TAtlasVcsWorkingCopyKind.Main, Root, '.');
  Assert.AreEqual('', mRow.Path);
  Assert.AreEqual(-1, mRow.Changed);
  Assert.AreEqual(-1, mRow.Incoming);
end;

/// <summary>SVN-Branches mit den Namen ANames.</summary>
function BranchesNamed(const ANames: TArray<string>): TArray<TAtlasVcsBranchStatus>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := Default(TAtlasVcsBranchStatus);
    Result[mIndex].Name := ANames[mIndex];
    Result[mIndex].LocalName := ANames[mIndex];
  end;
end;

/// <summary>Arbeitskopie der Art AKind im Unterordner APath, die auf ARepositoryPath zeigt.</summary>
function RowAt(AKind: TAtlasVcsWorkingCopyKind; const APath, ARepositoryPath: string): TAtlasVcsWorkingCopyRow;
begin
  Result := TAtlasVcsWorkingCopyRow.Make(AKind, Root, APath);
  Result.RepositoryPath := ARepositoryPath;
end;

procedure TAtlasVcsWorkingCopiesTests.MarksBranchesUsedByExternals;
var
  mBranches: TArray<TAtlasVcsBranchStatus>;
  mRows: TArray<TAtlasVcsWorkingCopyRow>;
begin
  mBranches := BranchesNamed(['KASSE-41', 'KASSE-44', 'KASSE-4']);
  mRows := [RowAt(TAtlasVcsWorkingCopyKind.Main, '', 'Kasse/branches/KASSE-44'),
    RowAt(TAtlasVcsWorkingCopyKind.External, 'Libs/Druck', 'Kasse/branches/KASSE-41/Druck'),
    RowAt(TAtlasVcsWorkingCopyKind.External, 'Libs/Basis', 'Basis/branches/KASSE-4')];
  TAtlasVcsWorkingCopies.MarkBranches(mBranches, 'Kasse/branches', mRows);
  Assert.AreEqual(mRows[1].Folder, mBranches[0].Worktree);
  Assert.AreEqual('', mBranches[1].Worktree, 'eigene Wurzel');
  Assert.AreEqual('', mBranches[2].Worktree, 'anderer Ort');
end;

procedure TAtlasVcsWorkingCopiesTests.MarksBranchesWithEncodedNames;
var
  mBranches: TArray<TAtlasVcsBranchStatus>;
  mRows: TArray<TAtlasVcsWorkingCopyRow>;
begin
  mBranches := BranchesNamed(['Änderung 1', 'frei']);
  mRows := [RowAt(TAtlasVcsWorkingCopyKind.External, 'Libs/Basis', 'Kasse%20neu/branches/%C3%84nderung%201')];
  TAtlasVcsWorkingCopies.MarkBranches(mBranches, 'Kasse%20neu/branches', mRows);
  Assert.AreEqual(mRows[0].Folder, mBranches[0].Worktree);
  Assert.AreEqual('', mBranches[1].Worktree);
end;

procedure TAtlasVcsWorkingCopiesTests.SubmodulePathMayContainBraces;
var
  mRows: TArray<TAtlasVcsWorkingCopyRow>;
  mHash: string;
begin
  mHash := '0123456789abcdef0123456789abcdef01234567';
  mRows := TAtlasVcsWorkingCopies.FromSubmodules(Root, 'main', '1a2b3c4', ' ' + mHash +
    ' Libs/Json (alt) (v1.2)'#10'-' + mHash + ' Libs/Xml (neu)'#10'U' + mHash + ' Libs/Zip (b)'#10);
  Assert.AreEqual(4, Integer(Length(mRows)));
  Assert.AreEqual('Libs/Json (alt)', mRows[1].Path);
  Assert.AreEqual('Libs/Xml (neu)', mRows[2].Path);
  Assert.AreEqual('Libs/Zip (b)', mRows[3].Path);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsWorkingCopiesTests);

end.
