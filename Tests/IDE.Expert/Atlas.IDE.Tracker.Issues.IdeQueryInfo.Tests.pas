/// <summary>Tests des Dienstes für gespeicherte Suchen und Trefferzahlen (#2439, #2440) ohne IDE und Netz.</summary>
unit Atlas.IDE.Tracker.Issues.IdeQueryInfo.Tests;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.IdeQueryInfo,
  Atlas.IDE.Tracker.Issues.QueryInfo,
  Atlas.IDE.Tracker.Issues.SavedQueryBook,
  Atlas.Core.Tracker.TestSupport;

type
  /// <summary>Fristen, Reihenfolge der Projekte und Einstellungen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeQueryInfoTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Antworten des Servers.</summary>
    FFake: TFakeMethodTransport;
    /// <summary>Hält FFake.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Ablage der Suchen.</summary>
    FBook: TAtlasSavedQueryBook;
    /// <summary>Geprüfter Dienst.</summary>
    FInfo: TAtlasIdeQueryInfo;
    /// <summary>Gezeigte Projekte.</summary>
    FProjects: TArray<string>;
    /// <summary>Was ankam: „Projekt=Zahlen;“ und „Suchen;“.</summary>
    FSeen: string;
    /// <summary>Wartende Ergebnisse; nur mit FDelayed.</summary>
    FWaiting: TList<TProc>;
    /// <summary>Ergebnisse sammeln statt sofort zustellen.</summary>
    FDelayed: Boolean;
    /// <summary>Stand der Testuhr in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>Anbieter der Projekte.</summary>
    FProvider: string;
    /// <summary>Projekt beim Tracker; leer = wie das Projekt der IDE.</summary>
    FTracker: string;
    /// <summary>Anzahl der eigenen Abfragen.</summary>
    FOwn: Integer;
    /// <summary>Beiträge mit festen Antworten.</summary>
    function Hooks: TAtlasQueryInfoHooks;
    /// <summary>Projekt bei FProvider mit FOwn eigenen Abfragen; ohne Namen kein Tracker.</summary>
    function Plan(const AProject: string; out APlan: TAtlasQueryInfoPlan): Boolean;
    /// <summary>Arbeit sofort, das Ergebnis sofort oder auf Abruf.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Schalter issues.savedQueries, issues.counts.queries und issues.queryPicker.</summary>
    procedure Switch(ASaved, ACounts, APicker: Boolean);
    /// <summary>Aufrufe seit dem letzten Mal: S je Liste der Suchen, Z je Zählung.</summary>
    function Asked: string;
  public
    /// <summary>Ein Projekt, eine gespeicherte Suche, alles eingeschaltet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Lädt, zählt und meldet beides; danach ist nichts fällig.</summary>
    [Test]
    procedure LoadsCountsAndRests;
    /// <summary>Zahlen nach zehn Minuten, Suchen nach einer Stunde neu; „Jetzt abfragen“ sofort.</summary>
    [Test]
    procedure FollowsTheClock;
    /// <summary>Jedes gezeigte Projekt kommt dran, eines nach dem anderen.</summary>
    [Test]
    procedure WalksThroughProjects;
    /// <summary>Während eine Frage läuft, beginnt keine zweite.</summary>
    [Test]
    procedure OneQuestionAtATime;
    /// <summary>issues.savedQueries aus: keine Suchen; issues.counts.queries aus: keine Zahlen; ohne Klappliste
    /// nichts.</summary>
    [Test]
    procedure SettingsSwitchOff;
    /// <summary>Ohne Zugang kein Aufruf und kein Wiederholen bei jeder Anzeige.</summary>
    [Test]
    procedure WithoutTokenItRests;
    /// <summary>Andere Abfragen zählen sofort neu.</summary>
    [Test]
    procedure OtherQueriesCountAtOnce;
    /// <summary>Anderes Projekt beim Tracker zum selben Delphi-Projekt: zählt sofort neu.</summary>
    [Test]
    procedure OtherTrackerCountsAtOnce;
    /// <summary>Wechselt der Tracker während der Frage, verfällt ihre Antwort und der neue wird gezählt.</summary>
    [Test]
    procedure DropsNumbersOfTheOldTracker;
    /// <summary>Kommt keine Antwort, geht es nach fünf Minuten weiter; die späte Antwort zählt nicht mehr.</summary>
    [Test]
    procedure LostAnswerDoesNotBlock;
    /// <summary>„Jetzt abfragen“ oder ein neues Token während einer Frage: Ihre Antwort setzt keine neue Frist.
    /// </summary>
    [Test]
    procedure ExpireWhileAskingAsksAgain;
    /// <summary>Mehrere GitHub-Projekte zählen zusammen höchstens cGitHubPerMinute Suchen je Minute.</summary>
    [Test]
    procedure GitHubProjectsShareTheLimit;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://beispiel.youtrack.cloud';
  /// <summary>Eine Minute in Millisekunden.</summary>
  cMinute = 60 * 1000;

{ TAtlasIdeQueryInfoTests }

procedure TAtlasIdeQueryInfoTests.Setup;
var
  mFolder: string;
begin
  FSource := TAtlasSettings.Source;
  TAtlasTrackerFiles.Install(TAtlasTrackerLocalFiles.Create, nil);
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasIdeQueryInfo-' + TGUID.NewGuid.ToString);
  FNow := cMinute;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
  FFake := TFakeMethodTransport.Create;
  FTransport := FFake;
  FFake.Answer('GET', cServer + '/api/users/me', 200, '{"login":"marie"}');
  FFake.Answer('GET', cServer + '/api/savedQueries', 200, '[{"id":"7-1","name":"Sprint","query":"#Sprint"}]');
  FFake.Answer('POST', cServer + '/api/issuesGetter/count', 200, '{"count":4}');
  FWaiting := TList<TProc>.Create;
  FDelayed := False;
  FProjects := TArray<string>.Create('ATL');
  FProvider := 'youtrack';
  FTracker := '';
  FOwn := 1;
  FSeen := '';
  Switch(True, True, True);
  FBook := TAtlasSavedQueryBook.Create(mFolder);
  FInfo := TAtlasIdeQueryInfo.Create(Hooks, FBook);
end;

procedure TAtlasIdeQueryInfoTests.TearDown;
begin
  FreeAndNil(FInfo);
  FreeAndNil(FBook);
  FreeAndNil(FWaiting);
  FTransport := nil;
  FFake := nil;
  FProjects := nil;
  FProvider := '';
  FTracker := '';
  FSeen := '';
  TAtlasTicks.SetClock(nil);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TAtlasTrackerFiles.Uninstall;
end;

procedure TAtlasIdeQueryInfoTests.Switch(ASaved, ACounts, APicker: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesSavedQueries := ASaved;
  mSettings.IssuesCountsQueries := ACounts;
  mSettings.IssuesQueryPicker := APicker;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasIdeQueryInfoTests.Plan(const AProject: string; out APlan: TAtlasQueryInfoPlan): Boolean;
var
  mProject: string;
  mIndex: Integer;
begin
  APlan := Default(TAtlasQueryInfoPlan);
  Result := AProject <> '';
  if Result then
  begin
    mProject := FTracker;
    if mProject = '' then
    begin
      mProject := AProject;
    end;
    APlan.Target := TAtlasTrackerTarget.Create(FProvider, cServer, mProject, '');
    SetLength(APlan.Own, FOwn);
    for mIndex := 0 to FOwn - 1 do
    begin
      APlan.Own[mIndex] := TAtlasTrackerQuery.Create('Offen' + IntToStr(mIndex), 'State: Open', '', '');
    end;
  end;
end;

function TAtlasIdeQueryInfoTests.Run(const AWork, ADone: TProc): Boolean;
begin
  AWork();
  Result := True;
  if FDelayed then
  begin
    FWaiting.Add(ADone);
  end
  else
  begin
    ADone();
  end;
end;

function TAtlasIdeQueryInfoTests.Hooks: TAtlasQueryInfoHooks;
begin
  Result.Projects :=
    function: TArray<string>
    begin
      Result := FProjects;
    end;
  Result.Plan := Plan;
  Result.Provider :=
    function(AName: string): IAtlasTrackerProvider
    begin
      if AName = 'github' then
      begin
        Result := TAtlasGitHubTracker.Create;
      end
      else
      begin
        Result := TAtlasYouTrackTracker.Create;
      end;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
    end;
  Result.Run := Run;
  Result.Counted :=
    procedure(AProject: string; AInfo: TAtlasQueryInfo)
    var
      mCount: Integer;
    begin
      FSeen := FSeen + AProject + '=';
      for mCount in AInfo.Counts do
      begin
        FSeen := FSeen + IntToStr(mCount) + ',';
      end;
      FSeen := FSeen + ';';
    end;
  Result.SavedChanged :=
    procedure
    begin
      FSeen := FSeen + 'Suchen;';
    end;
end;

function TAtlasIdeQueryInfoTests.Asked: string;
var
  mCall: string;
begin
  Result := '';
  for mCall in FFake.Calls do
  begin
    if mCall.Contains('/savedQueries') then
    begin
      Result := Result + 'S';
    end
    else if mCall.Contains('/count') or mCall.Contains('/search/') then
    begin
      Result := Result + 'Z';
    end;
  end;
  FFake.Calls := nil;
end;

procedure TAtlasIdeQueryInfoTests.LoadsCountsAndRests;
begin
  FInfo.Refresh;
  Assert.AreEqual('SZZ', Asked);
  Assert.AreEqual('ATL=4,4,;Suchen;', FSeen);
  FInfo.Refresh;
  Assert.AreEqual('', Asked);
end;

procedure TAtlasIdeQueryInfoTests.FollowsTheClock;
begin
  FInfo.Refresh;
  Asked;
  Inc(FNow, 10 * cMinute);
  FInfo.Refresh;
  Assert.AreEqual('ZZ', Asked, 'nach zehn Minuten');
  Inc(FNow, 50 * cMinute);
  FInfo.Refresh;
  Assert.AreEqual('SZZ', Asked, 'nach einer Stunde');
  FInfo.Expire;
  FInfo.Refresh;
  Assert.AreEqual('SZZ', Asked, '„Jetzt abfragen“');
end;

procedure TAtlasIdeQueryInfoTests.WalksThroughProjects;
begin
  FProjects := TArray<string>.Create('ATL', '', 'KASSE');
  FInfo.Refresh;
  Assert.AreEqual('ATL=4,4,;Suchen;KASSE=4,4,;', FSeen);
  Assert.AreEqual('SZZZZ', Asked, 'die Suchen gelten für die Verbindung');
end;

procedure TAtlasIdeQueryInfoTests.OneQuestionAtATime;
begin
  FDelayed := True;
  FInfo.Refresh;
  FInfo.Refresh;
  Assert.AreEqual(1, Integer(FWaiting.Count));
  FDelayed := False;
  FWaiting[0]();
  Assert.AreEqual('ATL=4,4,;Suchen;', FSeen);
end;

procedure TAtlasIdeQueryInfoTests.SettingsSwitchOff;
begin
  Switch(False, True, True);
  FInfo.Refresh;
  Assert.AreEqual('Z', Asked, 'nur die eigene Abfrage');
  Switch(True, False, True);
  FInfo.Refresh;
  Assert.AreEqual('S', Asked);
  FInfo.Expire;
  Switch(True, True, False);
  FInfo.Refresh;
  Assert.AreEqual('', Asked, 'ohne Klappliste');
end;

procedure TAtlasIdeQueryInfoTests.WithoutTokenItRests;
begin
  FTransport := nil;
  FInfo.Refresh;
  Assert.AreEqual('ATL=;', FSeen);
  FSeen := '';
  FInfo.Refresh;
  Assert.AreEqual('', FSeen, 'bei der nächsten Anzeige nicht gleich wieder');
end;

procedure TAtlasIdeQueryInfoTests.OtherQueriesCountAtOnce;
begin
  FInfo.Refresh;
  Asked;
  FBook.Keep(TAtlasTrackerTarget.Create('youtrack', cServer, 'ATL', ''), nil);
  FInfo.Refresh;
  Assert.AreEqual('Z', Asked);
end;

procedure TAtlasIdeQueryInfoTests.OtherTrackerCountsAtOnce;
begin
  FInfo.Refresh;
  Asked;
  FTracker := 'KASSE';
  FInfo.Refresh;
  Assert.AreEqual('ZZ', Asked);
end;

procedure TAtlasIdeQueryInfoTests.DropsNumbersOfTheOldTracker;
begin
  FDelayed := True;
  FInfo.Refresh;
  Asked;
  FTracker := 'KASSE';
  FDelayed := False;
  FWaiting[0]();
  Assert.AreEqual('Suchen;ATL=4,4,;', FSeen, 'nur die Zahlen des neuen Trackers');
  Assert.AreEqual('ZZ', Asked);
end;

procedure TAtlasIdeQueryInfoTests.LostAnswerDoesNotBlock;
begin
  FDelayed := True;
  FInfo.Refresh;
  Inc(FNow, 4 * cMinute);
  FInfo.Refresh;
  Assert.AreEqual(1, Integer(FWaiting.Count), 'die Antwort kann noch kommen');
  Inc(FNow, cMinute);
  FInfo.Refresh;
  Assert.AreEqual(2, Integer(FWaiting.Count));
  FWaiting[0]();
  Assert.AreEqual('', FSeen, 'die alte Antwort zählt nicht mehr');
  FDelayed := False;
  FWaiting[1]();
  Assert.AreEqual('ATL=4,4,;Suchen;', FSeen);
end;

procedure TAtlasIdeQueryInfoTests.ExpireWhileAskingAsksAgain;
var
  mTransport: IAtlasCiTransport;
begin
  mTransport := FTransport;
  FTransport := nil;
  FDelayed := True;
  FInfo.Refresh;
  FTransport := mTransport;
  FInfo.Expire;
  FInfo.Refresh;
  Assert.AreEqual(1, Integer(FWaiting.Count), 'weiter nur eine Frage zur Zeit');
  FDelayed := False;
  FWaiting[0]();
  Assert.AreEqual('ATL=;ATL=4,4,;Suchen;', FSeen);
  Assert.AreEqual('SZZ', Asked);
  FInfo.Refresh;
  Assert.AreEqual('', Asked, 'danach gelten die Fristen wieder');
end;

procedure TAtlasIdeQueryInfoTests.GitHubProjectsShareTheLimit;
begin
  FFake.Answer('GET', cServer + '/api/v3/search/issues', 200, '{"total_count":2,"items":[]}');
  FProvider := 'github';
  FOwn := 8;
  FProjects := TArray<string>.Create('a/eins', 'a/zwei', 'a/drei');
  FInfo.Refresh;
  Assert.AreEqual(StringOfChar(Char('Z'), TAtlasQueryCountClock.cGitHubPerMinute), Asked, 'zwei Projekte zu acht');
  FInfo.Refresh;
  Assert.AreEqual('', Asked, 'die Minute ist noch nicht um');
  Inc(FNow, cMinute);
  FInfo.Refresh;
  Assert.AreEqual('ZZZZZZZZ', Asked, 'das dritte Projekt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeQueryInfoTests);

end.
