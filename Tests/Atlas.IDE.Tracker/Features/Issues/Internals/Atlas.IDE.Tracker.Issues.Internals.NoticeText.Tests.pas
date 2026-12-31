unit Atlas.IDE.Tracker.Issues.Internals.NoticeText.Tests;

// Texte der Meldungen zu meinen Issues (#1271): Kennung und was neu ist,
// Zustände von GitHub übersetzt, Sammelmeldung und Fehler mit dem Server, Zitat im Verlauf (#3743), Person am Hinweis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerNoticeTextTests = class
  public
    /// <summary>Abnahme: „ATL-123: neuer Kommentar von …“, „… dir zugewiesen“, „Zustand → …“.</summary>
    [Test]
    procedure GermanTitles;
    [Test]
    procedure EnglishTitles;
    /// <summary>#2461: „ATL-301: Anna hat dich erwähnt“ mit dem Kommentar als Text.</summary>
    [Test]
    procedure Mentions;
    [Test]
    procedure MoreAndErrors;
    /// <summary>#3743: Text im Verlauf: Titel des Issues, bei einem Kommentar dahinter das Zitat, nie zweimal.
    /// </summary>
    [Test]
    procedure HistoryQuotesComment;
    /// <summary>Eine Person hat der Hinweis nur, wenn alle seine Änderungen von ihr stammen.</summary>
    [Test]
    procedure PersonOnlyIfAllFromSame;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.NoticeText,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

function Notice(const AKey: string): TAtlasTrackerNotice;
begin
  Result := Default(TAtlasTrackerNotice);
  Result.Key := AKey;
  Result.CommentAuthors := nil;
end;

{ TAtlasTrackerNoticeTextTests }

procedure TAtlasTrackerNoticeTextTests.GermanTitles;
var
  mSaved: TAtlasLanguage;
  mNotice: TAtlasTrackerNotice;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mNotice := Notice('ATL-123');
    mNotice.Comments := 1;
    mNotice.CommentAuthors := ['Anna Muster'];
    Assert.AreEqual('ATL-123: neuer Kommentar von Anna Muster', TAtlasTrackerNoticeText.Title(mNotice));
    mNotice.Comments := 3;
    mNotice.CommentAuthors := ['Anna Muster', 'Ben'];
    mNotice.State := 'Fertig';
    Assert.AreEqual('ATL-123: 3 neue Kommentare (Anna Muster, Ben) · Zustand → Fertig',
      TAtlasTrackerNoticeText.Title(mNotice));
    mNotice := Notice('ATL-123');
    mNotice.AssignedToMe := True;
    Assert.AreEqual('ATL-123 dir zugewiesen', TAtlasTrackerNoticeText.Title(mNotice));
    mNotice.Comments := 1;
    mNotice.CommentAuthors := ['Ben'];
    Assert.AreEqual('ATL-123 dir zugewiesen · neuer Kommentar von Ben', TAtlasTrackerNoticeText.Title(mNotice));
    mNotice := Notice('#12');
    mNotice.AssignedTo := 'anna';
    mNotice.State := 'closed';
    Assert.AreEqual('#12: zugewiesen an anna · Zustand → geschlossen', TAtlasTrackerNoticeText.Title(mNotice));
    mNotice := Notice('#7');
    mNotice.Other := True;
    Assert.AreEqual('#7 geändert', TAtlasTrackerNoticeText.Title(mNotice));
    Assert.AreEqual('offen', TAtlasTrackerNoticeText.StateText('open'));
    Assert.AreEqual('In Arbeit', TAtlasTrackerNoticeText.StateText('In Arbeit'), 'YouTrack wie vom Server');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerNoticeTextTests.EnglishTitles;
var
  mSaved: TAtlasLanguage;
  mNotice: TAtlasTrackerNotice;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mNotice := Notice('ATL-123');
    mNotice.Comments := 1;
    mNotice.CommentAuthors := ['Anna'];
    Assert.AreEqual('ATL-123: new comment from Anna', TAtlasTrackerNoticeText.Title(mNotice));
    mNotice := Notice('#12');
    mNotice.AssignedToMe := True;
    mNotice.State := 'open';
    Assert.AreEqual('#12 assigned to you · state → open', TAtlasTrackerNoticeText.Title(mNotice));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerNoticeTextTests.Mentions;
var
  mSaved: TAtlasLanguage;
  mNotice: TAtlasTrackerNotice;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mNotice := Notice('ATL-301');
    mNotice.Title := 'Absturz beim Speichern';
    Assert.AreEqual('Absturz beim Speichern', TAtlasTrackerNoticeText.Body(mNotice), 'ohne Erwähnung der Titel');
    mNotice.Mention := True;
    mNotice.LastCommentBy := 'Anna';
    mNotice.LastComment := '@marco kannst du?';
    Assert.AreEqual('ATL-301: Anna hat dich erwähnt', TAtlasTrackerNoticeText.Title(mNotice));
    Assert.AreEqual('„@marco kannst du?“', TAtlasTrackerNoticeText.Body(mNotice));
    mNotice.LastCommentBy := '';
    Assert.AreEqual('ATL-301: du wurdest erwähnt', TAtlasTrackerNoticeText.Title(mNotice));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('ATL-301: you were mentioned', TAtlasTrackerNoticeText.Title(mNotice));
    mNotice.LastCommentBy := 'Anna';
    Assert.AreEqual('ATL-301: Anna mentioned you', TAtlasTrackerNoticeText.Title(mNotice));
    Assert.AreEqual('“@marco kannst du?”', TAtlasTrackerNoticeText.Body(mNotice));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerNoticeTextTests.MoreAndErrors;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('4 weitere Issues geändert', TAtlasTrackerNoticeText.MoreTitle(4));
    Assert.AreEqual('Issue-Meldungen: Token für https://youtrack.firma.local abgelehnt',
      TAtlasTrackerNoticeText.ErrorTitle(TAtlasCiFetchError.Unauthorized, 401, 'https://youtrack.firma.local'));
    Assert.AreEqual('Issue-Meldungen: https://github.com nicht erreichbar',
      TAtlasTrackerNoticeText.ErrorTitle(TAtlasCiFetchError.Timeout, 0, 'https://github.com'));
    Assert.AreEqual('Issue-Meldungen: https://github.com nicht erreichbar',
      TAtlasTrackerNoticeText.ErrorTitle(TAtlasCiFetchError.Network, 0, 'https://github.com'));
    Assert.AreEqual('Issue-Meldungen: unerwartete Antwort von https://github.com',
      TAtlasTrackerNoticeText.ErrorTitle(TAtlasCiFetchError.Invalid, 0, 'https://github.com'));
    Assert.AreEqual('Issue-Meldungen: https://youtrack.firma.local lehnt die Abfrage ab (HTTP 400)',
      TAtlasTrackerNoticeText.ErrorTitle(TAtlasCiFetchError.Invalid, 400, 'https://youtrack.firma.local'));
    Assert.AreEqual('Issue-Meldungen: Antwort von https://youtrack.firma.local nicht lesbar (kein JSON)',
      TAtlasTrackerNoticeText.ErrorTitle(TAtlasCiFetchError.Invalid, 200, 'https://youtrack.firma.local'));
    Assert.AreEqual('Issue-Meldungen: unerwartete Antwort von https://github.com (HTTP 503)',
      TAtlasTrackerNoticeText.ErrorTitle(TAtlasCiFetchError.Server, 503, 'https://github.com'));
    Assert.AreEqual(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyErrorText),
      TAtlasTrackerNoticeText.ErrorText(' '), 'ohne Meldung des Trackers');
    Assert.IsTrue(TAtlasTrackerNoticeText.ErrorText('Abfrage ungültig').StartsWith(
      'Meldung des Trackers: Abfrage ungültig' + sLineBreak), 'Meldung zuerst');
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Issue notifications: https://youtrack.firma.local rejected the query (HTTP 400)',
      TAtlasTrackerNoticeText.ErrorTitle(TAtlasCiFetchError.Invalid, 400, 'https://youtrack.firma.local'));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerNoticeTextTests.HistoryQuotesComment;
var
  mSaved: TAtlasLanguage;
  mNotice: TAtlasTrackerNotice;
  mReopen: TAtlasTrackerReopen;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mReopen := Default(TAtlasTrackerReopen);
    mNotice := Notice('ATL-123');
    mNotice.Title := 'Lesezeichen fehlen';
    Assert.AreEqual('Lesezeichen fehlen', TAtlasTrackerNoticeText.HistoryText(mNotice, mReopen));
    mNotice.LastComment := '  Tritt auch'#13#10'in der 32-Bit-IDE auf. ';
    Assert.AreEqual('Lesezeichen fehlen · „Tritt auch in der 32-Bit-IDE auf.“',
      TAtlasTrackerNoticeText.HistoryText(mNotice, mReopen));
    mReopen.Comment := 'Tritt auch in der 32-Bit-IDE auf.';
    Assert.AreEqual('Lesezeichen fehlen', TAtlasTrackerNoticeText.HistoryText(mNotice, mReopen),
      'der Titel „wieder offen“ zitiert schon');
    mReopen.Comment := '';
    mNotice.Title := '';
    Assert.AreEqual('„Tritt auch in der 32-Bit-IDE auf.“', TAtlasTrackerNoticeText.HistoryText(mNotice, mReopen));
    mNotice.LastComment := StringOfChar(Char('x'), 2000);
    Assert.AreEqual(TAtlasTrackerNoticeText.cMaxQuote + 2,
      Integer(Length(TAtlasTrackerNoticeText.HistoryText(mNotice, mReopen))), 'gekürzt');
    TAtlasStrings.Language := TAtlasLanguage.English;
    mNotice.Title := 'Bookmarks missing';
    mNotice.LastComment := 'Same here';
    Assert.AreEqual('Bookmarks missing · “Same here”', TAtlasTrackerNoticeText.HistoryText(mNotice, mReopen));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerNoticeTextTests.PersonOnlyIfAllFromSame;
var
  mNotice: TAtlasTrackerNotice;
  mAnna: TAtlasTrackerUser;
begin
  mAnna := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  mAnna.Avatar := 'https://firma.example/hub/anna';
  mNotice := Notice('ATL-1');
  Assert.AreEqual('', TAtlasTrackerNoticeText.Person(mNotice).Login, 'ohne Änderung');
  mNotice.Authors := TArray<TAtlasTrackerUser>.Create(mAnna);
  Assert.AreEqual('anna', TAtlasTrackerNoticeText.Person(mNotice).Login);
  Assert.AreEqual('Anna Berger', TAtlasTrackerNoticeText.Person(mNotice).Name);
  Assert.AreEqual(mAnna.Avatar, TAtlasTrackerNoticeText.Person(mNotice).Avatar);
  mNotice.Authors := TArray<TAtlasTrackerUser>.Create(mAnna, TAtlasTrackerUser.Create('ben', ''));
  Assert.AreEqual('', TAtlasTrackerNoticeText.Person(mNotice).Login, 'zwei Personen');
  mNotice.Authors := TArray<TAtlasTrackerUser>.Create(mAnna, TAtlasTrackerUser.Create('', ''));
  Assert.AreEqual('', TAtlasTrackerNoticeText.Person(mNotice).Login, 'eine unbekannte dabei');
  mNotice.Authors := TArray<TAtlasTrackerUser>.Create(TAtlasTrackerUser.Create('', 'Anna'));
  Assert.AreEqual('', TAtlasTrackerNoticeText.Person(mNotice).Name, 'ohne Anmeldenamen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerNoticeTextTests);

end.
