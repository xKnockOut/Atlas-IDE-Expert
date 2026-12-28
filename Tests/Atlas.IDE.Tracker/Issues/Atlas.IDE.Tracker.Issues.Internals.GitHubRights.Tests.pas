/// <summary>Tests der Rechte in GitHub (#2437): permissions des Repositorys und Fehler.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubRights.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Lesen aus GET …/repos/&lt;owner/repo&gt; gegen feste Antworten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubRightsTests = class
  strict private
    /// <summary>Fester Server.</summary>
    FServer: TFakeTransport;
    /// <summary>Hält FServer.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Zuletzt gelesene Rechte.</summary>
    FRights: TAtlasTrackerRights;
    /// <summary>Fehler des letzten Lesens.</summary>
    FError: TAtlasCiFetchError;
    /// <summary>Das Repository antwortet mit "permissions": APermissions; gelesen wird sofort.</summary>
    procedure LoadPermissions(const APermissions: string);
    /// <summary>AExpected ist der gelesene Stand von ARight im Repository.</summary>
    procedure CheckState(AExpected: TAtlasTrackerRightState; ARight: TAtlasTrackerRight);
  public
    /// <summary>Neuer Server ohne Antworten (404).</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Antworten und Rechte frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Nur Lesen: Bearbeiten nur an eigenen Issues, Verknüpfen, Labels und Meilensteine gar nicht.</summary>
    [Test]
    procedure ReaderMayOnlyEditOwnIssues;
    /// <summary>Triage reicht für Issues, nicht für Meilensteine.</summary>
    [Test]
    procedure TriageMayEditIssues;
    /// <summary>Schreibrecht (bei älteren Servern ohne "triage") reicht für alles.</summary>
    [Test]
    [TestCase('Schreiben', '{"pull":true;"push":true}')]
    [TestCase('Verwalten', '{"pull":true;"maintain":true}')]
    [TestCase('Administrator', '{"admin":true}')]
    procedure WriterMayEverything(const APermissions: string);
    /// <summary>Nennt der Server "triage" nicht, sagt die Antwort ohne Schreibrecht nichts über Issues.</summary>
    [Test]
    procedure MissingTriageStaysUnknown;
    /// <summary>In einem archivierten Repository schreibt niemand, auch nicht an eigenen Issues.</summary>
    [Test]
    procedure ArchivedIsReadOnly;
    /// <summary>Kommentare, Anhänge und Zeiten kennt die Antwort nicht.</summary>
    [Test]
    procedure CommentsStayUnknown;
    /// <summary>Ohne "permissions" (kein Token) ist nichts bekannt.</summary>
    [Test]
    procedure WithoutPermissionsNothingIsKnown;
    /// <summary>Fehler des Servers und ungültige Antworten.</summary>
    [Test]
    procedure ErrorsFail;
    /// <summary>Der Anbieter bietet das Lesen an; die Rechte gelten je Repository.</summary>
    [Test]
    procedure ProviderOffersRights;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Internals.GitHubRights;

const
  /// <summary>Adresse des Repositorys aus GitHubTarget.</summary>
  cRepository = 'https://api.github.com/repos/beispiel/atlas';

{ TAtlasGitHubRightsTests }

procedure TAtlasGitHubRightsTests.Setup;
begin
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FRights := TAtlasTrackerRights.Unknown;
end;

procedure TAtlasGitHubRightsTests.TearDown;
begin
  FTransport := nil;
  FServer := nil;
  FRights := TAtlasTrackerRights.Unknown;
end;

procedure TAtlasGitHubRightsTests.LoadPermissions(const APermissions: string);
begin
  FServer.Answer(cRepository, 200, '{"full_name":"beispiel/atlas","permissions":' + APermissions + '}');
  Assert.IsTrue(TAtlasGitHubRights.Load(TAtlasTrackerCall.Create(GitHubTarget, FTransport, 1000), FRights, FError));
  Assert.AreEqual(cRepository, string.Join(' ', FServer.Calls));
end;

procedure TAtlasGitHubRightsTests.CheckState(AExpected: TAtlasTrackerRightState; ARight: TAtlasTrackerRight);
begin
  Assert.AreEqual(Ord(AExpected), Ord(FRights.StateOf('beispiel/atlas', ARight)), IntToStr(Ord(ARight)));
end;

procedure TAtlasGitHubRightsTests.ReaderMayOnlyEditOwnIssues;
begin
  LoadPermissions('{"admin":false,"maintain":false,"push":false,"triage":false,"pull":true}');
  CheckState(TAtlasTrackerRightState.OwnOnly, TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.OwnOnly, TAtlasTrackerRight.UpdatePrivate);
  CheckState(TAtlasTrackerRightState.Denied, TAtlasTrackerRight.LinkIssue);
  CheckState(TAtlasTrackerRightState.Denied, TAtlasTrackerRight.SetTag);
  CheckState(TAtlasTrackerRightState.Denied, TAtlasTrackerRight.UpdateProject);
end;

procedure TAtlasGitHubRightsTests.TriageMayEditIssues;
begin
  LoadPermissions('{"admin":false,"maintain":false,"push":false,"triage":true,"pull":true}');
  CheckState(TAtlasTrackerRightState.Granted, TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Granted, TAtlasTrackerRight.UpdatePrivate);
  CheckState(TAtlasTrackerRightState.Granted, TAtlasTrackerRight.SetTag);
  CheckState(TAtlasTrackerRightState.Granted, TAtlasTrackerRight.LinkIssue);
  CheckState(TAtlasTrackerRightState.Denied, TAtlasTrackerRight.UpdateProject);
end;

procedure TAtlasGitHubRightsTests.WriterMayEverything(const APermissions: string);
begin
  LoadPermissions(APermissions.Replace(';', ','));
  CheckState(TAtlasTrackerRightState.Granted, TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Granted, TAtlasTrackerRight.LinkIssue);
  CheckState(TAtlasTrackerRightState.Granted, TAtlasTrackerRight.UpdateProject);
end;

procedure TAtlasGitHubRightsTests.MissingTriageStaysUnknown;
begin
  LoadPermissions('{"admin":false,"push":false,"pull":true}');
  CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRight.UpdatePrivate);
  CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRight.LinkIssue);
  CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRight.SetTag);
  CheckState(TAtlasTrackerRightState.Denied, TAtlasTrackerRight.UpdateProject);
end;

procedure TAtlasGitHubRightsTests.ArchivedIsReadOnly;
var
  mRight: TAtlasTrackerRight;
begin
  FServer.Answer(cRepository, 200, '{"archived":true,"permissions":{"admin":true,"push":true,"pull":true}}');
  Assert.IsTrue(TAtlasGitHubRights.Load(TAtlasTrackerCall.Create(GitHubTarget, FTransport, 1000), FRights, FError));
  for mRight := Low(TAtlasTrackerRight) to High(TAtlasTrackerRight) do
  begin
    CheckState(TAtlasTrackerRightState.Denied, mRight);
  end;
  FServer.Answer(cRepository, 200, '{"archived":true}');
  Assert.IsTrue(TAtlasGitHubRights.Load(TAtlasTrackerCall.Create(GitHubTarget, FTransport, 1000), FRights, FError));
  CheckState(TAtlasTrackerRightState.Denied, TAtlasTrackerRight.Comment);
end;

procedure TAtlasGitHubRightsTests.CommentsStayUnknown;
begin
  LoadPermissions('{"pull":true}');
  CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRight.CreateIssue);
  CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRight.Comment);
  CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRight.LogTime);
  CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRight.Attach);
end;

procedure TAtlasGitHubRightsTests.WithoutPermissionsNothingIsKnown;
begin
  LoadPermissions('null');
  Assert.IsTrue(FRights.Reported = []);
end;

procedure TAtlasGitHubRightsTests.ErrorsFail;
var
  mCall: TAtlasTrackerCall;
begin
  mCall := TAtlasTrackerCall.Create(GitHubTarget, FTransport, 1000);
  Assert.IsFalse(TAtlasGitHubRights.Load(mCall, FRights, FError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotFound), Ord(FError));
  FServer.Answer(cRepository, 200, '[]');
  Assert.IsFalse(TAtlasGitHubRights.Load(mCall, FRights, FError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(FError));
  mCall.Transport := nil;
  Assert.IsFalse(TAtlasGitHubRights.Load(mCall, FRights, FError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(FError));
end;

procedure TAtlasGitHubRightsTests.ProviderOffersRights;
var
  mProvider: IAtlasTrackerProvider;
  mReader: IAtlasTrackerRightsReader;
  mOther: TAtlasTrackerTarget;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerRightsReader, mReader));
  mOther := GitHubTarget;
  mOther.Project := 'beispiel/web';
  Assert.AreNotEqual(mReader.RightsId(GitHubTarget), mReader.RightsId(mOther), 'ein Stand je Repository');
  mOther.Project := 'Beispiel/Atlas';
  Assert.AreEqual(mReader.RightsId(GitHubTarget), mReader.RightsId(mOther), 'ohne Groß-/Kleinschreibung');
  mOther.Project := '';
  Assert.AreEqual('', mReader.RightsId(mOther));
  FServer.Answer(cRepository, 200, '{"permissions":{"pull":true}}');
  Assert.IsTrue(mReader.ReadRights(TAtlasTrackerCall.Create(GitHubTarget, FTransport, 1000), FRights, FError));
  CheckState(TAtlasTrackerRightState.Denied, TAtlasTrackerRight.UpdateProject);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubRightsTests);

end.
