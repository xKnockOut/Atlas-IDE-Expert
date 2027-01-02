unit Atlas.IDE.Tracker.Issues.Internals.FieldRows.Tests;

// Feldleiste im Fenster „Atlas-Issue“ (#2434) ohne Fenster: Zeilen mit Sperre, Meldung und ausgeblendeten Feldern,
// Auswahl je Art des Felds und die Änderung, die aus einer Antwort wird. Eine Änderung entsteht nur, wenn sich der
// Wert wirklich unterscheidet, und ein archivierter Wert geht dabei nicht verloren. Personen tragen Name und Bild in
// Zeile und Auswahl (#2455).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Internals.FieldRows;

type
  /// <summary>Zeilen der Feldleiste.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldRowsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Reihenfolge des Projekts, Name, Wert, Farbe und Text für „leer“.</summary>
    [Test]
    procedure RowsFollowTheSheet;
    /// <summary>Eine Farbe steht nur da, wenn sie zum ganzen Wert gehört.</summary>
    [Test]
    procedure ColorOnlyForASingleValue;
    /// <summary>Genau eine Person steht mit Namen und Bild in der Zeile; mehrere, keine und andere Werte
    /// nicht.</summary>
    [Test]
    procedure PersonOnlyForASinglePerson;
    /// <summary>Ausgeblendet wird nach dem Namen, den die Leiste zeigt, ohne Groß- und Kleinschreibung.</summary>
    [Test]
    procedure HiddenNamesAreLeftOut;
    /// <summary>Unbekannte Arten sind immer gesperrt, sonst entscheidet LockReason; der Tooltip nennt den Grund.
    /// </summary>
    [Test]
    procedure LockedRowsNameTheReason;
    /// <summary>Ein Feld, dessen Wert sich nicht lesen ließ, heißt nicht „leer“: Es ist gesperrt und nennt den Grund.
    /// </summary>
    [Test]
    procedure UnreadFieldIsNotEmpty;
    /// <summary>Schreiben und Meldung stehen nur am betroffenen Feld.</summary>
    [Test]
    procedure BusyAndProblemBelongToOneField;
    /// <summary>Langer Text: eine gekürzte Zeile, der Tooltip zeigt mehr und behält die Umbrüche.</summary>
    [Test]
    procedure LongTextIsShortened;
  end;

  /// <summary>Auswahl bzw. Eingabe zu einem Feld.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldPromptTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Einzelwert: „leer“ nur, wenn erlaubt, der aktuelle Wert gewählt, Suchfeld an.</summary>
    [Test]
    procedure SingleListOffersEmptyOnlyIfAllowed;
    /// <summary>Ein gewählter Wert, den die Liste nicht mehr kennt (archiviert), bleibt gewählt stehen.</summary>
    [Test]
    procedure MissingChosenValueIsAppended;
    /// <summary>Die eigene Person steht oben und kommt nicht doppelt vor.</summary>
    [Test]
    procedure MeComesFirst;
    /// <summary>In einer vollständigen Liste ohne die eigene Person fehlt „Ich“; bei der Suche steht es immer da.
    /// </summary>
    [Test]
    procedure MeWithoutEntryOnlyWhenSearching;
    /// <summary>Jeder Eintrag einer Person trägt sie mit ihrem eigenen Namen und Bild, auch „Ich“; „leer“ und andere
    /// Werte sind niemand.</summary>
    [Test]
    procedure ItemsCarryTheirPerson;
    /// <summary>Die Suche liefert Personen ohne ID: Die gewählte behält ihre Kennung und ihr Häkchen.</summary>
    [Test]
    procedure RemotePersonKeepsItsId;
    /// <summary>Bei der Suche nennt die Auswahl den ersten Treffer, damit die Ansicht ihn markiert.</summary>
    [Test]
    procedure FirstHitIsNamed;
    /// <summary>Zustandsmaschine: nur die Übergänge, mit Überschrift und „Mit Kommentar …“, ohne Suche.</summary>
    [Test]
    procedure StateMachineShowsEventsOnly;
    /// <summary>Sprints nennen ihr Board; mehrere lassen sich ankreuzen.</summary>
    [Test]
    procedure BoardsNameTheirBoard;
    /// <summary>Beim Laden steht der aktuelle Wert schon da; danach nennt die Notiz den Fehler oder die leere
    /// Liste.</summary>
    [Test]
    procedure LoadingAndNotes;
    /// <summary>Einfache Felder öffnen eine Eingabe mit dem Wert und der Schreibweise.</summary>
    [Test]
    procedure SimpleFieldsOpenAnInput;
    /// <summary>Kennung eines Werts: ID, sonst Anmeldename, sonst Gruppe und Name.</summary>
    [Test]
    procedure ItemIdsWithoutTrackerId;
  end;

  /// <summary>Aus der Antwort einer Auswahl wird eine Änderung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldChangeTests = class
  private
    /// <summary>Feld und Werteliste, auf die Choose und Enter antworten.</summary>
    FInput: TAtlasIssueFieldPromptInput;
    /// <summary>Änderung zur letzten Antwort.</summary>
    FChange: TAtlasIssueFieldChange;
    /// <summary>Antwort mit den Kennungen AIds auf FInput; das Ergebnis steht in FChange.</summary>
    function Choose(const AIds: array of string): Boolean;
    /// <summary>Antwort mit dem Text AText auf FInput; das Ergebnis steht in FChange.</summary>
    function Enter(const AText: string): Boolean;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Einzelwert: neuer Wert, derselbe Wert, „leer“ und eine unbekannte Kennung.</summary>
    [Test]
    procedure SingleValue;
    /// <summary>„Leer“ zählt nur, wo es erlaubt ist und etwas entfernt.</summary>
    [Test]
    procedure EmptyValue;
    /// <summary>Mehrfachwert: die ganze Liste, mit dem archivierten Wert.</summary>
    [Test]
    procedure MultipleValuesKeepArchivedOnes;
    /// <summary>Dieselben Werte in anderer Reihenfolge sind keine Änderung.</summary>
    [Test]
    procedure SameSetIsNoChange;
    /// <summary>Dieselbe Person mit einem anderen Bild ist keine Änderung.</summary>
    [Test]
    procedure OtherPictureIsNoChange;
    /// <summary>Zustandsmaschine: der Übergang, kein Wert.</summary>
    [Test]
    procedure EventOfStateMachine;
    /// <summary>„Ich“ ohne Eintrag der Suche: Der Anmeldename reicht zum Schreiben.</summary>
    [Test]
    procedure MeWithoutIdCarriesTheLogin;
    /// <summary>Eingabe: neuer Wert, unveränderter Wert, geleert und unlesbar.</summary>
    [Test]
    procedure SimpleValue;
    /// <summary>Eine Antwort auf ein anderes Feld und Felder unbekannter Art ändern nichts.</summary>
    [Test]
    procedure OtherFieldAndUnknownKind;
    /// <summary>Prüfen einer Eingabe nennt den Grund oder nichts.</summary>
    [Test]
    procedure CheckNamesTheProblem;
  end;

  /// <summary>Änderung an einem Mehrfachwert auf den Stand übertragen, der inzwischen beim Tracker gilt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldRebaseTests = class
  private
    /// <summary>Die Werte ABefore wurden zu AWanted geändert, inzwischen gilt ANow: Namen, die geschrieben werden, mit
    /// Komma. Jeder Buchstabe ist ein Wert.</summary>
    function Rebased(const ABefore, AWanted, ANow: string): string;
  public
    /// <summary>Was andere gesetzt oder entfernt haben, bleibt; nur die eigenen Unterschiede kommen dazu.</summary>
    [Test]
    [TestCase('Ohne fremde Änderung', 'AB,AC,AB,AC')]
    [TestCase('Fremder Wert bleibt', 'A,AB,AX,AXB')]
    [TestCase('Fremdes Entfernen bleibt', 'AB,ABC,A,AC')]
    [TestCase('Eigenes Entfernen', 'AB,A,ABX,AX')]
    [TestCase('Beide setzen dasselbe', 'A,AB,AB,AB')]
    [TestCase('Beide entfernen dasselbe', 'AB,A,A,A')]
    [TestCase('Alles entfernt', 'AB,,ABX,X')]
    procedure OwnDifferencesOnly(const ABefore, AWanted, ANow, AExpected: string);
    /// <summary>Das Feld gilt wie frisch gelesen: Boards errechnen daraus, was sie entfernen.</summary>
    [Test]
    procedure FieldIsTheFreshOne;
    /// <summary>Eine Person aus der Suche ohne ID ist dieselbe wie die gesetzte mit ID.</summary>
    [Test]
    procedure PersonWithoutIdIsRecognized;
    /// <summary>Ein Einzelwert wird ersetzt; Text, Übergang und Kommentar bleiben.</summary>
    [Test]
    procedure SingleValueIsKept;
    /// <summary>Übernommen heißt: dieselben Werte in beliebiger Reihenfolge, derselbe Text, ein anderer Zustand als
    /// vor dem Übergang.</summary>
    [Test]
    procedure TookComparesWithTheFreshField;
    /// <summary>Kommazahlen zählen nach ihrem Wert, nicht nach der Schreibweise (#4333).</summary>
    [TestCase('Nullen', '1.50,1.5,True')]
    [TestCase('Ganze Zahl', '3.0,3,True')]
    [TestCase('Andere Zahl', '1.5,1.25,False')]
    [TestCase('Geleert', ',1.5,False')]
    [TestCase('Leer', ',,True')]
    procedure TookComparesDecimalsByValue(const AWritten, ANow: string; ATaken: Boolean);
    /// <summary>Wochen und Tage rechnet nur der Tracker in Minuten um: Ein anderer Stand als vor dem Schreiben heißt
    /// übernommen (#4333).</summary>
    [TestCase('Minuten', '180,180,True')]
    [TestCase('Andere Minuten', '180,240,False')]
    [TestCase('Tage übernommen', '1w 2d,3360,True')]
    [TestCase('Tage nicht übernommen', '1w 2d,60,False')]
    procedure TookComparesPeriods(const AWritten, ANow: string; ATaken: Boolean);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.FieldText,
  Atlas.IDE.Tracker.Issues.Internals.IssueFields.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

/// <summary>Feld der Art AKind ohne Wert; darf leer sein.</summary>
function Field(const AId, AName: string; AKind: TAtlasIssueFieldType): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := AId;
  Result.Name := AName;
  Result.Kind := AKind;
  Result.CanBeEmpty := True;
end;

/// <summary>Priorität „Hoch“ mit Farbe.</summary>
function PriorityField: TAtlasIssueField;
begin
  Result := Field('82-1', 'Priorität', TAtlasIssueFieldType.Choice);
  Result.Values := [TAtlasIssueFieldValue.Create('67-1', 'Hoch')];
  Result.Values[0].Color := '#e30000';
end;

/// <summary>Priorität mit den Werten Hoch und Niedrig zur Auswahl.</summary>
function PriorityInput: TAtlasIssueFieldPromptInput;
begin
  Result := Default(TAtlasIssueFieldPromptInput);
  Result.Field := PriorityField;
  Result.Values := [TAtlasIssueFieldValue.Create('67-1', 'Hoch'), TAtlasIssueFieldValue.Create('67-2', 'Niedrig')];
end;

/// <summary>Versionen, gewählt sind eine archivierte und 2.2.0; zur Auswahl stehen 2.2.0 und 2.3.0.</summary>
function VersionsInput: TAtlasIssueFieldPromptInput;
begin
  Result := Default(TAtlasIssueFieldPromptInput);
  Result.Field := Field('82-2', 'Versionen', TAtlasIssueFieldType.Choice);
  Result.Field.Multi := True;
  Result.Field.Values := [TAtlasIssueFieldValue.Create('1', '1.0 (alt)'), TAtlasIssueFieldValue.Create('2', '2.2.0')];
  Result.Values := [TAtlasIssueFieldValue.Create('2', '2.2.0'), TAtlasIssueFieldValue.Create('3', '2.3.0')];
end;

/// <summary>Bearbeiter Bert; zur Auswahl stehen Anna und Bert, angemeldet ist AMe.</summary>
function PersonInput(const AMe: string): TAtlasIssueFieldPromptInput;
begin
  Result := Default(TAtlasIssueFieldPromptInput);
  Result.Field := Field('82-3', 'Bearbeiter', TAtlasIssueFieldType.User);
  Result.Field.Values := [TAtlasIssueFieldValue.Person('1-2', 'bert', 'Bert Beispiel')];
  Result.Values := [TAtlasIssueFieldValue.Person('1-1', 'anna', 'Anna Beispiel'),
    TAtlasIssueFieldValue.Person('1-2', 'bert', 'Bert Beispiel')];
  Result.Me := AMe;
end;

/// <summary>AValue mit dem Bild AAvatar.</summary>
function WithPicture(const AValue: TAtlasIssueFieldValue; const AAvatar: string): TAtlasIssueFieldValue;
begin
  Result := AValue;
  Result.Avatar := AAvatar;
end;

/// <summary>Person als „Anmeldename|Name|Bild“.</summary>
function PersonText(const APerson: TAtlasTrackerUser): string;
begin
  Result := APerson.Login + '|' + APerson.Name + '|' + APerson.Avatar;
end;

/// <summary>Zustand „In Arbeit“ mit zwei Übergängen.</summary>
function StateInput: TAtlasIssueFieldPromptInput;
begin
  Result := Default(TAtlasIssueFieldPromptInput);
  Result.Field := Field('82-4', 'Status', TAtlasIssueFieldType.StateMachine);
  Result.Field.Values := [TAtlasIssueFieldValue.Create('69-1', 'In Arbeit')];
  Result.Field.Events := [TAtlasTrackerTransition.Create('pruefen', 'Zur Prüfung'),
    TAtlasTrackerTransition.Create('fertig', '')];
end;

/// <summary>Ganze Zahl mit dem Wert 12.</summary>
function NumberInput: TAtlasIssueFieldPromptInput;
begin
  Result := Default(TAtlasIssueFieldPromptInput);
  Result.Field := Field('82-5', 'Punkte', TAtlasIssueFieldType.Whole);
  Result.Field.Raw := '12';
end;

/// <summary>Kennungen der Einträge, mit „, “ getrennt; ein gewählter mit Stern.</summary>
function ItemsText(const APrompt: TAtlasIssueFieldPrompt): string;
var
  mItem: TAtlasIssueFieldItem;
begin
  Result := '';
  for mItem in APrompt.Items do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + mItem.Id + ':' + mItem.Caption;
    if mItem.Checked then
    begin
      Result := Result + '*';
    end;
  end;
end;

/// <summary>Blatt mit den Feldern AFields.</summary>
function Sheet(const AFields: TArray<TAtlasIssueField>): TAtlasIssueFieldSheet;
begin
  Result := Default(TAtlasIssueFieldSheet);
  Result.Key := 'ATL-1';
  Result.Fields := AFields;
end;

{ TAtlasIssueFieldRowsTests }

procedure TAtlasIssueFieldRowsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasIssueFieldRowsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueFieldRowsTests.RowsFollowTheSheet;
var
  mReviewer: TAtlasIssueField;
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mReviewer := Field('82-7', 'Reviewer', TAtlasIssueFieldType.User);
  mReviewer.EmptyText := 'Nicht zugewiesen';
  mRows := TAtlasIssueFieldRows.Rows(Sheet([PriorityField, mReviewer,
    Field(TAtlasIssueFieldIds.cBoards, '', TAtlasIssueFieldType.Board)]), Default(TAtlasIssueFieldRowState));
  Assert.AreEqual(3, Integer(Length(mRows)));
  Assert.AreEqual('82-1', mRows[0].Id);
  Assert.AreEqual('Priorität', mRows[0].Caption);
  Assert.AreEqual('Hoch', mRows[0].Text);
  Assert.AreEqual('Hoch', mRows[0].Hint);
  Assert.AreEqual('#e30000', mRows[0].Color);
  Assert.IsFalse(mRows[0].IsEmpty or mRows[0].Locked or mRows[0].Busy);
  Assert.AreEqual('Nicht zugewiesen', mRows[1].Text);
  Assert.IsTrue(mRows[1].IsEmpty);
  Assert.AreEqual('', mRows[1].Hint);
  Assert.AreEqual('Boards', mRows[2].Caption);
  Assert.AreEqual('Keine', mRows[2].Text);
end;

procedure TAtlasIssueFieldRowsTests.UnreadFieldIsNotEmpty;
var
  mField: TAtlasIssueField;
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mField := Field(TAtlasIssueFieldIds.cBoards, '', TAtlasIssueFieldType.Board);
  mField.Problem := 'Kein Leserecht';
  mRows := TAtlasIssueFieldRows.Rows(Sheet([mField]), Default(TAtlasIssueFieldRowState));
  Assert.IsTrue(mRows[0].Locked);
  Assert.AreEqual('Nicht geladen', mRows[0].Text);
  Assert.AreEqual('Nicht geladen: Kein Leserecht', mRows[0].Hint);
end;

procedure TAtlasIssueFieldRowsTests.ColorOnlyForASingleValue;
var
  mField: TAtlasIssueField;
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mField := PriorityField;
  mField.Multi := True;
  mField.Values := mField.Values + [TAtlasIssueFieldValue.Create('67-2', 'Niedrig')];
  mRows := TAtlasIssueFieldRows.Rows(Sheet([mField]), Default(TAtlasIssueFieldRowState));
  Assert.AreEqual('Hoch, Niedrig', mRows[0].Text);
  Assert.AreEqual('', mRows[0].Color);
end;

procedure TAtlasIssueFieldRowsTests.PersonOnlyForASinglePerson;
var
  mOne, mTwo, mNobody, mGroup: TAtlasIssueField;
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mOne := PersonInput('').Field;
  mOne.Values := [WithPicture(mOne.Values[0], 'https://bild/bert')];
  mTwo := mOne;
  mTwo.Multi := True;
  mTwo.Values := mOne.Values + [TAtlasIssueFieldValue.Person('1-1', 'anna', 'Anna Beispiel')];
  mNobody := mOne;
  mNobody.Values := nil;
  mGroup := Field('82-8', 'Team', TAtlasIssueFieldType.Group);
  mGroup.Values := [TAtlasIssueFieldValue.Create('3-1', 'Entwickler')];
  mRows := TAtlasIssueFieldRows.Rows(Sheet([mOne, mTwo, mNobody, mGroup, PriorityField]),
    Default(TAtlasIssueFieldRowState));
  Assert.AreEqual('bert|Bert Beispiel|https://bild/bert', PersonText(mRows[0].Person));
  Assert.AreEqual('Bert Beispiel', mRows[0].Text, 'der Name steht weiter als Text da');
  Assert.AreEqual('||', PersonText(mRows[1].Person), 'mehrere');
  Assert.AreEqual('||', PersonText(mRows[2].Person), 'niemand');
  Assert.AreEqual('||', PersonText(mRows[3].Person), 'Gruppe');
  Assert.AreEqual('||', PersonText(mRows[4].Person), 'Priorität');
end;

procedure TAtlasIssueFieldRowsTests.HiddenNamesAreLeftOut;
var
  mState: TAtlasIssueFieldRowState;
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mState := Default(TAtlasIssueFieldRowState);
  mState.Hidden := TArray<string>.Create('PRIORITäT', ' boards ', 'gibt es nicht');
  mRows := TAtlasIssueFieldRows.Rows(Sheet([PriorityField, StateInput.Field,
    Field(TAtlasIssueFieldIds.cBoards, '', TAtlasIssueFieldType.Board)]), mState);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('Status', mRows[0].Caption);
{$IFDEF MSWINDOWS}
  // Unter Linux hängt der Vergleich von Umlauten an der Locale des Laufs.
  mState.Hidden := TArray<string>.Create('PRIORITÄT');
  Assert.AreEqual(1, Integer(Length(TAtlasIssueFieldRows.Rows(Sheet([PriorityField, StateInput.Field]), mState))));
{$ENDIF}
end;

procedure TAtlasIssueFieldRowsTests.LockedRowsNameTheReason;
var
  mState: TAtlasIssueFieldRowState;
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mState := Default(TAtlasIssueFieldRowState);
  mRows := TAtlasIssueFieldRows.Rows(Sheet([Field('1', 'Neuartig', TAtlasIssueFieldType.Unknown)]), mState);
  Assert.IsTrue(mRows[0].Locked);
  Assert.AreEqual('Diese Feldart ändert Atlas nicht.', mRows[0].Hint);
  mState.LockReason := function(AField: TAtlasIssueField): string
    begin
      Result := '';
      if AField.Id = '82-1' then
      begin
        Result := 'Kein Recht';
      end;
    end;
  mRows := TAtlasIssueFieldRows.Rows(Sheet([PriorityField, StateInput.Field]), mState);
  Assert.IsTrue(mRows[0].Locked);
  Assert.AreEqual('Kein Recht', mRows[0].Hint);
  Assert.AreEqual('Hoch', mRows[0].Text);
  Assert.IsFalse(mRows[1].Locked);
  Assert.AreEqual('In Arbeit', mRows[1].Hint);
end;

procedure TAtlasIssueFieldRowsTests.BusyAndProblemBelongToOneField;
var
  mState: TAtlasIssueFieldRowState;
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mState := Default(TAtlasIssueFieldRowState);
  mState.BusyId := '82-1';
  mState.ProblemId := '82-4';
  mState.Problem := 'Reviewer ist Pflicht';
  mRows := TAtlasIssueFieldRows.Rows(Sheet([PriorityField, StateInput.Field]), mState);
  Assert.IsTrue(mRows[0].Busy);
  Assert.AreEqual('', mRows[0].Problem);
  Assert.IsFalse(mRows[1].Busy);
  Assert.AreEqual('Reviewer ist Pflicht', mRows[1].Problem);
end;

procedure TAtlasIssueFieldRowsTests.LongTextIsShortened;
var
  mField: TAtlasIssueField;
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mField := Field('1', 'Notiz', TAtlasIssueFieldType.LongText);
  mField.Raw := 'Zeile 1'#10'Zeile 2 ' + StringOfChar(Char('x'), 5000);
  mRows := TAtlasIssueFieldRows.Rows(Sheet([mField]), Default(TAtlasIssueFieldRowState));
  Assert.IsTrue(mRows[0].Text.StartsWith('Zeile 1 Zeile 2 '), mRows[0].Text);
  Assert.AreEqual(TAtlasIssueFieldRows.cMaxRowText, Integer(Length(mRows[0].Text)));
  Assert.IsTrue(mRows[0].Hint.StartsWith('Zeile 1'#10'Zeile 2 '));
  Assert.AreEqual(TAtlasIssueFieldRows.cMaxHint, Integer(Length(mRows[0].Hint)));
end;

{ TAtlasIssueFieldPromptTests }

procedure TAtlasIssueFieldPromptTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasIssueFieldPromptTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueFieldPromptTests.SingleListOffersEmptyOnlyIfAllowed;
var
  mInput: TAtlasIssueFieldPromptInput;
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mInput := PriorityInput;
  mPrompt := TAtlasIssueFieldRows.Prompt(mInput);
  Assert.AreEqual('82-1', mPrompt.FieldId);
  Assert.AreEqual('Priorität', mPrompt.Caption);
  Assert.AreEqual<TAtlasIssueFieldEditor>(TAtlasIssueFieldEditor.Single, mPrompt.Editor);
  Assert.AreEqual(':Keine, 67-1:Hoch*, 67-2:Niedrig', ItemsText(mPrompt));
  Assert.AreEqual('Suchen …', mPrompt.SearchHint);
  Assert.IsFalse(mPrompt.Remote);
  Assert.AreEqual('', mPrompt.Note + mPrompt.CommentCaption + mPrompt.Heading);
  mInput.Field.Values := nil;
  mInput.Field.EmptyText := 'Ohne Priorität';
  Assert.AreEqual(':Ohne Priorität*, 67-1:Hoch, 67-2:Niedrig', ItemsText(TAtlasIssueFieldRows.Prompt(mInput)));
  mInput.Field.CanBeEmpty := False;
  Assert.AreEqual('67-1:Hoch, 67-2:Niedrig', ItemsText(TAtlasIssueFieldRows.Prompt(mInput)));
end;

procedure TAtlasIssueFieldPromptTests.MissingChosenValueIsAppended;
var
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := TAtlasIssueFieldRows.Prompt(VersionsInput);
  Assert.AreEqual<TAtlasIssueFieldEditor>(TAtlasIssueFieldEditor.Multi, mPrompt.Editor);
  Assert.AreEqual(':Keine, 2:2.2.0*, 3:2.3.0, 1:1.0 (alt)*', ItemsText(mPrompt));
end;

procedure TAtlasIssueFieldPromptTests.MeComesFirst;
var
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := TAtlasIssueFieldRows.Prompt(PersonInput('BERT'));
  Assert.AreEqual('1-2:Ich (Bert Beispiel)*, :Keine, 1-1:Anna Beispiel', ItemsText(mPrompt));
  Assert.AreEqual('bert', mPrompt.Items[0].Detail);
  Assert.AreEqual('anna', mPrompt.Items[2].Detail);
  Assert.AreEqual('Person suchen …', mPrompt.SearchHint);
end;

procedure TAtlasIssueFieldPromptTests.MeWithoutEntryOnlyWhenSearching;
var
  mInput: TAtlasIssueFieldPromptInput;
begin
  mInput := PersonInput('clara');
  Assert.AreEqual(':Keine, 1-1:Anna Beispiel, 1-2:Bert Beispiel*', ItemsText(TAtlasIssueFieldRows.Prompt(mInput)),
    'nicht zuweisbar');
  mInput.Remote := True;
  mInput.Values := nil;
  Assert.AreEqual('clara:Ich (clara), :Keine, 1-2:Bert Beispiel*', ItemsText(TAtlasIssueFieldRows.Prompt(mInput)));
  Assert.IsTrue(TAtlasIssueFieldRows.Prompt(mInput).Remote);
  Assert.AreEqual('', TAtlasIssueFieldRows.Prompt(mInput).Items[0].Detail, 'Anmeldename nicht doppelt');
end;

procedure TAtlasIssueFieldPromptTests.ItemsCarryTheirPerson;
var
  mInput: TAtlasIssueFieldPromptInput;
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mInput := PersonInput('BERT');
  mInput.Values := [WithPicture(mInput.Values[0], 'https://bild/anna'),
    WithPicture(mInput.Values[1], 'https://bild/bert')];
  mPrompt := TAtlasIssueFieldRows.Prompt(mInput);
  Assert.AreEqual('1-2:Ich (Bert Beispiel)*, :Keine, 1-1:Anna Beispiel', ItemsText(mPrompt));
  Assert.AreEqual('bert|Bert Beispiel|https://bild/bert', PersonText(mPrompt.Items[0].Person), 'ohne „Ich“');
  Assert.AreEqual('||', PersonText(mPrompt.Items[1].Person), '„leer“');
  Assert.AreEqual('anna|Anna Beispiel|https://bild/anna', PersonText(mPrompt.Items[2].Person));
  mInput := PersonInput('clara');
  mInput.Remote := True;
  Assert.AreEqual('clara|clara|', PersonText(TAtlasIssueFieldRows.Prompt(mInput).Items[0].Person),
    'eigene Person ohne Eintrag der Suche');
  Assert.AreEqual('||', PersonText(TAtlasIssueFieldRows.Prompt(PriorityInput).Items[1].Person), 'Priorität');
end;

procedure TAtlasIssueFieldPromptTests.RemotePersonKeepsItsId;
var
  mInput: TAtlasIssueFieldPromptInput;
begin
  mInput := PersonInput('');
  mInput.Remote := True;
  mInput.Values := [TAtlasIssueFieldValue.Person('', 'bert', 'Bert Beispiel'),
    TAtlasIssueFieldValue.Person('', 'berta', 'Berta Beispiel'),
    TAtlasIssueFieldValue.Person('', 'berta', 'Berta Beispiel')];
  Assert.AreEqual(':Keine, 1-2:Bert Beispiel*, berta:Berta Beispiel', ItemsText(TAtlasIssueFieldRows.Prompt(mInput)));
end;

procedure TAtlasIssueFieldPromptTests.FirstHitIsNamed;
var
  mInput: TAtlasIssueFieldPromptInput;
begin
  mInput := PersonInput('clara');
  Assert.AreEqual('', TAtlasIssueFieldRows.Prompt(mInput).Hit, 'eine Liste filtert die Ansicht');
  mInput.Remote := True;
  mInput.Values := nil;
  Assert.AreEqual('', TAtlasIssueFieldRows.Prompt(mInput).Hit, 'ohne Treffer');
  mInput.Values := [TAtlasIssueFieldValue.Person('', 'berta', 'Berta Beispiel'),
    TAtlasIssueFieldValue.Person('', 'bert', 'Bert Beispiel')];
  Assert.AreEqual('berta', TAtlasIssueFieldRows.Prompt(mInput).Hit);
  mInput.Loading := True;
  Assert.AreEqual('', TAtlasIssueFieldRows.Prompt(mInput).Hit, 'Treffer der vorigen Suche');
  mInput.Loading := False;
  mInput.Values := [TAtlasIssueFieldValue.Person('', 'bert', 'Bert Beispiel')];
  Assert.AreEqual('1-2', TAtlasIssueFieldRows.Prompt(mInput).Hit, 'die Kennung aus der Liste');
end;

procedure TAtlasIssueFieldPromptTests.StateMachineShowsEventsOnly;
var
  mInput: TAtlasIssueFieldPromptInput;
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mInput := StateInput;
  mInput.Values := [TAtlasIssueFieldValue.Create('69-9', 'Verboten')];
  mPrompt := TAtlasIssueFieldRows.Prompt(mInput);
  Assert.AreEqual<TAtlasIssueFieldEditor>(TAtlasIssueFieldEditor.Single, mPrompt.Editor);
  Assert.AreEqual('pruefen:Zur Prüfung, fertig:fertig', ItemsText(mPrompt));
  Assert.AreEqual('Erlaubte Übergänge', mPrompt.Heading);
  Assert.AreEqual('Mit Kommentar …', mPrompt.CommentCaption);
  Assert.AreEqual('', mPrompt.SearchHint);
  Assert.AreEqual('', mPrompt.Note);
  mInput.Field.Events := nil;
  mPrompt := TAtlasIssueFieldRows.Prompt(mInput);
  Assert.AreEqual('Der Workflow erlaubt von hier aus keinen Übergang.', mPrompt.Note);
  Assert.AreEqual('', mPrompt.CommentCaption);
end;

procedure TAtlasIssueFieldPromptTests.BoardsNameTheirBoard;
var
  mInput: TAtlasIssueFieldPromptInput;
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mInput := Default(TAtlasIssueFieldPromptInput);
  mInput.Field := Field(TAtlasIssueFieldIds.cBoards, '', TAtlasIssueFieldType.Board);
  mInput.Field.Multi := True;
  mInput.Values := [TAtlasIssueFieldValue.Create('110-1', 'Sprint 14')];
  mInput.Values[0].Group := 'Atlas-Board';
  mPrompt := TAtlasIssueFieldRows.Prompt(mInput);
  Assert.AreEqual('Boards', mPrompt.Caption);
  Assert.AreEqual<TAtlasIssueFieldEditor>(TAtlasIssueFieldEditor.Multi, mPrompt.Editor);
  Assert.AreEqual('Sprint 14', mPrompt.Items[1].Caption);
  Assert.AreEqual('Atlas-Board', mPrompt.Items[1].Detail);
end;

procedure TAtlasIssueFieldPromptTests.LoadingAndNotes;
var
  mInput: TAtlasIssueFieldPromptInput;
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mInput := PriorityInput;
  mInput.Values := nil;
  mInput.Loading := True;
  mPrompt := TAtlasIssueFieldRows.Prompt(mInput);
  Assert.IsTrue(mPrompt.Loading);
  Assert.AreEqual(':Keine, 67-1:Hoch*', ItemsText(mPrompt));
  Assert.AreEqual('', mPrompt.Note);
  mInput.Loading := False;
  mInput.Problem := 'Keine Verbindung';
  Assert.AreEqual('Keine Verbindung', TAtlasIssueFieldRows.Prompt(mInput).Note);
  mInput.Problem := '';
  Assert.AreEqual('Das Projekt kennt für dieses Feld keine Werte.', TAtlasIssueFieldRows.Prompt(mInput).Note);
end;

procedure TAtlasIssueFieldPromptTests.SimpleFieldsOpenAnInput;
var
  mInput: TAtlasIssueFieldPromptInput;
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := TAtlasIssueFieldRows.Prompt(NumberInput);
  Assert.AreEqual<TAtlasIssueFieldEditor>(TAtlasIssueFieldEditor.Line, mPrompt.Editor);
  Assert.AreEqual('12', mPrompt.Text);
  Assert.AreEqual('Ganze Zahl', mPrompt.InputHint);
  Assert.AreEqual(0, Integer(Length(mPrompt.Items)));
  Assert.AreEqual('', mPrompt.SearchHint + mPrompt.Note);
  mInput := Default(TAtlasIssueFieldPromptInput);
  mInput.Field := Field('1', 'Notiz', TAtlasIssueFieldType.LongText);
  mInput.Field.Raw := 'Text';
  mPrompt := TAtlasIssueFieldRows.Prompt(mInput);
  Assert.AreEqual<TAtlasIssueFieldEditor>(TAtlasIssueFieldEditor.Memo, mPrompt.Editor);
  Assert.AreEqual('Text', mPrompt.Text);
end;

procedure TAtlasIssueFieldPromptTests.ItemIdsWithoutTrackerId;
var
  mInput: TAtlasIssueFieldPromptInput;
begin
  mInput := Default(TAtlasIssueFieldPromptInput);
  mInput.Field := Field('1', 'Feld', TAtlasIssueFieldType.Choice);
  mInput.Field.CanBeEmpty := False;
  mInput.Values := [TAtlasIssueFieldValue.Create('', 'Name'), TAtlasIssueFieldValue.Create('', 'Sprint 1'),
    TAtlasIssueFieldValue.Create('', '')];
  mInput.Values[1].Group := 'Board';
  Assert.AreEqual('Name:Name, Board/Sprint 1:Sprint 1', ItemsText(TAtlasIssueFieldRows.Prompt(mInput)),
    'ohne jede Angabe kein Eintrag: Seine Kennung wäre die von „leer“');
end;

{ TAtlasIssueFieldChangeTests }

procedure TAtlasIssueFieldChangeTests.TearDown;
begin
  FInput := Default(TAtlasIssueFieldPromptInput);
  FChange := Default(TAtlasIssueFieldChange);
end;

function TAtlasIssueFieldChangeTests.Choose(const AIds: array of string): Boolean;
var
  mAnswer: TAtlasIssueFieldAnswer;
  mIndex: Integer;
begin
  mAnswer := Default(TAtlasIssueFieldAnswer);
  mAnswer.FieldId := FInput.Field.Id;
  SetLength(mAnswer.Ids, Length(AIds));
  for mIndex := 0 to High(AIds) do
  begin
    mAnswer.Ids[mIndex] := AIds[mIndex];
  end;
  Result := TAtlasIssueFieldRows.ChangeOf(FInput, mAnswer, FChange);
end;

function TAtlasIssueFieldChangeTests.Enter(const AText: string): Boolean;
var
  mAnswer: TAtlasIssueFieldAnswer;
begin
  mAnswer := Default(TAtlasIssueFieldAnswer);
  mAnswer.FieldId := FInput.Field.Id;
  mAnswer.Text := AText;
  Result := TAtlasIssueFieldRows.ChangeOf(FInput, mAnswer, FChange);
end;

procedure TAtlasIssueFieldChangeTests.SingleValue;
begin
  FInput := PriorityInput;
  Assert.IsTrue(Choose(['67-2']));
  Assert.AreEqual('82-1', FChange.Field.Id);
  Assert.AreEqual(1, Integer(Length(FChange.Values)));
  Assert.AreEqual('67-2', FChange.Values[0].Id);
  Assert.AreEqual('Niedrig', FChange.Values[0].Name);
  Assert.IsFalse(Choose(['67-1']), 'steht schon da');
  Assert.IsFalse(Choose([]), 'nichts gewählt ist nicht „leer“');
  Assert.IsFalse(Choose(['67-99']), 'eine unbekannte Kennung leert das Feld nicht');
end;

procedure TAtlasIssueFieldChangeTests.EmptyValue;
begin
  FInput := PriorityInput;
  Assert.IsTrue(Choose(['']));
  Assert.AreEqual(0, Integer(Length(FChange.Values)));
  FInput.Field.CanBeEmpty := False;
  Assert.IsFalse(Choose(['']), 'Pflichtfeld');
  FInput.Field.CanBeEmpty := True;
  FInput.Field.Values := nil;
  Assert.IsFalse(Choose(['']), 'war schon leer');
end;

procedure TAtlasIssueFieldChangeTests.MultipleValuesKeepArchivedOnes;
begin
  FInput := VersionsInput;
  Assert.IsTrue(Choose(['2', '3', '1']));
  Assert.AreEqual(3, Integer(Length(FChange.Values)));
  Assert.AreEqual('1.0 (alt)', FChange.Values[2].Name);
  Assert.IsTrue(Choose([]), 'alle Häkchen weg');
  Assert.AreEqual(0, Integer(Length(FChange.Values)));
  FInput.Field.CanBeEmpty := False;
  Assert.IsFalse(Choose([]), 'mindestens ein Wert ist Pflicht');
  Assert.IsFalse(Choose(['2', '99']), 'eine unbekannte Kennung macht die ganze Antwort ungültig');
end;

procedure TAtlasIssueFieldChangeTests.SameSetIsNoChange;
begin
  FInput := VersionsInput;
  Assert.IsFalse(Choose(['2', '1']));
  Assert.IsFalse(Choose(['1', '2']));
  Assert.IsTrue(Choose(['1']));
  Assert.IsTrue(Choose(['1', '3']), 'gleich viele, aber andere');
end;

procedure TAtlasIssueFieldChangeTests.OtherPictureIsNoChange;
begin
  FInput := PersonInput('');
  FInput.Field.Values := [WithPicture(FInput.Field.Values[0], 'https://bild/alt')];
  FInput.Values := [FInput.Values[0], WithPicture(FInput.Values[1], 'https://bild/neu')];
  Assert.IsFalse(Choose(['1-2']));
  Assert.IsTrue(Choose(['1-1']));
end;

procedure TAtlasIssueFieldChangeTests.EventOfStateMachine;
begin
  FInput := StateInput;
  Assert.IsTrue(Choose(['fertig']));
  Assert.AreEqual('fertig', FChange.Event.Id);
  Assert.AreEqual(0, Integer(Length(FChange.Values)));
  Assert.IsFalse(Choose(['69-1']));
  Assert.IsFalse(Choose(['']));
  Assert.IsFalse(Choose([]));
end;

procedure TAtlasIssueFieldChangeTests.MeWithoutIdCarriesTheLogin;
begin
  FInput := PersonInput('clara');
  FInput.Values := nil;
  FInput.Remote := True;
  Assert.IsTrue(Choose(['clara']));
  Assert.AreEqual('clara', FChange.Values[0].Login);
  Assert.AreEqual('', FChange.Values[0].Id);
end;

procedure TAtlasIssueFieldChangeTests.SimpleValue;
begin
  FInput := NumberInput;
  Assert.IsTrue(Enter('13'));
  Assert.AreEqual('13', FChange.Raw);
  Assert.IsFalse(Enter('12'));
  Assert.IsFalse(Enter(' 012 '), 'derselbe Wert, anders geschrieben');
  Assert.IsFalse(Enter('zwölf'));
  Assert.IsTrue(Enter(''));
  Assert.AreEqual('', FChange.Raw);
  // Tag um Mitternacht statt mittags gespeichert: Ohne Änderung an der Eingabe wird nichts geschrieben.
  FInput.Field := Field('1', 'Fällig', TAtlasIssueFieldType.Date);
  FInput.Field.Raw := '1798070400000';
  Assert.IsFalse(Enter(TAtlasIssueFieldText.EditText(FInput.Field)));
end;

procedure TAtlasIssueFieldChangeTests.OtherFieldAndUnknownKind;
var
  mAnswer: TAtlasIssueFieldAnswer;
begin
  FInput := PriorityInput;
  mAnswer := Default(TAtlasIssueFieldAnswer);
  mAnswer.FieldId := '82-9';
  mAnswer.Ids := TArray<string>.Create('67-2');
  Assert.IsFalse(TAtlasIssueFieldRows.ChangeOf(FInput, mAnswer, FChange));
  FInput.Field.Kind := TAtlasIssueFieldType.Unknown;
  Assert.IsFalse(Choose(['67-2']));
end;

procedure TAtlasIssueFieldChangeTests.CheckNamesTheProblem;
begin
  Assert.AreEqual('', TAtlasIssueFieldRows.Check(NumberInput.Field, '7'));
  Assert.AreNotEqual('', TAtlasIssueFieldRows.Check(NumberInput.Field, '7,5'));
end;

{ TAtlasIssueFieldRebaseTests }

/// <summary>Labels mit den Werten aus AText.</summary>
function LabelsField(const AText: string): TAtlasIssueField;
begin
  Result := Field('82-8', 'Labels', TAtlasIssueFieldType.Choice);
  Result.Multi := True;
  Result.Values := Letters(AText);
end;

function TAtlasIssueFieldRebaseTests.Rebased(const ABefore, AWanted, ANow: string): string;
var
  mChange: TAtlasIssueFieldChange;
  mValue: TAtlasIssueFieldValue;
begin
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := LabelsField(ABefore);
  mChange.Values := Letters(AWanted);
  mChange := TAtlasIssueFieldRows.Rebase(mChange, LabelsField(ABefore), LabelsField(ANow));
  Result := '';
  for mValue in mChange.Values do
  begin
    Result := Result + mValue.Name;
  end;
end;

procedure TAtlasIssueFieldRebaseTests.OwnDifferencesOnly(const ABefore, AWanted, ANow, AExpected: string);
begin
  Assert.AreEqual(AExpected, Rebased(ABefore, AWanted, ANow));
end;

procedure TAtlasIssueFieldRebaseTests.FieldIsTheFreshOne;
var
  mChange: TAtlasIssueFieldChange;
begin
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := LabelsField('A');
  mChange.Values := Letters('AB');
  mChange.Comment := 'Warum';
  mChange := TAtlasIssueFieldRows.Rebase(mChange, LabelsField('A'), LabelsField('AX'));
  Assert.AreEqual(2, Integer(Length(mChange.Field.Values)));
  Assert.AreEqual('X', mChange.Field.Values[1].Id);
  Assert.AreEqual('Warum', mChange.Comment);
end;

procedure TAtlasIssueFieldRebaseTests.PersonWithoutIdIsRecognized;
var
  mBefore, mNow: TAtlasIssueField;
  mChange: TAtlasIssueFieldChange;
begin
  mBefore := Field('82-3', 'Bearbeiter', TAtlasIssueFieldType.User);
  mBefore.Multi := True;
  mNow := mBefore;
  mNow.Values := [TAtlasIssueFieldValue.Person('1-1', 'anna', 'Anna Beispiel')];
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := mBefore;
  mChange.Values := [TAtlasIssueFieldValue.Person('', 'anna', 'Anna Beispiel')];
  mChange := TAtlasIssueFieldRows.Rebase(mChange, mBefore, mNow);
  Assert.AreEqual(1, Integer(Length(mChange.Values)));
  Assert.AreEqual('1-1', mChange.Values[0].Id);
end;

procedure TAtlasIssueFieldRebaseTests.SingleValueIsKept;
var
  mChange: TAtlasIssueFieldChange;
  mNow: TAtlasIssueField;
begin
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := PriorityField;
  mChange.Values := [TAtlasIssueFieldValue.Create('67-2', 'Niedrig')];
  mChange.Raw := '12';
  mChange.Event := TAtlasTrackerTransition.Create('fertig', '');
  mNow := PriorityField;
  mNow.Values := [TAtlasIssueFieldValue.Create('67-3', 'Mittel')];
  mChange := TAtlasIssueFieldRows.Rebase(mChange, PriorityField, mNow);
  Assert.AreEqual(1, Integer(Length(mChange.Values)));
  Assert.AreEqual('67-2', mChange.Values[0].Id);
  Assert.AreEqual('12', mChange.Raw);
  Assert.AreEqual('fertig', mChange.Event.Id);
end;

procedure TAtlasIssueFieldRebaseTests.TookComparesWithTheFreshField;
var
  mChange: TAtlasIssueFieldChange;
  mNow: TAtlasIssueField;
begin
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := LabelsField('A');
  mChange.Values := Letters('AB');
  Assert.IsTrue(TAtlasIssueFieldRows.Took(mChange, LabelsField('BA')));
  Assert.IsFalse(TAtlasIssueFieldRows.Took(mChange, LabelsField('A')));
  mNow := Field('82-9', 'Punkte', TAtlasIssueFieldType.Whole);
  mNow.Raw := '12';
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := mNow;
  mChange.Raw := '13';
  Assert.IsFalse(TAtlasIssueFieldRows.Took(mChange, mNow));
  mNow.Raw := '13';
  Assert.IsTrue(TAtlasIssueFieldRows.Took(mChange, mNow));
  mNow := Field('82-7', 'Status', TAtlasIssueFieldType.StateMachine);
  mNow.Values := Letters('O');
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := mNow;
  mChange.Event := TAtlasTrackerTransition.Create('fertig', '');
  Assert.IsFalse(TAtlasIssueFieldRows.Took(mChange, mNow));
  mNow.Values := Letters('F');
  Assert.IsTrue(TAtlasIssueFieldRows.Took(mChange, mNow));
end;

procedure TAtlasIssueFieldRebaseTests.TookComparesDecimalsByValue(const AWritten, ANow: string; ATaken: Boolean);
var
  mChange: TAtlasIssueFieldChange;
  mNow: TAtlasIssueField;
begin
  mNow := Field('82-9', 'Kosten', TAtlasIssueFieldType.Decimal);
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := mNow;
  mChange.Raw := AWritten;
  mNow.Raw := ANow;
  Assert.AreEqual(ATaken, TAtlasIssueFieldRows.Took(mChange, mNow));
end;

procedure TAtlasIssueFieldRebaseTests.TookComparesPeriods(const AWritten, ANow: string; ATaken: Boolean);
var
  mChange: TAtlasIssueFieldChange;
  mNow: TAtlasIssueField;
begin
  mNow := Field('82-3', 'Aufwand', TAtlasIssueFieldType.Period);
  mNow.Raw := '60';
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := mNow;
  mChange.Raw := AWritten;
  mNow.Raw := ANow;
  Assert.AreEqual(ATaken, TAtlasIssueFieldRows.Took(mChange, mNow));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldRowsTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldPromptTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldChangeTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldRebaseTests);

end.
