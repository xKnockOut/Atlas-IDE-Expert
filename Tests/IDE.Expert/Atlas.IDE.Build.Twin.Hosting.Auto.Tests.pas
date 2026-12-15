unit Atlas.IDE.Build.Twin.Hosting.Auto.Tests;

// Tests der Auslöser des Bau-Zwillings (#2303): commit, idle und manual ohne IDE.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Build.Twin.Hosting.Auto;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinAutoTests = class
  private
    function State(const AMarker: string; ASaves: Integer; AIdleMs: Cardinal; ABusy: Boolean): TAtlasTwinAutoState;
  public
    [Test]
    procedure ParsesTriggerTexts;
    [Test]
    procedure TriggerNamesMatchTheSetting;
    [Test]
    procedure ManualNeverFires;
    [Test]
    procedure FirstPollOnlyRemembersTheState;
    [Test]
    procedure CommitFiresWhenTheMarkerChanges;
    [Test]
    procedure CommitIgnoresSaves;
    [Test]
    procedure CommitWithoutWorkingCopyNeverFires;
    [Test]
    procedure BusyDelaysUntilTheOwnBuildEnds;
    [Test]
    procedure IdleWaitsForQuiet;
    [Test]
    procedure IdleFiresAfterSavesWhenQuiet;
    [Test]
    procedure IdleFiresOncePerState;
  end;

implementation

const
  cQuietMs = 60000;
  cBusyTyping = 500;

function TAtlasTwinAutoTests.State(const AMarker: string; ASaves: Integer; AIdleMs: Cardinal;
  ABusy: Boolean): TAtlasTwinAutoState;
begin
  Result := Default(TAtlasTwinAutoState);
  Result.Marker := AMarker;
  Result.Saves := ASaves;
  Result.IdleMs := AIdleMs;
  Result.Busy := ABusy;
end;

procedure TAtlasTwinAutoTests.ParsesTriggerTexts;
begin
  Assert.AreEqual(Ord(TAtlasTwinTrigger.Commit), Ord(TAtlasTwinAuto.ParseTrigger(' Commit ')));
  Assert.AreEqual(Ord(TAtlasTwinTrigger.Idle), Ord(TAtlasTwinAuto.ParseTrigger('idle')));
  Assert.AreEqual(Ord(TAtlasTwinTrigger.Manual), Ord(TAtlasTwinAuto.ParseTrigger('manual')));
  Assert.AreEqual(Ord(TAtlasTwinTrigger.Manual), Ord(TAtlasTwinAuto.ParseTrigger('')), 'leer = manual');
  Assert.AreEqual(Ord(TAtlasTwinTrigger.Manual), Ord(TAtlasTwinAuto.ParseTrigger('oft')), 'unbekannt = manual');
end;

procedure TAtlasTwinAutoTests.TriggerNamesMatchTheSetting;
var
  mTrigger: TAtlasTwinTrigger;
begin
  Assert.AreEqual(Integer(Ord(High(TAtlasTwinTrigger)) + 1), Integer(Length(cBuildTwinTriggerNames)));
  for mTrigger := Low(TAtlasTwinTrigger) to High(TAtlasTwinTrigger) do
  begin
    Assert.AreEqual(Ord(mTrigger), Ord(TAtlasTwinAuto.ParseTrigger(cBuildTwinTriggerNames[Ord(mTrigger)])),
      cBuildTwinTriggerNames[Ord(mTrigger)]);
  end;
end;

procedure TAtlasTwinAutoTests.ManualNeverFires;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Manual, cQuietMs);
  try
    Assert.IsFalse(mAuto.Poll(State('a', 0, cQuietMs, False)));
    Assert.IsFalse(mAuto.Poll(State('b', 3, cQuietMs, False)));
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.FirstPollOnlyRemembersTheState;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    Assert.IsFalse(mAuto.Poll(State('a', 0, cQuietMs, False)), 'kein Bau beim Start der IDE');
    Assert.IsFalse(mAuto.Poll(State('a', 0, cQuietMs, False)));
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.CommitFiresWhenTheMarkerChanges;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Poll(State('a', 0, 0, False));
    Assert.IsTrue(mAuto.Poll(State('b', 0, 0, False)), 'neuer Commit, auch beim Tippen');
    Assert.IsFalse(mAuto.Poll(State('b', 0, 0, False)), 'derselbe Stand nur einmal');
    Assert.IsTrue(mAuto.Poll(State('c', 0, 0, False)));
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.CommitIgnoresSaves;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Poll(State('a', 0, cQuietMs, False));
    Assert.IsFalse(mAuto.Poll(State('a', 5, cQuietMs, False)));
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.CommitWithoutWorkingCopyNeverFires;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Poll(State('', 0, cQuietMs, False));
    Assert.IsFalse(mAuto.Poll(State('', 4, cQuietMs, False)));
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.BusyDelaysUntilTheOwnBuildEnds;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Poll(State('a', 0, 0, False));
    Assert.IsFalse(mAuto.Poll(State('b', 0, 0, True)), 'eigene IDE baut');
    Assert.IsTrue(mAuto.Poll(State('b', 0, 0, False)), 'danach nachgeholt');
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.IdleWaitsForQuiet;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Idle, cQuietMs);
  try
    mAuto.Poll(State('a', 0, 0, False));
    Assert.IsFalse(mAuto.Poll(State('a', 1, cBusyTyping, False)), 'gespeichert, aber noch Eingaben');
    Assert.IsFalse(mAuto.Poll(State('a', 1, cQuietMs - 1, False)));
    Assert.IsTrue(mAuto.Poll(State('a', 1, cQuietMs, False)));
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.IdleFiresAfterSavesWhenQuiet;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Idle, cQuietMs);
  try
    mAuto.Poll(State('a', 0, cQuietMs, False));
    Assert.IsFalse(mAuto.Poll(State('a', 0, cQuietMs * 2, False)), 'ruhig, aber nichts geändert');
    Assert.IsTrue(mAuto.Poll(State('b', 0, cQuietMs, False)), 'neuer Commit zählt auch');
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.IdleFiresOncePerState;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Idle, cQuietMs);
  try
    mAuto.Poll(State('a', 0, 0, False));
    Assert.IsTrue(mAuto.Poll(State('a', 2, cQuietMs, False)));
    Assert.IsFalse(mAuto.Poll(State('a', 2, cQuietMs * 3, False)));
    Assert.IsTrue(mAuto.Poll(State('a', 3, cQuietMs, False)));
  finally
    mAuto.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinAutoTests);

end.
