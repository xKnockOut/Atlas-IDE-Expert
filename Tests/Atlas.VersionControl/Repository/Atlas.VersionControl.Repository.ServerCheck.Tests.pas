unit Atlas.VersionControl.Repository.ServerCheck.Tests;

// Zugang zum Server der Versionsverwaltung (#1287) ohne Netz und Prozess:
// Zuordnung von Exit-Code und Fehlerkennung zu den Zuständen für Git und SVN
// aus Fixture-Texten, Argumente und Umgebung ohne Rückfrage, Zeitgrenze und
// Ablauf der Prüfung über eine Attrappe von IAtlasVcsRunner, Adressen ohne
// Zugangsdaten und die Befehlszeile für „Anmelden …“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsServerCheckTests = class
  public
    /// <summary>Abnahme: Git-Fehlertexte (englisch und deutsch) → Anmeldung nötig, nicht erreichbar, kein
    /// Server; Zeitgrenze = nicht erreichbar.</summary>
    [Test]
    procedure GitStatesFromFixtures;
    /// <summary>Abnahme: SVN-Fehlerkennungen E170001/E215004 → Anmeldung nötig, E170013/E731001 → nicht erreichbar.
    /// </summary>
    [Test]
    procedure SvnStatesFromFixtures;
    /// <summary>fetch, pull und push melden LoginNeeded statt Failed.</summary>
    [Test]
    procedure OutcomeMarksMissingLogin;
    /// <summary>Abnahme: GIT_TERMINAL_PROMPT=0 und GCM_INTERACTIVE=never ersetzen vorhandene Werte.</summary>
    [Test]
    procedure EnvironmentNeverPrompts;
    /// <summary>LC_ALL=C für die Suche nach Bytes, ein vorhandenes LC_ALL entfällt.</summary>
    [Test]
    procedure BytesEnvironmentReplacesLocale;
    /// <summary>Rechner und Remote aus Adressen; Benutzer und Kennwort fallen weg.</summary>
    [Test]
    procedure HostsRemotesAndCredentials;
    /// <summary>Abnahme: Git-Prüfung mit Remote des verfolgten Branchs, ls-remote ohne Rückfrage, Zeitgrenze
    /// 10 s.</summary>
    [Test]
    procedure GitCheckRunsLsRemote;
    /// <summary>Ohne Remote „kein Server“, ohne Programm „Programm fehlt“, Zeitgrenze „nicht erreichbar“.</summary>
    [Test]
    procedure GitCheckWithoutRemoteOrTool;
    /// <summary>Abnahme: SVN-Prüfung mit Repository-Wurzel und info --non-interactive ^/.</summary>
    [Test]
    procedure SvnCheckRunsInfo;
    /// <summary>„Anmelden …“: sichtbare Konsole mit git fetch bzw. svn info "^/", unsicherer Remote abgelehnt.
    /// </summary>
    [Test]
    procedure LoginCommandLines;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.ServerAccess,
  Atlas.VersionControl.Repository.ServerCheck;

type
  /// <summary>Antwortet je Befehl (erstes Wort ohne Optionen davor bzw. Text in den Argumenten) mit Ausgabe,
  /// Exit-Code und stderr.</summary>
  TScriptedRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public
    Calls: TArray<string>;
    Timeouts: TArray<Cardinal>;
    Keys: TArray<string>;
    Outputs: TArray<string>;
    ExitCodes: TArray<Integer>;
    Errors: TArray<string>;
    Outcomes: TArray<TAtlasVcsOutcome>;
    procedure Answer(const AKey, AOutput: string; AExitCode: Integer; const AError: string;
      AOutcome: TAtlasVcsOutcome);
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

{ TScriptedRunner }

procedure TScriptedRunner.Answer(const AKey, AOutput: string; AExitCode: Integer; const AError: string;
  AOutcome: TAtlasVcsOutcome);
begin
  Keys := Keys + [AKey];
  Outputs := Outputs + [AOutput];
  ExitCodes := ExitCodes + [AExitCode];
  Errors := Errors + [AError];
  Outcomes := Outcomes + [AOutcome];
end;

function TScriptedRunner.Run(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mCall: string;
  mIndex: Integer;
begin
  mCall := string.Join(' ', AArguments);
  Calls := Calls + [mCall];
  Timeouts := Timeouts + [ATimeoutMs];
  Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, nil);
  // Der zuletzt eingetragene passende Schlüssel gewinnt ("remote get-url" nach "remote").
  for mIndex := 0 to High(Keys) do
  begin
    if Pos(Keys[mIndex], mCall) = 1 then
    begin
      Result := TAtlasVcsRunResult.Make(Outcomes[mIndex], ExitCodes[mIndex],
        TEncoding.UTF8.GetBytes(Outputs[mIndex]));
      Result.ErrorText := Errors[mIndex];
    end;
  end;
end;

function Answer(AOutcome: TAtlasVcsOutcome; AExitCode: Integer; const AError: string): TAtlasVcsRunResult;
begin
  Result := TAtlasVcsRunResult.Make(AOutcome, AExitCode, nil);
  Result.ErrorText := AError;
end;

function GitState(AExitCode: Integer; const AError: string): TAtlasVcsServerState;
begin
  Result := TAtlasVcsServerAccess.State(TAtlasVcsKind.Git, Answer(TAtlasVcsOutcome.Ok, AExitCode, AError));
end;

function SvnState(AExitCode: Integer; const AError: string): TAtlasVcsServerState;
begin
  Result := TAtlasVcsServerAccess.State(TAtlasVcsKind.Svn, Answer(TAtlasVcsOutcome.Ok, AExitCode, AError));
end;

{ TAtlasVcsServerCheckTests }

procedure TAtlasVcsServerCheckTests.GitStatesFromFixtures;
begin
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Reachable, GitState(0, ''));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.LoginNeeded,
    GitState(128, 'remote: HTTP Basic: Access denied' + sLineBreak +
    'fatal: Authentication failed for ''https://gitlab.firma.local/kasse.git/'''));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.LoginNeeded,
    GitState(128, 'fatal: could not read Username for ''https://github.com'': terminal prompts disabled'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.LoginNeeded,
    GitState(128, 'git@github.com: Permission denied (publickey).' + sLineBreak +
    'fatal: Could not read from remote repository.'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.LoginNeeded,
    GitState(128, 'fatal: Authentifizierung für ''https://github.com/x/y.git/'' fehlgeschlagen'), 'deutsche Meldung von git');
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Unreachable,
    GitState(128, 'fatal: unable to access ''https://git.firma.local/kasse.git/'': ' +
    'Could not resolve host: git.firma.local'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Unreachable,
    GitState(128, 'ssh: connect to host git.firma.local port 22: Connection timed out'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.NoServer,
    GitState(128, 'fatal: ''origin'' does not appear to be a git repository'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Failed, GitState(128, 'fatal: something else'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Unreachable,
    TAtlasVcsServerAccess.State(TAtlasVcsKind.Git, Answer(TAtlasVcsOutcome.TimedOut, -1, '')), 'Zeitgrenze');
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.ToolMissing,
    TAtlasVcsServerAccess.State(TAtlasVcsKind.Git, Answer(TAtlasVcsOutcome.ToolMissing, -1, '')));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Failed,
    TAtlasVcsServerAccess.State(TAtlasVcsKind.Git, Answer(TAtlasVcsOutcome.Cancelled, -1, '')));
end;

procedure TAtlasVcsServerCheckTests.SvnStatesFromFixtures;
begin
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Reachable, SvnState(0, ''));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.LoginNeeded,
    SvnState(1, 'svn: E170001: Authentication required for ''<https://svn.firma.local:443> Firma'''));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.LoginNeeded,
    SvnState(1, 'svn: E215004: No more credentials or we tried too many times.' + sLineBreak +
    'Authentication failed'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Unreachable,
    SvnState(1, 'svn: E170013: Unable to connect to a repository at URL ''https://svn.firma.local/x''' +
    sLineBreak + 'svn: E731001: Unbekannter Host'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.NoServer,
    SvnState(1, 'svn: E155007: ''C:\Projekte\Kasse'' is not a working copy'));
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Failed, SvnState(1, 'svn: E000001: anderes'));
end;

procedure TAtlasVcsServerCheckTests.OutcomeMarksMissingLogin;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    TAtlasVcsServerAccess.OutcomeOf(TAtlasVcsKind.Git, Answer(TAtlasVcsOutcome.Ok, 0, '')));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.LoginNeeded,
    TAtlasVcsServerAccess.OutcomeOf(TAtlasVcsKind.Git, Answer(TAtlasVcsOutcome.Ok, 128,
    'fatal: Authentication failed')));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    TAtlasVcsServerAccess.OutcomeOf(TAtlasVcsKind.Git, Answer(TAtlasVcsOutcome.Ok, 1,
    'error: failed to push some refs')));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.LoginNeeded,
    TAtlasVcsServerAccess.OutcomeOf(TAtlasVcsKind.Svn, Answer(TAtlasVcsOutcome.Ok, 1,
    'svn: E215004: No more credentials')));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut,
    TAtlasVcsServerAccess.OutcomeOf(TAtlasVcsKind.Git, Answer(TAtlasVcsOutcome.TimedOut, -1, '')));
end;

procedure TAtlasVcsServerCheckTests.EnvironmentNeverPrompts;
var
  mEnvironment: TArray<string>;
begin
  mEnvironment := TAtlasVcsServerAccess.NoPromptEnvironment(TArray<string>.Create('=C:=C:\Projekte',
    'Path=C:\Windows', 'git_terminal_prompt=1', 'GCM_INTERACTIVE=auto'));
  Assert.AreEqual(4, Integer(Length(mEnvironment)));
  Assert.AreEqual('=C:=C:\Projekte', mEnvironment[0], 'Laufwerkseintrag bleibt');
  Assert.AreEqual('Path=C:\Windows', mEnvironment[1]);
  Assert.AreEqual('GIT_TERMINAL_PROMPT=0', mEnvironment[2]);
  Assert.AreEqual('GCM_INTERACTIVE=never', mEnvironment[3]);
  Assert.AreEqual('', TAtlasVcsServerAccess.VariableName('=C:=C:\Projekte'));
  Assert.AreEqual('Path', TAtlasVcsServerAccess.VariableName('Path=C:\Windows'));
  mEnvironment := TAtlasVcsServerAccess.NoPromptEnvironment(nil);
  Assert.AreEqual(2, Integer(Length(mEnvironment)));
end;

procedure TAtlasVcsServerCheckTests.BytesEnvironmentReplacesLocale;
begin
  Assert.AreEqual('Path=C:\Windows|LC_ALL=C', string.Join('|', TAtlasVcsServerAccess.BytesEnvironment(
    TArray<string>.Create('Path=C:\Windows', 'LC_ALL=de_DE.UTF-8'))));
end;

procedure TAtlasVcsServerCheckTests.HostsRemotesAndCredentials;
var
  mCheck: TAtlasVcsServerCheck;
begin
  Assert.AreEqual('github.com', TAtlasVcsServerChecks.HostOf('https://github.com/xKnockOut/Atlas-IDE-Expert.git'));
  Assert.AreEqual('github.com', TAtlasVcsServerChecks.HostOf('git@github.com:xKnockOut/Atlas-IDE-Expert.git'));
  Assert.AreEqual('git.firma.local', TAtlasVcsServerChecks.HostOf('ssh://git@Git.Firma.local:2222/kasse.git'));
  Assert.AreEqual('git.firma.local', TAtlasVcsServerChecks.HostOf('https://marco:geheim@git.firma.local:8443/k'));
  Assert.AreEqual('', TAtlasVcsServerChecks.HostOf('C:\Repos\Kasse.git'));
  Assert.AreEqual('', TAtlasVcsServerChecks.HostOf('file:///C:/Repos/Kasse.git'));
  Assert.AreEqual('', TAtlasVcsServerChecks.HostOf('/srv/git/kasse.git'));
  Assert.AreEqual('https://git.firma.local/kasse.git',
    TAtlasVcsServerChecks.WithoutCredentials('https://marco:ge@heim@git.firma.local/kasse.git'));
  Assert.AreEqual('https://svn.firma.local/repos', TAtlasVcsServerChecks.WithoutCredentials(
    'https://svn.firma.local/repos'));
  Assert.AreEqual('git@github.com:x/y.git', TAtlasVcsServerChecks.WithoutCredentials('git@github.com:x/y.git'));
  Assert.AreEqual('upstream', TAtlasVcsServerChecks.RemoteFor('upstream/main',
    TArray<string>.Create('origin', 'upstream')));
  Assert.AreEqual('team/a', TAtlasVcsServerChecks.RemoteFor('team/a/main', TArray<string>.Create('team', 'team/a')),
    'längstes Remote');
  Assert.AreEqual('origin', TAtlasVcsServerChecks.RemoteFor('', TArray<string>.Create('fork', 'origin')));
  Assert.AreEqual('fork', TAtlasVcsServerChecks.RemoteFor('', TArray<string>.Create('fork')));
  Assert.AreEqual('', TAtlasVcsServerChecks.RemoteFor('origin/main', nil));
  mCheck := TAtlasVcsServerCheck.Empty;
  mCheck.Kind := TAtlasVcsKind.Git;
  mCheck.Remote := 'origin';
  mCheck.Url := 'https://github.com/x/y.git';
  Assert.AreEqual('origin · github.com', TAtlasVcsServerChecks.ServerText(mCheck));
  mCheck.Url := 'C:\Repos\Kasse.git';
  Assert.AreEqual('origin · C:\Repos\Kasse.git', TAtlasVcsServerChecks.ServerText(mCheck));
  mCheck.Kind := TAtlasVcsKind.Svn;
  mCheck.Url := 'https://svn.firma.local/repos';
  Assert.AreEqual('https://svn.firma.local/repos', TAtlasVcsServerChecks.ServerText(mCheck));
end;

procedure TAtlasVcsServerCheckTests.GitCheckRunsLsRemote;
var
  mRunner: TScriptedRunner;
  mRef: IAtlasVcsRunner;
  mCheck: TAtlasVcsServerCheck;
begin
  mRunner := TScriptedRunner.Create;
  mRef := mRunner;
  mRunner.Answer('remote', 'origin'#10'upstream'#10, 0, '', TAtlasVcsOutcome.Ok);
  mRunner.Answer('rev-parse', 'upstream/main'#10, 0, '', TAtlasVcsOutcome.Ok);
  mRunner.Answer('remote get-url', 'https://marco:token@github.com/x/y.git'#10, 0, '', TAtlasVcsOutcome.Ok);
  mRunner.Answer('-c credential.interactive=never', '', 128,
    'fatal: could not read Username for ''https://github.com'': terminal prompts disabled', TAtlasVcsOutcome.Ok);
  mCheck := TAtlasVcsServerChecks.Check(mRef, TAtlasVcsKind.Git, 'git.exe', 'C:\Projekte\Kasse',
    TAtlasVcsServerChecks.cTimeoutMs, EncodeDate(2026, 10, 28));
  Assert.AreEqual(4, Integer(Length(mRunner.Calls)));
  Assert.AreEqual('remote', mRunner.Calls[0]);
  Assert.AreEqual('rev-parse --abbrev-ref --symbolic-full-name @{u}', mRunner.Calls[1]);
  Assert.AreEqual('remote get-url upstream', mRunner.Calls[2]);
  Assert.AreEqual('-c credential.interactive=never -c core.askPass= ls-remote --heads upstream', mRunner.Calls[3]);
  Assert.AreEqual<Cardinal>(10000, mRunner.Timeouts[3], 'Zeitgrenze 10 s');
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.LoginNeeded, mCheck.State);
  Assert.AreEqual('upstream', mCheck.Remote);
  Assert.AreEqual('https://github.com/x/y.git', mCheck.Url, 'ohne Zugangsdaten');
  Assert.AreEqual('upstream · github.com', TAtlasVcsServerChecks.ServerText(mCheck));
  Assert.IsTrue(mCheck.CanLogin);
  Assert.AreEqual<TDateTime>(EncodeDate(2026, 10, 28), mCheck.CheckedAt);
  // Mit Anmeldung: erreichbar.
  mRunner.ExitCodes[3] := 0;
  mRunner.Errors[3] := '';
  mCheck := TAtlasVcsServerChecks.Check(mRef, TAtlasVcsKind.Git, 'git.exe', 'C:\Projekte\Kasse',
    TAtlasVcsServerChecks.cTimeoutMs, Now);
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Reachable, mCheck.State);
  Assert.IsFalse(mCheck.CanLogin);
end;

procedure TAtlasVcsServerCheckTests.GitCheckWithoutRemoteOrTool;
var
  mRunner: TScriptedRunner;
  mRef: IAtlasVcsRunner;
  mCheck: TAtlasVcsServerCheck;
begin
  mRunner := TScriptedRunner.Create;
  mRef := mRunner;
  mRunner.Answer('remote', '', 0, '', TAtlasVcsOutcome.Ok);
  mCheck := TAtlasVcsServerChecks.Check(mRef, TAtlasVcsKind.Git, 'git.exe', 'C:\Projekte\Kasse', 10000, Now);
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.NoServer, mCheck.State);
  Assert.AreEqual(2, Integer(Length(mRunner.Calls)), 'ohne Remote keine Abfrage beim Server');
  mCheck := TAtlasVcsServerChecks.Check(mRef, TAtlasVcsKind.Git, '', 'C:\Projekte\Kasse', 10000, Now);
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.ToolMissing, mCheck.State);
  Assert.AreEqual(2, Integer(Length(mRunner.Calls)));
  // Zeitgrenze: nicht erreichbar.
  mRunner.Outputs[0] := 'origin'#10;
  mRunner.Answer('-c', '', -1, '', TAtlasVcsOutcome.TimedOut);
  mCheck := TAtlasVcsServerChecks.Check(mRef, TAtlasVcsKind.Git, 'git.exe', 'C:\Projekte\Kasse', 10000, Now);
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.Unreachable, mCheck.State);
  Assert.AreEqual('origin', mCheck.Remote, 'ohne verfolgten Branch origin');
  mCheck := TAtlasVcsServerChecks.Check(mRef, TAtlasVcsKind.None, 'git.exe', 'C:\Projekte\Kasse', 10000, Now);
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.NoServer, mCheck.State);
end;

procedure TAtlasVcsServerCheckTests.SvnCheckRunsInfo;
var
  mRunner: TScriptedRunner;
  mRef: IAtlasVcsRunner;
  mCheck: TAtlasVcsServerCheck;
begin
  mRunner := TScriptedRunner.Create;
  mRef := mRunner;
  mRunner.Answer('info --show-item', 'https://svn.firma.local/repos/kasse'#13#10, 0, '', TAtlasVcsOutcome.Ok);
  mRunner.Answer('info --non-interactive', '', 1, 'svn: E215004: No more credentials or we tried too many times.',
    TAtlasVcsOutcome.Ok);
  mCheck := TAtlasVcsServerChecks.Check(mRef, TAtlasVcsKind.Svn, 'svn.exe', 'C:\Projekte\Kasse', 10000, Now);
  Assert.AreEqual('info --show-item repos-root-url --non-interactive', mRunner.Calls[0]);
  Assert.AreEqual('info --non-interactive ^/', mRunner.Calls[1]);
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.LoginNeeded, mCheck.State);
  Assert.AreEqual('https://svn.firma.local/repos/kasse', TAtlasVcsServerChecks.ServerText(mCheck));
  Assert.IsTrue(mCheck.CanLogin);
  // Keine Arbeitskopie: kein Server.
  mRunner.ExitCodes[0] := 1;
  mRunner.Errors[0] := 'svn: E155007: ''C:\Projekte\Kasse'' is not a working copy';
  mCheck := TAtlasVcsServerChecks.Check(mRef, TAtlasVcsKind.Svn, 'svn.exe', 'C:\Projekte\Kasse', 10000, Now);
  Assert.AreEqual<TAtlasVcsServerState>(TAtlasVcsServerState.NoServer, mCheck.State);
end;

procedure TAtlasVcsServerCheckTests.LoginCommandLines;
begin
  Assert.AreEqual('"C:\Windows\system32\cmd.exe" /s /k ""C:\Program Files\Git\cmd\git.exe" fetch origin"',
    TAtlasVcsServerChecks.LoginCommandLine('C:\Windows\system32\cmd.exe', 'C:\Program Files\Git\cmd\git.exe',
    TAtlasVcsKind.Git, 'origin'));
  Assert.AreEqual('"cmd.exe" /s /k ""C:\Program Files\TortoiseSVN\bin\svn.exe" info "^/""',
    TAtlasVcsServerChecks.LoginCommandLine('cmd.exe', 'C:\Program Files\TortoiseSVN\bin\svn.exe',
    TAtlasVcsKind.Svn, ''));
  Assert.AreEqual('', TAtlasVcsServerChecks.LoginCommandLine('cmd.exe', 'git.exe', TAtlasVcsKind.Git,
    'origin & del *'), 'unsicherer Remote');
  Assert.AreEqual('', TAtlasVcsServerChecks.LoginCommandLine('cmd.exe', 'git.exe', TAtlasVcsKind.Git,
    '--upload-pack'));
  Assert.AreEqual('', TAtlasVcsServerChecks.LoginCommandLine('', 'git.exe', TAtlasVcsKind.Git, 'origin'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsServerCheckTests);

end.
