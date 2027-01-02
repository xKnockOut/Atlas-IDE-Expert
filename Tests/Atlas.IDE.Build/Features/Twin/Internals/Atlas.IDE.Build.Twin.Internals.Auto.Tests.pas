unit Atlas.IDE.Build.Twin.Internals.Auto.Tests;

// Tests der Auslöser des Bau-Zwillings (#2303): commit, idle und manual ohne IDE.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Build.Twin.Internals.Auto;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinAutoTests = class
  private
    /// <summary>Stand der IDE mit geöffnetem Projekt im Ordner „App“.</summary>
    function State(const AMarker: string; ASaves: Integer; AIdleMs: Cardinal; ABusy: Boolean): TAtlasTwinAutoState;
    /// <summary>Ruhiger Stand mit der Marke AMarker und der Antwort ARevision zur Marke AAnswered.</summary>
    function Answered(const AMarker, AAnswered, ARevision: string): TAtlasTwinAutoState;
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
    /// <summary>Kam ein Start von Hand nicht bis zum Bau (#4353), löst sein Stand aus; bis dahin nicht.</summary>
    [Test]
    procedure RevokedStartFiresAgain;
    /// <summary>War derselbe Stand schon gebaut, bleibt er es auch nach einem gescheiterten Start.</summary>
    [Test]
    procedure RevokedStartKeepsWhatWasBuiltBefore;
    /// <summary>Hat der Auslöser inzwischen selbst einen neueren Stand gebaut, gilt dieser.</summary>
    [Test]
    procedure RevokeAfterANewerStateDoesNothing;
    /// <summary>git gc, svn cleanup oder ein gelöschter anderer Branch ändern nur die Marke.</summary>
    [Test]
    procedure NewMarkerWithTheSameRevisionDoesNotFire;
    [Test]
    procedure NewMarkerWaitsForItsRevision;
    /// <summary>Von Hand gebaut, bevor die Antwort zum neuen Stand da war.</summary>
    [Test]
    procedure RevisionOfABuiltMarkerDoesNotFire;
    /// <summary>Antwortet die Versionsverwaltung nicht, zählt jede neue Marke wie ein neuer Stand.</summary>
    [Test]
    procedure WithoutAnswerTheMarkerDecides;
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
  Result.AnsweredMarker := AMarker;
  if AMarker <> '' then
  begin
    Result.Revision := 'main ' + AMarker;
  end;
  Result.Saves := ASaves;
  Result.IdleMs := AIdleMs;
  Result.Busy := ABusy;
end;

function TAtlasTwinAutoTests.StateIn(const AFolder, AMarker: string; ASaves: Integer): TAtlasTwinAutoState;
begin
  Result := State(AMarker, ASaves, cQuietMs, False);
  Result.Folder := AFolder;
end;

function TAtlasTwinAutoTests.Answered(const AMarker, AAnswered, ARevision: string): TAtlasTwinAutoState;
begin
  Result := State(AMarker, 0, cQuietMs, False);
  Result.AnsweredMarker := AAnswered;
  Result.Revision := ARevision;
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

procedure TAtlasTwinAutoTests.RevokedStartFiresAgain;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Poll(State('1', 0, cQuietMs, False));
    mAuto.BeginByHand(State('2', 0, cQuietMs, False));
    Assert.IsFalse(mAuto.Poll(State('2', 0, cQuietMs, False)), 'der Lauf von Hand bereitet noch vor');
    mAuto.Revoke;
    Assert.IsTrue(mAuto.Poll(State('2', 0, cQuietMs, False)));
    Assert.IsFalse(mAuto.Poll(State('2', 0, cQuietMs, False)), 'höchstens einmal');
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.RevokedStartKeepsWhatWasBuiltBefore;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Poll(State('1', 0, cQuietMs, False));
    mAuto.BeginByHand(State('1', 0, cQuietMs, False));
    mAuto.Revoke;
    Assert.IsFalse(mAuto.Poll(State('1', 0, cQuietMs, False)));
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.RevokeAfterANewerStateDoesNothing;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Poll(State('1', 0, cQuietMs, False));
    mAuto.BeginByHand(State('2', 0, cQuietMs, False));
    Assert.IsTrue(mAuto.Poll(State('3', 0, cQuietMs, False)));
    mAuto.Revoke;
    Assert.IsFalse(mAuto.Poll(State('3', 0, cQuietMs, False)));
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

procedure TAtlasTwinAutoTests.NewMarkerWithTheSameRevisionDoesNotFire;
var
  mStates: TArray<TAtlasTwinAutoState>;
begin
  mStates := [Answered('a', 'a', 'main 1'), Answered('b', 'b', 'main 1'), Answered('c', 'c', 'main 1')];
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Commit, mStates), 'commit: gebaut ist genau dieser Stand');
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Idle, mStates), 'idle');
  Assert.IsTrue(Fires(TAtlasTwinTrigger.Commit, mStates + [Answered('d', 'd', 'main 2')]), 'danach ein Commit');
  Assert.IsTrue(Fires(TAtlasTwinTrigger.Commit, mStates + [Answered('d', 'd', 'neu 1')]), 'danach ein anderer Branch');
end;

procedure TAtlasTwinAutoTests.NewMarkerWaitsForItsRevision;
var
  mStates: TArray<TAtlasTwinAutoState>;
begin
  mStates := [Answered('a', 'a', 'main 1'), Answered('b', 'a', 'main 1'), Answered('b', 'a', 'main 1')];
  Assert.IsFalse(Fires(TAtlasTwinTrigger.Commit, mStates), 'die Antwort zur neuen Marke fehlt noch');
  Assert.IsTrue(Fires(TAtlasTwinTrigger.Commit, mStates + [Answered('b', 'b', 'main 2')]), 'dann ist sie da');
  mStates := [Answered('a', '', ''), Answered('b', '', ''), Answered('b', 'b', 'main 2')];
  Assert.IsTrue(Fires(TAtlasTwinTrigger.Commit, mStates),
    'der gebaute Stand ist unbekannt: lieber einmal zu viel als nie');
end;

procedure TAtlasTwinAutoTests.RevisionOfABuiltMarkerDoesNotFire;
var
  mAuto: TAtlasTwinAuto;
begin
  mAuto := TAtlasTwinAuto.Create(TAtlasTwinTrigger.Commit, cQuietMs);
  try
    mAuto.Poll(Answered('a', 'a', 'main 1'));
    mAuto.Remember(Answered('b', 'a', 'main 1'));
    Assert.IsFalse(mAuto.Poll(Answered('b', 'b', 'main 2')), 'gebaut ist schon der neue Stand');
    Assert.IsFalse(mAuto.Poll(Answered('c', 'c', 'main 2')), 'und die Antwort gilt für ihn');
    Assert.IsTrue(mAuto.Poll(Answered('d', 'd', 'main 3')));
  finally
    mAuto.Free;
  end;
end;

procedure TAtlasTwinAutoTests.WithoutAnswerTheMarkerDecides;
begin
  Assert.IsTrue(Fires(TAtlasTwinTrigger.Commit, [Answered('a', 'a', 'main 1'), Answered('b', 'b', '')]),
    'git antwortet nicht mehr');
  Assert.IsTrue(Fires(TAtlasTwinTrigger.Commit, [Answered('a', 'a', ''), Answered('b', 'b', '')]), 'noch nie');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinAutoTests);

end.
