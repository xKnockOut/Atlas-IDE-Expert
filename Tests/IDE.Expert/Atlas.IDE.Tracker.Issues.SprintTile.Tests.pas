/// <summary>Tests zur Quelle der Sprint-Kachel (#2441): wann sie den Tracker fragt und welche Kurve sie zeigt, gegen
/// einen Anbieter mit festem Board und Bericht.</summary>
unit Atlas.IDE.Tracker.Issues.SprintTile.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport,
  Atlas.IDE.Tracker.Issues.Contract.SprintView,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.SprintTile,
  Atlas.Plugin.CiBuild.Contract;

type
  /// <summary>YouTrack mit einem Board zu zehn offenen Karten und einem Bericht; zählt die Anfragen.</summary>
  TSprintTracker = class(TAtlasYouTrackTracker, IAtlasTrackerBoards, IAtlasTrackerSprintReports)
  private
    FBoards: Integer;
    FReports: Integer;
    FFails: Boolean;
    FWithReport: Boolean;
  public
    /// <summary>Board b1 mit dem Sprint s1, vor einer Woche begonnen; mit Fails eine Zeitüberschreitung.</summary>
    function LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Wird hier nicht gebraucht: immer ein Fehlschlag.</summary>
    function MoveCard(const AMove: TAtlasBoardMove; const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
    /// <summary>Bericht mit einem Wert je Tag bis heute; ohne WithReport keiner.</summary>
    function SprintReport(const ARequest: TAtlasBoardRequest; out AReport: TAtlasSprintReport): Boolean;
    /// <summary>So oft wurde das Board gefragt.</summary>
    property Boards: Integer read FBoards;
    /// <summary>So oft wurde nach dem Bericht gefragt.</summary>
    property Reports: Integer read FReports;
    /// <summary>Das Board antwortet nicht.</summary>
    property Fails: Boolean read FFails write FFails;
    /// <summary>Der Sprint hat einen Bericht.</summary>
    property WithReport: Boolean read FWithReport write FWithReport;
  end;

  /// <summary>Tests von TAtlasIdeSprint.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeSprintTests = class
  private
    FOldSettings: TAtlasSettingsSource;
    FSettings: TAtlasPluginSettings;
    FFolder: string;
    FTracker: TSprintTracker;
    /// <summary>Hält FTracker.</summary>
    FProvider: IAtlasTrackerProvider;
    /// <summary>Liegt ein Token im Anmeldespeicher?</summary>
    FHasToken: Boolean;
    /// <summary>Tracker-Projekt des geöffneten Projekts.</summary>
    FProject: string;
    FSprint: TAtlasIdeSprint;
    /// <summary>Hält FSprint, wie die Kachel.</summary>
    FSource: IAtlasSprintSource;
    /// <summary>Verbindung der Kachel zu den Fakes.</summary>
    function Hooks: TAtlasSprintHooks;
    /// <summary>FSettings gilt ab jetzt; meldet der Kachel die Änderung wie nach dem Speichern.</summary>
    procedure ApplySettings;
    /// <summary>Die Kachel erscheint; wartet auf die Antwort, falls sie fragt.</summary>
    procedure Show;
    /// <summary>Ist-Linie der Kachel als Text.</summary>
    function Curve: string;
  public
    /// <summary>Kachel mit leerem Zwischenspeicher an einem YouTrack mit Bericht, Einstellungen wie ab Werk.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Kachel anhalten, Einstellungen zurück, Zwischenspeicher löschen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Burndown folgt dem Bericht, nicht den Karten.</summary>
    [Test]
    procedure CurveFollowsReport;
    /// <summary>issues.sprint.report aus: keine Anfrage und die eigene Rechnung, auch wenn schon ein Bericht da ist.
    /// </summary>
    [Test]
    procedure ReportSwitchedOff;
    /// <summary>Ohne Diagramm zeigt niemand den Bericht: keine Anfrage. Mit dem Diagramm wird er nachgeholt.</summary>
    [Test]
    procedure ReportOnlyWithBurndown;
    /// <summary>Speichern irgendeiner Einstellung lässt einen frischen Bericht frisch und die Kurve stehen.</summary>
    [Test]
    procedure SavedSettingsKeepTheCurve;
    /// <summary>Anderes Tracker-Projekt: der Stand des einen gilt nicht für das andere. Zurück beim ersten zeigt die
    /// Kachel dessen Zwischenspeicher.</summary>
    [Test]
    procedure OtherTrackerStartsFromItsCache;
    /// <summary>Ohne Vergleich wartet die Kachel nach einem Fehlschlag, auch mit Bericht und ohne Token.</summary>
    [Test]
    procedure FailureWaitsForTheNextTurn;
    /// <summary>Nach einem Fehlschlag fragt die Kachel mit neuen Einstellungen gleich wieder: Sie können ihn beheben.
    /// </summary>
    [Test]
    procedure SavedSettingsRetryAfterFailure;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.SprintLoad,
  Atlas.Tests.Files,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TrackerPages,
  Atlas.Tests.Wait;

const
  /// <summary>Der Sprint läuft seit so vielen Tagen und noch einmal so lange.</summary>
  cDays = 7;
  /// <summary>Karten des Sprints, alle offen: Beginn der eigenen Rechnung.</summary>
  cCards = 10;
  /// <summary>Rest je Tag laut Bericht. Der letzte liegt weit weg von den Karten: Ein überholter Bericht schlösse
  /// nicht an die eigene Rechnung an.</summary>
  cValues: array[0..cDays] of Double = (40, 40, 36, 34, 32, 30, 28, 25);

{ TSprintTracker }

function TSprintTracker.LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
  out AError: TAtlasCiFetchError): Boolean;
var
  mIndex: Integer;
begin
  Inc(FBoards);
  ASnapshot := TAtlasBoardSnapshot.Empty;
  AError := TAtlasCiFetchError.None;
  Result := not FFails;
  if not Result then
  begin
    AError := TAtlasCiFetchError.Timeout;
    Exit;
  end;
  ASnapshot.Board := TAtlasBoardRef.Create('b1', 'Board');
  ASnapshot.Sprint.Id := 's1';
  ASnapshot.Sprint.Name := 'Sprint 1';
  ASnapshot.Sprint.Start := Trunc(TAtlasSprintLoad.NowUtc) - cDays;
  ASnapshot.Sprint.Finish := ASnapshot.Sprint.Start + 2 * cDays;
  ASnapshot.Sprints := TArray<TAtlasBoardSprint>.Create(ASnapshot.Sprint);
  SetLength(ASnapshot.Cards, cCards);
  for mIndex := 0 to High(ASnapshot.Cards) do
  begin
    ASnapshot.Cards[mIndex].Key := 'ATL-' + IntToStr(mIndex + 1);
  end;
end;

function TSprintTracker.MoveCard(const AMove: TAtlasBoardMove;
  const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, '');
end;

function TSprintTracker.SprintReport(const ARequest: TAtlasBoardRequest; out AReport: TAtlasSprintReport): Boolean;
var
  mIndex: Integer;
begin
  Inc(FReports);
  AReport := Default(TAtlasSprintReport);
  Result := FWithReport;
  if not Result then
  begin
    Exit;
  end;
  AReport.BoardId := ARequest.BoardId;
  AReport.SprintId := ARequest.SprintId;
  SetLength(AReport.Points, Length(cValues));
  for mIndex := 0 to High(cValues) do
  begin
    AReport.Points[mIndex].Day := Trunc(TAtlasSprintLoad.NowUtc) - cDays + mIndex;
    AReport.Points[mIndex].Value := cValues[mIndex];
  end;
end;

{ TAtlasIdeSprintTests }

procedure TAtlasIdeSprintTests.SetUp;
begin
  FOldSettings := TAtlasSettings.Source;
  FSettings := TAtlasPluginSettings.Defaults;
  FSettings.WelcomePageSprint := True;
  TAtlasSettings.Use(TTestSettings.Fixed(FSettings));
  TAtlasTrackerFiles.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-sprinttile-' + TGUID.NewGuid.ToString);
  FHasToken := True;
  FProject := 'ATL';
  FTracker := TSprintTracker.Create;
  FProvider := FTracker;
  FTracker.WithReport := True;
  FSprint := TAtlasIdeSprint.Create(Hooks, FFolder);
  FSource := FSprint;
  FSprint.Start;
end;

procedure TAtlasIdeSprintTests.TearDown;
begin
  FSprint.Stop;
  FSprint := nil;
  FSource := nil;
  FTracker := nil;
  FProvider := nil;
  TAtlasTrackerFiles.Uninstall;
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
  FProject := '';
  TAtlasSettings.Use(FOldSettings);
  FOldSettings := Default(TAtlasSettingsSource);
  FSettings := Default(TAtlasPluginSettings);
end;

function TAtlasIdeSprintTests.Hooks: TAtlasSprintHooks;
begin
  Result := Default(TAtlasSprintHooks);
  Result.Project :=
    function: string
    begin
      Result := 'Projekt.dproj';
    end;
  Result.Target :=
    function(AProject: string): TAtlasTrackerTarget
    begin
      Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://tracker.example', FProject, '');
    end;
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := FProvider;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := nil;
      if FHasToken then
      begin
        Result := TTrackerPages.Create;
      end;
    end;
end;

procedure TAtlasIdeSprintTests.ApplySettings;
begin
  TAtlasSettings.Use(TTestSettings.Fixed(FSettings));
  FSprint.Refresh;
end;

procedure TAtlasIdeSprintTests.Show;
begin
  FSource.Shown;
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := not FSource.View.Loading;
    end), 'Antwort im Hauptthread');
end;

function TAtlasIdeSprintTests.Curve: string;
var
  mValue: Double;
begin
  Result := '';
  for mValue in FSource.View.Sprint.Actual do
  begin
    Result := Result + IntToStr(Round(mValue)) + ' ';
  end;
end;

procedure TAtlasIdeSprintTests.CurveFollowsReport;
begin
  Show;
  Assert.AreEqual(1, FTracker.Reports);
  Assert.IsTrue(FSource.View.Sprint.FromReport);
  Assert.StartsWith('40 40 ', Curve);
  Assert.AreEqual(Double(cCards), FSource.View.Sprint.TeamLeft, 0.001, 'Zahlen aus den Karten');
end;

procedure TAtlasIdeSprintTests.ReportSwitchedOff;
begin
  Show;
  FSettings.IssuesSprintReport := False;
  ApplySettings;
  Assert.IsFalse(FSource.View.Sprint.FromReport, 'ein geladener gilt nicht mehr');
  Assert.StartsWith('10 10 ', Curve);
  FSprint.IssuesFetched(True);
  Show;
  Assert.AreEqual(2, FTracker.Boards, 'der Sprint selbst wird gefragt');
  Assert.AreEqual(1, FTracker.Reports, 'der Bericht nicht');
  Assert.IsFalse(FSource.View.Sprint.FromReport);
end;

procedure TAtlasIdeSprintTests.ReportOnlyWithBurndown;
begin
  FSettings.IssuesSprintBurndown := False;
  ApplySettings;
  Show;
  Assert.AreEqual(1, FTracker.Boards);
  Assert.AreEqual(0, FTracker.Reports);
  FSettings.IssuesSprintBurndown := True;
  ApplySettings;
  Show;
  Assert.AreEqual(1, FTracker.Reports, 'nachgeholt, ohne zehn Minuten zu warten');
  Assert.IsTrue(FSource.View.Sprint.FromReport);
end;

procedure TAtlasIdeSprintTests.SavedSettingsKeepTheCurve;
var
  mCurve: string;
begin
  Show;
  mCurve := Curve;
  ApplySettings;
  Assert.IsTrue(FSource.View.Sprint.FromReport);
  Assert.AreEqual(mCurve, Curve);
end;

procedure TAtlasIdeSprintTests.OtherTrackerStartsFromItsCache;
begin
  Show;
  FProject := 'NEU';
  FSprint.Refresh;
  Assert.IsFalse(FSource.View.Sprint.Present, 'noch nichts vom zweiten');
  FTracker.WithReport := False;
  Show;
  Assert.AreEqual(2, FTracker.Boards);
  Assert.IsFalse(FSource.View.Sprint.FromReport);
  FProject := 'ATL';
  FSprint.Refresh;
  Assert.IsTrue(FSource.View.Sprint.Present, 'aus dem Zwischenspeicher');
  FTracker.Fails := True;
  Show;
  Assert.AreEqual(3, FTracker.Boards, 'und gleich neu gefragt');
end;

procedure TAtlasIdeSprintTests.FailureWaitsForTheNextTurn;
begin
  FSettings.IssuesSprintCompare := False;
  ApplySettings;
  FTracker.Fails := True;
  Show;
  Show;
  FSprint.IssuesFetched(False);
  Show;
  Assert.AreEqual(1, FTracker.Boards);
  Assert.IsTrue(FSource.View.Status = TAtlasSprintTileStatus.Failed, 'der Grund bleibt stehen');
end;

procedure TAtlasIdeSprintTests.SavedSettingsRetryAfterFailure;
begin
  FHasToken := False;
  Show;
  Assert.IsTrue(FSource.View.Status = TAtlasSprintTileStatus.Failed, 'ohne Token');
  Assert.AreEqual(0, FTracker.Boards);
  FSettings.IssuesSprintCompare := False;
  FHasToken := True;
  ApplySettings;
  Show;
  Assert.AreEqual(1, FTracker.Boards);
  Assert.IsTrue(FSource.View.Status = TAtlasSprintTileStatus.Ready);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeSprintTests);

end.
