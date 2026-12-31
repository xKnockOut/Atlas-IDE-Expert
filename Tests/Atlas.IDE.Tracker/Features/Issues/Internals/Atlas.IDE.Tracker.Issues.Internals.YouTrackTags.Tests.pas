/// <summary>Tests zu den Tags bei YouTrack (#3803) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackTags.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lesen, Setzen, Entfernen, Suchtext.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackTagsTests = class
  public
    /// <summary>Kennung, Name und Farben aus dem Feld „tags“ eines Issues.</summary>
    [Test]
    procedure TagsOfAnIssue;
    /// <summary>Auswahl mit Besitzer; ohne Besitzer und ohne Farben geht es auch.</summary>
    [Test]
    procedure ChoicesComeWithTheirOwner;
    /// <summary>Eigene Tags sind markiert; ohne Anmeldenamen gehört keines dem Benutzer.</summary>
    [Test]
    procedure OwnTagsAreMarked;
    /// <summary>Mehr Tags als eine Seite fasst: Die nächste wird geholt.</summary>
    [Test]
    procedure ChoicesComeInPages;
    /// <summary>Ein langer Name bleibt ganz: Er steht im Suchtext.</summary>
    [Test]
    procedure LongNamesStayWhole;
    /// <summary>POST mit der Kennung setzt, DELETE entfernt; beides nur für dieses eine Tag.</summary>
    [Test]
    procedure SetAndRemoveOneTag;
    /// <summary>Lehnt YouTrack ab, kommt sein Text zurück.</summary>
    [Test]
    procedure RejectionBringsTheText;
    /// <summary>Kein Netz, keine Liste, ungültige Kennung.</summary>
    [Test]
    procedure ErrorsAreReported;
    /// <summary>Suchtext mit Leerzeichen und Klammern im Namen.</summary>
    [Test]
    procedure QueryNamesTheTag;
    /// <summary>Der Anbieter bietet Tags an.</summary>
    [Test]
    procedure ProviderOffersTags;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.TagAccess,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackTags,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Zeit je Aufruf.</summary>
  cTimeoutMs = 5000;
  /// <summary>Antwort der Auswahl.</summary>
  cChoices = '[{"id":"6-5","name":"Star","color":{"background":"#fed74a","foreground":"#444"},' +
    '"owner":{"login":"mb"}},{"id":"6-9","name":"zu klären","color":null,"owner":null},{"id":"","name":"x"},4]';

/// <summary>Aufruf beim YouTrack-Ziel.</summary>
function CallOf(const ATransport: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(YouTrackTarget, ATransport, cTimeoutMs);
end;

/// <summary>Volle Seite mit ACount Tags „t1“ …</summary>
function TagPage(ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to ACount do
  begin
    Result := Result + Format(',{"id":"%d","name":"t%d"}', [mIndex, mIndex]);
  end;
  Result := '[' + Copy(Result, 2) + ']';
end;

/// <summary>Tag „Star“.</summary>
function Star: TAtlasIssueTag;
begin
  Result := TAtlasIssueTag.Create('6-5', 'Star', '', '');
end;

{ TAtlasYouTrackTagsTests }

procedure TAtlasYouTrackTagsTests.TagsOfAnIssue;
var
  mIssue: TJSONObject;
  mTags: TArray<TAtlasIssueTag>;
begin
  mIssue := TJsonRead.ParseObject('{"tags":' + cChoices + '}');
  try
    mTags := TAtlasYouTrackTags.OfIssue(mIssue);
  finally
    mIssue.Free;
  end;
  Assert.AreEqual('Star,zu klären', string.Join(',', TAtlasIssueTag.Names(mTags)));
  Assert.AreEqual('6-5|#fed74a|#444444', mTags[0].Id + '|' + mTags[0].Back + '|' + mTags[0].Fore);
  Assert.AreEqual('', mTags[1].Back);
end;

procedure TAtlasYouTrackTagsTests.ChoicesComeWithTheirOwner;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', YouTrackTarget.Url + '/api/tags?', 200, cChoices);
  Assert.IsTrue(TAtlasYouTrackTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual('Star/mb,zu klären/', mTags[0].Name + '/' + mTags[0].Note + ',' + mTags[1].Name + '/' +
    mTags[1].Note);
  Assert.IsTrue(mFake.Calls[0].EndsWith('$top=100&$skip=0'), mFake.Calls[0]);
end;

procedure TAtlasYouTrackTagsTests.ChoicesComeInPages;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('GET', YouTrackTarget.Url + '/api/tags?', 200, TagPage(100));
  mFake.Answer('GET', YouTrackTarget.Url + '/api/tags?', 200, cChoices);
  Assert.IsTrue(TAtlasYouTrackTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual(102, Integer(Length(mTags)));
  Assert.AreEqual('t100|Star', mTags[99].Name + '|' + mTags[100].Name);
  Assert.IsTrue(mFake.Calls[1].EndsWith('$top=100&$skip=100'), mFake.Calls[1]);
end;

procedure TAtlasYouTrackTagsTests.LongNamesStayWhole;
var
  mIssue: TJSONObject;
  mName: string;
begin
  mName := StringOfChar('x', TAtlasTrackerTextLimits.cName) + ' Ende';
  mIssue := TJsonRead.ParseObject('{"tags":[{"id":"6-5","name":"' + mName + '"}]}');
  try
    Assert.AreEqual('tag: {' + mName + '}', TAtlasYouTrackTags.Query(TAtlasYouTrackTags.OfIssue(mIssue)[0]));
  finally
    mIssue.Free;
  end;
end;

procedure TAtlasYouTrackTagsTests.OwnTagsAreMarked;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', YouTrackTarget.Url + '/api/tags?', 200, cChoices);
  mFake.AnswerOnce('GET', YouTrackTarget.Url + '/api/users/me', 200, '{"login":"MB"}');
  Assert.IsTrue(TAtlasYouTrackTags.Load(CallOf(mTransport), mTags, mError));
  Assert.IsTrue(mTags[0].Mine, 'Star gehört mb');
  Assert.IsFalse(mTags[1].Mine, 'ohne Besitzer');
  // Die Frage nach dem Namen scheitert: Die Auswahl kommt trotzdem.
  Assert.IsTrue(TAtlasYouTrackTags.Load(CallOf(mTransport), mTags, mError));
  Assert.IsFalse(mTags[0].Mine);
  Assert.AreEqual(2, Integer(Length(mTags)));
end;

procedure TAtlasYouTrackTagsTests.SetAndRemoveOneTag;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', YouTrackTarget.Url + '/api/issues/ATL-7/tags', 200, '{"id":"6-5"}');
  mFake.Answer('DELETE', YouTrackTarget.Url + '/api/issues/ATL-7/tags/6-5', 200, '');
  Assert.IsTrue(TAtlasYouTrackTags.SetTag(CallOf(mTransport), 'ATL-7', Star, True).Succeeded);
  Assert.IsTrue(TAtlasYouTrackTags.SetTag(CallOf(mTransport), 'ATL-7', Star, False).Succeeded);
  Assert.AreEqual('POST ' + YouTrackTarget.Url + '/api/issues/ATL-7/tags?fields=id', mFake.Calls[0]);
  Assert.AreEqual('{"id":"6-5"}', mFake.Bodies[0]);
  Assert.AreEqual('DELETE ' + YouTrackTarget.Url + '/api/issues/ATL-7/tags/6-5', mFake.Calls[1]);
end;

procedure TAtlasYouTrackTagsTests.RejectionBringsTheText;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mResult: TAtlasTrackerWriteResult;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', YouTrackTarget.Url, 403, '{"error":"Forbidden","error_description":"Kein Recht an Star"}');
  mResult := TAtlasYouTrackTags.SetTag(CallOf(mTransport), 'ATL-7', Star, True);
  Assert.IsFalse(mResult.Succeeded);
  Assert.AreEqual('Kein Recht an Star', mResult.Message);
end;

procedure TAtlasYouTrackTagsTests.ErrorsAreReported;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('GET', YouTrackTarget.Url, 401, '');
  mFake.Answer('GET', YouTrackTarget.Url, 200, '{"error":"x"}');
  Assert.IsFalse(TAtlasYouTrackTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  Assert.IsFalse(TAtlasYouTrackTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
  Assert.IsFalse(TAtlasYouTrackTags.Load(CallOf(nil), mTags, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
  Assert.IsFalse(TAtlasYouTrackTags.SetTag(CallOf(mTransport), '', Star, True).Succeeded);
  Assert.IsFalse(TAtlasYouTrackTags.SetTag(CallOf(mTransport), 'ATL-7', Default(TAtlasIssueTag), True).Succeeded);
  Assert.AreEqual(2, Integer(Length(mFake.Calls)));
end;

procedure TAtlasYouTrackTagsTests.QueryNamesTheTag;
begin
  Assert.AreEqual('tag: {zu klären}', TAtlasYouTrackTags.Query(TAtlasIssueTag.Create('1', 'zu klären', '', '')));
  Assert.AreEqual('tag: {ab}', TAtlasYouTrackTags.Query(TAtlasIssueTag.Create('1', 'a}{b', '', '')));
end;

procedure TAtlasYouTrackTagsTests.ProviderOffersTags;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mAccess: IAtlasTrackerTags;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', YouTrackTarget.Url, 200, cChoices);
  mFake.Answer('POST', YouTrackTarget.Url, 200, '{}');
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerTags, mAccess));
  Assert.IsTrue(mAccess.Tags(CallOf(mTransport), mTags, mError));
  Assert.IsTrue(mAccess.SetTag(CallOf(mTransport), 'ATL-7', mTags[0], True).Succeeded);
  Assert.AreEqual('tag: {Star}', mAccess.TagQuery(mTags[0]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackTagsTests);

end.
