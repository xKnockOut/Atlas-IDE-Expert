/// <summary>Tests der Felder eines Issues bei GitHub (#2434): Zuständige, Labels und Meilenstein lesen und schreiben.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubFields.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields;

type
  /// <summary>Blatt, Wertelisten und Schreiben gegen einen Transport mit festen Antworten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubFieldsTests = class
  strict private
    /// <summary>Transport mit den Antworten des Tests; lebt über FKeep.</summary>
    FTransport: TFakeMethodTransport;
    /// <summary>Hält FTransport.</summary>
    FKeep: IAtlasCiTransport;
    /// <summary>Aufruf über FTransport bei beispiel/atlas.</summary>
    function Call: TAtlasTrackerCall;
    /// <summary>Das Feld AId aus dem Issue, das FTransport liefert.</summary>
    function FieldOf(const AId: string): TAtlasIssueField;
    /// <summary>AValues als neuer Wert des Felds AId am Issue #7.</summary>
    function Write(const AId: string; const AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
    /// <summary>Wie Write, am Feld mit den Werten ABefore.</summary>
    function WriteFrom(const AId: string; const ABefore, AValues: TArray<TAtlasIssueFieldValue>):
      TAtlasTrackerWriteResult;
  public
    /// <summary>Neuer Transport ohne Antworten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Transport frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Drei Felder in fester Reihenfolge mit Art, ohne Namen.</summary>
    [Test]
    procedure SheetHasThreeFields;
    /// <summary>Werte mit Anmeldename, Farbe und Nummer des Meilensteins; eine ungültige Farbe entfällt.</summary>
    [Test]
    procedure SheetCarriesValues;
    /// <summary>Ohne Zuständige, Labels und Meilenstein stehen die Felder leer da.</summary>
    [Test]
    procedure FieldsWithoutValuesAreEmpty;
    /// <summary>Fehler beim Lesen mit Status und Text von GitHub.</summary>
    [Test]
    procedure ReadErrorCarriesText;
    /// <summary>Kein Issue in der Antwort: ungültig.</summary>
    [Test]
    procedure ForeignAnswerIsInvalid;
    /// <summary>Ohne gültige Kennung geht keine Anfrage hinaus.</summary>
    [Test]
    procedure WithoutNumberIsNotConfigured;
    /// <summary>Mögliche Zuständige als Personen, auch von der zweiten Seite.</summary>
    [Test]
    procedure AssigneeChoicesReadAllPages;
    /// <summary>Zuständige und Zuweisbare bringen ihr Bild mit (#2455), ein fremder Rechner zählt nicht.</summary>
    [Test]
    procedure PeopleCarryTheirPicture;
    /// <summary>Labels mit Farbe, ohne Einträge ohne Namen.</summary>
    [Test]
    procedure LabelChoicesHaveColors;
    /// <summary>Offene Meilensteine mit ihrer Nummer.</summary>
    [Test]
    procedure MilestoneChoicesHaveNumbers;
    /// <summary>Fehler bei den Werten mit Status und Text von GitHub.</summary>
    [Test]
    procedure ChoicesErrorCarriesText;
    /// <summary>Zuständige gehen als ganze Liste hinaus, eine Person aus der Suche über ihren Anmeldenamen.</summary>
    [Test]
    procedure WritesAssignees;
    /// <summary>Labels gehen als ganze Liste hinaus, auch solche ohne Eintrag in der Werteliste.</summary>
    [Test]
    procedure WritesLabels;
    /// <summary>Leere Liste entfernt alle Labels.</summary>
    [Test]
    procedure ClearsLabels;
    /// <summary>Der Meilenstein geht als Zahl hinaus.</summary>
    [Test]
    procedure WritesMilestoneNumber;
    /// <summary>„Leer“ entfernt den Meilenstein mit null.</summary>
    [Test]
    procedure ClearsMilestone;
    /// <summary>GitHub verwirft einen Meilenstein ohne Recht mit Status 200: Ablehnung statt Erfolg.</summary>
    [Test]
    procedure DroppedMilestoneIsRejected;
    /// <summary>Auch das Entfernen und ein anderer Wert als der gewünschte gelten als verworfen.</summary>
    [Test]
    procedure KeptValuesAreRejected;
    /// <summary>GitHub nimmt nur einen Teil der Werte oder zeigt andere: angenommen (Status 200), aber nicht so, wie
    /// gewünscht. Das ist kein fehlendes Recht.</summary>
    [Test]
    procedure PartlyTakenValuesAreNamed;
    /// <summary>Angenommen, aber die Antwort ist kein Issue: unklar, kein fehlendes Recht.</summary>
    [Test]
    procedure UnreadableAnswerIsNoMissingRight;
    /// <summary>Scheitert die Änderung nach dem Kommentar, sagt das Ergebnis, dass er schon am Issue steht.</summary>
    [Test]
    procedure WrittenCommentIsReported;
    /// <summary>Ablehnung mit dem Text von GitHub.</summary>
    [Test]
    procedure RejectionCarriesText;
    /// <summary>Der Kommentar geht zuerst; scheitert er, bleibt das Feld.</summary>
    [Test]
    procedure FailedCommentChangesNothing;
    /// <summary>Kommentar, dann die Änderung.</summary>
    [Test]
    procedure CommentGoesFirst;
    /// <summary>Fremdes Feld und Meilenstein ohne Nummer: ungültig, ohne Anfrage.</summary>
    [Test]
    procedure InvalidChangeSendsNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Tests.TrackerPages,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubFields;

const
  /// <summary>Adresse des Repositorys der Tests.</summary>
  cRepo = 'https://api.github.com/repos/beispiel/atlas';
  /// <summary>Adresse des Issues der Tests.</summary>
  cIssue = cRepo + '/issues/7';
  /// <summary>Mögliche Zuständige ohne Seite.</summary>
  cAssignees = cRepo + '/assignees?per_page=100&page=';
  /// <summary>Zeitgrenze der Aufrufe.</summary>
  cTimeoutMs = 5000;

/// <summary>Werte als „Id=Name (Login) Farbe|“; Anmeldename und Farbe nur, wenn gesetzt.</summary>
function Describe(const AValues: TArray<TAtlasIssueFieldValue>): string;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := '';
  for mValue in AValues do
  begin
    Result := Result + mValue.Id + '=' + mValue.Name;
    if mValue.Login <> '' then
    begin
      Result := Result + ' (' + mValue.Login + ')';
    end;
    if mValue.Color <> '' then
    begin
      Result := Result + ' ' + mValue.Color;
    end;
    Result := Result + '|';
  end;
end;

{ TAtlasGitHubFieldsTests }

procedure TAtlasGitHubFieldsTests.Setup;
begin
  FTransport := TFakeMethodTransport.Create;
  FKeep := FTransport;
end;

procedure TAtlasGitHubFieldsTests.TearDown;
begin
  FTransport := nil;
  FKeep := nil;
end;

function TAtlasGitHubFieldsTests.Call: TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(GitHubTarget, FKeep, cTimeoutMs);
end;

function TAtlasGitHubFieldsTests.FieldOf(const AId: string): TAtlasIssueField;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  Assert.IsTrue(TAtlasGitHubFields.Read(Call, '#7', TAtlasGitHubParse.UserOf, mSheet).Succeeded);
  Assert.IsTrue(mSheet.Find(AId, Result), AId);
end;

function TAtlasGitHubFieldsTests.Write(const AId: string;
  const AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
begin
  Result := WriteFrom(AId, nil, AValues);
end;

function TAtlasGitHubFieldsTests.WriteFrom(const AId: string;
  const ABefore, AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
var
  mChange: TAtlasIssueFieldChange;
begin
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field.Id := AId;
  mChange.Field.Values := ABefore;
  mChange.Values := AValues;
  Result := TAtlasGitHubFields.Write(Call, '#7', mChange);
end;

procedure TAtlasGitHubFieldsTests.SheetHasThreeFields;
var
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
begin
  FTransport.Answer('GET', cIssue, 200, Fixture('GitHub', 'issue-fields.json'));
  Assert.IsTrue(TAtlasGitHubFields.Read(Call, '7', TAtlasGitHubParse.UserOf, mSheet).Succeeded);
  Assert.AreEqual('#7', mSheet.Key);
  Assert.AreEqual('beispiel/atlas', mSheet.ProjectId);
  Assert.AreEqual('beispiel/atlas', mSheet.Project);
  Assert.AreEqual(3, Integer(Length(mSheet.Fields)));
  Assert.AreEqual(TAtlasIssueFieldIds.cAssignees, mSheet.Fields[0].Id);
  Assert.AreEqual(TAtlasIssueFieldIds.cLabels, mSheet.Fields[1].Id);
  Assert.AreEqual(TAtlasIssueFieldIds.cMilestone, mSheet.Fields[2].Id);
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.User, mSheet.Fields[0].Kind);
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.Choice, mSheet.Fields[1].Kind);
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.Choice, mSheet.Fields[2].Kind);
  Assert.IsTrue(mSheet.Fields[0].Multi and mSheet.Fields[1].Multi and not mSheet.Fields[2].Multi);
  for mField in mSheet.Fields do
  begin
    Assert.AreEqual('', mField.Name);
    Assert.IsTrue(mField.CanBeEmpty);
  end;
end;

procedure TAtlasGitHubFieldsTests.SheetCarriesValues;
begin
  FTransport.Answer('GET', cIssue, 200, Fixture('GitHub', 'issue-fields.json'));
  Assert.AreEqual('anna=anna (anna)|ben=ben (ben)|', Describe(FieldOf(TAtlasIssueFieldIds.cAssignees).Values));
  Assert.AreEqual('bug=bug #d73a4a|für Einsteiger=für Einsteiger #7057ff|ohne Farbe=ohne Farbe|rohtext=rohtext|',
    Describe(FieldOf(TAtlasIssueFieldIds.cLabels).Values));
  Assert.AreEqual('3=v1.2.0|', Describe(FieldOf(TAtlasIssueFieldIds.cMilestone).Values));
end;

procedure TAtlasGitHubFieldsTests.FieldsWithoutValuesAreEmpty;
begin
  FTransport.Answer('GET', cIssue, 200, '{"number":7,"labels":[],"assignees":[],"milestone":null}');
  Assert.IsTrue(FieldOf(TAtlasIssueFieldIds.cAssignees).IsEmpty);
  Assert.IsTrue(FieldOf(TAtlasIssueFieldIds.cLabels).IsEmpty);
  Assert.IsTrue(FieldOf(TAtlasIssueFieldIds.cMilestone).IsEmpty);
end;

procedure TAtlasGitHubFieldsTests.ReadErrorCarriesText;
var
  mSheet: TAtlasIssueFieldSheet;
  mResult: TAtlasTrackerWriteResult;
begin
  FTransport.Answer('GET', cIssue, 403, '{"message":"API rate limit exceeded"}');
  mResult := TAtlasGitHubFields.Read(Call, '#7', TAtlasGitHubParse.UserOf, mSheet);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.AreEqual(403, mResult.Status);
  Assert.AreEqual('API rate limit exceeded', mResult.Message);
  Assert.AreEqual(0, Integer(Length(mSheet.Fields)));
end;

procedure TAtlasGitHubFieldsTests.ForeignAnswerIsInvalid;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  FTransport.Answer('GET', cIssue, 200, '<html>');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasGitHubFields.Read(Call, '#7', TAtlasGitHubParse.UserOf, mSheet).Error);
  Assert.AreEqual(0, Integer(Length(mSheet.Fields)));
end;

procedure TAtlasGitHubFieldsTests.WithoutNumberIsNotConfigured;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasGitHubFields.Read(Call, 'ATL-7', TAtlasGitHubParse.UserOf, mSheet).Error);
  Assert.AreEqual(0, Integer(Length(FTransport.Calls)));
end;

procedure TAtlasGitHubFieldsTests.AssigneeChoicesReadAllPages;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  FTransport.Answer('GET', cIssue, 200, Fixture('GitHub', 'issue-fields.json'));
  FTransport.Answer('GET', cAssignees + '1', 200, TTrackerPages.Items('{"login":"person%d"}', 1, 100));
  FTransport.Answer('GET', cAssignees + '2', 200, '[{"login":"zoe"},{"login":""}]');
  Assert.IsTrue(TAtlasGitHubFields.Choices(Call, FieldOf(TAtlasIssueFieldIds.cAssignees), TAtlasGitHubParse.UserOf,
    mValues).Succeeded);
  Assert.AreEqual(101, Integer(Length(mValues)));
  Assert.AreEqual('person1', mValues[0].Login);
  Assert.AreEqual('zoe=zoe (zoe)|', Describe(Copy(mValues, 100, 1)));
end;

procedure TAtlasGitHubFieldsTests.PeopleCarryTheirPicture;
const
  cPicture = 'https://avatars.githubusercontent.com/u/';
var
  mField: TAtlasIssueField;
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  FTransport.Answer('GET', cIssue, 200, Fixture('GitHub', 'issue-fields.json'));
  FTransport.Answer('GET', cAssignees + '1', 200, '[{"login":"zoe","avatar_url":"' + cPicture +
    '13?v=4"},{"login":"yan","avatar_url":"https://bilder.example/14.png"}]');
  mField := FieldOf(TAtlasIssueFieldIds.cAssignees);
  Assert.AreEqual(cPicture + '11', mField.Values[0].Avatar);
  Assert.AreEqual('', mField.Values[1].Avatar, 'ohne Angabe');
  Assert.IsTrue(TAtlasGitHubFields.Choices(Call, mField, TAtlasGitHubParse.UserOf, mValues).Succeeded);
  Assert.AreEqual(cPicture + '13?v=4', mValues[0].Avatar);
  Assert.AreEqual('', mValues[1].Avatar, 'fremder Rechner');
end;

procedure TAtlasGitHubFieldsTests.LabelChoicesHaveColors;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  FTransport.Answer('GET', cIssue, 200, Fixture('GitHub', 'issue-fields.json'));
  FTransport.Answer('GET', cRepo + '/labels?per_page=100&page=1', 200, Fixture('GitHub', 'labels.json'));
  Assert.IsTrue(TAtlasGitHubFields.Choices(Call, FieldOf(TAtlasIssueFieldIds.cLabels), TAtlasGitHubParse.UserOf,
    mValues).Succeeded);
  Assert.AreEqual('bug=bug #d73a4a|für Einsteiger=für Einsteiger #7057ff|', Describe(mValues));
end;

procedure TAtlasGitHubFieldsTests.MilestoneChoicesHaveNumbers;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  FTransport.Answer('GET', cIssue, 200, Fixture('GitHub', 'issue-fields.json'));
  FTransport.Answer('GET', cRepo + '/milestones?state=open&sort=due_on&per_page=100&page=1', 200,
    Fixture('GitHub', 'milestones.json'));
  Assert.IsTrue(TAtlasGitHubFields.Choices(Call, FieldOf(TAtlasIssueFieldIds.cMilestone), TAtlasGitHubParse.UserOf,
    mValues).Succeeded);
  Assert.AreEqual('3=v1.2.0|4=v1.3.0|', Describe(mValues));
end;

procedure TAtlasGitHubFieldsTests.ChoicesErrorCarriesText;
var
  mField: TAtlasIssueField;
  mValues: TArray<TAtlasIssueFieldValue>;
  mResult: TAtlasTrackerWriteResult;
begin
  FTransport.Answer('GET', cRepo + '/labels', 404, '{"message":"Not Found"}');
  mField := Default(TAtlasIssueField);
  mField.Id := TAtlasIssueFieldIds.cLabels;
  mResult := TAtlasGitHubFields.Choices(Call, mField, TAtlasGitHubParse.UserOf, mValues);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mResult.Error);
  Assert.AreEqual(404, mResult.Status);
  Assert.AreEqual('Not Found', mResult.Message);
  // Ein Feld, das GitHub nicht hat, fragt nichts.
  mField.Id := TAtlasIssueFieldIds.cBoards;
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasGitHubFields.Choices(Call, mField, TAtlasGitHubParse.UserOf, mValues).Error);
  Assert.AreEqual(1, Integer(Length(FTransport.Calls)));
end;

procedure TAtlasGitHubFieldsTests.WritesAssignees;
begin
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"assignees":[{"login":"Ben"},{"login":"anna"}]}');
  Assert.IsTrue(Write(TAtlasIssueFieldIds.cAssignees, [TAtlasIssueFieldValue.Person('anna', 'anna', ''),
    TAtlasIssueFieldValue.Person('', 'ben', 'Ben Berger')]).Succeeded);
  Assert.AreEqual('PATCH ' + cIssue, FTransport.Calls[0]);
  Assert.AreEqual('{"assignees":["anna","ben"]}', FTransport.Bodies[0]);
end;

procedure TAtlasGitHubFieldsTests.WritesLabels;
begin
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"labels":[{"name":"bug"},{"name":"archiviert"}]}');
  Assert.IsTrue(Write(TAtlasIssueFieldIds.cLabels, [TAtlasIssueFieldValue.Create('bug', 'bug'),
    TAtlasIssueFieldValue.Create('', 'archiviert'), TAtlasIssueFieldValue.Create('Bug', 'Bug')]).Succeeded);
  Assert.AreEqual('{"labels":["bug","archiviert"]}', FTransport.Bodies[0]);
end;

procedure TAtlasGitHubFieldsTests.ClearsLabels;
begin
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"labels":[]}');
  Assert.IsTrue(Write(TAtlasIssueFieldIds.cLabels, nil).Succeeded);
  Assert.AreEqual('{"labels":[]}', FTransport.Bodies[0]);
end;

procedure TAtlasGitHubFieldsTests.WritesMilestoneNumber;
begin
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"milestone":{"number":4,"title":"v1.3.0"}}');
  Assert.IsTrue(Write(TAtlasIssueFieldIds.cMilestone, [TAtlasIssueFieldValue.Create('4', 'v1.3.0')]).Succeeded);
  Assert.AreEqual('{"milestone":4}', FTransport.Bodies[0]);
end;

procedure TAtlasGitHubFieldsTests.ClearsMilestone;
begin
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"milestone":null}');
  Assert.IsTrue(Write(TAtlasIssueFieldIds.cMilestone, nil).Succeeded);
  Assert.AreEqual('{"milestone":null}', FTransport.Bodies[0]);
end;

procedure TAtlasGitHubFieldsTests.DroppedMilestoneIsRejected;
var
  mResult: TAtlasTrackerWriteResult;
begin
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"milestone":null}');
  mResult := Write(TAtlasIssueFieldIds.cMilestone, [TAtlasIssueFieldValue.Create('4', 'v1.3.0')]);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  // Status wie bei einer ausgesprochenen Ablehnung: Die Meldung nennt fehlende Schreibrechte.
  Assert.AreEqual(403, mResult.Status);
end;

procedure TAtlasGitHubFieldsTests.KeptValuesAreRejected;
var
  mAnna, mBen: TAtlasIssueFieldValue;
begin
  mAnna := TAtlasIssueFieldValue.Person('', 'Anna', '');
  mBen := TAtlasIssueFieldValue.Person('ben', 'ben', '');
  FTransport.Answer('PATCH', cIssue, 200, Fixture('GitHub', 'issue-fields.json'));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, WriteFrom(TAtlasIssueFieldIds.cMilestone,
    [TAtlasIssueFieldValue.Create('3', 'v1.2.0')], nil).Error, 'Meilenstein entfernen');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized,
    WriteFrom(TAtlasIssueFieldIds.cAssignees, [mBen, mAnna], [mAnna]).Error, 'einen abziehen');
end;

procedure TAtlasGitHubFieldsTests.PartlyTakenValuesAreNamed;
var
  mResult: TAtlasTrackerWriteResult;
  mBug, mNew: TAtlasIssueFieldValue;
begin
  mBug := TAtlasIssueFieldValue.Create('bug', 'bug');
  mNew := TAtlasIssueFieldValue.Create('neu', 'neu');
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"labels":["bug","neu"],"assignees":[]}');
  mResult := WriteFrom(TAtlasIssueFieldIds.cLabels, [mBug], [mBug, mNew, TAtlasIssueFieldValue.Create('x', 'x')]);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mResult.Error);
  Assert.AreEqual(200, mResult.Status, 'angenommen');
  Assert.AreEqual('', mResult.Message);
  mResult := WriteFrom(TAtlasIssueFieldIds.cLabels, [mNew, mBug], [mNew]);
  Assert.AreEqual(403, mResult.Status, 'nichts geändert');
end;

procedure TAtlasGitHubFieldsTests.UnreadableAnswerIsNoMissingRight;
var
  mResult: TAtlasTrackerWriteResult;
begin
  FTransport.Answer('PATCH', cIssue, 200, '<html>');
  mResult := Write(TAtlasIssueFieldIds.cLabels, [TAtlasIssueFieldValue.Create('bug', 'bug')]);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mResult.Error);
  Assert.AreEqual(200, mResult.Status);
end;

procedure TAtlasGitHubFieldsTests.WrittenCommentIsReported;
var
  mChange: TAtlasIssueFieldChange;
  mResult: TAtlasTrackerWriteResult;
begin
  FTransport.Answer('POST', cIssue + '/comments', 201, '{}');
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"milestone":null}');
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field.Id := TAtlasIssueFieldIds.cMilestone;
  mChange.Values := [TAtlasIssueFieldValue.Create('4', 'v1.3.0')];
  Assert.IsFalse(TAtlasGitHubFields.Write(Call, '#7', mChange).CommentWritten, 'ohne Kommentar');
  mChange.Comment := 'Verschoben';
  mResult := TAtlasGitHubFields.Write(Call, '#7', mChange);
  Assert.AreEqual(403, mResult.Status);
  Assert.IsTrue(mResult.CommentWritten);
end;

procedure TAtlasGitHubFieldsTests.RejectionCarriesText;
var
  mResult: TAtlasTrackerWriteResult;
begin
  FTransport.Answer('PATCH', cIssue, 422, '{"message":"Validation Failed"}');
  mResult := Write(TAtlasIssueFieldIds.cMilestone, [TAtlasIssueFieldValue.Create('99', 'weg')]);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mResult.Error);
  Assert.AreEqual(422, mResult.Status);
  Assert.AreEqual('Validation Failed', mResult.Message);
end;

procedure TAtlasGitHubFieldsTests.FailedCommentChangesNothing;
var
  mChange: TAtlasIssueFieldChange;
begin
  FTransport.Answer('POST', cIssue + '/comments', 403, '{"message":"Forbidden"}');
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field.Id := TAtlasIssueFieldIds.cLabels;
  mChange.Comment := 'Aufgeräumt';
  Assert.AreEqual('Forbidden', TAtlasGitHubFields.Write(Call, '#7', mChange).Message);
  Assert.AreEqual(1, Integer(Length(FTransport.Calls)));
end;

procedure TAtlasGitHubFieldsTests.CommentGoesFirst;
var
  mChange: TAtlasIssueFieldChange;
begin
  FTransport.Answer('POST', cIssue + '/comments', 201, '{}');
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"labels":[]}');
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field.Id := TAtlasIssueFieldIds.cLabels;
  mChange.Comment := 'Labels entfernt';
  Assert.IsTrue(TAtlasGitHubFields.Write(Call, '#7', mChange).Succeeded);
  Assert.AreEqual('POST ' + cIssue + '/comments', FTransport.Calls[0]);
  Assert.AreEqual('{"body":"Labels entfernt"}', FTransport.Bodies[0]);
  Assert.AreEqual('PATCH ' + cIssue, FTransport.Calls[1]);
end;

procedure TAtlasGitHubFieldsTests.InvalidChangeSendsNothing;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, Write(TAtlasIssueFieldIds.cBoards, nil).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    Write(TAtlasIssueFieldIds.cMilestone, [TAtlasIssueFieldValue.Create('', 'v1.3.0')]).Error);
  Assert.AreEqual(0, Integer(Length(FTransport.Calls)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubFieldsTests);

end.
