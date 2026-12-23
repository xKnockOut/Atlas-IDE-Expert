unit Core.VersionControlFolders.Tests;

// Tests der Zerlegung von Ordnern aus svn status in Dateien (#2587): neue Ordner ohne Version samt Unterordnern, aber
// ohne fremde Arbeitskopien, verschobene Ordner mit unveränderten, geänderten, neuen und gelöschten Dateien, Kopien,
// gelöschte Dateien ohne die alten Namen verschobener, Eigenschaften eines Ordners. Die Ordner liegen auf der Platte,
// die Einträge von svn sind nachgestellt.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract;

type
  [TestFixture]
  TVcsFoldersTests = class
  private
    FFolder: string;
    /// <summary>Vollständiger Pfad zu AName (mit "/") im Testordner.</summary>
    function Path(const AName: string): string;
    /// <summary>Legt die leeren Dateien ANames samt Ordnern an.</summary>
    procedure Touch(const ANames: TArray<string>);
    /// <summary>Eintrag von svn status zu AName; AOld: bisheriger Pfad nach svn move, '' ohne.</summary>
    function Entry(const AName: string; AKind: TAtlasVcsChangeKind; const AOld: string): TAtlasVcsChange;
    /// <summary>Tracked zu AChanges als "Art:Pfad" je Datei, bei verschobenen mit altem Pfad und "=" für denselben
    /// Inhalt, durch ein Leerzeichen getrennt.</summary>
    function Tracked(const AChanges: TArray<TAtlasVcsChange>; const ADeleted: TArray<string>): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UntrackedFolderGivesFiles;
    [Test]
    procedure MovedFolderGivesMovedFiles;
    [Test]
    procedure CopiedFolderGivesAddedFiles;
    [Test]
    procedure DeletedFilesWithoutMovedAway;
    [Test]
    procedure FolderPropertiesAreNoFileChange;
    [Test]
    procedure DeletedAndMissingPaths;
    /// <summary>Datei im Konflikt: geändert, auf der Platte fehlend: gelöscht.</summary>
    [Test]
    procedure ConflictedFilesCount;
    /// <summary>Verknüpfungen auf Ordner (im Kreis, aus der Arbeitskopie hinaus) werden nicht verfolgt.</summary>
    [Test]
    procedure FolderLinksAreNotFollowed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Common.History.ChangedFiles,
  Core.VersionControl.TestSupport,
  Core.VersionControlFolders;

{ TVcsFoldersTests }

function TVcsFoldersTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName.Replace('/', PathDelim));
end;

procedure TVcsFoldersTests.Touch(const ANames: TArray<string>);
var
  mName: string;
begin
  for mName in ANames do
  begin
    ForceDirectories(ExtractFileDir(Path(mName)));
    TFile.WriteAllText(Path(mName), '');
  end;
end;

function TVcsFoldersTests.Entry(const AName: string; AKind: TAtlasVcsChangeKind; const AOld: string): TAtlasVcsChange;
begin
  Result := Default(TAtlasVcsChange);
  Result.Path := Path(AName);
  Result.Kind := AKind;
  if AOld <> '' then
  begin
    Result.OldPath := Path(AOld);
  end;
end;

function TVcsFoldersTests.Tracked(const AChanges: TArray<TAtlasVcsChange>; const ADeleted: TArray<string>): string;
const
  cKinds: array[TChangedFileKind] of string = ('M', 'A', 'D', 'R');
  cSame: array[Boolean] of string = ('', '=');
var
  mFile: TChangedFile;
  mText: string;
begin
  Result := '';
  for mFile in TVcsFolders.Tracked(AChanges, ADeleted) do
  begin
    mText := cKinds[mFile.Kind] + ':' + mFile.Path;
    if mFile.Kind = TChangedFileKind.Moved then
    begin
      mText := mText + '<' + cSame[mFile.Same] + mFile.OldPath;
    end;
    Result := Result + ' ' + mText.Replace(IncludeTrailingPathDelimiter(FFolder), '').Replace(PathDelim, '/');
  end;
  Result := Result.Trim;
end;

procedure TVcsFoldersTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Ordner-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
end;

procedure TVcsFoldersTests.TearDown;
begin
  RemoveFolder(FFolder);
  FFolder := '';
end;

procedure TVcsFoldersTests.UntrackedFolderGivesFiles;
begin
  Touch(['Neu/B.pas', 'Neu/Tief/A.pas', 'Neu/Fremd/.git', 'Neu/Fremd/X.pas', 'Neu/Svn/.svn/wc.db', 'Neu/Svn/Y.pas',
    'Einzeln.pas']);
  Assert.AreEqual(string.Join('|', [Path('Neu/B.pas'), Path('Neu/Tief/A.pas'), Path('Einzeln.pas')]),
    string.Join('|', TVcsFolders.Untracked([Entry('Neu', TAtlasVcsChangeKind.Untracked, ''),
    Entry('Einzeln.pas', TAtlasVcsChangeKind.Untracked, ''), Entry('Mit.pas', TAtlasVcsChangeKind.Added, '')])));
end;

procedure TVcsFoldersTests.MovedFolderGivesMovedFiles;
begin
  Touch(['Neu/Gleich.pas', 'Neu/Tief/Anders.pas', 'Neu/Dazu.pas', 'Umbenannt.pas']);
  Assert.AreEqual('R:Neu/Gleich.pas<=Alt/Gleich.pas R:Neu/Tief/Anders.pas<Alt/Tief/Anders.pas A:Neu/Dazu.pas ' +
    'R:Umbenannt.pas<Vorher.pas', Tracked([
    Entry('Alt', TAtlasVcsChangeKind.Deleted, ''),
    Entry('Neu', TAtlasVcsChangeKind.Added, 'Alt'),
    Entry('Neu/Tief/Anders.pas', TAtlasVcsChangeKind.Modified, ''),
    Entry('Neu/Dazu.pas', TAtlasVcsChangeKind.Added, ''),
    Entry('Neu/Weg.pas', TAtlasVcsChangeKind.Deleted, ''),
    Entry('Umbenannt.pas', TAtlasVcsChangeKind.Added, 'Vorher.pas')], []));
end;

procedure TVcsFoldersTests.CopiedFolderGivesAddedFiles;
begin
  Touch(['Kopie/A.pas', 'Kopie/B.pas']);
  // In einer Kopie geändert: gegenüber dem Repository ist die Datei neu.
  Assert.AreEqual('A:Kopie/A.pas A:Kopie/B.pas', Tracked([Entry('Kopie', TAtlasVcsChangeKind.Added, ''),
    Entry('Kopie/B.pas', TAtlasVcsChangeKind.Modified, '')], []));
end;

procedure TVcsFoldersTests.DeletedFilesWithoutMovedAway;
begin
  Touch(['Neu/A.pas']);
  Assert.AreEqual('R:Neu/A.pas<=Alt/A.pas D:Alt/Weg.pas D:Weg.pas', Tracked([
    Entry('Alt', TAtlasVcsChangeKind.Deleted, ''), Entry('Neu', TAtlasVcsChangeKind.Added, 'Alt'),
    Entry('Neu/Weg.pas', TAtlasVcsChangeKind.Deleted, ''), Entry('Weg.pas', TAtlasVcsChangeKind.Missing, '')],
    [Path('Alt/A.pas'), Path('Alt/Weg.pas'), Path('Neu/Weg.pas'), Path('Weg.pas')]));
end;

procedure TVcsFoldersTests.FolderPropertiesAreNoFileChange;
begin
  Touch(['Src/A.pas']);
  // Ersetzt ohne Vorlage: svn kennt zu A.pas keinen Stand davor.
  Assert.AreEqual('A:Src/A.pas', Tracked([Entry('Src', TAtlasVcsChangeKind.Modified, ''),
    Entry('Src/A.pas', TAtlasVcsChangeKind.Replaced, ''), Entry('Src/B.pas', TAtlasVcsChangeKind.Untracked, ''),
    Entry('Src/C.pas', TAtlasVcsChangeKind.Conflicted, '')], []));
end;

procedure TVcsFoldersTests.DeletedAndMissingPaths;
begin
  Assert.AreEqual(string.Join('|', [Path('Alt'), Path('Weg.pas')]), string.Join('|', TVcsFolders.Deleted([
    Entry('Alt', TAtlasVcsChangeKind.Deleted, ''), Entry('A.pas', TAtlasVcsChangeKind.Modified, ''),
    Entry('Weg.pas', TAtlasVcsChangeKind.Missing, '')])));
end;

procedure TVcsFoldersTests.ConflictedFilesCount;
var
  mChanges: TArray<TAtlasVcsChange>;
begin
  Touch(['U.pas']);
  mChanges := [Entry('U.pas', TAtlasVcsChangeKind.Conflicted, ''),
    Entry('Weg.pas', TAtlasVcsChangeKind.Conflicted, '')];
  Assert.AreEqual('M:U.pas', Tracked(mChanges, []));
  Assert.AreEqual(Path('Weg.pas'), string.Join('|', TVcsFolders.Deleted(mChanges)));
end;

procedure TVcsFoldersTests.FolderLinksAreNotFollowed;
begin
  Touch(['Neu/A.pas', 'Fremd/F.pas']);
  if not FileCreateSymLink(Path('Neu/x'), Path('Neu')) or not FileCreateSymLink(Path('Link'), Path('Fremd')) then
  begin
    // Ohne das Recht, Verknüpfungen anzulegen (Windows ohne Entwicklermodus), gibt es hier nichts zu prüfen.
    Assert.IsFalse(TDirectory.Exists(Path('Link')), 'keine Verknüpfung angelegt');
    Exit;
  end;
  Assert.AreEqual(Path('Neu/A.pas'), string.Join('|', TVcsFolders.Untracked([
    Entry('Neu', TAtlasVcsChangeKind.Untracked, ''), Entry('Link', TAtlasVcsChangeKind.Untracked, '')])));
  // Der Kreis muss vor dem Aufräumen weg: TDirectory.Delete folgt ihm unter Windows.
  TTextFiles.DeleteFolder(FFolder);
end;

initialization
  TDUnitX.RegisterTestFixture(TVcsFoldersTests);

end.
