/// <summary>Liest die Hänger des Einfrier-Wächters (#501) aus dem Protokoll und den Diagnosedaten des Plugins
/// (#3636).</summary>
/// <remarks>
/// Liest Hänger des Einfrier-Wächters (#501) für die Auswertung des Diagnosepakets (#3636):
/// - das Protokoll des Plugins (atlas.log): "yyyy-mm-dd hh:nn:ss.zzz Hänger N ms um hh:nn:ss; Atlas: Aktion, N ms;
///   Fenster: Art" mit den Rahmen als Zeilen mit vier Leerzeichen ("Modul+Offset"), dem tiefsten Atlas-Rahmen
///   ("… Modul+Offset") und dessen Aufrufern (sechs Leerzeichen); "Sitzung: …" fasst nur zusammen,
/// - die Sitzungen darin ("Atlas gestartet (Version), Stufe …"),
/// - den Abschnitt "Hänger (Einfrier-Wächter)" des Berichts der Plugin-Zeiten (#3291), deutsch und englisch:
///   "- hh:nn:ss.zzz: N ms, Aktion, Atlas beteiligt: True" mit Unterpunkten.
/// Beides darf in einem Text stehen; was keiner Form entspricht, fällt weg. In Atlas.Text, weil Server (MCP
/// analyze_report) und Plugin (Knopf „Auswerten“) denselben Leser brauchen.</remarks>
unit Atlas.Text.HangReport.Log;

interface

uses
  Atlas.Text.HangReport.Contract;

type
  THangLogReader = class
  public
    /// <summary>Hänger und Sitzungen in AText in der Reihenfolge des Textes; kein lesbarer Hänger gibt leere Listen.
    /// Unlesbare Dauern (keine Zahl, negativ, über neun Stellen) lassen den Hänger weg.</summary>
    class function Parse(const AText: string): THangLog; static;
    /// <summary>ARight hinter ALeft; die Sitzungen von ARight zählen danach. Ein Hänger aus dem Bericht (ohne
    /// Tag), den das Protokoll mit gleicher Uhrzeit und Dauer schon hat, entfällt: Beide nennen denselben Hänger.
    /// </summary>
    class function Merge(const ALeft, ARight: THangLog): THangLog; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

const
  cHangStart = 'Hänger '; // german-ok: so beginnt die Zeile im Protokoll des Plugins
  cSessionStart = 'Atlas gestartet (';
  cAtlasActivity = 'Atlas: ';
  cInStack = 'Atlas im Aufrufstapel';
  cWindow = 'Fenster: ';
  cMemory = 'Speicher: '; // german-ok: so steht es im Protokoll des Plugins
  cCodeInsight = 'Code Insight bisher ';
  cSummary = 'Sitzung:';
  cDeeper = #$2026 + ' ';
  cFrameIndent = '    ';
  cCallerIndent = '      ';
  // Zeitstempel und Uhrzeit: 0 steht für eine Ziffer, alles andere für sich selbst.
  cStampPattern = '0000-00-00 00:00:00.000 ';
  cStampLength = Length(cStampPattern);
  cClockPattern = '00:00:00';
  cClockLength = Length(cClockPattern);
  cDayLength = 10;
  cLevelMarker = ', Stufe ';
  cMsMarker = ' ms um ';
  cReportMsMarker = ' ms, ';
  cSegmentSeparator = '; ';
  cReportHangPrefix = '- ';
  cReportDetailPrefix = '  - ';
  cMaxDigits = 9;
  cNoActivity = #$2013;
  cReportHeadings: array[0..1] of string = (
    '### Hänger (Einfrier-Wächter), neueste zuerst', // german-ok: Überschrift im Bericht des Plugins
    '### Hangs (freeze watchdog), newest first');
  cInvolvedMarkers: array[0..1] of string = (', Atlas beteiligt: ', ', Atlas involved: ');

type
  THangLogParser = class
  private
    FSessions: TList<THangSession>;
    FHangs: TList<THangEntry>;
    FFrames: TList<string>;
    FCallers: TList<string>;
    FCurrent: THangEntry;
    FOpen: Boolean;
    FReportMode: Boolean;
    FReportStarted: Boolean;
    procedure StartHang(const ADay: string);
    procedure Flush;
    procedure AddSession(const AText: string);
    procedure AddLogHang(const ADay, AText: string);
    procedure ApplySegments(const ARest: string);
    procedure ApplySegment(const ASegment: string);
    procedure AddContinuation(const ALine: string);
    procedure AddReportHang(const ALine: string);
    procedure AddReportDetail(const ALine: string);
    procedure ReadReportLine(const ALine: string);
    procedure ReadLine(const ALine: string);
  public
    constructor Create;
    destructor Destroy; override;
    function Run(const AText: string): THangLog;
  end;

/// <summary>Dauer vor " ms" als Zahl: nur Ziffern, höchstens neun; False sonst.</summary>
function TryDuration(const AText: string; out ADuration: Integer): Boolean;
var
  mIndex: Integer;
begin
  ADuration := 0;
  Result := (AText <> '') and (Length(AText) <= cMaxDigits);
  for mIndex := 1 to Length(AText) do
  begin
    if not CharInSet(AText[mIndex], ['0'..'9']) then
    begin
      Result := False;
    end;
  end;
  if Result then
  begin
    ADuration := StrToInt(AText);
  end;
end;

/// <summary>AText beginnt mit APattern: 0 steht für eine Ziffer, jedes andere Zeichen für sich selbst.</summary>
function StartsLike(const AText, APattern: string): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AText) >= Length(APattern);
  for mIndex := 1 to Length(APattern) do
  begin
    if not Result then
    begin
      Break;
    end;
    if APattern[mIndex] = '0' then
    begin
      Result := CharInSet(AText[mIndex], ['0'..'9']);
    end
    else
    begin
      Result := AText[mIndex] = APattern[mIndex];
    end;
  end;
end;

/// <summary>AText beginnt mit einem Zeitstempel "yyyy-mm-dd hh:nn:ss.zzz " (24 Zeichen).</summary>
function HasStamp(const AText: string): Boolean;
begin
  Result := StartsLike(AText, cStampPattern);
end;

/// <summary>AText beginnt mit hh:nn:ss.</summary>
function HasClock(const AText: string): Boolean;
begin
  Result := StartsLike(AText, cClockPattern);
end;

/// <summary>Zahl am Anfang von AText; 0 ohne Ziffern.</summary>
function LeadingNumber(const AText: string): Integer;
var
  mEnd: Integer;
begin
  mEnd := 1;
  while (mEnd <= Length(AText)) and CharInSet(AText[mEnd], ['0'..'9']) do
  begin
    Inc(mEnd);
  end;
  if not TryDuration(Copy(AText, 1, mEnd - 1), Result) then
  begin
    Result := 0;
  end;
end;

/// <summary>Zahl hinter dem ersten Zeichen von AText, das eine Ziffer ist ("mehr als 24 Rahmen" → 24).</summary>
function FirstNumber(const AText: string): Integer;
var
  mStart: Integer;
begin
  mStart := 1;
  while (mStart <= Length(AText)) and not CharInSet(AText[mStart], ['0'..'9']) do
  begin
    Inc(mStart);
  end;
  Result := LeadingNumber(Copy(AText, mStart, MaxInt));
end;

/// <summary>Aktion ohne die Dauer am Ende: "Suchen, 730 ms" → "Suchen".</summary>
function ActivityOf(const AText: string): string;
var
  mComma: Integer;
begin
  Result := AText;
  mComma := LastDelimiter(',', AText);
  if (mComma > 0) and AText.EndsWith(' ms') and (LeadingNumber(Trim(Copy(AText, mComma + 1, MaxInt))) > 0) then
  begin
    Result := Copy(AText, 1, mComma - 1);
  end;
end;

/// <summary>Teilt "…, Atlas beteiligt: True" (deutsch oder englisch) in den Teil davor und den Wert dahinter.
/// </summary>
function SplitInvolved(const AText: string; out ABefore, AValue: string): Boolean;
var
  mMarker: string;
  mAt: Integer;
begin
  Result := False;
  ABefore := '';
  AValue := '';
  for mMarker in cInvolvedMarkers do
  begin
    mAt := Pos(mMarker, AText);
    if (mAt > 0) and not Result then
    begin
      ABefore := Copy(AText, 1, mAt - 1);
      AValue := Trim(Copy(AText, mAt + Length(mMarker), MaxInt));
      Result := True;
    end;
  end;
end;

{ THangLogParser }

constructor THangLogParser.Create;
begin
  inherited Create;
  FSessions := TList<THangSession>.Create;
  FHangs := TList<THangEntry>.Create;
  FFrames := TList<string>.Create;
  FCallers := TList<string>.Create;
end;

destructor THangLogParser.Destroy;
begin
  FCallers.Free;
  FFrames.Free;
  FHangs.Free;
  FSessions.Free;
  inherited Destroy;
end;

procedure THangLogParser.StartHang(const ADay: string);
begin
  Flush;
  FCurrent := Default(THangEntry);
  FCurrent.Day := ADay;
  FCurrent.ForeignAbove := -1;
  FCurrent.Session := -1;
  FOpen := True;
end;

procedure THangLogParser.Flush;
begin
  if FOpen then
  begin
    FCurrent.Frames := FFrames.ToArray;
    FCurrent.Callers := FCallers.ToArray;
    FHangs.Add(FCurrent);
  end;
  FOpen := False;
  FFrames.Clear;
  FCallers.Clear;
end;

procedure THangLogParser.AddSession(const AText: string);
var
  mSession: THangSession;
  mEnd, mLevel: Integer;
begin
  mEnd := Pos(')', AText);
  if mEnd = 0 then
  begin
    Exit;
  end;
  mSession := Default(THangSession);
  mSession.Version := Trim(Copy(AText, Length(cSessionStart) + 1, mEnd - Length(cSessionStart) - 1));
  mLevel := Pos(cLevelMarker, AText);
  if mLevel > 0 then
  begin
    mSession.Level := Copy(AText, mLevel + Length(cLevelMarker), MaxInt);
    mSession.Level := Trim(Copy(mSession.Level, 1, Pos(',', mSession.Level + ',') - 1));
  end;
  FSessions.Add(mSession);
end;

procedure THangLogParser.ApplySegment(const ASegment: string);
begin
  if ASegment.StartsWith(cAtlasActivity) then
  begin
    FCurrent.Activity := ActivityOf(Copy(ASegment, Length(cAtlasActivity) + 1, MaxInt));
    FCurrent.InvolvesAtlas := True;
  end
  else if ASegment = cInStack then
  begin
    FCurrent.InvolvesAtlas := True;
  end
  else if ASegment.StartsWith(cWindow) then
  begin
    FCurrent.Window := Copy(ASegment, Length(cWindow) + 1, MaxInt);
  end
  else if ASegment.StartsWith(cMemory) then
  begin
    FCurrent.Memory := Copy(ASegment, Length(cMemory) + 1, MaxInt);
  end;
end;

/// <summary>Beginnt APart ein neues Teil (Aktion, Atlas im Aufrufstapel, Fenster, Speicher, Code Insight)?</summary>
function StartsSegment(const APart: string): Boolean;
begin
  Result := APart.StartsWith(cAtlasActivity) or (APart = cInStack) or APart.StartsWith(cWindow) or
    APart.StartsWith(cMemory) or APart.StartsWith(cCodeInsight);
end;

/// <summary>Teile hinter der Uhrzeit, getrennt durch "; ". Ein Teil ohne bekannten Anfang gehört zum vorigen (eine
/// Aktion darf "; " enthalten).</summary>
procedure THangLogParser.ApplySegments(const ARest: string);
var
  mParts: TArray<string>;
  mIndex, mStart: Integer;
begin
  mParts := ARest.Split([cSegmentSeparator]);
  mStart := 0;
  for mIndex := 1 to High(mParts) do
  begin
    if StartsSegment(mParts[mIndex]) then
    begin
      ApplySegment(string.Join(cSegmentSeparator, mParts, mStart, mIndex - mStart));
      mStart := mIndex;
    end;
  end;
  ApplySegment(string.Join(cSegmentSeparator, mParts, mStart, Length(mParts) - mStart));
end;

procedure THangLogParser.AddLogHang(const ADay, AText: string);
var
  mMs, mAt: Integer;
  mDuration: Integer;
begin
  mMs := Pos(cMsMarker, AText);
  mAt := mMs + Length(cMsMarker);
  if (mMs = 0) or not TryDuration(Copy(AText, Length(cHangStart) + 1, mMs - Length(cHangStart) - 1), mDuration) or
    not HasClock(Copy(AText, mAt, MaxInt)) then
  begin
    Exit;
  end;
  StartHang(ADay);
  FCurrent.DurationMs := mDuration;
  FCurrent.Time := Copy(AText, mAt, cClockLength);
  FCurrent.Session := FSessions.Count - 1;
  ApplySegments(Copy(AText, mAt + cClockLength, MaxInt).TrimLeft([';', ' ']));
end;

procedure THangLogParser.AddContinuation(const ALine: string);
var
  mText: string;
begin
  mText := Trim(ALine);
  if ALine.StartsWith(cCallerIndent) then
  begin
    FCallers.Add(mText);
  end
  else if not ALine.StartsWith(cFrameIndent) then
  begin
    Flush;
  end
  else if mText.StartsWith(cDeeper) then
  begin
    FCurrent.Deeper := Trim(Copy(mText, Length(cDeeper) + 1, MaxInt));
  end
  else if not mText.StartsWith(cSummary) then
  begin
    FFrames.Add(mText);
  end;
end;

procedure THangLogParser.AddReportHang(const ALine: string);
var
  mText, mBefore, mValue, mRest: string;
  mColon, mDuration: Integer;
begin
  // "- hh:nn:ss.zzz: N ms, Aktion, Atlas beteiligt: True"
  mText := Copy(ALine, Length(cReportHangPrefix) + 1, MaxInt);
  mColon := Pos(': ', mText);
  if (mColon = 0) or not HasClock(mText) or not SplitInvolved(mText, mBefore, mValue) then
  begin
    Exit;
  end;
  mRest := Copy(mBefore, mColon + 2, MaxInt);
  mDuration := LeadingNumber(mRest);
  if mDuration = 0 then
  begin
    Exit;
  end;
  StartHang('');
  FCurrent.Time := Copy(mText, 1, cClockLength);
  FCurrent.DurationMs := mDuration;
  FCurrent.Activity := Trim(Copy(mRest, Pos(cReportMsMarker, mRest) + Length(cReportMsMarker), MaxInt));
  if FCurrent.Activity = cNoActivity then
  begin
    FCurrent.Activity := '';
  end;
  FCurrent.InvolvesAtlas := SameText(mValue, 'True');
end;

procedure THangLogParser.AddReportDetail(const ALine: string);
var
  mText: string;
begin
  mText := Trim(Copy(ALine, Length(cReportDetailPrefix) + 1, MaxInt));
  if mText.StartsWith('`') then
  begin
    FFrames.Add(mText.Trim(['`']));
  end
  else
  begin
    FCurrent.ForeignAbove := FirstNumber(mText);
  end;
end;

procedure THangLogParser.ReadReportLine(const ALine: string);
begin
  if ALine.StartsWith(cReportHangPrefix) then
  begin
    FReportStarted := True;
    AddReportHang(ALine);
  end
  else if ALine.StartsWith(cReportDetailPrefix) and FOpen then
  begin
    AddReportDetail(ALine);
  end
  else if (ALine <> '') or FReportStarted then
  begin
    Flush;
    FReportMode := False;
  end;
end;

procedure THangLogParser.ReadLine(const ALine: string);
var
  mHeading: string;
  mText: string;
begin
  if HasStamp(ALine) then
  begin
    Flush;
    FReportMode := False;
    mText := Copy(ALine, cStampLength + 1, MaxInt);
    if mText.StartsWith(cSessionStart) then
    begin
      AddSession(mText);
    end
    else if mText.StartsWith(cHangStart) then
    begin
      AddLogHang(Copy(ALine, 1, cDayLength), mText);
    end;
    Exit;
  end;
  for mHeading in cReportHeadings do
  begin
    if ALine = mHeading then
    begin
      Flush;
      FReportMode := True;
      FReportStarted := False;
      Exit;
    end;
  end;
  if FReportMode then
  begin
    ReadReportLine(ALine);
  end
  else if FOpen then
  begin
    AddContinuation(ALine);
  end;
end;

function THangLogParser.Run(const AText: string): THangLog;
var
  mLine, mText: string;
begin
  mText := AText;
  if (mText <> '') and (mText[1] = #$FEFF) then
  begin
    Delete(mText, 1, 1);
  end;
  for mLine in mText.Split([#10]) do
  begin
    ReadLine(mLine.TrimRight([#13]));
  end;
  Flush;
  Result := Default(THangLog);
  Result.Sessions := FSessions.ToArray;
  Result.Hangs := FHangs.ToArray;
end;

{ THangLogReader }

/// <summary>Hänger aus dem Bericht (ohne Tag) weglassen, die das Protokoll (mit Tag) schon hat.</summary>
function WithoutReportDuplicates(const ALog: THangLog): THangLog;
var
  mHang, mOther: THangEntry;
  mList: TList<THangEntry>;
  mKnown: Boolean;
begin
  Result := ALog;
  mList := TList<THangEntry>.Create;
  try
    for mHang in ALog.Hangs do
    begin
      mKnown := False;
      if mHang.Day = '' then
      begin
        for mOther in ALog.Hangs do
        begin
          mKnown := mKnown or ((mOther.Day <> '') and (mOther.Time = mHang.Time) and
            (mOther.DurationMs = mHang.DurationMs));
        end;
      end;
      if not mKnown then
      begin
        mList.Add(mHang);
      end;
    end;
    Result.Hangs := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function THangLogReader.Parse(const AText: string): THangLog;
var
  mParser: THangLogParser;
begin
  mParser := THangLogParser.Create;
  try
    Result := WithoutReportDuplicates(mParser.Run(AText));
  finally
    mParser.Free;
  end;
end;

class function THangLogReader.Merge(const ALeft, ARight: THangLog): THangLog;
var
  mHang, mShifted: THangEntry;
  mHangs: TList<THangEntry>;
begin
  Result := Default(THangLog);
  Result.Sessions := ALeft.Sessions + ARight.Sessions;
  mHangs := TList<THangEntry>.Create;
  try
    mHangs.AddRange(ALeft.Hangs);
    for mHang in ARight.Hangs do
    begin
      mShifted := mHang;
      if mHang.Session >= 0 then
      begin
        mShifted.Session := mHang.Session + Length(ALeft.Sessions);
      end;
      mHangs.Add(mShifted);
    end;
    Result.Hangs := mHangs.ToArray;
  finally
    mHangs.Free;
  end;
  Result := WithoutReportDuplicates(Result);
end;

end.
