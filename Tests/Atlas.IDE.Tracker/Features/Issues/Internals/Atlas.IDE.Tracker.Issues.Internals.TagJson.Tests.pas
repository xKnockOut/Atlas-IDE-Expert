/// <summary>Tests zu den Tags im Zwischenspeicher (#3803).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.TagJson.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Schreiben und Lesen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTagJsonTests = class
  public
    /// <summary>Kennung, Name und Farben kommen zurück; die Notiz der Auswahlliste nicht.</summary>
    [Test]
    procedure TagsComeBack;
    /// <summary>Ohne Tags entsteht kein Feld, alte Dateien liefern keine.</summary>
    [Test]
    procedure NoTagsNoField;
    /// <summary>Unvollständige Einträge entfallen, die Zahl ist begrenzt.</summary>
    [Test]
    procedure BrokenEntriesAreLeftOut;
  end;

  /// <summary>Der Weg der Tags aus den Antworten der Tracker in Liste, Fenster und Karte und durch die
  /// Zwischenspeicher.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTagFlowTests = class
  public
    /// <summary>YouTrack: Liste, Fenster „Atlas-Issue“ und Board-Karte.</summary>
    [Test]
    procedure YouTrackAnswersCarryTags;
    /// <summary>GitHub: dieselben Stellen aus den Labels, dazu die Karte eines Projekts.</summary>
    [Test]
    procedure GitHubAnswersCarryLabels;
    /// <summary>Alle drei Zwischenspeicher behalten sie.</summary>
    [Test]
    procedure CachesKeepTags;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Internals.GitHubBoards,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.TagJson,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackBoards,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse;

/// <summary>Tags als eine Zeile: Kennung, Name und beide Farben.</summary>
/// <param name="ATags">Die Tags.</param>
/// <returns>„id|name|fläche|schrift“, mehrere mit „; “.</returns>
function Shown(const ATags: TArray<TAtlasIssueTag>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(ATags) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + '; ';
    end;
    Result := Result + ATags[mIndex].Id + '|' + ATags[mIndex].Name + '|' + ATags[mIndex].Back + '|' +
      ATags[mIndex].Fore;
  end;
end;

{ TAtlasTagJsonTests }

procedure TAtlasTagJsonTests.TagsComeBack;
var
  mObject: TJSONObject;
  mTags: TArray<TAtlasIssueTag>;
  mTag: TAtlasIssueTag;
begin
  mTag := TAtlasIssueTag.Create('6-5', 'zu klären', '#fed74a', '#444');
  mTag.Note := 'mbaehring';
  mObject := TJSONObject.Create;
  try
    TAtlasTagJson.Save(mObject, [mTag, TAtlasIssueTag.Create('bug', 'bug', '', '')]);
    mTags := TAtlasTagJson.Load(mObject);
  finally
    mObject.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mTags)));
  Assert.AreEqual('6-5|zu klären|#fed74a|#444444|', mTags[0].Id + '|' + mTags[0].Name + '|' + mTags[0].Back + '|' +
    mTags[0].Fore + '|' + mTags[0].Note);
  Assert.AreEqual('bug||', mTags[1].Name + '|' + mTags[1].Back + '|' + mTags[1].Fore);
end;

procedure TAtlasTagJsonTests.NoTagsNoField;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  try
    TAtlasTagJson.Save(mObject, nil);
    Assert.AreEqual(0, Integer(mObject.Count));
    Assert.AreEqual(0, Integer(Length(TAtlasTagJson.Load(mObject))));
  finally
    mObject.Free;
  end;
end;

procedure TAtlasTagJsonTests.BrokenEntriesAreLeftOut;
var
  mObject: TJSONObject;
  mTags: TArray<TAtlasIssueTag>;
  mIndex: Integer;
  mText: string;
begin
  mText := '{"id":"","name":"ohne Kennung"},{"id":"1"},7,{"id":"2","name":"gut","back":"rot"}';
  for mIndex := 1 to TAtlasIssueTag.cMaxTags do
  begin
    mText := mText + Format(',{"id":"n%d","name":"n%d"}', [mIndex, mIndex]);
  end;
  mObject := TJsonRead.ParseObject('{"tags":[' + mText + ']}');
  try
    mTags := TAtlasTagJson.Load(mObject);
  finally
    mObject.Free;
  end;
  Assert.AreEqual(TAtlasIssueTag.cMaxTags, Integer(Length(mTags)));
  Assert.AreEqual('gut|', mTags[0].Name + '|' + mTags[0].Back);
end;

{ TAtlasTagFlowTests }

procedure TAtlasTagFlowTests.YouTrackAnswersCarryTags;
const
  cIssue = '{"idReadable":"ATL-1","numberInProject":1,"summary":"Eins","tags":[{"id":"6-5","name":"zu klären",' +
    '"color":{"background":"#fed74a","foreground":"#444"}},{"id":"6-7","name":"Star"}]}';
  cShown = '6-5|zu klären|#fed74a|#444444; 6-7|Star||';
var
  mTarget: TAtlasTrackerTarget;
  mIssues: TArray<TAtlasTrackerIssue>;
  mDetails: TAtlasTrackerDetails;
  mBoard: TAtlasBoardSnapshot;
begin
  mTarget := TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud', 'ATL', '');
  Assert.IsTrue(TAtlasYouTrackParse.ParseIssues('[' + cIssue + ']', mTarget.Server, 5, mIssues));
  Assert.AreEqual(cShown, Shown(mIssues[0].Tags), 'Liste');
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(cIssue, mTarget, False, mDetails));
  Assert.AreEqual(cShown, Shown(mDetails.Tags), 'Fenster');
  Assert.AreEqual(cShown, Shown(mDetails.Issue.Tags), 'aus dem Fenster in die Liste');
  mBoard := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasYouTrackBoards.ParseSprint('{"id":"1","name":"S","issues":[' + cIssue + ']}', mTarget, mBoard));
  Assert.AreEqual(cShown, Shown(mBoard.Cards[0].Tags), 'Karte');
end;

procedure TAtlasTagFlowTests.GitHubAnswersCarryLabels;
const
  cIssue = '{"number":7,"title":"Sieben","state":"open","html_url":"https://github.com/beispiel/atlas/issues/7",' +
    '"labels":[{"name":"bug","color":"d73a4a","description":"Fehler"},"rohtext"]}';
  cShown = 'bug|bug|#d73a4a|';
var
  mTarget: TAtlasTrackerTarget;
  mIssues: TArray<TAtlasTrackerIssue>;
  mDetails: TAtlasTrackerDetails;
  mBoard: TAtlasBoardSnapshot;
  mCount: Integer;
begin
  mTarget := TAtlasTrackerTarget.Create('github', 'https://github.com', 'beispiel/atlas', '');
  Assert.IsTrue(TAtlasGitHubParse.ParseIssues('{"items":[' + cIssue + ']}', mTarget.Server, 5, mIssues));
  Assert.AreEqual(cShown, Shown(mIssues[0].Tags), 'Liste');
  Assert.IsTrue(TAtlasGitHubParse.ParseDetails(cIssue, mTarget.Server, mDetails, mCount));
  Assert.AreEqual(cShown, Shown(mDetails.Tags), 'Fenster');
  Assert.AreEqual('', mDetails.Tags[0].Note, 'Beschreibung nur in der Auswahlliste');
  mBoard := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasGitHubBoards.ParseIssues('[' + cIssue + ']', mTarget, mBoard));
  Assert.AreEqual(cShown, Shown(mBoard.Cards[0].Tags), 'Karte');
end;

procedure TAtlasTagFlowTests.CachesKeepTags;
const
  cShown = '6-5|zu klären|#fed74a|#444444';
var
  mTags: TArray<TAtlasIssueTag>;
  mState, mBackState: TAtlasIssuesState;
  mItem: TAtlasTrackerIssue;
  mDetails, mBackDetails: TAtlasTrackerDetails;
  mBoard, mBackBoard: TAtlasBoardSnapshot;
  mCard: TAtlasBoardCard;
begin
  mTags := [TAtlasIssueTag.Create('6-5', 'zu klären', '#fed74a', '#444')];
  mState := TAtlasIssuesState.Empty;
  mItem := Default(TAtlasTrackerIssue);
  mItem.Key := 'ATL-1';
  mItem.Title := 'Eins';
  mItem.Tags := mTags;
  mState.Items := [mItem];
  Assert.IsTrue(TAtlasMyIssues.FromJson(TAtlasMyIssues.ToJson(mState), mBackState));
  Assert.AreEqual(cShown, Shown(mBackState.Items[0].Tags), '„Meine Issues“');
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := 'ATL-1';
  mDetails.Tags := mTags;
  Assert.IsTrue(TAtlasTrackerIssueCache.FromJson(TAtlasTrackerIssueCache.ToJson(mDetails), mBackDetails));
  Assert.AreEqual(cShown, Shown(mBackDetails.Tags), 'Fenster');
  mBoard := TAtlasBoardSnapshot.Empty;
  mCard := Default(TAtlasBoardCard);
  mCard.Key := 'ATL-1';
  mCard.Tags := mTags;
  mBoard.Cards := [mCard];
  Assert.IsTrue(TAtlasTrackerBoard.FromJson(TAtlasTrackerBoard.ToJson(mBoard), mBackBoard));
  Assert.AreEqual(cShown, Shown(mBackBoard.Cards[0].Tags), 'Board');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTagJsonTests);
  TDUnitX.RegisterTestFixture(TAtlasTagFlowTests);

end.
