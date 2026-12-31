unit Atlas.IDE.Tracker.Issues.Internals.FieldText.Tests;

// Feldleiste im Fenster „Atlas-Issue“ (#2434): Name und Anzeige eines Felds je Art, Vorgabe im Eingabefeld und das
// Prüfen der Eingabe. Die Schreibweise (Dezimalzeichen, Datum) ist fest deutsch, nicht die des Rechners; eine
// Eingabe, die sich auf zwei Arten lesen lässt, wird abgelehnt statt falsch geschrieben.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Fields;

type
  /// <summary>Name, Anzeige und Eingabe der Felder eines Issues.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldTextTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Deutsche Schreibweise.</summary>
    FFormat: TFormatSettings;
    /// <summary>AText wird für ein Feld der Art AKind angenommen und ergibt AExpected.</summary>
    procedure CheckParsed(AKind: TAtlasIssueFieldType; const AText, AExpected: string);
    /// <summary>AText wird für ein Feld der Art AKind mit einem Grund abgelehnt.</summary>
    procedure CheckRejected(AKind: TAtlasIssueFieldType; const AText: string);
    /// <summary>Anzeige eines Felds der Art AKind mit dem Wert ARaw.</summary>
    function ShownOf(AKind: TAtlasIssueFieldType; const ARaw: string): string;
    /// <summary>Hinweis zur Schreibweise für ein Feld der Art AKind.</summary>
    function HintOf(AKind: TAtlasIssueFieldType): string;
    /// <summary>AField bearbeiten: Im Eingabefeld steht AExpected, und das Prüfen ergibt wieder den alten Wert.
    /// </summary>
    procedure CheckEdit(const AField: TAtlasIssueField; const AExpected: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Jeder Text der Feldleiste steht in beiden Sprachen da, mit denselben Platzhaltern.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Der Name des Trackers gilt; die Felder ohne Namen beschriftet Atlas.</summary>
    [Test]
    procedure CaptionUsesNameOrTextOfId;
    /// <summary>Werte mit Komma getrennt, ein Sprint mit seinem Board davor.</summary>
    [Test]
    procedure ShownListsValues;
    /// <summary>Zahl, Datum, Zeitpunkt und Zeitraum in Landesschreibweise.</summary>
    [Test]
    procedure ShownFormatsSimpleValues;
    /// <summary>Ein Wert, den Atlas nicht lesen kann, bleibt so stehen, wie er kam.</summary>
    [Test]
    procedure ShownKeepsUnreadableRaw;
    /// <summary>Text des Projekts für „leer“, sonst „Keine“.</summary>
    [Test]
    procedure EmptyTextFallsBack;
    /// <summary>Was im Eingabefeld steht, ergibt beim Prüfen wieder denselben Wert.</summary>
    [Test]
    procedure EditTextRoundTrips;
    /// <summary>Zeigt der Tracker Tage und Wochen, stehen sie auch im Eingabefeld, nicht deren Minuten.</summary>
    [Test]
    procedure EditTextKeepsDaysOfTracker;
    /// <summary>Ohne Angabe gilt die Schreibweise des Rechners.</summary>
    [Test]
    procedure DefaultsToFormatOfComputer;
    /// <summary>Der Hinweis zur Schreibweise nennt das Dezimalzeichen und das Datum des Rechners.</summary>
    [Test]
    procedure InputHintFollowsLocale;
    /// <summary>Ganze Zahl: Vorzeichen erlaubt, Tausenderpunkt, Komma und Hexziffern nicht.</summary>
    [Test]
    procedure ParseWhole;
    /// <summary>Kommazahl: nur das Dezimalzeichen des Rechners, neutral mit Punkt gemerkt.</summary>
    [Test]
    procedure ParseDecimal;
    /// <summary>Tag in Landesschreibweise wird zu Mittag UTC.</summary>
    [Test]
    procedure ParseDate;
    /// <summary>Tag und Uhrzeit gelten in Ortszeit; eine Uhrzeit allein reicht nicht.</summary>
    [Test]
    procedure ParseDateTime;
    /// <summary>Stunden und Minuten werden zu Minuten, Tage und Wochen bleiben in der Schreibweise des Trackers.
    /// </summary>
    [Test]
    procedure ParsePeriod;
    /// <summary>Ein Zeitraum ohne Einheit oder mit Bruchteilen eines Tages wird abgelehnt.</summary>
    [Test]
    procedure ParsePeriodRejectsAmbiguousInput;
    /// <summary>Leer ist nur erlaubt, wenn das Feld leer sein darf.</summary>
    [Test]
    procedure ParseEmptyNeedsPermission;
    /// <summary>Text: Zeilenumbrüche des Eingabefelds werden zu LF, eine Zeile verliert den Leerraum am Rand.
    /// </summary>
    [Test]
    procedure ParseText;
    /// <summary>Felder mit Werteliste nehmen keinen Text an.</summary>
    [Test]
    procedure ParseRejectsListFields;
  end;

implementation

uses
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Internals.FieldText,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.Plugin.Localization.Strings.Tests;

/// <summary>Feld der Art AKind mit dem einfachen Wert ARaw; darf leer sein.</summary>
function SimpleField(AKind: TAtlasIssueFieldType; const ARaw: string): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := '82-1';
  Result.Name := 'Feld';
  Result.Kind := AKind;
  Result.CanBeEmpty := True;
  Result.Raw := ARaw;
end;

/// <summary>Millisekunden seit 1970 zum UTC-Zeitpunkt.</summary>
function Ms(AYear, AMonth, ADay, AHour, AMinute: Word): string;
const
  cMsPerSecond = 1000;
begin
  Result := IntToStr(DateTimeToUnix(EncodeDateTime(AYear, AMonth, ADay, AHour, AMinute, 0, 0), True) * cMsPerSecond);
end;

{ TAtlasIssueFieldTextTests }

procedure TAtlasIssueFieldTextTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFormat := TFormatSettings.Invariant;
  FFormat.DecimalSeparator := ',';
  FFormat.ThousandSeparator := '.';
  FFormat.DateSeparator := '.';
  FFormat.TimeSeparator := ':';
  FFormat.ShortDateFormat := 'dd.mm.yyyy';
  FFormat.ShortTimeFormat := 'hh:nn';
end;

procedure TAtlasIssueFieldTextTests.TearDown;
begin
  FFormat := Default(TFormatSettings);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueFieldTextTests.CheckParsed(AKind: TAtlasIssueFieldType; const AText, AExpected: string);
var
  mRaw, mProblem: string;
begin
  Assert.IsTrue(TAtlasIssueFieldText.Parse(SimpleField(AKind, ''), AText, FFormat, mRaw, mProblem),
    AText + ': ' + mProblem);
  Assert.AreEqual(AExpected, mRaw, AText);
  Assert.AreEqual('', mProblem, AText);
end;

procedure TAtlasIssueFieldTextTests.CheckRejected(AKind: TAtlasIssueFieldType; const AText: string);
var
  mRaw, mProblem: string;
begin
  Assert.IsFalse(TAtlasIssueFieldText.Parse(SimpleField(AKind, ''), AText, FFormat, mRaw, mProblem),
    AText + ' → ' + mRaw);
  Assert.AreEqual('', mRaw, AText);
  Assert.AreNotEqual('', mProblem, AText);
end;

function TAtlasIssueFieldTextTests.ShownOf(AKind: TAtlasIssueFieldType; const ARaw: string): string;
begin
  Result := TAtlasIssueFieldText.Shown(SimpleField(AKind, ARaw), FFormat);
end;

function TAtlasIssueFieldTextTests.HintOf(AKind: TAtlasIssueFieldType): string;
begin
  Result := TAtlasIssueFieldText.InputHint(SimpleField(AKind, ''), FFormat);
end;

procedure TAtlasIssueFieldTextTests.CheckEdit(const AField: TAtlasIssueField; const AExpected: string);
var
  mText, mRaw, mProblem: string;
begin
  mText := TAtlasIssueFieldText.EditText(AField, FFormat);
  Assert.AreEqual(AExpected, mText);
  Assert.IsTrue(TAtlasIssueFieldText.Parse(AField, mText, FFormat, mRaw, mProblem), mText + ': ' + mProblem);
  Assert.AreEqual(AField.Raw, mRaw, mText);
end;

procedure TAtlasIssueFieldTextTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasIssueFieldMessageId;
  mGerman: string;
  mDiffers: Integer;
begin
  mDiffers := 0;
  for mId := Low(TAtlasIssueFieldMessageId) to High(TAtlasIssueFieldMessageId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasIssueFieldMessages.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasIssueFieldMessages.Text(mId), Ord(mId));
    if mGerman <> TAtlasIssueFieldMessages.Text(mId) then
    begin
      Inc(mDiffers);
    end;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache');
end;

procedure TAtlasIssueFieldTextTests.CaptionUsesNameOrTextOfId;
var
  mField: TAtlasIssueField;
begin
  mField := SimpleField(TAtlasIssueFieldType.Choice, '');
  mField.Name := 'Beheben in';
  Assert.AreEqual('Beheben in', TAtlasIssueFieldText.Caption(mField));
  mField.Name := '';
  mField.Id := TAtlasIssueFieldIds.cBoards;
  Assert.AreEqual('Boards', TAtlasIssueFieldText.Caption(mField));
  mField.Id := TAtlasIssueFieldIds.cProject;
  Assert.AreEqual('Projekt', TAtlasIssueFieldText.Caption(mField));
  mField.Id := TAtlasIssueFieldIds.cAssignees;
  Assert.AreEqual('Zuständige', TAtlasIssueFieldText.Caption(mField));
  mField.Id := TAtlasIssueFieldIds.cLabels;
  Assert.AreEqual('Labels', TAtlasIssueFieldText.Caption(mField));
  mField.Id := TAtlasIssueFieldIds.cMilestone;
  Assert.AreEqual('Meilenstein', TAtlasIssueFieldText.Caption(mField));
  mField.Id := '82-9';
  Assert.AreEqual('82-9', TAtlasIssueFieldText.Caption(mField), 'ohne Namen und ohne Text die ID');
end;

procedure TAtlasIssueFieldTextTests.ShownListsValues;
var
  mField: TAtlasIssueField;
begin
  mField := SimpleField(TAtlasIssueFieldType.Choice, '');
  mField.Multi := True;
  Assert.AreEqual('', TAtlasIssueFieldText.Shown(mField, FFormat));
  mField.Values := [TAtlasIssueFieldValue.Create('1', '2.1.0'), TAtlasIssueFieldValue.Create('2', '2.2.0')];
  Assert.AreEqual('2.1.0, 2.2.0', TAtlasIssueFieldText.Shown(mField, FFormat));
  mField.Kind := TAtlasIssueFieldType.Board;
  mField.Values := [TAtlasIssueFieldValue.Create('7', 'Sprint 14')];
  mField.Values[0].Group := 'Atlas-Board';
  Assert.AreEqual('Atlas-Board · Sprint 14', TAtlasIssueFieldText.Shown(mField, FFormat));
  mField.Kind := TAtlasIssueFieldType.User;
  mField.Values := [TAtlasIssueFieldValue.Person('1-2', 'anna', '')];
  Assert.AreEqual('anna', TAtlasIssueFieldText.Shown(mField, FFormat));
end;

procedure TAtlasIssueFieldTextTests.ShownFormatsSimpleValues;
var
  mField: TAtlasIssueField;
  mLocal: TDateTime;
begin
  Assert.AreEqual('', ShownOf(TAtlasIssueFieldType.Whole, ''));
  Assert.AreEqual('12', ShownOf(TAtlasIssueFieldType.Whole, '12'));
  Assert.AreEqual('-1,5', ShownOf(TAtlasIssueFieldType.Decimal, '-1.5'));
  Assert.AreEqual('24.12.2026', ShownOf(TAtlasIssueFieldType.Date,
    Ms(2026, 12, 24, 12, 0)));
  Assert.AreEqual('24.12.2026', ShownOf(TAtlasIssueFieldType.Date,
    Ms(2026, 12, 24, 0, 0)), 'Tag nach UTC, nicht nach Ortszeit');
  mLocal := TTimeZone.Local.ToLocalTime(EncodeDateTime(2026, 7, 1, 8, 5, 0, 0));
  Assert.AreEqual(FormatDateTime('dd"."mm"."yyyy hh":"nn', mLocal),
    ShownOf(TAtlasIssueFieldType.DateTime, Ms(2026, 7, 1, 8, 5)));
  mField := SimpleField(TAtlasIssueFieldType.Period, '150');
  Assert.AreEqual('2 h 30 min', TAtlasIssueFieldText.Shown(mField, FFormat));
  mField.Shown := '2 Std. 30 Min.';
  Assert.AreEqual('2 Std. 30 Min.', TAtlasIssueFieldText.Shown(mField, FFormat), 'Anzeige des Trackers geht vor');
  Assert.AreEqual('1w 2d', ShownOf(TAtlasIssueFieldType.Period, '1w 2d'));
end;

procedure TAtlasIssueFieldTextTests.ShownKeepsUnreadableRaw;
begin
  Assert.AreEqual('morgen', ShownOf(TAtlasIssueFieldType.Date, 'morgen'));
  Assert.AreEqual('morgen', ShownOf(TAtlasIssueFieldType.DateTime, 'morgen'));
end;

procedure TAtlasIssueFieldTextTests.EmptyTextFallsBack;
var
  mField: TAtlasIssueField;
begin
  mField := SimpleField(TAtlasIssueFieldType.User, '');
  Assert.AreEqual('Keine', TAtlasIssueFieldText.EmptyText(mField));
  mField.EmptyText := 'Nicht zugewiesen';
  Assert.AreEqual('Nicht zugewiesen', TAtlasIssueFieldText.EmptyText(mField));
end;

procedure TAtlasIssueFieldTextTests.EditTextRoundTrips;
var
  mField: TAtlasIssueField;
begin
  CheckEdit(SimpleField(TAtlasIssueFieldType.Whole, '12'), '12');
  CheckEdit(SimpleField(TAtlasIssueFieldType.Decimal, '0.25'), '0,25');
  CheckEdit(SimpleField(TAtlasIssueFieldType.Date, Ms(2026, 12, 24, 12, 0)), '24.12.2026');
  CheckEdit(SimpleField(TAtlasIssueFieldType.Period, '12000'), '200h');
  CheckEdit(SimpleField(TAtlasIssueFieldType.Period, '0'), '0m');
  CheckEdit(SimpleField(TAtlasIssueFieldType.Period, '1w 2d'), '1w 2d');
  mField := SimpleField(TAtlasIssueFieldType.Period, '150');
  mField.Shown := '2 h 30 min';
  CheckEdit(mField, '2h 30m');
  CheckEdit(SimpleField(TAtlasIssueFieldType.LongText, 'Zeile 1'#10'Zeile 2'), 'Zeile 1' + sLineBreak + 'Zeile 2');
  CheckEdit(SimpleField(TAtlasIssueFieldType.Text, ''), '');
end;

procedure TAtlasIssueFieldTextTests.EditTextKeepsDaysOfTracker;
var
  mField: TAtlasIssueField;
begin
  // 7 Arbeitstage zu 8 Stunden: Aus den Minuten allein stünde „56h“ da.
  mField := SimpleField(TAtlasIssueFieldType.Period, '3360');
  mField.Shown := '1w 2d';
  Assert.AreEqual('1w 2d', TAtlasIssueFieldText.EditText(mField, FFormat));
end;

procedure TAtlasIssueFieldTextTests.DefaultsToFormatOfComputer;
var
  mField: TAtlasIssueField;
  mRaw, mProblem: string;
begin
  mField := SimpleField(TAtlasIssueFieldType.Decimal, '1.5');
  Assert.AreEqual(TAtlasIssueFieldText.Shown(mField, FormatSettings), TAtlasIssueFieldText.Shown(mField));
  Assert.AreEqual(TAtlasIssueFieldText.EditText(mField, FormatSettings), TAtlasIssueFieldText.EditText(mField));
  Assert.AreEqual(TAtlasIssueFieldText.InputHint(mField, FormatSettings), TAtlasIssueFieldText.InputHint(mField));
  Assert.IsTrue(TAtlasIssueFieldText.Parse(mField, TAtlasIssueFieldText.EditText(mField), mRaw, mProblem), mProblem);
  Assert.AreEqual('1.5', mRaw);
end;

procedure TAtlasIssueFieldTextTests.InputHintFollowsLocale;
begin
  Assert.AreEqual('', HintOf(TAtlasIssueFieldType.Text));
  Assert.AreEqual('Ganze Zahl', HintOf(TAtlasIssueFieldType.Whole));
  Assert.AreEqual('Zahl, z. B. 1,5', HintOf(TAtlasIssueFieldType.Decimal));
  Assert.IsTrue(HintOf(TAtlasIssueFieldType.Date).Contains(
    FormatDateTime('"."yyyy', Date)));
  Assert.IsTrue(HintOf(TAtlasIssueFieldType.DateTime).Contains(':'));
  Assert.IsTrue(HintOf(TAtlasIssueFieldType.Period).Contains('1w 2d'));
end;

procedure TAtlasIssueFieldTextTests.ParseWhole;
begin
  CheckParsed(TAtlasIssueFieldType.Whole, ' 42 ', '42');
  CheckParsed(TAtlasIssueFieldType.Whole, '-7', '-7');
  CheckParsed(TAtlasIssueFieldType.Whole, '+7', '7');
  CheckParsed(TAtlasIssueFieldType.Whole, '007', '7');
  CheckRejected(TAtlasIssueFieldType.Whole, '1.000');
  CheckRejected(TAtlasIssueFieldType.Whole, '1,5');
  CheckRejected(TAtlasIssueFieldType.Whole, '$FF');
  CheckRejected(TAtlasIssueFieldType.Whole, '0x10');
  CheckRejected(TAtlasIssueFieldType.Whole, '-');
  CheckRejected(TAtlasIssueFieldType.Whole, '99999999999999999999');
end;

procedure TAtlasIssueFieldTextTests.ParseDecimal;
begin
  CheckParsed(TAtlasIssueFieldType.Decimal, '1,5', '1.5');
  CheckParsed(TAtlasIssueFieldType.Decimal, '-0,25', '-0.25');
  CheckParsed(TAtlasIssueFieldType.Decimal, '3', '3');
  CheckParsed(TAtlasIssueFieldType.Decimal, '007,50', '7.50');
  CheckParsed(TAtlasIssueFieldType.Decimal, ',5', '0.5');
  CheckRejected(TAtlasIssueFieldType.Decimal, '5,');
  // Im Deutschen Tausenderpunkt: 1.500 wäre sonst je nach Leser 1500 oder 1,5.
  CheckRejected(TAtlasIssueFieldType.Decimal, '1.500');
  CheckRejected(TAtlasIssueFieldType.Decimal, '1,5,2');
  CheckRejected(TAtlasIssueFieldType.Decimal, '1e5');
  CheckRejected(TAtlasIssueFieldType.Decimal, ',');
  FFormat.DecimalSeparator := '.';
  CheckParsed(TAtlasIssueFieldType.Decimal, '1.5', '1.5');
  CheckRejected(TAtlasIssueFieldType.Decimal, '1,5');
end;

procedure TAtlasIssueFieldTextTests.ParseDate;
begin
  CheckParsed(TAtlasIssueFieldType.Date, '24.12.2026', Ms(2026, 12, 24, 12, 0));
  CheckParsed(TAtlasIssueFieldType.Date, ' 1.2.2026 ', Ms(2026, 2, 1, 12, 0));
  CheckRejected(TAtlasIssueFieldType.Date, '31.2.2026');
  CheckRejected(TAtlasIssueFieldType.Date, '12/24/2026');
  CheckRejected(TAtlasIssueFieldType.Date, 'morgen');
end;

procedure TAtlasIssueFieldTextTests.ParseDateTime;
var
  mLocal: TDateTime;
begin
  mLocal := TTimeZone.Local.ToLocalTime(EncodeDateTime(2026, 7, 1, 8, 5, 0, 0));
  CheckEdit(SimpleField(TAtlasIssueFieldType.DateTime, Ms(2026, 7, 1, 8, 5)),
    FormatDateTime('dd"."mm"."yyyy hh":"nn', mLocal));
  CheckRejected(TAtlasIssueFieldType.DateTime, '10:15');
  CheckRejected(TAtlasIssueFieldType.DateTime, '1.7.2026 25:00');
  CheckRejected(TAtlasIssueFieldType.DateTime, 'morgen 10:00');
end;

procedure TAtlasIssueFieldTextTests.ParsePeriod;
begin
  CheckParsed(TAtlasIssueFieldType.Period, '2h 30m', '150');
  CheckParsed(TAtlasIssueFieldType.Period, '90m', '90');
  CheckParsed(TAtlasIssueFieldType.Period, '2h30m', '150');
  CheckParsed(TAtlasIssueFieldType.Period, '1,5 h', '90');
  CheckParsed(TAtlasIssueFieldType.Period, '2 Std. 30 Min.', '150');
  CheckParsed(TAtlasIssueFieldType.Period, '1:25', '85');
  // Länger als eine Woche: Schätzungen in Stunden kennen keine Obergrenze wie die Zeiterfassung.
  CheckParsed(TAtlasIssueFieldType.Period, '200h', '12000');
  CheckParsed(TAtlasIssueFieldType.Period, '1w 2d', '1w 2d');
  CheckParsed(TAtlasIssueFieldType.Period, '2 Tage 1 Woche', '1w 2d');
  CheckParsed(TAtlasIssueFieldType.Period, '1d 90m', '1d 1h 30m');
  CheckParsed(TAtlasIssueFieldType.Period, '3 Tage', '3d');
end;

procedure TAtlasIssueFieldTextTests.ParsePeriodRejectsAmbiguousInput;
begin
  CheckRejected(TAtlasIssueFieldType.Period, '90');
  CheckRejected(TAtlasIssueFieldType.Period, '2h 30');
  CheckRejected(TAtlasIssueFieldType.Period, '1,5d');
  CheckRejected(TAtlasIssueFieldType.Period, 'h');
  CheckRejected(TAtlasIssueFieldType.Period, '-2h');
  CheckRejected(TAtlasIssueFieldType.Period, '1h 2h');
  CheckRejected(TAtlasIssueFieldType.Period, '2 Monate');
  CheckRejected(TAtlasIssueFieldType.Period, '999999999999h');
end;

procedure TAtlasIssueFieldTextTests.ParseEmptyNeedsPermission;
var
  mField: TAtlasIssueField;
  mRaw, mProblem: string;
begin
  CheckParsed(TAtlasIssueFieldType.Whole, '  ', '');
  CheckParsed(TAtlasIssueFieldType.LongText, #13#10, '');
  mField := SimpleField(TAtlasIssueFieldType.Whole, '5');
  mField.CanBeEmpty := False;
  Assert.IsFalse(TAtlasIssueFieldText.Parse(mField, '', FFormat, mRaw, mProblem));
  Assert.AreEqual('Dieses Feld darf nicht leer sein.', mProblem);
end;

procedure TAtlasIssueFieldTextTests.ParseText;
begin
  CheckParsed(TAtlasIssueFieldType.Text, ' Kunde A ', 'Kunde A');
  CheckParsed(TAtlasIssueFieldType.LongText, '  Zeile 1'#13#10'Zeile 2', '  Zeile 1'#10'Zeile 2');
end;

procedure TAtlasIssueFieldTextTests.ParseRejectsListFields;
begin
  CheckRejected(TAtlasIssueFieldType.Choice, 'Hoch');
  CheckRejected(TAtlasIssueFieldType.Unknown, 'Hoch');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldTextTests);

end.
