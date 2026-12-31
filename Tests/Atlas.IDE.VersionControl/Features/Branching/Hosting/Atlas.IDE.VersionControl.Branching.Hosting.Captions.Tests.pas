unit Atlas.IDE.VersionControl.Branching.Hosting.Captions.Tests;

// Texte und Vorgaben von „Branch anlegen“ ohne VCL (#3990): Basis, Schritte, Externals, Ablageort, Hinweise,
// Fortschritt und Fehlermeldung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsBranchingCaptionsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LocationOfNeedsRepositoryRoot;
    [Test]
    procedure LocationErrorExplainsWhatIsMissing;
    [Test]
    procedure BaseCaptionPerKind;
    [Test]
    procedure RemoteBaseNamesItsRemote;
    [Test]
    procedure StepLinesAreNumberedWithServerMark;
    [Test]
    procedure ExternalChoicesFollowExternal;
    [Test]
    procedure ExternalCaptionAndSource;
    [Test]
    procedure InfoTextByState;
    [Test]
    procedure PreferredBaseFollowsOptions;
    [Test]
    procedure SuggestionsNeedName;
    [Test]
    procedure ServerStateInWords;
    [Test]
    procedure ProgressCountsFromOne;
    [Test]
    procedure FailureNamesStepAndServerSteps;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Internals.SvnExternals,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.IDE.VersionControl.Branching.Hosting.Captions;

const
  cRepository = 'https://svn.firma.local/repo';
  /// <summary>Drei Externals: ohne Revision, mit Revision, aus fremdem Repository.</summary>
  cExternals = '^/Packages/Basis/trunk Packages/Basis'#10'-r 4711 ^/Packages/Kunden/trunk Packages/Kunden'#10 +
    'https://svn.lieferant.de/k/trunk Lieferant'#10;

function GitFacts(ALocal, ARemote: Boolean): TAtlasVcsBranchFacts;
begin
  Result := TAtlasVcsBranchFacts.Empty;
  Result.Kind := TAtlasVcsKind.Git;
  Result.Outcome := TAtlasVcsOutcome.Ok;
  Result.Current := 'feature/12-x';
  Result.MainBranch := 'main';
  Result.LocalMain := ALocal;
  Result.RemoteMain := ARemote;
  Result.Remote := TAtlasVcsBranchBase.cDefaultRemote;
end;

/// <summary>SVN mit Layout ^/Kasse, HEAD r48230, Arbeitskopie r48100 und den Externals aus cExternals.</summary>
function SvnFacts: TAtlasVcsBranchFacts;
begin
  Result := TAtlasVcsBranchFacts.Empty;
  Result.Kind := TAtlasVcsKind.Svn;
  Result.Outcome := TAtlasVcsOutcome.Ok;
  Result.Current := 'Kasse/trunk';
  Result.Revision := '48100';
  Result.MainBranch := 'Kasse/trunk';
  Result.HeadRevision := '48230';
  Result.ServerChecked := True;
  Result.LayoutKnown := True;
  Result.ProjectRoot := 'Kasse';
  Result.Root := PathDelim + 'projekte' + PathDelim + 'kasse';
  Result.RepositoryRoot := cRepository;
  Result.SvnDefinitions := [TAtlasVcsSvnExternalDefinition.Make('', cExternals)];
  Result.SvnExternals := TAtlasSvnExternals.ParseAll(Result.SvnDefinitions, cRepository + '/Kasse/trunk',
    cRepository);
  Result.SvnExternals[0].WorkingRevision := '48190';
  Result.SvnExternals[1].WorkingRevision := '4711';
  Result.Externals := True;
end;

function Step(const AArguments: TArray<string>; AChangesServer: Boolean): TAtlasVcsBranchStep;
begin
  Result := TAtlasVcsBranchStep.Make(AArguments, True, AChangesServer);
end;

function Run(AOutcome: TAtlasVcsOutcome; ADone, AFailed: Integer): TAtlasVcsBranchRun;
begin
  Result := Default(TAtlasVcsBranchRun);
  Result.Outcome := AOutcome;
  Result.Done := ADone;
  Result.Failed := AFailed;
end;

{ TAtlasVcsBranchingCaptionsTests }

procedure TAtlasVcsBranchingCaptionsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasVcsBranchingCaptionsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasVcsBranchingCaptionsTests.LocationOfNeedsRepositoryRoot;
begin
  Assert.AreEqual('Kasse/branches/x', TAtlasVcsBranchingCaptions.LocationOf('  ^/Kasse/branches/x//  '),
    'Leerraum und / am Ende fallen weg');
  Assert.AreEqual('', TAtlasVcsBranchingCaptions.LocationOf('Kasse/branches/x'), 'ohne ^/');
  Assert.AreEqual('', TAtlasVcsBranchingCaptions.LocationOf('^/'), 'nur die Wurzel');
  Assert.AreEqual('', TAtlasVcsBranchingCaptions.LocationOf(''));
end;

procedure TAtlasVcsBranchingCaptionsTests.LocationErrorExplainsWhatIsMissing;
begin
  Assert.AreEqual('Kein erkennbares Layout (trunk, branches, tags): bitte den Ort mit ^/ angeben.',
    TAtlasVcsBranchingCaptions.LocationError('  ', ''));
  Assert.AreEqual('Der Ort muss mit ^/ beginnen und darf keine Leerzeichen, „..“ oder „//“ enthalten.',
    TAtlasVcsBranchingCaptions.LocationError('^/Kasse/../x', 'Kasse/../x'));
  Assert.AreEqual('Der Ort muss mit ^/ beginnen und darf keine Leerzeichen, „..“ oder „//“ enthalten.',
    TAtlasVcsBranchingCaptions.LocationError('Kasse/x', ''), 'ohne ^/ kein Ort');
  Assert.AreEqual('', TAtlasVcsBranchingCaptions.LocationError('^/Kasse/branches/x', 'Kasse/branches/x'));
end;

procedure TAtlasVcsBranchingCaptionsTests.BaseCaptionPerKind;
begin
  Assert.AreEqual('origin/main (Stand des letzten Abrufs)', TAtlasVcsBranchingCaptions.BaseCaption(
    TAtlasVcsBranchBase.Make(TAtlasVcsBranchBaseKind.RemoteMain, 'main', '')), 'ohne Remote: origin');
  Assert.AreEqual('main (lokal)', TAtlasVcsBranchingCaptions.BaseCaption(TAtlasVcsBranchBase.Make(
    TAtlasVcsBranchBaseKind.LocalMain, 'main', '', 'origin')));
  Assert.AreEqual('Kasse/trunk @ HEAD', TAtlasVcsBranchingCaptions.BaseCaption(TAtlasVcsBranchBase.Make(
    TAtlasVcsBranchBaseKind.Head, 'Kasse/trunk', '')), 'HEAD noch nicht ermittelt');
  Assert.AreEqual('Kasse/trunk @ HEAD (r48230)', TAtlasVcsBranchingCaptions.BaseCaption(TAtlasVcsBranchBase.Make(
    TAtlasVcsBranchBaseKind.Head, 'Kasse/trunk', '48230')));
  Assert.AreEqual('Kasse/trunk @ r48100 (Revision der Arbeitskopie)', TAtlasVcsBranchingCaptions.BaseCaption(
    TAtlasVcsBranchBase.Make(TAtlasVcsBranchBaseKind.WorkingCopy, 'Kasse/trunk', '48100')));
  Assert.AreEqual('aktueller Branch feature/12-x', TAtlasVcsBranchingCaptions.BaseCaption(TAtlasVcsBranchBase.Make(
    TAtlasVcsBranchBaseKind.Current, 'feature/12-x', '')));
  Assert.AreEqual('aktueller Stand (HEAD)', TAtlasVcsBranchingCaptions.BaseCaption(TAtlasVcsBranchBase.Make(
    TAtlasVcsBranchBaseKind.Current, '', '')), 'losgelöster HEAD');
end;

procedure TAtlasVcsBranchingCaptionsTests.RemoteBaseNamesItsRemote;
var
  mBase: TAtlasVcsBranchBase;
begin
  // Abruf und Push gehen an den Remote des Hauptbranchs (TAtlasVcsBranchPlan.BaseName); die Auswahl muss
  // denselben nennen.
  mBase := TAtlasVcsBranchBase.Make(TAtlasVcsBranchBaseKind.RemoteMain, 'main', '', 'upstream');
  Assert.AreEqual('upstream/main (Stand des letzten Abrufs)', TAtlasVcsBranchingCaptions.BaseCaption(mBase));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('upstream/main (as of the last fetch)', TAtlasVcsBranchingCaptions.BaseCaption(mBase));
end;

procedure TAtlasVcsBranchingCaptionsTests.StepLinesAreNumberedWithServerMark;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasVcsBranchingCaptions.StepLines(TAtlasVcsKind.Git, [Step(['fetch', 'origin', 'main'], False),
    Step(['push', '-u', 'origin', 'feature/13-y'], True)]);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('1. git fetch origin main', mLines[0]);
  Assert.AreEqual('2. git push -u origin feature/13-y   ← auf dem Server', mLines[1]);
  Assert.AreEqual('1. svn update', TAtlasVcsBranchingCaptions.StepLines(TAtlasVcsKind.Svn,
    [Step(['update'], False)])[0], 'Programm nach Art der Arbeitskopie');
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchingCaptions.StepLines(TAtlasVcsKind.Git, nil))));
end;

procedure TAtlasVcsBranchingCaptionsTests.ExternalChoicesFollowExternal;
var
  mFacts: TAtlasVcsBranchFacts;
  mOptions: TAtlasVcsSvnBranchOptions;
  mChoices: TArray<TAtlasVcsExternalAction>;
begin
  mFacts := SvnFacts;
  mOptions := TAtlasVcsSvnBranchOptions.Default;
  mChoices := TAtlasVcsBranchingCaptions.ExternalChoices(mFacts.SvnExternals[0], mOptions);
  Assert.AreEqual(3, Integer(Length(mChoices)), 'eigenes Repository mit Revision der Arbeitskopie');
  Assert.AreEqual<TAtlasVcsExternalAction>(TAtlasVcsExternalAction.Pin, mChoices[0]);
  Assert.AreEqual<TAtlasVcsExternalAction>(TAtlasVcsExternalAction.Keep, mChoices[1]);
  Assert.AreEqual<TAtlasVcsExternalAction>(TAtlasVcsExternalAction.Branch, mChoices[2]);
  mChoices := TAtlasVcsBranchingCaptions.ExternalChoices(mFacts.SvnExternals[2], mOptions);
  Assert.AreEqual(1, Integer(Length(mChoices)), 'fremd und ohne Revision: nur unverändert');
  Assert.AreEqual<TAtlasVcsExternalAction>(TAtlasVcsExternalAction.Keep, mChoices[0]);
  mFacts.SvnExternals[2].WorkingRevision := '17';
  mChoices := TAtlasVcsBranchingCaptions.ExternalChoices(mFacts.SvnExternals[2], mOptions);
  Assert.AreEqual(2, Integer(Length(mChoices)), 'fremd: festschreiben, aber nicht mitverzweigen');
  Assert.AreEqual<TAtlasVcsExternalAction>(TAtlasVcsExternalAction.Pin, mChoices[0]);
end;

procedure TAtlasVcsBranchingCaptionsTests.ExternalCaptionAndSource;
var
  mFacts: TAtlasVcsBranchFacts;
begin
  mFacts := SvnFacts;
  Assert.AreEqual('festschreiben (r48190)', TAtlasVcsBranchingCaptions.ExternalCaption(mFacts.SvnExternals[0],
    TAtlasVcsExternalAction.Pin));
  Assert.AreEqual('mitverzweigen', TAtlasVcsBranchingCaptions.ExternalCaption(mFacts.SvnExternals[0],
    TAtlasVcsExternalAction.Branch));
  Assert.AreEqual('unverändert', TAtlasVcsBranchingCaptions.ExternalCaption(mFacts.SvnExternals[0],
    TAtlasVcsExternalAction.Keep));
  Assert.AreEqual('unverändert', TAtlasVcsBranchingCaptions.ExternalCaption(mFacts.SvnExternals[0],
    TAtlasVcsExternalAction.Ask), 'noch nicht gewählt');
  Assert.AreEqual('^/Packages/Basis/trunk', TAtlasVcsBranchingCaptions.ExternalSource(mFacts.SvnExternals[0]));
  Assert.AreEqual('^/Packages/Kunden/trunk -r 4711', TAtlasVcsBranchingCaptions.ExternalSource(
    mFacts.SvnExternals[1]), 'feste Revision');
  Assert.AreEqual('https://svn.lieferant.de/k/trunk', TAtlasVcsBranchingCaptions.ExternalSource(
    mFacts.SvnExternals[2]), 'fremdes Repository mit URL');
end;

procedure TAtlasVcsBranchingCaptionsTests.InfoTextByState;
var
  mFacts: TAtlasVcsBranchFacts;
begin
  mFacts := GitFacts(True, False);
  Assert.AreEqual('', TAtlasVcsBranchingCaptions.InfoText(mFacts, 1), 'alles da');
  Assert.AreEqual('Keine Basis gefunden: Den Hauptbranch gibt es weder lokal noch auf origin.',
    TAtlasVcsBranchingCaptions.InfoText(mFacts, 0));
  mFacts.Outcome := TAtlasVcsOutcome.ToolMissing;
  Assert.AreEqual(Format('Keine Arbeitskopie für Git oder SVN gefunden (%s).', [AtlasVcsOutcomeName(
    TAtlasVcsOutcome.ToolMissing)]), TAtlasVcsBranchingCaptions.InfoText(mFacts, 0), 'vor allem anderen');
  mFacts := SvnFacts;
  mFacts.ServerChecked := False;
  Assert.AreEqual('HEAD-Revision wird ermittelt …', TAtlasVcsBranchingCaptions.InfoText(mFacts, 2));
  mFacts.ServerChecked := True;
  mFacts.ServerOutcome := TAtlasVcsOutcome.LoginNeeded;
  Assert.AreEqual(Format('HEAD-Revision nicht ermittelt (%s); kopiert wird der Stand beim Anlegen.',
    [AtlasVcsOutcomeName(TAtlasVcsOutcome.LoginNeeded)]), TAtlasVcsBranchingCaptions.InfoText(mFacts, 2));
end;

procedure TAtlasVcsBranchingCaptionsTests.PreferredBaseFollowsOptions;
var
  mGit: TAtlasVcsGitBranchOptions;
  mFacts: TAtlasVcsBranchFacts;
begin
  mGit := TAtlasVcsGitBranchOptions.Classic;
  Assert.AreEqual<TAtlasVcsBranchBaseKind>(TAtlasVcsBranchBaseKind.LocalMain,
    TAtlasVcsBranchingCaptions.PreferredBase(GitFacts(True, True), mGit, TAtlasVcsSvnSource.Head),
    'wie bisher: lokal vor origin');
  mGit.Base := TAtlasVcsGitBaseOption.Remote;
  Assert.AreEqual<TAtlasVcsBranchBaseKind>(TAtlasVcsBranchBaseKind.RemoteMain,
    TAtlasVcsBranchingCaptions.PreferredBase(GitFacts(True, True), mGit, TAtlasVcsSvnSource.Head));
  Assert.AreEqual<TAtlasVcsBranchBaseKind>(TAtlasVcsBranchBaseKind.WorkingCopy,
    TAtlasVcsBranchingCaptions.PreferredBase(SvnFacts, mGit, TAtlasVcsSvnSource.WorkingCopy), 'SVN-Vorgabe');
  Assert.AreEqual<TAtlasVcsBranchBaseKind>(TAtlasVcsBranchBaseKind.Head,
    TAtlasVcsBranchingCaptions.PreferredBase(SvnFacts, mGit, TAtlasVcsSvnSource.Head));
  mFacts := GitFacts(False, False);
  mFacts.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  Assert.AreEqual<TAtlasVcsBranchBaseKind>(TAtlasVcsBranchBaseKind.Current,
    TAtlasVcsBranchingCaptions.PreferredBase(mFacts, mGit, TAtlasVcsSvnSource.Head), 'ohne Basis');
end;

procedure TAtlasVcsBranchingCaptionsTests.SuggestionsNeedName;
var
  mFacts: TAtlasVcsBranchFacts;
  mOptions: TAtlasVcsSvnBranchOptions;
begin
  mFacts := SvnFacts;
  mOptions := TAtlasVcsSvnBranchOptions.Default;
  mOptions.Key := 'KASSE-42';
  Assert.AreEqual('^/Kasse/branches/KASSE-42-bon', TAtlasVcsBranchingCaptions.SuggestedLocation(mFacts, mOptions,
    'KASSE-42-bon'));
  Assert.AreEqual('', TAtlasVcsBranchingCaptions.SuggestedLocation(mFacts, mOptions, ''), 'ohne Namen');
  Assert.AreEqual(TAtlasVcsBranchPlan.SvnCheckoutFolder(mFacts, mOptions, 'KASSE-42-bon'),
    TAtlasVcsBranchingCaptions.SuggestedFolder(mFacts, mOptions, 'KASSE-42-bon'));
  Assert.AreNotEqual('', TAtlasVcsBranchingCaptions.SuggestedFolder(mFacts, mOptions, 'KASSE-42-bon'));
  Assert.AreEqual('', TAtlasVcsBranchingCaptions.SuggestedFolder(mFacts, mOptions, ''), 'ohne Namen');
  mFacts.LayoutKnown := False;
  Assert.AreEqual('', TAtlasVcsBranchingCaptions.SuggestedLocation(mFacts, mOptions, 'KASSE-42-bon'),
    'ohne Layout');
end;

procedure TAtlasVcsBranchingCaptionsTests.ServerStateInWords;
begin
  Assert.AreEqual('Anmeldung nötig', TAtlasVcsBranchingCaptions.ServerState(TAtlasVcsOutcome.LoginNeeded));
  Assert.AreEqual('Programm fehlt', TAtlasVcsBranchingCaptions.ServerState(TAtlasVcsOutcome.ToolMissing));
  Assert.AreEqual('nicht erreichbar', TAtlasVcsBranchingCaptions.ServerState(TAtlasVcsOutcome.TimedOut));
end;

procedure TAtlasVcsBranchingCaptionsTests.ProgressCountsFromOne;
begin
  Assert.AreEqual('Branch anlegen 1/3: git fetch origin main', TAtlasVcsBranchingCaptions.ProgressText(
    TAtlasVcsKind.Git, 0, 3, Step(['fetch', 'origin', 'main'], False)));
  Assert.AreEqual('Branch anlegen 3/3: svn switch "^/Kasse/branches/mit Leer"', TAtlasVcsBranchingCaptions.ProgressText(
    TAtlasVcsKind.Svn, 2, 3, Step(['switch', '^/Kasse/branches/mit Leer'], False)));
end;

procedure TAtlasVcsBranchingCaptionsTests.FailureNamesStepAndServerSteps;
var
  mSteps: TArray<TAtlasVcsBranchStep>;
  mName: string;
begin
  mSteps := [Step(['push', '-u', 'origin', 'x'], True), Step(['checkout', 'x'], False)];
  mName := AtlasVcsOutcomeName(TAtlasVcsOutcome.TimedOut);
  Assert.AreEqual(Format('Branch anlegen: Schritt 2 (git checkout x) gescheitert: %s. Bereits auf dem Server ' +
    'ausgeführt (nicht zurückgenommen): git push -u origin x.', [mName]), TAtlasVcsBranchingCaptions.FailureText(
    TAtlasVcsKind.Git, mSteps, Run(TAtlasVcsOutcome.TimedOut, 1, 1)));
  Assert.AreEqual(Format('Branch anlegen: Schritt 1 (git push -u origin x) gescheitert: %s.', [mName]),
    TAtlasVcsBranchingCaptions.FailureText(TAtlasVcsKind.Git, mSteps, Run(TAtlasVcsOutcome.TimedOut, 0, 0)),
    'nichts auf dem Server');
  Assert.AreEqual(Format('Branch anlegen gescheitert: %s.', [mName]), TAtlasVcsBranchingCaptions.FailureText(
    TAtlasVcsKind.Git, mSteps, Run(TAtlasVcsOutcome.TimedOut, 0, -1)), 'ohne Schritt');
  Assert.AreEqual(Format('Branch anlegen gescheitert: %s.', [mName]), TAtlasVcsBranchingCaptions.FailureText(
    TAtlasVcsKind.Git, mSteps, Run(TAtlasVcsOutcome.TimedOut, 0, 2)), 'Schritt außerhalb der Liste');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsBranchingCaptionsTests);

end.
