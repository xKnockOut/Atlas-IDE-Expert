unit Adapters.Lsp.DcuFiles.Tests;

// Tests für die Dateizugriffe der .dcu-Prüfung (#552) auf einem echten Ordner.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspDcuFilesTests = class
  private
    FFolder: string;
    procedure Write(const AName: string; const ABytes: TBytes);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsDcuAndPasFilesOnly;
    [Test]
    procedure ListsChangeDates;
    [Test]
    procedure MissingFolderIsEmpty;
    [Test]
    procedure ReadsTheFirstBytes;
    [Test]
    procedure ShortFileHasNoHeader;
    [Test]
    procedure MissingFileHasNoHeader;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Projects.DcuCheck,
  Adapters.Lsp.DcuFiles;

function Bytes(const AValues: array of Byte): TBytes;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result[mIndex] := AValues[mIndex];
  end;
end;

procedure TLspDcuFilesTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-dcu-' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TLspDcuFilesTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TLspDcuFilesTests.Write(const AName: string; const ABytes: TBytes);
begin
  TFile.WriteAllBytes(TPath.Combine(FFolder, AName), ABytes);
end;

procedure TLspDcuFilesTests.ListsDcuAndPasFilesOnly;
var
  mListing: TDcuListing;
  mNames: string;
begin
  Write('A.dcu', Bytes([1, 2, 3, 4, 5]));
  Write('A.pas', Bytes([1]));
  Write('A.txt', Bytes([1]));
  mNames := '';
  for mListing in TLspDcuFiles.ListFolder(FFolder) do
  begin
    mNames := mNames + '|' + LowerCase(mListing.Name);
  end;
  Assert.IsTrue(Pos('|a.dcu', mNames) > 0);
  Assert.IsTrue(Pos('|a.pas', mNames) > 0);
  Assert.AreEqual(0, Pos('a.txt', mNames));
end;

procedure TLspDcuFilesTests.ListsChangeDates;
var
  mListings: TArray<TDcuListing>;
begin
  Write('A.dcu', Bytes([1, 2, 3, 4, 5]));
  mListings := TLspDcuFiles.ListFolder(FFolder);
  Assert.AreEqual(1, Integer(Length(mListings)));
  Assert.IsTrue(Abs(mListings[0].Stamp - Now) < 1, 'frisch geschrieben');
end;

procedure TLspDcuFilesTests.MissingFolderIsEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TLspDcuFiles.ListFolder(TPath.Combine(FFolder, 'gibt-es-nicht')))));
end;

procedure TLspDcuFilesTests.ReadsTheFirstBytes;
var
  mHeader: TBytes;
begin
  Write('A.dcu', Bytes([9, 8, 7, 6, 5, 4]));
  mHeader := TLspDcuFiles.ReadHeader(TPath.Combine(FFolder, 'A.dcu'), 4);
  Assert.AreEqual(4, Integer(Length(mHeader)));
  Assert.AreEqual(9, Integer(mHeader[0]));
  Assert.AreEqual(6, Integer(mHeader[3]));
end;

procedure TLspDcuFilesTests.ShortFileHasNoHeader;
begin
  Write('A.dcu', Bytes([1, 2]));
  Assert.AreEqual(0, Integer(Length(TLspDcuFiles.ReadHeader(TPath.Combine(FFolder, 'A.dcu'), 4))));
end;

procedure TLspDcuFilesTests.MissingFileHasNoHeader;
begin
  Assert.AreEqual(0, Integer(Length(TLspDcuFiles.ReadHeader(TPath.Combine(FFolder, 'weg.dcu'), 4))));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspDcuFilesTests);

end.
