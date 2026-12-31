unit Atlas.Common.Projects.UnitFileCatalog.Tests;

// Tests für den Katalog der Unit-Dateien (#4019): Projektordner und Suchpfade nur mit Quelltext, Bibliothekspfade
// auch mit .dcu, Browsing-Pfade mit Quelltext; jede Unit einmal, der erste Ordner gewinnt, eine spätere .pas ersetzt
// eine .dcu. Das Dateisystem ist gefälscht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Projects.Contract.UnitLookup;

type
  [TestFixture]
  TUnitFileCatalogTests = class
  private
    FReads: Integer;
    /// <summary>Unit-Suche über die Dateien AFiles mit Projekt C:\P\P.dproj (Suchpfad C:\P\Src), Bibliothekspfad
    /// C:\Lib und Browsing-Pfad C:\Src.</summary>
    function SetupOf(const AFiles: TArray<string>): TUnitLookupSetup;
    /// <summary>Katalog zu AFiles.</summary>
    function CatalogOf(const AFiles: TArray<string>): TArray<TUnitFileEntry>;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure LibraryPathsListSourceAndCompiledUnits;
    [Test]
    procedure ProjectFoldersListSourceOnly;
    [Test]
    procedure BrowsingPathsListSourceOnly;
    [Test]
    procedure FirstFolderWinsWithoutDuplicates;
    [Test]
    procedure LaterSourceReplacesCompiledUnit;
    [Test]
    procedure LookupKeepsCatalogInMemory;
    /// <summary>Ein Abbruch endet vor dem nächsten Ordner; ein unvollständiger Katalog gilt nicht als
    /// gelesen.</summary>
    [Test]
    procedure CancelStopsBetweenFolders;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.UnitListings,
  Atlas.Common.Projects.Providers.UnitLookup,
  Atlas.Common.Projects.UnitFileCatalog;

/// <summary>Eintrag zu AUnitName in AEntries; False ohne.</summary>
function FindEntry(const AEntries: TArray<TUnitFileEntry>; const AUnitName: string;
  out AEntry: TUnitFileEntry): Boolean;
var
  mEntry: TUnitFileEntry;
begin
  for mEntry in AEntries do
  begin
    if SameText(mEntry.UnitName, AUnitName) then
    begin
      AEntry := mEntry;
      Exit(True);
    end;
  end;
  AEntry := Default(TUnitFileEntry);
  Result := False;
end;

{ TUnitFileCatalogTests }

procedure TUnitFileCatalogTests.Setup;
begin
  FReads := 0;
end;

function TUnitFileCatalogTests.SetupOf(const AFiles: TArray<string>): TUnitLookupSetup;
var
  mFiles: TArray<string>;
begin
  mFiles := AFiles;
  Result := Default(TUnitLookupSetup);
  Result.Project.FileName := 'C:\P\P.dproj';
  Result.Project.SearchPaths := TArray<string>.Create('C:\P\Src');
  Result.LibraryPaths := TArray<string>.Create('C:\Lib');
  Result.LibraryKnown := True;
  Result.BrowsingPaths := TArray<string>.Create('C:\Src');
  Result.ListFiles :=
    function(AFolder: string): TArray<string>
    var
      mFileName: string;
    begin
      Inc(FReads);
      Result := nil;
      for mFileName in mFiles do
      begin
        if SameText(TProjectPaths.DirectoryOf(mFileName), AFolder) then
        begin
          Result := Result + [mFileName];
        end;
      end;
    end;
end;

function TUnitFileCatalogTests.CatalogOf(const AFiles: TArray<string>): TArray<TUnitFileEntry>;
var
  mListings: TUnitFolderListings;
  mSetup: TUnitLookupSetup;
begin
  mSetup := SetupOf(AFiles);
  mListings := TUnitFolderListings.Create(mSetup.ListFiles);
  try
    Assert.IsTrue(TUnitFileCatalog.Build(mSetup, mListings, nil, Result));
  finally
    mListings.Free;
  end;
end;

procedure TUnitFileCatalogTests.LibraryPathsListSourceAndCompiledUnits;
var
  mEntries: TArray<TUnitFileEntry>;
  mEntry: TUnitFileEntry;
begin
  mEntries := CatalogOf(TArray<string>.Create('C:\Lib\Lib.Quelle.pas', 'C:\Lib\Lib.Nur.dcu', 'C:\Lib\Lies.txt'));
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.IsTrue(FindEntry(mEntries, 'Lib.Quelle', mEntry));
  Assert.AreEqual('C:\Lib\Lib.Quelle.pas', mEntry.FileName);
  Assert.IsTrue(mEntry.Library_);
  Assert.IsTrue(FindEntry(mEntries, 'Lib.Nur', mEntry), 'Unit ohne Quelltext');
  Assert.AreEqual('C:\Lib\Lib.Nur.dcu', mEntry.FileName);
  Assert.IsTrue(mEntry.Library_);
end;

procedure TUnitFileCatalogTests.ProjectFoldersListSourceOnly;
var
  mEntries: TArray<TUnitFileEntry>;
  mEntry: TUnitFileEntry;
begin
  mEntries := CatalogOf(TArray<string>.Create('C:\P\uHaupt.pas', 'C:\P\Src\uHelfer.pas', 'C:\P\Src\uAlt.dcu'));
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.IsTrue(FindEntry(mEntries, 'uHelfer', mEntry));
  Assert.IsFalse(mEntry.Library_);
  Assert.IsTrue(FindEntry(mEntries, 'uHaupt', mEntry), 'Projektordner');
  Assert.IsFalse(FindEntry(mEntries, 'uAlt', mEntry), '.dcu im Suchpfad');
end;

procedure TUnitFileCatalogTests.BrowsingPathsListSourceOnly;
var
  mEntries: TArray<TUnitFileEntry>;
  mEntry: TUnitFileEntry;
begin
  mEntries := CatalogOf(TArray<string>.Create('C:\Src\System.Net.HttpClient.pas', 'C:\Src\Vcl.Alt.dcu'));
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.IsTrue(FindEntry(mEntries, 'System.Net.HttpClient', mEntry));
  Assert.AreEqual('C:\Src\System.Net.HttpClient.pas', mEntry.FileName);
  Assert.IsTrue(mEntry.Library_);
end;

procedure TUnitFileCatalogTests.FirstFolderWinsWithoutDuplicates;
var
  mEntries: TArray<TUnitFileEntry>;
  mEntry: TUnitFileEntry;
begin
  mEntries := CatalogOf(TArray<string>.Create('C:\P\Src\Gemeinsam.pas', 'C:\Lib\gemeinsam.pas',
    'C:\Src\GEMEINSAM.pas'));
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.IsTrue(FindEntry(mEntries, 'Gemeinsam', mEntry));
  Assert.AreEqual('C:\P\Src\Gemeinsam.pas', mEntry.FileName);
  Assert.IsFalse(mEntry.Library_, 'Suchpfad vor Bibliothek');
end;

procedure TUnitFileCatalogTests.LaterSourceReplacesCompiledUnit;
var
  mEntries: TArray<TUnitFileEntry>;
  mEntry: TUnitFileEntry;
begin
  mEntries := CatalogOf(TArray<string>.Create('C:\Lib\System.Json.dcu', 'C:\Src\System.JSON.pas'));
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.IsTrue(FindEntry(mEntries, 'System.Json', mEntry));
  Assert.AreEqual('C:\Src\System.JSON.pas', mEntry.FileName);
  Assert.IsTrue(mEntry.Library_);
end;

procedure TUnitFileCatalogTests.LookupKeepsCatalogInMemory;
var
  mCatalog: IUnitFileCatalog;
  mFiles: TArray<TUnitFileEntry>;
  mReads: Integer;
begin
  mCatalog := TUnitLookup.Create(SetupOf(TArray<string>.Create('C:\Lib\Lib.Quelle.pas'))) as IUnitFileCatalog;
  Assert.IsFalse(mCatalog.TryUnitFiles(mFiles), 'fragt ohne ReadUnitFiles kein Laufwerk');
  Assert.AreEqual(0, FReads);
  mCatalog.ReadUnitFiles(nil);
  Assert.IsTrue(mCatalog.TryUnitFiles(mFiles));
  Assert.AreEqual(1, Integer(Length(mFiles)));
  mReads := FReads;
  Assert.IsTrue(mReads > 0);
  mCatalog.ReadUnitFiles(nil);
  Assert.IsTrue(mCatalog.TryUnitFiles(mFiles));
  Assert.AreEqual(mReads, FReads, 'Ordner nur einmal gelesen');
end;

procedure TUnitFileCatalogTests.CancelStopsBetweenFolders;
var
  mCatalog: IUnitFileCatalog;
  mFiles: TArray<TUnitFileEntry>;
begin
  mCatalog := TUnitLookup.Create(SetupOf(TArray<string>.Create('C:\Lib\Lib.Quelle.pas'))) as IUnitFileCatalog;
  mCatalog.ReadUnitFiles(
    function: Boolean
    begin
      Result := FReads >= 1;
    end);
  Assert.AreEqual(1, FReads);
  Assert.IsFalse(mCatalog.TryUnitFiles(mFiles), 'unvollständig');
  mCatalog.ReadUnitFiles(nil);
  Assert.IsTrue(mCatalog.TryUnitFiles(mFiles), 'der nächste Versuch liest zu Ende');
end;

end.
