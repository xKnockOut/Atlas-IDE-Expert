unit Atlas.Common.Projects.BuildSnapshots.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBuildSnapshotsTests = class
  public
    [Test]
    procedure SameStateHasNoChange;
    [Test]
    procedure ChangedAddedAndRemovedFilesAreFound;
    [Test]
    procedure ChangesAreSortedByPath;
    [Test]
    procedure PathCaseAndSlashesDoNotMatter;
    [Test]
    procedure OldestExpireFirst;
    [Test]
    procedure KeepZeroExpiresAll;
    [Test]
    procedure ContentOfKeptSnapshotsIsNotUnreferenced;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure ForeignFormatIsRejected;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.BuildSnapshots;

function F(const APath, AHash: string): TSnapshotFile;
begin
  Result.Path := APath;
  Result.Hash := AHash;
end;

function Snap(ANumber: Int64; const AFiles: TArray<TSnapshotFile>): TBuildSnapshot;
begin
  Result := Default(TBuildSnapshot);
  Result.Number := ANumber;
  Result.Files := AFiles;
end;

procedure TBuildSnapshotsTests.SameStateHasNoChange;
begin
  Assert.AreEqual(0, Integer(Length(TBuildSnapshots.Changes(Snap(1, [F('C:\A.pas', 'h1')]), [F('C:\A.pas', 'h1')]))));
end;

procedure TBuildSnapshotsTests.ChangedAddedAndRemovedFilesAreFound;
var
  mChanges: TArray<TSnapshotChange>;
begin
  mChanges := TBuildSnapshots.Changes(Snap(1, [F('C:\A.pas', 'h1'), F('C:\B.pas', 'h2'), F('C:\C.pas', 'h3')]),
    [F('C:\A.pas', 'h1'), F('C:\B.pas', 'x2'), F('C:\D.pas', 'h4')]);
  Assert.AreEqual(3, Integer(Length(mChanges)));
  Assert.IsTrue(mChanges[0].Kind = TSnapshotChangeKind.Changed);
  Assert.AreEqual('C:\B.pas', mChanges[0].Path);
  Assert.IsTrue(mChanges[1].Kind = TSnapshotChangeKind.Removed);
  Assert.AreEqual('C:\C.pas', mChanges[1].Path);
  Assert.IsTrue(mChanges[2].Kind = TSnapshotChangeKind.Added);
  Assert.AreEqual('C:\D.pas', mChanges[2].Path);
end;

procedure TBuildSnapshotsTests.ChangesAreSortedByPath;
var
  mChanges: TArray<TSnapshotChange>;
begin
  mChanges := TBuildSnapshots.Changes(Snap(1, []), [F('C:\Z.pas', 'a'), F('C:\a.pas', 'b'), F('C:\M.pas', 'c')]);
  Assert.AreEqual('C:\a.pas', mChanges[0].Path);
  Assert.AreEqual('C:\M.pas', mChanges[1].Path);
  Assert.AreEqual('C:\Z.pas', mChanges[2].Path);
end;

procedure TBuildSnapshotsTests.PathCaseAndSlashesDoNotMatter;
begin
  Assert.AreEqual(0, Integer(Length(TBuildSnapshots.Changes(Snap(1, [F('C:\Src\A.pas', 'h')]),
    [F('c:/src/a.pas', 'h')]))));
end;

procedure TBuildSnapshotsTests.OldestExpireFirst;
var
  mExpired: TArray<Int64>;
begin
  mExpired := TBuildSnapshots.Expired([5, 3, 9, 7], 2);
  Assert.AreEqual(2, Integer(Length(mExpired)));
  Assert.AreEqual(Int64(3), mExpired[0]);
  Assert.AreEqual(Int64(5), mExpired[1]);
  Assert.AreEqual(0, Integer(Length(TBuildSnapshots.Expired([1, 2], 5))));
end;

procedure TBuildSnapshotsTests.KeepZeroExpiresAll;
begin
  Assert.AreEqual(2, Integer(Length(TBuildSnapshots.Expired([1, 2], 0))));
end;

procedure TBuildSnapshotsTests.ContentOfKeptSnapshotsIsNotUnreferenced;
var
  mFree: TArray<string>;
begin
  mFree := TBuildSnapshots.Unreferenced([Snap(2, [F('a', 'h1'), F('b', 'h3')])], ['h1', 'h2', 'h3']);
  Assert.AreEqual(1, Integer(Length(mFree)));
  Assert.AreEqual('h2', mFree[0]);
end;

procedure TBuildSnapshotsTests.JsonRoundTrip;
var
  mSnapshot, mBack: TBuildSnapshot;
begin
  mSnapshot := Snap(7, [F('C:\A.pas', 'h1')]);
  mSnapshot.Time := '2026-12-10T10:00:00Z';
  Assert.IsTrue(TBuildSnapshots.FromJson(TBuildSnapshots.ToJson(mSnapshot), mBack));
  Assert.AreEqual(Int64(7), mBack.Number);
  Assert.AreEqual('2026-12-10T10:00:00Z', mBack.Time);
  Assert.AreEqual('h1', mBack.Files[0].Hash);
end;

procedure TBuildSnapshotsTests.ForeignFormatIsRejected;
var
  mSnapshot: TBuildSnapshot;
begin
  Assert.IsFalse(TBuildSnapshots.FromJson('{"format":99,"files":[]}', mSnapshot));
  Assert.IsFalse(TBuildSnapshots.FromJson('kein json', mSnapshot));
end;

initialization
  TDUnitX.RegisterTestFixture(TBuildSnapshotsTests);

end.
