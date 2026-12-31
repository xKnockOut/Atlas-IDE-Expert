unit Atlas.IDE.VersionControl.Sessions.Store.Tests;

// Ablage der Arbeitssitzungen je Branch (#513) auf der Platte: Rundlauf, getrennt nach Branch und Projektgruppe,
// unlesbare Dateien und ein Ordner, der sich nicht anlegen lässt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Sessions.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionStoreTests = class
  private
    FFolder: string;
    FStore: IAtlasBranchSessionStore;
    /// <summary>Sitzung von ABranch mit einer Datei AFileName.</summary>
    function SessionOf(const ABranch, AFileName: string): TAtlasBranchSession;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Datei keine Sitzung.</summary>
    [Test]
    procedure NothingStoredYet;
    /// <summary>Gespeichert und mit Cursor, oberster Zeile und Faltungen wieder gelesen.</summary>
    [Test]
    procedure RoundTrip;
    /// <summary>Jeder Branch hat seine eigene Sitzung.</summary>
    [Test]
    procedure BranchesAreSeparate;
    /// <summary>Gleichnamige Projektgruppen in verschiedenen Ordnern haben getrennte Sitzungen.</summary>
    [Test]
    procedure SameNamedGroupsAreSeparate;
    /// <summary>Der zuletzt gesehene Branch je Projektgruppe; '' vergisst ihn.</summary>
    [Test]
    procedure RemembersTheLastBranch;
    /// <summary>Kaputte Datei: keine Sitzung, und die nächste ersetzt sie.</summary>
    [Test]
    procedure BrokenFileIsReplaced;
    /// <summary>Ordner nicht anzulegen: False statt einer Ausnahme.</summary>
    [Test]
    procedure SaveReportsFailure;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.VersionControl.Sessions.Internals.Model,
  Atlas.IDE.VersionControl.Sessions.Providers.Store;

const
  cGroup = 'C:\App\App.groupproj';
  cCopy = 'D:\Kopie\App.groupproj';

{ TAtlasBranchSessionStoreTests }

procedure TAtlasBranchSessionStoreTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-sessions-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FStore := TAtlasBranchSessionStore.Create(FFolder);
end;

procedure TAtlasBranchSessionStoreTests.TearDown;
begin
  FStore := nil;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function TAtlasBranchSessionStoreTests.SessionOf(const ABranch, AFileName: string): TAtlasBranchSession;
var
  mFile: TAtlasBranchSessionFile;
begin
  mFile.FileName := AFileName;
  mFile.Line := 12;
  mFile.Column := 5;
  mFile.TopLine := 3;
  mFile.Folds := TArray<Integer>.Create(20, 40);
  Result.ProjectGroup := cGroup;
  Result.Branch := ABranch;
  Result.ActiveFile := AFileName;
  Result.Files := TArray<TAtlasBranchSessionFile>.Create(mFile);
end;

procedure TAtlasBranchSessionStoreTests.NothingStoredYet;
var
  mSession: TAtlasBranchSession;
begin
  Assert.IsFalse(FStore.Load(cGroup, 'main', mSession));
  Assert.IsTrue(mSession.Files = nil);
end;

procedure TAtlasBranchSessionStoreTests.RoundTrip;
var
  mSession: TAtlasBranchSession;
begin
  Assert.IsTrue(FStore.Save(SessionOf('feature/x', 'C:\App\Kasse.pas')));
  Assert.IsTrue(FStore.Load(cGroup, 'feature/x', mSession));
  Assert.AreEqual('C:\App\Kasse.pas', mSession.ActiveFile);
  Assert.AreEqual(1, Integer(Length(mSession.Files)));
  Assert.AreEqual(12, mSession.Files[0].Line);
  Assert.AreEqual(5, mSession.Files[0].Column);
  Assert.AreEqual(3, mSession.Files[0].TopLine);
  Assert.AreEqual(2, Integer(Length(mSession.Files[0].Folds)));
  Assert.AreEqual(40, mSession.Files[0].Folds[1]);
end;

procedure TAtlasBranchSessionStoreTests.BranchesAreSeparate;
var
  mSession: TAtlasBranchSession;
begin
  FStore.Save(SessionOf('main', 'C:\App\A.pas'));
  FStore.Save(SessionOf('a/b', 'C:\App\B.pas'));
  Assert.IsTrue(FStore.Load(cGroup, 'main', mSession));
  Assert.AreEqual('C:\App\A.pas', mSession.ActiveFile);
  Assert.IsTrue(FStore.Load(cGroup, 'a/b', mSession));
  Assert.AreEqual('C:\App\B.pas', mSession.ActiveFile);
end;

procedure TAtlasBranchSessionStoreTests.SameNamedGroupsAreSeparate;
var
  mCopy, mSession: TAtlasBranchSession;
begin
  FStore.Save(SessionOf('main', 'C:\App\A.pas'));
  Assert.IsFalse(FStore.Load(cCopy, 'main', mSession));
  mCopy := SessionOf('main', 'D:\Kopie\B.pas');
  mCopy.ProjectGroup := cCopy;
  FStore.Save(mCopy);
  Assert.IsTrue(FStore.Load(cGroup, 'main', mSession), 'nicht überschrieben');
  Assert.AreEqual('C:\App\A.pas', mSession.ActiveFile);
end;

procedure TAtlasBranchSessionStoreTests.RemembersTheLastBranch;
begin
  Assert.AreEqual('', FStore.LastBranch(cGroup), 'noch nichts');
  FStore.Remember(cGroup, 'feature/x');
  FStore.Remember(cCopy, 'main');
  Assert.AreEqual('feature/x', FStore.LastBranch(cGroup));
  FStore.Remember(cGroup, '');
  Assert.AreEqual('', FStore.LastBranch(cGroup));
  Assert.AreEqual('main', FStore.LastBranch(cCopy));
end;

procedure TAtlasBranchSessionStoreTests.BrokenFileIsReplaced;
var
  mFile: string;
  mSession: TAtlasBranchSession;
begin
  mFile := TAtlasBranchSessions.FileFor(FFolder, cGroup, 'main');
  TDirectory.CreateDirectory(ExtractFileDir(mFile));
  TFile.WriteAllText(mFile, '{"format":1,', TEncoding.UTF8);
  Assert.IsFalse(FStore.Load(cGroup, 'main', mSession));
  Assert.IsTrue(FStore.Save(SessionOf('main', 'C:\App\A.pas')));
  Assert.IsTrue(FStore.Load(cGroup, 'main', mSession));
end;

procedure TAtlasBranchSessionStoreTests.SaveReportsFailure;
begin
  // Unter dem Namen des Ordners liegt eine Datei: Er lässt sich nicht anlegen.
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, TAtlasBranchSessions.cFolderName), 'x', TEncoding.UTF8);
  Assert.IsFalse(FStore.Save(SessionOf('main', 'C:\App\A.pas')));
  FStore.Remember(cGroup, 'main');
  Assert.AreEqual('', FStore.LastBranch(cGroup), 'nicht gemerkt, aber auch keine Ausnahme');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionStoreTests);

end.
