/// <summary>Tests zu den Labels bei GitHub (#3803) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubTags.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lesen, Setzen, Entfernen, Suchtext.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubTagsTests = class
  public
    /// <summary>Name und Farbe aus dem Feld „labels“ eines Issues; ohne Beschreibung.</summary>
    [Test]
    procedure LabelsOfAnIssue;
    /// <summary>Auswahl mit Beschreibung.</summary>
    [Test]
    procedure ChoicesComeWithTheirDescription;
    /// <summary>Labels von mehreren Seiten, höchstens cMaxChoices; ein Fehler dazwischen gilt für alle.</summary>
    [Test]
    procedure ChoicesComeInPages;
    /// <summary>POST ergänzt das Label, DELETE nimmt es weg; Leer- und Sonderzeichen im Namen.</summary>
    [Test]
    procedure SetAndRemoveOneLabel;
    /// <summary>Kein Zugang, keine Liste, ungültige Angaben.</summary>
    [Test]
    procedure ErrorsAreReported;
    /// <summary>Suchtext mit Leerzeichen und Anführungszeichen.</summary>
    [Test]
    procedure QueryNamesTheLabel;
    /// <summary>Der Anbieter bietet Labels als Tags an.</summary>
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
  Atlas.IDE.Tracker.Issues.Internals.GitHubTags,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Zeit je Aufruf.</summary>
  cTimeoutMs = 5000;
  /// <summary>Server von GitHub.</summary>
  cServer = 'https://api.github.com';
  /// <summary>Antwort der Auswahl.</summary>
  cLabels = '[{"id":1,"name":"bug","color":"d73a4a","description":"Etwas geht nicht"},' +
    '{"id":2,"name":"help wanted","color":"008672","description":null},{"id":3}]';

/// <summary>Aufruf beim GitHub-Ziel.</summary>
function CallOf(const ATransport: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(GitHubTarget, ATransport, cTimeoutMs);
end;

/// <summary>Label AName.</summary>
function LabelOf(const AName: string): TAtlasIssueTag;
begin
  Result := TAtlasIssueTag.Create(AName, AName, '', '');
end;

/// <summary>Volle Seite mit 100 Labels.</summary>
function LabelPage: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to TAtlasGitHubTracker.cMaxPageSize do
  begin
    Result := Result + Format(',{"name":"l%d"}', [mIndex]);
  end;
  Result := '[' + Copy(Result, 2) + ']';
end;

/// <summary>Anfang der Adressen des Repositorys.</summary>
function Repository: string;
begin
  Result := cServer + '/repos/' + GitHubTarget.Project;
end;

{ TAtlasGitHubTagsTests }

procedure TAtlasGitHubTagsTests.LabelsOfAnIssue;
var
  mIssue: TJSONObject;
  mTags: TArray<TAtlasIssueTag>;
begin
  mIssue := TJsonRead.ParseObject('{"labels":' + cLabels + '}');
  try
    mTags := TAtlasGitHubTags.OfIssue(mIssue);
  finally
    mIssue.Free;
  end;
  Assert.AreEqual('bug,help wanted', string.Join(',', TAtlasIssueTag.Names(mTags)));
  Assert.AreEqual('bug|#d73a4a||', mTags[0].Id + '|' + mTags[0].Back + '|' + mTags[0].Fore + '|' + mTags[0].Note);
end;

procedure TAtlasGitHubTagsTests.ChoicesComeWithTheirDescription;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', Repository + '/labels?per_page=100', 200, cLabels);
  Assert.IsTrue(TAtlasGitHubTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual(2, Integer(Length(mTags)));
  Assert.AreEqual('Etwas geht nicht|', mTags[0].Note + '|' + mTags[1].Note);
end;

procedure TAtlasGitHubTagsTests.ChoicesComeInPages;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('GET', Repository + '/labels?', 200, LabelPage);
  mFake.AnswerOnce('GET', Repository + '/labels?', 200, cLabels);
  mFake.AnswerOnce('GET', Repository + '/labels?', 200, LabelPage);
  mFake.AnswerOnce('GET', Repository + '/labels?', 500, '');
  mFake.Answer('GET', Repository + '/labels?', 200, LabelPage);
  Assert.IsTrue(TAtlasGitHubTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual(102, Integer(Length(mTags)));
  Assert.IsTrue(mFake.Calls[1].EndsWith('&page=2'), mFake.Calls[1]);
  Assert.IsFalse(TAtlasGitHubTags.Load(CallOf(mTransport), mTags, mError), 'zweite Seite fehlt');
  Assert.IsTrue(TAtlasGitHubTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual(TAtlasIssueTag.cMaxChoices, Integer(Length(mTags)), 'Obergrenze');
end;

procedure TAtlasGitHubTagsTests.SetAndRemoveOneLabel;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', Repository + '/issues/7/labels', 200, '[]');
  mFake.Answer('DELETE', Repository + '/issues/7/labels/', 200, '[]');
  Assert.IsTrue(TAtlasGitHubTags.SetTag(CallOf(mTransport), '#7', LabelOf('help wanted'), True).Succeeded);
  Assert.IsTrue(TAtlasGitHubTags.SetTag(CallOf(mTransport), '#7', LabelOf('help/wanted ?'), False).Succeeded);
  Assert.AreEqual('POST ' + Repository + '/issues/7/labels', mFake.Calls[0]);
  Assert.AreEqual('{"labels":["help wanted"]}', mFake.Bodies[0]);
  Assert.AreEqual('DELETE ' + Repository + '/issues/7/labels/help%2Fwanted%20%3F', mFake.Calls[1]);
end;

procedure TAtlasGitHubTagsTests.ErrorsAreReported;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('GET', cServer, 401, '');
  mFake.Answer('GET', cServer, 200, '{"message":"x"}');
  mFake.Answer('POST', cServer, 403, '{"message":"Must have triage access"}');
  Assert.IsFalse(TAtlasGitHubTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  Assert.IsFalse(TAtlasGitHubTags.Load(CallOf(mTransport), mTags, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
  Assert.IsFalse(TAtlasGitHubTags.SetTag(CallOf(mTransport), '#7', LabelOf('bug'), True).Succeeded);
  Assert.IsFalse(TAtlasGitHubTags.SetTag(CallOf(mTransport), 'ATL', LabelOf('bug'), True).Succeeded);
  Assert.IsFalse(TAtlasGitHubTags.SetTag(CallOf(nil), '#7', LabelOf('bug'), True).Succeeded);
  Assert.AreEqual(3, Integer(Length(mFake.Calls)));
end;

procedure TAtlasGitHubTagsTests.QueryNamesTheLabel;
begin
  Assert.AreEqual('label:"help wanted"', TAtlasGitHubTags.Query(LabelOf('help wanted')));
  Assert.AreEqual('label:"ab"', TAtlasGitHubTags.Query(LabelOf('a"b')));
end;

procedure TAtlasGitHubTagsTests.ProviderOffersTags;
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
  mFake.Answer('GET', cServer, 200, cLabels);
  mFake.Answer('POST', cServer, 200, '[]');
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerTags, mAccess));
  Assert.IsTrue(mAccess.Tags(CallOf(mTransport), mTags, mError));
  Assert.IsTrue(mAccess.SetTag(CallOf(mTransport), '#7', mTags[0], True).Succeeded);
  Assert.AreEqual('label:"bug"', mAccess.TagQuery(mTags[0]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubTagsTests);

end.
