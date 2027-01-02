/// <summary>Tests der Issue-Kennungen im Text des gezeigten Issues
/// (Atlas.IDE.Tracker.Issues.Internals.IssueTextLinks).</summary>
/// <remarks>Fenster und Transport sind Ersatz im Speicher; Kontext, Kurzabfrage und Anbieter sind echt. Abgefragt wird
/// deshalb in einem Thread; Settle wartet ihn ab und stellt seine Antwort zu.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueTextLinks.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.IssueLookups,
  Atlas.IDE.Tracker.Issues.Internals.IssueTextLinks;

type
  /// <summary>Tests von TAtlasIdeIssueTextLinks.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueTextLinksTests = class
  private
    FSettings: TAtlasSettingsSource;
    /// <summary>Hält die Rückrufe am Leben, wie die Vorschau.</summary>
    FKeep: IInterface;
    FContext: TAtlasIdeIssueContext;
    FLookups: TAtlasIdeIssueLookups;
    /// <summary>Prüfling.</summary>
    FLinks: TAtlasIdeIssueTextLinks;
    /// <summary>Inhalt des Fensters.</summary>
    FView: IAtlasIssueView;
    /// <summary>So oft hat das Fenster seinen Text neu gesetzt.</summary>
    FRebuilds: Integer;
    /// <summary>So oft hat Select nach den eingetragenen Trackern gefragt.</summary>
    FTargetReads: Integer;
    /// <summary>Antworten des Trackers; FSignedIn hält sie.</summary>
    FTransport: TFakeTransport;
    /// <summary>Transport mit Token; nil = nicht angemeldet.</summary>
    FSignedIn: IAtlasCiTransport;
    /// <summary>Einstellungen mit issues.preview.issueLinks AEnabled.</summary>
    procedure UseIssueLinks(AEnabled: Boolean);
    /// <summary>Text von ADescription nach Linked, Links als „[Text>Ziel]“.</summary>
    function LinkedText(const ADescription: string): string;
    /// <summary>Lädt die Zustände zu ADescription und einem Kommentar AComment.</summary>
    procedure Load(const ADescription, AComment: string);
    /// <summary>Gezeigtes Issue #812 mit ADescription und einem Kommentar AComment.</summary>
    function DetailsWith(const ADescription, AComment: string): TAtlasTrackerDetails;
    /// <summary>Hat Atlas das Issue APath („Repository/issues/Nummer“) abgefragt?</summary>
    function Asked(const APath: string): Boolean;
    /// <summary>Wartet laufende Abfragen ab und stellt ihre Antworten zu, bis keine mehr folgt.</summary>
    procedure Settle;
  public
    /// <summary>Offenes Fenster mit #812 aus beispiel/atlas, angemeldet; #42 ist dort und in beispiel/anderes
    /// geschlossen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt Fenster und Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Mit ausgeschaltetem issues.preview.issueLinks bleibt der Text, wie er ist, und nichts wird gefragt; der
    /// Schalter gilt ab dem nächsten Select.</summary>
    [Test]
    procedure SwitchedOffLeavesTheText;
    /// <summary>„#42“ gibt es in jedem Repository: Es gehört zu dem des gewählten Issues, beim Öffnen wie beim
    /// Nachladen.</summary>
    [Test]
    procedure KeyBelongsToTheSelectedIssue;
    /// <summary>Zustände aus Beschreibung und Kommentaren: einmal neu setzen, danach stehen sie im Text.</summary>
    [Test]
    procedure LoadedStatesShowOnce;
    /// <summary>Nach Cancel, dem nächsten Select und Stop setzt eine späte Antwort nichts neu.</summary>
    [Test]
    procedure LateAnswerDoesNotRebuild;
    /// <summary>Wurde das Fenster mitten im Nachladen verborgen, holt das erneute Zeigen es nach, am nächsten Issue
    /// nicht mehr (#4307).</summary>
    [Test]
    procedure HiddenWindowIsCaughtUp;
    /// <summary>Wurde das Fenster verborgen, während das Issue selbst noch lud, fragt das erneute Zeigen die Zustände zum
    /// Stand aus dem Zwischenspeicher ab (#4307).</summary>
    [Test]
    procedure HiddenBeforeTheFirstLoadIsCaughtUp;
    /// <summary>Klick auf einen Link im Text: Vorschau mit Token, sonst Browser; fremde Adressen selbst; nichts ohne
    /// passenden Tracker und nach dem Abmelden.</summary>
    [Test]
    procedure OpensPreviewPageOrNothing;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.Plugin.Markdown.Doc,
  Atlas.IDE.Tracker.Issues.Internals.NoticeText,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Internals.TextLinks,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cApi = 'https://api.github.com/repos/';
  /// <summary>Repository, das nur in den Einstellungen steht.</summary>
  cOther = 'beispiel/anderes';
  cLink = '[#42>' + TAtlasIssueTextLinks.cPrefix + '#42]';

type
  /// <summary>Inhalt des Fensters, der das Neusetzen der Beschreibung zählt.</summary>
  TCountingView = class(TFakeIssueView, IAtlasIssueView)
  private
    /// <summary>Test, der zählt.</summary>
    FTests: TAtlasIdeIssueTextLinksTests;
  public
    /// <summary>Inhalt für ATests.</summary>
    constructor Create(ATests: TAtlasIdeIssueTextLinksTests);
    /// <inheritdoc/>
    procedure ReplaceText(const AField, AText: string);
  end;

{ TCountingView }

constructor TCountingView.Create(ATests: TAtlasIdeIssueTextLinksTests);
begin
  inherited Create;
  FTests := ATests;
end;

procedure TCountingView.ReplaceText(const AField, AText: string);
begin
  inherited ReplaceText(AField, AText);
  Inc(FTests.FRebuilds);
end;

/// <summary>GitHub-Ziel AProject.</summary>
function Repository(const AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', AProject, '');
end;

{ TAtlasIdeIssueTextLinksTests }

procedure TAtlasIdeIssueTextLinksTests.Setup;
const
  cClosed = '{"number": %d, "title": "Vorgänger", "state": "closed"}';
var
  mDetails: TAtlasTrackerDetails;
begin
  FSettings := TAtlasSettings.Source;
  UseIssueLinks(True);
  FRebuilds := 0;
  FTargetReads := 0;
  FTransport := TFakeTransport.Create;
  FSignedIn := FTransport;
  FTransport.Answer(cApi + 'beispiel/atlas/issues/42', 200, Format(cClosed, [42]));
  FTransport.Answer(cApi + 'beispiel/atlas/issues/43', 200, Format(cClosed, [43]));
  FTransport.Answer(cApi + cOther + '/issues/42', 200, Format(cClosed, [42]));
  FView := TCountingView.Create(Self);
  UseIssueView(FView);
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := '#812';
  FView.ShowDetails(mDetails, 0, '', False);
  FKeep := TInterfacedObject.Create;
  FContext := TAtlasIdeIssueContext.Create(FKeep as TInterfacedObject,
    function(const AProvider: string): IAtlasTrackerProvider
    begin
      Result := TAtlasGitHubTracker.Create;
    end,
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FSignedIn;
    end, '', TTrackerTestEnvironment.Current);
  FContext.Start;
  FLookups := TAtlasIdeIssueLookups.Create(FContext);
  FLinks := TAtlasIdeIssueTextLinks.Create(FLookups,
    function: TArray<TAtlasTrackerTarget>
    begin
      Inc(FTargetReads);
      Result := TArray<TAtlasTrackerTarget>.Create(Repository(cOther));
    end, TTrackerTestEnvironment.Views);
  FLinks.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#812'));
end;

procedure TAtlasIdeIssueTextLinksTests.TearDown;
begin
  Settle;
  FreeAndNil(FLinks);
  FreeAndNil(FLookups);
  FreeAndNil(FContext);
  FKeep := nil;
  FView := nil;
  FSignedIn := nil;
  FTransport := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdeIssueTextLinksTests.UseIssueLinks(AEnabled: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesPreviewIssueLinks', AEnabled);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasIdeIssueTextLinksTests.LinkedText(const ADescription: string): string;
var
  mSegments: TArray<TAtlasMarkdownSegment>;
  mRun: TAtlasDocRun;
begin
  Result := '';
  mSegments := FLinks.Linked(TAtlasMarkdown.Segments(ADescription));
  for mRun in mSegments[0].Doc.Sections[0].Runs do
  begin
    if mRun.Kind = TAtlasDocRunKind.Link then
    begin
      Result := Result + '[' + mRun.Text + '>' + mRun.Target + ']';
    end
    else
    begin
      Result := Result + mRun.Text;
    end;
  end;
end;

function TAtlasIdeIssueTextLinksTests.DetailsWith(const ADescription, AComment: string): TAtlasTrackerDetails;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Key := '#812';
  Result.Description := ADescription;
  SetLength(Result.Comments, 1);
  Result.Comments[0].Text := AComment;
end;

procedure TAtlasIdeIssueTextLinksTests.Load(const ADescription, AComment: string);
begin
  FLinks.Load(DetailsWith(ADescription, AComment));
end;

function TAtlasIdeIssueTextLinksTests.Asked(const APath: string): Boolean;
var
  mCall: string;
begin
  Result := False;
  for mCall in FTransport.Calls do
  begin
    Result := Result or (mCall = cApi + APath);
  end;
end;

procedure TAtlasIdeIssueTextLinksTests.Settle;
const
  /// <summary>Mehr Kennungen nennt kein Test.</summary>
  cMaxLookups = 4;
var
  mIndex: Integer;
begin
  for mIndex := 1 to cMaxLookups do
  begin
    FContext.ReleaseThreads(True);
    CheckSynchronize;
  end;
end;

procedure TAtlasIdeIssueTextLinksTests.SwitchedOffLeavesTheText;
begin
  Assert.AreEqual('Siehe ' + cLink + '.', LinkedText('Siehe #42.'));
  UseIssueLinks(False);
  Assert.AreEqual('Siehe ' + cLink + '.', LinkedText('Siehe #42.'), 'gilt erst ab dem nächsten Issue');
  FTargetReads := 0;
  FLinks.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#812'));
  Assert.AreEqual('Siehe #42.', LinkedText('Siehe #42.'));
  Load('Siehe #42.', '');
  Settle;
  Assert.AreEqual(0, Integer(Length(FTransport.Calls)), 'nichts nachladen');
  Assert.AreEqual(0, FTargetReads);
end;

procedure TAtlasIdeIssueTextLinksTests.KeyBelongsToTheSelectedIssue;
var
  mLink: TAtlasIssueTextLink;
begin
  Assert.IsTrue(FLinks.Resolve(TAtlasIssueTextLinks.cPrefix + '#42', mLink));
  Assert.AreEqual('beispiel/atlas', mLink.Target.Project);
  Assert.AreEqual('#42', mLink.Key);
  FLinks.Select(TAtlasIssueHistoryEntry.Create(Repository(cOther), '#812'));
  Assert.IsTrue(FLinks.Resolve(TAtlasIssueTextLinks.cPrefix + '#42', mLink));
  Assert.AreEqual(cOther, mLink.Target.Project);
  Load('Siehe #42.', '');
  Settle;
  Assert.IsTrue(Asked(cOther + '/issues/42'), 'dort nachgeladen');
  Assert.IsFalse(Asked('beispiel/atlas/issues/42'));
  Assert.IsFalse(FLinks.Resolve('https://beispiel.de', mLink), 'keine Kennung');
end;

procedure TAtlasIdeIssueTextLinksTests.LoadedStatesShowOnce;
begin
  Load('Siehe #42.', 'Auch #43.');
  Assert.AreEqual('Siehe ' + cLink + '.', LinkedText('Siehe #42.'), 'noch ohne Zustand');
  Settle;
  Assert.AreEqual(1, FRebuilds, 'einmal am Ende');
  Assert.AreEqual('Siehe ' + cLink + ' (' + TAtlasTrackerNoticeText.StateText('closed') + ').',
    LinkedText('Siehe #42.'));
  Assert.IsTrue(LinkedText('Auch #43.').Contains(TAtlasTrackerNoticeText.StateText('closed')), 'aus dem Kommentar');
  Load('Siehe #42.', 'Auch #43.');
  Settle;
  Assert.AreEqual(1, FRebuilds, 'alles frisch: nichts Neues');
end;

procedure TAtlasIdeIssueTextLinksTests.LateAnswerDoesNotRebuild;
begin
  Load('Siehe #42.', '');
  FLinks.Cancel;
  Settle;
  Assert.IsTrue(Asked('beispiel/atlas/issues/42'), 'die Antwort kam noch');
  Assert.AreEqual(0, FRebuilds, 'abgebrochen');
  Load('Siehe #43.', '');
  FLinks.Select(TAtlasIssueHistoryEntry.Create(Repository(cOther), '#812'));
  Settle;
  Assert.IsTrue(Asked('beispiel/atlas/issues/43'));
  Assert.AreEqual(0, FRebuilds, 'anderes Issue');
  Load('Siehe #42.', '');
  FLinks.Stop;
  Settle;
  Assert.IsTrue(Asked(cOther + '/issues/42'));
  Assert.AreEqual(0, FRebuilds, 'abgemeldet');
  FTargetReads := 0;
  FLinks.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#812'));
  Assert.AreEqual(0, FTargetReads, 'die Einstellungen fragt danach niemand mehr');
end;

procedure TAtlasIdeIssueTextLinksTests.HiddenWindowIsCaughtUp;
begin
  Load('Siehe #42.', 'Auch #43.');
  FLinks.Cancel;
  Settle;
  Assert.IsFalse(Asked('beispiel/atlas/issues/43'), 'abgebrochen');
  FLinks.CatchUp(DetailsWith('Siehe #42.', 'Auch #43.'));
  Settle;
  Assert.IsTrue(Asked('beispiel/atlas/issues/43'), 'nachgeholt');
  Assert.AreEqual(1, FRebuilds);
  FLinks.CatchUp(DetailsWith('Siehe #44.', ''));
  Settle;
  Assert.IsFalse(Asked('beispiel/atlas/issues/44'), 'nur nach einem Abbruch');
  Load('Siehe #44.', '');
  FLinks.Select(TAtlasIssueHistoryEntry.Create(Repository(cOther), '#812'));
  Settle;
  FLinks.CatchUp(DetailsWith('Siehe #42.', ''));
  Settle;
  Assert.IsFalse(Asked(cOther + '/issues/42'), 'anderes Issue');
end;

procedure TAtlasIdeIssueTextLinksTests.HiddenBeforeTheFirstLoadIsCaughtUp;
begin
  FLinks.CatchUp(DetailsWith('Siehe #42.', ''));
  Settle;
  Assert.IsFalse(Asked('beispiel/atlas/issues/42'), 'das Issue lädt noch');
  FLinks.Cancel;
  FLinks.CatchUp(DetailsWith('Siehe #42.', ''));
  Settle;
  Assert.IsTrue(Asked('beispiel/atlas/issues/42'), 'nachgeholt');
  Assert.AreEqual(1, FRebuilds);
  FLinks.Cancel;
  FLinks.CatchUp(DetailsWith('Siehe #43.', ''));
  Settle;
  Assert.IsFalse(Asked('beispiel/atlas/issues/43'), 'nur einmal');
  FLinks.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#812'));
  Load('', '');
  FLinks.Cancel;
  FLinks.CatchUp(DetailsWith('Siehe #43.', ''));
  Settle;
  Assert.IsFalse(Asked('beispiel/atlas/issues/43'), 'geladen war schon');
end;

procedure TAtlasIdeIssueTextLinksTests.OpensPreviewPageOrNothing;
const
  cKey = TAtlasIssueTextLinks.cPrefix + '#42';
var
  mLink: TAtlasIssueTextLink;
begin
  Assert.IsTrue(FLinks.OpenOf(cKey, FContext, mLink) = TAtlasIssueLinkOpen.Preview, 'angemeldet');
  Assert.AreEqual('#42', mLink.Key);
  Assert.AreEqual('beispiel/atlas', mLink.Target.Project);
  Assert.IsTrue(FLinks.OpenOf('https://beispiel.de/seite', FContext, mLink) = TAtlasIssueLinkOpen.Page);
  Assert.AreEqual('', mLink.Key);
  FSignedIn := nil;
  FTransport := nil;
  Assert.IsTrue(FLinks.OpenOf(cKey, FContext, mLink) = TAtlasIssueLinkOpen.IssuePage, 'ohne Token: Browser');
  Assert.AreEqual('#42', mLink.Key);
  Assert.IsTrue(FLinks.OpenOf(TAtlasIssueTextLinks.cPrefix + 'ABC-1', FContext, mLink) = TAtlasIssueLinkOpen.None,
    'kein YouTrack eingetragen');
  FContext.Stop;
  Assert.IsTrue(FLinks.OpenOf(cKey, FContext, mLink) = TAtlasIssueLinkOpen.None, 'abgemeldet');
  Assert.IsTrue(FLinks.OpenOf('https://beispiel.de/seite', FContext, mLink) = TAtlasIssueLinkOpen.Page,
    'darüber entscheidet die Shell');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueTextLinksTests);

end.
