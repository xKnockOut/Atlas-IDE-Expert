unit Atlas.IDE.Tracker.Issues.Internals.Board.Tests;

// Tests des Boards (#1272) ohne Server: Filter
// „Nur meine“ und Suche, Zuordnung Zustand → Spalte, Verschieben erlaubt,
// aktueller Sprint, Zwischenspeicher, Workflow-Regeln (Zustandsmaschine von YouTrack); Abbildung der Board- und
// Sprint-Antworten von YouTrack und GitHub (GraphQL, REST) aus Beispieldateien
// (Tests\Data\YouTrack, Tests\Data\GitHub) und das Verschieben gegen einen
// Transport mit festen Antworten. Für die Sprint-Kachel (#1277) Schätzung,
// Zeitpunkt der Erledigung, Seite des Boards und Arbeitstage.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerBoardTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Zustände ohne Groß-/Kleinschreibung, mehrere Werte je Spalte, ohne Spalte -1.</summary>
    [Test]
    procedure ColumnOfState;
    /// <summary>„Nur meine“ nach Anmeldenamen; ohne bekannten Namen filtert es nicht.</summary>
    [Test]
    procedure PriorityFromName;
    /// <summary>Was das Fenster über IAtlasBoardRules fragt.</summary>
    [Test]
    procedure RulesForWindow;
    [Test]
    procedure VisibleFiltersMineAndSearch;
    /// <summary>tag:"…" zeigt nur Karten mit genau diesem Tag, ein Wort auch solche mit passendem Tag-Namen; Kennung,
    /// Titel und Zuständig findet es wie zuvor (#3803).</summary>
    [Test]
    procedure VisibleSearchesTags;
    [Test]
    procedure CanMoveOnlyToOtherColumnWithValue;
    /// <summary>Übergänge nach Spalten benannt: nur deren Spalten erreichbar; benannte Ereignisse („Beginnen“)
    /// lassen offen, ohne Zustandsmaschine gilt CanMove.</summary>
    [Test]
    procedure TransitionsDecideColumns;
    [Test]
    procedure CurrentSprintContainsNow;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure CacheSavesAndLoads;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackBoardTests = class
  public
    /// <summary>Board zum Projekt des Ziels, Spalten mit deutschen Werten wie auf dem Server.</summary>
    [Test]
    procedure AgilesChooseBoardOfProject;
    [Test]
    procedure AgilesChooseBoardById;
    /// <summary>Spalten in der Reihenfolge des Boards (ordinal), nicht in der Reihenfolge der Antwort; ohne ordinal
    /// bleibt die Reihenfolge der Antwort.</summary>
    [Test]
    procedure AgilesColumnsFollowOrdinal;
    /// <summary>Swimlanes nach einem Feld: Feldnamen, Werte, Lage der Zeile ohne Wert; Karten tragen ihren Wert.
    /// Ausgeschaltete Swimlanes und solche ohne Feld (nach Eltern-Issues) zählen nicht.</summary>
    [Test]
    procedure AgilesAndCardsReadSwimlanes;
    /// <summary>Karten: Spalte, Kürzel, Farbe, Checkliste (#1273), Schloss (#1279).</summary>
    [Test]
    procedure SprintCardsFromFixture;
    [Test]
    procedure LoadBoardAsksAgilesSprintsSprintAndMe;
    [Test]
    procedure LoadBoardWithoutBoardIsNotFound;
    /// <summary>Ohne gewählten Sprint der, der heute läuft, auch wenn currentSprint des Boards ein alter ohne
    /// Zeitraum ist; läuft keiner, bleibt currentSprint.</summary>
    [Test]
    procedure DefaultSprintIsRunningOne;
    /// <summary>Die Liste kommt älteste zuerst: Von vielen Sprints bleiben die neuesten.</summary>
    [Test]
    procedure SprintsKeepNewest;
    /// <summary>LoadBoard fragt den laufenden Sprint statt des currentSprint ohne Zeitraum (Sprint-Kachel meldete
    /// „keinen Sprint mit Zeitraum“).</summary>
    [Test]
    procedure LoadBoardTakesRunningSprint;
    /// <summary>Der Anbieter selbst bietet das Board an (die IDE fragt nur per Supports, Rollenmatrix).</summary>
    [Test]
    procedure TrackerOffersBoards;
    /// <summary>Verschieben ist ein Befehl mit Spaltenfeld, erstem Wert der Zielspalte und Kommentar.</summary>
    [Test]
    procedure MoveSendsCommand;
    [Test]
    procedure MoveWithoutRightsFailsWithReason;
    /// <summary>Feld unter einer Zustandsmaschine: Feld-ID und possibleEvents an der Karte.</summary>
    [Test]
    procedure SprintCardsReadWorkflow;
    /// <summary>Passender Übergang: Kommentar, dann POST auf das Feld mit dem Ereignis.</summary>
    [Test]
    procedure MoveFiresTransition;
    /// <summary>Lehnt YouTrack einen Wert ab (400), folgt der nächste Wert der Spalte; 403 nicht.</summary>
    [Test]
    procedure MoveTriesNextValueOfColumn;
    [Test]
    procedure WorkflowUrlAndEventJson;
    /// <summary>#1277: Schätzfeld des Boards (Zahl bzw. Zeitraum in Stunden), resolved, Seite des Boards.
    /// </summary>
    [Test]
    procedure SprintPointsResolvedAndPage;
    /// <summary>#1277: Arbeitstage aus workTimeSettings; ohne Recht bzw. ungültig keine.</summary>
    [Test]
    procedure WorkDaysFromSettings;
    /// <summary>Sprint-Adresse mit eigenen Feldern (#2441); die des Boards bleibt.</summary>
    [Test]
    procedure SprintUrlTakesFields;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubBoardTests = class
  public
    [Test]
    procedure GraphQlUrlForGitHubAndEnterprise;
    [Test]
    procedure ProjectsOpenFirstWithViewer;
    /// <summary>Spalten aus „Status“, aktuelle Iteration, nur Issues, fremdes Repository mit Präfix.</summary>
    [Test]
    procedure ProjectCardsFromFixture;
    [Test]
    procedure MissingScopesAreUnauthorized;
    [Test]
    procedure LoadBoardWithProject;
    /// <summary>Ohne Projekt: Spalten Offen/Geschlossen aus /issues, ohne Pull Requests.</summary>
    [Test]
    procedure LoadBoardWithoutProjectUsesIssues;
    /// <summary>Der Anbieter selbst bietet das Board an (die IDE fragt nur per Supports, Rollenmatrix).</summary>
    [Test]
    procedure TrackerOffersBoards;
    /// <summary>Token ohne „read:project“: Offen/Geschlossen mit ProjectsDenied statt Fehler.</summary>
    [Test]
    procedure LoadBoardWithoutProjectScopeFallsBack;
    [Test]
    procedure MoveInProjectSetsOption;
    /// <summary>#2436: Scheitert das Verschieben nach dem Kommentar, sagt das Ergebnis, dass er schon steht.</summary>
    [Test]
    procedure FailedMoveTellsWrittenComment;
    /// <summary>Ohne Projekt: Kommentar zuerst, dann PATCH state.</summary>
    [Test]
    procedure MoveWithoutProjectClosesIssue;
    /// <summary>#1277: Zahlenfeld „Estimate“ als Schätzung, closedAt bzw. closed_at, Adresse des Projekts.
    /// </summary>
    [Test]
    procedure ProjectPointsAndClosedAt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Internals.GitHubBoards,
  Atlas.IDE.Tracker.Issues.Internals.GitHubGraphQl,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackBoards,
  Atlas.Tests.Files,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardCards,
  Atlas.IDE.Tracker.Issues.Contract.Sprint,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Transport mit festen Antworten je Adressanfang (GET) bzw. Adressanfang und Textstück im Inhalt
  /// (Send); merkt sich alle Anfragen.</summary>
  TFakeBoardTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiSend)
  private
    FPrefixes: TArray<string>;
    FParts: TArray<string>;
    FStatus: TArray<Integer>;
    FTexts: TArray<string>;
    function Find(const AUrl, ABody: string; out AStatus: Integer; out AText: string): Boolean;
  public
    Calls: TArray<string>;
    Methods: TArray<string>;
    Bodies: TArray<string>;
    /// <summary>Antwort für Adressen mit APrefix; APart ('' = jeder) muss im Inhalt stehen.</summary>
    procedure Answer(const APrefix, APart: string; AStatus: Integer; const AText: string);
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse):
      Boolean;
  end;

{ TFakeBoardTransport }

function TFakeBoardTransport.Find(const AUrl, ABody: string; out AStatus: Integer; out AText: string): Boolean;
var
  mIndex: Integer;
begin
  AStatus := 404;
  AText := '';
  for mIndex := 0 to High(FPrefixes) do
  begin
    if (Copy(AUrl, 1, Length(FPrefixes[mIndex])) = FPrefixes[mIndex]) and
      ((FParts[mIndex] = '') or (Pos(FParts[mIndex], ABody) > 0)) then
    begin
      AStatus := FStatus[mIndex];
      AText := FTexts[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TFakeBoardTransport.Answer(const APrefix, APart: string; AStatus: Integer; const AText: string);
begin
  FPrefixes := FPrefixes + [APrefix];
  FParts := FParts + [APart];
  FStatus := FStatus + [AStatus];
  FTexts := FTexts + [AText];
end;

function TFakeBoardTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Calls := Calls + [AUrl];
  Methods := Methods + ['GET'];
  Bodies := Bodies + [''];
  AError := TAtlasCiFetchError.None;
  Find(AUrl, '', AStatus, AText);
  Result := True;
end;

function TFakeBoardTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  Calls := Calls + [AUrl];
  Methods := Methods + [AMethod];
  Bodies := Bodies + [ABody];
  AResponse := TAtlasCiResponse.Failed(TAtlasCiFetchError.None);
  Find(AUrl, ABody, AResponse.Status, AResponse.Text);
  Result := True;
end;

/// <summary>Text des Feldes AName im JSON-Objekt AJson; '' ohne.</summary>
function JsonText(const AJson, AName: string): string;
var
  mValue, mItem: TJSONValue;
begin
  Result := '';
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if mValue is TJSONObject then
    begin
      mItem := TJSONObject(mValue).Values[AName];
      if mItem <> nil then
      begin
        Result := mItem.Value;
      end;
    end;
  finally
    mValue.Free;
  end;
end;

function YouTrackTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://firma.youtrack.cloud', 'ATL', '');
end;

function GitHubTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
end;

function Card(const AKey, AState: string; const ALogins: TArray<string>): TAtlasBoardCard;
begin
  Result := Default(TAtlasBoardCard);
  Result.Key := AKey;
  Result.Title := 'Titel ' + AKey;
  Result.State := AState;
  Result.Logins := ALogins;
end;

function Sample: TAtlasBoardSnapshot;
begin
  Result := TAtlasBoardSnapshot.Empty;
  Result.Columns := [TAtlasBoardColumn.Create('Offen', TArray<string>.Create('Offen', 'Nachgefragt'), '', False),
    TAtlasBoardColumn.Create('In Arbeit', TArray<string>.Create('In Arbeit'), '', False),
    TAtlasBoardColumn.Create('Leer', nil, '', False)];
  Result.Cards := [Card('ATL-1', 'offen', TArray<string>.Create('marco')),
    Card('ATL-2', 'In Arbeit', TArray<string>.Create('anna')), Card('ATL-3', 'Verworfen', nil)];
  Result.Me := 'Marco';
end;

{ TAtlasTrackerBoardTests }

procedure TAtlasTrackerBoardTests.Setup;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
end;

procedure TAtlasTrackerBoardTests.TearDown;
begin
  TTrackerTestEnvironment.Uninstall;
end;

procedure TAtlasTrackerBoardTests.ColumnOfState;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := Sample;
  Assert.AreEqual(0, mSnapshot.ColumnOf('Nachgefragt'));
  Assert.AreEqual(0, mSnapshot.ColumnOf(' OFFEN '));
  Assert.AreEqual(1, mSnapshot.ColumnOf('In Arbeit'));
  Assert.AreEqual(-1, mSnapshot.ColumnOf('Verworfen'));
  Assert.AreEqual(-1, mSnapshot.ColumnOf(''));
  Assert.AreEqual(0, mSnapshot.CardColumn(0));
  Assert.AreEqual(-1, mSnapshot.CardColumn(2));
  Assert.AreEqual(-1, mSnapshot.CardColumn(7));
  Assert.AreEqual(1, mSnapshot.CardIndex('atl-2'));
  Assert.AreEqual(-1, mSnapshot.CardIndex('ATL-9'));
end;

procedure TAtlasTrackerBoardTests.PriorityFromName;
begin
  Assert.AreEqual<TAtlasBoardPriority>(TAtlasBoardPriority.Critical, TAtlasTrackerBoard.PriorityOf('Kritisch'));
  Assert.AreEqual<TAtlasBoardPriority>(TAtlasBoardPriority.Critical, TAtlasTrackerBoard.PriorityOf('Show-stopper'));
  Assert.AreEqual<TAtlasBoardPriority>(TAtlasBoardPriority.High, TAtlasTrackerBoard.PriorityOf('major'));
  Assert.AreEqual<TAtlasBoardPriority>(TAtlasBoardPriority.High, TAtlasTrackerBoard.PriorityOf('priority:high'));
  Assert.AreEqual<TAtlasBoardPriority>(TAtlasBoardPriority.Normal, TAtlasTrackerBoard.PriorityOf('P2'));
  Assert.AreEqual<TAtlasBoardPriority>(TAtlasBoardPriority.Low, TAtlasTrackerBoard.PriorityOf('Niedrig'));
  Assert.AreEqual<TAtlasBoardPriority>(TAtlasBoardPriority.Unknown, TAtlasTrackerBoard.PriorityOf('Irgendwas'));
end;

procedure TAtlasTrackerBoardTests.RulesForWindow;
var
  mRules: IAtlasBoardRules;
begin
  mRules := TAtlasBoardRules.Create;
  Assert.AreEqual('tag:"Needs review"', mRules.TagTerm('Needs review'));
  Assert.AreEqual<TAtlasBoardPriority>(TAtlasBoardPriority.Normal, mRules.PriorityOf('Medium'));
end;

procedure TAtlasTrackerBoardTests.VisibleFiltersMineAndSearch;
var
  mSnapshot: TAtlasBoardSnapshot;
  mVisible: TArray<Integer>;
begin
  mSnapshot := Sample;
  mVisible := TAtlasTrackerBoard.Visible(mSnapshot, True, '');
  Assert.AreEqual(Integer(1), Integer(Length(mVisible)));
  Assert.AreEqual(0, mVisible[0]);
  mVisible := TAtlasTrackerBoard.Visible(mSnapshot, False, '');
  Assert.AreEqual(Integer(3), Integer(Length(mVisible)));
  mVisible := TAtlasTrackerBoard.Visible(mSnapshot, False, 'titel atl-2');
  Assert.AreEqual(Integer(1), Integer(Length(mVisible)));
  Assert.AreEqual(1, mVisible[0]);
  mVisible := TAtlasTrackerBoard.Visible(mSnapshot, False, 'anna');
  Assert.AreEqual(Integer(1), Integer(Length(mVisible)), 'Suche im Anmeldenamen');
  // Ohne bekannten Anmeldenamen filtert „Nur meine“ nicht.
  mSnapshot.Me := '';
  mVisible := TAtlasTrackerBoard.Visible(mSnapshot, True, '');
  Assert.AreEqual(Integer(3), Integer(Length(mVisible)));
  mVisible := TAtlasBoardCards.ColumnCards(mSnapshot, mVisible, -1);
  Assert.AreEqual(Integer(1), Integer(Length(mVisible)));
  Assert.AreEqual(2, mVisible[0]);
end;

/// <summary>Kennungen der Karten von ASnapshot, die ASearch zeigt, mit Komma.</summary>
function Found(const ASnapshot: TAtlasBoardSnapshot; const ASearch: string): string;
var
  mCard: Integer;
begin
  Result := '';
  for mCard in TAtlasTrackerBoard.Visible(ASnapshot, False, ASearch) do
  begin
    Result := Result + ASnapshot.Cards[mCard].Key + ',';
  end;
end;

procedure TAtlasTrackerBoardTests.VisibleSearchesTags;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := Sample;
  mSnapshot.Cards[0].Tags := [TAtlasIssueTag.Create('6-1', 'Needs review', '', '')];
  mSnapshot.Cards[1].Tags := [TAtlasIssueTag.Create('6-2', 'Needs', '', '')];
  mSnapshot.Cards[2].Title := 'Needs review';
  Assert.AreEqual('ATL-1,', Found(mSnapshot, 'tag:"needs review"'));
  Assert.AreEqual('ATL-2,', Found(mSnapshot, 'tag:Needs'));
  Assert.AreEqual('ATL-1,ATL-3,', Found(mSnapshot, 'review'));
  Assert.AreEqual('ATL-1,ATL-2,', Found(mSnapshot, 'needs atl titel'));
  Assert.AreEqual('ATL-2,', Found(mSnapshot, 'tag:Needs anna'));
  Assert.AreEqual('', Found(mSnapshot, 'tag:Needs marco'));
end;

procedure TAtlasTrackerBoardTests.CanMoveOnlyToOtherColumnWithValue;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := Sample;
  Assert.IsTrue(TAtlasTrackerBoard.CanMove(mSnapshot, 0, 1));
  Assert.IsFalse(TAtlasTrackerBoard.CanMove(mSnapshot, 0, 0), 'gleiche Spalte');
  Assert.IsFalse(TAtlasTrackerBoard.CanMove(mSnapshot, 0, 2), 'Spalte ohne Wert');
  Assert.IsFalse(TAtlasTrackerBoard.CanMove(mSnapshot, 0, 3), 'keine Spalte');
  Assert.IsTrue(TAtlasTrackerBoard.CanMove(mSnapshot, 2, 0), 'aus „ohne Spalte“');
  mSnapshot.Kind := TAtlasBoardKind.Project;
  Assert.IsFalse(TAtlasTrackerBoard.CanMove(mSnapshot, 0, 1), 'Projekt ohne Option');
  mSnapshot.Columns[1].OptionId := 'o2';
  mSnapshot.Cards[0].ItemId := 'PVTI_1';
  Assert.IsTrue(TAtlasTrackerBoard.CanMove(mSnapshot, 0, 1));
end;

function WorkflowSample: TAtlasBoardSnapshot;
begin
  Result := TAtlasBoardSnapshot.Empty;
  Result.Columns := [TAtlasBoardColumn.Create('Offen', TArray<string>.Create('Offen'), '', False),
    TAtlasBoardColumn.Create('In Arbeit', TArray<string>.Create('In Arbeit'), '', False),
    TAtlasBoardColumn.Create('Erledigt', TArray<string>.Create('Erledigt'), '', True)];
  Result.Cards := [Card('ATL-1', 'Offen', nil)];
  Result.Cards[0].Workflow.StateMachine := True;
  Result.Cards[0].Workflow.FieldId := '82-11';
  Result.Cards[0].Workflow.Transitions := [TAtlasTrackerTransition.Create('in-arbeit', '')];
end;

procedure TAtlasTrackerBoardTests.TransitionsDecideColumns;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := WorkflowSample;
  Assert.IsTrue(TAtlasBoardTransitions.Known(mSnapshot, 0));
  Assert.AreEqual(0, TAtlasBoardTransitions.Into(mSnapshot.Cards[0], mSnapshot.Columns[1]), 'Kennung "in-arbeit"');
  Assert.AreEqual(-1, TAtlasBoardTransitions.Into(mSnapshot.Cards[0], mSnapshot.Columns[2]));
  Assert.IsTrue(TAtlasBoardTransitions.Allowed(mSnapshot, 0, 1));
  Assert.IsFalse(TAtlasBoardTransitions.Allowed(mSnapshot, 0, 2), 'kein Übergang nach Erledigt');
  Assert.IsFalse(TAtlasBoardTransitions.Allowed(mSnapshot, 0, 0), 'gleiche Spalte');
  Assert.AreEqual('in-arbeit', TAtlasBoardTransitions.Names(mSnapshot.Cards[0]));
  // Benanntes Ereignis verrät sein Ziel nicht: YouTrack entscheidet.
  mSnapshot.Cards[0].Workflow.Transitions := mSnapshot.Cards[0].Workflow.Transitions +
    [TAtlasTrackerTransition.Create('beginnen', 'Beginnen')];
  Assert.IsFalse(TAtlasBoardTransitions.Known(mSnapshot, 0));
  Assert.IsTrue(TAtlasBoardTransitions.Allowed(mSnapshot, 0, 2));
  Assert.AreEqual('in-arbeit, Beginnen', TAtlasBoardTransitions.Names(mSnapshot.Cards[0]));
  // Kein Übergang ab hier: nichts erreichbar.
  mSnapshot.Cards[0].Workflow.Transitions := nil;
  Assert.IsTrue(TAtlasBoardTransitions.Known(mSnapshot, 0));
  Assert.IsFalse(TAtlasBoardTransitions.Allowed(mSnapshot, 0, 1));
  Assert.AreEqual('', TAtlasBoardTransitions.Names(mSnapshot.Cards[0]));
  // Ohne Zustandsmaschine: wie CanMove.
  mSnapshot.Cards[0].Workflow := Default(TAtlasTrackerStateRules);
  Assert.IsFalse(TAtlasBoardTransitions.Known(mSnapshot, 0));
  Assert.IsTrue(TAtlasBoardTransitions.Allowed(mSnapshot, 0, 2));
  Assert.IsFalse(TAtlasBoardTransitions.Known(mSnapshot, 5), 'keine Karte');
end;

procedure TAtlasTrackerBoardTests.CurrentSprintContainsNow;
var
  mSprints: TArray<TAtlasBoardSprint>;
  mNow: TDateTime;
begin
  SetLength(mSprints, 3);
  mSprints[0].Start := EncodeDate(2026, 10, 12);
  mSprints[0].Finish := EncodeDate(2026, 10, 26);
  mSprints[1].Start := EncodeDate(2026, 11, 9);
  mSprints[1].Finish := EncodeDate(2026, 11, 23);
  mSprints[2].Start := EncodeDate(2026, 10, 26);
  mSprints[2].Finish := EncodeDate(2026, 11, 9);
  mNow := EncodeDate(2026, 10, 28);
  Assert.AreEqual(2, TAtlasTrackerBoard.CurrentSprint(mSprints, mNow));
  // Zwischen zwei Sprints: der nächste.
  mSprints[2].Start := EncodeDate(2026, 10, 30);
  Assert.AreEqual(2, TAtlasTrackerBoard.CurrentSprint(mSprints, mNow));
  // Alle vorbei: der letzte.
  Assert.AreEqual(2, TAtlasTrackerBoard.CurrentSprint(mSprints, EncodeDate(2027, 1, 1)));
  Assert.AreEqual(-1, TAtlasTrackerBoard.CurrentSprint(nil, mNow));
end;

procedure TAtlasTrackerBoardTests.JsonRoundTrip;
var
  mSnapshot, mBack: TAtlasBoardSnapshot;
begin
  mSnapshot := Sample;
  mSnapshot.Kind := TAtlasBoardKind.Project;
  mSnapshot.Board := TAtlasBoardRef.Create('PVT_1', 'Roadmap');
  mSnapshot.Boards := [mSnapshot.Board];
  mSnapshot.ProjectId := 'PVT_1';
  mSnapshot.FieldId := 'F1';
  mSnapshot.Field := 'Status';
  mSnapshot.Sprint.Id := 'it2';
  mSnapshot.Sprint.Name := 'Iteration 2';
  mSnapshot.Sprint.Start := EncodeDateTime(2026, 10, 26, 0, 0, 0, 0);
  mSnapshot.Sprints := [mSnapshot.Sprint];
  mSnapshot.Cards[0].Checklist := TAtlasChecklistProgress.Create(3, 5);
  mSnapshot.Cards[0].Locked := True;
  mSnapshot.Cards[0].PriorityColor := '#e30000';
  mSnapshot.Fetched := EncodeDateTime(2026, 10, 28, 9, 30, 0, 0);
  mSnapshot.Swimlanes.Fields := TArray<string>.Create('Assignee', 'Zugewiesen an');
  mSnapshot.Swimlanes.Caption := 'Zugewiesen an';
  mSnapshot.Swimlanes.Values := TArray<string>.Create('marco');
  mSnapshot.Swimlanes.OrphansAtTop := True;
  mSnapshot.Cards[0].Lane := 'Baehring, Marco';
  mSnapshot.Cards[0].LaneId := 'marco';
  mSnapshot.Cards[0].Avatar := 'https://firma.youtrack.cloud/hub/marco.png?s=48';
  mSnapshot.Cards[1].Avatar := 'http://firma.youtrack.cloud/hub/anna.png';
  mSnapshot.Cards[0].Author := 'anna';
  Assert.IsTrue(TAtlasTrackerBoard.FromJson(TAtlasTrackerBoard.ToJson(mSnapshot), mBack));
  Assert.AreEqual('https://firma.youtrack.cloud/hub/marco.png?s=48', mBack.Cards[0].Avatar, '#2455, ungekürzt');
  Assert.AreEqual('', mBack.Cards[1].Avatar, 'nur https');
  Assert.AreEqual('', mBack.Cards[2].Avatar);
  Assert.AreEqual('Zugewiesen an', mBack.Swimlanes.Fields[1]);
  Assert.AreEqual('Zugewiesen an', mBack.Swimlanes.Caption);
  Assert.AreEqual('marco', mBack.Swimlanes.Values[0]);
  Assert.IsTrue(mBack.Swimlanes.OrphansAtTop);
  Assert.IsFalse(mBack.Swimlanes.HideOrphans);
  Assert.AreEqual('Baehring, Marco', mBack.Cards[0].Lane);
  Assert.AreEqual('marco', mBack.Cards[0].LaneId);
  Assert.AreEqual('anna', mBack.Cards[0].Author);
  Assert.AreEqual<TAtlasBoardKind>(TAtlasBoardKind.Project, mBack.Kind);
  Assert.AreEqual('Roadmap', mBack.Board.Name);
  Assert.AreEqual(Integer(1), Integer(Length(mBack.Boards)));
  Assert.AreEqual('F1', mBack.FieldId);
  Assert.AreEqual(Integer(3), Integer(Length(mBack.Columns)));
  Assert.AreEqual('Nachgefragt', mBack.Columns[0].Values[1]);
  Assert.AreEqual('it2', mBack.Sprint.Id);
  Assert.AreEqual(Double(mSnapshot.Sprint.Start), Double(mBack.Sprint.Start), 1E-6);
  Assert.AreEqual(Integer(3), Integer(Length(mBack.Cards)));
  Assert.AreEqual('3/5', mBack.Cards[0].Checklist.Text);
  Assert.IsTrue(mBack.Cards[0].Locked);
  Assert.AreEqual('#e30000', mBack.Cards[0].PriorityColor);
  Assert.AreEqual('marco', mBack.Cards[0].Logins[0]);
  Assert.AreEqual('Marco', mBack.Me);
  Assert.AreEqual(Double(mSnapshot.Fetched), Double(mBack.Fetched), 1E-6);
  Assert.IsFalse(TAtlasTrackerBoard.FromJson('{"version": 99}', mBack), 'andere Version');
  Assert.IsFalse(TAtlasTrackerBoard.FromJson('kaputt', mBack));
end;

procedure TAtlasTrackerBoardTests.CacheSavesAndLoads;
var
  mFolder: string;
  mSnapshot, mBack: TAtlasBoardSnapshot;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-board-' + IntToStr(Random(1000000)));
  try
    Assert.IsFalse(TAtlasTrackerBoard.Load(TTrackerTestEnvironment.Files, mFolder, YouTrackTarget, mBack));
    mSnapshot := Sample;
    TAtlasTrackerBoard.Save(TTrackerTestEnvironment.Files, mFolder, YouTrackTarget, mSnapshot);
    Assert.IsTrue(TAtlasTrackerBoard.Load(TTrackerTestEnvironment.Files, mFolder, YouTrackTarget, mBack));
    Assert.AreEqual(Integer(3), Integer(Length(mBack.Cards)));
    Assert.IsFalse(TAtlasTrackerBoard.Load(TTrackerTestEnvironment.Files, mFolder, GitHubTarget, mBack),
      'anderer Tracker');
    Assert.AreEqual('', TAtlasTrackerBoard.CacheFile('', YouTrackTarget));
  finally
    if TDirectory.Exists(mFolder) then
    begin
      TDirectory.Delete(mFolder, True);
    end;
  end;
end;

{ TAtlasYouTrackBoardTests }

procedure TAtlasYouTrackBoardTests.AgilesChooseBoardOfProject;
var
  mSnapshot: TAtlasBoardSnapshot;
  mCurrent: string;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(TTestData.Fixture('YouTrack', 'agiles.json'), '', 'ATL', mSnapshot,
    mCurrent));
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Boards)));
  Assert.AreEqual('108-2', mSnapshot.Board.Id);
  Assert.AreEqual('Zustand', mSnapshot.Field);
  Assert.AreEqual('109-42', mCurrent);
  Assert.AreEqual(Integer(4), Integer(Length(mSnapshot.Columns)));
  Assert.AreEqual('Offen, Nachgefragt', mSnapshot.Columns[0].Name);
  Assert.AreEqual('Zur Prüfung', mSnapshot.Columns[2].Values[0]);
  Assert.IsTrue(mSnapshot.Columns[3].Resolved);
  Assert.AreEqual(0, mSnapshot.ColumnOf('Nachgefragt'));
end;

procedure TAtlasYouTrackBoardTests.AgilesChooseBoardById;
var
  mSnapshot: TAtlasBoardSnapshot;
  mCurrent: string;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(TTestData.Fixture('YouTrack', 'agiles.json'), '108-1', 'ATL',
    mSnapshot,
    mCurrent));
  Assert.AreEqual('108-1', mSnapshot.Board.Id);
  Assert.AreEqual('State', mSnapshot.Field);
  // Ohne passendes Projekt: das erste Board.
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(TTestData.Fixture('YouTrack', 'agiles.json'), '', 'XYZ', mSnapshot,
    mCurrent));
  Assert.AreEqual('108-1', mSnapshot.Board.Id);
  Assert.IsFalse(TAtlasYouTrackBoards.ParseAgiles('[]', '', 'ATL', mSnapshot, mCurrent));
  Assert.IsFalse(TAtlasYouTrackBoards.ParseAgiles('kaputt', '', 'ATL', mSnapshot, mCurrent));
end;

procedure TAtlasYouTrackBoardTests.AgilesColumnsFollowOrdinal;
const
  cJson = '[{"id":"108-7","name":"Sprint","projects":[{"shortName":"ATL"}],"columnSettings":{"field":{"name":' +
    '"Zustand"},"columns":[{"presentation":"Zur Bearbeitung","ordinal":0,"fieldValues":[{"name":"Offen"}]},' +
    '{"presentation":"In Bearbeitung","ordinal":1,"fieldValues":[{"name":"In Arbeit"}]},' +
    '{"presentation":"Done","ordinal":8,"isResolved":true,"fieldValues":[{"name":"Erledigt"}]},' +
    '{"presentation":"Merge","ordinal":7,"fieldValues":[{"name":"Merge"}]},' +
    '{"presentation":"Review","ordinal":2,"fieldValues":[{"name":"Review"}]},' +
    '{"presentation":"Test","ordinal":3,"fieldValues":[{"name":"Test"}]}]}}]';
  cWithout = '[{"id":"108-8","name":"Alt","columnSettings":{"field":{"name":"State"},"columns":[' +
    '{"presentation":"B","fieldValues":[{"name":"B"}]},{"presentation":"A","fieldValues":[{"name":"A"}]}]}}]';
var
  mSnapshot: TAtlasBoardSnapshot;
  mCurrent: string;
  mNames: string;
  mColumn: TAtlasBoardColumn;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(cJson, '', 'ATL', mSnapshot, mCurrent));
  mNames := '';
  for mColumn in mSnapshot.Columns do
  begin
    mNames := mNames + mColumn.Name + ';';
  end;
  Assert.AreEqual('Zur Bearbeitung;In Bearbeitung;Review;Test;Merge;Done;', mNames);
  Assert.IsTrue(mSnapshot.Columns[5].Resolved);
  Assert.AreEqual(4, mSnapshot.ColumnOf('Merge'));
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(cWithout, '', '', mSnapshot, mCurrent));
  Assert.AreEqual('B', mSnapshot.Columns[0].Name);
  Assert.AreEqual('A', mSnapshot.Columns[1].Name);
  mNames := '';
  mCurrent := '';
end;

procedure TAtlasYouTrackBoardTests.AgilesAndCardsReadSwimlanes;
const
  cBoard = '[{"id":"108-9","name":"Team","orphansAtTheTop":true,"hideOrphansSwimlane":false,' +
    '"columnSettings":{"field":{"name":"Zustand"},"columns":[{"presentation":"Offen","ordinal":0,' +
    '"fieldValues":[{"name":"Offen"}]}]},"swimlaneSettings":{"enabled":true,"field":{"name":"assignee",' +
    '"presentation":"Zugewiesen an","customField":{"name":"Assignee"}},"values":[{"name":"marco"},{"name":"udo"}]}}]';
  cSprint = '{"id":"109-1","name":"S","issues":[{"idReadable":"ATL-1","summary":"Eins","customFields":[' +
    '{"name":"Zustand","value":{"name":"Offen"}},{"name":"Assignee","value":{"login":"marco","fullName":' +
    '"Baehring, Marco"}}]},{"idReadable":"ATL-2","summary":"Zwei","customFields":[{"name":"Zustand","value":' +
    '{"name":"Offen"}},{"name":"Assignee","value":null}]}]}';
  cOff = '[{"id":"108-9","name":"Team","columnSettings":{"field":{"name":"Zustand"},"columns":[]},' +
    '"swimlaneSettings":{"enabled":false,"field":{"name":"assignee"}}}]';
  cIssues = '[{"id":"108-9","name":"Team","columnSettings":{"field":{"name":"Zustand"},"columns":[]},' +
    '"swimlaneSettings":{"enabled":true}}]';
var
  mSnapshot: TAtlasBoardSnapshot;
  mCurrent: string;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(cBoard, '', '', mSnapshot, mCurrent));
  Assert.IsTrue(mSnapshot.Swimlanes.Active);
  // Name des Projektfeldes, Anzeige; "assignee" ist ohne Groß-/Kleinschreibung schon da.
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Swimlanes.Fields)));
  Assert.AreEqual('Assignee', mSnapshot.Swimlanes.Fields[0]);
  Assert.AreEqual('Zugewiesen an', mSnapshot.Swimlanes.Fields[1]);
  Assert.AreEqual('Zugewiesen an', mSnapshot.Swimlanes.Caption);
  Assert.AreEqual('udo', mSnapshot.Swimlanes.Values[1]);
  Assert.IsTrue(mSnapshot.Swimlanes.OrphansAtTop);
  Assert.IsFalse(mSnapshot.Swimlanes.HideOrphans);
  Assert.IsTrue(TAtlasYouTrackBoards.ParseSprint(cSprint, YouTrackTarget, mSnapshot));
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Cards)));
  Assert.AreEqual('Baehring, Marco', mSnapshot.Cards[0].Lane);
  Assert.AreEqual('marco', mSnapshot.Cards[0].LaneId);
  Assert.AreEqual('', mSnapshot.Cards[1].Lane);
  Assert.AreEqual('', mSnapshot.Cards[1].LaneId);
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(cOff, '', '', mSnapshot, mCurrent));
  Assert.IsFalse(mSnapshot.Swimlanes.Active, 'ausgeschaltet');
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(cIssues, '', '', mSnapshot, mCurrent));
  Assert.IsFalse(mSnapshot.Swimlanes.Active, 'nach Eltern-Issues');
  mCurrent := '';
end;

procedure TAtlasYouTrackBoardTests.SprintCardsFromFixture;
var
  mSnapshot: TAtlasBoardSnapshot;
  mCurrent: string;
  mSprints: TArray<TAtlasBoardSprint>;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasYouTrackBoards.ParseAgiles(TTestData.Fixture('YouTrack', 'agiles.json'), '', 'ATL', mSnapshot,
    mCurrent));
  Assert.IsTrue(TAtlasYouTrackBoards.ParseSprints(TTestData.Fixture('YouTrack', 'agile-sprints.json'), mSprints));
  Assert.AreEqual(Integer(2), Integer(Length(mSprints)));
  Assert.IsTrue(mSprints[0].Archived);
  Assert.IsTrue(mSprints[1].Start > 0);
  Assert.IsTrue(TAtlasYouTrackBoards.ParseSprint(TTestData.Fixture('YouTrack', 'agile-sprint.json'), YouTrackTarget,
    mSnapshot));
  Assert.AreEqual('Sprint 42', mSnapshot.Sprint.Name);
  Assert.AreEqual(Integer(3), Integer(Length(mSnapshot.Cards)));
  Assert.AreEqual('ATL-123', mSnapshot.Cards[0].Key);
  Assert.AreEqual('In Arbeit', mSnapshot.Cards[0].State);
  Assert.AreEqual(1, mSnapshot.CardColumn(0));
  Assert.AreEqual('marco', mSnapshot.Cards[0].Logins[0]);
  Assert.AreEqual('anna', mSnapshot.Cards[0].Author, 'Verfasser für die Rechte (#2437)');
  Assert.AreEqual('anna', mSnapshot.Cards[0].Issue.Author);
  Assert.AreEqual('MB', TAtlasBoardCards.Initials(mSnapshot.Cards[0].Assignee));
  Assert.AreEqual('#e30000', mSnapshot.Cards[0].PriorityColor);
  Assert.AreEqual('2/3', mSnapshot.Cards[0].Checklist.Text);
  Assert.IsTrue(mSnapshot.Cards[0].Locked, 'ATL-100 ist offen');
  Assert.AreEqual('https://firma.youtrack.cloud/issue/ATL-123', mSnapshot.Cards[0].Page);
  Assert.AreEqual(0, mSnapshot.CardColumn(1), 'Nachgefragt liegt in „Offen“');
  Assert.IsFalse(mSnapshot.Cards[1].Locked);
  Assert.IsFalse(mSnapshot.Cards[1].Checklist.Any);
  Assert.AreEqual(-1, mSnapshot.CardColumn(2), 'Verworfen hat keine Spalte');
  Assert.AreEqual(Integer(0), Integer(Length(mSnapshot.Cards[2].Logins)));
end;

procedure TAtlasYouTrackBoardTests.LoadBoardAsksAgilesSprintsSprintAndMe;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles?', '', 200, TTestData.Fixture('YouTrack', 'agiles.json'));
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles/108-2/sprints?', '', 200,
    TTestData.Fixture('YouTrack', 'agile-sprints.json'));
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles/108-2/sprints/109-42?', '', 200,
    TTestData.Fixture('YouTrack', 'agile-sprint.json'));
  mTransport.Answer('https://firma.youtrack.cloud/api/users/me', '', 200, TTestData.Fixture('YouTrack', 'users-me.json'));
  mBoards := TAtlasYouTrackBoards.Create;
  Assert.IsTrue(mBoards.LoadBoard(TAtlasBoardRequest.Create(YouTrackTarget, mKeep, '', '', 10000), mSnapshot, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(Integer(4), Integer(Length(mTransport.Calls)));
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Sprints)));
  Assert.AreEqual(Integer(3), Integer(Length(mSnapshot.Cards)));
  Assert.AreEqual('marco', mSnapshot.Me);
  Assert.AreEqual(Integer(1), Integer(Length(TAtlasTrackerBoard.Visible(mSnapshot, True, ''))));
  // Gewählter Sprint statt des aktuellen.
  mTransport.Calls := nil;
  mBoards.LoadBoard(TAtlasBoardRequest.Create(YouTrackTarget, mKeep, '108-2', '109-41', 10000), mSnapshot, mError);
  Assert.IsTrue(Pos('/sprints/109-41?', mTransport.Calls[2]) > 0);
end;

procedure TAtlasYouTrackBoardTests.LoadBoardWithoutBoardIsNotFound;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles?', '', 200, '[]');
  mBoards := TAtlasYouTrackBoards.Create;
  Assert.IsFalse(mBoards.LoadBoard(TAtlasBoardRequest.Create(YouTrackTarget, mKeep, '', '', 10000), mSnapshot, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError);
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles', '', 401, '');
  Assert.IsFalse(mBoards.LoadBoard(TAtlasBoardRequest.Create(YouTrackTarget, mKeep, '', '', 10000), mSnapshot, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
end;

function BoardSprint(const AId: string; AStart, AFinish: TDateTime; AArchived: Boolean): TAtlasBoardSprint;
begin
  Result := Default(TAtlasBoardSprint);
  Result.Id := AId;
  Result.Start := AStart;
  Result.Finish := AFinish;
  Result.Archived := AArchived;
end;

procedure TAtlasYouTrackBoardTests.DefaultSprintIsRunningOne;
var
  mSprints: TArray<TAtlasBoardSprint>;
  mNow: TDateTime;
begin
  mNow := EncodeDate(2026, 12, 3);
  mSprints := [BoardSprint('109-1', 0, 0, False), BoardSprint('109-2', EncodeDate(2026, 11, 1),
    EncodeDate(2026, 12, 1), False), BoardSprint('109-3', EncodeDate(2026, 12, 1), EncodeDate(2027, 1, 4), False)];
  Assert.AreEqual('109-3', TAtlasYouTrackBoards.DefaultSprint(mSprints, '109-1', mNow));
  Assert.AreEqual('109-3', TAtlasYouTrackBoards.DefaultSprint(mSprints, '', mNow));
  Assert.AreEqual('109-3', TAtlasYouTrackBoards.DefaultSprint(mSprints, '109-3', mNow));
  // Läuft keiner (zwischen zwei Sprints): currentSprint des Boards.
  Assert.AreEqual('109-1', TAtlasYouTrackBoards.DefaultSprint(mSprints, '109-1', EncodeDate(2027, 2, 1)));
  // Archiviert läuft nicht; zwei laufen gleichzeitig: currentSprint, wenn er dazugehört.
  mSprints[2].Archived := True;
  Assert.AreEqual('109-1', TAtlasYouTrackBoards.DefaultSprint(mSprints, '109-1', mNow));
  mSprints := mSprints + [BoardSprint('109-4', EncodeDate(2026, 11, 20), EncodeDate(2026, 12, 20), False),
    BoardSprint('109-5', EncodeDate(2026, 12, 2), 0, False)];
  Assert.AreEqual('109-5', TAtlasYouTrackBoards.DefaultSprint(mSprints, '109-5', mNow));
  Assert.AreEqual('109-4', TAtlasYouTrackBoards.DefaultSprint(mSprints, '109-2', mNow));
  Assert.AreEqual('', TAtlasYouTrackBoards.DefaultSprint(nil, '', mNow));
end;

/// <summary>Antwort von …/sprints mit ACount Sprints 109-1 … (ohne Zeitraum).</summary>
function ManySprints(ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := '[';
  for mIndex := 1 to ACount do
  begin
    if mIndex > 1 then
    begin
      Result := Result + ',';
    end;
    Result := Result + Format('{"id":"109-%d","name":"Sprint %d","archived":false}', [mIndex, mIndex]);
  end;
  Result := Result + ']';
end;

procedure TAtlasYouTrackBoardTests.SprintsKeepNewest;
var
  mSprints: TArray<TAtlasBoardSprint>;
begin
  Assert.IsTrue(TAtlasYouTrackBoards.ParseSprints(ManySprints(TAtlasBoardSnapshot.cMaxSprints + 7), mSprints));
  Assert.AreEqual(TAtlasBoardSnapshot.cMaxSprints, Integer(Length(mSprints)));
  Assert.AreEqual('109-8', mSprints[0].Id);
  Assert.AreEqual(Format('109-%d', [TAtlasBoardSnapshot.cMaxSprints + 7]), mSprints[High(mSprints)].Id);
  Assert.IsTrue(TAtlasYouTrackBoards.ParseSprints(ManySprints(3), mSprints));
  Assert.AreEqual(Integer(3), Integer(Length(mSprints)));
  Assert.IsTrue(Pos('&$top=' + IntToStr(TAtlasYouTrackBoards.cScanSprints),
    TAtlasYouTrackBoards.SprintsUrl(YouTrackTarget, '108-2')) > 0);
end;

/// <summary>Zeitpunkt AValue (UTC) als Millisekunden seit 1970 für YouTrack-Antworten.</summary>
function UnixMs(AValue: TDateTime): Int64;
begin
  Result := DateTimeToUnix(AValue, True) * 1000;
end;

procedure TAtlasYouTrackBoardTests.LoadBoardTakesRunningSprint;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
  mNow: TDateTime;
begin
  mNow := TTimeZone.Local.ToUniversalTime(Now);
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  // agiles.json: currentSprint des Atlas-Boards ist 109-42; hier ein alter Sprint ohne Zeitraum.
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles?', '', 200, TTestData.Fixture('YouTrack', 'agiles.json'));
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles/108-2/sprints?', '', 200,
    Format('[{"id":"109-42","name":"First sprint","start":null,"finish":null,"archived":false},' +
    '{"id":"109-50","name":"Dezember","start":%d,"finish":%d,"archived":false}]',
    [UnixMs(mNow - 2), UnixMs(mNow + 30)]));
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles/108-2/sprints/109-50?', '', 200,
    Format('{"id":"109-50","name":"Dezember","start":%d,"finish":%d,"archived":false,"issues":[]}',
    [UnixMs(mNow - 2), UnixMs(mNow + 30)]));
  mTransport.Answer('https://firma.youtrack.cloud/api/users/me', '', 200, TTestData.Fixture('YouTrack', 'users-me.json'));
  mBoards := TAtlasYouTrackBoards.Create;
  Assert.IsTrue(mBoards.LoadBoard(TAtlasBoardRequest.Create(YouTrackTarget, mKeep, '', '', 10000), mSnapshot, mError));
  Assert.IsTrue(Pos('/sprints/109-50?', mTransport.Calls[2]) > 0);
  Assert.AreEqual('109-50', mSnapshot.Sprint.Id);
  Assert.IsTrue(mSnapshot.Sprint.Start > 0);
  Assert.IsTrue(mSnapshot.Sprint.Finish > mSnapshot.Sprint.Start);
end;

procedure TAtlasYouTrackBoardTests.TrackerOffersBoards;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerBoards, mBoards));
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/agiles?', '', 200, '[]');
  Assert.IsFalse(mBoards.LoadBoard(TAtlasBoardRequest.Create(YouTrackTarget, mKeep, '', '', 10000), mSnapshot, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError, 'weitergeleitet an TAtlasYouTrackBoards');
end;

function YouTrackSnapshot: TAtlasBoardSnapshot;
var
  mCurrent: string;
begin
  Result := TAtlasBoardSnapshot.Empty;
  TAtlasYouTrackBoards.ParseAgiles(TTestData.Fixture('YouTrack', 'agiles.json'), '', 'ATL', Result, mCurrent);
  TAtlasYouTrackBoards.ParseSprint(TTestData.Fixture('YouTrack', 'agile-sprint.json'), YouTrackTarget, Result);
end;

procedure TAtlasYouTrackBoardTests.MoveSendsCommand;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/commands', '', 200, '{}');
  mSnapshot := YouTrackSnapshot;
  mBoards := TAtlasYouTrackBoards.Create;
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[0], 2, 'Bitte prüfen',
    15000), mSnapshot);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Calls)));
  Assert.AreEqual('POST', mTransport.Methods[0]);
  Assert.AreEqual('Zustand {Zur Prüfung}', JsonText(mTransport.Bodies[0], 'query'));
  Assert.AreEqual('Bitte prüfen', JsonText(mTransport.Bodies[0], 'comment'));
  Assert.IsTrue(Pos('ATL-123', mTransport.Bodies[0]) > 0);
  // Spalte mit mehreren Werten: der erste.
  mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[0], 0, '', 15000), mSnapshot);
  Assert.AreEqual('Zustand Offen', JsonText(mTransport.Bodies[1], 'query'));
  Assert.IsFalse(mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[0], 9, '', 15000),
    mSnapshot).Succeeded);
end;

procedure TAtlasYouTrackBoardTests.MoveWithoutRightsFailsWithReason;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/commands', '', 403,
    '{"error": "Forbidden", "error_description": "Keine Berechtigung für das Feld Zustand"}');
  mSnapshot := YouTrackSnapshot;
  mBoards := TAtlasYouTrackBoards.Create;
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[0], 2, '', 15000),
    mSnapshot);
  Assert.IsFalse(mResult.Succeeded);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.AreEqual(403, mResult.Status);
  Assert.IsTrue(Pos('Keine Berechtigung', mResult.Message) > 0);
end;

procedure TAtlasYouTrackBoardTests.SprintCardsReadWorkflow;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  Assert.IsTrue(Pos('possibleEvents(id,presentation)', TAtlasYouTrackBoards.cCardFields) > 0);
  mSnapshot := YouTrackSnapshot;
  Assert.IsFalse(mSnapshot.Cards[0].Workflow.StateMachine, 'ATL-123 ohne Zustandsmaschine');
  Assert.IsTrue(TAtlasBoardTransitions.Allowed(mSnapshot, 0, 3));
  Assert.IsTrue(mSnapshot.Cards[1].Workflow.StateMachine);
  Assert.AreEqual('82-11', mSnapshot.Cards[1].Workflow.FieldId);
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Cards[1].Workflow.Transitions)));
  Assert.AreEqual('start', mSnapshot.Cards[1].Workflow.Transitions[0].Id);
  Assert.AreEqual('In Arbeit', mSnapshot.Cards[1].Workflow.Transitions[0].Name);
  Assert.IsTrue(TAtlasBoardTransitions.Known(mSnapshot, 1));
  Assert.IsTrue(TAtlasBoardTransitions.Allowed(mSnapshot, 1, 1), 'In Arbeit');
  Assert.IsFalse(TAtlasBoardTransitions.Allowed(mSnapshot, 1, 2), 'Zur Prüfung');
  Assert.IsTrue(TAtlasBoardTransitions.Allowed(mSnapshot, 1, 3), 'Erledigt');
end;

procedure TAtlasYouTrackBoardTests.MoveFiresTransition;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/issues/ATL-124/comments', '', 200, '{}');
  mTransport.Answer('https://firma.youtrack.cloud/api/issues/ATL-124/fields/82-11', '', 200, '{}');
  mSnapshot := YouTrackSnapshot;
  mBoards := TAtlasYouTrackBoards.Create;
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[1], 1, 'Los', 15000),
    mSnapshot);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual(Integer(2), Integer(Length(mTransport.Calls)));
  Assert.IsTrue(Pos('/comments', mTransport.Calls[0]) > 0, 'Kommentar zuerst');
  Assert.AreEqual('POST', mTransport.Methods[1]);
  Assert.AreEqual('https://firma.youtrack.cloud/api/issues/ATL-124/fields/82-11?fields=id', mTransport.Calls[1]);
  Assert.IsTrue(Pos('"start"', mTransport.Bodies[1]) > 0);
  Assert.IsTrue(Pos('StateMachineIssueCustomField', mTransport.Bodies[1]) > 0);
  // Abgelehnt: Fehler mit dem Text von YouTrack, ohne Befehl hinterher.
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/issues/ATL-124/fields/82-11', '', 400,
    '{"error": "bad_request", "error_description": "No event found"}');
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[1], 3, '', 15000),
    mSnapshot);
  Assert.IsFalse(mResult.Succeeded);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mResult.Error);
  Assert.AreEqual('No event found', mResult.Message);
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Calls)));
end;

procedure TAtlasYouTrackBoardTests.MoveTriesNextValueOfColumn;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/commands', 'Zustand Offen', 400,
    '{"error_description": "Workflow: nicht erlaubt"}');
  mTransport.Answer('https://firma.youtrack.cloud/api/commands', 'Zustand Nachgefragt', 200, '{}');
  mSnapshot := YouTrackSnapshot;
  mBoards := TAtlasYouTrackBoards.Create;
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[0], 0, '', 15000),
    mSnapshot);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual(Integer(2), Integer(Length(mTransport.Calls)));
  Assert.AreEqual('Zustand Nachgefragt', JsonText(mTransport.Bodies[1], 'query'));
  // Beide abgelehnt: der letzte Grund.
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/commands', '', 400,
    '{"error_description": "Workflow: nicht erlaubt"}');
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[0], 0, '', 15000),
    mSnapshot);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mResult.Error);
  Assert.AreEqual('Workflow: nicht erlaubt', mResult.Message);
  Assert.AreEqual(Integer(2), Integer(Length(mTransport.Calls)));
  // Ohne Recht: kein zweiter Versuch.
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/commands', '', 403, '{}');
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(YouTrackTarget, mKeep, mSnapshot.Cards[0], 0, '', 15000),
    mSnapshot);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Calls)));
end;

procedure TAtlasYouTrackBoardTests.WorkflowUrlAndEventJson;
var
  mValue: TJSONValue;
  mJson: string;
begin
  Assert.AreEqual('https://firma.youtrack.cloud/api/issues/ATL-1/fields/82-11?fields=id',
    TAtlasYouTrackApi.FieldUrl(YouTrackTarget, 'ATL-1', '82-11'));
  Assert.AreEqual('', TAtlasYouTrackApi.FieldUrl(YouTrackTarget, 'ATL 1', '82-11'));
  Assert.AreEqual('', TAtlasYouTrackApi.FieldUrl(YouTrackTarget, 'ATL-1', '82/11'));
  Assert.AreEqual('', TAtlasYouTrackApi.FieldUrl(TAtlasTrackerTarget.Create('youtrack', '', 'ATL', ''),
    'ATL-1', '82-11'));
  mJson := TAtlasYouTrackBodies.EventJson('82-11', TAtlasTrackerTransition.Create('start', 'Beginnen'));
  Assert.AreEqual('82-11', JsonText(mJson, 'id'));
  Assert.AreEqual('StateMachineIssueCustomField', JsonText(mJson, '$type'));
  mValue := TJSONObject.ParseJSONValue(mJson);
  try
    Assert.IsTrue(mValue is TJSONObject);
    Assert.IsTrue(TJSONObject(mValue).Values['event'] is TJSONObject);
    Assert.AreEqual('start', TJSONObject(TJSONObject(mValue).Values['event']).Values['id'].Value);
    Assert.AreEqual('Beginnen', TJSONObject(TJSONObject(mValue).Values['event']).Values['presentation'].Value);
  finally
    mValue.Free;
  end;
end;

{ TAtlasGitHubBoardTests }

procedure TAtlasGitHubBoardTests.GraphQlUrlForGitHubAndEnterprise;
begin
  Assert.AreEqual('https://api.github.com/graphql', TAtlasGitHubGraphQl.Url(GitHubTarget));
  Assert.AreEqual('https://git.firma.de/api/graphql', TAtlasGitHubGraphQl.Url(
    TAtlasTrackerTarget.Create('github', 'https://git.firma.de', 'team/kasse', '')));
  Assert.IsTrue(Pos('"owner":"beispiel"', TAtlasGitHubGraphQl.Body('q', ['owner', 'beispiel'])) > 0);
end;

procedure TAtlasGitHubBoardTests.ProjectsOpenFirstWithViewer;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasGitHubBoards.ParseProjects(TTestData.Fixture('GitHub', 'projects-v2.json'), mSnapshot));
  Assert.AreEqual('xKnockOut', mSnapshot.Me);
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Boards)));
  Assert.AreEqual('PVT_atlas', mSnapshot.Boards[0].Id);
  Assert.AreEqual('Altes Board', mSnapshot.Boards[1].Name);
end;

procedure TAtlasGitHubBoardTests.ProjectCardsFromFixture;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasGitHubBoards.ParseProject(TTestData.Fixture('GitHub', 'project-v2.json'), GitHubTarget, '',
    EncodeDate(2026, 10, 28), mSnapshot));
  Assert.AreEqual<TAtlasBoardKind>(TAtlasBoardKind.Project, mSnapshot.Kind);
  Assert.AreEqual('Status', mSnapshot.Field);
  Assert.AreEqual('PVTSSF_status', mSnapshot.FieldId);
  Assert.AreEqual(Integer(4), Integer(Length(mSnapshot.Columns)));
  Assert.AreEqual('o3', mSnapshot.Columns[2].OptionId);
  Assert.IsTrue(mSnapshot.Columns[3].Resolved, 'Done');
  Assert.AreEqual(Integer(3), Integer(Length(mSnapshot.Sprints)));
  Assert.AreEqual('it2', mSnapshot.Sprint.Id);
  Assert.IsTrue(mSnapshot.Sprints[2].Archived);
  // Nur Issues der Iteration 2: #753 und das fremde #12; #700 gehört zu Iteration 1, der Entwurf fehlt.
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Cards)));
  Assert.AreEqual('#753', mSnapshot.Cards[0].Key);
  Assert.AreEqual('PVTI_1', mSnapshot.Cards[0].ItemId);
  Assert.AreEqual(1, mSnapshot.CardColumn(0));
  Assert.AreEqual('P0', mSnapshot.Cards[0].Priority);
  Assert.AreEqual('1/2', mSnapshot.Cards[0].Checklist.Text);
  Assert.AreEqual('MB', TAtlasBoardCards.Initials(mSnapshot.Cards[0].Assignee));
  Assert.AreEqual('beispiel/web#12', mSnapshot.Cards[1].Key);
  // Älterer Sprint gewählt.
  Assert.IsTrue(TAtlasGitHubBoards.ParseProject(TTestData.Fixture('GitHub', 'project-v2.json'), GitHubTarget, 'it1',
    EncodeDate(2026, 10, 28), mSnapshot));
  Assert.AreEqual(Integer(1), Integer(Length(mSnapshot.Cards)));
  Assert.AreEqual('#700', mSnapshot.Cards[0].Key);
  Assert.AreEqual(3, mSnapshot.CardColumn(0));
end;

procedure TAtlasGitHubBoardTests.MissingScopesAreUnauthorized;
var
  mMessage: string;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized,
    TAtlasGitHubGraphQl.Error(TTestData.Fixture('GitHub', 'graphql-scopes.json'), mMessage));
  Assert.IsTrue(Pos('read:project', mMessage) > 0);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None,
    TAtlasGitHubGraphQl.Error(TTestData.Fixture('GitHub', 'projects-v2.json'), mMessage));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasGitHubGraphQl.Error('{"errors":[{"message":"x"}]}', mMessage));
end;

procedure TAtlasGitHubBoardTests.LoadBoardWithProject;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://api.github.com/graphql', 'projectsV2', 200, TTestData.Fixture('GitHub', 'projects-v2.json'));
  mTransport.Answer('https://api.github.com/graphql', 'PVT_atlas', 200, TTestData.Fixture('GitHub', 'project-v2.json'));
  mBoards := TAtlasGitHubBoards.Create;
  // Sprint ausdrücklich (it2 trägt die Karten): Ohne Angabe gilt der Sprint von heute, und die Iterationen der
  // Fixture enden (sonst wäre nach ihrem Ende it3 ohne Karten der aktuelle).
  Assert.IsTrue(mBoards.LoadBoard(TAtlasBoardRequest.Create(GitHubTarget, mKeep, '', 'it2', 10000), mSnapshot,
    mError));
  Assert.AreEqual(Integer(2), Integer(Length(mTransport.Calls)));
  Assert.IsTrue(Pos('"name":"atlas"', mTransport.Bodies[0]) > 0, mTransport.Bodies[0]);
  Assert.AreEqual('PVT_atlas', mSnapshot.Board.Id);
  Assert.AreEqual('xKnockOut', mSnapshot.Me);
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Boards)));
  Assert.IsTrue(Length(mSnapshot.Cards) > 0);
end;

procedure TAtlasGitHubBoardTests.LoadBoardWithoutProjectUsesIssues;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://api.github.com/graphql', '', 200, TTestData.Fixture('GitHub', 'projects-v2-empty.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues?state=open', '', 200,
    TTestData.Fixture('GitHub', 'repo-issues-open.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues?state=closed', '', 200,
    TTestData.Fixture('GitHub', 'repo-issues-closed.json'));
  mBoards := TAtlasGitHubBoards.Create;
  Assert.IsTrue(mBoards.LoadBoard(TAtlasBoardRequest.Create(GitHubTarget, mKeep, '', '', 10000), mSnapshot, mError));
  Assert.AreEqual<TAtlasBoardKind>(TAtlasBoardKind.Repository, mSnapshot.Kind);
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Columns)));
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Cards)), 'ohne Pull Request');
  Assert.AreEqual(0, mSnapshot.CardColumn(0));
  Assert.AreEqual(1, mSnapshot.CardColumn(1));
  Assert.AreEqual('xKnockOut', mSnapshot.Me, 'aus viewer, ohne /user');
  Assert.AreEqual('xKnockOut', mSnapshot.Cards[0].Logins[0]);
  Assert.IsFalse(mSnapshot.ProjectsDenied, 'Projekte gelesen, nur keines da');
  Assert.AreEqual('anna', mSnapshot.Cards[0].Author, 'Verfasser für die Rechte (#2437)');
end;

procedure TAtlasGitHubBoardTests.TrackerOffersBoards;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerBoards, mBoards));
  Assert.IsFalse(Supports(mProvider, IAtlasTrackerWorkDays), 'Arbeitstage nur bei YouTrack');
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://api.github.com/graphql', '', 200, TTestData.Fixture('GitHub', 'projects-v2-empty.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues?state=open', '', 200,
    TTestData.Fixture('GitHub', 'repo-issues-open.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues?state=closed', '', 200,
    TTestData.Fixture('GitHub', 'repo-issues-closed.json'));
  Assert.IsTrue(mBoards.LoadBoard(TAtlasBoardRequest.Create(GitHubTarget, mKeep, '', '', 10000), mSnapshot, mError));
  Assert.AreEqual<TAtlasBoardKind>(TAtlasBoardKind.Repository, mSnapshot.Kind, 'weitergeleitet an TAtlasGitHubBoards');
end;

procedure TAtlasGitHubBoardTests.LoadBoardWithoutProjectScopeFallsBack;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
  mJson: string;
begin
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://api.github.com/graphql', '', 200, TTestData.Fixture('GitHub', 'graphql-scopes.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues?state=open', '', 200,
    TTestData.Fixture('GitHub', 'repo-issues-open.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues?state=closed', '', 200,
    TTestData.Fixture('GitHub', 'repo-issues-closed.json'));
  mBoards := TAtlasGitHubBoards.Create;
  Assert.IsTrue(mBoards.LoadBoard(TAtlasBoardRequest.Create(GitHubTarget, mKeep, '', '', 10000), mSnapshot, mError));
  Assert.AreEqual<TAtlasBoardKind>(TAtlasBoardKind.Repository, mSnapshot.Kind);
  Assert.IsTrue(mSnapshot.ProjectsDenied);
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Cards)));
  // Nicht im Zwischenspeicher.
  // Erst schreiben, dann lesen: FPC leert den out-Parameter vor dem Auswerten der übrigen Argumente.
  mJson := TAtlasTrackerBoard.ToJson(mSnapshot);
  Assert.IsTrue(TAtlasTrackerBoard.FromJson(mJson, mSnapshot));
  Assert.IsFalse(mSnapshot.ProjectsDenied);
end;

procedure TAtlasGitHubBoardTests.MoveInProjectSetsOption;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mResult: TAtlasTrackerWriteResult;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  TAtlasGitHubBoards.ParseProject(TTestData.Fixture('GitHub', 'project-v2.json'), GitHubTarget, '',
    EncodeDate(2026, 10, 28),
    mSnapshot);
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://api.github.com/graphql', 'updateProjectV2ItemFieldValue', 200,
    '{"data":{"updateProjectV2ItemFieldValue":{"projectV2Item":{"id":"PVTI_1"}}}}');
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753/comments', '', 201, '{}');
  mBoards := TAtlasGitHubBoards.Create;
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(GitHubTarget, mKeep, mSnapshot.Cards[0], 2, 'Zur Prüfung',
    15000), mSnapshot);
  Assert.IsTrue(mResult.Succeeded, mResult.Message);
  Assert.AreEqual(Integer(2), Integer(Length(mTransport.Calls)));
  Assert.IsTrue(Pos('/comments', mTransport.Calls[0]) > 0, 'Kommentar zuerst');
  Assert.IsTrue(Pos('"option":"o3"', mTransport.Bodies[1]) > 0, mTransport.Bodies[1]);
  Assert.IsTrue(Pos('"item":"PVTI_1"', mTransport.Bodies[1]) > 0);
  // Fehler kommt als "errors" mit Status 200.
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://api.github.com/graphql', '', 200, TTestData.Fixture('GitHub', 'graphql-scopes.json'));
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(GitHubTarget, mKeep, mSnapshot.Cards[0], 2, '', 15000), mSnapshot);
  Assert.IsFalse(mResult.Succeeded);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.IsTrue(Pos('read:project', mResult.Message) > 0);
end;

procedure TAtlasGitHubBoardTests.FailedMoveTellsWrittenComment;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mResult: TAtlasTrackerWriteResult;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  mSnapshot.Kind := TAtlasBoardKind.Repository;
  mSnapshot.Columns := [TAtlasBoardColumn.Create('open', TArray<string>.Create('open'), '', False),
    TAtlasBoardColumn.Create('closed', TArray<string>.Create('closed'), '', True)];
  mSnapshot.Cards := [Card('#753', 'open', nil)];
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753/comments', '', 201, '{}');
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753', '', 403, '{"message": "Forbidden"}');
  mBoards := TAtlasGitHubBoards.Create;
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(GitHubTarget, mKeep, mSnapshot.Cards[0], 1, 'Fertig', 15000),
    mSnapshot);
  Assert.AreEqual(403, mResult.Status);
  Assert.IsTrue(mResult.CommentWritten);
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(GitHubTarget, mKeep, mSnapshot.Cards[0], 1, '', 15000), mSnapshot);
  Assert.IsFalse(mResult.Succeeded);
  Assert.IsFalse(mResult.CommentWritten, 'ohne Kommentar');
  // Eine Karte aus einem anderen Repository bekommt keinen Kommentar.
  mSnapshot.Cards[0].Key := 'andere/lib#7';
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(GitHubTarget, mKeep, mSnapshot.Cards[0], 1, 'Fertig', 15000),
    mSnapshot);
  Assert.IsFalse(mResult.Succeeded);
  Assert.IsFalse(mResult.CommentWritten, 'anderes Repository');
end;

procedure TAtlasGitHubBoardTests.MoveWithoutProjectClosesIssue;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mResult: TAtlasTrackerWriteResult;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  mSnapshot.Kind := TAtlasBoardKind.Repository;
  mSnapshot.Columns := [TAtlasBoardColumn.Create('open', TArray<string>.Create('open'), '', False),
    TAtlasBoardColumn.Create('closed', TArray<string>.Create('closed'), '', True)];
  mSnapshot.Cards := [Card('#753', 'open', nil)];
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753/comments', '', 403,
    '{"message": "Must have admin rights"}');
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753', '', 200, '{}');
  mBoards := TAtlasGitHubBoards.Create;
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(GitHubTarget, mKeep, mSnapshot.Cards[0], 1, 'Fertig', 15000),
    mSnapshot);
  Assert.IsFalse(mResult.Succeeded, 'Kommentar abgelehnt: nichts geändert');
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Calls)));
  mResult := mBoards.MoveCard(TAtlasBoardMove.Create(GitHubTarget, mKeep, mSnapshot.Cards[0], 1, '', 15000), mSnapshot);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual('PATCH', mTransport.Methods[1]);
  Assert.AreEqual('{"state":"closed"}', mTransport.Bodies[1]);
end;


procedure TAtlasYouTrackBoardTests.SprintPointsResolvedAndPage;
var
  mSnapshot: TAtlasBoardSnapshot;
  mJson: string;
begin
  mSnapshot := YouTrackSnapshot;
  Assert.AreEqual('Story Points', mSnapshot.PointsField);
  Assert.IsTrue(mSnapshot.Cards[0].HasPoints);
  Assert.AreEqual(Double(3), mSnapshot.Cards[0].Points, 0.001);
  // Zeitraum: 90 Minuten sind 1,5 Stunden.
  Assert.IsTrue(mSnapshot.Cards[1].HasPoints);
  Assert.AreEqual(Double(1.5), mSnapshot.Cards[1].Points, 0.001);
  Assert.IsFalse(mSnapshot.Cards[2].HasPoints, 'ohne Schätzung');
  Assert.AreEqual(Double(0), Double(mSnapshot.Cards[0].ResolvedAt), 1E-6, 'offen');
  Assert.AreEqual(Double(UnixToDateTime(1761600000, True)), Double(mSnapshot.Cards[2].ResolvedAt), 1 / SecsPerDay);
  Assert.AreEqual('https://firma.youtrack.cloud/agiles/108-2/109-42',
    TAtlasYouTrackBoards.BoardPage(YouTrackTarget, '108-2', '109-42'));
  Assert.AreEqual('https://firma.youtrack.cloud/agiles/108-2/current',
    TAtlasYouTrackBoards.BoardPage(YouTrackTarget, '108-2', ''));
  Assert.AreEqual('', TAtlasYouTrackBoards.BoardPage(YouTrackTarget, '../x', ''), 'nur gültige Kennungen');
  // Zwischenspeicher behält Schätzung, Zeitpunkt und Seite.
  mSnapshot.Page := 'https://firma.youtrack.cloud/agiles/108-2/current';
  // Erst schreiben, dann lesen: FPC leert den out-Parameter vor dem Auswerten der übrigen Argumente.
  mJson := TAtlasTrackerBoard.ToJson(mSnapshot);
  Assert.IsTrue(TAtlasTrackerBoard.FromJson(mJson, mSnapshot));
  Assert.AreEqual('Story Points', mSnapshot.PointsField);
  Assert.AreEqual('https://firma.youtrack.cloud/agiles/108-2/current', mSnapshot.Page);
  Assert.AreEqual(Double(1.5), mSnapshot.Cards[1].Points, 0.001);
  Assert.IsFalse(mSnapshot.Cards[2].HasPoints);
  Assert.AreEqual(Double(UnixToDateTime(1761600000, True)), Double(mSnapshot.Cards[2].ResolvedAt), 1 / SecsPerDay);
end;

procedure TAtlasYouTrackBoardTests.WorkDaysFromSettings;
var
  mTransport: TFakeBoardTransport;
  mKeep: IAtlasCiTransport;
  mDays: TArray<Integer>;
  mWork: IAtlasTrackerWorkDays;
begin
  Assert.IsTrue(TAtlasYouTrackBoards.ParseWorkDays(TTestData.Fixture('YouTrack', 'workdays.json'), mDays));
  Assert.AreEqual(Integer(6), Integer(Length(mDays)));
  Assert.AreEqual(6, mDays[5]);
  Assert.IsFalse(TAtlasYouTrackBoards.ParseWorkDays('{"workDays": [0, 9]}', mDays), 'nur 1 bis 7');
  Assert.IsFalse(TAtlasYouTrackBoards.ParseWorkDays('kaputt', mDays));
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud' + TAtlasYouTrackBoards.cWorkDaysPath, '', 200,
    TTestData.Fixture('YouTrack', 'workdays.json'));
  // Über den Anbieter, wie die Sprint-Kachel fragt (weitergeleitet an TAtlasYouTrackBoards).
  mWork := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(mWork.WorkDays(YouTrackTarget, mKeep, 5000, mDays));
  Assert.AreEqual(Integer(6), Integer(Length(mDays)));
  // Ohne Administratorrecht (403): keine Arbeitstage, der Aufrufer bleibt bei Montag bis Freitag.
  mTransport := TFakeBoardTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://firma.youtrack.cloud/api/admin', '', 403, '');
  Assert.IsFalse(mWork.WorkDays(YouTrackTarget, mKeep, 5000, mDays));
  mDays := nil;
end;

procedure TAtlasYouTrackBoardTests.SprintUrlTakesFields;
const
  cSprint = 'https://firma.youtrack.cloud/api/agiles/108-2/sprints/109-42?fields=';
begin
  Assert.AreEqual(cSprint + 'id%2Creport%28id%29', TAtlasYouTrackBoards.SprintUrl(YouTrackTarget, '108-2', '109-42',
    'id,report(id)'));
  Assert.AreEqual('', TAtlasYouTrackBoards.SprintUrl(YouTrackTarget, '108-2', '../x', 'id'), 'nur gültige Kennungen');
  Assert.StartsWith(cSprint + 'id%2Cname%2Cstart%2Cfinish%2Carchived%2Cissues%28',
    TAtlasYouTrackBoards.SprintUrl(YouTrackTarget, '108-2', '109-42'));
end;

procedure TAtlasGitHubBoardTests.ProjectPointsAndClosedAt;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasGitHubBoards.ParseProject(TTestData.Fixture('GitHub', 'project-v2.json'), GitHubTarget, '',
    EncodeDate(2026, 10, 28), mSnapshot));
  Assert.AreEqual('Estimate', mSnapshot.PointsField, 'Zahlenfeld mit Schätzungsnamen');
  Assert.AreEqual('https://github.com/users/beispiel/projects/3', mSnapshot.Page);
  Assert.IsTrue(mSnapshot.Cards[0].HasPoints);
  Assert.AreEqual(Double(3), mSnapshot.Cards[0].Points, 0.001);
  Assert.IsFalse(mSnapshot.Cards[1].HasPoints);
  Assert.AreEqual(Double(0), Double(mSnapshot.Cards[0].ResolvedAt), 1E-6);
  Assert.IsTrue(TAtlasGitHubBoards.ParseProject(TTestData.Fixture('GitHub', 'project-v2.json'), GitHubTarget, 'it1',
    EncodeDate(2026, 10, 28), mSnapshot));
  Assert.AreEqual(Double(EncodeDateTime(2026, 10, 20, 10, 0, 0, 0)), Double(mSnapshot.Cards[0].ResolvedAt),
    1 / SecsPerDay);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerBoardTests);
  TDUnitX.RegisterTestFixture(TAtlasYouTrackBoardTests);
  TDUnitX.RegisterTestFixture(TAtlasGitHubBoardTests);

end.
