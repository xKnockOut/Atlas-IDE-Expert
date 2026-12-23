/// <summary>Tests des Eingrenzens einer Abfrage in „Meine Issues“ (#2438, #2439).</summary>
unit Atlas.IDE.Tracker.Issues.QueryNarrowing.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Gesendeter Text der Vorgabe und Zusatzfilter je Anbieter.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryNarrowingTests = class
  public
    /// <summary>Ohne eigene Abfrage gilt die Vorgabe des Anbieters in der Sprache des Servers.</summary>
    [Test]
    procedure SentTextNamesTheDefault;
    /// <summary>YouTrack: Ein „or“ der Abfrage kommt in Klammern, der Filter dahinter.</summary>
    [Test]
    procedure YouTrackKeepsTheMeaning;
    /// <summary>GitHub: Der Filter steht hinter der Abfrage.</summary>
    [Test]
    procedure GitHubAppends;
    /// <summary>Ohne Filter bleibt die Abfrage, wie sie ist.</summary>
    [Test]
    procedure WithoutFilterNothingChanges;
    /// <summary>Beispiel in der Suchsprache des Anbieters.</summary>
    [Test]
    procedure ExampleSpeaksTheProvidersLanguage;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.QueryNarrowing,
  Atlas.IDE.Tracker.Issues.Templates,
  Atlas.Core.Tracker.TestSupport;

/// <summary>ATarget mit der Abfrage AQuery.</summary>
function Asking(const ATarget: TAtlasTrackerTarget; const AQuery: string): TAtlasTrackerTarget;
begin
  Result := ATarget;
  Result.Query := AQuery;
end;

{ TAtlasQueryNarrowingTests }

procedure TAtlasQueryNarrowingTests.SentTextNamesTheDefault;
var
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTarget := YouTrackTarget;
  Assert.AreEqual('for: me #Unresolved', TAtlasQueryNarrowing.SentText(mProvider, mTarget));
  mTarget.Language := 'de';
  Assert.AreEqual(TAtlasTrackerTemplates.DefaultQuery('youtrack', 'de'),
    TAtlasQueryNarrowing.SentText(mProvider, mTarget), 'Vorlage der Sprache');
  Assert.AreEqual('#Critical', TAtlasQueryNarrowing.SentText(mProvider, Asking(mTarget, '#Critical')));
  Assert.AreEqual('', TAtlasQueryNarrowing.SentText(nil, mTarget), 'ohne Anbieter');
end;

procedure TAtlasQueryNarrowingTests.YouTrackKeepsTheMeaning;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.AreEqual('(for: me or #Critical) and (tag: {bald fertig})',
    TAtlasQueryNarrowing.Narrowed(mProvider, Asking(YouTrackTarget, 'for: me or #Critical'), ' tag: {bald fertig} '));
end;

procedure TAtlasQueryNarrowingTests.GitHubAppends;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.AreEqual('is:open label:bug', TAtlasQueryNarrowing.Narrowed(mProvider, Asking(GitHubTarget, 'is:open'),
    'label:bug'));
  Assert.AreEqual('assignee:@me state:open label:bug', TAtlasQueryNarrowing.Narrowed(mProvider, GitHubTarget,
    'label:bug'), 'Vorgabe');
end;

procedure TAtlasQueryNarrowingTests.WithoutFilterNothingChanges;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.AreEqual('', TAtlasQueryNarrowing.Narrowed(mProvider, GitHubTarget, '  '), 'die Vorgabe bleibt leer');
  Assert.AreEqual('is:open', TAtlasQueryNarrowing.Narrowed(mProvider, Asking(GitHubTarget, 'is:open'), ''));
end;

procedure TAtlasQueryNarrowingTests.ExampleSpeaksTheProvidersLanguage;
begin
  Assert.AreEqual('tag: Release', TAtlasQueryNarrowing.Example('youtrack'));
  Assert.AreEqual('label:bug', TAtlasQueryNarrowing.Example('github'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryNarrowingTests);

end.
