unit Atlas.IDE.Tracker.Issues.Hosting.IssueTip.Tests;

// Hover über einer Issue-Kennung im Editor (#1265): Titel, Zustand,
// Zuständig und Alter, „Wird geladen …“, nicht gefunden, Fehlergrund und die
// Fußzeile je nach issues.preview. Für die Zeilenhistorie (#1275): Zeile je
// Kennung, Link „Issues zu dieser Methode (n)“, Zeilen und Titel des
// Ergebnisfensters.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueTipTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Abnahme: Hover zeigt Titel und Zustand, dazu Zuständig und Aktualisiert.</summary>
    [Test]
    procedure FoundShowsTitleStateAssigneeAndAge;
    [Test]
    procedure FoundWithoutFieldsShowsOnlyTitle;
    [Test]
    procedure LoadingUntilAnswer;
    /// <summary>Abnahme: 404 zeigt „Issue ATL-9 nicht gefunden.“</summary>
    [Test]
    procedure NotFoundNamesKey;
    [Test]
    procedure FailedShowsReason;
    [Test]
    procedure FooterFollowsPreviewSetting;
    [Test]
    procedure AgeUnits;
    [Test]
    procedure AgeTextUnits;
    /// <summary>Stunden, Monate und Jahre haben eigene Texte; Englisch folgt der Sprache.</summary>
    [Test]
    procedure AgeTextLargerUnits;
    /// <summary>Jeder Fehlergrund des Abrufs hat seinen Text; „nicht gefunden“ nennt die Kennung.</summary>
    [Test]
    procedure ErrorTextPerCause;
    /// <summary>Abnahme #1275: Hover der Zeilenhistorie zeigt Titel und Zustand je Kennung.</summary>
    [Test]
    procedure KeyLineForBlameHover;
    [Test]
    procedure ScopeLinkAndFooter;
    /// <summary>Unit-Link, solange die Suche läuft: ohne Anzahl.</summary>
    [Test]
    procedure UnitScopeLinkWhileSearching;
    [Test]
    procedure IssueAndCommitRows;
    /// <summary>Jeder Zustand eines Pull Requests hat seinen Text; ohne Angabe heißt er nie „offen“.</summary>
    [Test]
    procedure PullStatePerValue;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Hosting.IssueTip;

const
  cNow = 46323.5;

function Sample: TAtlasTrackerDetails;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Key := 'ATL-123';
  Result.Title := 'Sperre prüfen';
  Result.State := 'Open';
  Result.Assignee := 'Marco';
  Result.Updated := cNow - 3.5 / 24;
end;

{ TAtlasIssueTipTests }

procedure TAtlasIssueTipTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasIssueTipTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueTipTests.FoundShowsTitleStateAssigneeAndAge;
var
  mText: string;
begin
  mText := TAtlasIssueTip.Compose('ATL-123', TAtlasIssueTipState.Found, Sample, TAtlasCiFetchError.None, cNow, True);
  Assert.AreEqual('Sperre prüfen' + #10 + 'Zustand: Open · Zuständig: Marco · aktualisiert vor 3 Std.' + #10#10 +
    'Strg+Klick: Vorschau · Strg+Umschalt+Klick: Browser', mText);
end;

procedure TAtlasIssueTipTests.FoundWithoutFieldsShowsOnlyTitle;
var
  mDetails: TAtlasTrackerDetails;
  mText: string;
begin
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := '#42';
  mDetails.Title := 'Absturz beim Speichern';
  mText := TAtlasIssueTip.Compose('#42', TAtlasIssueTipState.Found, mDetails, TAtlasCiFetchError.None, cNow, True);
  Assert.AreEqual('Absturz beim Speichern' + #10#10 + 'Strg+Klick: Vorschau · Strg+Umschalt+Klick: Browser', mText);
end;

procedure TAtlasIssueTipTests.LoadingUntilAnswer;
var
  mText: string;
begin
  mText := TAtlasIssueTip.Compose('ATL-1', TAtlasIssueTipState.Loading, TAtlasTrackerDetails.Empty,
    TAtlasCiFetchError.None, cNow, True);
  Assert.IsTrue(mText.StartsWith(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewLoading) + #10#10));
end;

procedure TAtlasIssueTipTests.NotFoundNamesKey;
var
  mText: string;
begin
  mText := TAtlasIssueTip.Compose('ATL-9', TAtlasIssueTipState.NotFound, TAtlasTrackerDetails.Empty,
    TAtlasCiFetchError.NotFound, cNow, True);
  Assert.IsTrue(mText.StartsWith('Issue ATL-9 nicht gefunden.' + #10#10), mText);
end;

procedure TAtlasIssueTipTests.FailedShowsReason;
var
  mText: string;
begin
  mText := TAtlasIssueTip.Compose('ATL-9', TAtlasIssueTipState.Failed, TAtlasTrackerDetails.Empty,
    TAtlasCiFetchError.Unauthorized, cNow, True);
  Assert.IsTrue(mText.StartsWith(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorToken)), mText);
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorNetwork),
    TAtlasIssueTip.ErrorText(TAtlasCiFetchError.Network, 'ATL-9'));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorConfig),
    TAtlasIssueTip.ErrorText(TAtlasCiFetchError.UnknownProvider, 'ATL-9'));
end;

procedure TAtlasIssueTipTests.FooterFollowsPreviewSetting;
var
  mText: string;
begin
  mText := TAtlasIssueTip.Compose('ATL-1', TAtlasIssueTipState.Found, Sample, TAtlasCiFetchError.None, cNow, False);
  Assert.IsTrue(mText.EndsWith(#10#10 + 'Strg+Klick: im Browser öffnen'), mText);
  TAtlasStrings.Language := TAtlasLanguage.English;
  mText := TAtlasIssueTip.Compose('ATL-1', TAtlasIssueTipState.Found, Sample, TAtlasCiFetchError.None, cNow, True);
  Assert.IsTrue(mText.EndsWith(#10#10 + 'Ctrl+click: preview · Ctrl+Shift+click: browser'), mText);
end;

procedure TAtlasIssueTipTests.AgeUnits;
const
  cNow = 46000.5;
var
  mAge: TAtlasIssueAge;
begin
  Assert.AreEqual<TAtlasIssueAgeUnit>(TAtlasIssueAgeUnit.JustNow,
    TAtlasIssueTip.Age(cNow - 20 / SecsPerDay, cNow).UnitKind);
  Assert.AreEqual<TAtlasIssueAgeUnit>(TAtlasIssueAgeUnit.JustNow,
    TAtlasIssueTip.Age(cNow + 1, cNow).UnitKind, 'Zukunft');
  Assert.AreEqual<TAtlasIssueAgeUnit>(TAtlasIssueAgeUnit.JustNow,
    TAtlasIssueTip.Age(0, cNow).UnitKind, 'ohne Zeit');
  mAge := TAtlasIssueTip.Age(cNow - 5.5 / MinsPerDay, cNow);
  Assert.AreEqual<TAtlasIssueAgeUnit>(TAtlasIssueAgeUnit.Minutes, mAge.UnitKind);
  Assert.AreEqual(Integer(5), mAge.Count);
  mAge := TAtlasIssueTip.Age(cNow - 3.5 / HoursPerDay, cNow);
  Assert.AreEqual<TAtlasIssueAgeUnit>(TAtlasIssueAgeUnit.Hours, mAge.UnitKind);
  Assert.AreEqual(Integer(3), mAge.Count);
  mAge := TAtlasIssueTip.Age(cNow - 12.2, cNow);
  Assert.AreEqual<TAtlasIssueAgeUnit>(TAtlasIssueAgeUnit.Days, mAge.UnitKind);
  Assert.AreEqual(Integer(12), mAge.Count);
  mAge := TAtlasIssueTip.Age(cNow - 95.2, cNow);
  Assert.AreEqual<TAtlasIssueAgeUnit>(TAtlasIssueAgeUnit.Months, mAge.UnitKind);
  Assert.AreEqual(Integer(3), mAge.Count);
  mAge := TAtlasIssueTip.Age(cNow - 800.2, cNow);
  Assert.AreEqual<TAtlasIssueAgeUnit>(TAtlasIssueAgeUnit.Years, mAge.UnitKind);
  Assert.AreEqual(Integer(2), mAge.Count);
end;

procedure TAtlasIssueTipTests.AgeTextUnits;
begin
  Assert.AreEqual('gerade eben', TAtlasIssueTip.AgeText(cNow, cNow));
  Assert.AreEqual('vor 5 Min.', TAtlasIssueTip.AgeText(cNow - 5.5 / 1440, cNow));
  Assert.AreEqual('vor 2 Tg.', TAtlasIssueTip.AgeText(cNow - 2.2, cNow));
end;

procedure TAtlasIssueTipTests.AgeTextLargerUnits;
begin
  Assert.AreEqual('vor 3 Std.', TAtlasIssueTip.AgeText(cNow - 3.5 / 24, cNow));
  Assert.AreEqual('vor 3 Mon.', TAtlasIssueTip.AgeText(cNow - 95.2, cNow));
  Assert.AreEqual('vor 2 J.', TAtlasIssueTip.AgeText(cNow - 800.2, cNow));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('2 y ago', TAtlasIssueTip.AgeText(cNow - 800.2, cNow));
end;

procedure TAtlasIssueTipTests.ErrorTextPerCause;
begin
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorToken),
    TAtlasIssueTip.ErrorText(TAtlasCiFetchError.Unauthorized, 'ATL-9'));
  Assert.AreEqual('Issue ATL-9 nicht gefunden.', TAtlasIssueTip.ErrorText(TAtlasCiFetchError.NotFound, 'ATL-9'));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorTimeout),
    TAtlasIssueTip.ErrorText(TAtlasCiFetchError.Timeout, 'ATL-9'));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorConfig),
    TAtlasIssueTip.ErrorText(TAtlasCiFetchError.NotConfigured, 'ATL-9'));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorInvalid),
    TAtlasIssueTip.ErrorText(TAtlasCiFetchError.Invalid, 'ATL-9'));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorInvalid),
    TAtlasIssueTip.ErrorText(TAtlasCiFetchError.Server, 'ATL-9'));
  Assert.AreNotEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorTimeout),
    TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorNetwork), 'Zeitüberschreitung ist kein Netzfehler');
end;

procedure TAtlasIssueTipTests.UnitScopeLinkWhileSearching;
begin
  Assert.AreEqual('Issues zu dieser Unit', TAtlasIssueTip.ScopeLink(False, -1));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Issues for this unit', TAtlasIssueTip.ScopeLink(False, -1));
end;

procedure TAtlasIssueTipTests.KeyLineForBlameHover;
begin
  Assert.AreEqual('ATL-123 · Sperre prüfen · Open', TAtlasIssueTip.KeyLine('ATL-123', TAtlasIssueTipState.Found,
    Sample, TAtlasCiFetchError.None));
  Assert.AreEqual('ATL-1 · Wird geladen …', TAtlasIssueTip.KeyLine('ATL-1', TAtlasIssueTipState.Loading,
    TAtlasTrackerDetails.Empty, TAtlasCiFetchError.None));
  Assert.AreEqual('ATL-9 · Issue ATL-9 nicht gefunden.', TAtlasIssueTip.KeyLine('ATL-9',
    TAtlasIssueTipState.NotFound, TAtlasTrackerDetails.Empty, TAtlasCiFetchError.NotFound));
  Assert.AreEqual('ATL-9 · ' + TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorNetwork),
    TAtlasIssueTip.KeyLine('ATL-9', TAtlasIssueTipState.Failed, TAtlasTrackerDetails.Empty,
    TAtlasCiFetchError.Network));
end;

procedure TAtlasIssueTipTests.PullStatePerValue;
begin
  Assert.AreEqual('Zustand unbekannt', TAtlasIssueTip.PullState(Default(TAtlasTrackerPull).State));
  Assert.AreEqual('offen', TAtlasIssueTip.PullState(TAtlasTrackerPullState.Open));
  Assert.AreEqual('Entwurf', TAtlasIssueTip.PullState(TAtlasTrackerPullState.Draft));
  Assert.AreEqual('gemergt', TAtlasIssueTip.PullState(TAtlasTrackerPullState.Merged));
  Assert.AreEqual('geschlossen', TAtlasIssueTip.PullState(TAtlasTrackerPullState.Closed));
end;

procedure TAtlasIssueTipTests.ScopeLinkAndFooter;
begin
  Assert.AreEqual('Issues zu dieser Methode (3)', TAtlasIssueTip.ScopeLink(True, 3));
  Assert.AreEqual('Issues zu dieser Methode', TAtlasIssueTip.ScopeLink(True, -1), 'wird noch gesucht');
  Assert.AreEqual('Issues zu dieser Unit (0)', TAtlasIssueTip.ScopeLink(False, 0));
  Assert.AreEqual('Strg+Klick auf die Kennung: Vorschau', TAtlasIssueTip.BlameFooter(True));
  Assert.AreEqual('Strg+Klick auf die Kennung: im Browser öffnen', TAtlasIssueTip.BlameFooter(False));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Issues for this method (3)', TAtlasIssueTip.ScopeLink(True, 3));
end;

procedure TAtlasIssueTipTests.IssueAndCommitRows;
begin
  Assert.AreEqual('ATL-123 · Sperre prüfen · Open · vor 2 Tg. · 4 Commits', TAtlasIssueTip.IssueRow('ATL-123', True,
    Sample, cNow - 2.2, cNow, 4));
  Assert.AreEqual('ATL-7 · vor 2 Tg. · 1 Commit', TAtlasIssueTip.IssueRow('ATL-7', False,
    TAtlasTrackerDetails.Empty, cNow - 2.2, cNow, 1), 'Titel und Zustand erst nach der Abfrage');
  Assert.AreEqual('2e17e3b · anna · 12.10.2026 · ATL-7 Rundung', TAtlasIssueTip.CommitRow('2e17e3b', 'anna',
    EncodeDate(2026, 10, 12) + 0.5, 'ATL-7 Rundung'));
  Assert.AreEqual('r42', TAtlasIssueTip.CommitRow('r42', '', 0, ''));
  Assert.AreEqual('Issues zu TKunde.Laden · 3 Issues aus 7 Commits · 2 ohne Kennung',
    TAtlasIssueTip.ScopeTitle('TKunde.Laden', 3, 7, 2));
  Assert.AreEqual('Issues zu Unit Kunde.pas · 0 Issues aus 0 Commits', TAtlasIssueTip.ScopeTitle('Unit Kunde.pas', 0,
    0, 0));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueTipTests);

end.
