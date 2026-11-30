unit Atlas.Common.Index.Freshness.Tests;

// Tests für den aktuellen Index ohne Editor (MCP #48, Doku-Server #2429).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIndexFreshnessTests = class
  public
    [Test]
    procedure ReportsChangedCreatedAndDeleted;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Freshness;

type
  TStampFileSystem = class(TInterfacedObject, IIndexFileSystem)
  public
    Stamps: TDictionary<string, Int64>;
    constructor Create;
    destructor Destroy; override;
    function FileStamp(const AFileName: string; out AStamp: Int64): Boolean;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function WriteText(const AFileName, AText: string): Boolean;
    function ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
    function WriteBytes(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
    function TryLockWrite(const AFileName: string): IInterface;
  end;

{ TStampFileSystem }

constructor TStampFileSystem.Create;
begin
  inherited Create;
  Stamps := TDictionary<string, Int64>.Create;
end;

destructor TStampFileSystem.Destroy;
begin
  Stamps.Free;
  inherited;
end;

function TStampFileSystem.FileStamp(const AFileName: string; out AStamp: Int64): Boolean;
begin
  Result := Stamps.TryGetValue(AFileName, AStamp);
end;

function TStampFileSystem.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function TStampFileSystem.WriteText(const AFileName, AText: string): Boolean;
begin
  Result := False;
end;

function TStampFileSystem.ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  ABytes := nil;
  Result := False;
end;

function TStampFileSystem.WriteBytes(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
begin
  AError := 'nur Zeitstempel';
  Result := False;
end;

function TStampFileSystem.TryLockWrite(const AFileName: string): IInterface;
begin
  Result := nil;
end;

{ TIndexFreshnessTests }

procedure TIndexFreshnessTests.ReportsChangedCreatedAndDeleted;
var
  mIndex: ISymbolIndex;
  mFileSystem: TStampFileSystem;
  mFileSystemRef: IIndexFileSystem;
  mUnitIndex: TUnitIndex;
  mChanges: TArray<TFileChange>;
  mText: string;
  mChange: TFileChange;
begin
  mIndex := TSymbolIndex.Create;
  for mText in ['A', 'B', 'C'] do
  begin
    mUnitIndex := Default(TUnitIndex);
    mUnitIndex.UnitName := mText;
    mUnitIndex.FileName := 'C:\P\' + mText + '.pas';
    mUnitIndex.Stamp := 10;
    mIndex.AddUnit(mUnitIndex);
  end;
  mFileSystem := TStampFileSystem.Create;
  mFileSystemRef := mFileSystem;
  mFileSystem.Stamps.Add('C:\P\A.pas', 10);
  mFileSystem.Stamps.Add('C:\P\B.pas', 11);
  mFileSystem.Stamps.Add('C:\P\D.pas', 5);
  mChanges := TIndexFreshness.Changes(mIndex, mFileSystemRef, ['C:\P\A.pas', 'C:\P\B.pas', 'C:\P\C.pas', 'C:\P\D.pas']);
  mText := '';
  for mChange in mChanges do
  begin
    mText := mText + ExtractFileName(mChange.FileName) + ':' + IntToStr(Ord(mChange.Kind)) + ' ';
  end;
  // A unverändert; B geändert, C gelöscht, D neu.
  Assert.AreEqual(Format('B.pas:%d C.pas:%d D.pas:%d ', [Ord(TFileChangeKind.Changed), Ord(TFileChangeKind.Deleted),
    Ord(TFileChangeKind.Created)]), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexFreshnessTests);

end.