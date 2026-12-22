unit Atlas.IDE.Tracker.Issues.IdeVersions.Tests;

// Quelle der Versionen ohne IDE: was Kachel und Board zeigen, was ein Klick auslöst, und dass Projektwechsel und Stop
// späte Antworten verwerfen.

interface

uses
  System.SysUtils,
  System.Types,
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.IdeVersions,
  Atlas.IDE.Tracker.Issues.VersionsLoad.TestSupport;

type
  TVersionDesk = class;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeVersionsTests = class
  private
    FFolder: string;
    FLanguage: TAtlasLanguage;
    FBench: TVersionBench;
    FDesk: TVersionDesk;
    FDeskRef: IAtlasTrackerPrompts;
    FVersions: TAtlasIdeVersions;
    FVersionsRef: IInterface;
    FGate: TEvent;
    /// <summary>Rechte im Tracker; nil = kein Dienst.</summary>
    FRights: IAtlasTrackerRights;
    /// <summary>Haken der Quelle: Aufbau FBench, Meldungen in FDesk.</summary>
    function Hooks: TAtlasTrackerVersionHooks;
    /// <summary>Zeigen und warten, bis die Versionen da sind.</summary>
    procedure Show;
    /// <summary>Warten, bis keine Abfrage mehr läuft.</summary>
    procedure Settle;
    /// <summary>ACount offene Issues als Antwort auf die Suche nach der Version AName.</summary>
    procedure AnswerOpen(const AName: string; ACount: Integer);
    /// <summary>Beschriftungen des letzten Menüs, gesperrte in Klammern.</summary>
    function MenuText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StatusForEveryCase;
    [Test]
    procedure RowsCarryCommands;
    /// <summary>Fehlendes Recht sperrt die Befehle jeder Zeile; kommen die Rechte an, zeichnet die Ansicht neu.
    /// </summary>
    [Test]
    procedure MissingRightLocksTheRows;
    [Test]
    procedure MilestonesAreClosed;
    [Test]
    procedure ReasonsAreSentences;
    /// <summary>Filter „Meine Issues“ mit der Abfrage der Version; über der Grenze nennt ihn die Beschriftung.
    /// </summary>
    [Test]
    procedure ShowOpenFiltersMyIssues;
    [Test]
    procedure ShowOpenSaysHowManyAreMissing;
    [Test]
    procedure ShowOpenFallsBackToTheBrowser;
    [Test]
    procedure ShowOpenReportsProblems;
    [Test]
    procedure ShowOpenDropsOtherProjects;
    /// <summary>Während der Abfrage zeigt „Meine Issues“ plötzlich ein anderes Projekt.</summary>
    [Test]
    procedure ShowOpenNeverFiltersForeignLists;
    [Test]
    procedure MenuOffersCommands;
    /// <summary>Der Auftrag gehört zum Projekt vom Klick; gleiche Kennungen im neuen bleiben unberührt.</summary>
    [Test]
    procedure WrittenBelongsToTheClickedProject;
    /// <summary>Auch wenn danach ein anderes Projekt gezeigt wird, gilt die Datei des geänderten nicht mehr.</summary>
    [Test]
    procedure MovingOutdatesTheFile;
    [Test]
    procedure ProgressIsShown;
    [Test]
    procedure InfoIsReportedOnChange;
    [Test]
    procedure BrowseAndAssign;
    [Test]
    procedure StopDropsEverything;
    /// <summary>Stop bei offener Rückfrage: „Ja“ markiert nichts mehr und meldet nichts.</summary>
    [Test]
    procedure StopDuringTheQuestion;
  end;

  /// <summary>Schreibtisch des Benutzers: merkt sich Meldungen, Menü, Browser und Filter; antwortet „Nein“.</summary>
  TVersionDesk = class(TInterfacedObject, IAtlasTrackerPrompts, IAtlasTrackerHost)
  private
    FLog: string;
    FEntries: TAtlasTrackerMenuEntries;
    FElsewhere: Boolean;
    FOnRisk: TProc;
  public
    procedure Add(const AText: string);
    { IAtlasTrackerPrompts }
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    procedure Inform(const AText: string);
    procedure Warn(const AText: string);
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    function CopyText(const AText: string): Boolean;
    { IAtlasTrackerHost }
    function StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
    function AppActive: Boolean;
    function DebuggerRunning: Boolean;
    procedure PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
    function EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
    /// <summary>Alles bisher Gemeldete; danach leer.</summary>
    function TakeLog: string;
    property Entries: TAtlasTrackerMenuEntries read FEntries;
    /// <summary>„Meine Issues“ zeigt ein anderes Projekt.</summary>
    property Elsewhere: Boolean read FElsewhere write FElsewhere;
    /// <summary>Läuft bei der Rückfrage vor dem Markieren, danach „Ja“; nil = „Nein“.</summary>
    property OnRisk: TProc read FOnRisk write FOnRisk;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Core.Tracker.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Files.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.VersionRelease,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.Tests.TrackerPages,
  Atlas.Tests.Wait;

type
  /// <summary>Browser, der nur mitschreibt.</summary>
  TVersionShell = class(TInterfacedObject, IAtlasTrackerShell)
  private
    FDesk: TVersionDesk;
  public
    constructor Create(ADesk: TVersionDesk);
    function Open(const ATarget: string): Boolean;
    function OpenFile(const AFileName: string): Boolean;
    function Reveal(const AFileName: string): Boolean;
  end;

{ TVersionShell }

constructor TVersionShell.Create(ADesk: TVersionDesk);
begin
  inherited Create;
  FDesk := ADesk;
end;

function TVersionShell.Open(const ATarget: string): Boolean;
begin
  FDesk.Add('Browser: ' + ATarget);
  Result := True;
end;

function TVersionShell.OpenFile(const AFileName: string): Boolean;
begin
  Result := False;
end;

function TVersionShell.Reveal(const AFileName: string): Boolean;
begin
  Result := False;
end;

{ TVersionDesk }

procedure TVersionDesk.Add(const AText: string);
begin
  FLog := FLog + AText + '|';
end;

function TVersionDesk.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

function TVersionDesk.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

function TVersionDesk.ConfirmRisk(const AText: string): Boolean;
begin
  Result := Assigned(FOnRisk);
  if Result then
  begin
    FOnRisk();
  end;
end;

procedure TVersionDesk.Inform(const AText: string);
begin
  Add('Hinweis: ' + AText);
end;

procedure TVersionDesk.Warn(const AText: string);
begin
  Add('Warnung: ' + AText);
end;

function TVersionDesk.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TVersionDesk.AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
begin
  Result := False;
end;

function TVersionDesk.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TVersionDesk.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

function TVersionDesk.StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
begin
  Result := nil;
end;

function TVersionDesk.AppActive: Boolean;
begin
  Result := False;
end;

function TVersionDesk.DebuggerRunning: Boolean;
begin
  Result := False;
end;

procedure TVersionDesk.PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
begin
  FEntries := Copy(AEntries);
  Add(Format('Menü %d/%d', [APoint.X, APoint.Y]));
end;

function TVersionDesk.EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
begin
  Result := False;
end;

{ TAtlasIdeVersionsTests }

procedure TAtlasIdeVersionsTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-versions-' + TGUID.NewGuid.ToString);
  FGate := TEvent.Create(nil, True, False, '');
  FBench := TVersionBench.Create;
  FDesk := TVersionDesk.Create;
  FDeskRef := FDesk;
  TAtlasTrackerFiles.Install(TAtlasTrackerTestFiles.Create, TVersionShell.Create(FDesk));
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Prompts := FDesk;
  mWindows.Host := FDesk;
  TAtlasTrackerViews.Use(mWindows);
  FVersions := TAtlasIdeVersions.Create(Hooks, FFolder);
  FVersionsRef := FVersions;
  FVersions.Start;
end;

procedure TAtlasIdeVersionsTests.TearDown;
begin
  FGate.SetEvent;
  FVersions.Stop;
  FVersions := nil;
  FVersionsRef := nil;
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
  TAtlasTrackerFiles.Uninstall;
  FDesk.FEntries := nil;
  FDesk.OnRisk := nil;
  FDesk := nil;
  FDeskRef := nil;
  FRights := nil;
  FreeAndNil(FBench);
  FreeAndNil(FGate);
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  TAtlasTextLanguage.Current := FLanguage;
end;

function TAtlasIdeVersionsTests.Hooks: TAtlasTrackerVersionHooks;
var
  mDesk: TVersionDesk;
begin
  mDesk := FDesk;
  Result := Default(TAtlasTrackerVersionHooks);
  Result.Query := FBench.Hooks;
  Result.CanFilter :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := (ATarget.Project = 'ATL') and not mDesk.Elsewhere;
    end;
  Result.Filter :=
    procedure(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>)
    begin
      mDesk.Add(Format('Filter: %s (%d)', [ACaption, Integer(Length(AIssues))]));
    end;
  Result.CanAssign :=
    function: Boolean
    begin
      Result := True;
    end;
  Result.Assign :=
    procedure
    begin
      mDesk.Add('zuordnen');
    end;
  Result.Rights :=
    function: IAtlasTrackerRights
    begin
      Result := FRights;
    end;
  Result.InfoChanged :=
    procedure
    begin
      mDesk.Add('Titel');
    end;
  Result.Updated :=
    procedure
    begin
      mDesk.Add('geschrieben');
    end;
end;

procedure TAtlasIdeVersionsTests.Settle;
var
  mVersions: TAtlasIdeVersions;
begin
  mVersions := FVersions;
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := not mVersions.View.Loading;
    end, 5000), 'Abfrage läuft noch');
end;

procedure TAtlasIdeVersionsTests.Show;
begin
  FVersions.Shown;
  Settle;
  FDesk.TakeLog;
end;

procedure TAtlasIdeVersionsTests.AnswerOpen(const AName: string; ACount: Integer);
var
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTarget := FBench.Target;
  mTarget.Query := 'offen in ' + AName;
  FBench.Pages.Answer(mProvider.ListUrl(mTarget, TAtlasIdeVersions.cMaxOpen),
    TTrackerPages.Items('{"idReadable":"ATL-%d","summary":"Titel"}', 1, ACount));
end;

function TAtlasIdeVersionsTests.MenuText: string;
var
  mEntry: TAtlasTrackerMenuEntry;
begin
  Result := '';
  for mEntry in FDesk.Entries do
  begin
    if mEntry.IsLine or Assigned(mEntry.OnClick) then
    begin
      Result := Result + mEntry.Caption + '|';
    end
    else
    begin
      Result := Result + '(' + mEntry.Caption + ')|';
    end;
  end;
end;

procedure TAtlasIdeVersionsTests.StatusForEveryCase;
var
  mEmpty: TArray<TAtlasTrackerVersion>;

  procedure Check(AExpected: TAtlasTrackerVersionsStatus; const AProject: string);
  begin
    FBench.Switch(AProject);
    FVersions.Refresh;
    Settle;
    Assert.AreEqual<TAtlasTrackerVersionsStatus>(AExpected, FVersions.View.Status, AProject);
  end;

begin
  FBench.NoProject := True;
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.NoProject, FVersions.View.Status);
  Assert.IsTrue(FVersions.View.CanAssign);
  FBench.NoProject := False;
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.Loading, FVersions.View.Status);
  FVersions.Shown;
  Assert.IsTrue(FVersions.View.Loading);
  Settle;
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.Ready, FVersions.View.Status);
  FBench.Access.Error := TAtlasCiFetchError.NotFound;
  Check(TAtlasTrackerVersionsStatus.NoField, 'OHNEFELD');
  Assert.AreEqual('', FVersions.View.ErrorText);
  FBench.Access.Error := TAtlasCiFetchError.Unauthorized;
  Check(TAtlasTrackerVersionsStatus.Failed, 'VERBORGEN');
  FBench.Advance(1);
  FVersions.IssuesFetched(True);
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.Loading, FVersions.View.Status);
  Settle;
  FBench.Access.Error := TAtlasCiFetchError.None;
  mEmpty := nil;
  FBench.Access.Snapshot := TTrackerVersions.YouTrack(mEmpty);
  Check(TAtlasTrackerVersionsStatus.NoVersions, 'LEER');
  FBench.Target := TAtlasTrackerTarget.Create('', '', '', '');
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.NoTracker, FVersions.View.Status);
  FBench.Target := TAtlasTrackerTarget.Create('jira', TVersionBench.cServer, 'ATL', '');
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.NoTracker, FVersions.View.Status);
  FBench.Inactive := True;
  Assert.IsFalse(FVersions.View.CanAssign);
end;

procedure TAtlasIdeVersionsTests.RowsCarryCommands;
var
  mView: TAtlasTrackerVersionsView;
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := TTrackerVersions.YouTrack([TTrackerVersions.Version('1', 'v1', 1, 0, 0),
    TTrackerVersions.Version('2', 'v2', 3, 7, 1), TTrackerVersions.Version('3', 'v3', 0, 4, 0),
    TTrackerVersions.Version('4', 'v4', 5, 5, 0)]);
  mSnapshot.Versions[1].ReleaseDate := EncodeDate(2026, 12, 24);
  mSnapshot.Versions[3].Counts := TAtlasTrackerVersionCounts.Unknown;
  mSnapshot.More := 2;
  FBench.Access.Snapshot := mSnapshot;
  Show;
  mView := FVersions.View;
  Assert.AreEqual<TAtlasTrackerVersionKind>(TAtlasTrackerVersionKind.Version, mView.Kind);
  Assert.AreEqual(4, Integer(Length(mView.Rows)));
  Assert.AreEqual(2, mView.More);
  Assert.IsTrue(mView.Fetched > 0);
  Assert.IsFalse(mView.Stale);
  Assert.AreEqual('2', mView.Rows[1].Id);
  Assert.AreEqual('v2', mView.Rows[1].Name);
  Assert.AreEqual('2026-12-24', FormatDateTime('yyyy-mm-dd', mView.Rows[1].ReleaseDate));
  Assert.AreEqual(1, mView.Rows[1].Counts.Blocked);
  Assert.AreEqual('v2 als veröffentlicht markieren …', mView.Rows[1].ReleaseText);
  Assert.AreEqual('1 offenes Issue verschieben …', mView.Rows[0].MoveText);
  Assert.AreEqual('3 offene Issues verschieben …', mView.Rows[1].MoveText);
  Assert.AreEqual('', mView.Rows[2].MoveText, 'nichts offen');
  Assert.AreEqual('', mView.Rows[2].MoveLocked);
  Assert.AreEqual('', mView.Rows[3].MoveText, 'Zahl unbekannt');
end;

procedure TAtlasIdeVersionsTests.MissingRightLocksTheRows;
var
  mDrawn: Integer;
begin
  Show;
  Assert.AreEqual('', FVersions.View.Rows[0].ReleaseLocked);
  mDrawn := FBench.Changes;
  FRights := TDeniedRights.Create([TAtlasTrackerRight.UpdateProject]);
  FVersions.RightsChanged;
  Assert.AreEqual(mDrawn + 1, FBench.Changes, 'neu gezeichnet');
  Assert.AreEqual('UpdateProject@ATL', FVersions.View.Rows[0].ReleaseLocked);
  FVersions.Stop;
  mDrawn := FBench.Changes;
  FVersions.RightsChanged;
  Assert.AreEqual(mDrawn, FBench.Changes, 'nach Stop');
end;

procedure TAtlasIdeVersionsTests.MilestonesAreClosed;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := Default(TAtlasTrackerVersionSnapshot);
  mSnapshot.Kind := TAtlasTrackerVersionKind.Milestone;
  mSnapshot.Versions := [TTrackerVersions.Version('7', 'v2', 3, 7, 0)];
  FBench.Access.Snapshot := mSnapshot;
  Show;
  Assert.AreEqual<TAtlasTrackerVersionKind>(TAtlasTrackerVersionKind.Milestone, FVersions.View.Kind);
  Assert.AreEqual('Meilenstein v2 schließen …', FVersions.View.Rows[0].ReleaseText);
end;

procedure TAtlasIdeVersionsTests.ReasonsAreSentences;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := FBench.Access.Snapshot;
  mSnapshot.CountsError := TAtlasCiFetchError.Timeout;
  FBench.Access.Snapshot := mSnapshot;
  Show;
  Assert.AreEqual('Zahlen fehlen: Der Tracker antwortet nicht (Zeitlimit).', FVersions.View.CountsText);
  Assert.AreEqual('', FVersions.View.ErrorText);
  FBench.Access.Error := TAtlasCiFetchError.Timeout;
  FBench.Advance(1);
  FVersions.IssuesFetched(True);
  Settle;
  Assert.IsTrue(FVersions.View.Stale);
  Assert.AreEqual('Der Tracker antwortet nicht (Zeitlimit).', FVersions.View.ErrorText);
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.Ready, FVersions.View.Status);
end;

procedure TAtlasIdeVersionsTests.ShowOpenFiltersMyIssues;
begin
  Show;
  AnswerOpen('v2', 3);
  FVersions.ShowOpen('75-1');
  Assert.IsTrue(FVersions.View.Loading);
  Settle;
  Assert.AreEqual('Filter: „v2“, offen (3)|', FDesk.TakeLog);
  Assert.IsTrue(FBench.Pages.Calls.Contains('project%3A%20ATL'), FBench.Pages.Calls);
  Assert.IsTrue(FBench.Pages.Calls.Contains('offen%20in%20v2'), FBench.Pages.Calls);
  FVersions.ShowOpen('unbekannt');
  Settle;
  Assert.AreEqual('', FDesk.TakeLog);
end;

procedure TAtlasIdeVersionsTests.ShowOpenSaysHowManyAreMissing;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := TTrackerVersions.YouTrack([TTrackerVersions.Version('1', 'v1', 240, 0, 0),
    TTrackerVersions.Version('2', 'v2', 100, 0, 0), TTrackerVersions.Version('3', 'v3', 0, 0, 0),
    TTrackerVersions.Version('4', 'v4', 7, 0, 0)]);
  mSnapshot.Versions[2].Counts := TAtlasTrackerVersionCounts.Unknown;
  FBench.Access.Snapshot := mSnapshot;
  Show;
  AnswerOpen('v1', 100);
  AnswerOpen('v2', 100);
  AnswerOpen('v3', 100);
  AnswerOpen('v4', 5);
  FVersions.ShowOpen('1');
  Settle;
  Assert.AreEqual('Filter: v1, erste 100 von 240 (100)|', FDesk.TakeLog);
  FVersions.ShowOpen('2');
  Settle;
  Assert.AreEqual('Filter: „v2“, offen (100)|', FDesk.TakeLog);
  FVersions.ShowOpen('3');
  Settle;
  Assert.AreEqual('Filter: „v3“, erste 100 offene (100)|', FDesk.TakeLog);
  // GitHub zählt Pull Requests mit: Weniger Issues als gezählt sind trotzdem alle.
  FVersions.ShowOpen('4');
  Settle;
  Assert.AreEqual('Filter: „v4“, offen (5)|', FDesk.TakeLog);
end;

procedure TAtlasIdeVersionsTests.ShowOpenFallsBackToTheBrowser;
begin
  FBench.Switch('FREMD');
  Show;
  FBench.NoToken := True;
  FVersions.ShowOpen('75-1');
  Settle;
  Assert.AreEqual('Browser: https://firma.youtrack.cloud/issues?q=v2|', FDesk.TakeLog);
  Assert.AreEqual('', FBench.Pages.Calls);
end;

procedure TAtlasIdeVersionsTests.ShowOpenReportsProblems;
begin
  Show;
  AnswerOpen('v3', 0);
  FVersions.ShowOpen('75-2');
  Settle;
  Assert.AreEqual('Hinweis: v3 hat keine offenen Issues.|', FDesk.TakeLog);
  // Unbekannte Adresse: 404, das Projekt ist verborgen.
  FVersions.ShowOpen('75-1');
  Settle;
  Assert.AreEqual('Warnung: Kein Zugang zum Tracker oder Token abgelehnt.|', FDesk.TakeLog);
  FBench.NoToken := True;
  FVersions.ShowOpen('75-1');
  Assert.AreEqual('Warnung: Kein Zugang zum Tracker oder Token abgelehnt.|', FDesk.TakeLog);
  FVersions.Release('75-1');
  FVersions.MoveOpen('75-1');
  Assert.AreEqual('Warnung: Kein Zugang zum Tracker oder Token abgelehnt.|' +
    'Warnung: Kein Zugang zum Tracker oder Token abgelehnt.|', FDesk.TakeLog);
end;

procedure TAtlasIdeVersionsTests.ShowOpenDropsOtherProjects;
var
  mGate: TEvent;
begin
  Show;
  AnswerOpen('v2', 3);
  mGate := FGate;
  FBench.Pages.OnGet :=
    procedure
    begin
      mGate.WaitFor(5000);
    end;
  FVersions.ShowOpen('75-1');
  Assert.IsTrue(FVersions.View.Loading);
  FBench.Switch('NEU');
  FGate.SetEvent;
  Settle;
  Assert.AreEqual('', FDesk.TakeLog);
end;

procedure TAtlasIdeVersionsTests.ShowOpenNeverFiltersForeignLists;
begin
  Show;
  AnswerOpen('v2', 3);
  FVersions.ShowOpen('75-1');
  FDesk.Elsewhere := True;
  Settle;
  Assert.AreEqual('Browser: https://firma.youtrack.cloud/issues?q=v2|', FDesk.TakeLog);
end;

procedure TAtlasIdeVersionsTests.MenuOffersCommands;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := TTrackerVersions.YouTrack([TTrackerVersions.Version('1', 'A&B', 3, 7, 1),
    TTrackerVersions.Version('2', 'v3', 0, 4, 0)]);
  mSnapshot.Versions[1].Page := '';
  FBench.Access.Snapshot := mSnapshot;
  Show;
  FVersions.ShowMenu('1', TPoint.Create(3, 4));
  Assert.AreEqual('Menü 3/4|', FDesk.TakeLog);
  Assert.IsTrue(MenuText.StartsWith('Offene Issues zeigen|-|A&&B als veröffentlicht markieren …|'), MenuText);
  Assert.IsTrue(MenuText.Contains('3 offene Issues verschieben …'), MenuText);
  Assert.IsTrue(MenuText.EndsWith('|-|Im Browser öffnen|'), MenuText);
  FDesk.Entries[High(FDesk.Entries)].OnClick();
  Assert.AreEqual('Browser: https://firma.youtrack.cloud/issues?q=A&B|', FDesk.TakeLog);
  FVersions.ShowMenu('2', TPoint.Create(3, 4));
  Assert.AreEqual('Offene Issues zeigen|-|v3 als veröffentlicht markieren …|', MenuText);
  FDesk.TakeLog;
  FVersions.ShowMenu('unbekannt', TPoint.Create(3, 4));
  Assert.AreEqual('', FDesk.TakeLog);
end;

procedure TAtlasIdeVersionsTests.WrittenBelongsToTheClickedProject;
var
  mHooks: TAtlasTrackerVersionReleaseHooks;
begin
  Show;
  FVersions.Release('75-1');
  mHooks := FVersions.ReleaseHooks;
  mHooks.Removed('75-1');
  Assert.AreEqual(1, Integer(Length(FVersions.View.Rows)));
  Assert.AreEqual('v3', FVersions.View.Rows[0].Name);
  FBench.Switch('NEU');
  FVersions.Refresh;
  Settle;
  FDesk.TakeLog;
  mHooks.Removed('75-2');
  mHooks.Written();
  Assert.AreEqual(2, Integer(Length(FVersions.View.Rows)), 'gleiche Kennungen im anderen Projekt');
  Assert.AreEqual('geschrieben|', FDesk.TakeLog);
  // Beim Zurückwechseln fehlt die veröffentlichte Version, und es wird trotz frischer Datei neu gefragt.
  FBench.Access.Snapshot := TTrackerVersions.YouTrack([TTrackerVersions.Version('75-3', 'v4', 1, 0, 0)]);
  FBench.Switch('ATL');
  FVersions.Refresh;
  Settle;
  Assert.AreEqual('v4', FVersions.View.Rows[0].Name);
end;

procedure TAtlasIdeVersionsTests.MovingOutdatesTheFile;
var
  mHooks: TAtlasTrackerVersionReleaseHooks;
begin
  Show;
  FVersions.MoveOpen('75-1');
  mHooks := FVersions.ReleaseHooks;
  FBench.Switch('NEU');
  FVersions.Refresh;
  Settle;
  mHooks.Written();
  FBench.Access.Snapshot := TTrackerVersions.YouTrack([TTrackerVersions.Version('75-1', 'v2', 0, 3, 0)]);
  FBench.Switch('ATL');
  FVersions.Refresh;
  Settle;
  Assert.AreEqual(0, FVersions.View.Rows[0].Counts.Open);
end;

procedure TAtlasIdeVersionsTests.ProgressIsShown;
var
  mHooks: TAtlasTrackerVersionReleaseHooks;
  mChanges: Integer;
begin
  Show;
  mHooks := FVersions.ReleaseHooks;
  mChanges := FBench.Changes;
  mHooks.Progress('Verschiebe 50 von 120 …');
  Assert.AreEqual('Verschiebe 50 von 120 …', FVersions.View.Progress);
  Assert.IsTrue(FBench.Changes > mChanges);
  mHooks.Progress('');
  Assert.AreEqual('', FVersions.View.Progress);
end;

procedure TAtlasIdeVersionsTests.InfoIsReportedOnChange;
begin
  Assert.AreEqual('Titel|', FDesk.TakeLog, 'beim Start');
  FVersions.Refresh;
  Assert.AreEqual('', FDesk.TakeLog);
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  FVersions.Refresh;
  Assert.AreEqual('Titel|', FDesk.TakeLog, 'andere Sprache');
  FBench.Target := TAtlasTrackerTarget.Create('github', '', 'firma/atlas', '');
  FVersions.Refresh;
  Assert.AreEqual('Titel|', FDesk.TakeLog, 'Meilensteine statt Versionen');
  FBench.Inactive := True;
  FVersions.Refresh;
  Assert.AreEqual('Titel|', FDesk.TakeLog, 'ausgeschaltet');
end;

procedure TAtlasIdeVersionsTests.BrowseAndAssign;
begin
  FDesk.TakeLog;
  FVersions.Browse;
  Assert.AreEqual('Browser: https://firma.youtrack.cloud/issues?q=project%3A%20ATL|', FDesk.TakeLog);
  FVersions.AssignProject;
  Assert.AreEqual('zuordnen|', FDesk.TakeLog);
  FBench.NoProject := True;
  FVersions.Browse;
  Assert.AreEqual('', FDesk.TakeLog);
end;

procedure TAtlasIdeVersionsTests.StopDropsEverything;
var
  mGate: TEvent;
  mChanges: Integer;
begin
  Show;
  AnswerOpen('v2', 3);
  mGate := FGate;
  FBench.Pages.OnGet :=
    procedure
    begin
      mGate.WaitFor(5000);
    end;
  FVersions.ShowOpen('75-1');
  FVersions.ShowMenu('75-1', TPoint.Create(0, 0));
  FDesk.TakeLog;
  FGate.SetEvent;
  FVersions.Stop;
  mChanges := FBench.Changes;
  CheckSynchronize(50);
  FDesk.Entries[0].OnClick();
  FVersions.Shown;
  FVersions.IssuesFetched(True);
  FVersions.Refresh;
  FVersions.ShowOpen('75-1');
  FVersions.Release('75-1');
  FVersions.MoveOpen('75-1');
  FVersions.CancelMove;
  FVersions.Browse;
  FVersions.AssignProject;
  CheckSynchronize(50);
  Assert.AreEqual('', FDesk.TakeLog);
  Assert.AreEqual(mChanges, FBench.Changes);
  Assert.AreEqual(1, FBench.Access.Loads);
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.NoProject, FVersions.View.Status);
end;

procedure TAtlasIdeVersionsTests.StopDuringTheQuestion;
var
  mVersions: TAtlasIdeVersions;
begin
  Show;
  mVersions := FVersions;
  FDesk.OnRisk :=
    procedure
    begin
      mVersions.Stop;
    end;
  FVersions.Release('75-1');
  CheckSynchronize(50);
  Assert.AreEqual('', FDesk.TakeLog);
  Assert.AreEqual(0, FBench.Access.Marks);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeVersionsTests);

end.
