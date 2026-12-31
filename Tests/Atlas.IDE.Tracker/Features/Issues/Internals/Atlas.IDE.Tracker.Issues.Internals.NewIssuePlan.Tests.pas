unit Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan.Tests;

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
    /// <summary>OwnText (#3805): Version und IDE aus der Vorbelegung fallen weg, Befund und Code bleiben.</summary>
    [Test]
    procedure RulesKeepFindingInOwnText;
    /// <summary>Vorwahl „Fehler“ des Dialogs (#2643): Typ und Vorlage nach Namen, sonst nichts.</summary>
    [Test]
    procedure RulesFindBugTypeAndForm;
    /// <summary>Ein ähnliches Issue als Text: Kennung, Titel und Zustand, ohne Zustand keine Klammer.</summary>
    [Test]
    procedure SimilarTextNamesKeyTitleAndState;
    /// <summary>Gleich heißt: Die Zeile im Dialog sähe genauso aus.</summary>
    [Test]
    procedure SimilarIsSameOnlyWithAllShownParts;
    [Test]
    procedure HintsKnowProjectVersionAndRoots;
    /// <summary>Zwei Dialoge: Der zweite öffnet erst, wenn der erste zu ist, in der Reihenfolge der Aufträge.</summary>
    [Test]
    procedure DialogsWaitForTheirTurn;
    /// <summary>Scheitert ein Dialog, kommt der nächste trotzdem dran; nach Clear wartet keiner mehr.</summary>
    [Test]
    procedure FailedDialogKeepsTheOthers;
    /// <summary>#2437: „Anlegen“ braucht das Recht im gewählten Projekt, nicht im Projekt des Trackers.</summary>
    [Test]
    procedure LockNamesChosenProject;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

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

procedure TAtlasNewIssuePlanTests.RulesKeepFindingInOwnText;
var
  mRules: IAtlasNewIssueRules;
  mForm: TAtlasIssueForm;
  mFacts: TAtlasIssueFormFacts;
  mMappings: TAtlasIssueFormMappings;
begin
  mRules := TAtlasNewIssueRules.Create;
  Assert.IsTrue(TAtlasIssueForms.Parse(TAtlasIssueFormFile.Create('f.yml', 'name: Fehler'#10'body:'#10 +
    '  - type: textarea'#10'    id: umgebung'#10'    attributes:'#10'      label: Umgebung'#10 +
    '  - type: textarea'#10'    id: log'#10'    attributes:'#10'      label: Log'#10), mForm));
  mFacts := Default(TAtlasIssueFormFacts);
  mFacts.Version := '2.6.0';
  mFacts.Ide := 'Delphi 13 (64-Bit-IDE)';
  mFacts.Finding := 'Rabatt ist falsch';
  mFacts.Code := 'X := 1;';
  mMappings := TAtlasIssueForms.ParseMapping('umgebung=Atlas {version}, {ide}; log={log}');
  Assert.AreEqual('### Umgebung'#10#10'_No response_'#10#10'### Log'#10#10'Rabatt ist falsch'#10#10'```pascal'#10 +
    'X := 1;'#10'```', mRules.OwnText(mForm, '', mRules.Prefill(mForm, mMappings, mFacts), mMappings, mFacts));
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

procedure TAtlasNewIssuePlanTests.SimilarIsSameOnlyWithAllShownParts;
var
  mSimilar, mOther: TAtlasNewIssueSimilar;
begin
  mSimilar := Default(TAtlasNewIssueSimilar);
  mSimilar.Key := '#812';
  mSimilar.Title := 'Absturz';
  mSimilar.State := 'open';
  mSimilar.Created := EncodeDate(2026, 12, 1);
  mOther := mSimilar;
  Assert.IsTrue(mSimilar.SameAs(mOther));
  mOther.Key := '#813';
  Assert.IsFalse(mSimilar.SameAs(mOther), 'Kennung');
  mOther := mSimilar;
  mOther.Title := 'Absturz beim Start';
  Assert.IsFalse(mSimilar.SameAs(mOther), 'Titel');
  mOther := mSimilar;
  mOther.State := 'closed';
  Assert.IsFalse(mSimilar.SameAs(mOther), 'Zustand');
  mOther := mSimilar;
  mOther.Resolved := True;
  Assert.IsFalse(mSimilar.SameAs(mOther), 'erledigt');
  mOther := mSimilar;
  mOther.Created := EncodeDate(2026, 12, 2);
  Assert.IsFalse(mSimilar.SameAs(mOther), 'angelegt');
end;

procedure TAtlasNewIssuePlanTests.DialogsWaitForTheirTurn;
var
  mTurns: TAtlasNewIssueTurns;
  mLog: TStringList;
begin
  mTurns := Default(TAtlasNewIssueTurns);
  mLog := TStringList.Create;
  try
    mTurns.Run(
      procedure
      begin
        mLog.Add('1 auf');
        mTurns.Run(
          procedure
          begin
            mLog.Add('2');
          end);
        mTurns.Run(
          procedure
          begin
            mLog.Add('3');
          end);
        mLog.Add('1 zu');
      end);
    Assert.AreEqual('1 auf,1 zu,2,3', mLog.CommaText.Replace('"', ''));
    mTurns.Run(
      procedure
      begin
        mLog.Add('4');
      end);
    Assert.AreEqual(5, mLog.Count, 'danach wieder sofort');
  finally
    mLog.Free;
  end;
end;

procedure TAtlasNewIssuePlanTests.FailedDialogKeepsTheOthers;
var
  mTurns: TAtlasNewIssueTurns;
  mLog: TStringList;
begin
  mTurns := Default(TAtlasNewIssueTurns);
  mLog := TStringList.Create;
  try
    try
      mTurns.Run(
        procedure
        begin
          mTurns.Run(
            procedure
            begin
              mLog.Add('gewartet');
            end);
          raise EInvalidOpException.Create('Dialog');
        end);
      Assert.Fail('die Ausnahme bleibt beim Aufrufer');
    except
      on EInvalidOpException do
      begin
        Assert.AreEqual(0, mLog.Count);
      end;
    end;
    mTurns.Run(
      procedure
      begin
        mLog.Add('neu');
      end);
    Assert.AreEqual('gewartet,neu', mLog.CommaText);
    mLog.Clear;
    mTurns.Run(
      procedure
      begin
        mTurns.Run(
          procedure
          begin
            mLog.Add('verfällt');
          end);
        mTurns.Clear;
      end);
    Assert.AreEqual(0, mLog.Count, 'beim Entladen');
  finally
    mLog.Free;
  end;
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
