unit Atlas.IDE.Tracker.Issues.Internals.AttachPlan.Tests;

// Tests von „An Issue anhängen …“ ohne IDE (#1967): ob es etwas zu senden gibt, Meldung nach dem Senden,
// anonymes Protokoll und was ohne Rechte gesperrt ist (#2437).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAttachPlanTests = class
  public
    [Test]
    procedure WorkNeedsKeyAndContent;
    [Test]
    procedure ReportAfterFailure;
    [Test]
    procedure ReportAfterSuccess;
    [Test]
    procedure LogIsAnonymous;
    /// <summary>#2437: Dateien brauchen „Dateien anhängen“, der Kommentar „Kommentieren“, beides im Projekt des
    /// gewählten Issues.</summary>
    [Test]
    procedure LocksFollowIssue;
    /// <summary>#2437: Ohne Hochladen gehen die Dateien als Kommentar hinaus und brauchen nur dessen Recht.</summary>
    [Test]
    procedure WithoutUploadFilesNeedComment;
    /// <summary>#2437: Ohne Kennung oder ohne Auskunft ist nichts gesperrt.</summary>
    [Test]
    procedure NothingLockedWithoutKeyOrRights;
    /// <summary>#2436: Gibt es die Gruppe des Kommentars nicht mehr, nennt der Fehler sie; sonst den Grund wie beim
    /// Lesen.</summary>
    [Test]
    procedure ErrorNamesMissingGroup;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Attach,
  Atlas.IDE.Tracker.Issues.Internals.AttachPlan,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

function Report(ASucceeded: Boolean; AError: TAtlasCiFetchError; AUploaded: Integer; ACommented,
  AFallback: Boolean): Integer;
begin
  Result := Ord(TAtlasAttachPlan.ReportOf(ASucceeded, AError, AUploaded, ACommented, AFallback));
end;

procedure TAtlasAttachPlanTests.WorkNeedsKeyAndContent;
begin
  Assert.IsTrue(TAtlasAttachPlan.HasWork('ATL-1', 1, ''));
  Assert.IsTrue(TAtlasAttachPlan.HasWork('ATL-1', 0, 'Notiz'));
  Assert.IsFalse(TAtlasAttachPlan.HasWork('ATL-1', 0, ''), 'nichts gewählt');
  Assert.IsFalse(TAtlasAttachPlan.HasWork('', 2, 'Notiz'), 'ohne Kennung');
end;

procedure TAtlasAttachPlanTests.ReportAfterFailure;
begin
  Assert.AreEqual(Integer(Ord(TAtlasAttachReport.Silent)), Report(False, TAtlasCiFetchError.Cancelled, 2, False,
    False), 'abgebrochen');
  Assert.AreEqual(Integer(Ord(TAtlasAttachReport.CommentFailed)), Report(False, TAtlasCiFetchError.Network, 2, False,
    False), 'Dateien oben, Kommentar gescheitert');
  Assert.AreEqual(Integer(Ord(TAtlasAttachReport.Failed)), Report(False, TAtlasCiFetchError.Unauthorized, 0, False,
    False));
end;

procedure TAtlasAttachPlanTests.ReportAfterSuccess;
begin
  Assert.AreEqual(Integer(Ord(TAtlasAttachReport.Fallback)), Report(True, TAtlasCiFetchError.None, 0, True, True),
    'GitHub');
  Assert.AreEqual(Integer(Ord(TAtlasAttachReport.DoneComment)), Report(True, TAtlasCiFetchError.None, 2, True,
    False));
  Assert.AreEqual(Integer(Ord(TAtlasAttachReport.Done)), Report(True, TAtlasCiFetchError.None, 2, False, False));
  Assert.AreEqual(Integer(Ord(TAtlasAttachReport.Commented)), Report(True, TAtlasCiFetchError.None, 0, True, False));
  Assert.AreEqual(Integer(Ord(TAtlasAttachReport.Nothing)), Report(True, TAtlasCiFetchError.None, 0, False, False));
end;

procedure TAtlasAttachPlanTests.LogIsAnonymous;
begin
  Assert.AreEqual('Anhängen: GitHub, 2 Dateien, gesendet', TAtlasAttachPlan.SentLog('GitHub', 2, True,
    TAtlasCiFetchError.None));
  Assert.AreEqual('Anhängen: YouTrack, 1 Dateien, nicht gesendet (' +
    TAtlasCiBuild.ErrorKey(TAtlasCiFetchError.Timeout) + ')', TAtlasAttachPlan.SentLog('YouTrack', 1, False,
    TAtlasCiFetchError.Timeout));
end;

/// <summary>YouTrack mit dem Projekt ATL.</summary>
function YouTrack: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', '');
end;

procedure TAtlasAttachPlanTests.LocksFollowIssue;
var
  mRights: IAtlasTrackerRights;
  mLocks: TAtlasAttachLocks;
begin
  mRights := TDeniedRights.Create([TAtlasTrackerRight.Attach]);
  mLocks := TAtlasAttachPlan.LocksOf(mRights, YouTrack, 'KASSE-7', True);
  Assert.AreEqual('Attach@KASSE', mLocks.Files);
  Assert.AreEqual('', mLocks.Comment, 'reiner Kommentar bleibt');
  mRights := TDeniedRights.Create([TAtlasTrackerRight.Comment]);
  mLocks := TAtlasAttachPlan.LocksOf(mRights, YouTrack, 'KASSE-7', True);
  Assert.AreEqual('', mLocks.Files, 'Dateien bleiben');
  Assert.AreEqual('Comment@KASSE', mLocks.Comment);
end;

procedure TAtlasAttachPlanTests.WithoutUploadFilesNeedComment;
var
  mRights: IAtlasTrackerRights;
  mLocks: TAtlasAttachLocks;
begin
  mRights := TDeniedRights.Create([TAtlasTrackerRight.Attach]);
  mLocks := TAtlasAttachPlan.LocksOf(mRights, YouTrack, 'ATL-7', False);
  Assert.AreEqual('', mLocks.Files);
  Assert.AreEqual('', mLocks.Comment);
  mRights := TDeniedRights.Create([TAtlasTrackerRight.Comment]);
  mLocks := TAtlasAttachPlan.LocksOf(mRights, YouTrack, 'ATL-7', False);
  Assert.AreEqual('Comment@ATL', mLocks.Files);
  Assert.AreEqual('Comment@ATL', mLocks.Comment);
end;

procedure TAtlasAttachPlanTests.NothingLockedWithoutKeyOrRights;
var
  mRights: IAtlasTrackerRights;
  mLocks: TAtlasAttachLocks;
begin
  mRights := TDeniedRights.Create([TAtlasTrackerRight.Attach, TAtlasTrackerRight.Comment]);
  mLocks := TAtlasAttachPlan.LocksOf(mRights, YouTrack, '', True);
  Assert.AreEqual('', mLocks.Files, 'ohne Kennung');
  Assert.AreEqual('', mLocks.Comment, 'ohne Kennung');
  mLocks := TAtlasAttachPlan.LocksOf(nil, YouTrack, 'ATL-7', True);
  Assert.AreEqual('', mLocks.Files, 'ohne Auskunft');
  Assert.AreEqual('', mLocks.Comment, 'ohne Auskunft');
end;

procedure TAtlasAttachPlanTests.ErrorNamesMissingGroup;
var
  mOutcome: TAtlasAttachOutcome;
begin
  mOutcome := Default(TAtlasAttachOutcome);
  mOutcome.Error := TAtlasCiFetchError.NotFound;
  Assert.AreEqual(TAtlasIssueMessages.FetchError(TAtlasCiFetchError.NotFound, 'ATL-1'),
    TAtlasAttachPlan.ErrorText(mOutcome, 'ATL-1'));
  mOutcome.MissingGroup := 'Vertrieb';
  Assert.AreEqual(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerWriteGroupMissing, ['Vertrieb']),
    TAtlasAttachPlan.ErrorText(mOutcome, 'ATL-1'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAttachPlanTests);

end.
