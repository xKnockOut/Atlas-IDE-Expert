unit Atlas.IDE.Bookmarks.Shell.NoteChecks.Tests;

// Erinnerung „wenn der Branch gemergt ist“ (#2553) mit aufgezeichneten Ausgaben von svn und git: Ein eben angelegter
// SVN-Branch ohne eigene Revision gilt nicht als gemergt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.VersionControl.Repository.TestSupport,
  Atlas.VersionControl.Repository.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteChecksTests = class
  private
    FRunner: TVcsPartRunner;
    FVcs: IAtlasVersionControl;
    FBound: IAtlasRegistration;
    /// <summary>Bindet die Arbeitskopie FVcs als Dienst der Versionsverwaltung und prüft den Branch KASSE-50.
    /// </summary>
    function Checked: TAtlasNoteCheck;
    /// <summary>SVN-Arbeitskopie mit dem Branch KASSE-50, dessen Protokoll ALog zeigt; AEligible: noch nicht
    /// übernommene Revisionen.</summary>
    procedure UseSvn(const AEligible, ALog: string);
  public
    [TearDown]
    procedure TearDown;
    /// <summary>svn copy ohne eigenen Commit: Es gibt nichts zu übernehmen, gemergt ist der Branch aber nicht.
    /// </summary>
    [Test]
    procedure FreshSvnBranchWaits;
    /// <summary>Eigene Revision vorhanden und übernommen: gemergt.</summary>
    [Test]
    procedure MergedSvnBranchIsMet;
    /// <summary>Eine Revision fehlt noch im Hauptbranch.</summary>
    [Test]
    procedure OpenSvnBranchWaits;
    /// <summary>Nach dem Reintegrieren entfernt: gemergt.</summary>
    [Test]
    procedure RemovedSvnBranchIsMet;
    /// <summary>Ohne Modul Versionsverwaltung bleibt die Bedingung offen.</summary>
    [Test]
    procedure WithoutModuleNothingRuns;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Bookmarks.Shell.NoteChecks;

const
  cProject = 'C:\Kasse\Kasse.dproj';
  /// <summary>svn log -q --stop-on-copy: nur die Revision, in der der Branch entstand.</summary>
  cCreatedOnly = '-----'#10'r57 | marco | 2026-12-01 10:00:00 +0000'#10'-----'#10;
  /// <summary>Wie cCreatedOnly mit einer eigenen Revision.</summary>
  cOwnRevision = '-----'#10'r61 | marco | 2026-12-02 10:00:00 +0000'#10 + cCreatedOnly;

type
  /// <summary>Dienst des Moduls Versionsverwaltung: immer dieselbe Arbeitskopie, Hintergrundläufe sofort.</summary>
  TFakeVcsService = class(TAtlasNullVcsService, IAtlasVcsService)
  private
    FVcs: IAtlasVersionControl;
  public
    constructor Create(const AVcs: IAtlasVersionControl);
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    function Run(const AWork, ADone: TProc): Boolean;
  end;

{ TFakeVcsService }

constructor TFakeVcsService.Create(const AVcs: IAtlasVersionControl);
begin
  inherited Create;
  FVcs := AVcs;
end;

function TFakeVcsService.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := FVcs;
end;

function TFakeVcsService.MainBranchOf(const AProjectFile, AGroupFile: string): string;
begin
  Result := 'trunk';
end;

function TFakeVcsService.Run(const AWork, ADone: TProc): Boolean;
begin
  AWork();
  ADone();
  Result := True;
end;

{ TAtlasNoteChecksTests }

procedure TAtlasNoteChecksTests.TearDown;
begin
  if FBound <> nil then
  begin
    FBound.Revoke;
  end;
  FBound := nil;
  FVcs := nil;
  FRunner := nil;
end;

procedure TAtlasNoteChecksTests.UseSvn(const AEligible, ALog: string);
begin
  FRunner := TVcsPartRunner.Create;
  FRunner.Answer('list', '<?xml version="1.0"?><lists><list path="x"><entry kind="dir"><name>KASSE-50</name>' +
    '<commit revision="57"><author>marco</author><date>2026-12-01T10:00:00.000000Z</date></commit></entry></list>' +
    '</lists>');
  FRunner.Answer('--show-revs merged', '');
  FRunner.Answer('--show-revs eligible', AEligible);
  FRunner.Answer('--stop-on-copy', ALog);
  FRunner.Answer('relative-url', '^/Kasse/trunk'#10);
  FVcs := TAtlasSvnVersionControl.Create(Root, FRunner, 'svn.exe', 5000, '');
end;

function TAtlasNoteChecksTests.Checked: TAtlasNoteCheck;
var
  mService: IAtlasVcsService;
  mDialogs: IAtlasVcsDialogs;
  mCheck: TAtlasNoteCheck;
begin
  mService := TFakeVcsService.Create(FVcs);
  mDialogs := TAtlasNullVcsDialogs.Create;
  FBound := TAtlasIdeVcs.Provide(nil, mService, mDialogs);
  mCheck := TAtlasNoteCheck.Missing;
  Assert.IsTrue(NoteBranchCheck(cProject, 'KASSE-50',
    procedure(AResult: TAtlasNoteCheckResult)
    begin
      mCheck := AResult.Check;
    end));
  Result := mCheck;
end;

procedure TAtlasNoteChecksTests.FreshSvnBranchWaits;
begin
  UseSvn('', cCreatedOnly);
  Assert.AreEqual(Ord(TAtlasNoteCheck.Waiting), Ord(Checked));
end;

procedure TAtlasNoteChecksTests.MergedSvnBranchIsMet;
begin
  UseSvn('', cOwnRevision);
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met), Ord(Checked));
end;

procedure TAtlasNoteChecksTests.OpenSvnBranchWaits;
begin
  UseSvn('r61'#10, cOwnRevision);
  Assert.AreEqual(Ord(TAtlasNoteCheck.Waiting), Ord(Checked));
end;

procedure TAtlasNoteChecksTests.RemovedSvnBranchIsMet;
begin
  FRunner := TVcsPartRunner.Create;
  FRunner.Answer('list', '<?xml version="1.0"?><lists><list path="x"></list></lists>');
  FRunner.Answer('relative-url', '^/Kasse/trunk'#10);
  FVcs := TAtlasSvnVersionControl.Create(Root, FRunner, 'svn.exe', 5000, '');
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met), Ord(Checked));
end;

procedure TAtlasNoteChecksTests.WithoutModuleNothingRuns;
begin
  Assert.IsFalse(NoteBranchCheck(cProject, 'KASSE-50',
    procedure(AResult: TAtlasNoteCheckResult)
    begin
      Assert.Fail('ohne Modul keine Antwort');
    end));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoteChecksTests);

end.
