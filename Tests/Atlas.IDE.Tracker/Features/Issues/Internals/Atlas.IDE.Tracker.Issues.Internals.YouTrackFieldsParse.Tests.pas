/// <summary>Tests der Antworten von YouTrack zu den Feldern eines Issues (#2434), mit Beispieldateien; Bilder der
/// Personen (#2455).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackFieldsParse.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Feldarten, Werte, Wertelisten, Boards und Projekte.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackFieldsParseTests = class
  public
    /// <summary>Art und Mehrfachwahl kommen aus dem Feldtyp.</summary>
    [TestCase('Enum', 'enum[1],SingleEnumIssueCustomField,1,0')]
    [TestCase('Enums', 'enum[*],MultiEnumIssueCustomField,1,1')]
    [TestCase('Version', 'version[*],MultiVersionIssueCustomField,1,1')]
    [TestCase('Owned', 'ownedField[1],SingleOwnedIssueCustomField,1,0')]
    [TestCase('Build', 'build[1],SingleBuildIssueCustomField,1,0')]
    [TestCase('State', 'state[1],StateIssueCustomField,1,0')]
    [TestCase('Machine', 'state[1],StateMachineIssueCustomField,4,0')]
    [TestCase('User', 'user[1],SingleUserIssueCustomField,2,0')]
    [TestCase('Group', 'group[*],MultiGroupIssueCustomField,3,1')]
    [TestCase('String', 'string,SimpleIssueCustomField,5,0')]
    [TestCase('Text', 'text,TextIssueCustomField,6,0')]
    [TestCase('Integer', 'integer,SimpleIssueCustomField,7,0')]
    [TestCase('Float', 'float,SimpleIssueCustomField,8,0')]
    [TestCase('Date', 'date,DateIssueCustomField,9,0')]
    [TestCase('DateTime', 'date and time,SimpleIssueCustomField,10,0')]
    [TestCase('Period', 'period,PeriodIssueCustomField,11,0')]
    [TestCase('Unknown', 'fancy[1],FancyIssueCustomField,0,0')]
    [TestCase('TypeOnlyVersions', ',MultiVersionIssueCustomField,1,1')]
    [TestCase('TypeOnlyUser', ',SingleUserIssueCustomField,2,0')]
    [TestCase('TypeOnlyPeriod', ',PeriodIssueCustomField,11,0')]
    [TestCase('TypeOnlySimple', ',SimpleIssueCustomField,0,0')]
    procedure KindFromFieldType(const AFieldType, ATypeName: string; AKind, AMulti: Integer);
    /// <summary>Kopf des Blatts und die Reihenfolge: Felder wie geliefert, dann Boards, dann Projekt.</summary>
    [Test]
    procedure SheetKeepsOrder;
    /// <summary>Einzelwert mit Farbe, Pflichtfeld.</summary>
    [Test]
    procedure SingleChoice;
    /// <summary>Mehrere Werte; „ohne Farbe“ bleibt leer, die Kurzform wird lang.</summary>
    [Test]
    procedure MultipleChoicesAndColors;
    /// <summary>Zustandsmaschine mit aktuellem Wert und Übergängen.</summary>
    [Test]
    procedure StateMachineCarriesEvents;
    /// <summary>Leere Person mit Text des Projekts; Personen ohne Anzeigenamen; eingeschränkt sichtbares
    /// Feld.</summary>
    [Test]
    procedure PeopleAndRestriction;
    /// <summary>Bilder der Personen im Feld und in der Werteliste, geprüft gegen den eingetragenen Server.</summary>
    [Test]
    procedure PeopleCarryTheirPicture;
    /// <summary>Zahlen, Daten und Zeitraum stehen neutral in Raw.</summary>
    [TestCase('Whole', '82-7|5|', '|')]
    [TestCase('Decimal', '82-8|2.5|', '|')]
    [TestCase('Date', '82-11|1767268800000|', '|')]
    [TestCase('DateTime', '82-12|1767225660000|', '|')]
    [TestCase('Period', '82-13|150|2h 30m', '|')]
    procedure SimpleValues(const AId, ARaw, AShown: string);
    /// <summary>Text bleibt unverändert, mehrzeiliger samt Umbruch.</summary>
    [Test]
    procedure TextsStayAsTheyAre;
    /// <summary>Zeitraum ohne Minuten: Schreibweise des Trackers.</summary>
    [Test]
    procedure PeriodWithoutMinutes;
    /// <summary>Unbekannte Feldart zeigt ihren Wert.</summary>
    [Test]
    procedure UnknownKindShowsValue;
    /// <summary>Boards mit Sprint; ein Board ohne Sprints heißt selbst so.</summary>
    [Test]
    procedure SprintsBecomeBoardField;
    /// <summary>Ohne lesbare Sprints fehlt nur die Zeile der Boards; mit einem Grund steht sie ohne Wert da.</summary>
    [Test]
    procedure NoBoardFieldWithoutSprints;
    /// <summary>Kein Issue in der Antwort.</summary>
    [Test]
    procedure InvalidSheetFails;
    /// <summary>Werteliste nach der Reihenfolge des Projekts, ohne archivierte.</summary>
    [Test]
    procedure BundleInOrderWithoutArchived;
    /// <summary>Personen ohne gesperrte.</summary>
    [Test]
    procedure BundleUsersWithoutBanned;
    /// <summary>Feld ohne Werteliste: leer, aber gültig.</summary>
    [Test]
    procedure BundleMissingIsEmpty;
    /// <summary>Nur Sprints der Boards des Projekts, ohne archivierte.</summary>
    [Test]
    procedure BoardsOfProject;
    /// <summary>Projekte ohne archivierte, Kürzel nur bei anderem Namen.</summary>
    [Test]
    procedure ProjectsWithoutArchived;
    /// <summary>Gruppen mit ID und Name; ungültige Antwort.</summary>
    [Test]
    procedure GroupsAndInvalidList;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackFieldsParse,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Eingetragener Server der Beispieldateien.</summary>
  cServer = 'https://beispiel.youtrack.cloud';

/// <summary>Beispieldatei aus Tests\Data\YouTrack.</summary>
function Data(const AName: string): string;
begin
  Result := Fixture('YouTrack', AName);
end;

/// <summary>Blatt der Beispieldateien mit Boards.</summary>
function SampleSheet: TAtlasIssueFieldSheet;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Sheet(Data('issue-fields.json'), Data('issue-sprints.json'), cServer,
    Result));
end;

/// <summary>Feld AId des Blatts der Beispieldateien.</summary>
function FieldOf(const AId: string): TAtlasIssueField;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  mSheet := SampleSheet;
  Assert.IsTrue(mSheet.Find(AId, Result), AId);
end;

/// <summary>Werte als „ID|Name|Login|Farbe|Gruppe“, getrennt durch Semikolon.</summary>
function TextOf(const AValues: TArray<TAtlasIssueFieldValue>): string;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := '';
  for mValue in AValues do
  begin
    Result := Result + Format('%s|%s|%s|%s|%s;', [mValue.Id, mValue.Name, mValue.Login, mValue.Color,
      mValue.Group]);
  end;
end;

/// <summary>Issue mit genau einem Feld AField und ohne Boards.</summary>
function OnlyField(const AField: string): TAtlasIssueField;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Sheet('{"idReadable":"ATL-1","project":{"id":"0-1"},"customFields":[' +
    AField + ']}', '', cServer, mSheet));
  Result := mSheet.Fields[0];
end;

{ TAtlasYouTrackFieldsParseTests }

procedure TAtlasYouTrackFieldsParseTests.KindFromFieldType(const AFieldType, ATypeName: string; AKind,
  AMulti: Integer);
var
  mMulti: Boolean;
begin
  Assert.AreEqual(AKind, Integer(Ord(TAtlasYouTrackFieldsParse.KindOf(AFieldType, ATypeName, mMulti))));
  Assert.AreEqual<Boolean>(AMulti = 1, mMulti);
end;

procedure TAtlasYouTrackFieldsParseTests.SheetKeepsOrder;
var
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
  mIds: string;
begin
  mSheet := SampleSheet;
  Assert.AreEqual('ATL-7 0-1 ATL', mSheet.Key + ' ' + mSheet.ProjectId + ' ' + mSheet.Project);
  mIds := '';
  for mField in mSheet.Fields do
  begin
    mIds := mIds + mField.Id + ' ';
  end;
  Assert.AreEqual('82-1 82-2 82-3 82-4 82-5 82-6 82-7 82-8 82-9 82-10 82-11 82-12 82-13 82-14 $boards $project ',
    mIds);
end;

procedure TAtlasYouTrackFieldsParseTests.SingleChoice;
var
  mField: TAtlasIssueField;
begin
  mField := FieldOf('82-1');
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.Choice, mField.Kind);
  Assert.AreEqual('Priorität 92-1 SingleEnumIssueCustomField', mField.Name + ' ' + mField.ProjectFieldId + ' ' +
    mField.TypeName);
  Assert.AreEqual('67-3|Kritisch||#e30000|;', TextOf(mField.Values));
  Assert.IsFalse(mField.Multi);
  Assert.IsFalse(mField.CanBeEmpty);
  Assert.IsFalse(mField.Restricted);
  Assert.AreEqual('', mField.EmptyText);
end;

procedure TAtlasYouTrackFieldsParseTests.MultipleChoicesAndColors;
var
  mField: TAtlasIssueField;
begin
  mField := FieldOf('82-2');
  Assert.IsTrue(mField.Multi);
  Assert.IsTrue(mField.CanBeEmpty);
  Assert.AreEqual('Keine Komponente', mField.EmptyText);
  Assert.AreEqual('68-1|Editor|||;68-2|Server||#AABBCC|;', TextOf(mField.Values));
end;

procedure TAtlasYouTrackFieldsParseTests.StateMachineCarriesEvents;
var
  mField: TAtlasIssueField;
begin
  mField := FieldOf('82-3');
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.StateMachine, mField.Kind);
  Assert.AreEqual('69-2|In Bearbeitung|||;', TextOf(mField.Values));
  Assert.AreEqual(2, Integer(Length(mField.Events)));
  Assert.AreEqual('review Zur Prüfung geben', mField.Events[0].Id + ' ' + mField.Events[0].Name);
end;

procedure TAtlasYouTrackFieldsParseTests.PeopleAndRestriction;
var
  mField: TAtlasIssueField;
begin
  mField := FieldOf('82-4');
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.User, mField.Kind);
  Assert.IsTrue(mField.IsEmpty);
  Assert.AreEqual('Nicht zugewiesen', mField.EmptyText);
  mField := FieldOf('82-5');
  Assert.IsTrue(mField.Restricted);
  Assert.AreEqual('1-2|Anna Muster|anna||;1-3|ben|ben||;', TextOf(mField.Values));
end;

procedure TAtlasYouTrackFieldsParseTests.PeopleCarryTheirPicture;
const
  cPicture = cServer + '/hub/api/rest/avatar/7a?s=48';
var
  mField: TAtlasIssueField;
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mField := FieldOf('82-5');
  Assert.AreEqual(cPicture, mField.Values[0].Avatar);
  Assert.AreEqual('', mField.Values[1].Avatar, 'fremder Rechner');
  Assert.AreEqual('', FieldOf('82-6').Values[0].Avatar, 'Gruppe');
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Bundle(Data('field-users.json'), cServer, mValues));
  Assert.AreEqual(cPicture, mValues[0].Avatar, 'zur Auswahl');
  Assert.AreEqual('', mValues[1].Avatar, 'fremder Rechner');
end;

procedure TAtlasYouTrackFieldsParseTests.SimpleValues(const AId, ARaw, AShown: string);
var
  mField: TAtlasIssueField;
begin
  mField := FieldOf(AId);
  Assert.AreEqual(ARaw, mField.Raw);
  Assert.AreEqual(AShown, mField.Shown);
  Assert.AreEqual('', TextOf(mField.Values));
end;

procedure TAtlasYouTrackFieldsParseTests.TextsStayAsTheyAre;
begin
  Assert.AreEqual('Müller & Söhne', FieldOf('82-9').Raw);
  Assert.AreEqual('Zeile 1'#10'Zeile 2', FieldOf('82-10').Raw);
end;

procedure TAtlasYouTrackFieldsParseTests.PeriodWithoutMinutes;
var
  mField: TAtlasIssueField;
begin
  mField := OnlyField('{"id":"82-1","name":"Dauer","$type":"PeriodIssueCustomField","value":{"presentation":"1w 2d"}}');
  Assert.AreEqual('1w 2d', mField.Raw);
  Assert.AreEqual('1w 2d', mField.Shown);
end;

procedure TAtlasYouTrackFieldsParseTests.UnknownKindShowsValue;
var
  mField: TAtlasIssueField;
begin
  mField := FieldOf('82-14');
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.Unknown, mField.Kind);
  Assert.AreEqual('|Wert|||;', TextOf(mField.Values));
  mField := OnlyField('{"id":"82-1","name":"Neu","$type":"NewIssueCustomField","value":7}');
  Assert.AreEqual('|7|||;', TextOf(mField.Values));
end;

procedure TAtlasYouTrackFieldsParseTests.SprintsBecomeBoardField;
var
  mField: TAtlasIssueField;
begin
  mField := FieldOf(TAtlasIssueFieldIds.cBoards);
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.Board, mField.Kind);
  Assert.IsTrue(mField.Multi);
  Assert.IsTrue(mField.CanBeEmpty);
  Assert.AreEqual('', mField.Name);
  Assert.AreEqual('109-46|Sprint 46|||Atlas-Board;109-90|Kanban|||;', TextOf(mField.Values));
  mField := FieldOf(TAtlasIssueFieldIds.cProject);
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.Project, mField.Kind);
  Assert.IsFalse(mField.CanBeEmpty);
  Assert.AreEqual('0-1|Atlas (ATL)|||;', TextOf(mField.Values));
end;

procedure TAtlasYouTrackFieldsParseTests.NoBoardFieldWithoutSprints;
var
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Sheet(Data('issue-fields.json'), '', cServer, mSheet));
  Assert.IsFalse(mSheet.Find(TAtlasIssueFieldIds.cBoards, mField));
  Assert.IsTrue(mSheet.Find(TAtlasIssueFieldIds.cProject, mField));
  TAtlasYouTrackFieldsParse.AddUnreadBoards(mSheet, 'Kein Leserecht');
  Assert.IsTrue(mSheet.Find(TAtlasIssueFieldIds.cBoards, mField), 'mit Grund steht sie da');
  Assert.AreEqual('Kein Leserecht', mField.Problem);
  Assert.AreEqual<TAtlasIssueFieldType>(TAtlasIssueFieldType.Board, mField.Kind);
  Assert.AreEqual(TAtlasIssueFieldIds.cProject, mSheet.Fields[High(mSheet.Fields)].Id);
  mSheet := Default(TAtlasIssueFieldSheet);
  TAtlasYouTrackFieldsParse.AddUnreadBoards(mSheet, 'Kein Leserecht');
  Assert.AreEqual(1, Integer(Length(mSheet.Fields)), 'auch ohne Projekt');
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Sheet(Data('issue-fields.json'), '[]', cServer, mSheet));
  Assert.IsTrue(mSheet.Find(TAtlasIssueFieldIds.cBoards, mField), 'in keinem Sprint: leere Zeile');
  Assert.IsTrue(mField.IsEmpty);
end;

procedure TAtlasYouTrackFieldsParseTests.InvalidSheetFails;
var
  mSheet: TAtlasIssueFieldSheet;
begin
  Assert.IsFalse(TAtlasYouTrackFieldsParse.Sheet('<html>', '', cServer, mSheet));
  Assert.IsFalse(TAtlasYouTrackFieldsParse.Sheet('{"error":"x"}', '', cServer, mSheet));
  Assert.AreEqual(0, Integer(Length(mSheet.Fields)));
end;

procedure TAtlasYouTrackFieldsParseTests.BundleInOrderWithoutArchived;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Bundle(Data('field-values.json'), cServer, mValues));
  Assert.AreEqual('67-3|Kritisch||#e30000|;67-1|Normal|||;67-4|Gering|||;', TextOf(mValues));
end;

procedure TAtlasYouTrackFieldsParseTests.BundleUsersWithoutBanned;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Bundle(Data('field-users.json'), cServer, mValues));
  Assert.AreEqual('1-2|Anna Muster|anna||;1-3|ben|ben||;', TextOf(mValues));
end;

procedure TAtlasYouTrackFieldsParseTests.BundleMissingIsEmpty;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Bundle('{"$type":"SimpleProjectCustomField"}', cServer, mValues));
  Assert.AreEqual(0, Integer(Length(mValues)));
  Assert.IsFalse(TAtlasYouTrackFieldsParse.Bundle('[]', cServer, mValues));
end;

procedure TAtlasYouTrackFieldsParseTests.BoardsOfProject;
const
  cBoards = 3;
var
  mValues: TArray<TAtlasIssueFieldValue>;
  mCount: Integer;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Boards(Data('agiles-of-project.json'), '0-1', mValues, mCount));
  Assert.AreEqual('109-46|Sprint 46|||Atlas-Board;109-47|Sprint 47|||Atlas-Board;109-90|Kanban|||;', TextOf(mValues));
  Assert.AreEqual(cBoards, mCount, 'auch die anderer Projekte');
  Assert.IsFalse(TAtlasYouTrackFieldsParse.Boards('{}', '0-1', mValues, mCount));
  Assert.AreEqual(0, mCount);
end;

procedure TAtlasYouTrackFieldsParseTests.ProjectsWithoutArchived;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Projects(Data('projects-choice.json'), mValues));
  Assert.AreEqual('0-1|Atlas (ATL)|||;0-2|BER|||;', TextOf(mValues));
end;

procedure TAtlasYouTrackFieldsParseTests.GroupsAndInvalidList;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  Assert.IsTrue(TAtlasYouTrackFieldsParse.Groups('[{"id":"3-1","name":"Entwickler"},{"name":"ohne ID"}]', mValues));
  Assert.AreEqual('3-1|Entwickler|||;', TextOf(mValues));
  Assert.IsFalse(TAtlasYouTrackFieldsParse.Groups('kaputt', mValues));
  Assert.IsFalse(TAtlasYouTrackFieldsParse.Projects('{}', mValues));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackFieldsParseTests);

end.
