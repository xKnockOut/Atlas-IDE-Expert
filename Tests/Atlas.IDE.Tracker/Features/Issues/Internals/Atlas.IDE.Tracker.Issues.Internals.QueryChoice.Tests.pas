/// <summary>Tests zu Atlas.IDE.Tracker.Issues.Internals.QueryChoice.</summary>
/// <remarks>Eigene Abfragen aus den Einstellungen, Wahl mit gespeicherten Suchen, zusätzlicher Filter je
/// Projekt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.QueryChoice.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.QueryChoice;

type
  /// <summary>Prüft TAtlasQueryChoice.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryChoiceTests = class
  private
    FFolder: string;
    FChoice: TAtlasQueryChoice;
    FTarget: TAtlasTrackerTarget;
    FSettings: TAtlasTrackerIssuesValues;
    /// <summary>Name der Abfrage, die ohne bzw. mit gemerkter Wahl ASelected gilt, und ihr Suchtext.</summary>
    function Chosen(const ASelected: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OwnQueriesFallBackToDefault;
    [Test]
    procedure SavedQueryIsChosen;
    [Test]
    procedure SwitchesHideSavedQueries;
    [Test]
    procedure ExtraFilterBelongsToProject;
    /// <summary>Bekommt das Projekt einen anderen Server, entfällt der Filter: Er ist in der Sprache des vorigen
    /// Trackers geschrieben. Ein anderes Tracker-Projekt desselben Servers behält ihn.</summary>
    [Test]
    procedure ExtraFilterBelongsToServer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

/// <summary>Im Tracker gespeicherte Suche „Sprint“.</summary>
function SprintQuery: TAtlasSavedQuery;
begin
  Result := TAtlasSavedQuery.Create('7-1', 'Sprint', 'Sprint: {12}', '', True);
end;

{ TAtlasQueryChoiceTests }

procedure TAtlasQueryChoiceTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasQueryChoice-' + TGUID.NewGuid.ToString);
  FChoice := TAtlasQueryChoice.Create(FFolder, TTrackerTestEnvironment.Files);
  FTarget := TAtlasTrackerTarget.Create('youtrack', 'https://firma.youtrack.cloud', 'ATL', '');
  FSettings := TAtlasTrackerIssuesSettings.Defaults;
  FSettings.IssuesQueries := '[{"name":"Fehler","query":"Type: Bug"}]';
  FChoice.Saved.Keep(FTarget, [SprintQuery], True);
end;

procedure TAtlasQueryChoiceTests.TearDown;
begin
  FreeAndNil(FChoice);
  FTarget := Default(TAtlasTrackerTarget);
  FSettings := Default(TAtlasTrackerIssuesValues);
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
end;

function TAtlasQueryChoiceTests.Chosen(const ASelected: string): string;
var
  mTarget: TAtlasTrackerTarget;
  mQueries: TArray<TAtlasTrackerQuery>;
  mIndex: Integer;
  mPlugin: TAtlasPluginSettings;
begin
  mPlugin := TAtlasPluginSettings.Defaults;
  TAtlasTrackerIssuesSettings.StoreIn(FSettings, mPlugin);
  mTarget := FTarget;
  mQueries := TAtlasQueryChoice.OwnQueries(FSettings, mTarget, '');
  mIndex := FChoice.Choose(mPlugin, ASelected, mTarget, mQueries);
  Result := mQueries[mIndex].Name + '|' + mTarget.Query;
end;

procedure TAtlasQueryChoiceTests.OwnQueriesFallBackToDefault;
var
  mQueries: TArray<TAtlasTrackerQuery>;
begin
  FSettings.IssuesQueries := '[]';
  mQueries := TAtlasQueryChoice.OwnQueries(FSettings, FTarget, '');
  Assert.AreEqual(1, Integer(Length(mQueries)));
  Assert.AreEqual('', mQueries[0].Query, 'ohne eigene Abfrage gilt „Mir zugewiesen“');
end;

procedure TAtlasQueryChoiceTests.SavedQueryIsChosen;
begin
  Assert.AreEqual('Fehler|Type: Bug', Chosen(''), 'ohne Wahl die erste');
  Assert.AreEqual('Sprint|Sprint: {12}', Chosen(TAtlasTrackerQuery.FromSaved(SprintQuery, FTarget).Key));
  Assert.AreEqual('Fehler|Type: Bug', Chosen('weg'), 'gemerkte Suche gibt es nicht mehr');
end;

procedure TAtlasQueryChoiceTests.SwitchesHideSavedQueries;
var
  mKey: string;
begin
  mKey := TAtlasTrackerQuery.FromSaved(SprintQuery, FTarget).Key;
  FSettings.IssuesSavedQueries := False;
  Assert.AreEqual('Fehler|Type: Bug', Chosen(mKey), 'issues.savedQueries aus');
  FSettings.IssuesSavedQueries := True;
  FSettings.IssuesQueryPicker := False;
  Assert.AreEqual('Fehler|Type: Bug', Chosen(mKey), 'ohne Klappliste');
end;

procedure TAtlasQueryChoiceTests.ExtraFilterBelongsToProject;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  FTarget.Query := 'Type: Bug';
  Assert.AreEqual('Type: Bug', FChoice.Narrowed('C:\A.dproj', mProvider, FTarget), 'ohne Filter');
  FChoice.Narrow('C:\A.dproj', '  tag: Neu ');
  Assert.AreEqual('tag: Neu', FChoice.ExtraOf('c:\a.dproj'));
  Assert.AreEqual('', FChoice.ExtraOf('C:\B.dproj'), 'anderes Projekt');
  Assert.AreEqual('Type: Bug', FChoice.Narrowed('C:\B.dproj', mProvider, FTarget), 'anderes Projekt');
  Assert.AreEqual('(Type: Bug) and (tag: Neu)', FChoice.Narrowed('C:\A.dproj', mProvider, FTarget));
end;

procedure TAtlasQueryChoiceTests.ExtraFilterBelongsToServer;
const
  cProject = 'C:\A.dproj';
var
  mYouTrack, mGitHub: IAtlasTrackerProvider;
  mOther: TAtlasTrackerTarget;
begin
  mYouTrack := TAtlasYouTrackTracker.Create;
  mGitHub := TAtlasGitHubTracker.Create;
  FTarget.Query := 'Type: Bug';
  FChoice.Narrow(cProject, 'tag: Neu');
  FChoice.Narrowed(cProject, mYouTrack, FTarget);
  mOther := FTarget;
  mOther.Project := 'KASSE';
  Assert.AreEqual('(Type: Bug) and (tag: Neu)', FChoice.Narrowed(cProject, mYouTrack, mOther), 'gleicher Server');
  mOther := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', 'beispiel/shop', 'is:open');
  FChoice.Narrowed('C:\B.dproj', mGitHub, mOther);
  Assert.AreEqual('tag: Neu', FChoice.ExtraOf(cProject), 'ein anderes Projekt ändert nichts');
  Assert.AreEqual('is:open', FChoice.Narrowed(cProject, mGitHub, mOther));
  Assert.AreEqual('', FChoice.ExtraOf(cProject));
  Assert.AreEqual('Type: Bug', FChoice.Narrowed(cProject, mYouTrack, FTarget), 'er kommt nicht zurück');
  FChoice.Narrow(cProject, 'label:neu');
  Assert.AreEqual('is:open label:neu', FChoice.Narrowed(cProject, mGitHub, mOther));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryChoiceTests);

end.
