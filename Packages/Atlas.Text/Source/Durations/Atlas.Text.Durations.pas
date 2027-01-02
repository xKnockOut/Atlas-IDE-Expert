/// <summary>Dauer in Stunden und Minuten: runden, anzeigen und aus einer Eingabe lesen (Zeiterfassung der Tracker).
/// </summary>
unit Atlas.Text.Durations;

interface

type
  /// <summary>Rundung, Anzeige und Eingabe einer Dauer.</summary>
  TTextDurations = class sealed
  public const
    /// <summary>Größte Dauer, die die Eingabe annimmt (eine Woche).</summary>
    cMaxMinutes = 7 * 24 * 60;
  public
    /// <summary>ASeconds auf AStep Minuten gerundet (kaufmännisch); mindestens AStep, sobald Zeit da ist.</summary>
    class function Minutes(ASeconds: Int64; AStep: Integer): Integer; static;
    /// <summary>Als Uhr: "1:25" (Stunden:Minuten, abgeschnitten).</summary>
    class function ClockText(ASeconds: Int64): string; static;
    /// <summary>Kurzform (Schreibweise von YouTrack): "1h 25m", "45m", "2h"; '' bei 0.</summary>
    class function Presentation(AMinutes: Integer): string; static;
    /// <summary>Eingabe "1:25", "85", "85 min", "1 h 25 min", "1h 25m", "1,5 h", Einheiten deutsch und englisch
    /// ("2 Std", "2 hours", "30 minutes"); False bei 0, zu groß oder unlesbar.</summary>
    class function ParseDuration(const AText: string; out AMinutes: Integer): Boolean; static;
    /// <summary>Ausgeschrieben: „1 h 25 min“, „25 min“; '' für 0.</summary>
    class function DurationText(AMinutes: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Umrechnung der Einheiten.</summary>
  cMinutesPerHour = 60;
  cSecondsPerMinute = 60;
  cSecondsPerHour = cSecondsPerMinute * cMinutesPerHour;
  /// <summary>Kaufmännisch runden: ab der Hälfte auf.</summary>
  cRoundUp = 0.5;

/// <summary>Zahl mit Komma oder Punkt, nicht negativ.</summary>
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
    (mRest < cMinutesPerHour) and (mHours <= (MaxInt - mRest) div cMinutesPerHour);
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

/// <summary>AIndex hinter die Leerzeichen setzen.</summary>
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
  Result := mAny and (ATotal <= TTextDurations.cMaxMinutes);
end;

{ TTextDurations }

class function TTextDurations.Minutes(ASeconds: Int64; AStep: Integer): Integer;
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

class function TTextDurations.ClockText(ASeconds: Int64): string;
begin
  if ASeconds < 0 then
  begin
    ASeconds := 0;
  end;
  Result := Format('%d:%.2d', [ASeconds div cSecondsPerHour, (ASeconds mod cSecondsPerHour) div cSecondsPerMinute]);
end;

class function TTextDurations.Presentation(AMinutes: Integer): string;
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

class function TTextDurations.ParseDuration(const AText: string; out AMinutes: Integer): Boolean;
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

class function TTextDurations.DurationText(AMinutes: Integer): string;
const
  // Einheiten in beiden Sprachen gleich.
  cMinutes = '%d min';
  cHours = '%d h';
  cHoursMinutes = '%d h %d min';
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

end.
