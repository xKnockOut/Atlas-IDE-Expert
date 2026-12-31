/// <summary>Tests der Anmeldung je CI-Anbieter (#1435).</summary>
unit Atlas.IDE.Tracker.Issues.Providers.CiAccess.Tests;

// Zugang zum Build-Server je Anbieter (#1435) ohne Netz, Windows und Dialog: welche Anmeldung der Transport bekommt,
// das Token des Issue-Trackers als Ausweichweg und was der Dialog speichert.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasIssuesAccess für Build-Server mit gespieltem Anmeldespeicher und Dialogen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiAccessTests = class
  public
    /// <summary>Leert die gespielten Speicher.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jenkins bekommt Benutzer und Token.</summary>
    [Test]
    procedure JenkinsSendsUserAndToken;
    /// <summary>GitHub: Token an die API, die ein anderer Rechner ist.</summary>
    [Test]
    procedure GitHubSendsBearerToApi;
    /// <summary>GitHub Actions nimmt das Token des Issue-Trackers.</summary>
    [Test]
    procedure GitHubUsesTrackerToken;
    /// <summary>GitLab bekommt PRIVATE-TOKEN.</summary>
    [Test]
    procedure GitLabSendsPrivateToken;
    /// <summary>TeamCity: Benutzer und Passwort oder nur ein Zugriffstoken.</summary>
    [Test]
    procedure TeamCityAcceptsUserOrToken;
    /// <summary>Ohne Eintrag fragt Atlas ohne Anmeldung.</summary>
    [Test]
    procedure WithoutEntryNoLogin;
    /// <summary>Ein eingegebenes Token steht danach im Anmeldespeicher.</summary>
    [Test]
    procedure EnterTokenStoresToken;
    /// <summary>Ein leeres Token löscht den Eintrag.</summary>
    [Test]
    procedure EnterTokenEmptyRemovesEntry;
    /// <summary>Jenkins verlangt Benutzer und Token.</summary>
    [Test]
    procedure EnterUserAndTokenNeedsBoth;
    /// <summary>TeamCity nimmt ein Token ohne Benutzer.</summary>
    [Test]
    procedure EnterTeamCityTokenWithoutUser;
    /// <summary>Abbrechen lässt den Eintrag stehen.</summary>
    [Test]
    procedure CancelledDialogKeepsEntry;
    /// <summary>Issue-Tracker: Nur ein gespeichertes Token wird gemeldet, kein Abbruch und kein Entfernen.</summary>
    [Test]
    procedure SavedTrackerTokenIsReported;
    /// <summary>Zugang des Issue-Trackers aus dem Hintergrund: ohne Zugang oder ohne Token kein Transport.</summary>
    [Test]
    procedure TrackerTransportNeedsAccessAndToken;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Providers.CiAccess,
  Atlas.IDE.Tracker.Issues.Providers.TrackerAccess,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Shell.CiProviders,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cJenkinsServer = 'https://ci.firma.de';

type
  /// <summary>Anmeldespeicher im Speicher mit höchstens zwei Einträgen.</summary>
  TFakeCredentials = class(TInterfacedObject, IAtlasCiCredentialStore)
  public
    Targets: TArray<string>;
    Users: TArray<string>;
    Tokens: TArray<string>;
    /// <summary>Stelle des Eintrags ATarget; -1 ohne.</summary>
    function IndexOf(const ATarget: string): Integer;
    /// <inheritdoc/>
    function Read(const ATarget: string; out AUser, AToken: string): Boolean;
    /// <inheritdoc/>
    function Write(const ATarget, AUser, AToken, AComment: string): Boolean;
    /// <inheritdoc/>
    function Delete(const ATarget: string): Boolean;
  end;

  /// <summary>Merkt sich die verlangte Anmeldung ("bearer|Server|Token").</summary>
  TFakeTransports = class(TInterfacedObject, IAtlasCiTransports)
  public
    Asked: string;
    /// <inheritdoc/>
    function Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
    /// <inheritdoc/>
    function Bearer(const AServer, AToken: string): IAtlasCiTransport;
    /// <inheritdoc/>
    function PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
  end;

  /// <summary>Antwortet auf die Abfragen mit User und Token; Accept False = abgebrochen.</summary>
  TFakePrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  public
    Accept: Boolean;
    User: string;
    Token: string;
    /// <summary>Letzte Abfrage ("login|Benutzer" bzw. "token|Titel").</summary>
    Asked: string;
    /// <inheritdoc/>
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    /// <inheritdoc/>
    procedure Inform(const AText: string);
    /// <inheritdoc/>
    procedure Warn(const AText: string);
    /// <inheritdoc/>
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <inheritdoc/>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    /// <inheritdoc/>
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    /// <inheritdoc/>
    function CopyText(const AText: string): Boolean;
  end;

  /// <summary>Zugang mit gefälschtem Speicher, Transport und Dialog.</summary>
  TAccessCase = record
    Credentials: TFakeCredentials;
    Transports: TFakeTransports;
    Prompts: TFakePrompts;
    Access: IAtlasCiAccess;
    /// <summary>Alles angelegt und der Dialog als Ansicht des Trackers gesetzt.</summary>
    class function Create: TAccessCase; static;
    /// <summary>Anmeldung, die der Transport für AJob bekommt.</summary>
    function Login(const AJob: TAtlasCiJob): string;
  end;

{ TFakeCredentials }

function TFakeCredentials.IndexOf(const ATarget: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Targets) do
  begin
    if SameText(Targets[mIndex], ATarget) then
    begin
      Result := mIndex;
    end;
  end;
end;

function TFakeCredentials.Read(const ATarget: string; out AUser, AToken: string): Boolean;
var
  mIndex: Integer;
begin
  AUser := '';
  AToken := '';
  mIndex := IndexOf(ATarget);
  Result := mIndex >= 0;
  if Result then
  begin
    AUser := Users[mIndex];
    AToken := Tokens[mIndex];
  end;
end;

function TFakeCredentials.Write(const ATarget, AUser, AToken, AComment: string): Boolean;
begin
  Delete(ATarget);
  Targets := Targets + [ATarget];
  Users := Users + [AUser];
  // Kopie: Der Zugang überschreibt sein Token nach dem Speichern.
  Tokens := Tokens + [Copy(AToken, 1, Length(AToken))];
  Result := True;
end;

function TFakeCredentials.Delete(const ATarget: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(ATarget);
  if mIndex >= 0 then
  begin
    System.Delete(Targets, mIndex, 1);
    System.Delete(Users, mIndex, 1);
    System.Delete(Tokens, mIndex, 1);
  end;
  Result := True;
end;

{ TFakeTransports }

function TFakeTransports.Basic(const AServer, AUser, AToken: string): IAtlasCiTransport;
begin
  Asked := 'basic|' + AServer + '|' + AUser + '|' + AToken;
  Result := TNotFoundTransport.Create;
end;

function TFakeTransports.Bearer(const AServer, AToken: string): IAtlasCiTransport;
begin
  Asked := 'bearer|' + AServer + '|' + AToken;
  Result := TNotFoundTransport.Create;
end;

function TFakeTransports.PrivateToken(const AServer, AToken: string): IAtlasCiTransport;
begin
  Asked := 'private|' + AServer + '|' + AToken;
  Result := TNotFoundTransport.Create;
end;

{ TFakePrompts }

function TFakePrompts.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

function TFakePrompts.ConfirmRisk(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TFakePrompts.Inform(const AText: string);
begin
  Asked := AText;
end;

procedure TFakePrompts.Warn(const AText: string);
begin
  Asked := AText;
end;

function TFakePrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TFakePrompts.AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
begin
  Asked := 'login|' + AUser;
  if AUserOptional then
  begin
    Asked := 'optional|' + AUser;
  end;
  Result := Accept;
  if Result then
  begin
    AUser := User;
    AToken := Token;
  end;
end;

function TFakePrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Asked := 'token|' + ATitle;
  Result := Accept;
  if Result then
  begin
    AToken := Token;
  end;
end;

function TFakePrompts.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

{ TAccessCase }

class function TAccessCase.Create: TAccessCase;
var
  mParts: TAtlasAccessParts;
  mWindows: TAtlasTrackerWindows;
  mFactory: TAtlasCiProviderFactory;
begin
  Result.Credentials := TFakeCredentials.Create;
  Result.Transports := TFakeTransports.Create;
  Result.Prompts := TFakePrompts.Create;
  Result.Prompts.Accept := True;
  mParts := Default(TAtlasAccessParts);
  mParts.Prompts := TTrackerTestEnvironment.Prompts();
  mParts.Credentials := Result.Credentials;
  mParts.Transports := Result.Transports;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Prompts := Result.Prompts;
  TTrackerTestEnvironment.Use(mWindows);
  mFactory := function(const AName: string): IAtlasCiProvider
    begin
      Result := TAtlasCiProviders.ByName(AName);
    end;
  Result.Access := TAtlasCiAccess.Create(mFactory, mParts);
end;

function TAccessCase.Login(const AJob: TAtlasCiJob): string;
begin
  Transports.Asked := '';
  Assert.IsNotNull(Access.Transport(AJob));
  Result := Transports.Asked;
end;

/// <summary>Job beim Anbieter AProvider auf AUrl.</summary>
function JobAt(const AProvider, AUrl: string): TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create(AProvider, AUrl, 'team/kasse', False, '');
end;

{ TAtlasCiAccessTests }

procedure TAtlasCiAccessTests.TearDown;
begin
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
end;

procedure TAtlasCiAccessTests.JenkinsSendsUserAndToken;
var
  mCase: TAccessCase;
begin
  mCase := TAccessCase.Create;
  mCase.Credentials.Write('Atlas:ci:' + cJenkinsServer, 'robi', 'abc', '');
  Assert.AreEqual('basic|https://ci.firma.de|robi|abc', mCase.Login(JobAt('jenkins', cJenkinsServer)));
  Assert.AreEqual('basic|https://ci.firma.de|robi|abc', mCase.Login(JobAt('travis', cJenkinsServer)),
    'unbekannter Anbieter wie bisher');
end;

procedure TAtlasCiAccessTests.GitHubSendsBearerToApi;
var
  mCase: TAccessCase;
begin
  mCase := TAccessCase.Create;
  mCase.Credentials.Write('Atlas:ci:https://github.com', 'egal', 'abc', '');
  Assert.AreEqual('bearer|https://api.github.com|abc', mCase.Login(JobAt('github', 'https://github.com')));
end;

procedure TAtlasCiAccessTests.GitHubUsesTrackerToken;
var
  mCase: TAccessCase;
begin
  mCase := TAccessCase.Create;
  mCase.Credentials.Write('Atlas:tracker:https://github.com', 'github', 'issues', '');
  Assert.AreEqual('bearer|https://api.github.com|issues', mCase.Login(JobAt('github', 'https://github.com')));
  mCase.Credentials.Write('Atlas:ci:https://github.com', 'egal', 'abc', '');
  Assert.AreEqual('bearer|https://api.github.com|abc', mCase.Login(JobAt('github', 'https://github.com')),
    'eigener Zugang geht vor');
end;

procedure TAtlasCiAccessTests.GitLabSendsPrivateToken;
var
  mCase: TAccessCase;
begin
  mCase := TAccessCase.Create;
  mCase.Credentials.Write('Atlas:ci:https://gitlab.com', 'egal', 'abc', '');
  Assert.AreEqual('private|https://gitlab.com|abc', mCase.Login(JobAt('gitlab', 'https://gitlab.com')));
end;

procedure TAtlasCiAccessTests.TeamCityAcceptsUserOrToken;
var
  mCase: TAccessCase;
  mJob: TAtlasCiJob;
begin
  mCase := TAccessCase.Create;
  mJob := JobAt('teamcity', 'https://tc.firma.de');
  mCase.Credentials.Write(mJob.CredentialTarget, 'robi', 'abc', '');
  Assert.AreEqual('basic|https://tc.firma.de|robi|abc', mCase.Login(mJob));
  mCase.Credentials.Write(mJob.CredentialTarget, TAtlasCiAccess.cTokenOnly, 'abc', '');
  Assert.AreEqual('bearer|https://tc.firma.de|abc', mCase.Login(mJob));
end;

procedure TAtlasCiAccessTests.WithoutEntryNoLogin;
var
  mCase: TAccessCase;
begin
  mCase := TAccessCase.Create;
  Assert.AreEqual('basic|https://ci.firma.de||', mCase.Login(JobAt('jenkins', cJenkinsServer)));
  Assert.AreEqual('bearer|https://api.github.com|', mCase.Login(JobAt('github', 'https://github.com')),
    'öffentliche Repositorys gehen ohne Token');
end;

procedure TAtlasCiAccessTests.EnterTokenStoresToken;
var
  mCase: TAccessCase;
  mJob: TAtlasCiJob;
begin
  mCase := TAccessCase.Create;
  mJob := JobAt('github', 'https://github.com');
  mCase.Prompts.Token := 'neu';
  Assert.IsTrue(mCase.Access.EnterCredentials(mJob));
  Assert.IsTrue(mCase.Prompts.Asked.StartsWith('token|'), mCase.Prompts.Asked);
  Assert.IsTrue(mCase.Prompts.Asked.EndsWith('https://github.com'), 'Titel nennt den Server');
  Assert.AreEqual(1, Integer(Length(mCase.Credentials.Targets)));
  Assert.AreEqual('Atlas:ci:https://github.com', mCase.Credentials.Targets[0]);
  Assert.AreEqual(TAtlasCiAccess.cTokenOnly, mCase.Credentials.Users[0]);
  Assert.AreEqual('bearer|https://api.github.com|neu', mCase.Login(mJob));
end;

procedure TAtlasCiAccessTests.EnterTokenEmptyRemovesEntry;
var
  mCase: TAccessCase;
  mJob: TAtlasCiJob;
begin
  mCase := TAccessCase.Create;
  mJob := JobAt('gitlab', 'https://gitlab.com');
  mCase.Credentials.Write(mJob.CredentialTarget, TAtlasCiAccess.cTokenOnly, 'abc', '');
  Assert.IsTrue(mCase.Access.EnterCredentials(mJob));
  Assert.AreEqual(0, Integer(Length(mCase.Credentials.Targets)));
end;

procedure TAtlasCiAccessTests.EnterUserAndTokenNeedsBoth;
var
  mCase: TAccessCase;
  mJob: TAtlasCiJob;
begin
  mCase := TAccessCase.Create;
  mJob := JobAt('jenkins', cJenkinsServer);
  mCase.Prompts.Token := 'neu';
  Assert.IsFalse(mCase.Access.EnterCredentials(mJob), 'ohne Benutzer');
  Assert.AreEqual('login|', mCase.Prompts.Asked);
  Assert.AreEqual(0, Integer(Length(mCase.Credentials.Targets)));
  mCase.Prompts.User := 'robi';
  Assert.IsTrue(mCase.Access.EnterCredentials(mJob));
  Assert.AreEqual('basic|https://ci.firma.de|robi|neu', mCase.Login(mJob));
  mCase.Access.EnterCredentials(mJob);
  Assert.AreEqual('login|robi', mCase.Prompts.Asked, 'Benutzer vorbelegt');
end;

procedure TAtlasCiAccessTests.EnterTeamCityTokenWithoutUser;
var
  mCase: TAccessCase;
  mJob: TAtlasCiJob;
begin
  mCase := TAccessCase.Create;
  mJob := JobAt('teamcity', 'https://tc.firma.de');
  mCase.Prompts.Token := 'neu';
  Assert.IsTrue(mCase.Access.EnterCredentials(mJob));
  Assert.AreEqual('bearer|https://tc.firma.de|neu', mCase.Login(mJob));
  mCase.Prompts.User := 'robi';
  mCase.Prompts.Token := '';
  Assert.IsFalse(mCase.Access.EnterCredentials(mJob), 'Benutzer ohne Passwort');
  Assert.AreEqual('optional|', mCase.Prompts.Asked, 'das Kennzeichen erscheint nicht als Benutzer');
  Assert.AreEqual('bearer|https://tc.firma.de|neu', mCase.Login(mJob), 'unverändert');
end;

procedure TAtlasCiAccessTests.CancelledDialogKeepsEntry;
var
  mCase: TAccessCase;
  mJob: TAtlasCiJob;
begin
  mCase := TAccessCase.Create;
  mJob := JobAt('github', 'https://github.com');
  mCase.Credentials.Write(mJob.CredentialTarget, TAtlasCiAccess.cTokenOnly, 'abc', '');
  mCase.Prompts.Accept := False;
  Assert.IsFalse(mCase.Access.EnterCredentials(mJob));
  Assert.AreEqual('bearer|https://api.github.com|abc', mCase.Login(mJob));
end;

procedure TAtlasCiAccessTests.SavedTrackerTokenIsReported;
var
  mCase: TAccessCase;
  mParts: TAtlasAccessParts;
  mAccess: IAtlasTrackerAccess;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mSaved: Integer;
begin
  mCase := TAccessCase.Create;
  mSaved := 0;
  mParts := Default(TAtlasAccessParts);
  mParts.Prompts := TTrackerTestEnvironment.Prompts();
  mParts.Credentials := mCase.Credentials;
  mParts.TokenSaved :=
    procedure
    begin
      Inc(mSaved);
    end;
  mAccess := TAtlasTrackerAccess.Create(nil, mParts);
  mProvider := TAtlasGitHubTracker.Create;
  mTarget := TAtlasTrackerTarget.Create('github', 'https://github.com', 'team/kasse', '');
  mCase.Prompts.Token := 'neu';
  Assert.IsTrue(mAccess.EnterToken(mProvider, mTarget));
  Assert.AreEqual(1, mSaved, 'gespeichert');
  mCase.Prompts.Accept := False;
  Assert.IsFalse(mAccess.EnterToken(mProvider, mTarget));
  Assert.AreEqual(1, mSaved, 'abgebrochen');
  mCase.Prompts.Accept := True;
  mCase.Prompts.Token := '';
  Assert.IsTrue(mAccess.EnterToken(mProvider, mTarget));
  Assert.AreEqual(1, mSaved, 'entfernt');
end;

procedure TAtlasCiAccessTests.TrackerTransportNeedsAccessAndToken;
var
  mParts: TAtlasAccessParts;
  mCredentials: IAtlasCiCredentialStore;
  mAccess: IAtlasTrackerAccess;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
begin
  mCredentials := TFakeCredentials.Create;
  mParts := Default(TAtlasAccessParts);
  mParts.Prompts := TTrackerTestEnvironment.Prompts();
  mParts.Credentials := mCredentials;
  mParts.Transports := TFakeTransports.Create;
  mAccess := TAtlasTrackerAccess.Create(nil, mParts);
  mProvider := TAtlasGitHubTracker.Create;
  mTarget := TAtlasTrackerTarget.Create('github', 'https://github.com', 'team/kasse', '');
  Assert.IsNull(TAtlasTrackerAccess.TransportOver(nil, mProvider, mTarget), 'ohne Zugang');
  Assert.IsNull(TAtlasTrackerAccess.TransportOver(mAccess, mProvider, mTarget), 'ohne Token');
  mCredentials.Write(mTarget.CredentialTarget, 'github', 'abc', '');
  Assert.IsNotNull(TAtlasTrackerAccess.TransportOver(mAccess, mProvider, mTarget));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiAccessTests);

end.
