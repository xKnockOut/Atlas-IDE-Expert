unit Framework.WorkspaceFolders.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Wahl und Prüfung von Projektordnern.</summary>
  [TestFixture]
  TWorkspaceFolderPathsTests = class
  public
    [Test]
    procedure FindsInnermostFolder;
    [Test]
    procedure RejectsDriveRoots;
    [Test]
    procedure FindsNearestProjectFolder;
    [Test]
    procedure KnowsProjectFiles;
  end;

implementation

uses
  System.SysUtils,
  Framework.WorkspaceFolders;

{ TWorkspaceFolderPathsTests }

procedure TWorkspaceFolderPathsTests.FindsInnermostFolder;
var
  mFolders: TArray<TWorkspaceFolder>;
begin
  mFolders := [TWorkspaceFolder.Create('C:\Repo', 'Repo'), TWorkspaceFolder.Create('C:\Repo\Lib\', 'Lib'),
    TWorkspaceFolder.Create('C:\Repo2', 'Repo2')];
  Assert.AreEqual(0, TWorkspaceFolderPaths.FolderOf(mFolders, 'c:\repo\App\Main.pas'));
  Assert.AreEqual(1, TWorkspaceFolderPaths.FolderOf(mFolders, 'C:\Repo\Lib\Werkzeug.pas'));
  Assert.AreEqual(2, TWorkspaceFolderPaths.FolderOf(mFolders, 'C:/Repo2/X.pas'));
  Assert.AreEqual(-1, TWorkspaceFolderPaths.FolderOf(mFolders, 'D:\Anders\Y.pas'));
end;

procedure TWorkspaceFolderPathsTests.RejectsDriveRoots;
begin
  Assert.IsFalse(TWorkspaceFolderPaths.IsUsableRoot(''));
  Assert.IsFalse(TWorkspaceFolderPaths.IsUsableRoot('/'));
  Assert.IsFalse(TWorkspaceFolderPaths.IsUsableRoot('C:'));
  Assert.IsFalse(TWorkspaceFolderPaths.IsUsableRoot('C:\'));
  Assert.IsTrue(TWorkspaceFolderPaths.IsUsableRoot('C:\Projekte'));
end;

procedure TWorkspaceFolderPathsTests.FindsNearestProjectFolder;
var
  mAsked: string;
begin
  mAsked := '';
  Assert.AreEqual('C:\Projekte\App', TWorkspaceFolderPaths.ProjectFolderFor('C:\Projekte\App\Source\Main.pas',
    function(const AFolder: string): Boolean
    begin
      mAsked := mAsked + AFolder + ';';
      Result := SameText(AFolder, 'C:\Projekte\App') or SameText(AFolder, 'C:\Projekte');
    end));
  Assert.AreEqual('C:\Projekte\App\Source;C:\Projekte\App;', mAsked);
  // Ohne Projektdatei: aufwärts bis vor die Laufwerkswurzel, dann ''.
  mAsked := '';
  Assert.AreEqual('', TWorkspaceFolderPaths.ProjectFolderFor('C:\Lose\Datei.pas',
    function(const AFolder: string): Boolean
    begin
      mAsked := mAsked + AFolder + ';';
      Result := False;
    end));
  Assert.AreEqual('C:\Lose;', mAsked);
end;

procedure TWorkspaceFolderPathsTests.KnowsProjectFiles;
begin
  Assert.IsTrue(TWorkspaceFolderPaths.IsProjectFile('C:\X\A.DPROJ'));
  Assert.IsFalse(TWorkspaceFolderPaths.IsProjectFile('C:\X\A.dpr'));
end;

initialization
  TDUnitX.RegisterTestFixture(TWorkspaceFolderPathsTests);

end.
