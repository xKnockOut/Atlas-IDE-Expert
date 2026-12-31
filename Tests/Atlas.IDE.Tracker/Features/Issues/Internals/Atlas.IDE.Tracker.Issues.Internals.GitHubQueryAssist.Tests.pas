/// <summary>Tests der festen Vorschläge für die Issue-Suche von GitHub (#2438).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubQueryAssist.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Qualifizierer, Werte und die Stelle, die sie ersetzen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubQueryAssistTests = class
  public
    /// <summary>Ein angefangenes Wort bekommt die passenden Qualifizierer.</summary>
    [Test]
    procedure WordGetsQualifiers;
    /// <summary>Hinter dem Doppelpunkt stehen die festen Werte.</summary>
    [Test]
    procedure ColonGetsValues;
    /// <summary>Ein Minus davor bleibt stehen.</summary>
    [Test]
    procedure MinusIsKept;
    /// <summary>Nur das Wort vor der Einfügemarke zählt, Zitate sind ein Wort.</summary>
    [Test]
    procedure OnlyTheWordBeforeTheCaretCounts;
    /// <summary>Ganz getippte und freie Wörter bekommen keine Vorschläge.</summary>
    [Test]
    procedure CompleteWordsGetNothing;
    /// <summary>Der Anbieter antwortet ohne Transport.</summary>
    [Test]
    procedure ProviderNeedsNoTransport;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Internals.GitHubQueryAssist,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.TestSupport;

/// <summary>Vorschläge zu AText mit Einfügemarke ACaret als „Wort@Anfang+Länge“, mit Semikolon.</summary>
function Shown(const AText: string; ACaret: Integer): string;
var
  mItem: TAtlasQuerySuggestion;
begin
  Result := '';
  for mItem in TAtlasGitHubQueryAssist.Answer(AText, ACaret).Suggestions do
  begin
    Result := Result + Format('%s@%d+%d;', [mItem.Inserted, mItem.Completion.Start, mItem.Completion.Length]);
  end;
end;

{ TAtlasGitHubQueryAssistTests }

procedure TAtlasGitHubQueryAssistTests.WordGetsQualifiers;
begin
  Assert.AreEqual('assignee:@0+1;author:@0+1;', Shown('a', 1));
  Assert.AreEqual('label:@8+2;', Shown('is:open La', 10));
end;

procedure TAtlasGitHubQueryAssistTests.ColonGetsValues;
begin
  Assert.AreEqual('open@3+0;closed@3+0;issue@3+0;', Shown('is:', 3));
  Assert.AreEqual('closed@3+1;', Shown('is:c', 4));
  Assert.AreEqual('"not planned"@7+2;', Shown('reason:"n', 9));
end;

procedure TAtlasGitHubQueryAssistTests.MinusIsKept;
begin
  Assert.AreEqual('label:@1+1;linked:@1+1;', Shown('-l', 2));
  Assert.AreEqual('@me@10+0;', Shown('-assignee:', 10));
end;

procedure TAtlasGitHubQueryAssistTests.OnlyTheWordBeforeTheCaretCounts;
begin
  Assert.AreEqual('state:@0+2;', Shown('st label:bug', 2));
  Assert.AreEqual('', Shown('label:"is', 9));
  Assert.AreEqual('', Shown('label:"gute is', 14));
end;

procedure TAtlasGitHubQueryAssistTests.CompleteWordsGetNothing;
begin
  Assert.AreEqual('', Shown('is:closed', 9));
  Assert.AreEqual('', Shown('absturz', 7));
  Assert.AreEqual('', Shown('unbekannt:', 10));
end;

procedure TAtlasGitHubQueryAssistTests.ProviderNeedsNoTransport;
var
  mProvider: IAtlasTrackerProvider;
  mAssist: IAtlasTrackerQueryAssist;
  mAnswer: TAtlasQueryAnswer;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerQueryAssist, mAssist));
  Assert.IsTrue(mAssist.AssistQuery(TAtlasTrackerCall.Create(GitHubTarget, nil, 1), 'mil', 3, mAnswer, mError));
  Assert.AreEqual('milestone:', mAnswer.Suggestions[0].Inserted);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubQueryAssistTests);

end.
