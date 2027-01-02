unit Atlas.IDE.Tracker.Issues.Internals.IssueCache.Tests;

// Zwischenspeicher der Issue-Vorschau (#1264): Rundreise über JSON (ohne
// signierte Adressen), Ablage je Tracker und Kennung, Ablauf nach
// MaxAgeDays, Aufräumen alter Dateien, Grenze im Speicher (zuletzt benutzt
// bleibt) und reiner Speicherbetrieb ohne Ordner. Dazu Personen mit Bild
// (#2455), Stimmen und Reaktionen (#2457).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerIssueCacheTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure JsonRoundTripDropsSignedQuery;
    /// <summary>Zuständiger und Urheber mit Bildadresse, Stimmen und Reaktionen überstehen Schreiben und Lesen.
    /// </summary>
    [Test]
    procedure JsonRoundTripKeepsPeopleVotesAndReactions;
    /// <summary>Ohne Stimmen und Personen bleiben die Felder leer statt „0 Stimmen, bekannt“.</summary>
    [Test]
    procedure JsonRoundTripWithoutPeopleAndVotes;
    [Test]
    procedure FromJsonRejectsBrokenAndOtherVersions;
    [Test]
    procedure FileNamesPerTrackerAndKey;
    [Test]
    procedure DiskEntryExpiresAfterMaxAge;
    [Test]
    procedure PruneDeletesOldFiles;
    [Test]
    procedure MemoryKeepsRecentlyUsed;
    [Test]
    procedure WorksWithoutFolder;
    /// <summary>Der Stern (#2435) übersteht das Speichern, auch „unbekannt“.</summary>
    [Test]
    procedure KeepsStar;
    /// <summary>Selbst geändert (Checkliste) gilt der Stand als neu, der Stern aber weiter ab seiner Abfrage; auch nach
    /// dem Weg durch die Datei und nach einer zweiten Änderung.</summary>
    [Test]
    procedure EditKeepsAgeOfStar;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cNow = 46323.5;

function Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud', 'ATL', '');
end;

function Sample(const AKey: string; AFetched: TDateTime): TAtlasTrackerDetails;
var
  mComment: TAtlasTrackerComment;
  mAttachment: TAtlasTrackerAttachment;
  mLink: TAtlasTrackerLink;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Key := AKey;
  Result.Number := 123;
  Result.Title := 'Tracker im Plugin';
  Result.Page := 'https://beispiel.youtrack.cloud/issue/' + AKey;
  Result.State := 'In Progress';
  Result.Priority := 'Major';
  Result.Kind := 'Feature';
  Result.Assignee := 'Marco B.';
  Result.Author := 'anna';
  Result.Sprint := 'Sprint 42';
  Result.Labels := TArray<string>.Create('plugin', 'ui');
  Result.Created := cNow - 2;
  Result.Updated := cNow - 1;
  Result.Description := 'Zeile 1'#10'**fett** "Zitat"';
  Result.TextFields := TArray<TAtlasTrackerTextField>.Create(
    TAtlasTrackerTextField.Create('Akzeptanzkriterien', '- [x] a'#10'- [ ] b'),
    TAtlasTrackerTextField.Create('Notiz', ''));
  Result.CommentsLoaded := True;
  mComment := Default(TAtlasTrackerComment);
  mComment.Author := 'kollege';
  mComment.Created := cNow - 0.5;
  mComment.Text := 'Kommentar';
  mComment.Visibility.Limited := True;
  mComment.Visibility.Groups := [TAtlasCommentGroup.Create('3-2', 'Nur Entwicklung')];
  mComment.Visibility.Users := TArray<string>.Create('anna');
  Result.Comments := [mComment];
  mComment := Default(TAtlasTrackerComment);
  mComment.Text := 'für alle';
  Result.Comments := Result.Comments + [mComment];
  mAttachment := Default(TAtlasTrackerAttachment);
  mAttachment.Name := 'skizze.png';
  mAttachment.Size := 2048;
  mAttachment.Url := 'https://beispiel.youtrack.cloud/api/files/1-2?sign=geheim';
  mAttachment.MimeType := 'image/png';
  Result.Attachments := [mAttachment];
  mLink := Default(TAtlasTrackerLink);
  mLink.Key := 'ATL-100';
  mLink.Title := 'Einstellungen';
  mLink.Relation := 'depends on';
  mLink.Local := True;
  mLink.Kind := TAtlasTrackerLinkKind.DependsOn;
  mLink.StateKnown := True;
  mLink.State := 'In Progress';
  Result.Links := [mLink];
  Result.Fetched := AFetched;
end;

{ TAtlasTrackerIssueCacheTests }

procedure TAtlasTrackerIssueCacheTests.Setup;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasIssueCache-' + TGUID.NewGuid.ToString);
end;

procedure TAtlasTrackerIssueCacheTests.TearDown;
begin
  TTrackerTestEnvironment.Uninstall;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TAtlasTrackerIssueCacheTests.JsonRoundTripDropsSignedQuery;
var
  mJson: string;
  mDetails: TAtlasTrackerDetails;
begin
  mJson := TAtlasTrackerIssueCache.ToJson(Sample('ATL-123', cNow));
  Assert.IsFalse(mJson.Contains('geheim'), 'keine Signatur auf der Platte');
  Assert.IsTrue(TAtlasTrackerIssueCache.FromJson(mJson, mDetails));
  Assert.AreEqual('ATL-123', mDetails.Key);
  Assert.AreEqual(Integer(123), mDetails.Number);
  Assert.AreEqual('Marco B.', mDetails.Assignee);
  Assert.AreEqual('anna', mDetails.Author);
  Assert.AreEqual(Integer(2), Integer(Length(mDetails.Labels)));
  Assert.AreEqual('Zeile 1'#10'**fett** "Zitat"', mDetails.Description);
  Assert.AreEqual(Integer(2), Integer(Length(mDetails.TextFields)), 'Textfelder (#3640)');
  Assert.AreEqual('Akzeptanzkriterien', mDetails.TextFields[0].Name);
  Assert.AreEqual('- [x] a'#10'- [ ] b', mDetails.TextFields[0].Text);
  Assert.IsTrue(mDetails.CommentsLoaded);
  Assert.AreEqual(Integer(2), Integer(Length(mDetails.Comments)));
  Assert.AreEqual('kollege', mDetails.Comments[0].Author);
  // Sichtbarkeit (#2436): Das Schloss steht auch am gemerkten Stand.
  Assert.AreEqual('Nur Entwicklung, anna', mDetails.Comments[0].Visibility.Names);
  Assert.AreEqual('3-2', mDetails.Comments[0].Visibility.Groups[0].Id);
  Assert.IsFalse(mDetails.Comments[1].Visibility.Limited);
  Assert.AreEqual('https://beispiel.youtrack.cloud/api/files/1-2', mDetails.Attachments[0].Url);
  Assert.AreEqual<Int64>(2048, mDetails.Attachments[0].Size);
  Assert.AreEqual('depends on', mDetails.Links[0].Relation);
  Assert.IsTrue(mDetails.Links[0].Local);
  // Art und Zustand der Verknüpfung (#1279).
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.DependsOn, mDetails.Links[0].Kind);
  Assert.IsTrue(mDetails.Links[0].StateKnown);
  Assert.AreEqual('In Progress', mDetails.Links[0].State);
  Assert.IsFalse(mDetails.Links[0].Resolved);
  Assert.IsTrue(mDetails.Links[0].Blocking);
  Assert.IsTrue(SecondsBetween(cNow, mDetails.Fetched) < 1);
  Assert.IsTrue(SecondsBetween(cNow - 2, mDetails.Created) < 1);
end;

/// <summary>Kommentar mit ID, Urheber samt Bild und zwei Reaktionen.</summary>
function ReactedComment: TAtlasTrackerComment;
var
  mThumb, mParrot: TAtlasTrackerReaction;
begin
  Result := Default(TAtlasTrackerComment);
  Result.Id := '4-17';
  Result.Author := 'Anna Berger';
  Result.User := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  Result.User.Avatar := 'https://beispiel.youtrack.cloud/hub/api/rest/avatar/1-2?s=48';
  Result.Text := 'Passt.';
  mThumb := Default(TAtlasTrackerReaction);
  mThumb.Name := 'thumbs-up';
  mThumb.Count := 3;
  mThumb.Own := True;
  mThumb.OwnId := '27-5';
  mThumb.OwnName := 'Carla';
  mThumb.People := TArray<string>.Create('Ben', 'Carla');
  mParrot := Default(TAtlasTrackerReaction);
  mParrot.Name := 'party-parrot';
  mParrot.Count := 1;
  Result.Reactions := [mThumb, mParrot];
end;

procedure TAtlasTrackerIssueCacheTests.JsonRoundTripKeepsPeopleVotesAndReactions;
var
  mSource, mDetails: TAtlasTrackerDetails;
  mReactions: TArray<TAtlasTrackerReaction>;
begin
  mSource := Sample('ATL-123', cNow);
  mSource.AssigneeUser := TAtlasTrackerUser.Create('marco', 'Marco B.');
  mSource.AssigneeUser.Avatar := 'https://beispiel.youtrack.cloud/hub/api/rest/avatar/9?s=48';
  mSource.Votes.Known := True;
  mSource.Votes.Count := 7;
  mSource.Votes.Own := True;
  mSource.Votes.Mine := True;
  mSource.Votes.OnDuplicate := True;
  mSource.Comments := [ReactedComment];
  Assert.IsTrue(TAtlasTrackerIssueCache.FromJson(TAtlasTrackerIssueCache.ToJson(mSource), mDetails));
  Assert.AreEqual('marco', mDetails.AssigneeUser.Login);
  Assert.AreEqual('Marco B.', mDetails.AssigneeUser.Name);
  Assert.AreEqual('https://beispiel.youtrack.cloud/hub/api/rest/avatar/9?s=48', mDetails.AssigneeUser.Avatar,
    'Bildadresse ungekürzt');
  Assert.IsTrue(mDetails.Votes.Known);
  Assert.AreEqual(7, mDetails.Votes.Count);
  Assert.IsTrue(mDetails.Votes.Own);
  Assert.IsTrue(mDetails.Votes.Mine);
  Assert.IsTrue(mDetails.Votes.OnDuplicate);
  Assert.AreEqual('4-17', mDetails.Comments[0].Id);
  Assert.AreEqual('anna', mDetails.Comments[0].User.Login);
  Assert.AreEqual('https://beispiel.youtrack.cloud/hub/api/rest/avatar/1-2?s=48', mDetails.Comments[0].User.Avatar);
  mReactions := mDetails.Comments[0].Reactions;
  Assert.AreEqual(2, Integer(Length(mReactions)));
  Assert.AreEqual('thumbs-up', mReactions[0].Name);
  Assert.AreEqual(3, mReactions[0].Count);
  Assert.IsTrue(mReactions[0].Own);
  Assert.AreEqual('27-5', mReactions[0].OwnId);
  Assert.AreEqual('Carla', mReactions[0].OwnName);
  Assert.AreEqual('Ben,Carla', string.Join(',', mReactions[0].People));
  Assert.AreEqual('party-parrot', mReactions[1].Name);
  Assert.IsFalse(mReactions[1].Own);
end;

procedure TAtlasTrackerIssueCacheTests.JsonRoundTripWithoutPeopleAndVotes;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasTrackerIssueCache.FromJson(TAtlasTrackerIssueCache.ToJson(Sample('ATL-123', cNow)), mDetails));
  Assert.AreEqual('', mDetails.AssigneeUser.Login);
  Assert.IsFalse(mDetails.Votes.Known);
  Assert.AreEqual('', mDetails.Comments[0].Id);
  Assert.AreEqual('', mDetails.Comments[0].User.Login);
  Assert.AreEqual(0, Integer(Length(mDetails.Comments[0].Reactions)));
end;

procedure TAtlasTrackerIssueCacheTests.FromJsonRejectsBrokenAndOtherVersions;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsFalse(TAtlasTrackerIssueCache.FromJson('{kaputt', mDetails));
  Assert.IsFalse(TAtlasTrackerIssueCache.FromJson('[]', mDetails));
  Assert.IsFalse(TAtlasTrackerIssueCache.FromJson('{"version": 99, "key": "ATL-1"}', mDetails));
  Assert.IsFalse(TAtlasTrackerIssueCache.FromJson('{"version": 4, "key": ""}', mDetails));
  Assert.IsTrue(TAtlasTrackerIssueCache.FromJson('{"version": 4, "key": "ATL-1"}', mDetails));
  // Version 3 kennt die Sichtbarkeit (#2436) oder die Reaktionen (#2457) der Kommentare nicht, Version 2 beide nicht.
  Assert.IsFalse(TAtlasTrackerIssueCache.FromJson('{"version": 3, "key": "ATL-1"}', mDetails));
  Assert.IsFalse(TAtlasTrackerIssueCache.FromJson('{"version": 2, "key": "ATL-1"}', mDetails));
  // Version 1 kennt die Art der Verknüpfungen nicht (#1279): gilt als fehlend und wird neu geladen.
  Assert.IsFalse(TAtlasTrackerIssueCache.FromJson('{"version": 1, "key": "ATL-1"}', mDetails));
end;

procedure TAtlasTrackerIssueCacheTests.FileNamesPerTrackerAndKey;
var
  mCache: TAtlasTrackerIssueCache;
  mOther: TAtlasTrackerTarget;
begin
  Assert.AreEqual('ATL-12', TAtlasTrackerIssueCache.SafeName('ATL-12'));
  Assert.AreEqual('753', TAtlasTrackerIssueCache.SafeName('#753'));
  Assert.AreEqual('etcpasswd', TAtlasTrackerIssueCache.SafeName('../etc/passwd'));
  Assert.AreEqual(Integer(8), Integer(Length(TAtlasTrackerIssueCache.TrackerId(Target))));
  mOther := TAtlasTrackerTarget.Create('youtrack', 'https://andere.youtrack.cloud', 'ATL', '');
  Assert.AreNotEqual(TAtlasTrackerIssueCache.TrackerId(Target), TAtlasTrackerIssueCache.TrackerId(mOther));
  mCache := TAtlasTrackerIssueCache.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    mCache.Put(Target, Sample('ATL-123', cNow));
    Assert.IsTrue(TFile.Exists(TPath.Combine(TPath.Combine(FFolder, TAtlasTrackerIssueCache.TrackerId(Target)),
      'ATL-123.json')));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasTrackerIssueCacheTests.DiskEntryExpiresAfterMaxAge;
var
  mCache: TAtlasTrackerIssueCache;
  mDetails: TAtlasTrackerDetails;
begin
  mCache := TAtlasTrackerIssueCache.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    mCache.Put(Target, Sample('ATL-123', cNow));
  finally
    mCache.Free;
  end;
  // Neue Sitzung: nur von der Platte.
  mCache := TAtlasTrackerIssueCache.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    Assert.IsTrue(mCache.Get(Target, 'ATL-123', cNow + TAtlasTrackerIssueCache.cMaxAgeDays - 0.1, mDetails));
    Assert.AreEqual('Tracker im Plugin', mDetails.Title);
  finally
    mCache.Free;
  end;
  mCache := TAtlasTrackerIssueCache.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    Assert.IsFalse(mCache.Get(Target, 'ATL-123', cNow + TAtlasTrackerIssueCache.cMaxAgeDays + 0.1, mDetails));
    Assert.AreEqual('', mDetails.Key);
    Assert.IsFalse(mCache.Get(Target, 'ATL-999', cNow, mDetails), 'unbekannt');
  finally
    mCache.Free;
  end;
end;

procedure TAtlasTrackerIssueCacheTests.PruneDeletesOldFiles;
var
  mCache: TAtlasTrackerIssueCache;
  mFolder: string;
begin
  mCache := TAtlasTrackerIssueCache.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    mCache.Put(Target, Sample('ATL-1', cNow - TAtlasTrackerIssueCache.cMaxAgeDays - 1));
    mCache.Put(Target, Sample('ATL-2', cNow));
    mFolder := TPath.Combine(FFolder, TAtlasTrackerIssueCache.TrackerId(Target));
    TFile.WriteAllText(TPath.Combine(mFolder, 'kaputt.json'), '{');
    mCache.Prune(cNow);
    Assert.IsFalse(TFile.Exists(TPath.Combine(mFolder, 'ATL-1.json')), 'alt');
    Assert.IsFalse(TFile.Exists(TPath.Combine(mFolder, 'kaputt.json')), 'kaputt');
    Assert.IsTrue(TFile.Exists(TPath.Combine(mFolder, 'ATL-2.json')), 'frisch');
    mCache.Prune(cNow + TAtlasTrackerIssueCache.cMaxAgeDays + 1);
    Assert.IsFalse(TDirectory.Exists(mFolder), 'leerer Ordner entfällt');
  finally
    mCache.Free;
  end;
end;

procedure TAtlasTrackerIssueCacheTests.MemoryKeepsRecentlyUsed;
var
  mCache: TAtlasTrackerIssueCache;
  mIndex: Integer;
  mDetails: TAtlasTrackerDetails;
begin
  mCache := TAtlasTrackerIssueCache.Create('', TTrackerTestEnvironment.Files);
  try
    for mIndex := 1 to TAtlasTrackerIssueCache.cMaxMemory do
    begin
      mCache.Put(Target, Sample('ATL-' + IntToStr(mIndex), cNow));
    end;
    // ATL-1 benutzen: danach fällt ATL-2 als ältestes heraus.
    Assert.IsTrue(mCache.Get(Target, 'ATL-1', cNow, mDetails));
    mCache.Put(Target, Sample('ATL-999', cNow));
    Assert.AreEqual(Integer(TAtlasTrackerIssueCache.cMaxMemory), mCache.Count);
    Assert.IsTrue(mCache.Get(Target, 'ATL-1', cNow, mDetails));
    Assert.IsFalse(mCache.Get(Target, 'ATL-2', cNow, mDetails));
    Assert.IsTrue(mCache.Get(Target, 'atl-999', cNow, mDetails), 'Kennung ohne Groß-/Kleinschreibung');
  finally
    mCache.Free;
  end;
end;

procedure TAtlasTrackerIssueCacheTests.WorksWithoutFolder;
var
  mCache: TAtlasTrackerIssueCache;
  mDetails: TAtlasTrackerDetails;
begin
  mCache := TAtlasTrackerIssueCache.Create('', TTrackerTestEnvironment.Files);
  try
    mCache.Put(Target, Sample('ATL-5', cNow));
    mCache.Put(Target, Sample('', cNow));
    Assert.AreEqual(Integer(1), mCache.Count, 'ohne Kennung nicht gemerkt');
    Assert.IsTrue(mCache.Get(Target, 'ATL-5', cNow + 30, mDetails), 'im Speicher ohne Ablauf');
    mCache.Prune(cNow);
  finally
    mCache.Free;
  end;
  Assert.IsFalse(TDirectory.Exists(FFolder));
end;

procedure TAtlasTrackerIssueCacheTests.EditKeepsAgeOfStar;
var
  mDetails, mRead: TAtlasTrackerDetails;
begin
  mDetails := Sample('ATL-1', cNow - 2);
  Assert.AreEqual(Double(cNow - 2), Double(mDetails.StarFetched), 1E-7, 'Stern und Stand aus einer Abfrage');
  mDetails.Edited(cNow - 1);
  mDetails.Edited(cNow);
  Assert.AreEqual(Double(cNow), Double(mDetails.Fetched), 1E-7);
  Assert.AreEqual(Double(cNow - 2), Double(mDetails.StarFetched), 1E-7);

  Assert.IsTrue(TAtlasTrackerIssueCache.FromJson(TAtlasTrackerIssueCache.ToJson(mDetails), mRead));
  Assert.AreEqual(Double(cNow - 2), Double(mRead.StarFetched), 1E-5);
  Assert.IsTrue(TAtlasTrackerIssueCache.FromJson(TAtlasTrackerIssueCache.ToJson(Sample('ATL-1', cNow)), mRead));
  Assert.AreEqual(Double(mRead.Fetched), Double(mRead.StarFetched), 'ohne eigene Änderung');
end;

procedure TAtlasTrackerIssueCacheTests.KeepsStar;
var
  mStar: TAtlasTrackerStar;
  mSource, mDetails: TAtlasTrackerDetails;
begin
  for mStar := Low(TAtlasTrackerStar) to High(TAtlasTrackerStar) do
  begin
    mSource := Sample('ATL-123', cNow);
    mSource.Star := mStar;
    Assert.IsTrue(TAtlasTrackerIssueCache.FromJson(TAtlasTrackerIssueCache.ToJson(mSource), mDetails));
    Assert.AreEqual<TAtlasTrackerStar>(mStar, mDetails.Star);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerIssueCacheTests);

end.
