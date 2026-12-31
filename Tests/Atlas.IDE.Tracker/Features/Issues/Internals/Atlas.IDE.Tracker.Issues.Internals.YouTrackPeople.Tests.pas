/// <summary>Tests für Personen aus Antworten von YouTrack (#2455): Name, Bild und Zuständiger, dazu die
/// eigene Anmeldung.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackPeople.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Personen mit geprüfter Bildadresse an allen Stellen, die der Anbieter liest.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackPeopleTests = class
  public
    /// <summary>Anmeldename, voller Name und Bild beim eingetragenen Server; ein fremdes Bild fällt weg.</summary>
    [Test]
    procedure UserWithPicture;
    /// <summary>Ohne Person bzw. ohne Angaben bleibt alles leer.</summary>
    [Test]
    procedure MissingUser;
    /// <summary>Zuständig ist die erste Person des ersten gefüllten Felds dafür.</summary>
    [Test]
    procedure AssigneeOfIssue;
    /// <summary>Ein gefülltes Feld ohne Benutzer gibt keine Person, auch wenn ein zweites eine hätte.</summary>
    [Test]
    procedure AssigneeWithoutUser;
    /// <summary>Eigener Anmeldename; '' bei Ablehnung, ungültiger Antwort, ohne Server und ohne Zeit.</summary>
    [Test]
    procedure OwnLogin;
    /// <summary>Jede Abfrage mit Personen fragt nach dem Bild.</summary>
    [Test]
    procedure PictureIsRequested;
    /// <summary>Einzelheiten: Zuständiger und Urheber der Kommentare.</summary>
    [Test]
    procedure PeopleOfDetails;
    /// <summary>Liste: erster Zuständiger.</summary>
    [Test]
    procedure PeopleOfList;
    /// <summary>Personensuche.</summary>
    [Test]
    procedure PeopleOfSearch;
    /// <summary>Urheber einer Änderung.</summary>
    [Test]
    procedure PeopleOfChanges;
    /// <summary>Erwähnungen in allen Issues (#2461).</summary>
    [Test]
    procedure PeopleOfMentions;
    /// <summary>Urheber im Verlauf.</summary>
    [Test]
    procedure PeopleOfHistory;
    /// <summary>Zuständiger einer Karte des Boards.</summary>
    [Test]
    procedure PeopleOfBoard;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackBoards,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackHistory,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackMentions,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackPeople,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Server von YouTrackTarget.</summary>
  cServer = 'https://beispiel.youtrack.cloud';
  /// <summary>Bild von anna, wie YouTrack es nennt.</summary>
  cAnnaPath = '/hub/api/rest/avatar/a1?s=48';
  /// <summary>Person anna mit Bild.</summary>
  cAnna = '{"login":"anna","fullName":"Anna Berger","avatarUrl":"' + cAnnaPath + '"}';
  /// <summary>Person ben mit einem Bild auf einem fremden Rechner.</summary>
  cBen = '{"login":"ben","fullName":"Ben Kurz","avatarUrl":"https://bilder.example.com/ben.png"}';

/// <summary>Person als „Login/Name/Bild“.</summary>
function UserText(const AUser: TAtlasTrackerUser): string;
begin
  Result := AUser.Login + '/' + AUser.Name + '/' + AUser.Avatar;
end;

/// <summary>Person aus dem Objekt AJson bei cServer.</summary>
function UserFrom(const AJson: string): string;
var
  mObject: TJSONObject;
begin
  mObject := TJsonRead.ParseObject(AJson);
  try
    Result := UserText(TAtlasYouTrackPeople.UserOf(mObject, cServer));
  finally
    mObject.Free;
  end;
end;

/// <summary>Zuständiger eines Issues mit den Feldern AFields (Inhalt der Liste customFields).</summary>
function AssigneeFrom(const AFields: string): string;
var
  mObject: TJSONObject;
begin
  mObject := TJsonRead.ParseObject('{"customFields":[' + AFields + ']}');
  try
    Result := UserText(TAtlasYouTrackPeople.AssigneeOf(mObject, cServer));
  finally
    mObject.Free;
  end;
end;

/// <summary>Eigener Anmeldename bei ATarget, wenn der Server mit AStatus und AText antwortet.</summary>
function LoginFrom(const ATarget: TAtlasTrackerTarget; AStatus: Integer; const AText: string;
  ATimeoutMs: Integer): string;
var
  mTransport: IAtlasCiTransport;
begin
  mTransport := TFixedTransport.Create(AStatus, AText);
  Result := TAtlasYouTrackApi.OwnLogin(TAtlasTrackerCall.Create(ATarget, mTransport, ATimeoutMs));
end;

{ TAtlasYouTrackPeopleTests }

procedure TAtlasYouTrackPeopleTests.UserWithPicture;
begin
  Assert.AreEqual('anna/Anna Berger/' + cServer + cAnnaPath, UserFrom(cAnna));
  Assert.AreEqual('ben/Ben Kurz/', UserFrom(cBen), 'fremder Rechner');
  Assert.AreEqual('carl//', UserFrom('{"login":" carl ","fullName":null,"avatarUrl":null}'));
end;

procedure TAtlasYouTrackPeopleTests.MissingUser;
begin
  Assert.AreEqual('//', UserText(TAtlasYouTrackPeople.UserOf(nil, cServer)));
  Assert.AreEqual('//', UserFrom('{}'));
end;

procedure TAtlasYouTrackPeopleTests.AssigneeOfIssue;
const
  cAnnaText = 'anna/Anna Berger/' + cServer + cAnnaPath;
begin
  Assert.AreEqual(cAnnaText, AssigneeFrom('{"name":"Assignee","value":' + cAnna + '}'));
  Assert.AreEqual(cAnnaText, AssigneeFrom('{"name":"Prüfer","value":' + cBen + '},{"name":"Zuständig","value":null},' +
    '{"name":"Bearbeiter","value":[' + cAnna + ',' + cBen + ']},{"name":"Assignee","value":' + cBen + '}'));
  Assert.AreEqual('//', AssigneeFrom('{"name":"Assignee","value":null},{"name":"Prüfer","value":' + cAnna + '}'));
  Assert.AreEqual('//', AssigneeFrom('{"name":"Assignee","value":[]}'));
  Assert.AreEqual('//', AssigneeFrom(''));
end;

procedure TAtlasYouTrackPeopleTests.AssigneeWithoutUser;
begin
  Assert.AreEqual('//', AssigneeFrom('{"name":"Bearbeiter","value":{"name":"Team A"}},{"name":"Assignee","value":' +
    cAnna + '}'), 'Assignee nennt „Team A“, die Person passt dazu nicht');
end;

procedure TAtlasYouTrackPeopleTests.OwnLogin;
begin
  Assert.AreEqual('marco', LoginFrom(YouTrackTarget, 200, Fixture('YouTrack', 'users-me.json'), 1000));
  Assert.AreEqual('', LoginFrom(YouTrackTarget, 401, Fixture('YouTrack', 'users-me-401.json'), 1000));
  Assert.AreEqual('', LoginFrom(YouTrackTarget, 200, '<html>', 1000));
  Assert.AreEqual('', LoginFrom(YouTrackTarget, 200, '["marco"]', 1000));
  Assert.AreEqual('', LoginFrom(YouTrackTarget, 200, Fixture('YouTrack', 'users-me.json'), 0), 'Zeit verbraucht');
  Assert.AreEqual('', LoginFrom(TAtlasTrackerTarget.Create('youtrack', '', 'ATL', ''), 200,
    Fixture('YouTrack', 'users-me.json'), 1000), 'ohne Server');
  Assert.AreEqual(cServer + '/api/users/me?fields=login', TAtlasYouTrackApi.MeUrl(YouTrackTarget));
end;

procedure TAtlasYouTrackPeopleTests.PictureIsRequested;
var
  mValue, mAuthor: string;
begin
  mValue := TTextUris.PercentEncode('value(name,presentation,login,fullName,avatarUrl)');
  mAuthor := TTextUris.PercentEncode('author(login,fullName,avatarUrl)');
  Assert.IsTrue(TAtlasYouTrackApi.IssuesUrl(YouTrackTarget, 20).Contains(mValue), 'Liste');
  // Die Einzelheiten fragen zusätzlich den Text der Textfelder ab (#3640).
  Assert.IsTrue(TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL-7', False).Contains(
    TTextUris.PercentEncode('value(text,name,presentation,login,fullName,avatarUrl)')), 'Einzelheiten');
  Assert.IsTrue(TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL-7', True).Contains(mAuthor), 'Kommentare');
  Assert.IsTrue(TAtlasYouTrackApi.UsersUrl(YouTrackTarget, 'an', 8).Contains('avatarUrl'), 'Personensuche');
  Assert.IsTrue(TAtlasYouTrackApi.ActivitiesUrl(YouTrackTarget, 'ATL-7', 0).Contains(mAuthor), 'Änderungen');
  Assert.IsTrue(TAtlasYouTrackHistory.PageUrl(YouTrackTarget, 'ATL-7', '').Contains(mAuthor), 'Verlauf');
  Assert.IsTrue(TAtlasYouTrackBoards.SprintUrl(YouTrackTarget, '108-1', '').Contains('avatarUrl'), 'Board');
end;

procedure TAtlasYouTrackPeopleTests.PeopleOfDetails;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(Fixture('YouTrack', 'issue-reactions.json'), YouTrackTarget, True,
    mDetails));
  Assert.AreEqual('Anna Berger, Ben Kurz', mDetails.Assignee);
  Assert.AreEqual('anna/Anna Berger/' + cServer + cAnnaPath, UserText(mDetails.AssigneeUser));
  Assert.AreEqual('anna', mDetails.Issue.AssigneeUser.Login);
  Assert.AreEqual('Anna Berger', mDetails.Comments[0].Author);
  Assert.AreEqual('anna/Anna Berger/' + cServer + cAnnaPath, UserText(mDetails.Comments[0].User));
  Assert.AreEqual('ben/Ben Kurz/', UserText(mDetails.Comments[1].User), 'Bild auf fremdem Rechner');
  Assert.AreEqual('//', UserText(mDetails.Comments[2].User), 'ohne Urheber');
end;

procedure TAtlasYouTrackPeopleTests.PeopleOfList;
var
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseIssues('[{"idReadable":"ATL-1","customFields":[{"name":"Assignee","value":' +
    cAnna + '}]},{"idReadable":"ATL-2"}]', cServer, 20, mIssues));
  Assert.AreEqual('anna/Anna Berger/' + cServer + cAnnaPath, UserText(mIssues[0].AssigneeUser));
  Assert.AreEqual('//', UserText(mIssues[1].AssigneeUser));
end;

procedure TAtlasYouTrackPeopleTests.PeopleOfSearch;
var
  mUsers: TArray<TAtlasTrackerUser>;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseUserList('[' + cAnna + ',' + cBen + ']', cServer, mUsers));
  Assert.AreEqual('anna/Anna Berger/' + cServer + cAnnaPath, UserText(mUsers[0]));
  Assert.AreEqual('ben/Ben Kurz/', UserText(mUsers[1]));
end;

procedure TAtlasYouTrackPeopleTests.PeopleOfChanges;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseActivities('[{"timestamp":1767225600000,"author":' + cAnna +
    ',"category":{"id":"CommentsCategory"},"added":[{"text":"Bitte prüfen"}]}]', cServer, TAtlasTrackerChange.Create(
    'ATL-1', TAtlasTrackerChangeKind.Other, '', 0), TAtlasTrackerPoll.Create(0, '', [TAtlasTrackerNotifyPart.Assigned]),
    mChanges));
  Assert.AreEqual('anna|Anna Berger|' + cServer + cAnnaPath, mChanges[0].Author + '|' + mChanges[0].AuthorName + '|' +
    mChanges[0].AuthorAvatar);
end;

procedure TAtlasYouTrackPeopleTests.PeopleOfMentions;
var
  mPages: TAtlasYouTrackMentionPages;
begin
  mPages := Default(TAtlasYouTrackMentionPages);
  Assert.IsTrue(mPages.Add('[{"timestamp":1767225600000,"author":' + cAnna + ',"category":{"id":"CommentsCategory"},' +
    '"added":[{"text":"@marco bitte"}],"target":{"idReadable":"WEB-7"}}]', cServer, TAtlasTrackerPoll.Create(0, 'marco',
    [TAtlasTrackerNotifyPart.Mentioned])));
  Assert.AreEqual(1, Integer(Length(mPages.Changes)));
  Assert.AreEqual('anna|Anna Berger|' + cServer + cAnnaPath, mPages.Changes[0].Author + '|' +
    mPages.Changes[0].AuthorName + '|' + mPages.Changes[0].AuthorAvatar);
end;

procedure TAtlasYouTrackPeopleTests.PeopleOfHistory;
var
  mPage: TAtlasIssueActivityPage;
begin
  Assert.IsTrue(TAtlasYouTrackHistory.ParsePage('{"activities":[{"timestamp":1767225600000,"author":' + cAnna +
    ',"category":{"id":"SummaryCategory"},"added":"Neu","removed":"Alt"}]}', cServer, mPage));
  Assert.AreEqual('anna/Anna Berger/' + cServer + cAnnaPath, UserText(mPage.Items[0].Author));
end;

procedure TAtlasYouTrackPeopleTests.PeopleOfBoard;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  mSnapshot.Field := 'State';
  Assert.IsTrue(TAtlasYouTrackBoards.ParseSprint('{"id":"109-1","name":"S1","issues":[{"idReadable":"ATL-1",' +
    '"customFields":[{"name":"Assignee","value":' + cAnna + '}]},{"idReadable":"ATL-2","customFields":[' +
    '{"name":"Assignee","value":' + cBen + '}]}]}', YouTrackTarget, mSnapshot));
  Assert.AreEqual(cServer + cAnnaPath, mSnapshot.Cards[0].Avatar);
  Assert.AreEqual('', mSnapshot.Cards[1].Avatar);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackPeopleTests);

end.
