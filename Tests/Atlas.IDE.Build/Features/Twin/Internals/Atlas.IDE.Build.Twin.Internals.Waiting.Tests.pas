unit Atlas.IDE.Build.Twin.Internals.Waiting.Tests;

// Warten des Bau-Zwillings (#2303) auf den eigenen Build und auf die Kopie. Den Einsatz im Lauf prüfen die Tests von
// Providers.Flow.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Twin.Contract.Run;

type
  /// <summary>Sperre, die ihre Freigaben zählt.</summary>
  TFakeTwinLock = class(TInterfacedObject, IAtlasTwinCopyLock)
  private
    FReleases: Integer;
  public
    /// <inheritdoc/>
    procedure Release;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinWaitingTests = class
  public
    [Test]
    procedure WithoutOwnBuildNobodyWaits;
    [Test]
    procedure OwnBuildMustRestForSomeTicksInARow;
    [Test]
    procedure WaitingCopyIsDueOnce;
    [Test]
    procedure NextCopyReleasesThePreviousOne;
    [Test]
    procedure FreedUseReleasesTheCopy;
  end;

implementation

uses
  Atlas.IDE.Build.Twin.Internals.Waiting;

{ TFakeTwinLock }

procedure TFakeTwinLock.Release;
begin
  Inc(FReleases);
end;

{ TAtlasTwinWaitingTests }

procedure TAtlasTwinWaitingTests.WithoutOwnBuildNobodyWaits;
var
  mBuild: TAtlasTwinOwnBuild;
begin
  mBuild := TAtlasTwinOwnBuild.Create(nil);
  try
    Assert.IsFalse(mBuild.Wait);
    Assert.IsFalse(mBuild.Rested);
  finally
    mBuild.Free;
  end;
end;

procedure TAtlasTwinWaitingTests.OwnBuildMustRestForSomeTicksInARow;
var
  mBuild: TAtlasTwinOwnBuild;
  mBusy: Boolean;
begin
  mBusy := True;
  mBuild := TAtlasTwinOwnBuild.Create(
    function: Boolean
    begin
      Result := mBusy;
    end);
  try
    Assert.IsTrue(mBuild.Wait);
    mBusy := False;
    Assert.IsFalse(mBuild.Rested);
    Assert.IsFalse(mBuild.Rested);
    mBusy := True;
    Assert.IsFalse(mBuild.Rested, 'das nächste Projekt der Gruppe');
    mBusy := False;
    Assert.IsFalse(mBuild.Rested, 'es zählt wieder von vorn');
    Assert.IsFalse(mBuild.Rested);
    Assert.IsTrue(mBuild.Rested);
    mBuild.Stop;
    Assert.IsFalse(mBuild.Waiting);
    Assert.IsFalse(mBuild.Rested);
  finally
    mBuild.Free;
  end;
end;

procedure TAtlasTwinWaitingTests.WaitingCopyIsDueOnce;
var
  mUse: TAtlasTwinCopyUse;
  mTick: Integer;
begin
  mUse := TAtlasTwinCopyUse.Create;
  try
    Assert.IsFalse(mUse.Due, 'niemand wartet');
    mUse.Wait;
    for mTick := 1 to TAtlasTwinCopyUse.cRetryTicks - 1 do
    begin
      Assert.IsFalse(mUse.Due);
    end;
    Assert.IsTrue(mUse.Waiting);
    Assert.IsTrue(mUse.Due);
    Assert.IsFalse(mUse.Waiting);
    Assert.IsFalse(mUse.Due);
  finally
    mUse.Free;
  end;
end;

procedure TAtlasTwinWaitingTests.NextCopyReleasesThePreviousOne;
var
  mUse: TAtlasTwinCopyUse;
  mFirst, mNext: TFakeTwinLock;
  mFirstRef, mNextRef: IAtlasTwinCopyLock;
begin
  mFirst := TFakeTwinLock.Create;
  mFirstRef := mFirst;
  mNext := TFakeTwinLock.Create;
  mNextRef := mNext;
  mUse := TAtlasTwinCopyUse.Create;
  try
    mUse.Take(mFirstRef);
    Assert.AreEqual(0, mFirst.FReleases);
    mUse.Take(mNextRef);
    Assert.AreEqual(1, mFirst.FReleases);
    Assert.AreEqual(0, mNext.FReleases);
  finally
    mUse.Free;
  end;
end;

procedure TAtlasTwinWaitingTests.FreedUseReleasesTheCopy;
var
  mUse: TAtlasTwinCopyUse;
  mLock: TFakeTwinLock;
  mLockRef: IAtlasTwinCopyLock;
begin
  mLock := TFakeTwinLock.Create;
  mLockRef := mLock;
  mUse := TAtlasTwinCopyUse.Create;
  try
    mUse.Take(mLockRef);
  finally
    mUse.Free;
  end;
  Assert.AreEqual(1, mLock.FReleases, 'auch wenn noch jemand eine Referenz hält');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinWaitingTests);

end.
