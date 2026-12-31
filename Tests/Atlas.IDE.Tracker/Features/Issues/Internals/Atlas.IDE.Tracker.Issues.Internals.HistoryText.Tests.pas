unit Atlas.IDE.Tracker.Issues.Internals.HistoryText.Tests;

// Zeilen des Reiters „Verlauf“ (#2451): Bezeichnung je Art, alter und neuer Wert, Kürzung langer Texte, Filter „nur
// Felder“, dazu die Texte in beiden Sprachen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueHistoryTextTests = class
  private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Bezeichnung und Werte je Art; mehrere Werte mit Komma, leere Werte entfallen.</summary>
    [Test]
    procedure RowPerKind;
    /// <summary>Feld geleert, Beziehung gelöst, Kommentar gelöscht: Die Zeile nennt den alten Wert.</summary>
    [Test]
    procedure RemovedValuesStayReadable;
    /// <summary>Von der Beschreibung steht nur da, dass sie geändert wurde.</summary>
    [Test]
    procedure DescriptionWithoutTexts;
    /// <summary>Lange und mehrzeilige Texte: eine Zeile, höchstens cMaxText Zeichen.</summary>
    [Test]
    procedure LongTextBecomesOneShortLine;
    /// <summary>Gründe von GitHub in der Sprache der Oberfläche, unbekannte wie geliefert.</summary>
    [Test]
    procedure CloseReasons;
    /// <summary>Zeitpunkt, Person und Reihenfolge bleiben.</summary>
    [Test]
    procedure KeepsTimeAuthorAndOrder;
    /// <summary>Filter „nur Felder“: Verknüpfungen, Anhänge, Titel, Beschreibung und Kommentare entfallen.
    /// </summary>
    [Test]
    procedure OnlyFields;
    /// <summary>Jeder Text ist in beiden Sprachen da und folgt der Sprache von Base.</summary>
    [Test]
    procedure TextsInBothLanguages;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tracker.Issues.Internals.HistoryText,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

/// <summary>Änderung der Art AKind am Feld AField von ARemoved nach AAdded.</summary>
function Activity(AKind: TAtlasIssueActivityKind; const AField: string;
  const ARemoved, AAdded: TArray<string>): TAtlasIssueActivity;
begin
  Result := Default(TAtlasIssueActivity);
  Result.Kind := AKind;
  Result.Field := AField;
  Result.Removed := ARemoved;
  Result.Added := AAdded;
end;

/// <summary>Zeile zu dieser einen Änderung als „Bezeichnung|alt|neu“.</summary>
function Shown(AKind: TAtlasIssueActivityKind; const AField: string; const ARemoved, AAdded: TArray<string>): string;
var
  mRows: TArray<TAtlasIssueActivityRow>;
begin
  mRows := TAtlasIssueHistoryText.Rows([Activity(AKind, AField, ARemoved, AAdded)], False);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Result := mRows[0].What + '|' + mRows[0].Before + '|' + mRows[0].After;
end;

{ TAtlasIssueHistoryTextTests }

procedure TAtlasIssueHistoryTextTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasIssueHistoryTextTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasIssueHistoryTextTests.RowPerKind;
begin
  Assert.AreEqual('State|Offen|Fertig', Shown(TAtlasIssueActivityKind.Field, 'State', ['Offen'], ['Fertig']));
  Assert.AreEqual('Feld||3', Shown(TAtlasIssueActivityKind.Field, '', nil, ['3']), 'Feld ohne Namen');
  Assert.AreEqual('Labels||bug, ui', Shown(TAtlasIssueActivityKind.LabelName, '', nil, ['bug', ' ', 'ui']));
  Assert.AreEqual('Zuständig|anna|ben', Shown(TAtlasIssueActivityKind.Assignee, '', ['anna'], ['ben']));
  Assert.AreEqual('Meilenstein||2.1', Shown(TAtlasIssueActivityKind.Milestone, '', nil, ['2.1']));
  Assert.AreEqual('Geschlossen||', Shown(TAtlasIssueActivityKind.Closed, '', nil, nil));
  Assert.AreEqual('Wieder geöffnet||', Shown(TAtlasIssueActivityKind.Reopened, '', nil, nil));
  Assert.AreEqual('blockiert||ATL-7', Shown(TAtlasIssueActivityKind.Link, 'blockiert', nil, ['ATL-7']));
  Assert.AreEqual('Verknüpfung||ATL-7', Shown(TAtlasIssueActivityKind.Link, '', nil, ['ATL-7']));
  Assert.AreEqual('Erwähnt in||#12', Shown(TAtlasIssueActivityKind.Mention, '', nil, ['#12']));
  Assert.AreEqual('Anhang||bild.png', Shown(TAtlasIssueActivityKind.Attachment, '', nil, ['bild.png']));
  Assert.AreEqual('Sprint|S 1|S 2', Shown(TAtlasIssueActivityKind.Sprint, '', ['S 1'], ['S 2']));
  Assert.AreEqual('Titel|Alt|Neu', Shown(TAtlasIssueActivityKind.Summary, '', ['Alt'], ['Neu']));
  Assert.AreEqual('Kommentar||Passt.', Shown(TAtlasIssueActivityKind.Comment, '', nil, ['Passt.']));
end;

procedure TAtlasIssueHistoryTextTests.RemovedValuesStayReadable;
begin
  Assert.AreEqual('Fix versions|2.0, 2.1|', Shown(TAtlasIssueActivityKind.Field, 'Fix versions', ['2.0', '2.1'],
    nil));
  Assert.AreEqual('blockiert|ATL-7|', Shown(TAtlasIssueActivityKind.Link, 'blockiert', ['ATL-7'], nil));
  Assert.AreEqual('Kommentar gelöscht|Passt.|', Shown(TAtlasIssueActivityKind.Comment, '', ['Passt.'], nil));
  Assert.AreEqual('Kommentar|Passt.|Passt.', Shown(TAtlasIssueActivityKind.Comment, '', ['Passt.'], ['Passt.']),
    'geändert, nicht gelöscht');
end;

procedure TAtlasIssueHistoryTextTests.DescriptionWithoutTexts;
begin
  Assert.AreEqual('Beschreibung geändert||', Shown(TAtlasIssueActivityKind.Description, '',
    [StringOfChar('a', 5000)], ['neu']));
end;

procedure TAtlasIssueHistoryTextTests.LongTextBecomesOneShortLine;
var
  mRows: TArray<TAtlasIssueActivityRow>;
  mLong: string;
begin
  Assert.AreEqual('Kommentar||Erste Zeile zweite - Punkt', Shown(TAtlasIssueActivityKind.Comment, '', nil,
    [#13#10'Erste Zeile'#13#10#13#10'zweite'#10#9'- Punkt '#10]));
  mLong := StringOfChar('x', TAtlasIssueHistoryText.cMaxText);
  mRows := TAtlasIssueHistoryText.Rows([Activity(TAtlasIssueActivityKind.Comment, '', nil, [mLong]),
    Activity(TAtlasIssueActivityKind.Field, 'Notiz', [mLong + 'y'], [mLong, 'z'])], False);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(mLong, mRows[0].After, 'genau die Höchstlänge');
  Assert.AreEqual(mLong.Substring(1) + '…', mRows[1].Before);
  Assert.AreEqual(mLong.Substring(1) + '…', mRows[1].After, 'mehrere Werte zusammen');
end;

procedure TAtlasIssueHistoryTextTests.CloseReasons;
begin
  Assert.AreEqual('Geschlossen||erledigt', Shown(TAtlasIssueActivityKind.Closed, '', nil, ['completed']));
  Assert.AreEqual('Geschlossen||nicht geplant', Shown(TAtlasIssueActivityKind.Closed, '', nil, ['not_planned']));
  Assert.AreEqual('Geschlossen||Duplikat', Shown(TAtlasIssueActivityKind.Closed, '', nil, ['duplicate']));
  Assert.AreEqual('Geschlossen||off_topic', Shown(TAtlasIssueActivityKind.Closed, '', nil, ['off_topic']));
end;

procedure TAtlasIssueHistoryTextTests.KeepsTimeAuthorAndOrder;
var
  mItems: TArray<TAtlasIssueActivity>;
  mRows: TArray<TAtlasIssueActivityRow>;
begin
  mItems := [Activity(TAtlasIssueActivityKind.Field, 'State', nil, ['Fertig']),
    Activity(TAtlasIssueActivityKind.Comment, '', nil, ['Passt.'])];
  mItems[0].Time := EncodeDate(2026, 12, 22);
  mItems[0].Author := TAtlasTrackerUser.Create('anna', 'Anna Muster');
  mItems[1].Time := EncodeDate(2026, 12, 21);
  mRows := TAtlasIssueHistoryText.Rows(mItems, False);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('State', mRows[0].What);
  Assert.AreEqual(Double(EncodeDate(2026, 12, 22)), Double(mRows[0].Time), 1E-6, 'Zeitpunkt');
  Assert.AreEqual('anna', mRows[0].Author.Login);
  Assert.AreEqual('Anna Muster', mRows[0].Author.Name);
  Assert.AreEqual('Kommentar', mRows[1].What);
  Assert.AreEqual('', mRows[1].Author.Login, 'Person unbekannt');
  Assert.AreEqual(0, Integer(Length(TAtlasIssueHistoryText.Rows(nil, False))), 'ohne Änderungen');
end;

procedure TAtlasIssueHistoryTextTests.OnlyFields;
var
  mKind: TAtlasIssueActivityKind;
  mItems: TArray<TAtlasIssueActivity>;
  mRow: TAtlasIssueActivityRow;
  mText: string;
begin
  mItems := nil;
  for mKind := Low(TAtlasIssueActivityKind) to High(TAtlasIssueActivityKind) do
  begin
    mItems := mItems + [Activity(mKind, '', nil, ['x'])];
  end;
  Assert.AreEqual(Integer(Length(mItems)), Integer(Length(TAtlasIssueHistoryText.Rows(mItems, False))), 'alle');
  mText := '';
  for mRow in TAtlasIssueHistoryText.Rows(mItems, True) do
  begin
    mText := mText + mRow.What + ';';
  end;
  Assert.AreEqual('Feld;Labels;Zuständig;Meilenstein;Geschlossen;Wieder geöffnet;Sprint;', mText);
end;

procedure TAtlasIssueHistoryTextTests.TextsInBothLanguages;
var
  mTables: TArray<TAtlasTextTable>;
begin
  SetLength(mTables, 1);
  mTables[0] := TextTable('HistoryMessages', Ord(High(TAtlasIssueHistoryMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId(AIndex));
    end);
  AssertTablesInBothLanguages(mTables);
  AssertTablesFollowLanguage(mTables);
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Closed||not planned', Shown(TAtlasIssueActivityKind.Closed, '', nil, ['not_planned']));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueHistoryTextTests);

end.
