/// <summary>Tests der Auskunft über Rechte im Issue-Tracker (#2437): Zwischenspeicher, eigene Issues, Tooltips.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.Rights.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.Rights;

type
  /// <summary>Wann die Rechte einer Verbindung neu gelesen werden und was bis dahin gilt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerRightsCacheTests = class
  strict private const
    /// <summary>Kennung der Verbindung.</summary>
    cId = 'youtrack|https://beispiel';
    /// <summary>Zeitpunkt der ersten Antwort.</summary>
    cLoaded = 1000;
  strict private
    /// <summary>Zwischenspeicher des Tests.</summary>
    FCache: TAtlasTrackerRightsCache;
    /// <summary>Ist etwas über die Verbindung bekannt?</summary>
    function Known: Boolean;
    /// <summary>Erste Antwort zum Zeitpunkt cLoaded: Kommentieren überall.</summary>
    procedure LoadFirst;
  public
    /// <summary>Leerer Zwischenspeicher.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt ihn frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die erste Frage holt die Rechte, weitere während der Abfrage nicht.</summary>
    [Test]
    procedure FirstAskReadsOnce;
    /// <summary>Gelesene Rechte gelten eine halbe Stunde, alte gelten weiter, bis die neuen da sind.</summary>
    [Test]
    procedure KeepsRightsUntilNewOnesArrive;
    /// <summary>Nach einem Fehler gilt der alte Stand, der nächste Versuch kommt früher.</summary>
    [Test]
    procedure FailureKeepsRightsAndRetriesSooner;
    /// <summary>„Aktualisieren“ liest beim nächsten Fragen neu, aber nicht zweimal in wenigen Sekunden.</summary>
    [Test]
    procedure ReloadReadsAgainButNotTwice;
    /// <summary>Nach einem Fehler (kein Token) liest „Aktualisieren“ sofort neu.</summary>
    [Test]
    procedure ReloadAfterFailureReadsAtOnce;
    /// <summary>„Aktualisieren“ während einer Abfrage startet keine zweite.</summary>
    [Test]
    procedure ReloadWhileReadingStartsNothing;
    /// <summary>Ohne Kennung (kein Server) wird nie gelesen.</summary>
    [Test]
    procedure WithoutIdNothingIsRead;
    /// <summary>Anderer Zugang: Der alte Stand ist weg, auch nach einem Fehler, und wird sofort neu gelesen.</summary>
    [Test]
    procedure ClearForgets;
  end;

  /// <summary>Erlaubt oder gesperrt samt Grund.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerRightsPlanTests = class
  strict private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: TAtlasLanguage;
    /// <summary>Rechte in ATL: anlegen ja, bearbeiten nur eigene Issues, kommentieren nein; Benutzer anna.</summary>
    FRights: TAtlasTrackerRights;
  public
    /// <summary>Rechte belegen, Englisch.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück, Rechte frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Unbekannt und vorhanden heißt erlaubt, fehlend gesperrt.</summary>
    [Test]
    procedure OnlyMissingRightLocks;
    /// <summary>Nur eigene Issues: am eigenen erlaubt, am fremden gesperrt, bei unbekanntem Autor oder Benutzer
    /// erlaubt.</summary>
    [Test]
    procedure OwnIssueIsAllowed;
    /// <summary>Ob ein fremdes Issue gemeint ist, sagt nur eine Frage zum Issue: Beim Projekt bleibt es
    /// erlaubt.</summary>
    [Test]
    procedure ProjectAskCannotTellOwner;
    /// <summary>Der Tooltip nennt Recht und Projekt in beiden Sprachen.</summary>
    [Test]
    procedure HintNamesRightAndProject;
    /// <summary>GitHub nennt die nötige Rolle statt eines Rechts.</summary>
    [Test]
    procedure HintNamesRoleForGitHub;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.TestSupport;

/// <summary>Frage zum Issue ATL-7, angelegt von AAuthor.</summary>
function IssueOf(const AAuthor: string): TAtlasTrackerRightAsk;
begin
  Result := TAtlasTrackerRightAsk.ForIssue(YouTrackTarget, 'ATL-7', AAuthor);
end;

{ TAtlasTrackerRightsCacheTests }

procedure TAtlasTrackerRightsCacheTests.Setup;
begin
  FCache := TAtlasTrackerRightsCache.Create;
end;

procedure TAtlasTrackerRightsCacheTests.TearDown;
begin
  FCache.Free;
end;

function TAtlasTrackerRightsCacheTests.Known: Boolean;
begin
  Result := TAtlasTrackerRight.Comment in FCache.RightsOf(cId).Reported;
end;

procedure TAtlasTrackerRightsCacheTests.LoadFirst;
var
  mRights: TAtlasTrackerRights;
begin
  Assert.IsTrue(FCache.TakeDue(cId, 0));
  mRights := TAtlasTrackerRights.Unknown;
  mRights.Reported := [TAtlasTrackerRight.Comment];
  FCache.Loaded(cId, mRights, cLoaded);
end;

procedure TAtlasTrackerRightsCacheTests.FirstAskReadsOnce;
begin
  Assert.IsTrue(FCache.TakeDue(cId, 0));
  Assert.IsFalse(FCache.TakeDue(cId, 1), 'läuft schon');
  Assert.IsTrue(FCache.TakeDue('andere', 1));
  Assert.IsFalse(Known);
end;

procedure TAtlasTrackerRightsCacheTests.KeepsRightsUntilNewOnesArrive;
begin
  LoadFirst;
  Assert.IsTrue(Known);
  Assert.IsFalse(FCache.TakeDue(cId, cLoaded + TAtlasTrackerRightsCache.cKeepMs - 1));
  Assert.IsTrue(FCache.TakeDue(cId, cLoaded + TAtlasTrackerRightsCache.cKeepMs));
  Assert.IsTrue(Known, 'während der Abfrage');
  FCache.Loaded(cId, TAtlasTrackerRights.Unknown, cLoaded + TAtlasTrackerRightsCache.cKeepMs);
  Assert.IsFalse(Known, 'neuer Stand');
end;

procedure TAtlasTrackerRightsCacheTests.FailureKeepsRightsAndRetriesSooner;
var
  mFailed: UInt64;
begin
  LoadFirst;
  mFailed := cLoaded + TAtlasTrackerRightsCache.cKeepMs;
  Assert.IsTrue(FCache.TakeDue(cId, mFailed));
  FCache.Failed(cId, mFailed);
  Assert.IsTrue(Known);
  Assert.IsFalse(FCache.TakeDue(cId, mFailed + TAtlasTrackerRightsCache.cRetryMs - 1));
  Assert.IsTrue(FCache.TakeDue(cId, mFailed + TAtlasTrackerRightsCache.cRetryMs));
  Assert.IsTrue(TAtlasTrackerRightsCache.cRetryMs < TAtlasTrackerRightsCache.cKeepMs);
end;

procedure TAtlasTrackerRightsCacheTests.ReloadReadsAgainButNotTwice;
begin
  LoadFirst;
  FCache.Expire(cId, cLoaded + TAtlasTrackerRightsCache.cReloadMs - 1);
  Assert.IsFalse(FCache.TakeDue(cId, cLoaded + TAtlasTrackerRightsCache.cReloadMs - 1), 'eben erst gelesen');
  FCache.Expire(cId, cLoaded + TAtlasTrackerRightsCache.cReloadMs);
  Assert.IsTrue(Known, 'alter Stand gilt weiter');
  Assert.IsTrue(FCache.TakeDue(cId, cLoaded + TAtlasTrackerRightsCache.cReloadMs));
end;

procedure TAtlasTrackerRightsCacheTests.ReloadAfterFailureReadsAtOnce;
begin
  Assert.IsTrue(FCache.TakeDue(cId, 0));
  FCache.Failed(cId, 1);
  Assert.IsFalse(FCache.TakeDue(cId, 2));
  FCache.Expire(cId, 2);
  Assert.IsTrue(FCache.TakeDue(cId, 2));
end;

procedure TAtlasTrackerRightsCacheTests.ReloadWhileReadingStartsNothing;
begin
  Assert.IsTrue(FCache.TakeDue(cId, 0));
  FCache.Expire(cId, TAtlasTrackerRightsCache.cReloadMs);
  Assert.IsFalse(FCache.TakeDue(cId, TAtlasTrackerRightsCache.cReloadMs));
  FCache.Expire('nie gefragt', TAtlasTrackerRightsCache.cReloadMs);
  Assert.IsTrue(FCache.TakeDue('nie gefragt', TAtlasTrackerRightsCache.cReloadMs));
end;

procedure TAtlasTrackerRightsCacheTests.WithoutIdNothingIsRead;
begin
  Assert.IsFalse(FCache.TakeDue('', 0));
  Assert.IsTrue(FCache.RightsOf('').Reported = []);
end;

procedure TAtlasTrackerRightsCacheTests.ClearForgets;
begin
  LoadFirst;
  FCache.Clear;
  Assert.IsFalse(Known);
  Assert.IsTrue(FCache.TakeDue(cId, cLoaded + 1));
  FCache.Failed(cId, cLoaded + 2);
  Assert.IsFalse(Known, 'nicht lesbar heißt erlaubt');
end;

{ TAtlasTrackerRightsPlanTests }

procedure TAtlasTrackerRightsPlanTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
  FRights := TAtlasTrackerRights.Unknown;
  FRights.Reported := [TAtlasTrackerRight.CreateIssue, TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.Comment];
  FRights.OnOwnIssues := [TAtlasTrackerRight.UpdateIssue];
  FRights.Projects := TArray<string>.Create('ATL');
  FRights.Grants[TAtlasTrackerRight.CreateIssue].Projects := TArray<string>.Create('ATL');
  FRights.Me := 'anna';
end;

procedure TAtlasTrackerRightsPlanTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
  FRights := TAtlasTrackerRights.Unknown;
end;

procedure TAtlasTrackerRightsPlanTests.OnlyMissingRightLocks;
begin
  Assert.IsTrue(TAtlasTrackerRightsPlan.Can(FRights, IssueOf('ben'), TAtlasTrackerRight.CreateIssue), 'vorhanden');
  Assert.IsTrue(TAtlasTrackerRightsPlan.Can(FRights, IssueOf('ben'), TAtlasTrackerRight.LogTime), 'unbekannt');
  Assert.IsFalse(TAtlasTrackerRightsPlan.Can(FRights, IssueOf('ben'), TAtlasTrackerRight.Comment), 'fehlt');
  Assert.IsFalse(TAtlasTrackerRightsPlan.Can(FRights, IssueOf('anna'), TAtlasTrackerRight.Comment),
    'fehlt auch am eigenen Issue');
end;

procedure TAtlasTrackerRightsPlanTests.OwnIssueIsAllowed;
begin
  Assert.IsTrue(TAtlasTrackerRightsPlan.Can(FRights, IssueOf('Anna'), TAtlasTrackerRight.UpdateIssue), 'eigenes');
  Assert.IsFalse(TAtlasTrackerRightsPlan.Can(FRights, IssueOf('ben'), TAtlasTrackerRight.UpdateIssue), 'fremdes');
  Assert.IsTrue(TAtlasTrackerRightsPlan.Can(FRights, IssueOf(''), TAtlasTrackerRight.UpdateIssue), 'Autor unbekannt');
  FRights.Me := '';
  Assert.IsTrue(TAtlasTrackerRightsPlan.Can(FRights, IssueOf('ben'), TAtlasTrackerRight.UpdateIssue),
    'Benutzer unbekannt');
end;

procedure TAtlasTrackerRightsPlanTests.ProjectAskCannotTellOwner;
begin
  Assert.IsTrue(TAtlasTrackerRightsPlan.Can(FRights, TAtlasTrackerRightAsk.ForProject(YouTrackTarget, 'ATL'),
    TAtlasTrackerRight.UpdateIssue));
end;

procedure TAtlasTrackerRightsPlanTests.HintNamesRightAndProject;
begin
  Assert.AreEqual('', TAtlasTrackerRightsPlan.Hint(FRights, IssueOf('anna'), TAtlasTrackerRight.UpdateIssue));
  Assert.AreEqual('No permission “Create Comment” in ATL',
    TAtlasTrackerRightsPlan.Hint(FRights, IssueOf('ben'), TAtlasTrackerRight.Comment));
  Assert.AreEqual('No permission “Update Issue” in ATL (only for your own issues)',
    TAtlasTrackerRightsPlan.Hint(FRights, IssueOf('ben'), TAtlasTrackerRight.UpdateIssue));
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Kein Recht „Kommentar schreiben“ in ATL',
    TAtlasTrackerRightsPlan.Hint(FRights, IssueOf('ben'), TAtlasTrackerRight.Comment));
  Assert.AreEqual('Kein Recht „Issue bearbeiten“ in ATL (nur an eigenen Issues)',
    TAtlasTrackerRightsPlan.Hint(FRights, IssueOf('ben'), TAtlasTrackerRight.UpdateIssue));
end;

procedure TAtlasTrackerRightsPlanTests.HintNamesRoleForGitHub;
var
  mAsk: TAtlasTrackerRightAsk;
begin
  // GitHub sagt nichts zum Anlegen.
  FRights.Reported := [TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.UpdateProject];
  FRights.Projects := TArray<string>.Create('beispiel/atlas');
  mAsk := TAtlasTrackerRightAsk.ForIssue(GitHubTarget, '#7', 'ben');
  Assert.AreEqual('No permission “Triage” in beispiel/atlas (only for your own issues)',
    TAtlasTrackerRightsPlan.Hint(FRights, mAsk, TAtlasTrackerRight.UpdateIssue));
  Assert.AreEqual('No permission “Write” in beispiel/atlas',
    TAtlasTrackerRightsPlan.Hint(FRights, mAsk, TAtlasTrackerRight.UpdateProject));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerRightsCacheTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerRightsPlanTests);

end.
