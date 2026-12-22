unit Atlas.IDE.Tracker.Issues.NewIssuePlan.Tests;

// Tests von „Issue anlegen …“ ohne IDE (#1967): Auswahl und Beschriftung der Tracker, gleicher Tracker, Vorlagen
// der Arbeitskopie, Seiten im Browser und Texte zum Ergebnis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNewIssuePlanTests = class
  public
    [Test]
    procedure CaptionNamesProviderAndConnection;
    [Test]
    procedure ProjectTrackerFirst;
    [Test]
    procedure WithoutProjectTracker;
    [Test]
    procedure SameTrackerTemplatesAndPages;
    [Test]
    procedure ResultTextPerOutcome;
    /// <summary>Abgelehnt und Serverfehler nennen den HTTP-Status; ohne Konfiguration bzw. unlesbar je eigener Text.
    /// </summary>
    [Test]
    procedure ResultTextNamesStatusAndCause;
    /// <summary>Was GitHub nicht übernahm: Meilenstein, Typ, Projekte, in dieser Reihenfolge.</summary>
    [Test]
    procedure DroppedTextListsParts;
    /// <summary>IAtlasNewIssueRules (Dialog) antwortet wie Vorlagen, Beschreibung und Issue-Felder.</summary>
    [Test]
    procedure RulesAnswerForDialog;
    /// <summary>Vorwahl „Fehler“ des Dialogs (#2643): Typ und Vorlage nach Namen, sonst nichts.</summary>
    [Test]
    procedure RulesFindBugTypeAndForm;
    /// <summary>Zeile „Ähnlich“ (#2643): Kennung, Titel und Zustand, ohne Zustand keine Klammer.</summary>
    [Test]
    procedure SimilarTextNamesKeyTitleAndState;
    [Test]
    procedure HintsKnowProjectVersionAndRoots;
    /// <summary>#2437: „Anlegen“ braucht das Recht im gewählten Projekt, nicht im Projekt des Trackers.</summary>
    [Test]
    procedure LockNamesChosenProject;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Core.Tracker.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Connections,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.IssueForms,
  Atlas.IDE.Tracker.Issues.Texts,
  Atlas.IDE.Tracker.Issues.NewIssuePlan;

function Connection(const AName, AProvider, AUrl: string): TAtlasTrackerConnection;
begin
  Result := Default(TAtlasTrackerConnection);
  Result.Name := AName;
  Result.Provider := AProvider;
  Result.Url := AUrl;
  Result.Language := 'de';
end;

function Connections: TArray<TAtlasTrackerConnection>;
begin
  Result := TArray<TAtlasTrackerConnection>.Create(Connection('Firma', TAtlasTrackerTarget.cYouTrack,
    'https://yt.firma.local'), Connection('Privat', TAtlasTrackerTarget.cGitHub, 'https://github.com'));
end;

procedure TAtlasNewIssuePlanTests.CaptionNamesProviderAndConnection;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'a/b', '');
  Assert.AreEqual('GitHub · ' + mTarget.Server, TAtlasNewIssuePlan.CaptionOf('', mTarget));
  Assert.AreEqual('Privat (GitHub · ' + mTarget.Server + ')', TAtlasNewIssuePlan.CaptionOf('Privat', mTarget));
  mTarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://yt.firma.local', 'ATL', '');
  Assert.AreEqual('YouTrack · ' + mTarget.Server, TAtlasNewIssuePlan.CaptionOf('', mTarget));
end;

procedure TAtlasNewIssuePlanTests.ProjectTrackerFirst;
var
  mChoices: TArray<TAtlasNewIssueChoice>;
  mIndex: Integer;
begin
  mChoices := TAtlasNewIssuePlan.Choices(TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack,
    'https://yt.firma.local', 'ATL', ''), 'Firma', Connections, mIndex);
  Assert.AreEqual(0, mIndex);
  Assert.AreEqual(2, Integer(Length(mChoices)), 'Firma nicht doppelt');
  Assert.AreEqual('ATL', mChoices[0].Target.Project);
  Assert.AreEqual('de', mChoices[0].Target.Language, 'Sprache aus der Verbindung');
  Assert.AreEqual(TAtlasTrackerTarget.cGitHub, mChoices[1].Target.Provider);
  Assert.AreEqual('', mChoices[1].Target.Project);
  Assert.AreEqual('de', mChoices[1].Target.Language);
  mChoices := nil;
end;

procedure TAtlasNewIssuePlanTests.WithoutProjectTracker;
var
  mChoices: TArray<TAtlasNewIssueChoice>;
  mIndex: Integer;
begin
  mChoices := TAtlasNewIssuePlan.Choices(Default(TAtlasTrackerTarget), '', Connections, mIndex);
  Assert.AreEqual(0, mIndex);
  Assert.AreEqual(2, Integer(Length(mChoices)));
  mChoices := TAtlasNewIssuePlan.Choices(Default(TAtlasTrackerTarget), '', nil, mIndex);
  Assert.AreEqual(-1, mIndex, 'keine Verbindung');
  Assert.AreEqual(0, Integer(Length(mChoices)));
  mChoices := TAtlasNewIssuePlan.ChoicesFor(TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub,
    'https://github.com', 'a/b', ''), '', '', mIndex);
  Assert.AreEqual(1, Integer(Length(mChoices)), 'ohne issues.connections nur das Projekt');
  Assert.AreEqual(0, mIndex);
  mChoices := nil;
end;

procedure TAtlasNewIssuePlanTests.SameTrackerTemplatesAndPages;
var
  mGitHub, mOther: TAtlasTrackerTarget;
begin
  mGitHub := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'a/b', '');
  mOther := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://GitHub.com', 'A/B', '');
  Assert.IsTrue(TAtlasNewIssuePlan.SameTracker(mGitHub, mOther));
  mOther.Project := 'a/c';
  Assert.IsFalse(TAtlasNewIssuePlan.SameTracker(mGitHub, mOther));
  Assert.IsTrue(TAtlasNewIssuePlan.TemplatesPossible(True, True, mGitHub));
  Assert.IsFalse(TAtlasNewIssuePlan.TemplatesPossible(False, True, mGitHub), 'ohne Projekt');
  Assert.IsFalse(TAtlasNewIssuePlan.TemplatesPossible(True, False, mGitHub), 'abgeschaltet');
  Assert.IsFalse(TAtlasNewIssuePlan.TemplatesPossible(True, True, TAtlasTrackerTarget.Create(
    TAtlasTrackerTarget.cYouTrack, 'https://yt', 'ATL', '')), 'nur GitHub');
  Assert.IsTrue(TAtlasNewIssuePlan.Opens('HTTPS://github.com/a/b/issues/1'));
  Assert.IsFalse(TAtlasNewIssuePlan.Opens('file:///C:/Temp/issue.html'));
  Assert.IsFalse(TAtlasNewIssuePlan.Opens(''));
end;

procedure TAtlasNewIssuePlanTests.ResultTextPerOutcome;
var
  mResult: TAtlasNewIssueResult;
begin
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NoToken);
  Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.NoToken, ['https://yt.local']),
    TAtlasNewIssueRules.ResultTextOf(mResult, 'ATL', 'https://yt.local'));
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.ProjectUnknown);
  Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.ProjectUnknown, ['ATL']),
    TAtlasNewIssueRules.ResultTextOf(mResult, 'ATL', ''));
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Invalid);
  mResult.TrackerMessage := 'Validation Failed';
  Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Invalid, ['Validation Failed']),
    TAtlasNewIssueRules.ResultTextOf(mResult, '', ''));
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Unreachable);
  Assert.AreEqual(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.Unreachable),
    TAtlasNewIssueRules.ResultTextOf(mResult, '', ''));
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Created);
  mResult.Key := '#12';
  Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Created, ['#12']),
    TAtlasNewIssueRules.ResultTextOf(mResult, '', ''));
  mResult.Dropped.Milestone := True;
  Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Dropped, ['#12',
    TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.DroppedMilestone)]),
    TAtlasNewIssueRules.ResultTextOf(mResult, '', ''));
end;

procedure TAtlasNewIssuePlanTests.ResultTextNamesStatusAndCause;
var
  mResult: TAtlasNewIssueResult;
begin
  Assert.AreEqual(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.NotConfigured), TAtlasNewIssueRules.ResultTextOf(
    TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured), '', ''));
  Assert.AreEqual(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.Unreadable), TAtlasNewIssueRules.ResultTextOf(
    TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Unreadable), '', ''));
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Rejected);
  mResult.HttpStatus := 422;
  Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Rejected, [422]),
    TAtlasNewIssueRules.ResultTextOf(mResult, '', ''));
  Assert.IsTrue(Pos('422', TAtlasNewIssueRules.ResultTextOf(mResult, '', '')) > 0);
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.ServerError);
  mResult.HttpStatus := 502;
  Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.ServerError, [502]),
    TAtlasNewIssueRules.ResultTextOf(mResult, '', ''));
  Assert.IsTrue(Pos('502', TAtlasNewIssueRules.ResultTextOf(mResult, '', '')) > 0);
end;

procedure TAtlasNewIssuePlanTests.DroppedTextListsParts;
var
  mDropped: TAtlasGitHubDropped;
begin
  mDropped := TAtlasGitHubDropped.Empty;
  Assert.AreEqual('', TAtlasNewIssueRules.DroppedText(mDropped));
  mDropped.Projects := TArray<string>.Create('Atlas 2.6', 'Roadmap');
  Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.DroppedProjects, ['Atlas 2.6, Roadmap']),
    TAtlasNewIssueRules.DroppedText(mDropped));
  mDropped.Milestone := True;
  mDropped.IssueType := True;
  Assert.AreEqual(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.DroppedMilestone) + ', ' +
    TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.DroppedType) + ', ' +
    TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.DroppedProjects, ['Atlas 2.6, Roadmap']),
    TAtlasNewIssueRules.DroppedText(mDropped));
end;

procedure TAtlasNewIssuePlanTests.RulesAnswerForDialog;
var
  mRules: IAtlasNewIssueRules;
  mForm: TAtlasIssueForm;
  mLink: TAtlasIssueFormLink;
  mField: TAtlasGitHubIssueField;
begin
  mRules := TAtlasNewIssueRules.Create;
  Assert.IsTrue(TAtlasIssueForms.Parse(TAtlasIssueFormFile.Create('w.md', '## Was fehlt?'), mForm));
  Assert.AreEqual('## Was fehlt?', mRules.Body(mForm, nil));
  Assert.AreEqual('Absturz', mRules.TitleOf(TAtlasIssueForm.Empty, 'Absturz'));
  Assert.AreEqual(0, Integer(Length(mRules.Missing(mForm, nil))));
  Assert.AreEqual(0, Integer(Length(mRules.Prefill(mForm, nil, Default(TAtlasIssueFormFacts)))));
  Assert.AreEqual(0, Integer(Length(mRules.LinkFields(mForm, nil))));
  mLink := TAtlasIssueFormLink.Empty;
  mLink.Repository := 'https://github.com/beispiel/atlas';
  Assert.AreEqual('https://github.com/beispiel/atlas/issues/new', mRules.BrowserUrl(mLink));
  Assert.IsTrue(mRules.RepositoryPage(TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com',
    'beispiel/atlas', '')).StartsWith('https://github.com/beispiel'));
  Assert.AreEqual('', mRules.RepositoryPage(TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub,
    'https://github.com', 'atlas', '')), 'ohne Besitzer keine Seite');
  Assert.AreEqual('Beschreibung', mRules.Compose('Beschreibung', 'x := 1;', False));
  Assert.IsTrue(mRules.Compose('Beschreibung', 'x := 1;', True).StartsWith('Beschreibung' + #10#10));
  Assert.IsTrue(Pos('x := 1;', mRules.Compose('Beschreibung', 'x := 1;', True)) > 0);
  mField := Default(TAtlasGitHubIssueField);
  mField.Kind := TAtlasIssueFieldKind.Number;
  Assert.IsTrue(mRules.ValidValue(mField, '12'));
  Assert.IsFalse(mRules.ValidValue(mField, 'zwölf'));
  Assert.AreEqual(TAtlasNewIssueMessages.Text(TAtlasNewIssueMessageId.Unreadable),
    mRules.ResultText(TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Unreadable), '', ''));
end;

procedure TAtlasNewIssuePlanTests.RulesFindBugTypeAndForm;
var
  mRules: IAtlasNewIssueRules;
  mWish, mBug: TAtlasIssueForm;
begin
  mRules := TAtlasNewIssueRules.Create;
  Assert.AreEqual('Bug', mRules.BugType(TArray<string>.Create('Task', 'Bug')));
  Assert.AreEqual('', mRules.BugType(TArray<string>.Create('Task')), 'kein Typ für Fehler');
  mWish := TAtlasIssueForm.Empty;
  mWish.Name := 'Wunsch';
  mBug := TAtlasIssueForm.Empty;
  mBug.Name := 'Fehler';
  Assert.AreEqual(1, mRules.BugForm([mWish, mBug]));
  Assert.AreEqual(-1, mRules.BugForm([mWish]), 'keine Vorlage für Fehler');
end;

procedure TAtlasNewIssuePlanTests.HintsKnowProjectVersionAndRoots;
var
  mSetup: TAtlasNewIssueSetup;
begin
  mSetup := TAtlasNewIssueSetup.Empty;
  Assert.IsTrue(mSetup.HintRules = nil, 'ohne AddHints keine Hinweise');
  mSetup.Facts.Version := '2.6.0';
  TAtlasNewIssuePlan.AddHints(mSetup, '/arbeit/kunden/Kunden.dproj'.Replace('/', PathDelim), '1.4.0.0', '/arbeit');
  Assert.IsTrue(mSetup.HintRules <> nil);
  Assert.AreEqual('2.6.0', mSetup.HintFacts.AtlasVersion);
  Assert.AreEqual('Kunden', mSetup.HintFacts.ProjectName);
  Assert.AreEqual('1.4.0.0', mSetup.HintFacts.ProjectVersion);
  Assert.AreEqual('/arbeit|/arbeit/kunden', string.Join('|', mSetup.HintFacts.Roots).Replace(PathDelim, '/'));
  TAtlasNewIssuePlan.AddHints(mSetup, '', '', '');
  Assert.AreEqual('', mSetup.HintFacts.ProjectName);
  Assert.AreEqual(0, Integer(Length(mSetup.HintFacts.Roots)), 'ohne Projekt und Arbeitskopie');
end;

procedure TAtlasNewIssuePlanTests.SimilarTextNamesKeyTitleAndState;
var
  mSimilar: TAtlasNewIssueSimilar;
begin
  mSimilar := Default(TAtlasNewIssueSimilar);
  mSimilar.Key := '#812';
  mSimilar.Title := 'Zugriffsverletzung beim Schließen';
  Assert.AreEqual('#812 Zugriffsverletzung beim Schließen', mSimilar.Text);
  mSimilar.State := 'open';
  Assert.AreEqual('#812 Zugriffsverletzung beim Schließen (open)', mSimilar.Text);
end;

procedure TAtlasNewIssuePlanTests.LockNamesChosenProject;
var
  mTarget: TAtlasTrackerTarget;
  mRights: IAtlasTrackerRights;
begin
  mTarget := TAtlasTrackerTarget.Create('youtrack', 'https://yt.firma.local', 'KASSE', '');
  mRights := TDeniedRights.Create([TAtlasTrackerRight.CreateIssue]);
  Assert.AreEqual('CreateIssue@KASSE', TAtlasNewIssuePlan.LockOf(mRights, mTarget));
  mRights := TDeniedRights.Create([TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.Comment]);
  Assert.AreEqual('', TAtlasNewIssuePlan.LockOf(mRights, mTarget), 'andere Rechte zählen nicht');
  Assert.AreEqual('', TAtlasNewIssuePlan.LockOf(nil, mTarget), 'unbekannt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewIssuePlanTests);

end.
