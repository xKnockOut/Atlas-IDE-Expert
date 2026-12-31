/// <summary>Tests des Eingrenzens einer Abfrage in „Meine Issues“ (#2438, #2439).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.QueryNarrowing.Tests;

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
    /// <summary>#3803: Ein Tag ergänzt den Zusatzfilter; YouTrack klammert, GitHub hängt an.</summary>
    [Test]
    procedure AddedKeepsTheOtherFilter;
    /// <summary>#3803: Steht das Tag schon als eigene Bedingung im Zusatzfilter, bleibt er; ausgeschlossen oder nur
    /// eine von mehreren Möglichkeiten zählt nicht.</summary>
    [Test]
    procedure AddedNamesEachPartOnce;
    /// <summary>#3803: Die Sortierung des Zusatzfilters entfällt bei YouTrack, der Rest bleibt wirksam.</summary>
    [Test]
    procedure AddedDropsTheSortOfTheFilter;
    /// <summary>#3803: Mit weiteren Werten desselben Felds ist das Tag bei YouTrack nur eine Möglichkeit.</summary>
    [Test]
    procedure AddedSeesOtherChoices;
    /// <summary>Beispiel in der Suchsprache des Anbieters.</summary>
    [Test]
    procedure ExampleSpeaksTheProvidersLanguage;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.QueryNarrowing,
  Atlas.IDE.Tracker.Issues.Internals.Templates,
  Atlas.IDE.Tracker.Issues.TestSupport;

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

procedure TAtlasQueryNarrowingTests.AddedKeepsTheOtherFilter;
begin
  Assert.AreEqual('tag: {Release}', TAtlasQueryNarrowing.Added('youtrack', ' ', 'tag: {Release}'), 'ohne Filter');
  Assert.AreEqual('(#Major or #Minor) and (tag: {Release})', TAtlasQueryNarrowing.Added('YouTrack',
    '#Major or #Minor', 'tag: {Release}'));
  Assert.AreEqual('label:"ui" label:"bald fertig"', TAtlasQueryNarrowing.Added('github', 'label:"ui"',
    'label:"bald fertig"'));
end;

procedure TAtlasQueryNarrowingTests.AddedNamesEachPartOnce;
const
  cTag = 'tag: {Release}';
  cBoth = '(tag: {Star}) and (tag: {Release})';
begin
  Assert.AreEqual(cTag, TAtlasQueryNarrowing.Added('youtrack', cTag, cTag));
  Assert.AreEqual(cBoth, TAtlasQueryNarrowing.Added('youtrack', cBoth, cTag));
  Assert.AreEqual(cBoth, TAtlasQueryNarrowing.Added('youtrack', cBoth, 'tag: {Star}'));
  Assert.AreEqual('#Major ' + cTag, TAtlasQueryNarrowing.Added('youtrack', '#Major ' + cTag, cTag), 'selbst getippt');
  Assert.AreEqual('(-' + cTag + ') and (' + cTag + ')', TAtlasQueryNarrowing.Added('youtrack', '-' + cTag, cTag),
    'ausgeschlossen');
  Assert.AreEqual('(tag: {Star} or ' + cTag + ') and (' + cTag + ')', TAtlasQueryNarrowing.Added('youtrack',
    'tag: {Star} or ' + cTag, cTag), 'nur eine Möglichkeit');
  Assert.AreEqual('-label:"bug" label:"bug"', TAtlasQueryNarrowing.Added('github', '-label:"bug"', 'label:"bug"'));
end;

procedure TAtlasQueryNarrowingTests.AddedDropsTheSortOfTheFilter;
const
  cTag = 'tag: {Release}';
begin
  // Beim Abfragen zählt nur die Sortierung der Abfrage; vorn im Zusatzfilter machte sie ihn ganz unwirksam.
  Assert.AreEqual('(#Major) and (' + cTag + ')', TAtlasQueryNarrowing.Added('youtrack', '#Major sort by: updated',
    cTag));
  Assert.AreEqual(cTag, TAtlasQueryNarrowing.Added('youtrack', 'sort by: updated', cTag), 'nur sortiert');
  Assert.AreEqual('sort:updated label:"bug"', TAtlasQueryNarrowing.Added('github', 'sort:updated', 'label:"bug"'));
end;

procedure TAtlasQueryNarrowingTests.AddedSeesOtherChoices;
const
  cTag = 'tag: {Release}';
  cLabel = 'label:"bug"';
begin
  Assert.AreEqual('(' + cTag + ' , {Star}) and (' + cTag + ')', TAtlasQueryNarrowing.Added('youtrack',
    cTag + ' , {Star}', cTag), 'mehrere Werte');
  Assert.AreEqual('(tag: {Star} ' + cTag + ') and (' + cTag + ')', TAtlasQueryNarrowing.Added('youtrack',
    'tag: {Star} ' + cTag, cTag), 'Feld zweimal');
  Assert.AreEqual('(-(' + cTag + ') and #Major) and (' + cTag + ')', TAtlasQueryNarrowing.Added('youtrack',
    '-(' + cTag + ') and #Major', cTag), 'ausgeschlossene Gruppe');
  Assert.AreEqual(cLabel + ',"ui" ' + cLabel, TAtlasQueryNarrowing.Added('github', cLabel + ',"ui"', cLabel));
  // GitHub verbindet dasselbe Feld mit „und“.
  Assert.AreEqual('label:"ui" ' + cLabel, TAtlasQueryNarrowing.Added('github', 'label:"ui" ' + cLabel, cLabel));
end;

procedure TAtlasQueryNarrowingTests.ExampleSpeaksTheProvidersLanguage;
begin
  Assert.AreEqual('tag: Release', TAtlasQueryNarrowing.Example('youtrack'));
  Assert.AreEqual('label:bug', TAtlasQueryNarrowing.Example('github'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryNarrowingTests);

end.
