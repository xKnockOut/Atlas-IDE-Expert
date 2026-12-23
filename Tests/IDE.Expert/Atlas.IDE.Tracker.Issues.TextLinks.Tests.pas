unit Atlas.IDE.Tracker.Issues.TextLinks.Tests;

// Issue-Kennungen in Beschreibung und Kommentaren (#2645): Erkennung nur im Fließtext, Zuordnung zum Tracker,
// Zustand dahinter und Auflösen des Links.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.TextLinks;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueTextLinksTests = class
  private const
    cGitHubRepo = 'firma/atlas';
    cYouTrackUrl = 'https://firma.youtrack.cloud';
  private
    /// <summary>Tracker-Projekt bei GitHub bzw. YouTrack.</summary>
    class function GitHub(const ARepository: string): TAtlasTrackerTarget; static;
    class function YouTrack(const AProjects: string): TAtlasTrackerTarget; static;
    /// <summary>Text der Läufe von AMarkdown in AScope: Links in „[…]“, Code in „`…`“, Zustand von AState.</summary>
    class function Shown(const AMarkdown: string; const AScope: TAtlasIssueTextScope;
      const AState: TAtlasIssueTextState = nil): string; static;
    /// <summary>„Server Projekt Kennung“ zum Link auf AText in AScope; '' ohne.</summary>
    class function Resolved(const AText: string; const AScope: TAtlasIssueTextScope): string; static;
  public
    /// <summary>„#42“ und „owner/repo#42“ im Fließtext werden Links, nicht in Code, Zäunen und vorhandenen Links.
    /// </summary>
    [Test]
    procedure LinksOnlyInProse;
    /// <summary>Fett und kursiv bleiben, der Text ringsum auch.</summary>
    [Test]
    procedure KeepsFormatting;
    /// <summary>YouTrack: nur Kürzel, die ein Tracker-Projekt trägt; „UTF-8“ bleibt Text.</summary>
    [Test]
    procedure YouTrackNeedsKnownProject;
    /// <summary>„#42“ gilt nur, wenn das gezeigte Issue bei GitHub liegt.</summary>
    [Test]
    procedure PlainNumberOnlyFromGitHub;
    /// <summary>„owner/repo#42“: eigenes Repository, sonst das Tracker-Projekt dazu, sonst derselbe Server.</summary>
    [Test]
    procedure GitHubTargets;
    /// <summary>„ATL-12“: das gezeigte Projekt zuerst, sonst das erste Tracker-Projekt mit dem Kürzel.</summary>
    [Test]
    procedure YouTrackTargets;
    /// <summary>Bekannter Zustand steht in Klammern dahinter, unbekannter fehlt.</summary>
    [Test]
    procedure ShowsState;
    /// <summary>Nur eigene Ziele mit genau einer Kennung lassen sich auflösen.</summary>
    [Test]
    procedure ResolveRejectsOthers;
    /// <summary>Jede Kennung nur einmal, in der Reihenfolge des Texts.</summary>
    [Test]
    procedure LinksInDistinct;
    /// <summary>Neue Kennung nach einem Projektwechsel (#2434): derselbe Tracker, wenn er das Kürzel trägt, sonst das
    /// Tracker-Projekt dazu auf demselben Server, sonst dasselbe YouTrack mit dem neuen Kürzel.</summary>
    [TestCase('mehrere Projekte', 'ATL NEU,ABC,ATL NEU')]
    [TestCase('Tracker-Projekt', 'ATL,ABC NEU,ABC NEU')]
    [TestCase('kein Tracker-Projekt', 'ATL,ABC,Neu')]
    [TestCase('ganze Verbindung', ',ABC,')]
    procedure MovedIssueFindsItsTracker(const AHome, AOther, AExpected: string);
    /// <summary>Ein Tracker-Projekt mit demselben Kürzel auf einem anderen Server zählt nicht; GitHub bleibt, wie es
    /// ist.</summary>
    [Test]
    procedure MovedIssueStaysOnItsServer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Markdown,
  Atlas.IDE.Tracker.Issues.Markdown;

class function TAtlasIssueTextLinksTests.GitHub(const ARepository: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', ARepository, '');
end;

class function TAtlasIssueTextLinksTests.YouTrack(const AProjects: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, cYouTrackUrl, AProjects, '');
end;

class function TAtlasIssueTextLinksTests.Shown(const AMarkdown: string; const AScope: TAtlasIssueTextScope;
  const AState: TAtlasIssueTextState): string;
var
  mSegment: TAtlasMarkdownSegment;
  mSection: TAtlasDocSection;
  mRun: TAtlasDocRun;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mSegment in TAtlasIssueTextLinks.Linked(TAtlasTrackerMarkdown.Segments(AMarkdown), AScope, AState) do
  begin
    for mSection in mSegment.Doc.Sections do
    begin
      for mRun in mSection.Runs do
      begin
        if mRun.Kind = TAtlasDocRunKind.Link then
        begin
          mParts := mParts + ['[' + mRun.Text + ']'];
        end
        else if mRun.Kind in [TAtlasDocRunKind.Code, TAtlasDocRunKind.CodeBlock] then
        begin
          mParts := mParts + ['`' + Trim(mRun.Text) + '`'];
        end
        else
        begin
          mParts := mParts + [mRun.Text];
        end;
      end;
    end;
  end;
  Result := string.Join('', mParts);
end;

class function TAtlasIssueTextLinksTests.Resolved(const AText: string; const AScope: TAtlasIssueTextScope): string;
var
  mLink: TAtlasIssueTextLink;
begin
  Result := '';
  if TAtlasIssueTextLinks.Resolve(TAtlasIssueTextLinks.cPrefix + AText, AScope, mLink) then
  begin
    Result := mLink.Target.Server + ' ' + mLink.Target.Project + ' ' + mLink.Key;
  end;
end;

procedure TAtlasIssueTextLinksTests.LinksOnlyInProse;
var
  mScope: TAtlasIssueTextScope;
begin
  mScope := TAtlasIssueTextScope.Create(GitHub(cGitHubRepo), '#1', nil);
  Assert.AreEqual('Siehe [#42] und [firma/web#7].', Shown('Siehe #42 und firma/web#7.', mScope));
  Assert.AreEqual('Mit `#42` nicht.', Shown('Mit `#42` nicht.', mScope));
  Assert.IsFalse(Shown('```' + #10 + 'X #42' + #10 + '```', mScope).Contains('['), 'Zaun');
  Assert.AreEqual('[Issue #42]', Shown('[Issue #42](https://example.org/42)', mScope), 'vorhandener Link');
  Assert.AreEqual('Farbe #ff0042 bleibt.', Shown('Farbe #ff0042 bleibt.', mScope));
end;

procedure TAtlasIssueTextLinksTests.KeepsFormatting;
var
  mSegments: TArray<TAtlasMarkdownSegment>;
  mRuns: TAtlasDocRuns;
  mRun: TAtlasDocRun;
  mFound: Boolean;
begin
  mSegments := TAtlasIssueTextLinks.Linked(TAtlasTrackerMarkdown.Segments('Vor **fett #42 nach**'),
    TAtlasIssueTextScope.Create(GitHub(cGitHubRepo), '#1', nil), nil);
  mRuns := mSegments[0].Doc.Sections[0].Runs;
  mFound := False;
  for mRun in mRuns do
  begin
    if mRun.Kind = TAtlasDocRunKind.Link then
    begin
      mFound := True;
      Assert.IsTrue(mRun.Bold, 'fett');
      Assert.AreEqual('atlas-issue:#42', mRun.Target);
    end;
  end;
  Assert.IsTrue(mFound, 'Link');
  mSegments := nil;
  mRuns := nil;
end;

procedure TAtlasIssueTextLinksTests.YouTrackNeedsKnownProject;
var
  mScope: TAtlasIssueTextScope;
begin
  mScope := TAtlasIssueTextScope.Create(YouTrack('ATL'), 'ATL-1', [YouTrack('WEB')]);
  Assert.AreEqual('[ATL-12], [WEB-3], UTF-8 und X-1', Shown('ATL-12, WEB-3, UTF-8 und X-1', mScope));
  // Ohne Projekt in der Verbindung zählt das Kürzel des gezeigten Issues.
  mScope := TAtlasIssueTextScope.Create(YouTrack(''), 'OPS-4', nil);
  Assert.AreEqual('[OPS-5] und ATL-12', Shown('OPS-5 und ATL-12', mScope));
end;

procedure TAtlasIssueTextLinksTests.PlainNumberOnlyFromGitHub;
var
  mScope: TAtlasIssueTextScope;
begin
  mScope := TAtlasIssueTextScope.Create(YouTrack('ATL'), 'ATL-1', [GitHub(cGitHubRepo)]);
  Assert.AreEqual('#42, [firma/atlas#42] und [ATL-2]', Shown('#42, firma/atlas#42 und ATL-2', mScope));
  mScope := TAtlasIssueTextScope.Create(YouTrack('ATL'), 'ATL-1', nil);
  Assert.AreEqual('firma/atlas#42', Shown('firma/atlas#42', mScope), 'ohne GitHub in den Tracker-Projekten');
end;

procedure TAtlasIssueTextLinksTests.GitHubTargets;
var
  mScope: TAtlasIssueTextScope;
  mServer: TAtlasTrackerTarget;
begin
  mServer := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://git.firma.de', 'firma/web', '');
  mScope := TAtlasIssueTextScope.Create(GitHub(cGitHubRepo), '#1', [mServer]);
  Assert.AreEqual('https://github.com firma/atlas #42', Resolved('#42', mScope));
  Assert.AreEqual('https://github.com firma/atlas #42', Resolved('firma/atlas#42', mScope));
  Assert.AreEqual('https://git.firma.de firma/web #7', Resolved('firma/web#7', mScope), 'Tracker-Projekt');
  Assert.AreEqual('https://github.com fremd/lib #7', Resolved('fremd/lib#7', mScope), 'eigener Server');
  mScope := TAtlasIssueTextScope.Create(YouTrack('ATL'), 'ATL-1', [mServer]);
  Assert.AreEqual('https://git.firma.de fremd/lib #7', Resolved('fremd/lib#7', mScope), 'erstes GitHub');
end;

procedure TAtlasIssueTextLinksTests.YouTrackTargets;
var
  mScope: TAtlasIssueTextScope;
  mOther: TAtlasTrackerTarget;
begin
  mOther := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://yt.firma.de', 'WEB ATL', '');
  mScope := TAtlasIssueTextScope.Create(YouTrack('ATL'), 'ATL-1', [mOther]);
  Assert.AreEqual(cYouTrackUrl + ' ATL ATL-12', Resolved('ATL-12', mScope), 'gezeigtes Projekt zuerst');
  Assert.AreEqual('https://yt.firma.de WEB ATL WEB-3', Resolved('WEB-3', mScope));
  mScope := TAtlasIssueTextScope.Create(GitHub(cGitHubRepo), '#1', [YouTrack('OPS'), mOther]);
  Assert.AreEqual('https://yt.firma.de WEB ATL ATL-12', Resolved('ATL-12', mScope), 'aus GitHub nach YouTrack');
end;

procedure TAtlasIssueTextLinksTests.ShowsState;
var
  mState: TAtlasIssueTextState;
begin
  mState :=
    function(const ALink: TAtlasIssueTextLink): string
    begin
      Result := '';
      if ALink.Key = '#42' then
      begin
        Result := 'offen';
      end;
    end;
  Assert.AreEqual('[#42] (offen), [#43]', Shown('#42, #43', TAtlasIssueTextScope.Create(GitHub(cGitHubRepo), '#1',
    nil), mState));
end;

procedure TAtlasIssueTextLinksTests.ResolveRejectsOthers;
var
  mScope: TAtlasIssueTextScope;
  mLink: TAtlasIssueTextLink;
begin
  mScope := TAtlasIssueTextScope.Create(GitHub(cGitHubRepo), '#1', nil);
  Assert.IsFalse(TAtlasIssueTextLinks.Resolve('https://example.org/#42', mScope, mLink));
  Assert.IsFalse(TAtlasIssueTextLinks.IsIssue('https://example.org/#42'));
  Assert.IsTrue(TAtlasIssueTextLinks.IsIssue('atlas-issue:#42'));
  Assert.AreEqual('', Resolved('', mScope));
  Assert.AreEqual('', Resolved('#42 #43', mScope));
  Assert.AreEqual('', Resolved('ATL-1', mScope));
end;

procedure TAtlasIssueTextLinksTests.LinksInDistinct;
var
  mScope: TAtlasIssueTextScope;
  mLinks: TArray<TAtlasIssueTextLink>;
begin
  mScope := TAtlasIssueTextScope.Create(GitHub(cGitHubRepo), '#1', [YouTrack('ATL')]);
  mLinks := TAtlasIssueTextLinks.LinksIn(TAtlasIssueTextLinks.Linked(TAtlasTrackerMarkdown.Segments(
    '#42, ATL-3' + #10#10 + '- firma/atlas#42' + #10 + '- [Seite](https://example.org)' + #10 + '- #7'), mScope, nil),
    mScope);
  Assert.AreEqual(3, Integer(Length(mLinks)));
  Assert.AreEqual('#42', mLinks[0].Key);
  Assert.AreEqual('ATL-3', mLinks[1].Key);
  Assert.AreEqual('#7', mLinks[2].Key);
  mLinks := nil;
end;

procedure TAtlasIssueTextLinksTests.MovedIssueFindsItsTracker(const AHome, AOther, AExpected: string);
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := TAtlasIssueTextLinks.MovedTo(YouTrack(AHome), 'Neu-7', [GitHub('firma/neu'), YouTrack(AOther)]);

  Assert.AreEqual(AExpected, mTarget.Project);
  Assert.AreEqual(YouTrack('').Server, mTarget.Server);
end;

procedure TAtlasIssueTextLinksTests.MovedIssueStaysOnItsServer;
var
  mOther, mTarget: TAtlasTrackerTarget;
begin
  mOther := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://andere.youtrack.cloud', 'NEU ABC', '');
  mTarget := TAtlasIssueTextLinks.MovedTo(YouTrack('ATL'), 'NEU-7', [mOther]);

  Assert.AreEqual('NEU', mTarget.Project);
  Assert.AreEqual(YouTrack('').Server, mTarget.Server);

  mTarget := TAtlasIssueTextLinks.MovedTo(GitHub(cGitHubRepo), '#7', [mOther]);

  Assert.AreEqual(cGitHubRepo, mTarget.Project);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueTextLinksTests);

end.
