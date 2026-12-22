unit Atlas.Common.Index.LibraryNames.Tests;

// Tests für den Abgleich des Namensindex der Bibliothek mit den Dateien (#4020): neue und geänderte Units lesen,
// unveränderte aus dem bekannten Stand übernehmen, fehlende weglassen, Abbruch; Schnappschuss mit Zeichenmasken.
// Das Dateisystem ist gefälscht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.LibraryNames;

type
  [TestFixture]
  TLibraryNamesTests = class
  private
    FReads: Integer;
    FStamp: TDateTime;
    /// <summary>Dateizugriff: U1.pas bis U3.pas mit je einer Routine R1 bis R3, Zeitstempel FStamp; Lesen zählt
    /// FReads.</summary>
    function Io: TLibraryNameIo;
    /// <summary>Unit-Dateien AUnits unter C:\Lib.</summary>
    function FilesOf(const AUnits: array of string): TArray<TLibraryNameFile>;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure RefreshReadsNewUnits;
    [Test]
    procedure RefreshKeepsUnchangedUnits;
    [Test]
    procedure RefreshRereadsChangedUnits;
    [Test]
    procedure RefreshSkipsMissingFiles;
    [Test]
    procedure RefreshStopsWhenCancelled;
    [Test]
    procedure SnapshotListsEveryNameWithMask;
    [Test]
    procedure KeyFollowsTheFiles;
    [Test]
    procedure FilesOfTakesLibrarySourcesOnly;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Index.NameIndex;

/// <summary>Eintrag des Unit-Dateikatalogs.</summary>
function CatalogEntry(const AUnitName, AFileName: string; ALibrary: Boolean): TUnitFileEntry;
begin
  Result.UnitName := AUnitName;
  Result.FileName := AFileName;
  Result.Library_ := ALibrary;
end;

{ TLibraryNamesTests }

procedure TLibraryNamesTests.Setup;
begin
  FReads := 0;
  FStamp := EncodeDate(2026, 12, 1);
end;

function TLibraryNamesTests.Io: TLibraryNameIo;
begin
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    var
      mName: string;
    begin
      mName := ChangeFileExt(ExtractFileName(AFileName), '');
      Result := mName <> 'U9';
      AText := 'unit ' + mName + '; interface procedure R' + Copy(mName, 2, 1) + '; implementation end.';
      Inc(FReads);
    end;
  Result.FileStat :=
    function(const AFileName: string; out AStamp: TDateTime; out ASize: Int64): Boolean
    begin
      AStamp := FStamp;
      ASize := 100;
      Result := Pos('U9', AFileName) = 0;
    end;
end;

function TLibraryNamesTests.FilesOf(const AUnits: array of string): TArray<TLibraryNameFile>;
var
  mUnit: string;
  mFile: TLibraryNameFile;
begin
  Result := nil;
  for mUnit in AUnits do
  begin
    mFile.UnitName := mUnit;
    mFile.FileName := 'C:\Lib\' + mUnit + '.pas';
    Result := Result + [mFile];
  end;
end;

procedure TLibraryNamesTests.RefreshReadsNewUnits;
var
  mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mUnits := TLibraryNameIndex.Refresh(FilesOf(['U1', 'U2']), nil, Io, nil, mStats);
  Assert.AreEqual(2, Integer(Length(mUnits)));
  Assert.AreEqual('U2', mUnits[1].UnitName);
  Assert.AreEqual('R2', mUnits[1].Names[0].Name);
  Assert.AreEqual(100, Integer(mUnits[1].Size));
  Assert.AreEqual(2, mStats.Scanned);
  Assert.AreEqual(2, mStats.Names);
end;

procedure TLibraryNamesTests.RefreshKeepsUnchangedUnits;
var
  mKnown, mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mKnown := TLibraryNameIndex.Refresh(FilesOf(['U1', 'U2']), nil, Io, nil, mStats);
  FReads := 0;
  mUnits := TLibraryNameIndex.Refresh(FilesOf(['U1', 'U2', 'U3']), mKnown, Io, nil, mStats);
  Assert.AreEqual(3, Integer(Length(mUnits)));
  Assert.AreEqual(1, FReads);
  Assert.AreEqual(2, mStats.Reused);
  Assert.AreEqual('R1', mUnits[0].Names[0].Name);
end;

procedure TLibraryNamesTests.RefreshRereadsChangedUnits;
var
  mKnown: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mKnown := TLibraryNameIndex.Refresh(FilesOf(['U1']), nil, Io, nil, mStats);
  FReads := 0;
  FStamp := FStamp + 1;
  TLibraryNameIndex.Refresh(FilesOf(['U1']), mKnown, Io, nil, mStats);
  Assert.AreEqual(1, FReads);
  Assert.AreEqual(0, mStats.Reused);
end;

procedure TLibraryNamesTests.RefreshSkipsMissingFiles;
var
  mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mUnits := TLibraryNameIndex.Refresh(FilesOf(['U9', 'U1']), nil, Io, nil, mStats);
  Assert.AreEqual(1, Integer(Length(mUnits)));
  Assert.AreEqual('U1', mUnits[0].UnitName);
  Assert.AreEqual(1, mStats.Missing);
end;

procedure TLibraryNamesTests.RefreshStopsWhenCancelled;
var
  mStats: TLibraryNameStats;
begin
  TLibraryNameIndex.Refresh(FilesOf(['U1', 'U2', 'U3']), nil, Io,
    function: Boolean
    begin
      Result := FReads >= 1;
    end, mStats);
  Assert.AreEqual(1, FReads);
  Assert.IsTrue(mStats.Cancelled);
end;

procedure TLibraryNamesTests.SnapshotListsEveryNameWithMask;
var
  mNames: TLibraryNames;
  mStats: TLibraryNameStats;
begin
  mNames := TLibraryNameIndex.Snapshot(TLibraryNameIndex.Refresh(FilesOf(['U1', 'U2']), nil, Io, nil, mStats));
  Assert.AreEqual(2, Integer(Length(mNames.Entries)));
  Assert.AreEqual(1, mNames.Entries[1].UnitPos);
  Assert.AreEqual(0, mNames.Entries[1].NamePos);
  Assert.IsTrue(TImportNameIndex.MaskOf('R2') = mNames.Entries[1].Mask);
end;

procedure TLibraryNamesTests.KeyFollowsTheFiles;
begin
  Assert.AreEqual(TLibraryNameIndex.Key(FilesOf(['U1', 'U2'])), TLibraryNameIndex.Key(FilesOf(['U1', 'U2'])));
  Assert.AreNotEqual(TLibraryNameIndex.Key(FilesOf(['U1', 'U2'])), TLibraryNameIndex.Key(FilesOf(['U1'])));
  Assert.AreEqual('', TLibraryNameIndex.Key(nil));
end;

procedure TLibraryNamesTests.FilesOfTakesLibrarySourcesOnly;
var
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := TLibraryNameIndex.FilesOf([CatalogEntry('Haupt', 'C:\P\Haupt.pas', False),
    CatalogEntry('Vcl.Imaging.Jpeg', 'C:\Lib\Vcl.Imaging.Jpeg.dcu', True),
    CatalogEntry('Winapi.ShellAPI', 'C:\Src\Winapi.ShellAPI.PAS', True)]);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('Winapi.ShellAPI', mFiles[0].UnitName);
  Assert.AreEqual('C:\Src\Winapi.ShellAPI.PAS', mFiles[0].FileName);
end;

end.
