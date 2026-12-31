/// <summary>Tests für Lesen, Werte und Schreiben der Felder eines YouTrack-Issues (#2434) gegen einen Fake-Transport.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackFields.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Adressen, Blatt, Wertelisten, Inhalte je Feldart und Schreibwege.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackFieldsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zwei Abfragen: Issue mit Feldern, danach seine Sprints.</summary>
    [Test]
    procedure ReadAsksIssueThenSprints;
    /// <summary>Scheitern die Sprints, sagt die Zeile der Boards, warum; alle anderen Felder sind da.</summary>
    [TestCase('Kein Recht', '403~{"error":"Forbidden","error_description":"Kein Leserecht"}~Kein Leserecht', '~')]
    [TestCase('Keine Liste', '200~{}~Unerwartete Antwort des Trackers.', '~')]
    procedure ReadWithoutSprints(AStatus: Integer; const AAnswer, AProblem: string);
    /// <summary>Eine Ablehnung trägt Status und Meldung von YouTrack; ungültige Antwort und Kennung.</summary>
    [Test]
    procedure ReadFailures;
    /// <summary>Werte und Personen kommen aus der Werteliste des Projektfelds.</summary>
    [Test]
    procedure ChoicesOfProjectField;
    /// <summary>Blatt und Werteliste fragen nach dem Bild der Personen; es gilt der Server des Aufrufs.</summary>
    [Test]
    procedure AsksForPictures;
    /// <summary>Boards, Projekte und Gruppen haben eigene Adressen.</summary>
    [Test]
    procedure ChoicesOfBoardsProjectsGroups;
    /// <summary>Boards kommen seitenweise, bis eine Seite nicht mehr voll ist.</summary>
    [Test]
    procedure BoardsBeyondTheFirstPage;
    /// <summary>Bricht das Blättern ab oder hört es an der Obergrenze auf, bleiben die gelesenen Boards wählbar, und
    /// das
    /// Ergebnis sagt, dass welche fehlen. Scheitert schon die erste Seite, gibt es keine.</summary>
    [Test]
    procedure IncompleteBoardsAreNamed;
    /// <summary>Felder ohne Werteliste fragen nicht; ohne Projektfeld fehlt die Adresse.</summary>
    [Test]
    procedure ChoicesWithoutRequest;
    /// <summary>Ablehnung der Werteliste mit Meldung.</summary>
    [Test]
    procedure ChoicesRejected;
    /// <summary>Inhalt je einfacher Feldart; leer heißt null.</summary>
    [TestCase('Text', '5|SimpleIssueCustomField|Neu "1"|"Neu \"1\""', '|')]
    [TestCase('TextEmpty', '5|SimpleIssueCustomField||null', '|')]
    [TestCase('Long', '6|TextIssueCustomField|Neu|{"text":"Neu"}', '|')]
    [TestCase('LongEmpty', '6|TextIssueCustomField||null', '|')]
    [TestCase('Whole', '7|SimpleIssueCustomField|13|13', '|')]
    [TestCase('Decimal', '8|SimpleIssueCustomField|2.5|2.5', '|')]
    [TestCase('Date', '9|DateIssueCustomField|1767268800000|1767268800000', '|')]
    [TestCase('DateTime', '10|SimpleIssueCustomField|1767225660000|1767225660000', '|')]
    [TestCase('Minutes', '11|PeriodIssueCustomField|150|{"minutes":150}', '|')]
    [TestCase('Weeks', '11|PeriodIssueCustomField|1w 2d|{"presentation":"1w 2d"}', '|')]
    [TestCase('PeriodEmpty', '11|PeriodIssueCustomField||null', '|')]
    procedure BodyOfSimpleField(AKind: Integer; const ATypeName, ARaw, AValue: string);
    /// <summary>Einzelwert, Person und Leeren.</summary>
    [Test]
    procedure BodyOfSingleValues;
    /// <summary>Mehrere Werte vollständig als Liste; leer = leere Liste.</summary>
    [Test]
    procedure BodyOfMultipleValues;
    /// <summary>Unlesbare Zahl oder unbekannte Art: nichts geht hinaus.</summary>
    [Test]
    procedure UnfitValueSendsNothing;
    /// <summary>Schreiben über das Issue; die Kennung bleibt.</summary>
    [Test]
    procedure WritePostsToIssue;
    /// <summary>Ein Kommentar geht vorher hinaus.</summary>
    [Test]
    procedure CommentGoesFirst;
    /// <summary>Scheitert der Kommentar, bleibt das Feld.</summary>
    [Test]
    procedure FailedCommentKeepsField;
    /// <summary>Wert oder Übergang abgelehnt, nachdem der Kommentar schon am Issue steht: Das Ergebnis sagt es. Ohne
    /// Kommentar und bei Boards (ein Befehl für beides) nicht.</summary>
    [Test]
    procedure WrittenCommentIsReported;
    /// <summary>#2436: Ein Kommentar für eine Gruppe geht einzeln mit ihr hinaus, auch bei Boards und Übergängen;
    /// steht er schon, sagt es das Ergebnis.</summary>
    [Test]
    procedure LimitedCommentCarriesItsGroup;
    /// <summary>Ablehnung einer Regel: 400 mit ihrer Meldung.</summary>
    [Test]
    procedure RejectionCarriesMessage;
    /// <summary>Zustandsmaschine: Kommentar, dann das Ereignis am Feld; ohne Ereignis nichts.</summary>
    [Test]
    procedure StateMachineFiresEvent;
    /// <summary>Boards: entfernte und neue Sprints in einem Befehl samt Kommentar.</summary>
    [Test]
    procedure BoardsGoAsOneCommand;
    /// <summary>Unveränderte Boards senden nichts.</summary>
    [Test]
    procedure SameBoardsSendNothing;
    /// <summary>Projektwechsel liefert die neue Kennung.</summary>
    [Test]
    procedure ProjectChangesKey;
    /// <summary>Ohne schreibenden Transport oder gültige Kennung: nicht eingerichtet.</summary>
    [Test]
    procedure WriteNeedsSendAndKey;
    /// <summary>Der Anbieter bietet Felder, Verlauf und Anhänge an, von jeder Fähigkeit aus.</summary>
    [Test]
    procedure ProviderOffersFields;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackFields,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

const
  /// <summary>Server von YouTrackTarget.</summary>
  cServer = 'https://beispiel.youtrack.cloud';
  /// <summary>Issue der Tests.</summary>
  cIssue = cServer + '/api/issues/ATL-7';
  /// <summary>Adresse, an die Feldwerte gehen.</summary>
  cWriteUrl = cIssue + '?fields=idReadable';
  /// <summary>Antwort auf ein gelungenes Schreiben.</summary>
  cWritten = '{"idReadable":"ATL-7","$type":"Issue"}';
  /// <summary>Zeitgrenze der Aufrufe.</summary>
  cTimeoutMs = 5000;

/// <summary>Aufruf über ATransport beim Projekt ATL.</summary>
function CallOf(const ATransport: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(YouTrackTarget, ATransport, cTimeoutMs);
end;

/// <summary>Feld 82-1 der Art AKind mit $type ATypeName.</summary>
function FieldOf(AKind: TAtlasIssueFieldType; const ATypeName: string): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := '82-1';
  Result.ProjectFieldId := '92-1';
  Result.Name := 'Feld';
  Result.TypeName := ATypeName;
  Result.Kind := AKind;
  Result.CanBeEmpty := True;
end;

/// <summary>Änderung an AField auf AValues.</summary>
function ChangeOf(const AField: TAtlasIssueField;
  const AValues: TArray<TAtlasIssueFieldValue>): TAtlasIssueFieldChange;
begin
  Result := Default(TAtlasIssueFieldChange);
  Result.Field := AField;
  Result.Values := AValues;
end;

/// <summary>Einzelwert „Hoch“ an einem Aufzählungsfeld.</summary>
function HighPriority: TAtlasIssueFieldChange;
begin
  Result := ChangeOf(FieldOf(TAtlasIssueFieldType.Choice, 'SingleEnumIssueCustomField'),
    [TAtlasIssueFieldValue.Create('67-3', 'Hoch')]);
end;

/// <summary>Inhalt zu AChange; '' = passt nicht.</summary>
function BodyOf(const AChange: TAtlasIssueFieldChange): string;
begin
  if not TAtlasYouTrackFields.ChangeJson(AChange, Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Erwarteter Inhalt für das Feld 82-1 mit $type ATypeName und dem JSON-Wert AValue.</summary>
function ExpectedBody(const ATypeName, AValue: string): string;
begin
  Result := Format('{"customFields":[{"id":"82-1","name":"Feld","$type":"%s","value":%s}]}', [ATypeName, AValue]);
end;

/// <summary>Sprint AId mit Namen AName am Board ABoard ('' = Board ohne Sprints).</summary>
function SprintOf(const AId, AName, ABoard: string): TAtlasIssueFieldValue;
begin
  Result := TAtlasIssueFieldValue.Create(AId, AName);
  Result.Group := ABoard;
end;

/// <summary>Zeile „Boards“ mit AValues.</summary>
function BoardsField(const AValues: TArray<TAtlasIssueFieldValue>): TAtlasIssueField;
begin
  Result := FieldOf(TAtlasIssueFieldType.Board, '');
  Result.Id := TAtlasIssueFieldIds.cBoards;
  Result.Multi := True;
  Result.Values := AValues;
end;

/// <summary>Namen der Werte mit Semikolon.</summary>
function NamesOf(const AValues: TArray<TAtlasIssueFieldValue>): string;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := '';
  for mValue in AValues do
  begin
    Result := Result + mValue.Name + ';';
  end;
end;

{ TAtlasYouTrackFieldsTests }

procedure TAtlasYouTrackFieldsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasYouTrackFieldsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasYouTrackFieldsTests.ReadAsksIssueThenSprints;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cIssue + '?fields=', 200, Fixture('YouTrack', 'issue-fields.json'));
  mTransport.Answer('GET', cIssue + '/sprints?fields=', 200, Fixture('YouTrack', 'issue-sprints.json'));
  Assert.IsTrue(TAtlasYouTrackFields.Read(CallOf(mKeep), ' ATL-7 ', mSheet).Succeeded);
  Assert.AreEqual('ATL-7', mSheet.Key);
  Assert.IsTrue(mSheet.Find(TAtlasIssueFieldIds.cBoards, mField));
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
  Assert.IsTrue(mTransport.Calls[0].Contains('possibleEvents%28id%2Cpresentation%29'), mTransport.Calls[0]);
  Assert.IsTrue(mTransport.Calls[1].Contains('/sprints?fields=id%2Cname%2Cagile%28'), mTransport.Calls[1]);
end;

procedure TAtlasYouTrackFieldsTests.ReadWithoutSprints(AStatus: Integer; const AAnswer, AProblem: string);
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cIssue + '?fields=', 200, Fixture('YouTrack', 'issue-fields.json'));
  mTransport.Answer('GET', cIssue + '/sprints?fields=', AStatus, AAnswer);
  Assert.IsTrue(TAtlasYouTrackFields.Read(CallOf(mKeep), 'ATL-7', mSheet).Succeeded);
  Assert.IsTrue(mSheet.Find(TAtlasIssueFieldIds.cBoards, mField));
  Assert.AreEqual(AProblem, mField.Problem);
  Assert.AreEqual(TAtlasIssueFieldIds.cProject, mSheet.Fields[High(mSheet.Fields)].Id, 'die Reihenfolge bleibt');
  Assert.IsTrue(mSheet.Find('82-1', mField));
  Assert.AreEqual('', mField.Problem);
end;

/// <summary>Seite mit ACount Boards des Projekts 0-1 ohne Sprints; sie heißen AName mit laufender Nummer.</summary>
function BoardPage(const AName: string; ACount: Integer): string;
const
  cBoard = '{"id":"%0:s%1:d","name":"%0:s%1:d","projects":[{"id":"0-1"}],"sprintsSettings":{"disableSprints":true},' +
    '"sprints":[{"id":"s%0:s%1:d","name":"Erster","archived":false}]}';
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to ACount do
  begin
    if mIndex > 1 then
    begin
      Result := Result + ',';
    end;
    Result := Result + Format(cBoard, [AName, mIndex]);
  end;
  Result := '[' + Result + ']';
end;

procedure TAtlasYouTrackFieldsTests.BoardsBeyondTheFirstPage;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mValues: TArray<TAtlasIssueFieldValue>;
  mUrl: string;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mSheet := Default(TAtlasIssueFieldSheet);
  mSheet.ProjectId := '0-1';
  mUrl := TAtlasYouTrackFields.ChoicesUrl(YouTrackTarget, mSheet, FieldOf(TAtlasIssueFieldType.Board, ''));
  mTransport.Answer('GET', mUrl + '&$skip=50', 200, BoardPage('B', 2));
  mTransport.Answer('GET', mUrl, 200, BoardPage('A', 50));
  mResult := TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.Board, ''), mValues);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual('', mResult.Message);
  Assert.AreEqual(52, Integer(Length(mValues)));
  Assert.AreEqual('B2', mValues[51].Name);
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasYouTrackFieldsTests.IncompleteBoardsAreNamed;
const
  cCut = 'Die Liste ist unvollständig: Nicht alle Boards sind geladen.';
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
  mValues: TArray<TAtlasIssueFieldValue>;
  mUrl: string;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mSheet := Default(TAtlasIssueFieldSheet);
  mSheet.ProjectId := '0-1';
  mField := FieldOf(TAtlasIssueFieldType.Board, '');
  mUrl := TAtlasYouTrackFields.ChoicesUrl(YouTrackTarget, mSheet, mField);
  mTransport.Answer('GET', mUrl + '&$skip=50', 500, '');
  mTransport.Answer('GET', mUrl, 200, BoardPage('A', 50));
  mResult := TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, mField, mValues);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual(cCut, mResult.Message);
  Assert.AreEqual(50, Integer(Length(mValues)));

  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', mUrl, 200, BoardPage('A', 50));
  mResult := TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, mField, mValues);
  Assert.AreEqual(cCut, mResult.Message);
  Assert.AreEqual(TAtlasYouTrackFields.cMaxBoardPages, Integer(Length(mTransport.Calls)));

  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', mUrl, 500, '');
  mResult := TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, mField, mValues);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Server, mResult.Error);
  Assert.AreEqual(0, Integer(Length(mValues)));
end;

procedure TAtlasYouTrackFieldsTests.ReadFailures;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cIssue + '?fields=', 403, '{"error":"Forbidden","error_description":"Kein Leserecht"}');
  mResult := TAtlasYouTrackFields.Read(CallOf(mKeep), 'ATL-7', mSheet);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.AreEqual('403 Kein Leserecht', IntToStr(mResult.Status) + ' ' + mResult.Message);
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)), 'ohne Issue keine Sprints');
  mTransport.Answer('GET', cServer + '/api/issues/ATL-8?fields=', 200, '[]');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasYouTrackFields.Read(CallOf(mKeep), 'ATL-8', mSheet).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasYouTrackFields.Read(CallOf(mKeep), 'ATL 7/x', mSheet).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasYouTrackFields.Read(CallOf(nil), 'ATL-7', mSheet).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout,
    TAtlasYouTrackFields.Read(TAtlasTrackerCall.Create(YouTrackTarget, mKeep, 0), 'ATL-7', mSheet).Error);
end;

procedure TAtlasYouTrackFieldsTests.ChoicesOfProjectField;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mSheet := Default(TAtlasIssueFieldSheet);
  mSheet.ProjectId := '0-1';
  mTransport.Answer('GET', cServer + '/api/admin/projects/0-1/customFields/92-1?fields=bundle%28values', 200,
    Fixture('YouTrack', 'field-values.json'));
  Assert.IsTrue(TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.Choice, ''),
    mValues).Succeeded);
  Assert.AreEqual('Kritisch;Normal;Gering;', NamesOf(mValues));
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cServer + '/api/admin/projects/0-1/customFields/92-1?', 200,
    Fixture('YouTrack', 'field-users.json'));
  Assert.IsTrue(TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.User, ''),
    mValues).Succeeded);
  Assert.AreEqual('Anna Muster;ben;', NamesOf(mValues));
end;

procedure TAtlasYouTrackFieldsTests.AsksForPictures;
const
  cPicture = cServer + '/hub/api/rest/avatar/7a?s=48';
  cAsked = 'login%2CfullName%2CavatarUrl%2C';
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cIssue + '?fields=', 200, Fixture('YouTrack', 'issue-fields.json'));
  mTransport.Answer('GET', cServer + '/api/admin/projects/0-1/customFields/92-5?', 200,
    Fixture('YouTrack', 'field-users.json'));
  Assert.IsTrue(TAtlasYouTrackFields.Read(CallOf(mKeep), 'ATL-7', mSheet).Succeeded);
  Assert.IsTrue(mTransport.Calls[0].Contains(cAsked), mTransport.Calls[0]);
  Assert.IsTrue(mSheet.Find('82-5', mField));
  Assert.AreEqual(cPicture, mField.Values[0].Avatar);
  Assert.IsTrue(TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, mField, mValues).Succeeded);
  Assert.IsTrue(mTransport.Calls[High(mTransport.Calls)].Contains(cAsked + 'banned'), 'Werteliste');
  Assert.AreEqual(cPicture, mValues[0].Avatar);
end;

procedure TAtlasYouTrackFieldsTests.ChoicesOfBoardsProjectsGroups;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mSheet := Default(TAtlasIssueFieldSheet);
  mSheet.ProjectId := '0-1';
  mTransport.Answer('GET', cServer + '/api/agiles?fields=', 200, Fixture('YouTrack', 'agiles-of-project.json'));
  mTransport.Answer('GET', cServer + '/api/admin/projects?fields=', 200, Fixture('YouTrack', 'projects-choice.json'));
  mTransport.Answer('GET', cServer + '/api/groups?fields=', 200, '[{"id":"3-1","name":"Entwickler"}]');
  Assert.IsTrue(TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.Board, ''),
    mValues).Succeeded);
  Assert.AreEqual('Sprint 46;Sprint 47;Kanban;', NamesOf(mValues));
  Assert.IsTrue(TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.Project, ''),
    mValues).Succeeded);
  Assert.AreEqual('Atlas (ATL);BER;', NamesOf(mValues));
  Assert.IsTrue(TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.Group, ''),
    mValues).Succeeded);
  Assert.AreEqual('Entwickler;', NamesOf(mValues));
end;

procedure TAtlasYouTrackFieldsTests.ChoicesWithoutRequest;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mSheet := Default(TAtlasIssueFieldSheet);
  mSheet.ProjectId := '0-1';
  Assert.IsTrue(TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.Whole, ''),
    mValues).Succeeded);
  Assert.IsTrue(TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.StateMachine, ''),
    mValues).Succeeded, 'Übergänge stehen am Feld');
  mField := FieldOf(TAtlasIssueFieldType.Choice, '');
  mField.ProjectFieldId := '';
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, mField, mValues).Error);
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasYouTrackFieldsTests.ChoicesRejected;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSheet: TAtlasIssueFieldSheet;
  mValues: TArray<TAtlasIssueFieldValue>;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mSheet := Default(TAtlasIssueFieldSheet);
  mSheet.ProjectId := '0-1';
  mTransport.Answer('GET', cServer + '/api/admin/', 404, '{"error":"Not Found","error_description":"Kein Feld"}');
  mResult := TAtlasYouTrackFields.Choices(CallOf(mKeep), mSheet, FieldOf(TAtlasIssueFieldType.Choice, ''), mValues);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mResult.Error);
  Assert.AreEqual('Kein Feld', mResult.Message);
  Assert.AreEqual(0, Integer(Length(mValues)));
end;

procedure TAtlasYouTrackFieldsTests.BodyOfSimpleField(AKind: Integer; const ATypeName, ARaw, AValue: string);
var
  mChange: TAtlasIssueFieldChange;
begin
  mChange := ChangeOf(FieldOf(TAtlasIssueFieldType(AKind), ATypeName), nil);
  mChange.Raw := ARaw;
  Assert.AreEqual(ExpectedBody(ATypeName, AValue), BodyOf(mChange));
end;

procedure TAtlasYouTrackFieldsTests.BodyOfSingleValues;
var
  mUser: TAtlasIssueField;
begin
  Assert.AreEqual(ExpectedBody('SingleEnumIssueCustomField', '{"id":"67-3"}'), BodyOf(HighPriority));
  mUser := FieldOf(TAtlasIssueFieldType.User, 'SingleUserIssueCustomField');
  Assert.AreEqual(ExpectedBody('SingleUserIssueCustomField', '{"login":"anna"}'),
    BodyOf(ChangeOf(mUser, [TAtlasIssueFieldValue.Person('1-2', 'anna', 'Anna Muster')])));
  Assert.AreEqual(ExpectedBody('SingleUserIssueCustomField', 'null'), BodyOf(ChangeOf(mUser, nil)));
  Assert.AreEqual(ExpectedBody('StateIssueCustomField', '{"name":"Offen"}'),
    BodyOf(ChangeOf(FieldOf(TAtlasIssueFieldType.Choice, 'StateIssueCustomField'),
      [TAtlasIssueFieldValue.Create('', 'Offen')])), 'ohne ID zählt der Name');
end;

procedure TAtlasYouTrackFieldsTests.BodyOfMultipleValues;
var
  mField: TAtlasIssueField;
begin
  mField := FieldOf(TAtlasIssueFieldType.Choice, 'MultiVersionIssueCustomField');
  mField.Multi := True;
  Assert.AreEqual(ExpectedBody('MultiVersionIssueCustomField', '[{"id":"70-1"},{"id":"70-2"}]'),
    BodyOf(ChangeOf(mField, [TAtlasIssueFieldValue.Create('70-1', '2.0'), TAtlasIssueFieldValue.Create('70-2',
      '2.1')])));
  Assert.AreEqual(ExpectedBody('MultiVersionIssueCustomField', '[]'), BodyOf(ChangeOf(mField, nil)));
end;

procedure TAtlasYouTrackFieldsTests.UnfitValueSendsNothing;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mChange: TAtlasIssueFieldChange;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mChange := ChangeOf(FieldOf(TAtlasIssueFieldType.Whole, 'SimpleIssueCustomField'), nil);
  mChange.Raw := '1,5';
  mChange.Comment := 'Warum';
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Error);
  mChange.Field.Kind := TAtlasIssueFieldType.Decimal;
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Error);
  mChange.Field.Kind := TAtlasIssueFieldType.Unknown;
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Error);
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)), 'auch kein Kommentar');
end;

procedure TAtlasYouTrackFieldsTests.WritePostsToIssue;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cWriteUrl, 200, cWritten);
  Assert.IsTrue(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', HighPriority, mKey).Succeeded);
  Assert.AreEqual('ATL-7', mKey);
  Assert.AreEqual('POST ' + cWriteUrl, string.Join('|', mTransport.Calls));
  Assert.AreEqual(BodyOf(HighPriority), mTransport.Bodies[0]);
end;

procedure TAtlasYouTrackFieldsTests.CommentGoesFirst;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mChange: TAtlasIssueFieldChange;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cIssue + '/comments', 200, '{"id":"c"}');
  mTransport.Answer('POST', cWriteUrl, 200, cWritten);
  mChange := HighPriority;
  mChange.Comment := 'Dringend';
  Assert.IsTrue(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Succeeded);
  Assert.AreEqual('POST ' + cIssue + '/comments?fields=id|POST ' + cWriteUrl, string.Join('|', mTransport.Calls));
  Assert.AreEqual('{"text":"Dringend"}', mTransport.Bodies[0]);
end;

procedure TAtlasYouTrackFieldsTests.FailedCommentKeepsField;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mChange: TAtlasIssueFieldChange;
  mResult: TAtlasTrackerWriteResult;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cIssue + '/comments', 403, '{"error":"Forbidden","error_description":"Kein Kommentar"}');
  mTransport.Answer('POST', cWriteUrl, 200, cWritten);
  mChange := HighPriority;
  mChange.Comment := 'Dringend';
  mResult := TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.AreEqual('Kein Kommentar', mResult.Message);
  Assert.IsFalse(mResult.CommentWritten);
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasYouTrackFieldsTests.WrittenCommentIsReported;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mChange: TAtlasIssueFieldChange;
  mResult: TAtlasTrackerWriteResult;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cIssue + '/comments', 200, '{"id":"c"}');
  mTransport.Answer('POST', cServer, 400, '{"error":"Bad Request","error_description":"Erst eine Version eintragen"}');
  mChange := HighPriority;
  Assert.IsFalse(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).CommentWritten, 'ohne Kommentar');
  mChange.Comment := 'Dringend';
  mResult := TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey);
  Assert.AreEqual('Erst eine Version eintragen', mResult.Message);
  Assert.IsTrue(mResult.CommentWritten, 'Wert');
  mChange.Field.Kind := TAtlasIssueFieldType.StateMachine;
  mChange.Event := TAtlasTrackerTransition.Create('review', 'Prüfen');
  mResult := TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey);
  Assert.IsFalse(mResult.Succeeded);
  Assert.IsTrue(mResult.CommentWritten, 'Übergang');
  mChange.Comment := '';
  Assert.IsFalse(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).CommentWritten);
  mChange.Comment := 'Dringend';
  mChange.Field := BoardsField(nil);
  mChange.Values := [SprintOf('109-90', 'Kanban', '')];
  mResult := TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey);
  Assert.IsFalse(mResult.Succeeded);
  Assert.IsFalse(mResult.CommentWritten, 'ein Befehl für beides');
end;

procedure TAtlasYouTrackFieldsTests.LimitedCommentCarriesItsGroup;
const
  cOnlyDevelopers = '{"text":"Dringend","visibility":{"$type":"LimitedVisibility",' +
    '"permittedGroups":[{"id":"3-2"}]}}';
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mChange: TAtlasIssueFieldChange;
  mResult: TAtlasTrackerWriteResult;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cIssue + '/comments', 200, '{"id":"c"}');
  mTransport.Answer('POST', cServer + '/api/commands', 400, '{"error":"x","error_description":"Kein Board"}');
  mTransport.Answer('POST', cIssue, 200, cWritten);
  mChange := HighPriority;
  mChange.Comment := 'Dringend';
  mChange.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-2', 'Nur Entwicklung'));
  Assert.IsTrue(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Succeeded, 'Wert');
  Assert.AreEqual(cOnlyDevelopers, mTransport.Bodies[0]);
  mChange.Field.Kind := TAtlasIssueFieldType.StateMachine;
  mChange.Event := TAtlasTrackerTransition.Create('review', 'Prüfen');
  Assert.IsTrue(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Succeeded, 'Übergang');
  Assert.AreEqual(cOnlyDevelopers, mTransport.Bodies[2]);
  mChange.Field := BoardsField(nil);
  mChange.Values := [SprintOf('109-90', 'Kanban', '')];
  mResult := TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey);
  Assert.AreEqual('Kein Board', mResult.Message);
  Assert.IsTrue(mResult.CommentWritten, 'Board: der Kommentar steht schon');
  Assert.AreEqual(cOnlyDevelopers, mTransport.Bodies[4]);
  Assert.IsFalse(mTransport.Bodies[5].Contains('Dringend'), 'nicht noch einmal im Befehl');
end;

procedure TAtlasYouTrackFieldsTests.RejectionCarriesMessage;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mResult: TAtlasTrackerWriteResult;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cWriteUrl, 400, '{"error":"Bad Request","error_description":"Erst eine Version eintragen"}');
  mResult := TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', HighPriority, mKey);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mResult.Error);
  Assert.AreEqual('400 Erst eine Version eintragen', IntToStr(mResult.Status) + ' ' + mResult.Message);
  Assert.AreEqual('ATL-7', mKey);
end;

procedure TAtlasYouTrackFieldsTests.StateMachineFiresEvent;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mChange: TAtlasIssueFieldChange;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cIssue, 200, '{"id":"x"}');
  mChange := ChangeOf(FieldOf(TAtlasIssueFieldType.StateMachine, 'StateMachineIssueCustomField'), nil);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Error);
  mChange.Event := TAtlasTrackerTransition.Create('review', 'Prüfen');
  mChange.Comment := 'Fertig';
  Assert.IsTrue(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Succeeded);
  Assert.AreEqual('POST ' + cIssue + '/comments?fields=id|POST ' + cIssue + '/fields/82-1?fields=id',
    string.Join('|', mTransport.Calls));
  Assert.IsTrue(mTransport.Bodies[1].Contains('"id":"review"'), mTransport.Bodies[1]);
  Assert.AreEqual('ATL-7', mKey);
end;

procedure TAtlasYouTrackFieldsTests.BoardsGoAsOneCommand;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mChange: TAtlasIssueFieldChange;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cServer + '/api/commands', 200, '{}');
  mChange := ChangeOf(BoardsField([SprintOf('109-46', 'Sprint 46', 'Atlas-Board'), SprintOf('109-9', 'Alt', 'Rest')]),
    [SprintOf('109-9', 'Alt', 'Rest'), SprintOf('109-47', 'Sprint 47', 'Atlas-Board'), SprintOf('109-90', 'Kanban',
      '')]);
  mChange.Comment := 'Umplanen';
  Assert.IsTrue(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', mChange, mKey).Succeeded);
  Assert.AreEqual('POST ' + cServer + '/api/commands', string.Join('|', mTransport.Calls));
  Assert.AreEqual('{"query":"remove Board Atlas-Board {Sprint 46} Board Atlas-Board {Sprint 47} Board Kanban",' +
    '"issues":[{"idReadable":"ATL-7"}],"comment":"Umplanen"}', mTransport.Bodies[0]);
end;

procedure TAtlasYouTrackFieldsTests.SameBoardsSendNothing;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mField: TAtlasIssueField;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mField := BoardsField([SprintOf('109-46', 'Sprint 46', 'Atlas-Board')]);
  Assert.IsTrue(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', ChangeOf(mField, mField.Values), mKey).Succeeded);
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasYouTrackFieldsTests.ProjectChangesKey;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mField: TAtlasIssueField;
  mKey: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mField := FieldOf(TAtlasIssueFieldType.Project, '');
  mTransport.Answer('POST', cWriteUrl, 200, '{"idReadable":"BER-12"}');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', ChangeOf(mField, nil), mKey).Error, 'ohne Projekt');
  Assert.IsTrue(TAtlasYouTrackFields.Write(CallOf(mKeep), 'ATL-7', ChangeOf(mField,
    [TAtlasIssueFieldValue.Create('0-2', 'BER')]), mKey).Succeeded);
  Assert.AreEqual('BER-12', mKey);
  Assert.AreEqual('{"project":{"id":"0-2"}}', mTransport.Bodies[0]);
end;

procedure TAtlasYouTrackFieldsTests.WriteNeedsSendAndKey;
var
  mReadOnly, mKeep: IAtlasCiTransport;
  mTransport: TFakeMethodTransport;
  mKey: string;
begin
  mReadOnly := TNotFoundTransport.Create;
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasYouTrackFields.Write(CallOf(mReadOnly), 'ATL-7', HighPriority, mKey).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasYouTrackFields.Write(CallOf(mKeep), '../x', HighPriority, mKey).Error);
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasYouTrackFieldsTests.ProviderOffersFields;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mProvider, mBack: IAtlasTrackerProvider;
  mFields: IAtlasTrackerIssueFields;
  mHistory: IAtlasTrackerHistory;
  mAttach: IAtlasTrackerAttach;
  mSheet: TAtlasIssueFieldSheet;
  mPage: TAtlasIssueActivityPage;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cIssue + '?fields=', 200, Fixture('YouTrack', 'issue-fields.json'));
  mTransport.Answer('GET', cIssue + '/activitiesPage', 200, Fixture('YouTrack', 'history-page.json'));
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerIssueFields, mFields));
  Assert.IsTrue(Supports(mFields, IAtlasTrackerHistory, mHistory));
  Assert.IsTrue(Supports(mHistory, IAtlasTrackerAttach, mAttach));
  Assert.IsTrue(Supports(mAttach, IAtlasTrackerProvider, mBack));
  Assert.AreEqual('youtrack', mBack.Name);
  Assert.IsTrue(mAttach.CanUpload);
  // Die Fähigkeiten halten den Anbieter am Leben.
  mProvider := nil;
  mBack := nil;
  mAttach := nil;
  Assert.IsTrue(mFields.ReadFields(CallOf(mKeep), 'ATL-7', mSheet).Succeeded);
  Assert.IsTrue(mHistory.ReadHistory(CallOf(mKeep), 'ATL-7', '', mPage).Succeeded);
  Assert.IsTrue(Length(mPage.Items) > 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackFieldsTests);

end.
