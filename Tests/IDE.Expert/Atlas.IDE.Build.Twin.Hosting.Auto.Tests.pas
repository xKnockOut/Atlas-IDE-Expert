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
    /// <summary>Stand der IDE mit geöffnetem Projekt im Ordner „App“.</summary>
    function State(const AMarker: string; ASaves: Integer; AIdleMs: Cardinal; ABusy: Boolean): TAtlasTwinAutoState;
    /// <summary>Ruhiger Stand mit dem Projektordner AFolder ('' = kein Projekt geöffnet).</summary>
    function StateIn(const AFolder, AMarker: string; ASaves: Integer): TAtlasTwinAutoState;
    /// <summary>Löst der Auslöser ATrigger irgendwo auf dem Weg über AStates aus?</summary>
    function Fires(ATrigger: TAtlasTwinTrigger; const AStates: TArray<TAtlasTwinAutoState>): Boolean;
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
    /// <summary>Die IDE startet mit der Willkommensseite, das Projekt kommt später dazu.</summary>
    [Test]
    procedure OpeningAProjectOnlyRemembersTheState;
    [Test]
    procedure ClosingAProjectNeverFires;
    [Test]
    procedure SwitchingTheProjectOnlyRemembersTheState;
    /// <summary>Was sich bei geschlossenem Projekt tat, ist beim Öffnen kein neuer Stand.</summary>
    [Test]
    procedure ReopeningAProjectForgetsWhatChangedMeanwhile;
    [Test]
    procedure WithoutProjectSavesNeverFire;
    /// <summary>Sind die Verwaltungsdaten gerade nicht lesbar, ist das kein neuer Stand.</summary>
    [Test]
    procedure LostMarkerIsNoNewState;
    [Test]
    procedure NewStateAfterSwitchingFires;
    /// <summary>Der von Hand gebaute Stand löst nicht noch einmal aus.</summary>
    [Test]
    procedure RememberedStateDoesNotFire;
  end;

implementation

const
  cQuietMs = 60000;
  cBusyTyping = 500;
  cFolder = 'App';
  cOther = 'Lib';

function TAtlasTwinAutoTests.State(const AMarker: string; ASaves: Integer; AIdleMs: Cardinal;
  ABusy: Boolean): TAtlasTwinAutoState;
begin
  Result := Default(TAtlasTwinAutoState);
  Result.Folder := cFolder;
  Result.Marker := AMarker;
  Result.Saves := ASaves;
  Result.IdleMs := AIdleMs;
  Result.Busy := ABusy;
end;

function TAtlasTwinAutoTests.StateIn(const AFolder, AMarker: string; ASaves: Integer): TAtlasTwinAutoState;
begin
  Result := State(AMarker, ASaves, cQuietMs, False);
  Result.Folder := AFolder;
end;

function TAtlasTwinAutoTests.Fires(ATrigger: TAtlasTwinTrigger; const AStates: TArray<TAtlasTwinAutoState>): Boolean;
var
  mAuto: TAtlasTwinAuto;
  mState: TAtlasTwinAutoState;
begin
  Result := False;
  mAuto := TAtlasTwinAuto.Create(ATrigger, cQuietMs);
  try
    for mState in AStates do
    begin
      Result := mAuto.Poll(mState) or Result;
    end;
  finally
    mAuto.Free;
  end;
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

procedure TAtlasTwinAutoTests.OpeningAProjectOnlyRemembersTheState;
var
  mStates: TArray<TAtlasTwinAutoState>;
begin
  mStates := [StateIn('', '', 0), StateIn(cFolder, 'a', 0), StateIn(cFolder, 'a', 0)];
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Commit, mStates), 'commit');
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Idle, mStates), 'idle');
end;

procedure TAtlasTwinAutoTests.ClosingAProjectNeverFires;
var
  mStates: TArray<TAtlasTwinAutoState>;
begin
  mStates := [StateIn(cFolder, 'a', 0), StateIn('', '', 0), StateIn('', '', 0)];
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Commit, mStates), 'commit: der laufende Bau bliebe sonst ohne Ergebnis');
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Idle, mStates), 'idle');
end;

procedure TAtlasTwinAutoTests.SwitchingTheProjectOnlyRemembersTheState;
var
  mStates: TArray<TAtlasTwinAutoState>;
begin
  mStates := [StateIn(cFolder, 'a', 0), StateIn(cOther, 'b', 1), StateIn(cOther, 'b', 1)];
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Commit, mStates), 'commit');
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Idle, mStates), 'idle');
end;

procedure TAtlasTwinAutoTests.ReopeningAProjectForgetsWhatChangedMeanwhile;
var
  mStates: TArray<TAtlasTwinAutoState>;
begin
  mStates := [StateIn(cFolder, 'a', 0), StateIn('', '', 0), StateIn(cFolder, 'b', 2)];
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Commit, mStates), 'commit');
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Idle, mStates), 'idle');
end;

procedure TAtlasTwinAutoTests.WithoutProjectSavesNeverFire;
begin
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Idle, [StateIn('', '', 0), StateIn('', '', 1), StateIn('', '', 1)]),
    'eine einzelne Datei gespeichert, ohne Projekt gibt es nichts zu bauen');
end;

procedure TAtlasTwinAutoTests.LostMarkerIsNoNewState;
var
  mStates: TArray<TAtlasTwinAutoState>;
begin
  mStates := [StateIn(cFolder, 'a', 0), StateIn(cFolder, '', 0), StateIn(cFolder, 'a', 0)];
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Commit, mStates), 'commit');
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Idle, mStates), 'idle');
end;

procedure TAtlasTwinAutoTests.NewStateAfterSwitchingFires;
begin
  Assert.IsTrue(Fires(TAtlasTwinTrigger.Commit, [StateIn('', '', 0), StateIn(cFolder, 'a', 0),
    StateIn(cFolder, 'b', 0)]), 'commit');
  Assert.IsTrue(Fires(TAtlasTwinTrigger.Idle, [StateIn(cFolder, 'a', 0), StateIn(cOther, '', 0),
    StateIn(cOther, '', 1)]), 'idle gilt auch ohne Versionsverwaltung');
end;

procedure TAtlasTwinAutoTests.RememberedStateDoesNotFire;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Idle, cQuietMs);
  try
    mAuto.Poll(State('a', 0, 0, False));
    mAuto.Remember(State('a', 1, 0, False));
    Assert.IsFalse(mAuto.Poll(State('a', 1, cQuietMs, False)), 'gespeichert, von Hand gebaut, dann Ruhe');
    Assert.IsTrue(mAuto.Poll(State('a', 2, cQuietMs, False)), 'danach wieder gespeichert');
  finally
    mAuto.Free;
  end;
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Remember(State('a', 0, 0, False));
    Assert.IsTrue(mAuto.Poll(State('b', 0, 0, False)), 'von Hand gebaut vor dem ersten Takt, danach ein Commit');
  finally
    mAuto.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinAutoTests);

end.
