unit Atlas.IDE.Bookmarks.Marks.Internals.NoteRemind.Tests;

// Erinnerungen an Notizen (#2553): Eingabe, Bedingungen (Datum, Issue, Branch mit Git und SVN), fällig und einmal
// melden, „Später erinnern“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteRemindTests = class
  public
    [Test]
    procedure ParseDayAcceptsIsoOnly;
    [Test]
    procedure NormalizeAndValidate;
    [Test]
    procedure KindNamesRoundTrip;
    [Test]
    procedure DateIsMetOnAndAfterTheDay;
    [Test]
    procedure IssueFollowsTrackerStatus;
    [Test]
    procedure BranchMergedWithGitAndSvn;
    [Test]
    procedure DueWaitsForSnoozeAndNotifiesOnce;
    [Test]
    procedure StateTextNamesReason;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteRemind;

function Remind(AKind: TAtlasNoteRemindKind; const AValue: string): TAtlasNoteRemind;
begin
  Result := Default(TAtlasNoteRemind);
  Result.Kind := AKind;
  Result.Value := AValue;
end;

{ TAtlasNoteRemindTests }

procedure TAtlasNoteRemindTests.ParseDayAcceptsIsoOnly;
var
  mDay: TDateTime;
begin
  Assert.IsTrue(TAtlasNoteReminds.ParseDay(' 2026-12-24 ', mDay));
  Assert.IsTrue(SameDate(EncodeDate(2026, 12, 24), mDay));
  Assert.AreEqual('2026-12-24', TAtlasNoteReminds.DayText(mDay));
  Assert.IsFalse(TAtlasNoteReminds.ParseDay('24.12.2026', mDay));
  Assert.IsFalse(TAtlasNoteReminds.ParseDay('2026-02-30', mDay), 'kein 30. Februar');
  Assert.IsFalse(TAtlasNoteReminds.ParseDay('', mDay));
end;

procedure TAtlasNoteRemindTests.NormalizeAndValidate;
begin
  Assert.AreEqual('#1234', TAtlasNoteReminds.Normalize(Remind(TAtlasNoteRemindKind.Issue, ' 1234 ')).Value);
  Assert.AreEqual('ATL-12', TAtlasNoteReminds.Normalize(Remind(TAtlasNoteRemindKind.Issue, 'ATL-12')).Value);
  Assert.AreEqual('', TAtlasNoteReminds.Normalize(Remind(TAtlasNoteRemindKind.None, 'x')).Value);
  Assert.IsTrue(TAtlasNoteReminds.IsValid(Remind(TAtlasNoteRemindKind.None, '')));
  Assert.IsTrue(TAtlasNoteReminds.IsValid(Remind(TAtlasNoteRemindKind.Date, '2026-01-31')));
  Assert.IsFalse(TAtlasNoteReminds.IsValid(Remind(TAtlasNoteRemindKind.Date, 'morgen')));
  Assert.IsTrue(TAtlasNoteReminds.IsValid(Remind(TAtlasNoteRemindKind.Merged, 'feature/x')));
  Assert.IsFalse(TAtlasNoteReminds.IsValid(Remind(TAtlasNoteRemindKind.Merged, ' ')));
  Assert.IsFalse(TAtlasNoteReminds.IsValid(Remind(TAtlasNoteRemindKind.Issue, 'zwei Wörter')));
  Assert.IsTrue(TAtlasNoteReminds.SameRemind(Remind(TAtlasNoteRemindKind.Issue, '#1'),
    Remind(TAtlasNoteRemindKind.Issue, '#1')));
  Assert.IsFalse(TAtlasNoteReminds.SameRemind(Remind(TAtlasNoteRemindKind.Issue, '#1'),
    Remind(TAtlasNoteRemindKind.Merged, '#1')));
end;

procedure TAtlasNoteRemindTests.KindNamesRoundTrip;
var
  mKind: TAtlasNoteRemindKind;
begin
  for mKind := Low(TAtlasNoteRemindKind) to High(TAtlasNoteRemindKind) do
  begin
    Assert.AreEqual(Ord(mKind), Ord(TAtlasNoteReminds.KindOf(TAtlasNoteReminds.KindName(mKind))));
  end;
  Assert.AreEqual('merged', TAtlasNoteReminds.KindName(TAtlasNoteRemindKind.Merged));
  Assert.AreEqual(Ord(TAtlasNoteRemindKind.Date), Ord(TAtlasNoteReminds.KindOf(' DATE ')));
  Assert.AreEqual(Ord(TAtlasNoteRemindKind.None), Ord(TAtlasNoteReminds.KindOf('version')));
end;

procedure TAtlasNoteRemindTests.DateIsMetOnAndAfterTheDay;
var
  mRemind: TAtlasNoteRemind;
begin
  mRemind := Remind(TAtlasNoteRemindKind.Date, '2026-12-24');
  Assert.AreEqual(Ord(TAtlasNoteCheck.Waiting),
    Ord(TAtlasNoteReminds.DateCheck(mRemind, EncodeDateTime(2026, 12, 23, 23, 59, 0, 0)).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met),
    Ord(TAtlasNoteReminds.DateCheck(mRemind, EncodeDateTime(2026, 12, 24, 0, 1, 0, 0)).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met),
    Ord(TAtlasNoteReminds.DateCheck(mRemind, EncodeDate(2027, 1, 2)).Check));
end;

procedure TAtlasNoteRemindTests.IssueFollowsTrackerStatus;
begin
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met), Ord(TAtlasNoteReminds.IssueCheck(TAtlasIssueWorkStatus.Resolved).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Waiting), Ord(TAtlasNoteReminds.IssueCheck(TAtlasIssueWorkStatus.Open).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Unknown),
    Ord(TAtlasNoteReminds.IssueCheck(TAtlasIssueWorkStatus.Unknown).Check));
  Assert.AreNotEqual('', TAtlasNoteReminds.IssueCheck(TAtlasIssueWorkStatus.Unknown).Reason);
end;

procedure TAtlasNoteRemindTests.BranchMergedWithGitAndSvn;
begin
  // Git: Abstand zum Hauptbranch; unbekannter Name meldet nicht.
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met), Ord(TAtlasNoteReminds.MergedCheck('f', True, True, 0).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Waiting), Ord(TAtlasNoteReminds.MergedCheck('f', True, True, 3).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Unknown), Ord(TAtlasNoteReminds.MergedCheck('f', True, True, -1).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Unknown), Ord(TAtlasNoteReminds.MergedCheck('f', True, False, -1).Check));
  Assert.Contains(TAtlasNoteReminds.MergedCheck('feature/x', True, False, -1).Reason, 'feature/x');
  // SVN ohne Abstand: gemergt, sobald der Branch fehlt.
  Assert.AreEqual(Ord(TAtlasNoteCheck.Waiting), Ord(TAtlasNoteReminds.MergedCheck('f', False, True, -1).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met), Ord(TAtlasNoteReminds.MergedCheck('f', False, False, -1).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met), Ord(TAtlasNoteReminds.MergedCheck('f', False, True, 0).Check),
    'SVN: alles übernommen');
  Assert.AreEqual('', TAtlasNoteReminds.MergedCheck('f', False, True, 2).Reason, 'SVN: Abstand bekannt');
end;

procedure TAtlasNoteRemindTests.DueWaitsForSnoozeAndNotifiesOnce;
var
  mRemind: TAtlasNoteRemind;
  mNow: TDateTime;
begin
  mNow := EncodeDateTime(2026, 12, 3, 12, 0, 0, 0);
  mRemind := Remind(TAtlasNoteRemindKind.Issue, '#1');
  Assert.IsTrue(TAtlasNoteReminds.Due(mRemind, TAtlasNoteCheck.Met, mNow));
  Assert.IsFalse(TAtlasNoteReminds.Due(mRemind, TAtlasNoteCheck.Waiting, mNow));
  Assert.IsFalse(TAtlasNoteReminds.Due(mRemind, TAtlasNoteCheck.Missing, mNow), 'fehlendes Modul: offen');
  Assert.IsFalse(TAtlasNoteReminds.Due(Remind(TAtlasNoteRemindKind.None, ''), TAtlasNoteCheck.Met, mNow));
  mRemind := TAtlasNoteReminds.Snooze(mRemind, TAtlasNoteReminds.cTomorrowDays, mNow);
  Assert.IsFalse(TAtlasNoteReminds.Due(mRemind, TAtlasNoteCheck.Met, IncHour(mNow, 23)));
  Assert.IsTrue(TAtlasNoteReminds.Due(mRemind, TAtlasNoteCheck.Met, IncHour(mNow, 24)));
  Assert.IsTrue(TAtlasNoteReminds.ShouldNotify(True, 0));
  Assert.IsFalse(TAtlasNoteReminds.ShouldNotify(True, mNow), 'nur einmal');
  Assert.IsFalse(TAtlasNoteReminds.ShouldNotify(False, 0));
end;

procedure TAtlasNoteRemindTests.StateTextNamesReason;
var
  mSaved: TAtlasLanguage;
  mText: string;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mText := TAtlasNoteReminds.StateText(Remind(TAtlasNoteRemindKind.Issue, '#12'),
      TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Missing, 'Tracker off'), False);
    Assert.AreEqual('Waiting: when issue #12 is closed · Tracker off', mText);
    mText := TAtlasNoteReminds.StateText(Remind(TAtlasNoteRemindKind.Date, '2026-12-24'),
      TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, ''), True);
    Assert.AreEqual('Due: on 2026-12-24', mText);
    Assert.AreEqual('', TAtlasNoteReminds.StateText(Remind(TAtlasNoteRemindKind.None, ''),
      TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, ''), True));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

end.
