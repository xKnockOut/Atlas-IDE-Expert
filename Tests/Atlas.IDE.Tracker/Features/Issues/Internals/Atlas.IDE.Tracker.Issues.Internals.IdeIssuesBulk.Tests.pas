/// <summary>Prüft die Auswahl hinter „Meine Issues“ (#3804): Tracker je Zeile, alle Treffer, Dialog, Abmelden.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.IdeIssuesBulk.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.IdeIssuesBulk,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Dialog ohne Fenster: merkt sich den Auftrag und antwortet mit dem eingestellten Ergebnis.</summary>
  TFakeBulkDialogs = class(TInterfacedObject, IAtlasBulkDialogs)
  private
    /// <summary>Letzter Auftrag.</summary>
    FRequest: TAtlasBulkRequest;
    /// <summary>Ergebnis des Dialogs.</summary>
    FResult: TAtlasBulkResult;
    /// <summary>So oft ging der Dialog auf.</summary>
    FCount: Integer;
    /// <summary>Läuft, solange der Dialog offen ist; nil ohne.</summary>
    FOnOpen: TProc;
  public
    /// <inheritdoc/>
    function Execute(const ARequest: TAtlasBulkRequest; const ASession: IAtlasBulkSession): TAtlasBulkResult;
  end;

  /// <summary>Tests von TAtlasIdeIssuesBulk; Projekt P1 und P2: YouTrack, G1 und G2: GitHub, N: kein Tracker.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssuesBulkTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Prüfling.</summary>
    FBulk: TAtlasIdeIssuesBulk;
    /// <summary>Hält den Prüfling.</summary>
    FRef: IAtlasIssuesBulk;
    /// <summary>Transport der Treffer; nil = ohne Token.</summary>
    FTransport: TFakeMethodTransport;
    /// <summary>Hält den Transport.</summary>
    FTransportRef: IAtlasCiTransport;
    /// <summary>Dialog.</summary>
    FDialogs: TFakeBulkDialogs;
    /// <summary>Hält den Dialog.</summary>
    FDialogsRef: IAtlasBulkDialogs;
    /// <summary>Offene Hintergrundarbeit; nil ohne.</summary>
    FWork: TProc;
    /// <summary>Was nach ihr im Hauptthread läuft.</summary>
    FDone: TProc;
    /// <summary>Hintergrundarbeit läuft nicht an.</summary>
    FRefused: Boolean;
    /// <summary>Die Projekte P1 und P2 gehören inzwischen zu GitHub.</summary>
    FMoved: Boolean;
    /// <summary>Was angekommen ist, je mit Semikolon.</summary>
    FLog: string;
    /// <summary>Stellt issues.bulkCommands auf AOn.</summary>
    procedure UseSetting(AOn: Boolean);
    /// <summary>Tracker des Projekts AProject.</summary>
    function TargetOf(const AProject: string): TAtlasTrackerTarget;
    /// <summary>Haken des Prüflings.</summary>
    function Hooks: TAtlasIssuesBulkHooks;
    /// <summary>Holt alle Treffer von AProject beim Tracker APlace; schreibt sie in FLog.</summary>
    procedure Ask(const AProject, APlace: string);
    /// <summary>Beendet die Hintergrundarbeit.</summary>
    procedure Work;
  public
    /// <summary>Einstellung an, Transport und Dialog bereit.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Felder leeren, Fenster und Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>issues.bulkCommands aus: kein Auswählen und kein Dialog.</summary>
    [Test]
    procedure SettingSwitchesOff;
    /// <summary>Ein Projekt: alle Zeilen gehören zu dessen Tracker.</summary>
    [Test]
    procedure RowsOfOneProject;
    /// <summary>YouTrack: ein Server ist ein Tracker; GitHub: jedes Repository für sich; ohne Tracker geht nichts.
    /// </summary>
    [Test]
    procedure RowsOfSeveralTrackers;
    /// <summary>„Alle Tracker-Projekte“: Das Projekt kommt aus der Gruppe.</summary>
    [Test]
    procedure RowsOfGroups;
    /// <summary>Alle Treffer kommen mit der gewählten Abfrage im Hintergrund.</summary>
    [Test]
    procedure AllHitsArrive;
    /// <summary>Ohne Token, abgelehnt, Fehler des Servers, unlesbar, leer: Der Grund kommt an.</summary>
    [Test]
    procedure HitsNameTheReason;
    /// <summary>Der Dialog bekommt Tracker, Abfrage und Issues; nach einer Änderung fragt die Kachel neu.</summary>
    [Test]
    procedure ApplyOpensTheDialog;
    /// <summary>Gehört das Projekt nach dem Auswählen zu einem anderen Tracker, geht kein Dialog auf und keine
    /// Anfrage hinaus; der Grund steht da.</summary>
    [Test]
    procedure OtherTrackerGetsNothing;
    /// <summary>Hat der Lauf nichts geändert, fragt nichts neu.</summary>
    [Test]
    procedure UnchangedDoesNotRefresh;
    /// <summary>Ein zweiter Dialog geht nicht auf, solange der erste offen ist.</summary>
    [Test]
    procedure OnlyOneDialog;
    /// <summary>Geht das Modul, während der Dialog offen ist, fragt danach nichts mehr.</summary>
    [Test]
    procedure StopWhileOpen;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Internals.BulkTexts,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Tracker der Projekte P1 und P2.</summary>
  cYouTrackPlace = 'youtrack|https://beispiel.youtrack.cloud';
  /// <summary>Anfang der Adresse der Liste.</summary>
  cListUrl = 'https://beispiel.youtrack.cloud/api/issues';
  /// <summary>Zwei Treffer.</summary>
  cTwoHits = '[{"idReadable":"ATL-1","summary":"eins"},{"idReadable":"ATL-70","summary":"weit unten"}]';
  /// <summary>HTTP-Status 500.</summary>
  cServerError = 500;

/// <summary>Issues ATL-1 und ATL-2.</summary>
function TwoIssues: TArray<TAtlasBulkIssue>;
begin
  Result := TArray<TAtlasBulkIssue>.Create(TAtlasBulkIssue.Create('ATL-1', 'eins'),
    TAtlasBulkIssue.Create('ATL-2', 'zwei'));
end;

/// <summary>Tracker und Projekt je Zeile von ARows, mit Semikolon.</summary>
function PlacesOf(const ARows: TArray<TAtlasPickRow>): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mParts := nil;
  SetLength(mParts, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    mParts[mIndex] := ARows[mIndex].Project + '=' + ARows[mIndex].Place;
  end;
  Result := string.Join(';', mParts);
end;

{ TFakeBulkDialogs }

function TFakeBulkDialogs.Execute(const ARequest: TAtlasBulkRequest;
  const ASession: IAtlasBulkSession): TAtlasBulkResult;
begin
  Inc(FCount);
  FRequest := ARequest;
  Assert.IsNotNull(ASession);
  if Assigned(FOnOpen) then
  begin
    FOnOpen();
  end;
  Result := FResult;
end;

{ TAtlasIdeIssuesBulkTests }

procedure TAtlasIdeIssuesBulkTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FPrevious := TAtlasSettings.Source;
  UseSetting(True);
  FTransport := TFakeMethodTransport.Create;
  FTransportRef := FTransport;
  FDialogs := TFakeBulkDialogs.Create;
  FDialogsRef := FDialogs;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Bulk := FDialogsRef;
  TTrackerTestEnvironment.Use(mWindows);
  FLog := '';
  FRefused := False;
  FMoved := False;
  FBulk := TAtlasIdeIssuesBulk.Create(Hooks, TTrackerTestEnvironment.Current);
  FRef := FBulk;
end;

procedure TAtlasIdeIssuesBulkTests.TearDown;
begin
  FBulk.Stop;
  FBulk := nil;
  FRef := nil;
  FWork := nil;
  FDone := nil;
  FDialogs.FOnOpen := nil;
  FDialogs := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FDialogsRef := nil;
  FTransport := nil;
  FTransportRef := nil;
  FLog := '';
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdeIssuesBulkTests.UseSetting(AOn: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesBulkCommands', AOn);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasIdeIssuesBulkTests.TargetOf(const AProject: string): TAtlasTrackerTarget;
begin
  Result := Default(TAtlasTrackerTarget);
  if AProject.StartsWith('P') and not FMoved then
  begin
    Result := YouTrackTarget;
    Result.Project := AProject;
    Result.Query := 'tag: Release';
  end
  else if AProject.StartsWith('G') or FMoved then
  begin
    Result := GitHubTarget;
    Result.Project := 'Beispiel/' + AProject;
  end;
end;

function TAtlasIdeIssuesBulkTests.Hooks: TAtlasIssuesBulkHooks;
begin
  Result := Default(TAtlasIssuesBulkHooks);
  Result.Tracker.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := nil;
      if AName = TAtlasTrackerTarget.cYouTrack then
      begin
        Result := TAtlasYouTrackTracker.Create;
      end
      else if AName = TAtlasTrackerTarget.cGitHub then
      begin
        Result := TAtlasGitHubTracker.Create;
      end;
    end;
  Result.Tracker.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransportRef;
    end;
  Result.Target :=
    function(AProject: string): TAtlasTrackerTarget
    begin
      Result := TargetOf(AProject);
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := not FRefused;
      if Result then
      begin
        FWork := AWork;
        FDone := ADone;
      end;
    end;
  Result.Refresh :=
    procedure
    begin
      FLog := FLog + 'neu;';
    end;
end;

procedure TAtlasIdeIssuesBulkTests.Ask(const AProject, APlace: string);
begin
  FRef.AllHits(AProject, APlace,
    procedure(const AIssues: TArray<TAtlasBulkIssue>; const AProblem: string)
    var
      mIssue: TAtlasBulkIssue;
    begin
      for mIssue in AIssues do
      begin
        FLog := FLog + mIssue.Key + ' ' + mIssue.Title + ';';
      end;
      FLog := FLog + AProblem + '|';
    end);
end;

procedure TAtlasIdeIssuesBulkTests.Work;
begin
  FWork();
  FDone();
end;

procedure TAtlasIdeIssuesBulkTests.SettingSwitchesOff;
begin
  Assert.IsTrue(FRef.Offered);
  UseSetting(False);
  Assert.IsFalse(FRef.Offered);
  Assert.AreEqual(2, Integer(Length(FRef.Apply('P1', cYouTrackPlace, '', TwoIssues).Stay)), 'alles bleibt ausgewählt');
  Assert.AreEqual(0, FDialogs.FCount);
end;

procedure TAtlasIdeIssuesBulkTests.RowsOfOneProject;
var
  mView: TAtlasIssuesView;
  mRows: TArray<TAtlasPickRow>;
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'P1';
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('P1-1', 1, 'eins'), Issue('P1-2', 2, 'zwei'));
  mRows := FRef.Rows(mView);
  Assert.AreEqual('P1=' + cYouTrackPlace + ';P1=' + cYouTrackPlace,
    PlacesOf(mRows));
  Assert.AreEqual('P1-2', mRows[1].Issue.Key);
  Assert.AreEqual('zwei', mRows[1].Issue.Title);
end;

procedure TAtlasIdeIssuesBulkTests.RowsOfSeveralTrackers;
var
  mView: TAtlasIssuesView;
  mIndex: Integer;
const
  cProjects: array[0..4] of string = ('P1', 'G1', 'P2', 'G2', 'N');
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'P1';
  mView.Together.Active := True;
  SetLength(mView.Items, Length(cProjects));
  SetLength(mView.Together.Origins, Length(cProjects));
  SetLength(mView.Together.Rows, Length(cProjects));
  for mIndex := Low(cProjects) to High(cProjects) do
  begin
    mView.Items[mIndex] := Issue('#1', 1, 'eins');
    mView.Together.Origins[mIndex].Project := cProjects[mIndex];
    mView.Together.Rows[mIndex] := mIndex;
  end;
  Assert.AreEqual('P1=' + cYouTrackPlace + ';G1=github|https://github.com|beispiel/g1;' +
    'P2=youtrack|https://beispiel.youtrack.cloud;G2=github|https://github.com|beispiel/g2;N=',
    PlacesOf(FRef.Rows(mView)));
end;

procedure TAtlasIdeIssuesBulkTests.RowsOfGroups;
var
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'P1';
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('P1-1', 1, 'eins'), Issue('#2', 2, 'zwei'));
  SetLength(mView.Groups, 2);
  mView.Groups[0].Project := 'P1';
  mView.Groups[0].Shown := 1;
  mView.Groups[1].Project := 'G1';
  mView.Groups[1].First := 1;
  mView.Groups[1].Shown := 1;
  Assert.AreEqual('P1=' + cYouTrackPlace + ';G1=github|https://github.com|beispiel/g1',
    PlacesOf(FRef.Rows(mView)));
end;

procedure TAtlasIdeIssuesBulkTests.AllHitsArrive;
begin
  FTransport.Answer('GET', cListUrl, TAtlasHttpStatus.cOk, cTwoHits);
  Ask('P1', cYouTrackPlace);
  Assert.AreEqual('', FLog, 'erst im Hintergrund');
  Work;
  Assert.AreEqual('ATL-1 eins;ATL-70 weit unten;|', FLog);
  Assert.Contains(FTransport.Calls[0], 'top=100');
  Assert.Contains(FTransport.Calls[0], 'Release');
end;

procedure TAtlasIdeIssuesBulkTests.HitsNameTheReason;

  /// <summary>Fragt mit der Antwort AStatus und AText und erwartet AExpected.</summary>
  procedure Expect(AStatus: Integer; const AText, AExpected: string);
  begin
    FTransport := TFakeMethodTransport.Create;
    FTransportRef := FTransport;
    FTransport.Answer('GET', cListUrl, AStatus, AText);
    FLog := '';
    Ask('P1', cYouTrackPlace);
    Work;
    Assert.AreEqual(AExpected + '|', FLog);
  end;

begin
  Expect(TAtlasHttpStatus.cUnauthorized, '', TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckDenied));
  Expect(TAtlasHttpStatus.cForbidden, '', TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckDenied));
  Expect(cServerError, '', TAtlasBulkMessages.Text(TAtlasBulkMessageId.HitsFailed));
  Expect(TAtlasHttpStatus.cOk, '<html>', TAtlasBulkMessages.Text(TAtlasBulkMessageId.HitsFailed));
  Expect(TAtlasHttpStatus.cOk, '[]', TAtlasBulkMessages.Text(TAtlasBulkMessageId.NoHits));
  FTransport := nil;
  FTransportRef := nil;
  FLog := '';
  Ask('P1', cYouTrackPlace);
  Work;
  Assert.AreEqual(TAtlasBulkMessages.HitsProblem(TAtlasCiFetchError.NoCredentials) + '|', FLog);
  FLog := '';
  Ask('N', '');
  Assert.AreEqual(TAtlasBulkMessages.HitsProblem(TAtlasCiFetchError.UnknownProvider) + '|', FLog, 'sofort');
  FLog := '';
  FRefused := True;
  Ask('P1', cYouTrackPlace);
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.HitsFailed) + '|', FLog, 'nicht angelaufen');
end;

procedure TAtlasIdeIssuesBulkTests.ApplyOpensTheDialog;
var
  mResult: TAtlasBulkResult;
begin
  FDialogs.FResult.Stay := TArray<string>.Create('ATL-2');
  FDialogs.FResult.Summary := '1 geändert, 1 abgelehnt.';
  mResult := FRef.Apply('P1', cYouTrackPlace, 'Mir zugewiesen', TwoIssues);
  Assert.AreEqual('ATL-2', string.Join(',', mResult.Stay));
  Assert.AreEqual('1 geändert, 1 abgelehnt.', mResult.Summary);
  Assert.AreEqual('Mir zugewiesen', FDialogs.FRequest.Source);
  Assert.AreEqual('P1', FDialogs.FRequest.Target.Project);
  Assert.AreEqual('', FDialogs.FRequest.Target.Query);
  Assert.AreEqual(2, Integer(Length(FDialogs.FRequest.Issues)));
  Assert.AreEqual('neu;', FLog);
end;

procedure TAtlasIdeIssuesBulkTests.OtherTrackerGetsNothing;
var
  mResult: TAtlasBulkResult;
begin
  FMoved := True;
  mResult := FRef.Apply('P1', cYouTrackPlace, '', TwoIssues);
  Assert.AreEqual(0, FDialogs.FCount);
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.OtherTracker), mResult.Summary);
  Assert.AreEqual(0, Integer(Length(mResult.Stay)), 'die alte Auswahl gilt nicht mehr');
  Assert.AreEqual('', FLog, 'nichts geändert, also nicht neu fragen');
  Ask('P1', cYouTrackPlace);
  Assert.IsFalse(Assigned(FWork));
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.OtherTracker) + '|', FLog);
end;

procedure TAtlasIdeIssuesBulkTests.UnchangedDoesNotRefresh;
begin
  FDialogs.FResult := TAtlasBulkResult.Untouched(TwoIssues);
  FRef.Apply('P1', cYouTrackPlace, '', TwoIssues);
  Assert.AreEqual(1, FDialogs.FCount);
  FRef.Apply('P1', cYouTrackPlace, '', nil);
  Assert.AreEqual(1, FDialogs.FCount, 'ohne Issues kein Dialog');
  Assert.AreEqual('', FLog);
  FDialogs.FResult.Summary := '2 unklar.';
  FRef.Apply('P1', cYouTrackPlace, '', TwoIssues);
  Assert.AreEqual('neu;', FLog, 'ohne Antwort kann der Tracker trotzdem geändert haben');
end;

procedure TAtlasIdeIssuesBulkTests.OnlyOneDialog;
begin
  FDialogs.FResult := TAtlasBulkResult.Untouched(TwoIssues);
  FDialogs.FOnOpen :=
    procedure
    begin
      FRef.Apply('P1', cYouTrackPlace, '', TwoIssues);
    end;
  FRef.Apply('P1', cYouTrackPlace, '', TwoIssues);
  Assert.AreEqual(1, FDialogs.FCount);
  FDialogs.FOnOpen := nil;
  FRef.Apply('P1', cYouTrackPlace, '', TwoIssues);
  Assert.AreEqual(2, FDialogs.FCount, 'danach wieder');
end;

procedure TAtlasIdeIssuesBulkTests.StopWhileOpen;
var
  mView: TAtlasIssuesView;
begin
  FDialogs.FOnOpen :=
    procedure
    begin
      FBulk.Stop;
    end;
  Assert.AreEqual(0, Integer(Length(FRef.Apply('P1', cYouTrackPlace, '', TwoIssues).Stay)),
    'das Ergebnis kommt noch an');
  Assert.AreEqual('', FLog);
  Assert.IsFalse(FRef.Offered);
  Ask('P1', cYouTrackPlace);
  Assert.AreEqual('', FLog);
  mView := Default(TAtlasIssuesView);
  SetLength(mView.Items, 1);
  Assert.AreEqual(0, Integer(Length(FRef.Rows(mView))));
end;

end.
