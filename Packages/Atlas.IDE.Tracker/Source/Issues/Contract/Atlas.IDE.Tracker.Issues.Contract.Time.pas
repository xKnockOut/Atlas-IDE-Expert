/// <summary>Vertrag der Zeiterfassung ohne VCL: Issue, offene Zeit, Rundung, Anzeige der Dauer, Buchungs- und
/// Listendialog.</summary>
/// <remarks>
/// Zeiterfassung (#1267), ohne VCL und Open Tools API: Issue, offene Zeit, Rundung und Anzeige der Dauer
/// sowie Buchungs- und Listendialog als Ansichten (die Fenster liegen im Hosting).</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Time;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Issue, auf das Zeit gezählt wird.</summary>
  TAtlasTimeIssue = record
    /// <summary>"github" oder "youtrack".</summary>
    Provider: string;
    /// <summary>Adresse des Trackers ohne "/" am Ende.</summary>
    Url: string;
    /// <summary>Projekt wie in TAtlasTrackerTarget ('' erlaubt).</summary>
    Project: string;
    Key: string;
    /// <summary>Issue AKey; Anbieter klein, Adresse ohne Leerraum und Schrägstrich am Ende.</summary>
    class function Create(const AProvider, AUrl, AProject, AKey: string): TAtlasTimeIssue; static;
    /// <summary>Kein Issue.</summary>
    class function None: TAtlasTimeIssue; static;
    /// <summary>Ist kein Issue gesetzt (Kennung leer)?</summary>
    function IsEmpty: Boolean;
    /// <summary>Vergleichswert: Adresse und Projekt klein, Kennung groß.</summary>
    function Id: string;
    /// <summary>Dasselbe Issue wie AOther (gleiche Id)?</summary>
    function Same(const AOther: TAtlasTimeIssue): Boolean;
  end;

  /// <summary>Noch nicht gebuchte Zeit eines Issues über alle Tage.</summary>
  TAtlasTimeOpen = record
    Issue: TAtlasTimeIssue;
    Seconds: Int64;
    FirstDay: Integer;
    LastDay: Integer;
  end;

  /// <summary>Rundung, Anzeige und Eingabe einer Dauer.</summary>
  TAtlasTimeRounding = record
  public const
    /// <summary>Größte Dauer, die die Eingabe annimmt (eine Woche).</summary>
    cMaxMinutes = 7 * 24 * 60;
  public
    /// <summary>ASeconds auf AStep Minuten gerundet (kaufmännisch); mindestens AStep, sobald Zeit da ist.</summary>
    class function Minutes(ASeconds: Int64; AStep: Integer): Integer; static;
    /// <summary>Anzeige im Statusfeld: "1:25" (Stunden:Minuten, abgeschnitten).</summary>
    class function ClockText(ASeconds: Int64): string; static;
    /// <summary>Dauer für YouTrack: "1h 25m", "45m", "2h"; '' bei 0.</summary>
    class function Presentation(AMinutes: Integer): string; static;
    /// <summary>Eingabe "1:25", "85", "85 min", "1 h 25 min", "1h 25m", "1,5 h", Einheiten deutsch und englisch
    /// ("2 Std", "2 hours", "30 minutes"); False bei 0, zu groß oder unlesbar.</summary>
    class function ParseDuration(const AText: string; out AMinutes: Integer): Boolean; static;
    /// <summary>Dauer für {time}: „1 h 25 min“, „25 min“; '' für 0.</summary>
    class function DurationText(AMinutes: Integer): string; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was mit der Zeit geschieht: später fragen, gebucht, verworfen.</summary>
  TAtlasTimeDecision = (Later, Booked, Discarded);
  /// <summary>Art der Buchung: Work Item (YouTrack) oder Kommentar (GitHub, optional).</summary>
  TAtlasTimeBookMode = (WorkItem, Comment);
  /// <summary>Wahl in „Offene Zeitbuchungen“: schließen, buchen bzw. verwerfen der gewählten Zeile.</summary>
  TAtlasTimeListAction = (Close, Book, Discard);
{$SCOPEDENUMS OFF}

  /// <summary>AItem im Hintergrund buchen und ADone im Hauptthread aufrufen (genau einmal).</summary>
  TAtlasTimeBookEvent = reference to procedure(const AItem: TAtlasTrackerWorkItem;
    const ADone: TAtlasTrackerSendDone);
  /// <summary>Der Fehler bedeutet „Zeiterfassung im Projekt aus“.</summary>
  TAtlasTimeOffCheck = reference to function(const AResult: TAtlasTrackerWriteResult): Boolean;
  /// <summary>Text zu einem gescheiterten Schreiben (Fehlerzeile im Dialog).</summary>
  TAtlasTimeErrorText = reference to function(const AResult: TAtlasTrackerWriteResult): string;

  /// <summary>Was gebucht werden soll: ASeconds erfasste Zeit, Rounding issues.timeRounding, Date Tag der
  /// Buchung, Text Vorlage der Beschreibung; ErrorText (darf nil sein) beschreibt ein gescheitertes Buchen.
  /// </summary>
  TAtlasTimeRequest = record
    Key: string;
    Seconds: Int64;
    Rounding: Integer;
    Date: TDateTime;
    Text: string;
    Mode: TAtlasTimeBookMode;
    ErrorText: TAtlasTimeErrorText;
    /// <summary>Buchung von ASeconds Sekunden auf AKey mit Rundung, Datum, Text und Modus.</summary>
    class function Create(const AKey: string; ASeconds: Int64; ARounding: Integer; ADate: TDateTime;
      const AText: string; AMode: TAtlasTimeBookMode): TAtlasTimeRequest; static;
  end;

  /// <summary>Der offene Buchungsdialog für nachgeladene Werte.</summary>
  IAtlasTimeBookView = interface
    ['{5B0E3C71-2D84-4A9F-8E61-C3F7A2B9D045}']
    /// <summary>Arbeitstypen vom Tracker für die Klappliste.</summary>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <summary>Zeiterfassung im Projekt aus: Hinweis, „Buchen“ gesperrt.</summary>
    procedure SetTrackingOff;
    /// <summary>Erkennt am Fehler des Buchens „Zeiterfassung im Projekt aus“.</summary>
    procedure SetOffCheck(const ACheck: TAtlasTimeOffCheck);
    /// <summary>Grund AReason, warum das Buchen im Tracker gesperrt ist (#2437), bei TAtlasTimeBookMode.Comment der
    /// Kommentar; '' gibt wieder frei. Verwerfen, Später und lokales Vermerken bleiben.</summary>
    procedure SetLock(const AReason: string);
  end;

  /// <summary>Der Buchungsdialog ist offen (vor dem Zeigen); AView gilt bis zum Schließen.</summary>
  TAtlasTimeBookPrepared = reference to procedure(const AView: IAtlasTimeBookView);

  /// <summary>Die Dialoge der Zeiterfassung; in der IDE die Fenster, ohne Fenster still (Später bzw.
  /// Schließen).</summary>
  IAtlasTimeDialogs = interface
    ['{A4C1F8E2-6B37-4D05-9A1E-7F2C8D3B6E19}']
    /// <summary>„… buchen?“ modal; Entscheidung mit der gebuchten Zeit in AItem (gilt bei Booked). APrepare (darf
    /// nil sein) bekommt den Dialog vor dem Zeigen.</summary>
    function Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
      const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
    /// <summary>„Offene Zeitbuchungen“ modal; Book bzw. Discard mit der gewählten Zeile in AIndex. AWeek (darf nil
    /// sein) lädt den Reiter „Diese Woche“; nil = kein Reiter.</summary>
    function ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
      out AIndex: Integer): TAtlasTimeListAction;
  end;

implementation

uses
  System.StrUtils;

const
  cMinutesPerHour = 60;
  cSecondsPerMinute = 60;
  cSecondsPerHour = cSecondsPerMinute * cMinutesPerHour;
  /// <summary>Kaufmännisch runden: ab der Hälfte auf.</summary>
  cRoundUp = 0.5;

{ TAtlasTimeIssue }

class function TAtlasTimeIssue.Create(const AProvider, AUrl, AProject, AKey: string): TAtlasTimeIssue;
begin
  Result.Provider := LowerCase(Trim(AProvider));
  Result.Url := Trim(AUrl);
  while Result.Url.EndsWith('/') do
  begin
    Result.Url := Copy(Result.Url, 1, Length(Result.Url) - 1);
  end;
  Result.Project := Trim(AProject);
  Result.Key := Trim(AKey);
end;

class function TAtlasTimeIssue.None: TAtlasTimeIssue;
begin
  Result := Create('', '', '', '');
end;

function TAtlasTimeIssue.IsEmpty: Boolean;
begin
  Result := Key = '';
end;

function TAtlasTimeIssue.Id: string;
begin
  Result := LowerCase(Url) + '|' + LowerCase(Project) + '|' + UpperCase(Key);
end;

function TAtlasTimeIssue.Same(const AOther: TAtlasTimeIssue): Boolean;
begin
  Result := Id = AOther.Id;
end;

class function TAtlasTimeRounding.Minutes(ASeconds: Int64; AStep: Integer): Integer;
begin
  Result := 0;
  if ASeconds <= 0 then
  begin
    Exit;
  end;
  if AStep < 1 then
  begin
    AStep := 1;
  end;
  // Kaufmännisch (Round rundet bei .5 zur geraden Zahl).
  Result := Trunc(ASeconds / (cSecondsPerMinute * AStep) + cRoundUp) * AStep;
  if Result < AStep then
  begin
    Result := AStep;
  end;
end;

class function TAtlasTimeRounding.ClockText(ASeconds: Int64): string;
begin
  if ASeconds < 0 then
  begin
    ASeconds := 0;
  end;
  Result := Format('%d:%.2d', [ASeconds div cSecondsPerHour, (ASeconds mod cSecondsPerHour) div cSecondsPerMinute]);
end;

class function TAtlasTimeRounding.Presentation(AMinutes: Integer): string;
begin
  Result := '';
  if AMinutes <= 0 then
  begin
    Exit;
  end;
  if AMinutes < cMinutesPerHour then
  begin
    Exit(Format('%dm', [AMinutes]));
  end;
  if AMinutes mod cMinutesPerHour = 0 then
  begin
    Exit(Format('%dh', [AMinutes div cMinutesPerHour]));
  end;
  Result := Format('%dh %dm', [AMinutes div cMinutesPerHour, AMinutes mod cMinutesPerHour]);
end;

function ParseNumber(const AText: string; out AValue: Double): Boolean;
var
  mFormat: TFormatSettings;
begin
  mFormat := TFormatSettings.Invariant;
  Result := (AText <> '') and TryStrToFloat(StringReplace(AText, ',', '.', []), AValue, mFormat) and (AValue >= 0);
end;

/// <summary>"1:30": Stunden und Minuten (0–59) um den Doppelpunkt an AColon.</summary>
function ParseClock(const AText: string; AColon: Integer; out AMinutes: Integer): Boolean;
var
  mHours, mRest: Integer;
begin
  AMinutes := 0;
  Result := TryStrToInt(Trim(Copy(AText, 1, AColon - 1)), mHours) and
    TryStrToInt(Trim(Copy(AText, AColon + 1, MaxInt)), mRest) and (mHours >= 0) and (mRest >= 0) and
    (mRest < cMinutesPerHour);
  if Result then
  begin
    AMinutes := mHours * cMinutesPerHour + mRest;
  end;
end;

/// <summary>Zeichen ab AIndex, solange sie in AChars liegen (AInSet) bzw. nicht darin liegen; AIndex dahinter.
/// </summary>
function TakeChars(const AText: string; var AIndex: Integer; const AChars: TSysCharSet; AInSet: Boolean): string;
begin
  Result := '';
  while (AIndex <= Length(AText)) and (CharInSet(AText[AIndex], AChars) = AInSet) do
  begin
    Result := Result + AText[AIndex];
    Inc(AIndex);
  end;
end;

procedure SkipSpaces(const AText: string; var AIndex: Integer);
begin
  while (AIndex <= Length(AText)) and (AText[AIndex] = ' ') do
  begin
    Inc(AIndex);
  end;
end;

/// <summary>Minuten je Einheit: h, std, stunden, hr, hour(s) 60; ohne Einheit, m, min, minuten, minute(s) 1 (#1458).
/// </summary>
function UnitFactor(const AUnit: string; out AFactor: Double): Boolean;
begin
  AFactor := 0;
  if MatchStr(AUnit, ['h', 'std', 'std.', 'stunde', 'stunden', 'hr', 'hrs', 'hour', 'hours']) then
  begin
    AFactor := cMinutesPerHour;
  end
  else if (AUnit = '') or MatchStr(AUnit, ['m', 'min', 'min.', 'mins', 'minuten', 'minute', 'minutes']) then
  begin
    AFactor := 1;
  end;
  Result := AFactor > 0;
end;

/// <summary>Zahl mit Einheit, mehrfach ("1h 30m", "1,5 std"); eine Zahl ohne Einheit sind Minuten.</summary>
function ParseUnits(const AText: string; out ATotal: Double): Boolean;
var
  mIndex: Integer;
  mValue, mFactor: Double;
  mAny: Boolean;
begin
  ATotal := 0;
  Result := False;
  mAny := False;
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    SkipSpaces(AText, mIndex);
    if mIndex > Length(AText) then
    begin
      Break;
    end;
    if not ParseNumber(TakeChars(AText, mIndex, ['0'..'9', ',', '.'], True), mValue) then
    begin
      Exit;
    end;
    SkipSpaces(AText, mIndex);
    if not UnitFactor(TakeChars(AText, mIndex, ['0'..'9', ',', '.', ' '], False), mFactor) then
    begin
      Exit;
    end;
    ATotal := ATotal + mValue * mFactor;
    mAny := True;
  end;
  Result := mAny and (ATotal <= TAtlasTimeRounding.cMaxMinutes);
end;

class function TAtlasTimeRounding.ParseDuration(const AText: string; out AMinutes: Integer): Boolean;
var
  mText: string;
  mColon: Integer;
  mTotal: Double;
begin
  AMinutes := 0;
  mText := LowerCase(Trim(AText));
  mColon := Pos(':', mText);
  if mColon > 0 then
  begin
    Result := ParseClock(mText, mColon, AMinutes);
  end
  else
  begin
    Result := ParseUnits(mText, mTotal);
    if Result then
    begin
      AMinutes := Trunc(mTotal + cRoundUp);
    end;
  end;
  Result := Result and (AMinutes > 0) and (AMinutes <= cMaxMinutes);
  if not Result then
  begin
    AMinutes := 0;
  end;
end;

class function TAtlasTimeRounding.DurationText(AMinutes: Integer): string;
const
  // Einheiten in beiden Sprachen gleich.
  cMinutes = '%d min';
  cHours = '%d h';
  cHoursMinutes = '%d h %d min';
  cMinutesPerHour = 60;
begin
  Result := '';
  if AMinutes <= 0 then
  begin
    Exit;
  end;
  if AMinutes < cMinutesPerHour then
  begin
    Exit(Format(cMinutes, [AMinutes]));
  end;
  if AMinutes mod cMinutesPerHour = 0 then
  begin
    Exit(Format(cHours, [AMinutes div cMinutesPerHour]));
  end;
  Result := Format(cHoursMinutes, [AMinutes div cMinutesPerHour, AMinutes mod cMinutesPerHour]);
end;

class function TAtlasTimeRequest.Create(const AKey: string; ASeconds: Int64; ARounding: Integer; ADate: TDateTime;
  const AText: string; AMode: TAtlasTimeBookMode): TAtlasTimeRequest;
begin
  Result := Default(TAtlasTimeRequest);
  Result.Key := AKey;
  Result.Seconds := ASeconds;
  Result.Rounding := ARounding;
  Result.Date := ADate;
  Result.Text := AText;
  Result.Mode := AMode;
end;

end.
