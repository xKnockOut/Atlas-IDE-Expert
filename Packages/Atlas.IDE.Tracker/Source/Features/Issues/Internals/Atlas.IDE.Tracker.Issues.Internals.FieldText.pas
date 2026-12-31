/// <summary>Name, Anzeige und Eingabe der Felder eines Issues, je Art des Felds, ohne VCL.</summary>
/// <remarks>
/// Texte der Feldleiste (#2434): Was im Fenster „Atlas-Issue“ zu einem Feld steht, was beim Bearbeiten im Eingabefeld
/// steht und ob sich eine Eingabe schreiben lässt. Zahlen und Zeiten in der Landesschreibweise des Rechners
/// (FormatSettings) bzw. in einer mitgegebenen, nach außen in der neutralen Schreibweise von TAtlasIssueField.Raw.
/// - Date gilt als Tag nach UTC und wird als Mittag UTC geschrieben: So bleibt er in jeder Zeitzone derselbe.
/// - DateTime zeigt und liest Ortszeit.
/// - Eine Eingabe, die sich auf zwei Arten lesen lässt (1.500 mit Dezimalkomma, 90 ohne Einheit), wird abgelehnt.
/// Nur im Hauptthread benutzen (FormatSettings).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FieldText;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Fields;

type
  /// <summary>Texte zu einem Feld und das Prüfen einer Eingabe.</summary>
  TAtlasIssueFieldText = class
  public
    /// <summary>Name des Felds beim Tracker; ohne Namen der Text zu TAtlasIssueFieldIds, sonst die ID.</summary>
    class function Caption(const AField: TAtlasIssueField): string; static;
    /// <summary>Wert zum Anzeigen, mehrere mit „, “ getrennt, ein Sprint mit seinem Board davor; '' = leer.</summary>
    class function Shown(const AField: TAtlasIssueField): string; overload; static;
    /// <summary>Wie oben in der Schreibweise AFormat.</summary>
    class function Shown(const AField: TAtlasIssueField; const AFormat: TFormatSettings): string; overload; static;
    /// <summary>Text für den leeren Wert: der des Projekts, sonst „Keine“.</summary>
    class function EmptyText(const AField: TAtlasIssueField): string; static;
    /// <summary>Einfache Felder: Vorgabe im Eingabefeld; Parse liest daraus wieder denselben Wert.</summary>
    class function EditText(const AField: TAtlasIssueField): string; overload; static;
    /// <summary>Wie oben in der Schreibweise AFormat.</summary>
    class function EditText(const AField: TAtlasIssueField; const AFormat: TFormatSettings): string; overload; static;
    /// <summary>Einfache Felder: Hinweis zur Schreibweise; '' bei Text.</summary>
    class function InputHint(const AField: TAtlasIssueField): string; overload; static;
    /// <summary>Wie oben in der Schreibweise AFormat.</summary>
    class function InputHint(const AField: TAtlasIssueField; const AFormat: TFormatSettings): string; overload; static;
    /// <summary>Eingabe AText für AField prüfen. True mit ARaw wie TAtlasIssueField.Raw ('' = leeren), sonst False
    /// mit dem Grund in AProblem.</summary>
    class function Parse(const AField: TAtlasIssueField; const AText: string; out ARaw, AProblem: string): Boolean;
      overload; static;
    /// <summary>Wie oben in der Schreibweise AFormat.</summary>
    class function Parse(const AField: TAtlasIssueField; const AText: string; const AFormat: TFormatSettings;
      out ARaw, AProblem: string): Boolean; overload; static;
  end;

implementation

uses
  System.StrUtils,
  System.DateUtils,
  Atlas.Text.Chars,
  Atlas.Text.Lines,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>Beispiel für eine Kommazahl, neutral geschrieben.</summary>
  cSampleDecimal = '1.5';
  /// <summary>Zeitraum von null Minuten; TAtlasTimeRounding hat dafür keinen Text.</summary>
  cNoMinutes = '0m';
  /// <summary>Mittag als Teil eines Tages.</summary>
  cNoon = 0.5;
  cMinutesPerHour = 60;
  /// <summary>Größte Zahl je Einheit eines Zeitraums; darüber ist es ein Tippfehler.</summary>
  cMaxPeriodNumber = 99999;

type
{$SCOPEDENUMS ON}
  /// <summary>Einheiten eines Zeitraums.</summary>
  TPeriodUnit = (Week, Day, Hour, Minute);
{$SCOPEDENUMS OFF}

  /// <summary>Zeitraum in Teilen, die Atlas nicht ineinander umrechnen kann: Wie lang ein Arbeitstag und eine
  /// Arbeitswoche sind, stellt der Tracker ein.</summary>
  TPeriod = record
    /// <summary>Wochen.</summary>
    Weeks: Integer;
    /// <summary>Tage.</summary>
    Days: Integer;
    /// <summary>Stunden und Minuten, in Minuten.</summary>
    Minutes: Integer;
    /// <summary>Einheiten, die schon vorkamen.</summary>
    Seen: set of TPeriodUnit;
    /// <summary>ANumber Einheiten AUnit dazuzählen; False bei Bruchteilen von Minuten, Tagen und Wochen und bei einer
    /// Einheit, die schon da war.</summary>
    function Add(const ANumber: Double; AUnit: TPeriodUnit): Boolean;
    /// <summary>Wie TAtlasIssueField.Raw: Minuten, mit Tagen oder Wochen "1w 2d 3h 30m".</summary>
    function Raw: string;
  end;

  /// <summary>Beschriftung eines Felds, dem der Tracker keinen Namen gibt.</summary>
  TBuiltInField = record
    /// <summary>ID aus TAtlasIssueFieldIds.</summary>
    Id: string;
    /// <summary>Text dazu.</summary>
    Text: TAtlasIssueFieldMessageId;
  end;

const
  /// <summary>Alle Felder ohne Namen beim Tracker.</summary>
  cBuiltInFields: array[0..4] of TBuiltInField = (
    (Id: TAtlasIssueFieldIds.cBoards; Text: TAtlasIssueFieldMessageId.Boards),
    (Id: TAtlasIssueFieldIds.cProject; Text: TAtlasIssueFieldMessageId.Project),
    (Id: TAtlasIssueFieldIds.cAssignees; Text: TAtlasIssueFieldMessageId.Assignees),
    (Id: TAtlasIssueFieldIds.cLabels; Text: TAtlasIssueFieldMessageId.Labels),
    (Id: TAtlasIssueFieldIds.cMilestone; Text: TAtlasIssueFieldMessageId.Milestone));

{ TPeriod }

function TPeriod.Add(const ANumber: Double; AUnit: TPeriodUnit): Boolean;
begin
  Result := ((Frac(ANumber) = 0) or (AUnit = TPeriodUnit.Hour)) and not (AUnit in Seen);
  if Result then
  begin
    Include(Seen, AUnit);
    case AUnit of
      TPeriodUnit.Week: Weeks := Weeks + Trunc(ANumber);
      TPeriodUnit.Day: Days := Days + Trunc(ANumber);
      TPeriodUnit.Hour: Minutes := Minutes + Round(ANumber * cMinutesPerHour);
      TPeriodUnit.Minute: Minutes := Minutes + Trunc(ANumber);
    end;
  end;
end;

function TPeriod.Raw: string;
begin
  if (Weeks = 0) and (Days = 0) then
  begin
    Exit(IntToStr(Minutes));
  end;
  Result := '';
  if Weeks > 0 then
  begin
    Result := Format('%dw ', [Weeks]);
  end;
  if Days > 0 then
  begin
    Result := Result + Format('%dd ', [Days]);
  end;
  Result := Trim(Result + TAtlasTimeRounding.Presentation(Minutes));
end;

/// <summary>Zahl ab AIndex lesen, AIndex dahinter und hinter den Leerraum setzen.</summary>
function TakeNumber(const AText: string; var AIndex: Integer; out ANumber: Double): Boolean;
var
  mEnd: Integer;
  mNumber: string;
begin
  mEnd := TTextChars.RunEnd(AText, AIndex, ['0'..'9', ',', '.']);
  mNumber := StringReplace(Copy(AText, AIndex, mEnd - AIndex), ',', '.', []);
  AIndex := TTextChars.RunEnd(AText, mEnd, [' ']);
  Result := TryStrToFloat(mNumber, ANumber, TFormatSettings.Invariant) and (ANumber <= cMaxPeriodNumber);
end;

/// <summary>Einheit ab AIndex lesen (deutsch und englisch, auch abgekürzt mit Punkt), AIndex dahinter und hinter den
/// Leerraum setzen.</summary>
function TakeUnit(const AText: string; var AIndex: Integer; out AUnit: TPeriodUnit): Boolean;
var
  mEnd: Integer;
  mName: string;
begin
  mEnd := TTextChars.RunEnd(AText, AIndex, ['a'..'z', '.']);
  mName := Copy(AText, AIndex, mEnd - AIndex).TrimRight(['.']);
  AIndex := TTextChars.RunEnd(AText, mEnd, [' ']);
  Result := True;
  if MatchStr(mName, ['w', 'wo', 'woche', 'wochen', 'week', 'weeks']) then
  begin
    AUnit := TPeriodUnit.Week;
  end
  else if MatchStr(mName, ['d', 't', 'tg', 'tag', 'tage', 'day', 'days']) then
  begin
    AUnit := TPeriodUnit.Day;
  end
  else if MatchStr(mName, ['h', 'std', 'stunde', 'stunden', 'hr', 'hrs', 'hour', 'hours']) then
  begin
    AUnit := TPeriodUnit.Hour;
  end
  else
  begin
    AUnit := TPeriodUnit.Minute;
    Result := MatchStr(mName, ['m', 'min', 'minute', 'minuten', 'mins', 'minutes']);
  end;
end;

/// <summary>Zeitraum "2h 30m", "1w 2d", "2 Std. 30 Min." oder "1:25"; jede Zahl braucht ihre Einheit.</summary>
function ParsePeriod(const AText: string; out ARaw: string): Boolean;
var
  mText: string;
  mIndex, mMinutes: Integer;
  mNumber: Double;
  mUnit: TPeriodUnit;
  mPeriod: TPeriod;
begin
  mText := LowerCase(Trim(AText));
  mPeriod := Default(TPeriod);
  if Pos(':', mText) > 0 then
  begin
    Result := TAtlasTimeRounding.ParseDuration(mText, mMinutes);
    mPeriod.Minutes := mMinutes;
  end
  else
  begin
    Result := mText <> '';
    mIndex := 1;
    while Result and (mIndex <= Length(mText)) do
    begin
      Result := TakeNumber(mText, mIndex, mNumber) and TakeUnit(mText, mIndex, mUnit) and mPeriod.Add(mNumber, mUnit);
    end;
  end;
  ARaw := mPeriod.Raw;
end;

/// <summary>Vorzeichen vorn von AText abtrennen: '-' oder ''.</summary>
function TakeSign(var AText: string): string;
begin
  Result := '';
  if CharInSet(TTextChars.CharAt(AText, 1), ['+', '-']) then
  begin
    if AText[1] = '-' then
    begin
      Result := '-';
    end;
    Delete(AText, 1, 1);
  end;
end;

/// <summary>Ganze Zahl nur aus Ziffern: TryStrToInt64 nähme auch "$FF" und "0x10".</summary>
function ParseWhole(const AText: string; out ARaw: string): Boolean;
var
  mDigits, mSign: string;
  mValue: Int64;
begin
  mDigits := AText;
  mSign := TakeSign(mDigits);
  Result := TTextChars.IsDigits(mDigits) and TryStrToInt64(mSign + mDigits, mValue);
  if Result then
  begin
    ARaw := IntToStr(mValue);
  end;
end;

/// <summary>Kommazahl mit dem Dezimalzeichen des Rechners. Als Text umgeschrieben, damit keine Stelle durch die
/// Rechnung mit Double wandert.</summary>
function ParseDecimal(const AText: string; const AFormat: TFormatSettings; out ARaw: string): Boolean;
var
  mWhole, mFraction, mSign: string;
  mSeparator: Integer;
begin
  mWhole := AText;
  mSign := TakeSign(mWhole);
  mSeparator := Pos(AFormat.DecimalSeparator, mWhole);
  if mSeparator > 0 then
  begin
    mFraction := Copy(mWhole, mSeparator + 1, MaxInt);
    mWhole := '0' + Copy(mWhole, 1, mSeparator - 1);
  end
  else
  begin
    mFraction := '0';
  end;
  Result := TTextChars.IsDigits(mWhole) and TTextChars.IsDigits(mFraction);
  // JSON kennt keine führenden Nullen.
  while Result and (Length(mWhole) > 1) and (mWhole[1] = '0') do
  begin
    Delete(mWhole, 1, 1);
  end;
  ARaw := mSign + mWhole;
  if mSeparator > 0 then
  begin
    ARaw := ARaw + '.' + mFraction;
  end;
end;

/// <summary>ARaw (Millisekunden seit 1970) als UTC-Zeit.</summary>
function TryTime(const ARaw: string; out AUtc: TDateTime): Boolean;
var
  mMs: Int64;
begin
  Result := TryStrToInt64(ARaw, mMs);
  if Result then
  begin
    AUtc := UnixDateDelta + mMs / MSecsPerDay;
  end;
end;

/// <summary>Gegenstück zu TryTime.</summary>
function TimeRaw(AUtc: TDateTime): string;
begin
  Result := IntToStr(Round((AUtc - UnixDateDelta) * MSecsPerDay));
end;

/// <summary>Tag in Landesschreibweise.</summary>
function ParseDate(const AText: string; const AFormat: TFormatSettings; out ARaw: string): Boolean;
var
  mDay: TDateTime;
begin
  Result := TryStrToDate(AText, mDay, AFormat);
  if Result then
  begin
    ARaw := TimeRaw(Trunc(mDay) + cNoon);
  end;
end;

/// <summary>Tag und Uhrzeit in Ortszeit. Eine Uhrzeit allein liest die RTL als 30.12.1899; die Stunde, die beim
/// Umstellen auf Sommerzeit ausfällt, gibt es nicht.</summary>
function ParseDateTime(const AText: string; const AFormat: TFormatSettings; out ARaw: string): Boolean;
var
  mLocal: TDateTime;
begin
  Result := TryStrToDateTime(AText, mLocal, AFormat) and (mLocal >= 1) and
    not TTimeZone.Local.IsInvalidTime(mLocal);
  if Result then
  begin
    ARaw := TimeRaw(TTimeZone.Local.ToUniversalTime(mLocal));
  end;
end;

/// <summary>Tag in Landesschreibweise.</summary>
function DateText(ADay: TDateTime; const AFormat: TFormatSettings): string;
begin
  Result := DateToStr(ADay, AFormat);
end;

/// <summary>Tag und Uhrzeit ohne Sekunden in Landesschreibweise.</summary>
function DateTimeText(ATime: TDateTime; const AFormat: TFormatSettings): string;
begin
  Result := FormatDateTime(AFormat.ShortDateFormat + ' ' + AFormat.ShortTimeFormat, ATime, AFormat);
end;

/// <summary>ARaw mit dem Dezimalzeichen des Rechners.</summary>
function DecimalText(const ARaw: string; const AFormat: TFormatSettings): string;
begin
  Result := StringReplace(ARaw, '.', AFormat.DecimalSeparator, []);
end;

/// <summary>Anzeige eines Zeitraums: die des Trackers, sonst aus den Minuten.</summary>
function PeriodText(const AField: TAtlasIssueField): string;
var
  mMinutes: Integer;
begin
  Result := AField.Shown;
  if Result = '' then
  begin
    Result := AField.Raw;
    if TryStrToInt(AField.Raw, mMinutes) and (mMinutes > 0) then
    begin
      Result := TAtlasTimeRounding.DurationText(mMinutes);
    end;
  end;
end;

/// <summary>Zeitraum zum Bearbeiten. Zeigt der Tracker Tage oder Wochen, bleiben sie stehen: Aus den Minuten
/// ließen sie sich nicht zurückrechnen.</summary>
function PeriodEditText(const AField: TAtlasIssueField): string;
var
  mMinutes: Integer;
  mShown: string;
begin
  Result := AField.Raw;
  if TryStrToInt(AField.Raw, mMinutes) then
  begin
    if ParsePeriod(AField.Shown, mShown) and not TTextChars.IsDigits(mShown) then
    begin
      Result := AField.Shown;
    end
    else if mMinutes > 0 then
    begin
      Result := TAtlasTimeRounding.Presentation(mMinutes);
    end
    else
    begin
      Result := cNoMinutes;
    end;
  end;
end;

/// <summary>Anzeige eines einfachen Felds; ein unlesbarer Wert bleibt, wie er kam.</summary>
function SimpleText(const AField: TAtlasIssueField; const AFormat: TFormatSettings): string;
var
  mUtc: TDateTime;
begin
  Result := AField.Raw;
  if Result <> '' then
  begin
    case AField.Kind of
      TAtlasIssueFieldType.Decimal:
        Result := DecimalText(AField.Raw, AFormat);
      TAtlasIssueFieldType.Date:
        if TryTime(AField.Raw, mUtc) then
        begin
          Result := DateText(mUtc, AFormat);
        end;
      TAtlasIssueFieldType.DateTime:
        if TryTime(AField.Raw, mUtc) then
        begin
          Result := DateTimeText(TTimeZone.Local.ToLocalTime(mUtc), AFormat);
        end;
      TAtlasIssueFieldType.Period:
        Result := PeriodText(AField);
    else
      Result := AField.Raw;
    end;
  end;
end;

/// <summary>Werte eines Felds mit „, “ getrennt.</summary>
function ValuesText(const AValues: TArray<TAtlasIssueFieldValue>): string;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := '';
  for mValue in AValues do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    if (mValue.Group <> '') and (mValue.Name <> '') then
    begin
      Result := Result + mValue.Group + ' · ' + mValue.Name;
    end
    else
    begin
      Result := Result + mValue.Group + mValue.Name;
    end;
  end;
end;

/// <summary>Nicht leere Eingabe AText eines einfachen Felds der Art AKind lesen.</summary>
function ParseFilled(AKind: TAtlasIssueFieldType; const AText: string; const AFormat: TFormatSettings;
  out ARaw: string): Boolean;
var
  mText: string;
begin
  Result := True;
  mText := Trim(AText);
  case AKind of
    TAtlasIssueFieldType.Whole:
      Result := ParseWhole(mText, ARaw);
    TAtlasIssueFieldType.Decimal:
      Result := ParseDecimal(mText, AFormat, ARaw);
    TAtlasIssueFieldType.Date:
      Result := ParseDate(mText, AFormat, ARaw);
    TAtlasIssueFieldType.DateTime:
      Result := ParseDateTime(mText, AFormat, ARaw);
    TAtlasIssueFieldType.Period:
      Result := ParsePeriod(mText, ARaw);
    TAtlasIssueFieldType.LongText:
      ARaw := TTextLines.NormalizeLineBreaks(AText, #10);
  else
    ARaw := mText;
  end;
end;

/// <summary>Grund, warum sich eine Eingabe der Art AKind nicht lesen ließ, mit einem Beispiel.</summary>
function ProblemText(AKind: TAtlasIssueFieldType; const AFormat: TFormatSettings): string;
begin
  case AKind of
    TAtlasIssueFieldType.Whole:
      Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.ErrorWhole);
    TAtlasIssueFieldType.Decimal:
      Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.ErrorDecimal,
        [DecimalText(cSampleDecimal, AFormat)]);
    TAtlasIssueFieldType.Date:
      Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.ErrorDate, [DateText(Date, AFormat)]);
    TAtlasIssueFieldType.DateTime:
      Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.ErrorDateTime, [DateTimeText(Now, AFormat)]);
    TAtlasIssueFieldType.Period:
      Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.ErrorPeriod);
  else
    Result := '';
  end;
end;

{ TAtlasIssueFieldText }

class function TAtlasIssueFieldText.Caption(const AField: TAtlasIssueField): string;
var
  mBuiltIn: TBuiltInField;
begin
  Result := AField.Name;
  if Result = '' then
  begin
    Result := AField.Id;
    for mBuiltIn in cBuiltInFields do
    begin
      if mBuiltIn.Id = AField.Id then
      begin
        Result := TAtlasIssueFieldMessages.Text(mBuiltIn.Text);
      end;
    end;
  end;
end;

class function TAtlasIssueFieldText.Shown(const AField: TAtlasIssueField): string;
begin
  Result := Shown(AField, FormatSettings);
end;

class function TAtlasIssueFieldText.Shown(const AField: TAtlasIssueField; const AFormat: TFormatSettings): string;
begin
  if AField.IsSimple then
  begin
    Result := SimpleText(AField, AFormat);
  end
  else
  begin
    Result := ValuesText(AField.Values);
  end;
end;

class function TAtlasIssueFieldText.EmptyText(const AField: TAtlasIssueField): string;
begin
  Result := AField.EmptyText;
  if Result = '' then
  begin
    Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.EmptyValue);
  end;
end;

class function TAtlasIssueFieldText.EditText(const AField: TAtlasIssueField): string;
begin
  Result := EditText(AField, FormatSettings);
end;

class function TAtlasIssueFieldText.EditText(const AField: TAtlasIssueField; const AFormat: TFormatSettings): string;
begin
  case AField.Kind of
    TAtlasIssueFieldType.LongText:
      Result := TTextLines.NormalizeLineBreaks(AField.Raw, sLineBreak);
    TAtlasIssueFieldType.Period:
      Result := PeriodEditText(AField);
  else
    Result := SimpleText(AField, AFormat);
  end;
end;

class function TAtlasIssueFieldText.InputHint(const AField: TAtlasIssueField): string;
begin
  Result := InputHint(AField, FormatSettings);
end;

class function TAtlasIssueFieldText.InputHint(const AField: TAtlasIssueField; const AFormat: TFormatSettings): string;
begin
  case AField.Kind of
    TAtlasIssueFieldType.Whole:
      Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.HintWhole);
    TAtlasIssueFieldType.Decimal:
      Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.HintDecimal,
        [DecimalText(cSampleDecimal, AFormat)]);
    TAtlasIssueFieldType.Date:
      Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.HintDate, [DateText(Date, AFormat)]);
    TAtlasIssueFieldType.DateTime:
      Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.HintDateTime, [DateTimeText(Now, AFormat)]);
    TAtlasIssueFieldType.Period:
      Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.HintPeriod);
  else
    Result := '';
  end;
end;

class function TAtlasIssueFieldText.Parse(const AField: TAtlasIssueField; const AText: string;
  out ARaw, AProblem: string): Boolean;
begin
  Result := Parse(AField, AText, FormatSettings, ARaw, AProblem);
end;

class function TAtlasIssueFieldText.Parse(const AField: TAtlasIssueField; const AText: string;
  const AFormat: TFormatSettings; out ARaw, AProblem: string): Boolean;
begin
  ARaw := '';
  AProblem := '';
  if not AField.IsSimple then
  begin
    AProblem := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.KindLocked);
  end
  else if Trim(AText) = '' then
  begin
    if not AField.CanBeEmpty then
    begin
      AProblem := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.ErrorEmpty);
    end;
  end
  else if not ParseFilled(AField.Kind, AText, AFormat, ARaw) then
  begin
    ARaw := '';
    AProblem := ProblemText(AField.Kind, AFormat);
  end;
  Result := AProblem = '';
end;

end.
