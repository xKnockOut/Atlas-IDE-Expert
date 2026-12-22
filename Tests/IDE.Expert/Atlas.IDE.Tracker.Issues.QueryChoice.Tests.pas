/// <summary>Tests zu Atlas.IDE.Tracker.Issues.QueryChoice.</summary>
/// <remarks>Eigene Abfragen aus den Einstellungen, Wahl mit gespeicherten Suchen, zusätzlicher Filter je
/// Projekt.</remarks>
unit Atlas.IDE.Tracker.Issues.QueryChoice.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.QueryChoice;

type
  /// <summary>Prüft TAtlasQueryChoice.</summary>
  [TestFixture]
  TAtlasQueryChoiceTests = class
  private
    FFolder: string;
    FChoice: TAtlasQueryChoice;
    FTarget: TAtlasTrackerTarget;
    FSettings: TAtlasPluginSettings;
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
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

/// <summary>Im Tracker gespeicherte Suche „Sprint“.</summary>
function SprintQuery: TAtlasSavedQuery;
begin
  Result := TAtlasSavedQuery.Create('7-1', 'Sprint', 'Sprint: {12}', '', True);
end;

{ TAtlasQueryChoiceTests }

procedure TAtlasQueryChoiceTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasQueryChoice-' + TGUID.NewGuid.ToString);
  FChoice := TAtlasQueryChoice.Create(FFolder);
  FTarget := TAtlasTrackerTarget.Create('youtrack', 'https://firma.youtrack.cloud', 'ATL', '');
  FSettings := TAtlasPluginSettings.Defaults;
  FSettings.IssuesQueries := '[{"name":"Fehler","query":"Type: Bug"}]';
  FChoice.Saved.Keep(FTarget, [SprintQuery]);
end;

procedure TAtlasQueryChoiceTests.TearDown;
begin
  FreeAndNil(FChoice);
  FTarget := Default(TAtlasTrackerTarget);
  FSettings := Default(TAtlasPluginSettings);
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
end;

function TAtlasQueryChoiceTests.Chosen(const ASelected: string): string;
var
  mTarget: TAtlasTrackerTarget;
  mQueries: TArray<TAtlasTrackerQuery>;
  mIndex: Integer;
begin
  mTarget := FTarget;
  mQueries := TAtlasQueryChoice.OwnQueries(FSettings, mTarget, '');
  mIndex := FChoice.Choose(FSettings, ASelected, mTarget, mQueries);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryChoiceTests);

end.
