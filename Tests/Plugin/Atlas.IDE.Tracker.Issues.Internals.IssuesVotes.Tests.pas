/// <summary>Tests zur Zahl der Stimmen (#2457) in „Meine Issues“ nach einem Klick im Fenster „Atlas-Issue“
/// (Atlas.IDE.Tracker.Issues.Internals.IssuesVotes).</summary>
/// <remarks>Ohne IDE und ohne Netz.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesVotes.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.Tests.TrackerWelcome;

type
  /// <summary>Stimmen in den gemerkten Listen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesVotesTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    /// <summary>Willkommensseite mit einem Projekt; zählt die Meldungen an die Kacheln.</summary>
    FWelcome: TAtlasTrackerWelcomeFake;
    /// <summary>Hält FWelcome.</summary>
    FWelcomeRef: IAtlasTrackerWelcome;
    /// <summary>Gemeinsamer Stand mit den gemerkten Listen.</summary>
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Tracker des Projekts: YouTrack, KASSE.</summary>
    function Target: TAtlasTrackerTarget;
    /// <summary>KASSE-1 und KASSE-2 mit je einer Stimme.</summary>
    function Issues: TArray<TAtlasTrackerIssue>;
    /// <summary>Stimmen der gemerkten Liste, durch Komma getrennt.</summary>
    function Votes: string;
  public
    /// <summary>Projekt mit einer abgefragten Liste aus zwei Issues.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löst alles wieder.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die neue Zahl steht in der Liste, und die Kachel zeichnet einmal neu.</summary>
    [Test]
    procedure VoteReachesTheList;
    /// <summary>Dieselbe Zahl, ein anderes Issue oder ein anderer Tracker ändert nichts und zeichnet nichts neu.
    /// </summary>
    [Test]
    procedure OthersStayUntouched;
    /// <summary>Auch die eingegrenzte Liste (Sprint-Kachel) zeigt die neue Zahl.</summary>
    [Test]
    procedure VoteReachesTheFilter;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Session,
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Internals.IssuesVotes,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cServer = 'https://youtrack.firma.local';
  cQuery = 'for: me';
  cProject = 'C:\Kasse\Kasse.dproj';

/// <summary>Der Tracker aus der .atlas: YouTrack, Projekt KASSE.</summary>
function TeamTracker(AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, cServer, 'KASSE', '');
end;

/// <summary>Issue AKey mit einer Stimme.</summary>
function Issue(const AKey: string): TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := AKey;
  Result.Votes := 1;
end;

{ TAtlasIssuesVotesTests }

procedure TAtlasIssuesVotesTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
  mState: TAtlasIssuesState;
begin
  FSettings := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.TeamTracker := TeamTracker;
  TTrackerTestEnvironment.Use(mWindows);
  FWelcome := TAtlasTrackerWelcomeFake.Create(cProject);
  FWelcomeRef := FWelcome;
  FContext := TAtlasIdeIssuesContext.Create(FWelcomeRef, nil, TTrackerTestEnvironment.Current);
  FContext.Started := True;
  mState := TAtlasIssuesState.Empty;
  TAtlasMyIssues.Recorded(mState, Target, EncodeDate(2026, 12, 23), True, Issues, TAtlasCiFetchError.None);
  FContext.SaveState(FContext.Selection.CurrentProject, mState);
end;

procedure TAtlasIssuesVotesTests.TearDown;
begin
  FreeAndNil(FContext);
  FWelcome := nil;
  FWelcomeRef := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
end;

function TAtlasIssuesVotesTests.Target: TAtlasTrackerTarget;
begin
  Result := TeamTracker('');
  Result.Query := cQuery;
end;

function TAtlasIssuesVotesTests.Issues: TArray<TAtlasTrackerIssue>;
begin
  Result := TArray<TAtlasTrackerIssue>.Create(Issue('KASSE-1'), Issue('KASSE-2'));
end;

function TAtlasIssuesVotesTests.Votes: string;
var
  mIssue: TAtlasTrackerIssue;
begin
  Result := '';
  for mIssue in FContext.StateOf(FContext.Selection.CurrentProject).Items do
  begin
    Result := Result + IntToStr(mIssue.Votes) + ',';
  end;
end;

procedure TAtlasIssuesVotesTests.VoteReachesTheList;
begin
  // Aus der Vorschau kommt der Tracker ohne die Abfrage der Liste.
  TAtlasIssuesVotes.Keep(FContext, TeamTracker(''), 'KASSE-2', 2);
  Assert.AreEqual('1,2,', Votes);
  Assert.AreEqual(TAtlasTrackerTileIds.cIssues + ';', FWelcome.Contents);
end;

procedure TAtlasIssuesVotesTests.OthersStayUntouched;
var
  mOther: TAtlasTrackerTarget;
begin
  TAtlasIssuesVotes.Keep(FContext, Target, 'KASSE-1', 1);
  TAtlasIssuesVotes.Keep(FContext, Target, 'KASSE-3', 5);
  mOther := Target;
  mOther.Project := 'LAGER';
  TAtlasIssuesVotes.Keep(FContext, mOther, 'KASSE-1', 5);
  Assert.AreEqual('1,1,', Votes);
  Assert.AreEqual('', FWelcome.Contents);
end;

procedure TAtlasIssuesVotesTests.VoteReachesTheFilter;
var
  mFilter: TAtlasIssuesFilter;
begin
  mFilter.Caption := 'Sprint 7';
  mFilter.Project := FContext.Selection.CurrentProject;
  mFilter.Issues := TArray<TAtlasTrackerIssue>.Create(Issue('KASSE-9'));
  FContext.Filter := mFilter;
  TAtlasIssuesVotes.Keep(FContext, Target, 'KASSE-9', 4);
  Assert.AreEqual(4, FContext.Filter.Issues[0].Votes);
  Assert.AreEqual('1,1,', Votes);
  Assert.AreEqual(TAtlasTrackerTileIds.cIssues + ';', FWelcome.Contents);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssuesVotesTests);

end.
